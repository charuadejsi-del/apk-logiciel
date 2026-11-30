extends Node3D
## Track-side events for Venice 02-05. Same interface as res://scripts/venice/harbor.gd so the
## shared level loop treats both alike: update(), landed(), recovered(), skill signal.
signal skill(points: int, message: String)

const Gondola = preload("res://assets/models/gondola.glb")
const Track = preload("res://scripts/gameplay/track_geometry.gd")

var track
var rider
var data: Dictionary
var previous := 2.0
var rival: Node3D
var rival_clock := -1.0
var rival_at := 0.0
var rival_won := false
var race_done := false
var rival_beaten := false
var wake_used := false
var cart: AnimatableBody3D
var cart_from := 0.0
var cart_to := 0.0
var cart_clock := -1.0
var gates: Array = []
var gates_passed := 0
var ring: MeshInstance3D
var final_ring := false
var passed_rings := 0
var pending_reward := false
var gallery_clean := false
var gallery_entered := false
var gallery_failed := false

func build(geometry, player, stage: Dictionary) -> void:
	track = geometry
	rider = player
	data = stage
	if data.has("rival"):
		var r: Array = data["rival"]
		rival = Gondola.instantiate() as Node3D
		rival.scale = Vector3.ONE * 1.08
		add_child(rival)
		_flag(rival, Color("#e2483d"))
		rival_at = float(r[0]) + float(r[4])
		_place_rival(0.0)
		_board("RÉGATE", float(r[0]) - 4.0, 0.0, Color("#71f6dc"))
	if data.has("cart"):
		var c: Array = data["cart"]
		cart = AnimatableBody3D.new()
		cart.sync_to_physics = false
		cart_from = float(c[1])
		cart_to = float(c[2])
		cart.position = track.point(float(c[0]), cart_from)
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.5, 1.0, 1.3)
		var hit := CollisionShape3D.new()
		hit.shape = shape
		hit.position.y = 0.55
		cart.add_child(hit)
		cart.add_to_group("hazards")
		_cart_art(cart)
		add_child(cart)
	for g: Array in data.get("lantern_gates", []):
		var lamp := _ring(float(g[0]), float(g[1]), 1.55, Color("#ffc47b"), 1.05)
		gates.append([float(g[0]), lamp, false])
	if data.has("final_ring"):
		var f: Array = data["final_ring"]
		ring = _ring(float(f[0]), float(f[1]), float(f[2]), Color("#a9efff"), 1.25)

func goal_total() -> int:
	return gates.size()

func update(delta: float, elapsed: float, distance: float) -> void:
	if rider.ended:
		return
	if rival != null:
		_update_rival(delta, distance)
	if cart != null:
		var c: Array = data["cart"]
		if cart_clock < 0.0 and distance >= float(c[0]) - float(c[3]):
			cart_clock = 0.0
		if cart_clock >= 0.0 and cart_clock < 3.0:
			cart_clock += delta
			var t := smoothstep(0.0, 2.6, cart_clock)
			cart.position = track.point(float(c[0]), lerpf(cart_from, cart_to, t))
			cart.rotation.y = sin(cart_clock * 6.0) * 0.03 * (1.0 - t)
	if data.has("gallery"):
		var gallery: Array = data["gallery"]
		var inside: bool = distance >= float(gallery[0]) and distance <= float(gallery[1]) and rider.position.x < track.center_at(distance) - 2.6
		if inside:
			gallery_entered = true
		if gallery_entered and not gallery_clean and not gallery_failed and distance > float(gallery[1]):
			gallery_clean = true
			skill.emit(220, "GALERIE PARFAITE")
	if rider.crash_time <= 0.0 and distance > previous and distance - previous < 3.0:
		_crossings(distance)
	previous = distance

func _update_rival(delta: float, distance: float) -> void:
	var r: Array = data["rival"]
	if previous < float(r[0]) and distance >= float(r[0]) and rival_clock < 0.0:
		rival_clock = 0.0
	if rival_clock >= 0.0 and not race_done:
		rival_clock += delta
		rival_at = minf(float(r[1]) + 8.0, rival_at + delta * float(r[3]) / Track.LONG_SCALE)
		rival_won = rival_won or rival_at >= float(r[1])
	_place_rival(rival_clock)
	# Wake: right behind the rival the water is pushed forward.
	if not wake_used and rival_clock > 0.0 and rider.water_mode and rider.crash_time <= 0.0:
		var gap: float = rival_at - distance
		var side: float = absf(rider.position.x - rival.position.x)
		if gap > 0.8 and gap < 6.0 and side < 1.4:
			wake_used = true
			rider.award_turbo()
			skill.emit(160, "DANS LE SILLAGE • TURBO")

func _place_rival(clock: float) -> void:
	var r: Array = data["rival"]
	var lane := float(r[2]) + sin(clock * 1.4) * 0.30
	rival.position = track.point(rival_at, lane) + Vector3.UP * 0.10
	var tangent: Vector3 = track.tangent_at(rival_at)
	rival.rotation.y = atan2(-tangent.x, -tangent.z)

func _crossings(distance: float) -> void:
	for gate: Array in gates:
		if not gate[2] and previous < gate[0] and distance >= gate[0]:
			var lamp: MeshInstance3D = gate[1]
			if Vector2(rider.position.x, rider.position.y).distance_to(Vector2(lamp.position.x, lamp.position.y)) < 1.55:
				gate[2] = true
				gates_passed += 1
				skill.emit(90, "LANTERNE %d/%d" % [gates_passed, gates.size()])
	if ring != null and not final_ring and previous < (data["final_ring"] as Array)[0] and distance >= (data["final_ring"] as Array)[0]:
		if Vector2(rider.position.x, rider.position.y).distance_to(Vector2(ring.position.x, ring.position.y)) < 1.6:
			final_ring = true
			passed_rings += 1
			pending_reward = true
			skill.emit(200, "SAUT FINAL")
	if rival != null and not race_done and rival_clock >= 0.0 and previous < (data["rival"] as Array)[1] and distance >= (data["rival"] as Array)[1]:
		race_done = true
		rival_beaten = not rival_won
		skill.emit(300 if rival_beaten else 0, "RÉGATE GAGNÉE" if rival_beaten else "RÉGATE PERDUE")

func landed() -> bool:
	if not pending_reward:
		return false
	pending_reward = false
	skill.emit(150, "RÉCEPTION PARFAITE")
	return true

func recovered() -> void:
	pending_reward = false
	if gallery_entered and not gallery_clean:
		gallery_failed = true
	previous = track.distance_at(rider.position.z)

func _material(color: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = glow > 0.0
	m.emission = color
	m.emission_energy_multiplier = glow
	return m

func _ring(d: float, x: float, y: float, color: Color, radius: float) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius * 0.86
	mesh.outer_radius = radius
	mesh.rings = 24
	mesh.ring_segments = 6
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material(color, 1.1)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = track.point(d, x) + Vector3.UP * y
	node.rotation.x = PI * 0.5
	var tangent: Vector3 = track.tangent_at(d)
	node.rotation.y = atan2(-tangent.x, -tangent.z)
	add_child(node)
	return node

func _flag(root: Node3D, color: Color) -> void:
	var pole := MeshInstance3D.new()
	var stick := CylinderMesh.new()
	stick.top_radius = 0.03
	stick.bottom_radius = 0.03
	stick.height = 1.6
	pole.mesh = stick
	pole.material_override = _material(Color("#3a2a20"), 0.0)
	pole.position = Vector3(0, 1.0, 1.1)
	root.add_child(pole)
	var cloth := MeshInstance3D.new()
	var quad := BoxMesh.new()
	quad.size = Vector3(0.04, 0.42, 0.62)
	cloth.mesh = quad
	cloth.material_override = _material(color, 0.35)
	cloth.position = Vector3(0, 1.55, 1.42)
	root.add_child(cloth)

func _cart_art(root: Node3D) -> void:
	var wood := _material(Color("#8a5a37"), 0.0)
	var cloth := _material(Color("#c9443a"), 0.0)
	for part: Array in [[Vector3(1.5, 0.55, 1.2), Vector3(0, 0.55, 0), wood],
			[Vector3(1.6, 0.08, 1.3), Vector3(0, 0.86, 0), cloth],
			[Vector3(0.12, 0.5, 0.5), Vector3(-0.8, 0.25, 0.35), wood],
			[Vector3(0.12, 0.5, 0.5), Vector3(0.8, 0.25, 0.35), wood],
			[Vector3(0.12, 0.5, 0.5), Vector3(-0.8, 0.25, -0.35), wood],
			[Vector3(0.12, 0.5, 0.5), Vector3(0.8, 0.25, -0.35), wood],
			[Vector3(0.36, 0.3, 0.36), Vector3(-0.35, 1.05, 0.2), _material(Color("#e9a33c"), 0.0)],
			[Vector3(0.36, 0.3, 0.36), Vector3(0.3, 1.05, -0.2), _material(Color("#6d9b3f"), 0.0)]]:
		var piece := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		piece.mesh = box
		piece.position = part[1]
		piece.material_override = part[2]
		root.add_child(piece)

func _board(label: String, d: float, x: float, color: Color) -> void:
	var board := Label3D.new()
	board.text = label
	board.font_size = 52
	board.pixel_size = 0.012
	board.modulate = color
	board.outline_size = 12
	board.position = track.point(d, x) + Vector3.UP * 3.0
	board.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	board.visibility_range_end = 70.0
	add_child(board)
