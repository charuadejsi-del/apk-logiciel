extends Node3D

const Track = preload("res://scripts/gameplay/track_geometry.gd")
const Batch = preload("res://scripts/venice/masonry_batch.gd")
const MATERIALS: Array[String] = ["stone", "plaster", "tile", "wood", "iron", "glass", "light", "snow"]
const STONE := Color("#a89e8d")
const TRIM := Color("#cdb897")
const SNOW := Color("#d6e4ec")
const IRON := Color("#394855")
const WOOD := Color("#654132")
const GLASS := Color("#38536a")
const WARM := Color("#ffc47b")
const PLASTER: Array[Color] = [
	Color("#c88168"), Color("#d2ac76"), Color("#91a8a3"), Color("#c59b8a"),
	Color("#d1bf99"), Color("#b47a72"), Color("#b09b86"), Color("#cbac91"),
]
var track: Track
var batch := Batch.new()
var masonry := ShaderMaterial.new()
var rng := RandomNumberGenerator.new()

func build(geometry: Track) -> void:
	track = geometry
	rng.seed = 302411
	masonry.shader = preload("res://assets/materials/venice_masonry.gdshader")
	for index in MATERIALS.size():
		batch.material_ids[MATERIALS[index]] = index
	_build_banks()
	_build_city()
	_build_landmarks()

func walk_height(d: float) -> float:
	var edge := track.point(d, track.width_at(d)).y
	var over_canal := smoothstep(201.0, 210.0, d) * (1.0 - smoothstep(552.0, 565.0, d))
	return edge + lerpf(0.20, 0.54, over_canal)

func walk_width(d: float) -> float:
	var square := smoothstep(45.0, 54.0, d) * (1.0 - smoothstep(121.0, 143.0, d))
	return 3.1 + 3.7 * square

func _bank_point(d: float, side: float, band: int) -> Vector3:
	var edge := track.width_at(d)
	var width := 1.62 if d >= 8.0 and d <= 26.0 else walk_width(d)
	match band:
		0: return track.point(d, side * edge)
		1: return _at(d, side * (edge + 0.22), walk_height(d))
		2: return _at(d, side * (edge + 0.48), walk_height(d) + 0.025)
		3: return _at(d, side * (edge + width), walk_height(d) + 0.02)
		4: return _at(d, side * 27.0, walk_height(d) - 0.12)
		_: return _at(d, side * (edge + 0.04), walk_height(d) - 1.7)

func _at(d: float, offset: float, height: float) -> Vector3:
	return Vector3(track.center_at(d) + offset, height, -d * Track.LONG_SCALE)

func _build_banks() -> void:
	for start: int in range(-8, Track.MESH_END, 24):
		var faces := PackedVector3Array()
		var finish := mini(start + 24, Track.MESH_END)
		for value: int in range(start, finish):
			var d := float(value)
			var e := d + 1.0
			if value >= Track.FINAL_GAP_START and value < Track.FINAL_GAP_END:
				continue
			for side: float in [-1.0, 1.0]:
				var color := STONE.lerp(TRIM, 0.26 + rng.randf_range(-0.1, 0.14))
				for band: int in range(4):
					if band == 3 and d >= 8.0 and d < 26.0:
						continue
					var a := _bank_point(d, side, band)
					var b := _bank_point(d, side, band + 1)
					var c := _bank_point(e, side, band + 1)
					var f := _bank_point(e, side, band)
					if side > 0.0:
						var swap := b
						b = f
						f = swap
					var tint := color if band == 2 else color.lerp(Color("#6e817f"), 0.26)
					batch.quad("stone", tint, a, b, c, f)
					if band < 3:
						faces.append_array(PackedVector3Array([a, b, c, a, c, f]))
				var outer := _bank_point(d, side, 1)
				var next := _bank_point(e, side, 1)
				var wall_top := outer.lerp(_bank_point(d, side, 0), 0.74)
				var next_top := next.lerp(_bank_point(e, side, 0), 0.74)
				var wall_low := _bank_point(d, side, 5)
				var next_low := _bank_point(e, side, 5)
				if side > 0.0:
					batch.quad("stone", STONE, wall_low, next_low, next_top, wall_top)
				else:
					batch.quad("stone", STONE, next_low, wall_low, wall_top, next_top)
				if track.sector(d) != 3 and (d < 7.0 or d > 27.0) and rng.randf() < 0.60:
					_snow_drift(d, side, track.width_at(d) + walk_width(d) - 0.28)
		batch.flush(self, masonry, "Pavement")
		var body := StaticBody3D.new()
		body.name = "PavementCollider_%03d" % (start + 8)
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		add_child(body)

func _snow_drift(d: float, side: float, offset: float) -> void:
	var center := _at(d, side * offset, walk_height(d) + 0.11)
	var width := rng.randf_range(0.24, 0.62)
	for index: int in range(6):
		var angle := TAU * float(index) / 6.0
		var end := TAU * float(index + 1) / 6.0
		var a := center + Vector3(cos(angle) * width, -0.08, sin(angle) * 0.85)
		var b := center + Vector3(cos(end) * width, -0.08, sin(end) * 0.85)
		batch.quad("snow", SNOW, center, a, b, b)

func _build_city() -> void:
	for sector: int in range(6):
		var starts: Array[float] = [31.0, 50.0, 151.0, 214.0, 566.0, 665.0]
		var ends: Array[float] = [43.0, 143.0, 204.0, 555.0, 652.0, 825.0]
		for side: float in [-1.0, 1.0]:
			var d := starts[sector] + rng.randf_range(0.0, 2.0)
			while d < ends[sector] - 5.5:
				var frontage := minf(rng.randf_range(8.0, 14.0), (ends[sector] - d) * Track.LONG_SCALE)
				var lot_span := frontage / Track.LONG_SCALE
				var midpoint := d + lot_span * 0.5
				var variant := rng.randi_range(0, 7)
				_build_house(midpoint, side, frontage, sector, variant)
				d += lot_span + rng.randf_range(0.8, 2.6)
				if floori(d / 24.0) != floori(midpoint / 24.0):
					batch.flush(self, masonry, "Facades")
			batch.flush(self, masonry, "Facades")

func _build_house(d: float, side: float, frontage: float, sector: int, variant: int) -> void:
	var depth := 5.6 + variant * 0.37
	var setback := 0.0
	var high := -INF
	var low := INF
	var center := track.center_at(d)
	for index: int in range(13):
		var at := d + (float(index) / 12.0 - 0.5) * (frontage + 1.0) / Track.LONG_SCALE
		high = maxf(high, walk_height(at))
		low = minf(low, walk_height(at))
		var edge := (track.center_at(at) - center) * side + track.width_at(at) + walk_width(at)
		setback = maxf(setback, edge)
	setback += 0.22
	var base := _at(d, side * setback, high + 0.05)
	var basis := Basis(Vector3.UP, -side * PI * 0.5)
	batch.frame = Transform3D(basis, base)
	var floors := 2 + variant % 4
	var floor_height := 2.05 + (variant % 3) * 0.15
	var height := floors * floor_height + 0.4
	var foundation := high - low + 0.52
	var half := frontage * 0.5
	var tint := PLASTER[variant]
	batch.box("stone", STONE, Vector3(0, -foundation * 0.5, -depth * 0.5), Vector3(frontage, foundation, depth))
	batch.box("plaster", tint, Vector3(0, height * 0.5, -depth * 0.5), Vector3(frontage, height, depth))
	batch.box("stone", TRIM, Vector3(0, 0.20, -depth * 0.5), Vector3(frontage + 0.16, 0.40, depth + 0.20))
	for side_x: float in [-1.0, 1.0]:
		var border := side_x * (half - 0.16)
		batch.box("stone", tint.lerp(TRIM, 0.58), Vector3(border, height * 0.5, 0.036), Vector3(0.29, height, 0.14))
		if variant % 2 == 0:
			batch.box("iron", IRON, Vector3(border - side_x * 0.25, height * 0.5, 0.14), Vector3(0.06, height, 0.08))
	var bays := 3 if frontage < 11.0 else 4
	var spacing := frontage / float(bays + 1)
	for floor_index: int in range(floors):
		var y := float(floor_index) * floor_height
		if floor_index == 1 or variant % 3 == 0:
			batch.box("stone", TRIM, Vector3(0, y + floor_height - 0.09, 0.08), Vector3(frontage + 0.16, 0.15, 0.25))
		for bay: int in range(bays):
			var x := spacing * float(bay + 1) - half
			var doorway := floor_index == 0 and bay == bays / 2
			var shop := floor_index == 0 and sector in [1, 4] and variant % 3 == 0
			var width := 0.56 if doorway or shop else 0.38 + float(variant % 3) * 0.065
			var pane := WARM.darkened(0.45) if (bay + floor_index + variant) % 5 == 0 else GLASS
			_arch_window(Vector3(x, y + (0.10 if doorway else 0.49), 0.09), width,
				1.16 if doorway else 0.76, WOOD if doorway else pane, not doorway and not shop and variant % 3 != 0)
			if floor_index == 1 and (variant + bay) % 3 == 0:
				_balcony(x, y + 0.33, width * 2.6)
			if shop and not doorway:
				_awning(x, 1.85, width * 2.7, tint.darkened(0.28))
	var steps := ceili((base.y - walk_height(d)) / 0.15)
	if steps > 0:
		for index: int in range(steps):
			batch.box("stone", STONE, Vector3(0, -0.13 - float(index) * 0.15, 0.28 + float(index) * 0.24),
				Vector3(1.68, 0.26, 0.32))
	_roof(half, depth, height, variant)
	_camera_wall(base + basis * Vector3(0, height * 0.5, -depth * 0.5), Vector3(frontage, height, depth), basis)
	batch.frame = Transform3D.IDENTITY

func _arch_window(at: Vector3, radius: float, spring: float, pane: Color, shutters: bool) -> void:
	var is_door := spring > 1.0
	var kind := "wood" if is_door else "glass"
	batch.box(kind, pane, at + Vector3(0, spring * 0.5, -0.015), Vector3(radius * 2.0, spring, 0.09))
	for side: float in [-1.0, 1.0]:
		batch.box("stone", TRIM, at + Vector3(side * (radius + 0.064), spring * 0.5, 0.025), Vector3(0.13, spring, 0.16))
		if shutters:
			var shutter := at + Vector3(side * (radius + 0.27), spring * 0.59, 0.01)
			batch.box("wood", Color("#516b5c"), shutter, Vector3(0.27, spring * 1.22, 0.075))
			for slat: int in range(3):
				var center := shutter + Vector3(0, (slat - 1) * 0.19, 0.039)
				batch.quad("wood", Color("#344f47"), center + Vector3(-0.115, -0.011, 0),
					center + Vector3(-0.115, 0.011, 0), center + Vector3(0.115, 0.011, 0), center + Vector3(0.115, -0.011, 0))

	var hub := at + Vector3.UP * spring
	for index: int in range(8):
		var start := PI * float(index) / 8.0
		var finish := PI * float(index + 1) / 8.0
		var a := Vector3(cos(start), sin(start), 0)
		var b := Vector3(cos(finish), sin(finish), 0)
		batch.quad(kind, pane, hub, hub + b * radius, hub + a * radius, hub + a * radius)
		var front := hub + Vector3.BACK * 0.12
		var tint := TRIM.lerp(STONE, float(index % 2) * 0.24)
		batch.quad("stone", tint, front + b * radius, front + b * (radius + 0.14),
			front + a * (radius + 0.14), front + a * radius)
		batch.quad("stone", tint.darkened(0.12), hub + b * radius, front + b * radius, front + a * radius, hub + a * radius)

	batch.box("stone", TRIM, at + Vector3(0, -0.035, 0.055), Vector3(radius * 2.0 + 0.36, 0.13, 0.27))
	if not is_door:
		batch.box("iron", IRON.lightened(0.18), at + Vector3(0, spring * 0.54, 0.055), Vector3(0.047, spring * 1.08, 0.05))
		batch.box("iron", IRON.lightened(0.18), at + Vector3(0, spring * 0.65, 0.055), Vector3(radius * 2.0, 0.045, 0.05))

func _balcony(x: float, y: float, width: float) -> void:
	batch.box("stone", STONE, Vector3(x, y, 0.34), Vector3(width + 0.25, 0.17, 0.71))
	batch.box("iron", IRON, Vector3(x, y + 0.58, 0.67), Vector3(width, 0.06, 0.06))
	for index: int in range(7):
		var px := x + (float(index) / 6.0 - 0.5) * width
		batch.box("iron", IRON, Vector3(px, y + 0.32, 0.67), Vector3(0.042, 0.52, 0.044))
	for end: float in [-0.5, 0.5]:
		batch.box("iron", IRON, Vector3(x + end * width, y + 0.58, 0.35), Vector3(0.06, 0.06, 0.64))

func _awning(x: float, y: float, width: float, color: Color) -> void:
	for index: int in range(7):
		var a := x + width * (float(index) / 7.0 - 0.5)
		var b := a + width / 7.0
		var tint := color if index % 2 == 0 else TRIM
		batch.quad("plaster", tint, Vector3(a,y,0.05), Vector3(b,y,0.05), Vector3(b,y-0.30,0.85), Vector3(a,y-0.30,0.85))
		batch.box("plaster", tint, Vector3((a + b) * 0.5, y - 0.36, 0.85), Vector3(width / 7.0, 0.13, 0.045))

func _roof(half: float, depth: float, y: float, variant: int) -> void:
	var rise := 1.14 + float(variant % 4) * 0.18
	var eave := half + 0.24
	var ridge := half * 0.62
	var front_left := Vector3(-eave, y, 0.32)
	var front_right := Vector3(eave, y, 0.32)
	var back_left := Vector3(-eave, y, -depth - 0.32)
	var back_right := Vector3(eave, y, -depth - 0.32)
	var a := Vector3(-ridge, y + rise, -depth * 0.5)
	var b := Vector3(ridge, y + rise, -depth * 0.5)
	var terracotta := Color("#985947").lerp(Color("#b67252"), float(variant) / 8.0)
	batch.quad("tile", terracotta, front_right, front_left, a, b)
	batch.quad("tile", terracotta.darkened(0.12), back_left, back_right, b, a)
	batch.quad("tile", terracotta, back_right, front_right, b, b)
	batch.quad("tile", terracotta, front_left, back_left, a, a)
	batch.box("stone", TRIM, Vector3(0, y - 0.07, -depth * 0.5), Vector3(eave * 2.0, 0.19, depth + 0.57))
	batch.box("iron", IRON, Vector3(0, y - 0.16, 0.32), Vector3(eave * 2.0, 0.09, 0.11))
	batch.box("tile", terracotta.darkened(0.16), (a + b) * 0.5, Vector3(ridge * 2.0 + 0.08, 0.12, 0.17))
	var chimney := Vector3(half * (0.48 if variant % 2 == 0 else -0.5), y + rise, -depth * 0.39)
	batch.box("stone", STONE.darkened(0.09), chimney, Vector3(0.60, 1.45, 0.50))
	batch.box("tile", terracotta, chimney + Vector3.UP * 0.74, Vector3(0.86, 0.17, 0.74))

func _camera_wall(at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	body.transform = Transform3D(basis, at)
	var geometry := BoxShape3D.new()
	geometry.size = size
	var shape := CollisionShape3D.new()
	shape.shape = geometry
	body.add_child(shape)
	add_child(body)

func _build_landmarks() -> void:
	_bridge_deck()
	batch.flush(self, masonry, "DepartureBridge")
	for d: float in [51.0, 62.0, 76.0, 92.0, 100.0, 115.0, 131.0]:
		for side: float in [-1.0, 1.0]:
			_lantern(d, side * (track.width_at(d) + 1.0))
			if int(d) % 2 == 0:
				_tree(d + 1.3, side * (track.width_at(d + 1.3) + walk_width(d + 1.3) - 0.9))
				_bench(d - 1.7, side * (track.width_at(d - 1.7) + 2.7))
	_fountain(80.0)
	_vault(89.5, 1.63, 2.25, 1.0, 4.8, -4.05)
	_vault(106.0, 1.55, 2.15, 1.15, 3.2, -4.3)
	batch.flush(self, masonry, "Campo")
	for d: float in [153.0, 161.0, 171.0, 182.0]:
		_vault(d, 4.95, 3.0, 2.7, 4.4)
		for side: float in [-1.0, 1.0]:
			_lantern(d, side * 5.35)
	batch.flush(self, masonry, "Portico")
	for d: float in [219.0, 234.0, 247.0, 260.0, 274.0, 294.0, 309.0, 328.0, 345.0, 366.0, 382.0]:
		for side: float in [-1.0, 1.0]:
			var pole := _at(d, side * (track.width_at(d) + 0.26), walk_height(d))
			batch.box("wood", WOOD, pole + Vector3.UP * 0.70, Vector3(0.18, 1.70, 0.18))
			for y: float in [0.64, 0.91]:
				batch.box("plaster", Color("#bf7968"), pole + Vector3.UP * y, Vector3(0.19, 0.13, 0.19))
			if int(d) % 2 == 0:
				_lantern(d, side * (track.width_at(d) + 1.5))
	_vault(239.0, 5.05, 3.15, 2.45, 4.0)
	_vault(378.0, 5.05, 2.8, 2.6, 3.5)
	_vault(399.0, 6.85, 2.55, 2.5, 3.3)
	_vault(546.0, 7.80, 3.0, 2.7, 4.0)
	for d: float in [412.0, 423.0, 436.0, 450.0, 466.0, 482.0, 499.0, 516.0, 534.0]:
		for side: float in [-1.0, 1.0]:
			_lantern(d, side * (track.width_at(d) + 1.0))
	_harbor_walk()
	_final_canal()
	batch.flush(self, masonry, "CanalCrossings")
	for d: float in [570.0, 582.0, 593.0, 605.0, 616.0, 626.0, 637.0, 648.0]:
		for side: float in [-1.0, 1.0]:
			_lantern(d, side * (track.width_at(d) + 0.7))
			_tree(d + 2.2, side * (track.width_at(d + 2.2) + 2.4))
	batch.flush(self, masonry, "HistoricQuarter")
	for d: float in [662.0, 680.0, 696.0, 718.0, 736.0, 756.0, 771.0, 788.0, 815.0]:
		for side: float in [-1.0, 1.0]:
			_lantern(d, side * (track.width_at(d) + 1.25))
			if d < 788.0:
				_ice_fins(d, side)
	_finish_portal()
	batch.flush(self, masonry, "GlacierFinale")

func _harbor_walk() -> void:
	var decking := Color("#94644a")
	for d: int in range(409, 543):
		var from := float(d)
		var to := from + 1.0
		var a := track.point(from, -7.65) + Vector3.UP * 0.025
		var b := track.point(from, -4.1) + Vector3.UP * 0.025
		var c := track.point(to, -4.1) + Vector3.UP * 0.025
		var e := track.point(to, -7.65) + Vector3.UP * 0.025
		batch.quad("wood", decking.lightened(float(d % 4) * 0.035), a, e, c, b)
		if d % 4 == 0:
			batch.box("wood", WOOD, a + Vector3.UP * 0.40, Vector3(0.18, 0.84, 0.18))
		if d % 24 == 0:
			batch.flush(self, masonry, "HarborQuay")

func _final_canal() -> void:
	var canal := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(46.0, (Track.FINAL_GAP_END - Track.FINAL_GAP_START) * Track.LONG_SCALE + 0.10)
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/materials/water.gdshader")
	plane.material = material
	canal.mesh = plane
	var midpoint := float(Track.FINAL_GAP_START + Track.FINAL_GAP_END) * 0.5
	canal.position = track.point(midpoint) - Vector3.UP * 1.5
	add_child(canal)

func _bridge_deck() -> void:
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(140, 28)
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/materials/water.gdshader")
	plane.material = material
	water.mesh = plane
	water.position = _at(16.5, 0, track.height_at(16.5) - 3.4)
	add_child(water)
	for index: int in range(-4, 32):
		var d := float(index)
		for side: float in [-1.0, 1.0]:
			var a := _at(d, side * 5.55, walk_height(d))
			var b := _at(d + 1.0, side * 5.55, walk_height(d + 1.0))
			var drop := 1.2 if d < 8.0 or d > 25.0 else 0.55 + pow((d - 16.5) / 9.0, 2.0) * 2.6
			var next_drop := 1.2 if d + 1.0 < 8.0 or d + 1.0 > 25.0 else 0.55 + pow((d + 1.0 - 16.5) / 9.0, 2.0) * 2.6
			var p := Vector3(side * 0.20, 0, 0)
			batch.quad("stone", STONE, a + p - Vector3.UP * drop, b + p - Vector3.UP * next_drop, b + p, a + p)
			batch.quad("stone", STONE, a - p - Vector3.UP * drop, a - p, b - p, b - p - Vector3.UP * next_drop)

			batch.quad("stone", TRIM, a + Vector3(-0.25, 0.9, 0), b + Vector3(-0.25, 0.9, 0),
				b + Vector3(0.25, 0.9, 0), a + Vector3(0.25, 0.9, 0))
			batch.quad("stone", TRIM, a + Vector3(-0.25, 0.72, 0), b + Vector3(-0.25, 0.72, 0),
				b + Vector3(-0.25, 0.9, 0), a + Vector3(-0.25, 0.9, 0))
			batch.quad("stone", TRIM, b + Vector3(0.25, 0.72, 0), a + Vector3(0.25, 0.72, 0),
				a + Vector3(0.25, 0.9, 0), b + Vector3(0.25, 0.9, 0))
			for t: float in [0.22, 0.67]:
				batch.box("stone", TRIM, a.lerp(b, t) + Vector3.UP * 0.43, Vector3(0.20, 0.88, 0.16))
			if index % 8 == 0:
				batch.box("stone", STONE, a + Vector3.UP * 0.47, Vector3(0.56, 0.97, 0.46))
				_lantern(d, side * 5.55)
		if index % 2 == 0:
			var p := track.point(d)
			batch.box("stone", STONE.darkened(0.07), p + Vector3.UP * 0.035, Vector3(8.05, 0.07, 0.22))

func _vault(d: float, half: float, spring: float, rise: float, depth: float, offset := 0.0) -> void:
	var base := track.point(d, offset)
	var vault_top := spring + rise + 0.85
	var skew := track.tangent_at(d).x
	for side: float in [-1.0, 1.0]:
		var at := base + Vector3(side * (half + 0.50), spring * 0.5 - 0.18, 0)
		batch.box("stone", STONE, at, Vector3(0.94, spring + 0.75, depth))
		batch.box("stone", TRIM, at + Vector3.UP * (spring * 0.5), Vector3(1.03, 0.20, depth + 0.15))
		_camera_wall(at, Vector3(0.94, spring + 0.75, depth))
	for index: int in range(16):
		var start := PI * float(index) / 16.0
		var end := PI * float(index + 1) / 16.0
		var p := Vector3(cos(start) * half, spring + sin(start) * rise, 0)
		var q := Vector3(cos(end) * half, spring + sin(end) * rise, 0)
		var color := STONE.lerp(TRIM, 0.15 + float(index % 3) * 0.20)
		var front := Vector3(0, 0, depth * 0.5)
		var rear := -front
		var p_top := Vector3(p.x, vault_top, 0)
		var q_top := Vector3(q.x, vault_top, 0)
		batch.quad("stone", color, base + p + front, base + q + front, base + q_top + front, base + p_top + front)
		batch.quad("stone", color, base + q + rear, base + p + rear, base + p_top + rear, base + q_top + rear)
		batch.quad("stone", color.darkened(0.16), base + p + rear, base + q + rear, base + q + front, base + p + front)
		var collider_top := maxf(p.y, q.y)
		_camera_wall(base + Vector3((p.x + q.x) * 0.5, (vault_top + collider_top) * 0.5, 0),
			Vector3(maxf(absf(p.x - q.x), 0.1), vault_top - collider_top, depth))
	batch.box("stone", TRIM, base + Vector3(skew * 0.2, vault_top + 0.08, 0), Vector3(half * 2.0 + 1.96, 0.24, depth + 0.22))
	for side: float in [-1.0, 1.0]:
		for index: int in range(-6, 7):
			batch.box("stone", TRIM, base + Vector3(index * 0.81, vault_top + 0.49, side * (depth * 0.5 + 0.07)), Vector3(0.14, 0.84, 0.16))
		batch.box("stone", TRIM, base + Vector3(0, vault_top + 0.95, side * (depth * 0.5 + 0.07)), Vector3(half * 2.0 + 1.96, 0.20, 0.24))
		batch.box("light", WARM, base + Vector3(side * (half - 0.40), spring * 0.77, 0), Vector3(0.19, 0.38, 0.22))
	if d == 161.0 or d == 171.0:
		var lamp := OmniLight3D.new()
		lamp.position = base + Vector3.UP * (spring + 0.9)
		lamp.omni_range = 8.0
		lamp.light_color = WARM
		lamp.light_energy = 0.63
		add_child(lamp)

func _lantern(d: float, offset: float) -> void:
	var at := _at(d, offset, walk_height(d))
	batch.box("stone", STONE, at + Vector3.UP * 0.11, Vector3(0.34, 0.22, 0.34))
	batch.box("iron", IRON, at + Vector3.UP * 1.24, Vector3(0.092, 2.38, 0.092))
	batch.box("light", WARM, at + Vector3.UP * 2.44, Vector3(0.25, 0.34, 0.25))
	for x: float in [-0.12, 0.12]:
		for z: float in [-0.12, 0.12]:
			batch.box("iron", IRON, at + Vector3(x, 2.44, z), Vector3(0.034, 0.39, 0.034))
	batch.box("iron", IRON, at + Vector3.UP * 2.24, Vector3(0.34, 0.065, 0.34))
	batch.box("iron", IRON, at + Vector3.UP * 2.65, Vector3(0.37, 0.09, 0.37))
	batch.box("iron", IRON, at + Vector3.UP * 2.72, Vector3(0.19, 0.08, 0.19))

func _tree(d: float, offset: float) -> void:
	var at := _at(d, offset, walk_height(d))
	batch.box("wood", WOOD, at + Vector3.UP * 1.4, Vector3(0.22, 2.8, 0.22))
	for index: int in range(8):
		var angle := TAU * float(index) / 8.0 + d
		var from := at + Vector3.UP * (1.5 + index * 0.16)
		var to := from + Vector3(cos(angle) * 0.86, 0.89, sin(angle) * 0.86)
		var saved := batch.frame
		batch.frame = Transform3D(Basis(Vector3.UP, -angle), from)
		batch.beam("wood", WOOD, Vector3.ZERO, Vector3(0.86, 0.89, 0), 0.083, 0.08)
		batch.frame = saved
		batch.box("snow", SNOW.darkened(0.10), to, Vector3(0.36, 0.12, 0.32))
	batch.box("stone", STONE, at + Vector3.UP * 0.09, Vector3(0.87, 0.18, 0.87))

func _bench(d: float, offset: float) -> void:
	var at := _at(d, offset, walk_height(d))
	for side: float in [-1.0, 1.0]:
		batch.box("iron", IRON, at + Vector3(0, 0.24, side * 0.66), Vector3(0.44, 0.48, 0.10))
	for index: int in range(4):
		batch.box("wood", WOOD, at + Vector3(index * 0.11 - 0.17, 0.49, 0), Vector3(0.10, 0.06, 1.66))
	for index: int in range(3):
		batch.box("wood", WOOD, at + Vector3(signf(offset) * 0.23, 0.64 + 0.13 * index, 0), Vector3(0.05, 0.11, 1.66))

func _fountain(d: float) -> void:
	var at := _at(d, 8.4, walk_height(d))
	for index: int in range(12):
		var a := TAU * float(index) / 12.0
		var b := TAU * float(index + 1) / 12.0
		var u := Vector3(cos(a), 0, sin(a))
		var v := Vector3(cos(b), 0, sin(b))
		batch.quad("stone", STONE, at + u * 1.19 - Vector3.UP * 0.40, at + v * 1.19 - Vector3.UP * 0.40,
			at + v * 1.19 + Vector3.UP * 0.54, at + u * 1.19 + Vector3.UP * 0.54)
		batch.quad("stone", TRIM, at + u * 1.19 + Vector3.UP * 0.54, at + v * 1.19 + Vector3.UP * 0.54,
			at + v * 0.96 + Vector3.UP * 0.54, at + u * 0.96 + Vector3.UP * 0.54)
		batch.quad("glass", Color("#618e9e"), at + Vector3.UP * 0.39, at + u * 0.99 + Vector3.UP * 0.39,
			at + v * 0.99 + Vector3.UP * 0.39, at + v * 0.99 + Vector3.UP * 0.39)
	batch.box("stone", TRIM, at + Vector3.UP * 0.55, Vector3(0.48, 1.10, 0.48))
	batch.box("stone", STONE, at + Vector3.UP * 1.11, Vector3(0.70, 0.18, 0.70))

func _ice_fins(d: float, side: float) -> void:
	for index: int in range(4):
		var at := _at(d + index * 1.06, side * (track.width_at(d + index * 1.06) + 1.63 + rng.randf_range(0.0, 0.5)), walk_height(d) - 0.30)
		var height := rng.randf_range(0.75, 2.5)
		var tip := at + Vector3(side * 0.26, height, -0.14)
		var a := at + Vector3(-0.38, 0, -0.32)
		var b := at + Vector3(0.38, 0, -0.32)
		var c := at + Vector3(0.23, 0, 0.37)
		var e := at + Vector3(-0.39, 0, 0.37)
		batch.quad("glass", Color("#6897b2"), a, b, tip, tip)
		batch.quad("glass", Color("#7badc4"), b, c, tip, tip)
		batch.quad("glass", Color("#9cc7d8"), c, e, tip, tip)
		batch.quad("glass", Color("#7eacbe"), e, a, tip, tip)

func _finish_portal() -> void:
	_vault(Track.LENGTH, 5.04, 3.55, 2.12, 1.65)
	for lane: int in range(14):
		for row: int in range(2):
			var offset := (float(lane) - 6.5) * 0.56
			var d := Track.LENGTH - 0.22 + float(row) * 0.28
			var color := Color("#e9dbc4") if (lane + row) % 2 == 0 else Color("#3f6277")
			batch.box("stone", color, track.point(d, offset) + Vector3.UP * 0.035, Vector3(0.56, 0.06, 0.42))
	for side: float in [-1.0, 1.0]:
		var p := track.point(Track.LENGTH, side * 4.95)
		batch.box("light", WARM, p + Vector3(0, 3.03, 0.92), Vector3(0.57, 0.37, 0.10))
