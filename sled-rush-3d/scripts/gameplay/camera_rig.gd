extends Camera3D

const Sled = preload("res://scripts/gameplay/sled_controller.gd")
const Track = preload("res://scripts/gameplay/track_geometry.gd")
const OCCLUSION_MASK: int = 1 | 8

var target: Sled
var track: Track
var initialized: bool = false
var shake: float = 0.0
var look_target := Vector3.ZERO
var clearance := SphereShape3D.new()

func _ready() -> void:
	clearance.radius = 0.35

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target) or track == null:
		return
	var distance := track.distance_at(target.global_position.z)
	var crashing := is_instance_valid(target.crash_rig) and is_instance_valid(target.crash_rig.torso)
	var anchor := target.global_position + Vector3.UP * 0.65
	if crashing:
		anchor = target.crash_rig.torso.global_position
		shake = maxf(shake, 0.075)

	var forward := track.tangent_at(distance)
	var behind := track.tangent_at(distance - 1.8)
	var desired := anchor - behind * 6.6 + Vector3.UP * 2.6
	var snap := not initialized or global_position.distance_to(desired) > 15.0
	var candidate := desired if snap else global_position.lerp(desired, 1.0 - exp(-delta * 7.0))
	global_position = _clear_position(anchor, candidate)

	var ahead := clampf(target.speed * 0.19, 3.6, 7.1)
	var anticipation := track.tangent_at(distance + ahead / Track.LONG_SCALE)
	var focus := anchor + forward.lerp(anticipation, 0.48) * ahead
	if crashing:
		focus = anchor + forward * 1.2
	look_target = focus if snap else look_target.lerp(focus, 1.0 - exp(-delta * 13.0))
	initialized = true
	if global_position.distance_squared_to(look_target) > 0.001:
		look_at(look_target, Vector3.UP)

	shake = move_toward(shake, 0.0, delta * 0.8)
	h_offset = sin(float(Time.get_ticks_msec()) * 0.052) * shake
	v_offset = cos(float(Time.get_ticks_msec()) * 0.076) * shake * 0.5
	fov = lerpf(fov, 86.0 if target.boost_time > 0.0 else 72.0, 1.0 - exp(-delta * 4.0))

func _clear_position(anchor: Vector3, candidate: Vector3) -> Vector3:
	var motion := candidate - anchor
	if motion.length_squared() < 0.001:
		return candidate
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = clearance
	query.transform = Transform3D(Basis.IDENTITY, anchor)
	query.motion = motion
	query.collision_mask = OCCLUSION_MASK
	var fractions := get_world_3d().direct_space_state.cast_motion(query)
	if fractions.size() == 2 and fractions[0] < 1.0:
		return anchor + motion * maxf(fractions[0] - 0.02, 0.06)
	return candidate
