extends SceneTree
const Level = preload("res://scripts/core/level.gd")
const Track = preload("res://scripts/gameplay/track_geometry.gd")
const Controls = preload("res://scripts/gameplay/input_controller.gd")
const ChaseCamera = preload("res://scripts/gameplay/camera_rig.gd")
var failures: int = 0
func _initialize() -> void:
	call_deferred("_run")
func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
	else:
		print("PASS: ",message)
func _run() -> void:
	var geom := Track.new()
	check(geom.sector(0.0)==0 and geom.sector(155.0)==3 and geom.sector(325.0)==5,"six-sector geometry boundaries")
	check(absf(geom.height_at(155.001)-geom.height_at(154.999))<0.01,"canal entrance continuous")
	check(absf(geom.height_at(260.001)-geom.height_at(259.999))<0.01,"canal exit continuous")
	check(geom.bank_at(370.0,4.0)>1.0,"curved ice cross-section")
	var input := Controls.new()
	root.add_child(input)
	var touch := InputEventScreenTouch.new()
	touch.index=0
	touch.pressed=true
	input._unhandled_input(touch)
	var drag := InputEventScreenDrag.new()
	drag.index=0
	drag.relative=Vector2(100.0,0.0)
	input._unhandled_input(drag)
	check(input.axis()>0.0,"touch steering")
	var other := InputEventScreenTouch.new()
	other.index=1
	other.pressed=true
	input._unhandled_input(other)
	check(input.finger==0,"second finger ignored")
	touch.pressed=false
	input._unhandled_input(touch)
	check(input.finger==-1 and input.axis()==0.0,"touch release")
	input.queue_free()
	var level := (load("res://scenes/levels/Level_01.tscn") as PackedScene).instantiate() as Level
	root.add_child(level)
	await physics_frame
	var player := level.player
	_verify_venice(level)
	check(player.visual.get_child_count()>=30,"detailed winter rider meshes")
	var groups: Dictionary = {}
	for part: Node in player.visual.get_children():
		groups[str(part.get_meta("crash_group",""))]=true
	check(groups.size()==6 and groups.has("tube") and groups.has("torso"),"six anatomical crash groups")
	check(is_equal_approx(player.START_SPEED,15.0) and is_equal_approx(player.CRUISE_SPEED,25.0) and is_equal_approx(player.TURBO_SPEED,42.0),"original ride speeds preserved")
	var sectors: Dictionary = {}
	var peak: float = 0.0
	var camera := root.get_camera_3d()
	var camera_visible := true
	var camera_occlusion_clear := true
	var water_ticks := 0
	var ice_ticks := 0
	for frame: int in range(4800):
		await physics_frame
		sectors[geom.sector(geom.distance_at(player.position.z))] = true
		peak=maxf(peak,player.speed)
		water_ticks += int(player.water_mode)
		ice_ticks += int(geom.sector(geom.distance_at(player.position.z)) == 5 and player.is_on_floor())
		if frame > 3:
			var anchor := player.global_position + Vector3.UP * 0.32
			camera_visible = camera_visible and not camera.is_position_behind(anchor)
			var ray := PhysicsRayQueryParameters3D.create(anchor, camera.global_position, 8)
			camera_occlusion_clear = camera_occlusion_clear and level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		if player.ended:
			break
	check(player.ended,"full neutral descent reaches finish")
	check(sectors.size()==6,"all six sectors visited")
	check(player.launch_count>=3,"three boost zones triggered")
	check(level.retries==0,"neutral path without forced collisions")
	check(camera_visible and camera_occlusion_clear, "chase camera stays ahead of architectural occlusion")
	check(water_ticks > 200 and ice_ticks > 120, "continuous playable water and banked ice")
	check(peak>=40.0,"turbo reaches 144 km/h")
	check(Track.REAL_LENGTH==630.0,"extended 630 m track")
	if player.ended:
		print("TIME: ",level.elapsed)
	level.queue_free()
	await process_frame
	var recovery_level := (load("res://scenes/levels/Level_01.tscn") as PackedScene).instantiate() as Level
	root.add_child(recovery_level)
	await physics_frame
	var rider := recovery_level.player
	rider.global_position = geom.point(10.0)+Vector3.DOWN*10.0
	for frame: int in range(6):
		await physics_frame
	check(recovery_level.retries>=1 and rider.position.y>geom.height_at(2.0),"fall recovers to checkpoint")
	var hazard := recovery_level.get_tree().get_first_node_in_group("hazards") as StaticBody3D
	rider.global_position = hazard.global_position + Vector3(0, 0.68, 1.45)
	for frame: int in range(12):
		await physics_frame
		if rider.crash_time > 0.0:
			break
	check(rider.crash_time > 0.0, "contact with visible bridge barrier triggers crash")
	check(is_instance_valid(rider.crash_rig) and not rider.visual.visible,"physical ejection separates rider from tube")
	var rigid_count: int = 0
	for node: Node in rider.crash_rig.get_children():
		if node is RigidBody3D: rigid_count+=1
	check(rigid_count==6,"rider details share six physical bodies")
	for frame: int in range(90):
		await physics_frame
	check(rider.crash_time<=0.0 and rider.visual.visible and not is_instance_valid(rider.crash_rig),"ejection ends with checkpoint recovery")
	var pickup := recovery_level.pickups[0]
	rider.global_position = pickup.global_position + Vector3(0, 0.02, 0.34)
	for frame: int in range(5):
		await physics_frame
	check(recovery_level.coins == 1 and recovery_level.score >= 10 and not is_instance_valid(pickup),
		"optional line awards a coin and score exactly once")
	current_scene = recovery_level
	check(reload_current_scene() == OK, "restart via the same scene reload used by the HUD")
	await process_frame
	await process_frame
	var restarted := current_scene as Level
	check(restarted.coins == 0 and restarted.retries == 0 and restarted.player.launch_count == 0, "restart resets attempt state")
	restarted.queue_free()
	await process_frame
	print("FAILURES: ",failures)
	quit(0 if failures==0 else 1)

func _verify_venice(level: Level) -> void:
	var world := level.get_world_3d().direct_space_state
	var ground_found := true
	var pavement_found := true
	var grade_matches := true
	for d: float in [3.0, 8.02, 15.98, 16.02, 25.98, 26.02, 45.1, 69.5, 110.1,
		121.5, 154.98, 155.02, 211.5, 259.98, 260.02, 300.0, 325.05, 373.5, 419.5]:
		for side: float in [-1.0, 1.0]:
			var point := level.track.point(d, side * 4.88)
			var floor_ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 4.0, point - Vector3.UP * 4.0, 1)
			var floor_hit := world.intersect_ray(floor_ray)
			if floor_hit.is_empty():
				pavement_found = false
			else:
				pavement_found = pavement_found and str(floor_hit.collider.name).begins_with("PavementCollider")
				grade_matches = grade_matches and absf(floor_hit.position.y - level.streetscape.walk_height(d) - 0.025) < 0.035
		var middle := level.track.point(d)
		var road_ray := PhysicsRayQueryParameters3D.create(middle + Vector3.UP * 4.0, middle - Vector3.UP, 1)
		var road_hit := world.intersect_ray(road_ray)
		ground_found = ground_found and not road_hit.is_empty() and road_hit.collider.name == "ContinuousTrackCollider"
	check(pavement_found and grade_matches, "both sidewalks follow the grade across 38 surface probes")
	check(ground_found, "architecture never replaces central track collision on 19 probes")
	var arch := level.track.point(122.0, 1.25)
	var upper_ray := PhysicsRayQueryParameters3D.create(arch + Vector3.UP * 9.0, arch + Vector3.UP * 4.0, ChaseCamera.OCCLUSION_MASK)
	check(not world.intersect_ray(upper_ray).is_empty(), "portico vault is visible to camera collision")
	check(level.moving_hazards.size() == 2 and level.moving_hazards[0].get_child(0) is Node3D,
		"two animated gondola models are loaded")
	level.hud.quality.toggled.emit(true)
	check(Engine.max_fps == 30 and level.sun.directional_shadow_max_distance < 40.0, "30 FPS profile reduces the shadow range")
	level.hud.quality.toggled.emit(false)
	check(Engine.max_fps == 60, "60 FPS profile restored")
