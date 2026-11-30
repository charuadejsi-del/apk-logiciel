extends SceneTree
## Reproducible frame-pacing probe. Run with a real renderer (not --headless):
##   godot --path . --resolution 405x720 --script res://tests/perf_probe.gd -- [seconds] [low]
## Writes one CSV line per rendered frame: frame time, physics steps, track distance,
## and how far the rider moved ON SCREEN (a "stop" is a frame with ~0 visible motion).
const LevelScene = preload("res://scenes/levels/Level_01.tscn")
const Track = preload("res://scripts/gameplay/track_geometry.gd")

var level: Node
var last_usec := 0
var last_shown := Vector3.ZERO
var physics_steps := 0
var rows := PackedStringArray()
var duration := 30.0
var started_usec := 0
var low := false
var last_banner := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		duration = float(args[0])
	level = LevelScene.instantiate()
	for arg: String in args:
		if arg.begins_with("stage="):
			level.stage_index = int(arg.substr(6)) - 1
	level.waiting_for_start = true
	low = args.size() > 1 and args[1] == "low"
	root.add_child(level)
	physics_frame.connect(func() -> void: physics_steps += 1)
	process_frame.connect(_on_frame)
	call_deferred("_begin")

func _begin() -> void:
	await process_frame
	level.set_menu_preferences(low, true)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("fps="):
			Engine.max_fps = int(arg.substr(4))
	if OS.get_cmdline_user_args().has("nointerp"):
		level.player.interpolate = false
		level.camera.interpolate = false
	await process_frame
	if not OS.get_cmdline_user_args().has("noprewarm"):
		level.prewarm_begin()
		for i: int in range(3):
			await process_frame
		level.prewarm_end()
	await process_frame
	level.start_race()
	started_usec = Time.get_ticks_usec()
	last_usec = started_usec
	last_shown = _shown()
	rows.append("t_s,frame_ms,physics_steps,distance_m,screen_motion_m,event")

func _shown() -> Vector3:
	var p: Node3D = level.player
	if p.has_method("shown_position"):
		return p.shown_position()
	return p.visual.global_position

func _on_frame() -> void:
	if started_usec == 0:
		return
	var now := Time.get_ticks_usec()
	var frame_ms := float(now - last_usec) / 1000.0
	last_usec = now
	var shown := _shown()
	var motion := shown.distance_to(last_shown)
	last_shown = shown
	var d: float = level.track.distance_at(level.player.position.z) * Track.LONG_SCALE
	var event := ""
	if level.player.crash_time > 0.0:
		event = "crash"
	elif level.player.water_mode:
		event = "water"
	var banner: String = level.hud.banner.text
	if banner != last_banner:
		event += "|banner:" + banner
		last_banner = banner
	rows.append("%.3f,%.2f,%d,%.1f,%.3f,%s" % [float(now - started_usec) / 1e6, frame_ms, physics_steps, d, motion, event])
	physics_steps = 0
	if float(now - started_usec) / 1e6 >= duration or level.player.ended:
		var out := FileAccess.open("user://perf_probe.csv", FileAccess.WRITE)
		out.store_string("\n".join(rows) + "\n")
		out.close()
		print("PROBE_DONE ", ProjectSettings.globalize_path("user://perf_probe.csv"), " frames=", rows.size() - 1)
		quit()
