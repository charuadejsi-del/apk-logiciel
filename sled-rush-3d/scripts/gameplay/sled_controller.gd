extends CharacterBody3D
signal recovered
signal finished
signal launched
const Controls = preload("res://scripts/gameplay/input_controller.gd")
const Track = preload("res://scripts/gameplay/track_geometry.gd")
var controls: Controls
var speed: float = 8.0
var lateral: float = 0.0
var checkpoint: Vector3
var ended: bool = false
var boost_time: float = 0.0
var track: Track
var launch_pending: bool = false
var water_mode: bool = false
var launch_count: int = 0
var checkpoint_index: int = 0
@onready var visual: Node3D = $VisualRoot

func _ready() -> void:
	controls = Controls.new()
	add_child(controls)
	checkpoint = position
	_make_rider()

func _make_rider() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.32
	ring.outer_radius = 0.77
	ring.rings = 32
	ring.ring_segments = 16
	_piece(ring, Vector3(0,-0.34,0), Color("#0566c5"))
	var seat := CylinderMesh.new()
	seat.top_radius = 0.34
	seat.bottom_radius = 0.34
	seat.height = 0.12
	_piece(seat, Vector3(0,-0.36,0), Color("#153f78"))
	var torso := CapsuleMesh.new()
	torso.radius = 0.22
	torso.height = 0.53
	_piece(torso, Vector3(0,0.05,0.12), Color("#ef7431"))
	var head := SphereMesh.new()
	head.radius = 0.19
	head.height = 0.38
	_piece(head, Vector3(0,0.43,0.08), Color("#f3bc8b"))
	var helmet := SphereMesh.new()
	helmet.radius = 0.20
	helmet.height = 0.25
	_piece(helmet, Vector3(0,0.52,0.08), Color("#12344a"))
	for side: float in [-1.0,1.0]:
		var leg := CapsuleMesh.new()
		leg.radius = 0.10
		leg.height = 0.52
		var limb := _piece(leg, Vector3(side*0.16,-0.19,-0.27), Color("#243d63"))
		limb.rotation.x = 1.3
		var arm := CapsuleMesh.new()
		arm.radius = 0.085
		arm.height = 0.40
		var sleeve := _piece(arm,Vector3(side*0.28,0.03,-0.08),Color("#df562b"))
		sleeve.rotation.x = 1.25
		sleeve.rotation.z = side*0.35
		var boot := SphereMesh.new()
		boot.radius = 0.12
		boot.height = 0.24
		var shoe := _piece(boot,Vector3(side*0.16,-0.19,-0.48),Color("#162736"))
		shoe.scale.z = 1.5

func _piece(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.45
	item.material_override = mat
	visual.add_child(item)
	item.position = at
	return item

func _physics_process(delta: float) -> void:
	if ended or track == null:
		return
	var distance: float = -global_position.z
	var offset: float = global_position.x - track.center_at(distance)
	water_mode = track.sector(distance) == 3
	var direction: float = controls.axis()
	lateral = move_toward(lateral, direction * 8.0, delta * track.grip_at(distance))
	boost_time = maxf(0.0, boost_time - delta)
	var cruise: float = 15.0 if water_mode else 14.0
	speed = move_toward(speed, 28.0 if boost_time > 0.0 else cruise, delta * (7.0 if speed < cruise or boost_time > 0.0 else 12.0))
	var tangent: Vector3 = track.tangent_at(distance)
	var on_ground: bool = is_on_floor()
	# Feed-forward tangent, with no lane snapping. Gravity on the bank is represented by the real surface.
	var forward_x: float = tangent.x / maxf(-tangent.z,0.01) * speed
	velocity.x = forward_x + lateral * (1.0 if on_ground else 0.35)
	if absf(direction) < 0.01 and absf(lateral) < 0.1:
		velocity.x -= offset * (0.22 if on_ground else 0.03)
	velocity.z = -speed
	if launch_pending:
		velocity.y = 8.5
		launch_pending = false
	elif not on_ground:
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.6
	move_and_slide()
	for i: int in range(get_slide_collision_count()):
		var hit := get_slide_collision(i)
		var collider := hit.get_collider() as Node
		if collider != null and collider.is_in_group("hazards"):
			recover()
			return
	distance = -global_position.z
	offset = global_position.x-track.center_at(distance)
	visual.position.y = 0.035*sin(float(Time.get_ticks_msec())*0.012) if water_mode else 0.0
	visual.rotation.x = lerpf(visual.rotation.x,clampf(-velocity.y*0.035,-0.24,0.24),minf(delta*6.0,1.0))
	visual.rotation.y = atan2(-tangent.x,-tangent.z)
	visual.rotation.z = lerpf(visual.rotation.z, -lateral * 0.055 + (offset*0.08 if track.sector(distance)==5 else 0.0), minf(delta*8.0,1.0))
	if global_position.y < track.height_at(distance)-4.0 or absf(offset)>6.0:
		recover()
		return
	if distance >= Track.LENGTH:
		ended = true
		velocity = Vector3.ZERO
		finished.emit()
		return
	for i: int in range(checkpoint_index+1,Track.CHECKPOINTS.size()):
		if distance >= Track.CHECKPOINTS[i] and on_ground:
			checkpoint_index = i
			checkpoint = track.point(Track.CHECKPOINTS[i])+Vector3.UP*0.65

func launch() -> void:
	if boost_time > 0.0 or ended:
		return
	boost_time = 1.4
	speed = 24.0
	launch_pending = true
	launch_count += 1
	launched.emit()

func recover() -> void:
	if ended:
		return
	global_position = checkpoint
	velocity = Vector3.ZERO
	speed = 8.0
	lateral = 0.0
	boost_time = 0.0
	launch_pending = false
	controls.reset()
	recovered.emit()
