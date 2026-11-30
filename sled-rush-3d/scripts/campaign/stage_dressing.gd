extends "res://scripts/venice/streetscape.gd"
## Stage-specific set pieces for Venice 02-05, built with the shared architectural kit so every
## stage keeps the same pavements, facades and batching as Venice 01.

const WATER_SHADER = preload("res://assets/materials/water.gdshader")
const BRICK := Color("#a5604a")
const AWNINGS: Array[Color] = [Color("#c9443a"), Color("#e2a73c"), Color("#2f7d8c"), Color("#6d9b3f"), Color("#8e4f8c")]

var data: Dictionary

func build_stage(geometry, stage: Dictionary) -> void:
	data = stage
	build(geometry)
	rng.seed = 7700 + int(stage["id"])
	match str(stage.get("landmark", "")):
		"rialto": _rialto()
		"regatta": _regatta()
		"lanterns": _lanterns()
		"lagoon": _lagoon()
	_extras()
	_finish_portal()
	batch.flush(self, masonry, "Finish")

## Readability props shared by the signature moments.
func _extras() -> void:
	if data.has("fountain"):
		var f: Array = data["fountain"]
		_fountain_at(float(f[0]), float(f[1]))
		# The two routes meet under a pair of lanterns visible from the fork.
		var join: float = data["gallery"][1] + 4.0
		for x: float in [-2.6, -track.width_at(join)]:
			_lantern(join, x)
		batch.flush(self, masonry, "Fork")
	if data.has("bunting"):
		bunting = Node3D.new()
		add_child(bunting)
		for d: float in data["bunting"]:
			_bunting(d)
	if data.has("rival_vault"):
		var v: Array = data["rival_vault"]
		_vault(float(v[0]), 2.6, 2.6, 1.4, 3.0, float(v[1]))
		batch.flush(self, masonry, "RegattaVault")
	for d: float in data.get("reflections", []):
		var side := -(track.width_at(d) + track.walk_width(d) + 3.0)
		_lantern(d, -(track.width_at(d) + 0.6))
		var streak := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(0.9, 9.0)
		streak.mesh = plane
		var shine := StandardMaterial3D.new()
		shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		shine.albedo_color = Color(1.0, 0.72, 0.28, 1.0)
		streak.material_override = shine
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		streak.position = _at(d, side, walk_height(d) - 0.02)
		streak.rotation.y = PI * 0.5
		add_child(streak)
	if not (data.get("reflections", []) as Array).is_empty():
		var first: float = data["reflections"][0]
		var canal := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(14.0, 50.0)
		canal.mesh = plane
		var wet := ShaderMaterial.new()
		wet.shader = WATER_SHADER
		canal.material_override = wet
		var mid := first + 14.0
		canal.position = _at(mid, -(track.width_at(mid) + track.walk_width(mid) + 8.5), walk_height(mid) - 0.06)
		canal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(canal)
		for d: float in data["reflections"]:
			_lantern(d, -(track.width_at(d) + track.walk_width(d) + 1.2))
		batch.flush(self, masonry, "Reflections")
	if data.has("landing_flags"):
		var lf: Array = data["landing_flags"]
		for side: float in [-1.0, 1.0]:
			var p := track.point(float(lf[0]), float(lf[1]) + side * float(lf[2]))
			batch.box("iron", IRON, p + Vector3.UP * 1.4, Vector3(0.08, 2.8, 0.08))
			batch.quad("plaster", Color("#e2483d"), p + Vector3(0, 2.8, 0), p + Vector3(0, 2.3, 0), p + Vector3(-side * 0.9, 2.55, -0.1), p + Vector3(-side * 0.9, 2.55, -0.1))
			batch.quad("plaster", Color("#e2483d"), p + Vector3(0, 2.3, 0), p + Vector3(0, 2.8, 0), p + Vector3(-side * 0.9, 2.55, -0.1), p + Vector3(-side * 0.9, 2.55, -0.1))
		batch.flush(self, masonry, "LandingFlags")
	if data.get("beacon", false):
		var p := track.point(track.length + 6.0, 0.0)
		batch.box("iron", IRON, p + Vector3.UP * 9.0, Vector3(0.3, 18.0, 0.3))
		batch.box("light", Color("#ffd37a"), p + Vector3.UP * 18.5, Vector3(1.6, 1.6, 1.6))
		batch.flush(self, masonry, "Beacon")

var bunting: Node3D
func _bunting(d: float) -> void:
	var left := track.point(d, -(track.width_at(d) + track.walk_width(d) * 0.6)) + Vector3.UP * 5.2
	var right := track.point(d, track.width_at(d) + track.walk_width(d) * 0.6) + Vector3.UP * 5.2
	var rope := Node3D.new()
	rope.position = (left + right) * 0.5
	bunting.add_child(rope)
	var count := 14
	for k: int in range(count):
		var t := (float(k) + 0.5) / float(count)
		var at := left.lerp(right, t) - rope.position + Vector3.DOWN * sin(PI * t) * 0.8
		var flag := MeshInstance3D.new()
		var tri := PrismMesh.new()
		tri.size = Vector3(0.5, 0.6, 0.02)
		flag.mesh = tri
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = AWNINGS[k % AWNINGS.size()]
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		flag.material_override = cloth
		flag.position = at
		flag.rotation.z = PI
		flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rope.add_child(flag)

func _process(_delta: float) -> void:
	if bunting == null:
		return
	var t := float(Time.get_ticks_msec()) * 0.001
	for i: int in range(bunting.get_child_count()):
		var rope := bunting.get_child(i) as Node3D
		rope.rotation.x = sin(t * 5.3 + i) * 0.12

func _fountain_at(d: float, offset: float) -> void:
	var at := _at(d, offset, track.point(d, offset).y)
	for index: int in range(12):
		var a := TAU * float(index) / 12.0
		var b := TAU * float(index + 1) / 12.0
		var u := Vector3(cos(a), 0, sin(a))
		var v := Vector3(cos(b), 0, sin(b))
		batch.quad("stone", STONE, at + u * 1.25, at + v * 1.25, at + v * 1.25 + Vector3.UP * 0.7, at + u * 1.25 + Vector3.UP * 0.7)
		batch.quad("stone", TRIM, at + u * 1.25 + Vector3.UP * 0.7, at + v * 1.25 + Vector3.UP * 0.7, at + v * 1.0 + Vector3.UP * 0.7, at + u * 1.0 + Vector3.UP * 0.7)
		batch.quad("glass", Color("#618e9e"), at + Vector3.UP * 0.6, at + u * 1.0 + Vector3.UP * 0.6, at + v * 1.0 + Vector3.UP * 0.6, at + v * 1.0 + Vector3.UP * 0.6)
	batch.box("stone", TRIM, at + Vector3.UP * 1.1, Vector3(0.5, 1.6, 0.5))
	batch.box("stone", STONE, at + Vector3.UP * 1.95, Vector3(0.9, 0.2, 0.9))
	batch.box("snow", SNOW, at + Vector3.UP * 2.1, Vector3(0.8, 0.12, 0.8))

# ---------------------------------------------------------------- Venise 02
func _rialto() -> void:
	for section: int in [2, 6]:
		var start: float = track.sector_start(section)
		var stop: float = start + float(track.sections[section][0])
		var d := start + 8.0
		while d < stop - 8.0:
			for side: float in [-1.0, 1.0]:
				if section == 2 and side < 0.0 and d > 186.0 and d < 258.0:
					continue
				_stall(d + rng.randf_range(-1.0, 1.0), side)
			d += rng.randf_range(7.0, 10.0)
		batch.flush(self, masonry, "Market")
	# Covered gallery: a roof and arches above the left lane of the square, pillars are hazards.
	var gallery: Array = data["gallery"]
	var step := 0
	var d := float(gallery[0])
	while d <= float(gallery[1]):
		var left := track.point(d, -track.width_at(d) - 0.3)
		var right := track.point(d, -2.75)
		var mid := (left + right) * 0.5
		var wide := absf(right.x - left.x) + 0.5
		batch.box("tile", Color("#985947"), mid + Vector3.UP * 4.75, Vector3(wide + 0.4, 0.26, 1.58))
		batch.box("stone", TRIM, mid + Vector3.UP * 4.45, Vector3(wide, 0.34, 1.52))
		if step % 6 == 0:
			for x: Vector3 in [left, right]:
				batch.box("stone", STONE, x + Vector3.UP * 2.2, Vector3(0.40, 4.4, 0.40))
				batch.box("stone", TRIM, x + Vector3.UP * 4.0, Vector3(0.62, 0.22, 0.62))
			_lantern(d, -track.width_at(d) - 0.7)
		d += 1.0
		step += 1
	batch.flush(self, masonry, "Gallery")
	for arch: float in [300.0, 330.0, 360.0, 390.0, 800.0, 830.0, 860.0]:
		_vault(arch, track.width_at(arch) + 0.2, 3.2, 1.6, 2.6)
		for side: float in [-1.0, 1.0]:
			_lantern(arch + 4.0, side * (track.width_at(arch + 4.0) + 0.9))
	batch.flush(self, masonry, "Arcades")
	_grand_bridge(track.length - 10.0)

func _stall(d: float, side: float) -> void:
	var edge: float = track.width_at(d) + 1.35
	var at := _at(d, side * edge, walk_height(d))
	var basis := Basis(Vector3.UP, -side * PI * 0.5)
	batch.frame = Transform3D(basis, at)
	var color := AWNINGS[rng.randi_range(0, AWNINGS.size() - 1)]
	batch.box("wood", WOOD, Vector3(0, 0.45, -0.4), Vector3(2.4, 0.9, 1.0))
	for x: float in [-1.15, 1.15]:
		batch.box("wood", WOOD, Vector3(x, 1.2, -0.85), Vector3(0.1, 2.4, 0.1))
		batch.box("wood", WOOD, Vector3(x, 1.0, 0.05), Vector3(0.1, 2.0, 0.1))
	for index: int in range(6):
		var a := -1.3 + 2.6 * float(index) / 6.0
		var b := a + 2.6 / 6.0
		var tint := color if index % 2 == 0 else TRIM.lightened(0.25)
		batch.quad("plaster", tint, Vector3(a, 2.45, -0.95), Vector3(b, 2.45, -0.95), Vector3(b, 2.05, 0.35), Vector3(a, 2.05, 0.35))
	for index: int in range(3):
		var fruit: Color = [Color("#e9a33c"), Color("#c9443a"), Color("#6d9b3f"), Color("#e8d36a")][rng.randi_range(0, 3)]
		batch.box("plaster", fruit, Vector3(-0.75 + index * 0.75, 1.0, -0.35), Vector3(0.55, 0.22, 0.55))
		batch.box("wood", Color("#b98a52"), Vector3(-0.75 + index * 0.75, 0.94, -0.35), Vector3(0.62, 0.12, 0.62))
	batch.box("wood", Color("#b98a52"), Vector3(1.5, 0.25, 0.1), Vector3(0.5, 0.5, 0.5))
	batch.frame = Transform3D.IDENTITY

func _grand_bridge(d: float) -> void:
	# A wide single-span stone bridge over a cross canal, with shops on top, seen at the finish.
	var base := track.point(d, 0.0)
	var span := 26.0
	var rise := 6.5
	for index: int in range(20):
		var a := PI * float(index) / 20.0
		var b := PI * float(index + 1) / 20.0
		var p := Vector3(-cos(a) * span * 0.5, sin(a) * rise + 1.2, 0)
		var q := Vector3(-cos(b) * span * 0.5, sin(b) * rise + 1.2, 0)
		for z: float in [-7.0, 7.0]:
			var off := base + Vector3(-span * 0.5 - 12.0, 0, z)
			batch.quad("stone", Color("#e3d9c6"), off + p, off + q, off + q + Vector3.UP * 2.2, off + p + Vector3.UP * 2.2)
	var top := base + Vector3(-span * 0.5 - 12.0, rise + 3.4, 0)
	for x: int in range(-4, 5):
		batch.box("plaster", Color("#e9e0cc"), top + Vector3(x * 2.6, 0.9, 0), Vector3(2.2, 1.8, 6.0))
		batch.box("tile", Color("#a25a44"), top + Vector3(x * 2.6, 2.0, 0), Vector3(2.4, 0.4, 6.3))
	batch.box("plaster", Color("#efe6d3"), top + Vector3(0, 2.8, 0), Vector3(5.0, 3.6, 6.4))
	batch.box("tile", Color("#a25a44"), top + Vector3(0, 4.8, 0), Vector3(5.6, 0.5, 7.0))
	batch.flush(self, masonry, "GrandBridge")
	_side_water(d, -span - 30.0, 12.0)

# ---------------------------------------------------------------- Venise 03
func _regatta() -> void:
	for value: int in range(60, int(track.length) - 60, 11):
		var d := float(value)
		if not track.is_water(d):
			continue
		for side: float in [-1.0, 1.0]:
			if rng.randf() < 0.55:
				_bricola(d, side * (track.width_at(d) - 0.35))
		if value % 33 == 0:
			_buoy(d, (1.0 if value % 66 == 0 else -1.0) * (track.width_at(d) * 0.55))
		if value % 44 == 0:
			batch.flush(self, masonry, "Regatta")
	batch.flush(self, masonry, "Regatta")
	for bridge: float in data.get("bridges", []):
		_vault(bridge, track.width_at(bridge) + 0.4, 3.4, 2.4, 4.4)
		_vault(bridge + 18.0, track.width_at(bridge + 18.0) + 0.4, 3.2, 2.0, 2.6)
	batch.flush(self, masonry, "Bridges")
	# Dock: stone quay with mooring rings up to the water and a lit ramp marker.
	for dock: Array in data.get("docks", []):
		for value: int in range(int(dock[0]) + 4, int(dock[1]) - 4, 6):
			var d := float(value)
			var side := float(dock[2])
			var x := side * float(dock[3])
			var edge := track.point(d, x) + Vector3.UP * 0.02
			batch.box("stone", TRIM, edge, Vector3(0.36, 0.14, 1.0))
			if value % 12 == 0:
				batch.box("iron", IRON, edge + Vector3(-side * 0.2, -0.18, 0), Vector3(0.08, 0.22, 0.22))
		batch.flush(self, masonry, "Dock")
	for launch: Array in data.get("launch", []):
		for index: int in range(4):
			var p: Vector3 = track.point(float(launch[0]) - 6.0 - index * 2.0, float(launch[1]))
			batch.box("light", Color("#ffd37a"), p + Vector3.UP * 0.5, Vector3(0.8, 0.06, 0.25))
	batch.flush(self, masonry, "LaunchMarks")
	_side_water(track.length * 0.45, 42.0, 70.0)

func _bricola(d: float, offset: float) -> void:
	var at := track.point(d, offset)
	for k: int in range(3):
		var p := at + Vector3(cos(k * 2.1) * 0.22, 0.0, sin(k * 2.1) * 0.22)
		batch.box("wood", WOOD.darkened(0.1), p + Vector3.UP * 1.3, Vector3(0.18, 3.2, 0.18))
	batch.box("iron", IRON, at + Vector3.UP * 2.2, Vector3(0.6, 0.08, 0.6))

func _buoy(d: float, offset: float) -> void:
	var at := track.point(d, offset)
	batch.box("plaster", Color("#e2483d"), at + Vector3.UP * 0.25, Vector3(0.5, 0.5, 0.5))
	batch.box("plaster", Color("#f2efe6"), at + Vector3.UP * 0.55, Vector3(0.4, 0.12, 0.4))
	batch.box("wood", WOOD, at + Vector3.UP * 1.1, Vector3(0.05, 1.1, 0.05))
	batch.box("plaster", Color("#e2a73c"), at + Vector3(0.2, 1.45, 0), Vector3(0.38, 0.26, 0.03))

# ---------------------------------------------------------------- Venise 04
func _lanterns() -> void:
	for porch: Array in data.get("porches", []):
		var center: float = porch[0]
		var side: float = porch[1]
		var half: float = float(porch[2]) * 0.5
		var value := center - half
		while value <= center + half:
			var outer := track.point(value, side * track.width_at(value))
			var inner := track.point(value, side * 2.6)
			var mid := (outer + inner) * 0.5
			var wide := absf(outer.x - inner.x) + 1.2
			batch.box("plaster", PLASTER[int(value) % PLASTER.size()].darkened(0.1), mid + Vector3.UP * 5.6, Vector3(wide, 3.4, 1.55))
			batch.box("stone", TRIM, mid + Vector3.UP * 3.75, Vector3(wide, 0.3, 1.55))
			batch.box("wood", WOOD, mid + Vector3.UP * 3.55, Vector3(wide, 0.12, 0.18))
			if int(value) % 5 == 0:
				batch.box("stone", STONE, inner + Vector3.UP * 1.85, Vector3(0.45, 3.7, 0.45))
				batch.box("stone", STONE, outer + Vector3(side * 0.4, 1.85, 0), Vector3(0.6, 3.7, 0.6))
			value += 1.0
		# Lanterns announce the passage well before the fork.
		for k: int in range(-6, 6):
			var at := center - half + float(k) * 4.0
			_lantern(at, side * (track.width_at(at) + 0.55))
		batch.flush(self, masonry, "Porch")
	# Breathing courtyard: well, benches and bare trees, no traffic.
	var court: float = data.get("courtyard", 0.0)
	if court > 0.0:
		for side: float in [-1.0, 1.0]:
			for k: int in range(-3, 4):
				_tree(court + k * 8.0, side * (track.width_at(court) + 3.6))
				if k % 2 == 0:
					_bench(court + k * 8.0 + 2.0, side * (track.width_at(court) + 1.8))
		_fountain(court)
		batch.flush(self, masonry, "Courtyard")
	for bridge: float in data.get("footbridges", []):
		for side: float in [-1.0, 1.0]:
			for k: int in range(-2, 3):
				var p := track.point(bridge + k * 0.9, side * (track.width_at(bridge) + 0.12))
				batch.box("stone", TRIM, p + Vector3.UP * 0.45, Vector3(0.26, 0.9, 0.9))
			_lantern(bridge - 3.0, side * (track.width_at(bridge) + 0.6))
		_side_water(bridge, 0.0, 6.0)
		batch.flush(self, masonry, "Footbridge")
	for value: int in range(640, 820, 9):
		for side: float in [-1.0, 1.0]:
			_lantern(float(value), side * (track.width_at(float(value)) + 0.5))
	batch.flush(self, masonry, "LanternCanal")
	_glow_lights([440.0, 470.0, 680.0, 760.0, 1000.0])

func _glow_lights(spots: Array) -> void:
	for d: float in spots:
		var lamp := OmniLight3D.new()
		lamp.position = track.point(d, 0.0) + Vector3.UP * 3.0
		lamp.omni_range = 10.0
		lamp.light_color = WARM
		lamp.light_energy = 0.9
		lamp.add_to_group("stage_lamps")
		add_child(lamp)

# ---------------------------------------------------------------- Venise 05
func _lagoon() -> void:
	var level_y := track.height_at(500.0)
	var final_y := track.height_at(track.length) - 1.6
	var split := 905.0 * Track.LONG_SCALE
	for part: Array in [[-150.0, split, level_y - 0.35], [split, track.length * Track.LONG_SCALE + 500.0, final_y]]:
		var lagoon := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(900.0, float(part[1]) - float(part[0]))
		lagoon.mesh = plane
		var water := ShaderMaterial.new()
		water.shader = WATER_SHADER
		lagoon.material_override = water
		lagoon.position = Vector3(-475.0, float(part[2]), -(float(part[0]) + float(part[1])) * 0.5)
		lagoon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lagoon)
	# Distant islands and a bell tower, readable from the bridge at the start.
	for island: Vector3 in [Vector3(-180, 0, -700), Vector3(-260, 0, -1300), Vector3(-120, 0, -1900), Vector3(-320, 0, -2400)]:
		var at := island + Vector3.UP * ((level_y if -island.z < split else final_y) - 0.3)
		batch.box("plaster", Color("#b9a68f"), at + Vector3.UP * 4.0, Vector3(70.0, 8.0, 26.0))
		batch.box("tile", Color("#a25a44"), at + Vector3.UP * 9.0, Vector3(66.0, 2.0, 24.0))
		batch.box("stone", Color("#cdbfa8"), at + Vector3(20, 14.0, 0), Vector3(6.0, 20.0, 6.0))
	var tower := track.point(track.length, -60.0)
	batch.box("stone", BRICK, tower + Vector3.UP * 38.0, Vector3(11.0, 76.0, 11.0))
	batch.box("stone", Color("#e8dcc3"), tower + Vector3.UP * 80.0, Vector3(12.0, 8.0, 12.0))
	batch.quad("tile", Color("#5f8f6f"), tower + Vector3(-6, 84, 6), tower + Vector3(6, 84, 6), tower + Vector3(0, 100, 0), tower + Vector3(0, 100, 0))
	batch.quad("tile", Color("#5f8f6f"), tower + Vector3(6, 84, -6), tower + Vector3(-6, 84, -6), tower + Vector3(0, 100, 0), tower + Vector3(0, 100, 0))
	batch.quad("tile", Color("#4f7f60"), tower + Vector3(6, 84, 6), tower + Vector3(6, 84, -6), tower + Vector3(0, 100, 0), tower + Vector3(0, 100, 0))
	batch.quad("tile", Color("#4f7f60"), tower + Vector3(-6, 84, -6), tower + Vector3(-6, 84, 6), tower + Vector3(0, 100, 0), tower + Vector3(0, 100, 0))
	batch.flush(self, masonry, "Lagoon")
	for value: int in range(440, 870, 13):
		_bricola(float(value), -(track.width_at(float(value)) + 2.5 + float(value % 3)))
	batch.flush(self, masonry, "LagoonPoles")
	for value: int in range(940, int(track.length) - 6, 17):
		for side: float in [-1.0, 1.0]:
			_ice_fins(float(value), side)
			_lantern(float(value), side * (track.width_at(float(value)) + 1.2))
		if value % 51 == 0:
			batch.flush(self, masonry, "IceFinale")
	batch.flush(self, masonry, "IceFinale")
	for launch: Array in data.get("launch", []):
		for index: int in range(4):
			var p: Vector3 = track.point(float(launch[0]) - 6.0 - index * 2.0, float(launch[1]))
			batch.box("light", Color("#ffd37a"), p + Vector3.UP * 0.5, Vector3(0.8, 0.06, 0.25))
	# The final jump's landing is lit so it reads before take-off, including in turbo.
	var route: Array = data["routes"][0]
	for index: int in range(6):
		var p: Vector3 = track.point(float(route[1]) + 20.0 + index * 2.5, 4.4)
		batch.box("light", Color("#a9efff"), p + Vector3.UP * 0.05, Vector3(1.6, 0.04, 0.3))
	batch.flush(self, masonry, "FinalJump")

func _side_water(d: float, offset: float, half_length: float) -> void:
	var canal := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60.0, half_length * 2.0)
	canal.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	canal.material_override = material
	canal.position = track.point(d, offset) + Vector3.DOWN * 1.6
	canal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(canal)
