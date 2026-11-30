extends Node3D
## Track-side events for Venice 02-05. Same interface as res://scripts/venice/harbor.gd so the
## shared level loop treats both alike: update(), landed(), recovered(), skill signal.
signal skill(points: int, message: String)
signal cue(key: String)

const Gondola = preload("res://assets/models/gondola.glb")
const Track = preload("res://scripts/gameplay/track_geometry.gd")
## Wake economy: a clean 1 s hold charges 0.6 s of the existing turbo, twice per race at most.
const WAKE_CHARGE_TIME := 1.0
const WAKE_TURBO := 0.6
const WAKE_MAX := 2
const WAKE_COOLDOWN := 2.0

var track
var rider
var data: Dictionary
var audio_bus := "Master"
var previous := 2.0
var clock := 0.0
# Regatta
var rival: Node3D
var rival_oar: Node3D
var foam: Array[MeshInstance3D] = []
var rival_clock := -1.0
var rival_at := 0.0
var rival_lane := 0.0
var rival_won := false
var race_done := false
var rival_beaten := false
var oar_raise := 0.0
var wake_charge := 0.0
var wake_gains := 0
var wake_cooldown := 0.0
var wake_announced := false
var delivery: AnimatableBody3D
var delivery_at := 0.0
var delivery_active := false
# Market cart (Venice 02)
var cart: AnimatableBody3D
var merchant: Node3D
var cart_clock := -1.0
var rattle: AudioStreamPlayer3D
# Theatre cart with the golden moon (Venice 04)
var moon_cart: AnimatableBody3D
var moon_clock := -1.0
var musicians: AudioStreamPlayer3D
# Collectables and checks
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
		_build_rival()
	if data.has("cart"):
		_build_cart()
	if data.has("moon_cart"):
		_build_moon_cart()
	if data.has("musicians"):
		_build_musicians()
	for g: Array in data.get("lantern_gates", []):
		var lamp := _ring(float(g[0]), float(g[1]), 1.55, Color("#ffc47b"), 1.05)
		gates.append([float(g[0]), lamp, false])
	if data.has("final_ring"):
		var f: Array = data["final_ring"]
		ring = _ring(float(f[0]), float(f[1]), float(f[2]), Color("#a9efff"), 1.25)

func goal_total() -> int:
	return mini(gates.size(), 3)

# ------------------------------------------------------------------ regatta
func _build_rival() -> void:
	var r: Array = data["rival"]
	rival = Gondola.instantiate() as Node3D
	rival.scale = Vector3.ONE * 1.08
	add_child(rival)
	_flag(rival, Color("#e2483d"))
	rival_oar = _gondolier(rival)
	rival_lane = float(r[2])
	rival_at = float(r[0]) + float(r[4])
	if data.get("wake", false):
		# Two foam lines trail the gondola; the zone between them is the wake.
		for side: float in [-0.8, 0.8]:
			var line := MeshInstance3D.new()
			var strip := BoxMesh.new()
			strip.size = Vector3(0.18, 0.02, 7.0)
			line.mesh = strip
			line.material_override = _material(Color("#f1fbff"), 0.6)
			line.position = Vector3(side, 0.04, 4.6)
			line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rival.add_child(line)
			foam.append(line)
	_place_rival(0.0)
	_board("RÉGATE", float(r[0]) - 4.0, 0.0, Color("#71f6dc"))
	for side: float in [-1.0, 1.0]:
		_buoy(float(r[1]), side * (track.width_at(float(r[1])) - 1.0))
	if data.has("delivery"):
		delivery = AnimatableBody3D.new()
		delivery.sync_to_physics = false
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.6, 0.9, 3.6)
		var hit := CollisionShape3D.new()
		hit.shape = shape
		hit.position.y = 0.35
		delivery.add_child(hit)
		delivery.add_to_group("hazards")
		var hull := Gondola.instantiate() as Node3D
		hull.scale = Vector3(1.35, 1.0, 1.15)
		delivery.add_child(hull)
		for k: int in range(3):
			_piece(delivery, Vector3(0.7, 0.55, 0.7), Vector3(0.0, 0.55, -0.9 + k * 0.9), Color("#a0703f"))
		add_child(delivery)
		delivery.position = Vector3(0, -50, 0)

func _update_rival(delta: float, distance: float) -> void:
	var r: Array = data["rival"]
	if previous < float(r[0]) and distance >= float(r[0]) and rival_clock < 0.0:
		rival_clock = 0.0
		if delivery != null:
			delivery_active = true
			delivery_at = rival_at + float((data["delivery"] as Array)[0])
	if rival_clock >= 0.0 and not race_done:
		rival_clock += delta
		rival_at = minf(float(r[1]) + 8.0, rival_at + delta * float(r[3]) / Track.LONG_SCALE)
		rival_won = rival_won or rival_at >= float(r[1])
	if delivery_active:
		delivery_at += delta * float((data["delivery"] as Array)[1]) / Track.LONG_SCALE
		delivery.position = track.point(delivery_at, float(r[2])) + Vector3.UP * 0.08
		var t2: Vector3 = track.tangent_at(delivery_at)
		delivery.rotation.y = atan2(-t2.x, -t2.z)
		if delivery_at > float(r[1]) + 40.0:
			delivery_active = false
	# The rival swings out around the delivery boat, then back into its line.
	var target := float(r[2])
	if delivery_active and delivery_at - rival_at < 22.0 and delivery_at - rival_at > -6.0:
		target = float(r[2]) + 2.6
	rival_lane = move_toward(rival_lane, target, delta * 3.0)
	_place_rival(rival_clock)
	if oar_raise > 0.0 and rival_oar != null:
		rival_oar.rotation.z = -1.1 * minf(oar_raise, 1.0)
		oar_raise += delta * 2.0
	if data.get("wake", false):
		_update_wake(delta, distance)

func _update_wake(delta: float, distance: float) -> void:
	wake_cooldown = maxf(0.0, wake_cooldown - delta)
	var shimmer := 0.4 + 0.25 * sin(clock * 9.0)
	for line: MeshInstance3D in foam:
		(line.material_override as StandardMaterial3D).emission_energy_multiplier = shimmer
	if rival_clock <= 0.0 or race_done or wake_gains >= WAKE_MAX:
		return
	var gap: float = (rival_at - distance) * Track.LONG_SCALE
	var side: float = absf(rider.position.x - rival.position.x)
	var inside: bool = gap > 1.0 and gap < 8.0 and side < 0.95 and rider.water_mode and rider.crash_time <= 0.0
	if inside and wake_cooldown <= 0.0:
		if not wake_announced:
			wake_announced = true
			cue.emit("wake_in")
		wake_charge += delta / WAKE_CHARGE_TIME
		if wake_charge >= 1.0:
			wake_charge = 0.0
			wake_gains += 1
			wake_cooldown = WAKE_COOLDOWN
			rider.add_turbo(WAKE_TURBO)
			cue.emit("wake_gain")
			skill.emit(120, "SILLAGE • TURBO %d/%d" % [wake_gains, WAKE_MAX])
	else:
		wake_charge = maxf(0.0, wake_charge - delta * 1.5)

func _place_rival(t: float) -> void:
	rival.position = track.point(rival_at, rival_lane + sin(t * 1.4) * 0.25) + Vector3.UP * 0.10
	var tangent: Vector3 = track.tangent_at(rival_at)
	rival.rotation.y = atan2(-tangent.x, -tangent.z)

# ------------------------------------------------------------------ market cart
func _build_cart() -> void:
	var c: Array = data["cart"]
	cart = AnimatableBody3D.new()
	cart.sync_to_physics = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.5, 1.0, 1.3)
	var hit := CollisionShape3D.new()
	hit.shape = shape
	hit.position.y = 0.55
	cart.add_child(hit)
	cart.add_to_group("hazards")
	_cart_art(cart)
	merchant = Node3D.new()
	cart.add_child(merchant)
	merchant.position = Vector3(1.3, 0, 0)
	_person(merchant, Color("#3f6b4a"))
	add_child(cart)
	cart.position = track.point(float(c[1]), float(c[2]) + 1.8)
	rattle = AudioStreamPlayer3D.new()
	rattle.unit_size = 6.0
	rattle.max_distance = 70.0
	cart.add_child(rattle)

func cart_progress(t: float) -> Vector3:
	## Returns the cart position for a clock value: pushed out of the shop, then crossing.
	var c: Array = data["cart"]
	var out := smoothstep(0.0, float(c[5]), t)
	var cross := clampf((t - float(c[5])) / float(c[6]), 0.0, 1.0)
	var d := lerpf(float(c[1]), float(c[3]), cross)
	var x := lerpf(float(c[2]) + 1.8, float(c[2]), out)
	x = lerpf(x, float(c[4]), cross)
	return track.point(d, x)

func _update_cart(delta: float, distance: float) -> void:
	var c: Array = data["cart"]
	if cart_clock < 0.0 and distance >= float(c[0]):
		cart_clock = 0.0
		cue.emit("cart")
		if rattle.stream != null:
			rattle.play()
	if cart_clock >= 0.0 and cart_clock < float(c[5]) + float(c[6]) + 0.5:
		cart_clock += delta
		cart.position = cart_progress(cart_clock)
		var moving := cart_clock < float(c[5]) + float(c[6])
		cart.rotation.y = -0.5 + sin(cart_clock * 7.0) * 0.02 if moving else -0.5
		merchant.position.y = absf(sin(cart_clock * 6.0)) * 0.05 if moving else 0.0
		if not moving and rattle.playing:
			rattle.stop()

# ------------------------------------------------------------------ theatre cart
func _build_moon_cart() -> void:
	var m: Array = data["moon_cart"]
	moon_cart = AnimatableBody3D.new()
	moon_cart.sync_to_physics = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 1.0, 1.4)
	var hit := CollisionShape3D.new()
	hit.shape = shape
	hit.position.y = 0.55
	moon_cart.add_child(hit)
	moon_cart.add_to_group("hazards")
	_piece(moon_cart, Vector3(2.2, 0.6, 1.4), Vector3(0, 0.55, 0), Color("#5b2f5f"))
	_piece(moon_cart, Vector3(2.3, 0.1, 1.5), Vector3(0, 0.9, 0), Color("#d9a441"))
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.55, 0.55]:
			_piece(moon_cart, Vector3(0.12, 0.5, 0.5), Vector3(x, 0.25, z), Color("#3a2a20"))
	var moon := MeshInstance3D.new()
	moon.mesh = _crescent(1.25, 0.18)
	moon.material_override = _material(Color("#ffcf5a"), 0.8)
	moon.position = Vector3(0, 2.4, 0)
	moon.rotation.y = PI * 0.5
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	moon_cart.add_child(moon)
	var actor := Node3D.new()
	actor.position = Vector3(-1.4, 0, 0)
	_person(actor, Color("#c9443a"))
	moon_cart.add_child(actor)
	add_child(moon_cart)
	# Waiting at the corner: the tip of the moon is already visible before it crosses.
	moon_cart.position = track.point(float(m[1]), float(m[2]))

func _update_moon(delta: float, distance: float) -> void:
	var m: Array = data["moon_cart"]
	if moon_clock < 0.0 and distance >= float(m[0]):
		moon_clock = 0.0
		cue.emit("moon")
	if moon_clock >= 0.0 and moon_clock <= float(m[4]) + 0.1:
		moon_clock += delta
		var t := clampf(moon_clock / float(m[4]), 0.0, 1.0)
		moon_cart.position = track.point(float(m[1]), lerpf(float(m[2]), float(m[3]), t))
		moon_cart.rotation.z = sin(moon_clock * 5.0) * 0.015

func _crescent(radius: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 24
	for k: int in range(steps):
		var a := lerpf(-PI * 0.5, PI * 0.5, float(k) / steps)
		var b := lerpf(-PI * 0.5, PI * 0.5, float(k + 1) / steps)
		var outer_a := Vector3(cos(a), sin(a), 0) * radius
		var outer_b := Vector3(cos(b), sin(b), 0) * radius
		var inner_a := Vector3(cos(a) * 0.45, sin(a), 0) * radius
		var inner_b := Vector3(cos(b) * 0.45, sin(b), 0) * radius
		for z: float in [-depth, depth]:
			var off := Vector3(0, 0, z)
			if z > 0.0:
				st.add_vertex(inner_a + off); st.add_vertex(outer_a + off); st.add_vertex(outer_b + off)
				st.add_vertex(inner_a + off); st.add_vertex(outer_b + off); st.add_vertex(inner_b + off)
			else:
				st.add_vertex(inner_a + off); st.add_vertex(outer_b + off); st.add_vertex(outer_a + off)
				st.add_vertex(inner_a + off); st.add_vertex(inner_b + off); st.add_vertex(outer_b + off)
		var f := Vector3(0, 0, depth)
		st.add_vertex(outer_a - f); st.add_vertex(outer_b - f); st.add_vertex(outer_b + f)
		st.add_vertex(outer_a - f); st.add_vertex(outer_b + f); st.add_vertex(outer_a + f)
	st.generate_normals()
	return st.commit()

# ------------------------------------------------------------------ musicians
func _build_musicians() -> void:
	var m: Array = data["musicians"]
	var at: Vector3 = track.point(float(m[0]), float(m[1]))
	var band := Node3D.new()
	band.position = at
	add_child(band)
	var colors: Array[Color] = [Color("#c9443a"), Color("#2f7d8c"), Color("#e2a73c")]
	for k: int in range(3):
		var player := Node3D.new()
		player.position = Vector3((k - 1) * 0.9, 0, -0.4 * absf(k - 1))
		_person(player, colors[k])
		band.add_child(player)
	_piece(band, Vector3(2.8, 0.25, 1.6), Vector3(0, 0.12, -0.2), Color("#6b4a2e"))
	musicians = AudioStreamPlayer3D.new()
	musicians.position = at + Vector3.UP * 1.5
	musicians.unit_size = 14.0
	musicians.max_distance = 230.0
	musicians.attenuation_filter_cutoff_hz = 1200.0
	musicians.attenuation_filter_db = -18.0
	add_child(musicians)

func start_ambience(streams: Dictionary) -> void:
	if musicians != null and streams.has("party"):
		musicians.stream = streams["party"]
		musicians.play()
	if rattle != null and streams.has("rattle"):
		rattle.stream = streams["rattle"]

func update(delta: float, elapsed: float, distance: float) -> void:
	clock = elapsed
	if rider.ended:
		return
	if rival != null:
		_update_rival(delta, distance)
	if cart != null:
		_update_cart(delta, distance)
	if moon_cart != null:
		_update_moon(delta, distance)
	if data.has("gallery"):
		var gallery: Array = data["gallery"]
		var inside: bool = distance >= float(gallery[0]) and distance <= float(gallery[1]) and rider.position.x < track.center_at(distance) - 2.6
		if inside:
			gallery_entered = true
		if gallery_entered and not gallery_clean and not gallery_failed and distance > float(gallery[1]):
			gallery_clean = true
			skill.emit(220, "GALERIE SANS CHOC")
	if rider.crash_time <= 0.0 and distance > previous and distance - previous < 3.0:
		_crossings(distance)
	previous = distance

func in_gallery(distance: float) -> bool:
	if not data.has("gallery"):
		return false
	var gallery: Array = data["gallery"]
	return distance >= float(gallery[0]) and distance <= float(gallery[1]) + 4.0 and rider.position.x < track.center_at(distance) - 2.6

func _crossings(distance: float) -> void:
	for gate: Array in gates:
		if not gate[2] and previous < gate[0] and distance >= gate[0]:
			var lamp: MeshInstance3D = gate[1]
			if Vector2(rider.position.x, rider.position.y).distance_to(Vector2(lamp.position.x, lamp.position.y)) < 1.55:
				gate[2] = true
				gates_passed += 1
				skill.emit(90, "LANTERNE %d" % gates_passed)
	if ring != null and not final_ring and previous < (data["final_ring"] as Array)[0] and distance >= (data["final_ring"] as Array)[0]:
		if Vector2(rider.position.x, rider.position.y).distance_to(Vector2(ring.position.x, ring.position.y)) < 1.6:
			final_ring = true
			passed_rings += 1
			pending_reward = true
			skill.emit(200, "SAUT FINAL")
	if rival != null and not race_done and rival_clock >= 0.0 and previous < (data["rival"] as Array)[1] and distance >= (data["rival"] as Array)[1]:
		race_done = true
		rival_beaten = not rival_won
		if rival_beaten:
			oar_raise = 0.01
			cue.emit("regatta_won")
			skill.emit(300, "RÉGATE GAGNÉE")
		else:
			cue.emit("regatta_lost")
			skill.emit(0, "RÉGATE PERDUE")

func landed() -> bool:
	if not pending_reward:
		return false
	pending_reward = false
	skill.emit(150, "RÉCEPTION ENTRE LES FANIONS")
	return true

func recovered() -> void:
	pending_reward = false
	wake_charge = 0.0
	if gallery_entered and not gallery_clean:
		gallery_failed = true
	previous = track.distance_at(rider.position.z)

# ------------------------------------------------------------------ helpers
func _material(color: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = glow > 0.0
	m.emission = color
	m.emission_energy_multiplier = glow
	return m

func _piece(root: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	piece.mesh = box
	piece.position = at
	piece.material_override = _material(color, 0.0)
	root.add_child(piece)
	return piece

func _person(root: Node3D, coat: Color) -> void:
	_piece(root, Vector3(0.34, 0.6, 0.26), Vector3(0, 0.95, 0), coat)
	_piece(root, Vector3(0.3, 0.62, 0.22), Vector3(0, 0.32, 0), Color("#2b2f3a"))
	_piece(root, Vector3(0.22, 0.24, 0.22), Vector3(0, 1.42, 0), Color("#e8b48c"))
	_piece(root, Vector3(0.3, 0.08, 0.3), Vector3(0, 1.58, 0), Color("#2b2f3a"))

func _gondolier(root: Node3D) -> Node3D:
	var body := Node3D.new()
	body.position = Vector3(0, 0.1, -1.1)
	root.add_child(body)
	_person(body, Color("#f2efe6"))
	var oar := Node3D.new()
	oar.position = Vector3(0.22, 1.0, 0.0)
	body.add_child(oar)
	var pole := _piece(oar, Vector3(0.05, 2.6, 0.05), Vector3(0, 0.0, 0.0), Color("#6b4a2e"))
	pole.rotation.z = 0.45
	return oar

func _buoy(d: float, x: float) -> void:
	var root := Node3D.new()
	root.position = track.point(d, x)
	add_child(root)
	_piece(root, Vector3(0.6, 0.6, 0.6), Vector3(0, 0.25, 0), Color("#e2483d"))
	_piece(root, Vector3(0.06, 1.6, 0.06), Vector3(0, 1.2, 0), Color("#f2efe6"))
	_piece(root, Vector3(0.04, 0.4, 0.6), Vector3(0, 1.8, 0.3), Color("#e2a73c"))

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
	_piece(root, Vector3(0.05, 1.6, 0.05), Vector3(0, 1.0, 1.1), Color("#3a2a20"))
	var cloth := _piece(root, Vector3(0.04, 0.42, 0.62), Vector3(0, 1.55, 1.42), color)
	cloth.material_override = _material(color, 0.35)

func _cart_art(root: Node3D) -> void:
	_piece(root, Vector3(1.5, 0.55, 1.2), Vector3(0, 0.55, 0), Color("#8a5a37"))
	_piece(root, Vector3(1.6, 0.08, 1.3), Vector3(0, 0.86, 0), Color("#c9443a"))
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.35, 0.35]:
			_piece(root, Vector3(0.12, 0.5, 0.5), Vector3(x, 0.25, z), Color("#3a2a20"))
	_piece(root, Vector3(0.36, 0.3, 0.36), Vector3(-0.35, 1.05, 0.2), Color("#e9a33c"))
	_piece(root, Vector3(0.36, 0.3, 0.36), Vector3(0.3, 1.05, -0.2), Color("#6d9b3f"))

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
