extends SceneTree
## Renders gameplay captures from the running game. args: stage(1-5) d1 d2 ... (design units)
const LevelScene = preload("res://scenes/levels/Level_01.tscn")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var index := int(args[0]) - 1
	var level := LevelScene.instantiate()
	level.stage_index = index
	level.waiting_for_start = true
	root.add_child(level)
	await process_frame
	level.set_menu_preferences(false, true)
	level.start_race()
	level.hud.hide()
	for k: int in range(1, args.size()):
		var d := float(args[k])
		level.player.global_position = level.track.point(d) + Vector3.UP * 0.65
		level.player.snap_interpolation()
		level.camera.initialized = false
		level.camera._has_pose = false
		for f: int in range(14):
			await process_frame
		var image := root.get_viewport().get_texture().get_image()
		image.save_png("/tmp/shots/s%d_%04d.png" % [index + 1, int(d)])
	quit()
