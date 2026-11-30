extends Node3D
## 3D half of the opening, built from the game's own Venice 01 scene.
## 0.8-2.2 s: a stone arch whose opening has the proportions of the logo's golden arch sits on
## the canal; the camera dollies so the 3D opening matches the zooming logo on screen, then
## passes through the vault's shadow. 2.2-3.5 s: out at water level, a gondola crosses a lantern
## reflection with the snowy city behind. 3.5 s on: stable framing with a slow drift (menu).
const Track = preload("res://scripts/gameplay/track_geometry.gd")
const Sled = preload("res://scripts/gameplay/sled_controller.gd")
const Gondola = preload("res://assets/models/gondola.glb")
const Batch = preload("res://scripts/venice/masonry_batch.gd")
const SHOT_2 := 2.2
const SHOT_3 := 3.5
const SETTLE := 4.6
const DURATION := 5.0
const CUT := SHOT_3
## Logo opening (artwork px): radius 72, legs reach 54 px below the spring line.
const ARCH_RADIUS := 4.0
const ARCH_LEGS := 3.0
const ARCH_DEPTH := 4.6
const ARCH_BAND := 1.45
const FOV := 62.0

var track: Track
var player: Sled
var camera: Camera3D
var boat: Node3D
var oar: Node3D
var lamp: OmniLight3D
var streak: MeshInstance3D
var water := Vector3.ZERO
var arch := Vector3.ZERO
var lantern_at := Vector3.ZERO
## Set by the logo each frame: apparent opening radius on screen, in canvas units.
var logo_radius := 0.0

func build(geometry: Track, rider: Sled, view: Camera3D, masonry: ShaderMaterial = null, ids: Dictionary = {}) -> void:
	track = geometry
	player = rider
	camera = view
	water = track.point(16.5) - Vector3.UP * 3.35
	arch = Vector3(track.center_at(16.5) + 36.0, water.y + ARCH_LEGS, water.z)
	var batch := Batch.new()
	batch.material_ids = ids if not ids.is_empty() else {"stone": 0, "plaster": 1, "tile": 2, "wood": 3, "iron": 4, "glass": 5, "light": 6, "snow": 7}
	_arch_bridge(batch)
	_canal_city(batch)
	var material := masonry
	if material == null:
		material = ShaderMaterial.new()
		material.shader = preload("res://assets/materials/venice_masonry.gdshader")
	batch.flush(self, material, "OpeningCity")
	# More canal water so the view through the arch never ends in the void.
	var plane := PlaneMesh.new()
	plane.size = Vector2(120.0, 30.0)
	var canal := MeshInstance3D.new()
	canal.mesh = plane
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://assets/materials/water.gdshader")
	canal.material_override = wet
	canal.position = Vector3(arch.x + 20.0, water.y, water.z)
	add_child(canal)
	boat = Gondola.instantiate() as Node3D
	add_child(boat)
	oar = Node3D.new()
	boat.add_child(oar)
	_gondolier(boat)
	lantern_at = Vector3(arch.x - 16.0, water.y + 2.3, water.z - 6.6)
	_lantern()

func _arch_bridge(batch: Batch) -> void:
	var warm_top := Color("#f6dcae")
	var warm_low := Color("#d48a66")
	var wall := Color("#a89e8d")
	for face: float in [-1.0, 1.0]:
		var x := arch.x + face * ARCH_DEPTH * 0.5
		# Voussoir band in the logo's warm gradient.
		for k: int in range(18):
			var a := PI * float(k) / 18.0
			var b := PI * float(k + 1) / 18.0
			var t := absf(0.5 - (float(k) + 0.5) / 18.0) * 2.0
			var tint := warm_top.lerp(warm_low, t * 0.75)
			var p := Vector3(0, sin(a), cos(a))
			var q := Vector3(0, sin(b), cos(b))
			var inner_p := arch + p * ARCH_RADIUS
			var inner_q := arch + q * ARCH_RADIUS
			var outer_p := arch + p * (ARCH_RADIUS + ARCH_BAND)
			var outer_q := arch + q * (ARCH_RADIUS + ARCH_BAND)
			inner_p.x = x
			inner_q.x = x
			outer_p.x = x
			outer_q.x = x
			batch.quad("plaster", tint, inner_p, outer_p, outer_q, inner_q)
			batch.quad("plaster", tint, inner_q, outer_q, outer_p, inner_p)
			if k % 3 == 1:
				var joint := (inner_p + outer_p) * 0.5 + Vector3(face * 0.03, 0, 0)
				batch.box("stone", Color("#a35f4a"), joint, Vector3(0.04, ARCH_BAND * 0.7, 0.12))
		for side: float in [-1.0, 1.0]:
			var leg := Vector3(x + face * 0.02, water.y + ARCH_LEGS * 0.5 - 0.4, arch.z + side * (ARCH_RADIUS + ARCH_BAND * 0.5))
			batch.box("plaster", warm_low, leg, Vector3(0.08, ARCH_LEGS + 0.8, ARCH_BAND))
	# Vault soffit, in shadow when the camera passes through.
	for k: int in range(18):
		var a := PI * float(k) / 18.0
		var b := PI * float(k + 1) / 18.0
		var p := arch + Vector3(0, sin(a), cos(a)) * ARCH_RADIUS
		var q := arch + Vector3(0, sin(b), cos(b)) * ARCH_RADIUS
		var half := Vector3(ARCH_DEPTH * 0.5, 0, 0)
		batch.quad("stone", Color("#5f5a52"), p - half, q - half, q + half, p + half)
		batch.quad("stone", Color("#5f5a52"), p + half, q + half, q - half, p - half)
	for side: float in [-1.0, 1.0]:
		batch.box("stone", Color("#5f5a52"), Vector3(arch.x, water.y + ARCH_LEGS * 0.5 - 0.4, arch.z + side * (ARCH_RADIUS + 0.05)), Vector3(ARCH_DEPTH, ARCH_LEGS + 0.8, 0.1))
	# Spandrels, piers, deck and snowy parapets.
	var top := arch.y + ARCH_RADIUS + ARCH_BAND
	for side: float in [-1.0, 1.0]:
		var pier_center := arch.z + side * (ARCH_RADIUS + ARCH_BAND + 4.0)
		batch.box("stone", wall, Vector3(arch.x, (water.y - 0.6 + top) * 0.5, pier_center), Vector3(ARCH_DEPTH, top - water.y + 0.6, 8.0))
		for k: int in range(10):
			var a := PI * 0.5 * float(k) / 10.0
			var y := arch.y + sin(a) * (ARCH_RADIUS + ARCH_BAND)
			var z := arch.z + side * cos(a) * (ARCH_RADIUS + ARCH_BAND)
			var fill := top - y
			if fill > 0.05:
				batch.box("stone", wall, Vector3(arch.x, y + fill * 0.5, z + side * 0.35), Vector3(ARCH_DEPTH - 0.04, fill, 0.8))
	var span := 2.0 * (ARCH_RADIUS + ARCH_BAND) + 16.0
	batch.box("stone", Color("#cdb897"), Vector3(arch.x, top + 0.18, arch.z), Vector3(ARCH_DEPTH + 0.3, 0.36, span))
	for side: float in [-1.0, 1.0]:
		batch.box("stone", Color("#cdb897"), Vector3(arch.x + side * (ARCH_DEPTH * 0.5 - 0.15), top + 0.85, arch.z), Vector3(0.3, 1.0, span))
		batch.box("snow", Color("#e3edf3"), Vector3(arch.x + side * (ARCH_DEPTH * 0.5 - 0.15), top + 1.4, arch.z), Vector3(0.42, 0.12, span))

func _canal_city(batch: Batch) -> void:
	# Houses rise straight from the water on both banks, snow on cornices and roofs.
	var plaster: Array[Color] = [Color("#c88168"), Color("#d2ac76"), Color("#91a8a3"), Color("#c59b8a"), Color("#d1bf99"), Color("#b47a72")]
	var index := 0
	for side: float in [-1.0, 1.0]:
		var x := track.center_at(16.5) + 9.0
		while x < arch.x + 40.0:
			if x + 10.0 > arch.x - ARCH_DEPTH and x < arch.x + ARCH_DEPTH:
				x = arch.x + ARCH_DEPTH
				continue
			var width := 7.5 + float(index % 3) * 1.6
			var height := 7.0 + float((index * 7) % 5) * 1.4
			var face_z := water.z + side * 7.2
			var center := Vector3(x + width * 0.5, water.y - 0.8 + (height + 0.8) * 0.5, face_z + side * 3.5)
			var tint := plaster[index % plaster.size()]
			batch.box("stone", Color("#8f8778"), Vector3(center.x, water.y + 0.2, face_z + side * 3.45), Vector3(width, 2.0, 7.1))
			batch.box("plaster", tint, center, Vector3(width, height + 0.8, 7.0))
			for floor_index: int in range(int(height / 2.3)):
				var y := water.y + 1.6 + float(floor_index) * 2.3
				batch.box("snow", Color("#e6eef4"), Vector3(center.x, y + 1.15, face_z - side * 0.05), Vector3(width + 0.2, 0.12, 0.4))
				for bay: int in range(3):
					var wx := x + width * (0.25 + 0.25 * float(bay))
					var pane := Color("#38536a") if (bay + floor_index + index) % 4 else Color("#8a6a3a")
					batch.box("glass", pane, Vector3(wx, y + 0.45, face_z - side * 0.02), Vector3(0.7, 1.1, 0.08))
			batch.box("tile", Color("#985947"), Vector3(center.x, water.y + height + 0.2, center.z), Vector3(width + 0.4, 0.5, 7.4))
			batch.box("snow", Color("#eaf1f6"), Vector3(center.x, water.y + height + 0.55, center.z), Vector3(width + 0.3, 0.25, 7.2))
			x += width + 0.3
			index += 1

func _gondolier(root: Node3D) -> void:
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("#1d2b3a")
	var stripes := StandardMaterial3D.new()
	stripes.albedo_color = Color("#f2efe6")
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("#e8b48c")
	for part: Array in [[Vector3(0.36, 0.7, 0.26), Vector3(0, 0.75, -1.1), stripes], [Vector3(0.3, 0.6, 0.22), Vector3(0, 0.2, -1.1), cloth],
			[Vector3(0.22, 0.24, 0.22), Vector3(0, 1.25, -1.1), skin], [Vector3(0.34, 0.06, 0.34), Vector3(0, 1.4, -1.1), cloth]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		mesh.mesh = box
		mesh.position = part[1]
		mesh.material_override = part[2]
		root.add_child(mesh)
	var pole := MeshInstance3D.new()
	var stick := BoxMesh.new()
	stick.size = Vector3(0.05, 2.6, 0.05)
	pole.mesh = stick
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#6b4a2e")
	pole.material_override = wood
	pole.position = Vector3(0.25, 0.6, -1.0)
	pole.rotation.z = 0.5
	oar.add_child(pole)

func _lantern() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#ffc47b")
	glow.emission_enabled = true
	glow.emission = Color("#ffb45e")
	glow.emission_energy_multiplier = 2.4
	var head := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.34, 0.44, 0.34)
	head.mesh = box
	head.material_override = glow
	head.position = lantern_at
	add_child(head)
	var post := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.1, 2.4, 0.1)
	post.mesh = bar
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#394855")
	post.material_override = iron
	post.position = lantern_at - Vector3.UP * 1.3
	add_child(post)
	lamp = OmniLight3D.new()
	lamp.position = lantern_at + Vector3(0.0, 0.2, 0.8)
	lamp.omni_range = 9.0
	lamp.light_color = Color("#ffb86b")
	lamp.light_energy = 1.6
	add_child(lamp)
	streak = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.55, 9.0)
	streak.mesh = plane
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.albedo_color = Color(1.0, 0.62, 0.25, 0.55)
	streak.material_override = shine
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streak.rotation.y = PI * 0.5
	streak.position = Vector3(lantern_at.x + 4.5, water.y + 0.06, water.z - 3.6)
	add_child(streak)

func _focal() -> float:
	var height := camera.get_viewport().get_visible_rect().size.y if camera.is_inside_tree() else 960.0
	return height * 0.5 / tan(deg_to_rad(FOV) * 0.5)

func pose(seconds: float) -> void:
	# The gondola crosses the lantern reflection, gliding toward the arch.
	var glide := smoothstep(1.4, 6.0, seconds)
	boat.position = Vector3(arch.x - 30.0 + glide * 19.0, water.y + 0.025 * sin(seconds * 9.0), water.z - 3.6)
	boat.rotation.y = PI * 0.5
	streak.scale = Vector3(1.0 + 0.08 * sin(seconds * 7.0), 1.0, 1.0)
	player.position = track.point(4.0) + Vector3.UP * 0.65
	camera.fov = FOV
	var forward := Vector3(-1, 0, 0)
	if seconds < SHOT_2:
		# Dolly matched to the logo zoom, then through the vault's shadow.
		var front := arch.x + ARCH_DEPTH * 0.5
		var distance := clampf(ARCH_RADIUS * _focal() / maxf(logo_radius, 1.0), 0.0, 60.0)
		var x := front + distance
		x = lerpf(x, arch.x - ARCH_DEPTH * 0.5 - 0.4, smoothstep(1.85, SHOT_2, seconds))
		camera.position = Vector3(x, arch.y, arch.z)
		camera.look_at(camera.position + forward, Vector3.UP)
		return
	if seconds < SHOT_3:
		var t := (seconds - SHOT_2) / (SHOT_3 - SHOT_2)
		var e := t * t * (3.0 - 2.0 * t)
		var start := Vector3(arch.x - ARCH_DEPTH * 0.5 - 0.4, arch.y, arch.z)
		camera.position = start.lerp(_rest(0.0), e)
		camera.fov = lerpf(FOV, 68.0, e)
		var aim := (_focus() - camera.position).normalized()
		camera.look_at(camera.position + forward.lerp(aim, e), Vector3.UP)
		return
	camera.fov = 68.0
	camera.position = _rest(seconds - SHOT_3)
	camera.look_at(_focus(), Vector3.UP)

func _rest(drift_time: float) -> Vector3:
	var drift := sin(drift_time * 0.21) * 0.8
	return Vector3(arch.x - 7.0, water.y + 0.8 + smoothstep(0.0, 1.1, drift_time) * 0.4, arch.z + 0.8 + drift)

func _focus() -> Vector3:
	return Vector3(track.center_at(16.5) + 3.0, water.y + 3.4, water.z - 0.8)

func raise_oar(amount: float) -> void:
	oar.rotation.z = -amount * 1.1

func finish() -> void:
	player.visual.scale = Vector3.ONE
	player.visual.rotation.x = 0.0
	player.visual.rotation.z = 0.0
