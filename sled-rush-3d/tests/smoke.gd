extends SceneTree
const Level = preload("res://scripts/core/level.gd")
const Track = preload("res://scripts/gameplay/track_geometry.gd")
const Controls = preload("res://scripts/gameplay/input_controller.gd")
const Records = preload("res://scripts/core/venice_records.gd")
const Harbor = preload("res://scripts/venice/harbor.gd")
const App = preload("res://scripts/core/main_menu.gd")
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
	check(geom.sector(0.0)==0 and geom.sector(206.0)==3 and geom.sector(654.0)==5,"six-sector geometry boundaries")
	check(absf(geom.height_at(206.001)-geom.height_at(205.999))<0.01,"canal entrance continuous")
	check(absf(geom.height_at(560.001)-geom.height_at(559.999))<0.01,"canal exit continuous")
	check(geom.bank_at(718.0,4.0)>1.0,"curved ice cross-section")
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
	check(level.splits.size() == 7 and absf(level.records.best - level.elapsed) < 0.01 and level.records.ghost.size() > 400,
		"clean ride records seven time splits and a ghost")
	check(player.launch_count==4,"four main boost and jump zones triggered")
	check(level.harbor.race_done and level.harbor.rival_won and not level.harbor.rival_beaten,
		"main route remains open and a faster gondola can win")
	check(level.harbor.final_ring, "neutral final jump can land after crossing the ice ring")
	check(level.retries==0,"neutral path without forced collisions")
	check(camera_visible and camera_occlusion_clear, "chase camera stays ahead of architectural occlusion")
	check(water_ticks > 200 and ice_ticks > 120, "continuous playable water and banked ice")
	check(peak>=40.0,"turbo reaches 144 km/h")
	check(Track.REAL_LENGTH==1242.0,"extended 1242 m track")
	check(level.elapsed >= 42.0 and level.elapsed <= 46.0, "clean ride near 44 seconds at existing speeds")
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
	await _verify_start_flow()
	_verify_records()
	print("FAILURES: ",failures)
	quit(0 if failures==0 else 1)

func _verify_venice(level: Level) -> void:
	var world := level.get_world_3d().direct_space_state
	var ground_found := true
	var pavement_found := true
	var grade_matches := true
	for d: float in [3.0, 8.02, 15.98, 16.02, 25.98, 26.02, 45.1, 85.5, 144.1,
		161.5, 205.98, 206.02, 285.5, 559.98, 560.02, 615.0, 654.05, 741.5, 827.5]:
		for side: float in [-1.0, 1.0]:
			var point := level.track.point(d, side * (level.track.width_at(d) + 0.68))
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
		ground_found = ground_found and not road_hit.is_empty() and str(road_hit.collider.name).begins_with("ContinuousTrackCollider")
	check(pavement_found and grade_matches, "both sidewalks follow the grade across 38 surface probes")
	check(ground_found, "architecture never replaces central track collision on 19 probes")
	var arch := level.track.point(161.0, 1.25)
	var upper_ray := PhysicsRayQueryParameters3D.create(arch + Vector3.UP * 9.0, arch + Vector3.UP * 4.0, ChaseCamera.OCCLUSION_MASK)
	check(not world.intersect_ray(upper_ray).is_empty(), "portico vault is visible to camera collision")
	check(level.moving_hazards.size() == 9 and level.moving_hazards[0].get_child(0) is Node3D,
		"nine animated gondola models are loaded")
	level.hud.quality.toggled.emit(true)
	check(Engine.max_fps == 30 and not level.sun.shadow_enabled and level.camera.far < 120.0, "30 FPS profile reduces camera range and turns off costly dynamic shadows")
	level.hud.quality.toggled.emit(false)
	check(Engine.max_fps == 60, "60 FPS profile restored")


func _verify_start_flow() -> void:
	var app := load("res://scenes/ui/Main.tscn").instantiate() as App
	root.add_child(app)
	await process_frame
	check(app.screen == App.Screen.VEIL and app.logo.visible and app.logo.veil.visible, "cold boot shows the splash logo layers at rest")
	for frame: int in range(8):
		await process_frame
	check(app.screen == App.Screen.INTRO and app.intro_skip.visible and app.credit.text == "Powerd by Fares Kahoul", "cold boot plays a skippable intro")
	app.intro_skip.pressed.emit()
	check(app.screen == App.Screen.INTRO, "skip ignores a tap in the first 0.3 s")
	await create_timer(0.4).timeout
	app.intro_skip.pressed.emit()
	await process_frame
	var viewport := app.get_viewport().get_visible_rect().size
	var play_rect := app.play.get_global_rect()
	check(play_rect.position.y > viewport.y * 0.5 and absf(play_rect.get_center().x - viewport.x * 0.5) < 2.0,
		"main play button centred in the lower touch area")
	check(app.screen == App.Screen.MENU and app.play.visible and app.play.text == "Jouer" and app.level.elapsed == 0.0,
		"intro skip leaves the player in the main menu with Jouer")
	check(app.credit.visible and app.credit.modulate.a > 0.99, "signature stays visible on the menu")
	app.play.pressed.emit()
	check(app.screen == App.Screen.MENU, "input guard: a tap that skipped the intro cannot start the race")
	await create_timer(0.4).timeout
	app.sound.pressed.emit()
	app.quality.pressed.emit()
	check(app.level.audio.muted and Engine.max_fps == 30, "menu sound and performance toggles")
	app.play.pressed.emit()
	app.play.pressed.emit()
	for frame: int in range(10):
		await process_frame
	var starting_z := app.level.player.position.z
	for frame: int in range(50):
		await physics_frame
	check(app.screen == App.Screen.COUNTDOWN and is_equal_approx(app.level.player.position.z, starting_z),
		"start gate holds rider through the countdown")
	for frame: int in range(140):
		await physics_frame
	check(app.screen == App.Screen.RACE and app.level.elapsed > 0.0 and app.level.player.position.z < starting_z,
		"play button starts the race after the countdown")
	for route: Vector2 in [Vector2(96.0, -4.32), Vector2(325.0, -3.73), Vector2(615.0, 4.28)]:
		var label := "Marché" if route.x < 100.0 else "Radeau" if route.x < 400.0 else "Raccourci"
		await _steer_through(app.level, route.x, route.y)
		check(app.level.paths.has(label), "steer into and complete side route: " + label)
	check(app.level.player.launch_count == 2, "dock and shortcut award their optional turbos")
	await _verify_raft(app.level)
	app.level.hud.restart.pressed.emit()
	for frame: int in range(10):
		await process_frame
	check(app.screen == App.Screen.COUNTDOWN and app.level.paths.is_empty() and app.level.coins == 0,
		"replay resets all optional routes and countdown")
	app.level.hud.menu_button.pressed.emit()
	for frame: int in range(4):
		await process_frame
	check(app.screen == App.Screen.MENU and app.level.elapsed == 0.0, "menu button returns to the idle menu")
	app.queue_free()
	await process_frame

func _steer_through(level: Level, gate: float, target_lane: float) -> void:
	var rider := level.player
	var start := gate - 14.0
	rider.global_position = level.track.point(start) + Vector3.UP * 0.66
	rider.speed = rider.CRUISE_SPEED
	rider.lateral = 0.0
	rider.boost_time = 0.0
	rider.launch_pending = false
	rider.velocity = Vector3.ZERO
	rider.controls.finger = 0
	for frame: int in range(76):
		var d := level.track.distance_at(rider.position.z)
		var offset := rider.position.x - level.track.center_at(d)
		var error := target_lane - offset
		rider.controls.steer = clampf(error * 0.45 - rider.lateral * 0.064, -1.0, 1.0)
		await physics_frame
	print("SIDE ROUTE: ", gate, " passed=", level.track.distance_at(rider.global_position.z), " offset=", rider.global_position.x - level.track.center_at(level.track.distance_at(rider.global_position.z)), " retries=", level.retries)
	rider.controls.reset()


func _verify_raft(level: Level) -> void:
	var rider := level.player
	var track := level.track
	var begin := 412.0
	rider.global_position = track.point(begin, Harbor.RAFT_LANE) + Vector3.UP * 0.66
	rider.speed = 26.0
	rider.in_jump = false
	rider.boost_time = 0.0
	rider.launch_pending = false
	rider.lateral = 0.0
	rider.velocity = Vector3.ZERO
	rider.controls.finger = 0
	level.elapsed = 0.0
	level.harbor.previous = begin
	level.harbor.rival_clock = -1.0
	level.harbor.race_done = false
	var awarded := false
	for frame: int in range(370):
		var d := track.distance_at(rider.position.z)
		var target := Harbor.RAFT_LANE if d < 468.0 else 0.0
		var offset := rider.position.x - track.center_at(d)
		rider.controls.steer = clampf((target - offset) * 0.45 - rider.lateral * 0.064, -1.0, 1.0)
		await physics_frame
		awarded = awarded or (level.harbor.harbor_ring and rider.boost_time > 0.0 and not level.harbor.pending_reward)
		if level.harbor.race_done:
			break
	rider.controls.reset()
	check(level.harbor.raft_taken, "moving raft triggers a jump in the right lane")
	check(level.harbor.harbor_ring, "gold ring detects an airborne crossing")
	check(awarded, "clean landing awards harbor turbo")
	check(level.harbor.rival_beaten and level.retries == 0, "skilled route beats the gondola and rejoins the main lane")

func _verify_records() -> void:
	var model := Records.new()
	model.save_path = "user://venice_test_%d.cfg" % Time.get_ticks_usec()
	var samples := PackedVector3Array([Vector3.ZERO, Vector3.FORWARD])
	var sector_times := PackedFloat32Array([5.0, 5.0, 5.0, 5.0, 6.0, 7.0, 9.0])
	var first := model.finish(42.0, 0, 25, true, 2, true, samples, sector_times)
	check(first["new_record"] and first["goal"] and first["medal"] == "OR", "gold medal and optional challenge")
	check(first["unlocked"] == 6 and model.skins == 7, "harbor and ice unlock both new colors")
	model.cycle_color()
	model.show_ghost = false
	model.save()
	var restored := Records.new()
	restored.save_path = model.save_path
	restored.load_preferences()
	check(restored.best == 42.0 and restored.ghost == samples and restored.equipped == 1 and not restored.show_ghost,
		"record, ghost, and choices survive reopening the save")
	var next := restored.finish(44.0, 0, 22, false, 0, false, samples, sector_times)
	check(not next["new_record"] and next["delta"] == 2.0 and next["goal"], "slower finisher keeps the record and rotates the challenge")
	DirAccess.remove_absolute(model.save_path)
