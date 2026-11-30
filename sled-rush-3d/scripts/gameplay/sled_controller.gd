extends CharacterBody3D
signal recovered
signal finished
const Controls = preload("res://scripts/gameplay/input_controller.gd")
var controls: Node
var speed: float = 8.0
var lateral: float = 0.0
var checkpoint: Vector3
var ended: bool = false
var boost_time: float = 0.0
var track: Node3D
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
	_piece(ring, Vector3(0,-0.34,0), Color("#147be8"))
	var seat := CylinderMesh.new()
	seat.top_radius = 0.34
	seat.bottom_radius = 0.34
	seat.height = 0.12
	_piece(seat, Vector3(0,-0.36,0), Color("#153f78"))
	var torso := CapsuleMesh.new()
	torso.radius = 0.22
	torso.height = 0.65
	_piece(torso, Vector3(0,0.12,0.06), Color("#ef7431"))
	var head := SphereMesh.new()
	head.radius = 0.19
	head.height = 0.38
	_piece(head, Vector3(0,0.55,0.03), Color("#f3bc8b"))
	var helmet := SphereMesh.new()
	helmet.radius = 0.20
	helmet.height = 0.25
	_piece(helmet, Vector3(0,0.65,0.03), Color("#12344a"))
	for side: float in [-1.0,1.0]:
		var leg := CapsuleMesh.new()
		leg.radius = 0.10
		leg.height = 0.52
		var limb := _piece(leg, Vector3(side*0.16,-0.19,-0.27), Color("#243d63"))
		limb.rotation.x = 1.3

func _piece(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	item.material_override = mat
	visual.add_child(item)
	item.position = at
	return item

func _physics_process(delta: float) -> void:
	if ended or track == null:
		return
	var distance: float = -global_position.z
	var grip: float = 5.0
	if distance > 72.0 and distance < 116.0:
		grip = 2.0
	var direction: float = controls.axis()
	lateral = move_toward(lateral, direction * 8.0, delta * grip * 5.0)
	boost_time = maxf(0.0, boost_time - delta)
	speed = move_toward(speed, 26.0 if boost_time > 0.0 else 14.0, delta * 7.0)
	var tangent: Vector3 = track.tangent_at(distance)
	var right := Vector3(-tangent.z,0,tangent.x)
	var motion := tangent * speed + right * lateral * (1.0 if is_on_floor() else 0.35)
	velocity.x = motion.x
	velocity.z = motion.z
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	elif velocity.y <= 0.0:
		velocity.y = -0.5
	move_and_slide()
	for i: int in range(get_slide_collision_count()):
		var hit := get_slide_collision(i)
		if hit.get_collider().is_in_group("hazards"):
			recover()
			return
	visual.rotation.y = atan2(-tangent.x,-tangent.z)
	visual.rotation.z = lerpf(visual.rotation.z, -lateral * 0.055, minf(delta * 8.0,1.0))
	if global_position.y < track.height_at(distance) - 5.0 or absf(global_position.x - track.center_at(distance)) > 7.0:
		recover()
	elif distance >= track.length:
		ended = true
		velocity = Vector3.ZERO
		finished.emit()

func launch() -> void:
	if boost_time > 0.0:
		return
	boost_time = 1.4
	speed = 24.0
	velocity.y = 8.5

func recover() -> void:
	global_position = checkpoint
	velocity = Vector3.ZERO
	speed = 8.0
	lateral = 0.0
	boost_time = 0.0
	recovered.emit()
