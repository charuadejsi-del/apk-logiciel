extends Camera3D
const Sled = preload("res://scripts/gameplay/sled_controller.gd")
const Track = preload("res://scripts/gameplay/track_geometry.gd")
var target: Sled
var track: Track
var initialized: bool = false
var shake: float = 0.0
func _physics_process(delta: float) -> void:
	if not is_instance_valid(target) or track == null:
		return
	var tangent: Vector3 = track.tangent_at(track.distance_at(target.global_position.z))
	var anchor := target.global_position + Vector3.UP * 0.65
	if is_instance_valid(target.crash_rig) and is_instance_valid(target.crash_rig.torso):
		anchor = target.crash_rig.torso.global_position
		shake = maxf(shake,0.15)
	var desired := anchor - tangent * 6.6 + Vector3.UP * 2.6
	var query := PhysicsRayQueryParameters3D.create(anchor, desired, 1)
	query.exclude = [target.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		desired = hit.position + hit.normal * 0.35
	if not initialized or global_position.distance_to(desired) > 15.0:
		global_position = desired
		initialized = true
	else:
		global_position = global_position.lerp(desired, 1.0-exp(-delta*7.0))
	shake = move_toward(shake,0.0,delta*0.8)
	h_offset = sin(float(Time.get_ticks_msec())*0.065)*shake
	v_offset = cos(float(Time.get_ticks_msec())*0.083)*shake*0.5
	look_at(anchor + tangent * (1.2 if target.crash_time>0.0 else 5.2), Vector3.UP)
	fov = lerpf(fov, 86.0 if target.boost_time > 0.0 else 72.0, minf(delta*4.0,1.0))
