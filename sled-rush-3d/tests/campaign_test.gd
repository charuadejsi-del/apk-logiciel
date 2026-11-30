extends SceneTree
## Campaign regression tests: geometry continuity, stage durations, saves and migration.
const LevelScene = preload("res://scenes/levels/Level_01.tscn")
const Campaign = preload("res://scripts/campaign/campaign.gd")
const StageTrack = preload("res://scripts/campaign/stage_track.gd")
const Records = preload("res://scripts/core/venice_records.gd")
var failures := 0
func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	check(Campaign.COUNT == 5, "exactly five stages in Venice")
	for index: int in range(1, Campaign.COUNT):
		var track := StageTrack.new()
		track.setup(Campaign.stage(index))
		var worst_step := 0.0
		var worst_turn := 0.0
		var d := 0.0
		while d < track.length:
			worst_step = maxf(worst_step, absf(track.height_at(d + 0.1) - track.height_at(d)))
			worst_turn = maxf(worst_turn, absf(track.center_at(d + 0.1) - track.center_at(d)))
			d += 0.1
		check(worst_step < 0.09 and worst_turn < 0.09, "Venise %02d floor and line are continuous (dz %.3f dx %.3f)" % [index + 1, worst_step, worst_turn])
		var water_flat := true
		for sample: int in range(int(track.length)):
			if track.is_water(float(sample)) and track.is_water(float(sample) + 1.0) and track.surface(float(sample) - 6.0) == 3 and track.surface(float(sample) + 7.0) == 3:
				water_flat = water_flat and absf(track.height_at(float(sample) + 1.0) - track.height_at(float(sample))) < 0.001 or track.ramps.size() > 0
		check(water_flat, "Venise %02d water is level" % (index + 1))
	# Full descents: every stage finishes, without recovery, inside its design window.
	var windows: Array = [[42.0, 60.0], [55.0, 70.0], [60.0, 75.0], [65.0, 80.0], [75.0, 90.0]]
	var total := 0.0
	for index: int in range(Campaign.COUNT):
		var level := LevelScene.instantiate()
		level.stage_index = index
		root.add_child(level)
		await physics_frame
		var ticks := 0
		while not level.player.ended and ticks < 60 * 120:
			await physics_frame
			ticks += 1
		total += level.elapsed
		print("STAGE %d neutral %.2f s, %.0f m" % [index + 1, level.elapsed, level.track.length * 1.5])
		check(level.player.ended and level.retries == 0 and level.elapsed >= windows[index][0] and level.elapsed <= windows[index][1],
			"Venise %02d completes cleanly in %.1f s" % [index + 1, level.elapsed])
		check(level.split_boundaries.size() == level.split_names.size() and level.splits.size() == level.split_boundaries.size(),
			"Venise %02d records every split" % (index + 1))
		level.queue_free()
		await process_frame
	check(total >= 300.0 and total <= 375.0, "campaign glide time %.1f s inside 5:00-6:15" % total)
	_verify_saves()
	print("FAILURES: ", failures)
	quit()

func _verify_saves() -> void:
	var dir := "user://campaign_test"
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + file)
	# A V0.5.0 install: only the Venice 01 record file exists.
	# Exactly the keys written by V0.5.0 (venice_records.gd at commit 6299b2c).
	var legacy := ConfigFile.new()
	legacy.set_value("race", "best", 43.8)
	legacy.set_value("race", "ghost", PackedVector3Array([Vector3.ZERO, Vector3.ONE]))
	legacy.set_value("race", "splits", PackedFloat32Array())
	legacy.set_value("race", "runs", 4)
	legacy.set_value("style", "unlocked", 3)
	legacy.set_value("style", "equipped", 1)
	legacy.set_value("style", "ghost_visible", false)
	legacy.save(dir + "/venice_1242.cfg")
	var summary := Records.load_summary(dir + "/summary.cfg", dir + "/venice_1242.cfg", true)
	check(summary["stages"][0]["completed"] and is_equal_approx(summary["stages"][0]["best"], 43.8) and summary["stages"][0]["medal"] == "OR",
		"V0.5.0 record migrates into Venice 01 with its medal")
	check(summary["stages"][1]["unlocked"] and not summary["stages"][2]["unlocked"], "migration unlocks exactly Venice 02")
	check(Records.next_stage(summary) == 1, "Jouer continues at Venice 02 after an update")
	var reopened := Records.new()
	reopened.save_path = dir + "/venice_1242.cfg"
	reopened.load_preferences()
	check(reopened.ghost.size() == 2 and reopened.runs == 4 and reopened.equipped == 1 and not reopened.show_ghost,
		"old ghost, runs, colour and ghost choice untouched by the update")
	# Finishing stages writes separate files and unlocks the next one.
	var times: Array[float] = [60.0, 61.5, 64.0, 79.0]
	for index: int in range(1, Campaign.COUNT):
		var records := Records.new()
		records.configure(index)
		records.save_path = dir + "/stage_%d.cfg" % (index + 1)
		records.summary_path = dir + "/summary.cfg"
		records.load_preferences()
		var outcome := records.finish(times[index - 1], 0, 10, true, 0, false,
			PackedVector3Array([Vector3.ZERO, Vector3.ONE * float(index)]), PackedFloat32Array())
		check(outcome["medal"] == "OR" and outcome["new_record"], "Venise %02d gold and record saved" % (index + 1))
		summary = Records.load_summary(dir + "/summary.cfg", dir + "/venice_1242.cfg", true)
		if index < Campaign.COUNT - 1:
			check(summary["stages"][index + 1]["unlocked"], "Venise %02d unlocks the next stage" % (index + 1))
	var again := Records.new()
	again.configure(2)
	again.save_path = dir + "/stage_3.cfg"
	again.load_preferences()
	check(again.ghost.size() == 2 and again.ghost[1] == Vector3.ONE * 2.0 and is_equal_approx(again.best, 61.5),
		"each stage keeps its own ghost and record")
	var slower := again.finish(70.0, 2, 0, false, 0, false, PackedVector3Array(), PackedFloat32Array())
	again.load_preferences()
	check(not slower["new_record"] and is_equal_approx(again.best, 61.5) and again.best_medal == "OR",
		"replaying slower keeps the best record and medal")
	check(Records.next_stage(summary) == 4, "with all stages done Jouer goes back to the last played")
	# Passport: five distinct stamps unlock the Carnival tube and keep earlier colours.
	for index: int in range(Campaign.COUNT):
		var r := Records.new()
		r.configure(index)
		r.save_path = dir + ("/venice_1242.cfg" if index == 0 else "/stage_%d.cfg" % (index + 1))
		r.summary_path = dir + "/summary.cfg"
		r.style_path = dir + "/venice_1242.cfg"
		r.load_preferences()
		r.stamp_taken = index != 4
		r.finish(90.0, 1, 0, false, 0, false, PackedVector3Array(), PackedFloat32Array())
	summary = Records.load_summary(dir + "/summary.cfg", dir + "/venice_1242.cfg", true)
	check(summary["passport"] == 15, "four stamps recorded, the fifth still missing")
	var style := ConfigFile.new()
	style.load(dir + "/venice_1242.cfg")
	check((int(style.get_value("style", "unlocked", 1)) & Records.CARNIVAL_SKIN) == 0, "Carnival tube stays locked with four stamps")
	var last := Records.new()
	last.configure(4)
	last.save_path = dir + "/stage_5.cfg"
	last.summary_path = dir + "/summary.cfg"
	last.style_path = dir + "/venice_1242.cfg"
	last.load_preferences()
	last.stamp_taken = true
	last.finish(85.0, 0, 0, true, 1, true, PackedVector3Array(), PackedFloat32Array())
	last.finish(84.0, 0, 0, true, 1, true, PackedVector3Array(), PackedFloat32Array())
	summary = Records.load_summary(dir + "/summary.cfg", dir + "/venice_1242.cfg", true)
	style.load(dir + "/venice_1242.cfg")
	var owned := int(style.get_value("style", "unlocked", 1))
	check(summary["passport"] == 31, "fifth stamp completes the passport; collecting it again changes nothing")
	check((owned & Records.CARNIVAL_SKIN) != 0 and (owned & 2) != 0, "Carnival tube unlocked and the gold tube kept")
	var stage_best: float = summary["stages"][4]["best"]
	var first := Records.save_training(4, 12.5, dir + "/summary.cfg")
	var second := Records.save_training(4, 13.0, dir + "/summary.cfg")
	summary = Records.load_summary(dir + "/summary.cfg", dir + "/venice_1242.cfg", true)
	check(first == 0.0 and is_equal_approx(second, 12.5) and is_equal_approx(summary["stages"][4]["training"], 12.5)
		and is_equal_approx(summary["stages"][4]["best"], stage_best), "training best kept apart from the campaign record")
