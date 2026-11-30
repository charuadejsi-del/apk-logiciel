extends Node3D
## Track-side challenges use crossing tests at fixed physics ticks.
signal skill(points: int, message: String)

const Track = preload("res://scripts/gameplay/track_geometry.gd")
const Sled = preload("res://scripts/gameplay/sled_controller.gd")
const Gondola = preload("res://assets/models/gondola.glb")

const RACE_START := 418.0
const RACE_FINISH := 524.0
const RAFT_AT := 451.0
const GOLD_RING := 462.0
const ICE_RING := 809.0
const RAFT_LANE := 4.5

var track: Track
var rider: Sled
var rival: Node3D
var raft: Node3D
var gold: MeshInstance3D
var ice: MeshInstance3D
var previous := 2.0
var rival_clock := -1.0
var rival_won := false
var race_done := false
var raft_taken := false
var harbor_ring := false
var final_ring := false
var pending_reward := false
var passed_rings := 0
var rival_beaten := false

func build(geometry: Track, player: Sled) -> void:
	track = geometry
	rider = player
	rival = Gondola.instantiate() as Node3D
	rival.position = track.point(RACE_START, 6.85) + Vector3.UP * 0.10
	add_child(rival)
	raft = Node3D.new()
	raft.position = track.point(RAFT_AT, RAFT_LANE) + Vector3.UP * 0.05
	add_child(raft)
	for index: int in range(8):
		_box(raft, Vector3(2.55, 0.12, 0.52), Vector3(0.0, 0.0, (index - 3.5) * 0.52), Color("#986a43"))
	for side: float in [-1.0, 1.0]:
		_box(raft, Vector3(0.19, 0.12, 4.16), Vector3(side * 1.12, 0.08, 0.0), Color("#ffd37a"))
	_box(raft, Vector3(2.54, 0.10, 0.20), Vector3(0, 0.11, -1.8), Color("#ffd37a"))
	gold = _ring(GOLD_RING, RAFT_LANE, 2.68, Color("#ffba38"))
	ice = _ring(ICE_RING, 0.0, 5.18, Color("#a9efff"))
	_board("RÉGATE", RACE_START + 1.0, 0.0, Color("#71f6dc"))
	_board("QUAI", 435.0, -5.5, Color("#71f6dc"))
	_board("SAUT", RAFT_AT - 4.5, RAFT_LANE, Color("#ffe2a0"))

func update(delta: float, elapsed: float, distance: float) -> void:
	if rider.ended:
		return
	if absf(distance - RAFT_AT) < 44.0:
		raft.position = track.point(RAFT_AT, RAFT_LANE + sin(elapsed * 1.55) * 0.63)
		raft.position.y += 0.09 + sin(elapsed * 2.4) * 0.048
		raft.rotation.z = sin(elapsed * 1.55) * 0.04
	if previous < RACE_START and distance >= RACE_START and rival_clock < 0.0:
		rival_clock = 0.0
	if rival_clock >= 0.0 and not race_done:
		rival_clock += delta
		var current := minf(RACE_FINISH + 6.0, RACE_START + rival_clock * 26.5 / Track.LONG_SCALE)
		rival.position = track.point(current, 6.8 + sin(rival_clock * 1.5) * 0.28) + Vector3.UP * 0.10
		var tangent := track.tangent_at(current)
		rival.rotation.y = atan2(-tangent.x, -tangent.z)
		rival_won = current >= RACE_FINISH
	if rider.crash_time <= 0.0 and distance > previous and distance - previous < 3.0:
		_crossings(distance)
	previous = distance

func _crossings(distance: float) -> void:
	if not raft_taken and previous < RAFT_AT + 0.1 and distance >= RAFT_AT - 0.7:
		if absf(rider.position.x - raft.position.x) < 1.03 and rider.position.y < raft.position.y + 1.15:
			raft_taken = true
			rider.launch(false)
			skill.emit(80, "SAUT DU RADEAU")
	if raft_taken and not harbor_ring and previous < GOLD_RING and distance >= GOLD_RING and _inside(gold):
		harbor_ring = true
		pending_reward = true
		passed_rings += 1
		skill.emit(120, "ANNEAU D’OR")
	if not final_ring and previous < ICE_RING and distance >= ICE_RING and _inside(ice):
		final_ring = true
		passed_rings += 1
		skill.emit(150, "ANNEAU DE GLACE")
	if not race_done and rival_clock >= 0.0 and previous < RACE_FINISH and distance >= RACE_FINISH:
		race_done = true
		rival_beaten = not rival_won
		if rival_beaten:
			skill.emit(250, "GONDOLE DEVANCÉE")

func landed() -> bool:
	if not pending_reward:
		return false
	pending_reward = false
	rider.award_turbo()
	skill.emit(200, "ATTERRISSAGE • TURBO")
	return true

func recovered() -> void:
	pending_reward = false
	if not harbor_ring:
		raft_taken = false
	previous = track.distance_at(rider.position.z)

func _inside(ring: Node3D) -> bool:
	return Vector2(rider.position.x, rider.position.y).distance_to(Vector2(ring.position.x, ring.position.y)) < 1.28

func _ring(d: float, x: float, y: float, color: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 1.28
	mesh.outer_radius = 1.49
	mesh.rings = 26
	mesh.ring_segments = 8
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material(color, 0.55)
	instance.rotation.x = PI * 0.5
	instance.position = track.point(d, x) + Vector3.UP * y
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance

func _board(label: String, d: float, x: float, color: Color) -> void:
	var board := Label3D.new()
	board.text = label
	board.font_size = 50
	board.pixel_size = 0.014
	board.outline_size = 12
	board.modulate = color
	board.position = track.point(d, x) + Vector3.UP * 2.75
	board.visibility_range_end = 53.0
	add_child(board)

func _box(root: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = _material(color, 0.05)
	instance.position = at
	root.add_child(instance)

func _material(color: Color, glow: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = glow > 0.0
	material.emission = color.darkened(0.47)
	material.emission_energy_multiplier = glow
	return material
