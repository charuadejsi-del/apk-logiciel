extends Node3D
## Venise 01 « Le Pont des cloches »: bell tower at the start (rings at the start and again far
## behind the rider), a red-flag gondola under the start bridge (the same boat races later in
## the harbour), and a snow-laden awning that sheds its snow to reveal the hidden passage.
signal cue(key: String)

const Gondola = preload("res://assets/models/gondola.glb")
const AWNING_D := 89.0
const AWNING_TRIGGER := 64.0
const BELL_AGAIN := 230.0

var track
var rider
var bell: AudioStreamPlayer3D
var start_boat: Node3D
var canvas: Node3D
var slab: MeshInstance3D
var curtain: MeshInstance3D
var flakes: GPUParticles3D
var shed_clock := -1.0
var rang_start := false
var rang_again := false
var curtain_rest := Vector3.ZERO
var slab_rest := Vector3.ZERO

func build(geometry, player, harbor_rival: Node3D) -> void:
	track = geometry
	rider = player
	_tower()
	start_boat = Gondola.instantiate() as Node3D
	add_child(start_boat)
	_flag(start_boat)
	if harbor_rival != null:
		_flag(harbor_rival)
	_awning()

func _mat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

func _box(root: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = at
	mesh.material_override = _mat(color)
	root.add_child(mesh)
	return mesh

func _tower() -> void:
	var tower := Node3D.new()
	tower.position = track.point(3.0, 10.5) + Vector3.DOWN * 0.6
	add_child(tower)
	_box(tower, Vector3(3.2, 15.0, 3.2), Vector3(0, 7.5, 0), Color("#a5604a"))
	_box(tower, Vector3(3.6, 0.4, 3.6), Vector3(0, 15.2, 0), Color("#e3d6bd"))
	for side: Vector3 in [Vector3(1.61, 0, 0), Vector3(-1.61, 0, 0), Vector3(0, 0, 1.61), Vector3(0, 0, -1.61)]:
		var open := _box(tower, Vector3(0.06 if side.x != 0.0 else 1.4, 2.0, 1.4 if side.x != 0.0 else 0.06), side + Vector3.UP * 16.6, Color("#1d2430"))
		open.material_override = _mat(Color("#1d2430"))
	_box(tower, Vector3(3.6, 0.4, 3.6), Vector3(0, 17.8, 0), Color("#e3d6bd"))
	var bell_mesh := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.25
	cone.bottom_radius = 0.6
	cone.height = 0.9
	bell_mesh.mesh = cone
	bell_mesh.material_override = _mat(Color("#b8862f"), 0.25)
	bell_mesh.position = Vector3(0, 16.6, 0)
	tower.add_child(bell_mesh)
	var roof := MeshInstance3D.new()
	var spire := CylinderMesh.new()
	spire.top_radius = 0.0
	spire.bottom_radius = 2.3
	spire.height = 4.5
	spire.radial_segments = 4
	roof.mesh = spire
	roof.material_override = _mat(Color("#5f8f6f"))
	roof.position = Vector3(0, 20.3, 0)
	roof.rotation.y = PI * 0.25
	tower.add_child(roof)
	_box(tower, Vector3(3.3, 0.25, 3.3), Vector3(0, 18.1, 0), Color("#e6eef4"))
	bell = AudioStreamPlayer3D.new()
	bell.position = Vector3(0, 16.6, 0)
	bell.unit_size = 22.0
	bell.max_distance = 600.0
	bell.attenuation_filter_cutoff_hz = 2500.0
	bell.attenuation_filter_db = -12.0
	tower.add_child(bell)

func _flag(root: Node3D) -> void:
	_box(root, Vector3(0.05, 1.6, 0.05), Vector3(0, 1.0, 1.1), Color("#3a2a20"))
	var cloth := _box(root, Vector3(0.04, 0.42, 0.62), Vector3(0, 1.55, 1.42), Color("#e2483d"))
	cloth.material_override = _mat(Color("#e2483d"), 0.35)

func _awning() -> void:
	# Over the hidden passage on the left of the snowy square (the side lane at d 91-101).
	canvas = Node3D.new()
	var inner: Vector3 = track.point(AWNING_D, -2.35)
	var outer: Vector3 = track.point(AWNING_D, -track.width_at(AWNING_D) - 0.2)
	var mid: Vector3 = (inner + outer) * 0.5
	canvas.position = mid + Vector3.UP * 2.7
	add_child(canvas)
	var span: float = absf(outer.x - inner.x)
	for x: float in [inner.x, outer.x]:
		_box(self, Vector3(0.12, 2.8, 0.12), Vector3(x, mid.y + 1.4, mid.z - 0.7), Color("#4a3426"))
		_box(self, Vector3(0.12, 2.8, 0.12), Vector3(x, mid.y + 1.4, mid.z + 0.7), Color("#4a3426"))
	var cloth := _box(canvas, Vector3(span + 0.3, 0.06, 1.7), Vector3.ZERO, Color("#b5473a"))
	for k: int in range(4):
		_box(canvas, Vector3(span / 8.0, 0.065, 1.71), Vector3(-span * 0.5 + span * (0.125 + 0.25 * k), 0.0, 0.0), Color("#efe4cf"))
	slab = _box(canvas, Vector3(span + 0.1, 0.42, 1.6), Vector3(0, 0.24, 0), Color("#eef4f8"))
	slab_rest = slab.position
	# The snow curtain hangs from the front edge and hides the passage entrance.
	curtain = _box(canvas, Vector3(span, 2.5, 0.22), Vector3(0, -1.3, 0.85), Color("#e4eef4"))
	curtain_rest = curtain.position
	flakes = GPUParticles3D.new()
	flakes.amount = 70
	flakes.lifetime = 1.4
	flakes.one_shot = true
	flakes.emitting = false
	flakes.explosiveness = 0.6
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(span * 0.5, 0.2, 0.8)
	motion.direction = Vector3(-0.4, -1, 0)
	motion.spread = 35.0
	motion.initial_velocity_min = 0.5
	motion.initial_velocity_max = 2.2
	motion.gravity = Vector3(0, -3.0, 0)
	motion.scale_min = 0.5
	motion.scale_max = 1.2
	flakes.process_material = motion
	var fleck := SphereMesh.new()
	fleck.radius = 0.06
	fleck.height = 0.12
	fleck.radial_segments = 4
	fleck.rings = 2
	fleck.material = _mat(Color("#ffffff"))
	flakes.draw_pass_1 = fleck
	flakes.position = Vector3(0, 0.4, 0)
	canvas.add_child(flakes)

func race_started() -> void:
	if not rang_start and bell.stream != null:
		rang_start = true
		bell.play()
		cue.emit("bell")

func idle(seconds: float) -> void:
	# The gondola glides under the start bridge (seen from the deck during the countdown).
	var water: Vector3 = track.point(16.5) - Vector3.UP * 3.35
	var t := fposmod(seconds, 16.0) / 16.0
	start_boat.position = water + Vector3(lerpf(-34.0, 34.0, t), 0.03 * sin(seconds * 8.0), -2.5)
	start_boat.rotation.y = -PI * 0.5

func update(delta: float, elapsed: float, distance: float) -> void:
	idle(elapsed + 9.0)
	if not rang_again and distance >= BELL_AGAIN and bell.stream != null:
		rang_again = true
		bell.play()
	if shed_clock < 0.0 and distance >= AWNING_TRIGGER:
		shed_clock = 0.0
		flakes.restart()
		flakes.emitting = true
		cue.emit("snow")
	if shed_clock >= 0.0 and shed_clock < 1.4:
		shed_clock += delta
		# Cloth sags, then the load slides off to the outer side and the curtain falls.
		var sag := sin(clampf(shed_clock / 0.35, 0.0, 1.0) * PI) * 0.12
		canvas.rotation.z = -sag
		var slide := smoothstep(0.25, 0.9, shed_clock)
		slab.position = slab_rest + Vector3(-slide * 3.2, -slide * slide * 2.6, 0)
		slab.rotation.z = slide * 0.9
		var fall := smoothstep(0.15, 0.75, shed_clock)
		curtain.scale = Vector3(1.0, maxf(0.02, 1.0 - fall), 1.0)
		curtain.position = curtain_rest + Vector3(0, -fall * 1.25, 0)
		if shed_clock >= 1.3:
			curtain.visible = false

func revealed() -> bool:
	return shed_clock >= 0.8
