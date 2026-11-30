extends Node3D
## Three authored shots rendered with the game's own Venice 01 meshes (portrait framing):
## 1. low over the canal, a gondola bow cuts a lantern's warm reflection toward the bridge arch;
## 2. the camera slips under the bridge and turns to reveal the winter city;
## 3. the rider at the top of the start grips the tube and leans into the descent.
const Track = preload("res://scripts/gameplay/track_geometry.gd")
const Sled = preload("res://scripts/gameplay/sled_controller.gd")
const Gondola = preload("res://assets/models/gondola.glb")
const SHOT_2 := 1.5
const SHOT_3 := 3.0
const SETTLE := 4.6
const DURATION := 5.4
const CUT := SHOT_3

var track: Track
var player: Sled
var camera: Camera3D
var boat: Node3D
var spray: GPUParticles3D
var lamp: OmniLight3D
var streak: MeshInstance3D
var water := Vector3.ZERO
var lantern_at := Vector3.ZERO

func build(geometry: Track, rider: Sled, view: Camera3D) -> void:
	track = geometry
	player = rider
	camera = view
	water = track.point(16.5) - Vector3.UP * 3.35
	boat = Gondola.instantiate() as Node3D
	boat.rotation.y = -PI * 0.5
	add_child(boat)
	# Lantern on the quay wall next to the arch, its light and its reflection on the water.
	lantern_at = water + Vector3(7.6, 2.1, 5.2)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#ffc47b")
	glow.emission_enabled = true
	glow.emission = Color("#ffb45e")
	glow.emission_energy_multiplier = 2.4
	var head := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.32, 0.42, 0.32)
	head.mesh = box
	head.material_override = glow
	head.position = lantern_at
	add_child(head)
	var post := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.1, 2.2, 0.1)
	post.mesh = bar
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#394855")
	post.material_override = iron
	post.position = lantern_at - Vector3.UP * 1.25
	add_child(post)
	lamp = OmniLight3D.new()
	lamp.position = lantern_at + Vector3(-0.4, 0.2, -0.6)
	lamp.omni_range = 9.0
	lamp.light_color = Color("#ffb86b")
	lamp.light_energy = 1.6
	add_child(lamp)
	streak = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.9, 7.0)
	streak.mesh = plane
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.albedo_color = Color(1.0, 0.62, 0.25, 0.55)
	streak.material_override = shine
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streak.position = Vector3(lantern_at.x - 0.2, water.y + 0.06, lantern_at.z - 3.4)
	add_child(streak)
	_arch_ring()
	spray = GPUParticles3D.new()
	spray.amount = 32
	spray.lifetime = 0.34
	spray.one_shot = true
	spray.emitting = false
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.spread = 64.0
	motion.initial_velocity_min = 1.5
	motion.initial_velocity_max = 4.6
	motion.gravity = Vector3(0, -8.0, 0)
	motion.scale_min = 0.22
	motion.scale_max = 0.78
	spray.process_material = motion
	var fleck := SphereMesh.new()
	fleck.radius = 0.095
	fleck.height = 0.19
	fleck.radial_segments = 6
	fleck.rings = 3
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#d8f6ff")
	fleck.material = material
	spray.draw_pass_1 = fleck
	add_child(spray)

## Light voussoirs that outline the bridge's existing curved soffit, so the arch reads at a glance.
func _arch_ring() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("#d8c8a8")
	var block := BoxMesh.new()
	block.size = Vector3(0.62, 0.42, 0.95)
	block.material = stone
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = block
	var transforms: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var d := 8.0
		while d <= 25.0:
			var drop := 0.55 + pow((d - 16.5) / 9.0, 2.0) * 2.6
			var walk := track.point(d, 5.55).y + 0.20
			var at := Vector3(track.center_at(d) + side * 5.78, walk - drop - 0.12, -d * Track.LONG_SCALE)
			var slope := (d - 16.5) / 9.0 * 2.6 * 2.0 / 9.0 / Track.LONG_SCALE
			transforms.append(Transform3D(Basis(Vector3.RIGHT, atan(slope)), at))
			d += 0.62
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var ring := MultiMeshInstance3D.new()
	ring.multimesh = mm
	add_child(ring)

func pose(seconds: float) -> void:
	# The gondola glides toward the arch during the first two shots.
	var glide := smoothstep(0.0, SHOT_3, seconds)
	boat.position = water + Vector3(15.5 - glide * 17.0, 0.025 * sin(seconds * 9.0), 4.4)
	streak.scale = Vector3(1.0 + 0.08 * sin(seconds * 7.0), 1.0, 1.0)
	if seconds < SHOT_2:
		var t := seconds / SHOT_2
		camera.fov = 56.0
		# Low lens just above the water, trailing the bow, aimed at the arch.
		camera.position = water + Vector3(20.5 - t * 5.0, 0.55 + t * 0.15, 6.3 - t * 0.6)
		camera.look_at(water + Vector3(-1.0, 1.6, 0.4), Vector3.UP)
		player.position = track.point(4.0) + Vector3.UP * 0.65
		return
	if seconds < SHOT_3:
		var t := (seconds - SHOT_2) / (SHOT_3 - SHOT_2)
		var ease := t * t * (3.0 - 2.0 * t)
		camera.fov = lerpf(58.0, 68.0, ease)
		# Through the shadow under the deck, then rise above the quay and turn to the city.
		var p1 := water + Vector3(8.0, 1.0, 0.6)
		var p2 := water + Vector3(-9.0, 1.15, 0.6)
		var p3 := track.point(23.0, -7.2) + Vector3.UP * 2.4
		var p4 := track.point(32.0, -1.5) + Vector3.UP * 5.0
		if t < 0.5:
			camera.position = p1.lerp(p2, smoothstep(0.0, 0.5, t))
		elif t < 0.75:
			camera.position = p2.lerp(p3, smoothstep(0.5, 0.75, t))
		else:
			camera.position = p3.lerp(p4, smoothstep(0.75, 1.0, t))
		var ahead := water + Vector3(-22.0, 1.4, 0.0)
		var city := track.point(80.0, 0.0) + Vector3.UP * 3.5
		camera.look_at(ahead.lerp(city, smoothstep(0.3, 0.85, t)), Vector3.UP)
		player.position = track.point(4.0) + Vector3.UP * 0.65
		return
	# Shot 3: the rider at the start, stabilised before the menu appears.
	var t := clampf((seconds - SHOT_3) / (SETTLE - SHOT_3), 0.0, 1.0)
	var ease := t * t * (3.0 - 2.0 * t)
	var d := 4.0 + ease * 1.2
	player.position = track.point(d) + Vector3.UP * 0.65
	var tangent := track.tangent_at(d)
	player.visual.rotation.y = atan2(-tangent.x, -tangent.z)
	# Grip adjustment (small rock), then a forward lean toward the slope.
	var grip := sin(clampf((seconds - SHOT_3) / 0.7, 0.0, 1.0) * PI * 2.0) * 0.07
	player.visual.rotation.z = grip
	player.visual.rotation.x = -0.20 * smoothstep(SHOT_3 + 0.7, SETTLE, seconds)
	player.visual.scale = Vector3.ONE * (1.0 - 0.04 * sin(clampf((seconds - SHOT_3 - 0.7) / 0.5, 0.0, 1.0) * PI))
	camera.fov = lerpf(62.0, 64.0, ease)
	var from := track.point(d + 3.2, 3.4) + Vector3.UP * 1.6
	var to := track.point(d + 4.6, 2.2) + Vector3.UP * 1.25
	camera.position = from.lerp(to, ease)
	camera.look_at(player.position + Vector3.UP * 0.55 + (track.point(d - 10.0) - player.position) * 0.12, Vector3.UP)
	if seconds > SHOT_3 + 1.0 and seconds < SHOT_3 + 1.2 and not spray.emitting:
		spray.position = player.position + Vector3(0.0, -0.4, 0.3)
		spray.restart()
		spray.emitting = true

func finish() -> void:
	player.visual.scale = Vector3.ONE
	player.visual.rotation.x = 0.0
	player.visual.rotation.z = 0.0
