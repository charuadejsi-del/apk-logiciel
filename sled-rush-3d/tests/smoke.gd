extends SceneTree
const Level = preload("res://scripts/core/level.gd")
const Track = preload("res://scripts/gameplay/track_geometry.gd")
const Controls = preload("res://scripts/gameplay/input_controller.gd")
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
	check(player.visual.get_child_count()>=30,"detailed winter rider meshes")
	var groups: Dictionary = {}
	for part: Node in player.visual.get_children():
		groups[str(part.get_meta("crash_group",""))]=true
	check(groups.size()==6 and groups.has("tube") and groups.has("torso"),"six anatomical crash groups")
	check(is_equal_approx(player.START_SPEED,15.0) and is_equal_approx(player.CRUISE_SPEED,25.0) and is_equal_approx(player.TURBO_SPEED,42.0),"original ride speeds preserved")
	var sectors: Dictionary = {}
	var peak: float = 0.0
	for frame: int in range(4800):
		await physics_frame
		sectors[geom.sector(geom.distance_at(player.position.z))] = true
		peak=maxf(peak,player.speed)
		if player.ended:
			break
	check(player.ended,"full neutral descent reaches finish")
	check(sectors.size()==6,"all six sectors visited")
	check(player.launch_count>=3,"three boost zones triggered")
	check(level.retries==0,"neutral path without forced collisions")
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
	rider.crash(Vector3(0,0,-25))
	check(is_instance_valid(rider.crash_rig) and not rider.visual.visible,"physical ejection separates rider from tube")
	var rigid_count: int = 0
	for node: Node in rider.crash_rig.get_children():
		if node is RigidBody3D: rigid_count+=1
	check(rigid_count==6,"rider details share six physical bodies")
	for frame: int in range(90):
		await physics_frame
	check(rider.crash_time<=0.0 and rider.visual.visible and not is_instance_valid(rider.crash_rig),"ejection ends with checkpoint recovery")
	recovery_level.queue_free()
	await process_frame
	print("FAILURES: ",failures)
	quit(0 if failures==0 else 1)
