extends CharacterBody3D
signal recovered
signal finished
signal launched
signal crashed
signal landed
const CrashRig = preload("res://scripts/gameplay/crash_rig.gd")
const Controls = preload("res://scripts/gameplay/input_controller.gd")
const Track = preload("res://scripts/gameplay/track_geometry.gd")
var controls: Controls
const START_SPEED: float = 15.0
const CRUISE_SPEED: float = 25.0
const TURBO_SPEED: float = 42.0
var speed: float = START_SPEED
var crash_time: float = 0.0
var crash_rig: CrashRig
var in_jump: bool = false
var airborne_ticks: int = 0
var lateral: float = 0.0
var checkpoint: Vector3
var ended: bool = false
var boost_time: float = 0.0
var track: Track
var launch_pending: bool = false
var water_mode: bool = false
var launch_count: int = 0
var checkpoint_index: int = 0
var tube_material: StandardMaterial3D
# Render-side interpolation between physics ticks (Godot 4.3 has no 3D physics interpolation).
var _tick_prev := Vector3.ZERO
var _tick_curr := Vector3.ZERO
var _bob := 0.0
var interpolate := true
@onready var visual: Node3D = $VisualRoot

func _ready() -> void:
	controls = Controls.new()
	add_child(controls)
	checkpoint = position
	_make_rider()
	snap_interpolation()

func snap_interpolation() -> void:
	_tick_prev = global_position if is_inside_tree() else position
	_tick_curr = _tick_prev

func shown_position() -> Vector3:
	return visual.global_position

func _process(_delta: float) -> void:
	if not interpolate or not is_physics_processing() or crash_time > 0.0:
		visual.position.y = _bob
		return
	var fraction := Engine.get_physics_interpolation_fraction()
	visual.position = Vector3(0.0, _bob, 0.0) + (_tick_prev.lerp(_tick_curr, fraction) - global_position)

func _make_rider() -> void:
	# Original winter sports rider: seated silhouette, padded clothing and inflatable tube.
	var navy := Color("#152b45")
	var orange := Color("#f47724")
	var gold := Color("#ffba45")
	var ring := TorusMesh.new()
	ring.inner_radius = 0.34
	ring.outer_radius = 0.79
	ring.rings = 40
	ring.ring_segments = 20
	var tube := _piece(ring, Vector3(0,-0.34,0), Color("#0866d8"), "tube")
	tube.scale.y = 0.84
	tube_material = tube.material_override as StandardMaterial3D
	_disc(Vector3(0,-0.36,0),0.35,0.12,navy,"tube")
	for i: int in range(8):
		var a: float = TAU*float(i)/8.0
		var patch := _ellipsoid(Vector3(cos(a)*0.66,-0.20,sin(a)*0.66),Vector3(0.16,0.035,0.07),Color("#d0eaff"),"tube")
		patch.rotation.y = -a
	for side: float in [-1.0,1.0]:
		var grip := TorusMesh.new()
		grip.inner_radius = 0.065
		grip.outer_radius = 0.12
		grip.rings = 12
		grip.ring_segments = 8
		_piece(grip,Vector3(side*0.55,-0.10,-0.10),navy,"tube")
	_ellipsoid(Vector3(0,0.055,0.12),Vector3(0.25,0.32,0.18),orange,"torso")
	_ellipsoid(Vector3(0,-0.15,0.12),Vector3(0.24,0.13,0.20),navy,"torso")
	# Quilted jacket, high collar, a contrasting backpack visible from the chase camera.
	_ellipsoid(Vector3(0,0.21,0.25),Vector3(0.21,0.19,0.105),Color("#29495f"),"torso")
	for i: int in range(3):
		_ellipsoid(Vector3(0,0.08+float(i)*0.10,0.36),Vector3(0.16,0.018,0.012),Color("#648294"),"torso")
	_ellipsoid(Vector3(0,0.29,0.09),Vector3(0.19,0.085,0.15),gold,"torso")
	_ellipsoid(Vector3(0,0.43,0.08),Vector3(0.17,0.20,0.17),Color("#d89b71"),"torso")
	_ellipsoid(Vector3(0,0.51,0.09),Vector3(0.205,0.17,0.20),navy,"torso")
	_ellipsoid(Vector3(0,0.56,0.11),Vector3(0.065,0.13,0.193),Color("#e8eef0"),"torso")
	_ellipsoid(Vector3(0,0.45,-0.065),Vector3(0.18,0.073,0.08),Color("#142838"),"torso")
	_ellipsoid(Vector3(0,0.46,-0.123),Vector3(0.145,0.048,0.025),Color("#57c6ed"),"torso")
	for side: float in [-1.0,1.0]:
		var suffix: String = "_l" if side<0.0 else "_r"
		var leg_group: String = "leg"+suffix
		var arm_group: String = "arm"+suffix
		var leg := _ellipsoid(Vector3(side*0.165,-0.16,-0.22),Vector3(0.115,0.115,0.27),navy,leg_group)
		leg.rotation.x = -0.12
		_ellipsoid(Vector3(side*0.165,-0.12,-0.36),Vector3(0.115,0.09,0.12),Color("#45627b"),leg_group)
		_ellipsoid(Vector3(side*0.165,-0.18,-0.51),Vector3(0.13,0.11,0.19),Color("#18232e"),leg_group)
		_ellipsoid(Vector3(side*0.165,-0.255,-0.54),Vector3(0.13,0.027,0.18),Color("#82919c"),leg_group)
		var sleeve := _ellipsoid(Vector3(side*0.28,0.07,0.0),Vector3(0.10,0.105,0.20),orange,arm_group)
		sleeve.rotation.y = -side*0.28
		_ellipsoid(Vector3(side*0.36,-0.015,-0.18),Vector3(0.085,0.08,0.15),gold,arm_group)
		_ellipsoid(Vector3(side*0.43,-0.09,-0.27),Vector3(0.10,0.075,0.10),navy,arm_group)

func _ellipsoid(at: Vector3, dimensions: Vector3, color: Color, group: String) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 16
	sphere.rings = 8
	var item := _piece(sphere,at,color,group)
	item.scale = dimensions*2.0
	return item

func _disc(at: Vector3, radius: float, height: float, color: Color, group: String) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	_piece(mesh,at,color,group)

func _piece(mesh: Mesh, at: Vector3, color: Color, group: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.32 if group=="tube" else 0.72
	item.material_override = mat
	item.set_meta("crash_group",group)
	visual.add_child(item)
	item.position = at
	return item

func _physics_process(delta: float) -> void:
	_tick_prev = _tick_curr
	_tick_curr = global_position
	if ended or track == null:
		_tick_prev = global_position
		return
	if crash_time > 0.0:
		crash_time -= delta
		if crash_time <= 0.0: recover()
		return
	var distance: float = track.distance_at(global_position.z)
	var offset: float = global_position.x - track.center_at(distance)
	water_mode = track.is_water(distance)
	var direction: float = controls.axis()
	lateral = move_toward(lateral, direction * 12.0, delta * track.grip_at(distance)*1.5)
	boost_time = maxf(0.0, boost_time - delta)
	var cruise: float = 26.0 if water_mode else CRUISE_SPEED
	speed = move_toward(speed, TURBO_SPEED if boost_time > 0.0 else cruise, delta * (14.0 if speed < cruise or boost_time > 0.0 else 19.0))
	var tangent: Vector3 = track.tangent_at(distance)
	var on_ground: bool = is_on_floor()
	# Feed-forward tangent, with no lane snapping. Gravity on the bank is represented by the real surface.
	var forward_x: float = tangent.x / maxf(-tangent.z,0.01) * speed
	velocity.x = forward_x + lateral * (1.0 if on_ground else 0.35)
	if absf(direction) < 0.01 and absf(lateral) < 0.1:
		velocity.x -= offset * (0.22 if on_ground else 0.03)
	velocity.z = -speed
	if launch_pending:
		velocity.y = 9.5
		launch_pending = false
	elif not on_ground:
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.6
	var incoming: Vector3 = velocity
	move_and_slide()
	for i: int in range(get_slide_collision_count()):
		var hit := get_slide_collision(i)
		var collider := hit.get_collider() as Node
		if collider != null and collider.is_in_group("hazards"):
			crash(incoming)
			return
	distance = track.distance_at(global_position.z)
	offset = global_position.x-track.center_at(distance)
	_bob = 0.035*sin(float(Time.get_ticks_msec())*0.012) if water_mode else 0.0
	_tick_curr = global_position
	visual.rotation.x = lerpf(visual.rotation.x,clampf(-velocity.y*0.035,-0.24,0.24),minf(delta*6.0,1.0))
	visual.rotation.y = atan2(-tangent.x,-tangent.z)
	visual.rotation.z = lerpf(visual.rotation.z, -lateral * 0.055 + (offset*0.08 if track.is_ice(distance) else 0.0), minf(delta*8.0,1.0))
	if global_position.y < track.height_at(distance)-4.0 or absf(offset) > track.width_at(distance) + 1.8:
		recover()
		return
	if in_jump and not is_on_floor(): airborne_ticks += 1
	if in_jump and is_on_floor() and airborne_ticks >= 3:
		in_jump = false
		landed.emit()
	if distance >= track.length:
		ended = true
		velocity = Vector3.ZERO
		finished.emit()
		return
	for i: int in range(checkpoint_index+1,track.checkpoints.size()):
		if distance >= track.checkpoints[i] and on_ground:
			checkpoint_index = i
			checkpoint = track.point(track.checkpoints[i])+Vector3.UP*0.65

func launch(turbo := true) -> void:
	if boost_time > 0.0 or in_jump or ended or crash_time > 0.0:
		return
	if turbo:
		award_turbo()
	in_jump = true
	airborne_ticks = 0
	launch_pending = true
	launch_count += 1
	launched.emit()

## Adds part of the existing turbo (wake charges); never exceeds a full pad's duration.
func add_turbo(seconds: float) -> void:
	if ended or crash_time > 0.0:
		return
	boost_time = minf(boost_time + seconds, 1.55)
	speed = maxf(speed, 32.0)

func award_turbo() -> void:
	boost_time = 1.55
	speed = 36.0

func crash(incoming: Vector3) -> void:
	if ended or crash_time > 0.0: return
	crash_time = 1.25
	crash_rig = CrashRig.new()
	get_parent().add_child(crash_rig)
	crash_rig.setup(visual,incoming)
	visual.hide()
	velocity = Vector3.ZERO
	boost_time = 0.0
	launch_pending = false
	in_jump = false
	crashed.emit()

func recover() -> void:
	if ended:
		return
	if is_instance_valid(crash_rig):
		crash_rig.queue_free()
		crash_rig = null
	crash_time = 0.0
	visual.show()
	in_jump = false
	airborne_ticks = 0
	global_position = checkpoint
	snap_interpolation()
	visual.position = Vector3.ZERO
	velocity = Vector3.ZERO
	speed = START_SPEED
	lateral = 0.0
	boost_time = 0.0
	launch_pending = false
	controls.reset()
	recovered.emit()
