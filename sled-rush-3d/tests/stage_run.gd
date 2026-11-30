extends SceneTree
## Headless run of one or all stages. args: [stage(1-5)|all] [neutral|<lane offset>]
const LevelScene = preload("res://scenes/levels/Level_01.tscn")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var which: Array = [0, 1, 2, 3, 4]
	if args.size() > 0 and args[0] != "all":
		which = [int(args[0]) - 1]
	for index: int in which:
		var level := LevelScene.instantiate()
		level.stage_index = index
		root.add_child(level)
		await physics_frame
		var crashes := 0
		level.player.crashed.connect(func() -> void:
			crashes += 1
			print("  crash at %.1f m" % (level.track.distance_at(level.player.position.z) * 1.5)))
		var ticks := 0
		while not level.player.ended and ticks < 60 * 200:
			await physics_frame
			ticks += 1
		print("STAGE %d: finished=%s time=%.2fs length=%.0fm retries=%d crashes=%d coins=%d score=%d" % [
			index + 1, level.player.ended, level.elapsed, level.track.length * 1.5, level.retries, crashes, level.coins, level.score])
		level.queue_free()
		await process_frame
	quit()
