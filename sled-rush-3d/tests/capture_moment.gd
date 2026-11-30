extends SceneTree
## Captures a real gameplay frame after riding from d0 toward a lane. args: stage d0 lane seconds name [low]
const LevelScene = preload("res://scenes/levels/Level_01.tscn")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var level = LevelScene.instantiate()
	level.stage_index = int(a[0]) - 1
	level.waiting_for_start = true
	root.add_child(level)
	await process_frame
	level.set_menu_preferences(a.size() > 5 and a[5] == "low", true)
	level.start_race()
	var d0 := float(a[1])
	level.player.global_position = level.track.point(d0) + Vector3.UP * 0.65
	level.player.snap_interpolation()
	level.camera.initialized = false
	level.camera._has_pose = false
	var lane := float(a[2])
	var t := 0.0
	while t < float(a[3]):
		var d: float = level.track.distance_at(level.player.position.z)
		var off: float = level.player.position.x - level.track.center_at(d)
		level.player.controls.finger = 0
		level.player.controls.steer = clampf((lane - off) * 0.5 - level.player.lateral * 0.06, -1.0, 1.0)
		await physics_frame
		t += 1.0 / 60.0
	for k: int in range(3):
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/moments/%s.png" % a[4])
	quit()
