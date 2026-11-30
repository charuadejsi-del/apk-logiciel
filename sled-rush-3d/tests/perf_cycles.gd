extends SceneTree
## Repeated stage cycles with a real renderer: frame stats per pass and leftovers after unload.
## args: seconds_per_pass profile(low|high) stages...
const LevelScene = preload("res://scenes/levels/Level_01.tscn")
func _initialize() -> void:
	call_deferred("_run")
func _stats(times: PackedFloat32Array) -> String:
	var sorted := times.duplicate()
	sorted.sort()
	var n := sorted.size()
	var over := 0
	for v: float in sorted:
		if v > 50.0:
			over += 1
	return "median=%.1f p95=%.1f max=%.1f >50ms=%d frames=%d" % [sorted[n / 2], sorted[mini(n - 1, int(n * 0.95))], sorted[n - 1], over, n]
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var seconds := float(a[0])
	var low := a[1] == "low"
	for k: int in range(2, a.size()):
		var index := int(a[k]) - 1
		var level = LevelScene.instantiate()
		level.stage_index = index
		level.waiting_for_start = true
		root.add_child(level)
		await process_frame
		level.set_menu_preferences(low, true)
		level.prewarm_begin()
		for f: int in range(3):
			await process_frame
		level.prewarm_end()
		await process_frame
		level.start_race()
		var times := PackedFloat32Array()
		var worst_at := 0.0
		var worst := 0.0
		var last := Time.get_ticks_usec()
		var started := last
		while float(Time.get_ticks_usec() - started) / 1e6 < seconds and not level.player.ended:
			await process_frame
			var now := Time.get_ticks_usec()
			var ms := float(now - last) / 1000.0
			last = now
			times.append(ms)
			if ms > worst:
				worst = ms
				worst_at = level.track.distance_at(level.player.position.z) * 1.5
		print("PASS stage %d: %s worst@%.0fm" % [index + 1, _stats(times), worst_at])
		level.queue_free()
		for f: int in range(4):
			await process_frame
		print("  after unload: objects=%d nodes=%d static_mem=%.1f MB" % [
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	quit()
