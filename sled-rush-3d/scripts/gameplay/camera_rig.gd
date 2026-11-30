extends Camera3D
var target: CharacterBody3D
var track: Node3D
var initialized: bool = false
func _physics_process(delta: float) -> void:
	if not is_instance_valid(target) or track == null:
		return
	var tangent: Vector3 = track.tangent_at(-target.global_position.z)
	var anchor := target.global_position + Vector3.UP * 1.1
	var desired := anchor - tangent * 6.7 + Vector3.UP * 2.5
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
	look_at(anchor + tangent * 5.0, Vector3.UP)
	fov = lerpf(fov, 76.0 if target.boost_time > 0.0 else 65.0, minf(delta*4.0,1.0))
