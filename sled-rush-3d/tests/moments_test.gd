extends SceneTree
## Plays the five signature moments with a steering autopilot and checks their outcomes.
const LevelScene = preload("res://scenes/levels/Level_01.tscn")
const Campaign = preload("res://scripts/campaign/campaign.gd")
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

func _make(index: int, from: float, train := false, to := 0.0):
	var level = LevelScene.instantiate()
	level.stage_index = index
	if train:
		level.training = true
		level.training_from = from
		level.training_to = to
	root.add_child(level)
	await physics_frame
	if not train and from > 2.0:
		level.player.global_position = level.track.point(from) + Vector3.UP * 0.65
		level.player.snap_interpolation()
		level.player.checkpoint = level.player.global_position
	return level

## Steers toward plan lanes [[from, to, lane], ...] (or "rival") until distance `until`.
func _drive(level, plan: Array, until: float, max_seconds := 60.0) -> void:
	var rider = level.player
	rider.controls.finger = 0
	var ticks := 0
	while ticks < int(max_seconds * 60.0) and not rider.ended:
		var d: float = level.track.distance_at(rider.position.z)
		if d >= until:
			break
		var target := 0.0
		for step: Array in plan:
			if d >= float(step[0]) and d < float(step[1]):
				if str(step[2]) == "rival" and level.harbor.rival != null:
					target = level.harbor.rival.position.x - level.track.center_at(d)
				else:
					target = float(step[2])
		var offset: float = rider.position.x - level.track.center_at(d)
		rider.controls.finger = 0
		rider.controls.steer = clampf((target - offset) * 0.5 - rider.lateral * 0.06, -1.0, 1.0)
		await physics_frame
		ticks += 1
	rider.controls.reset()

func _run() -> void:
	# Venice 01: the awning sheds its snow and the hidden passage holds the first stamp.
	var v1 = await _make(0, 50.0)
	await _drive(v1, [[60.0, 104.0, -4.3]], 110.0)
	check(v1.moments.revealed(), "V01 the snow curtain falls before the passage")
	check(v1.stamp_taken, "V01 hidden passage gives the « Pont » stamp")
	check(v1.retries == 0, "V01 passage entry and exit are clean")
	check(v1.moments.rang_start or v1.moments.bell.stream == null, "V01 bell wired at the start")
	v1.queue_free()
	await process_frame

	# Venice 02: gallery vs main road, against the synced cart.
	var gal = await _make(1, 150.0)
	var t0: float = gal.elapsed
	await _drive(gal, [[150.0, 186.0, -5.3], [186.0, 258.0, -5.3], [258.0, 300.0, -2.0]], 262.0)
	var gallery_time: float = gal.elapsed - t0
	var cart_d: float = gal.track.distance_at(gal.harbor.cart.position.z)
	check(gal.stamp_taken and gal.harbor.gallery_clean and gal.retries == 0, "V02 gallery: stamp « Chariot », no hit")
	check(gal.track.distance_at(gal.player.position.z) > cart_d, "V02 gallery rider comes out ahead of the cart")
	gal.queue_free()
	await process_frame
	var road = await _make(1, 150.0)
	t0 = road.elapsed
	await _drive(road, [[150.0, 300.0, 0.0]], 262.0)
	var road_time: float = road.elapsed - t0
	check(road.retries == 0, "V02 main road stays practicable past the cart")
	check(gallery_time < road_time - 0.3, "V02 gallery really saves time (%.2f s vs %.2f s)" % [gallery_time, road_time])
	print("V02 gallery %.2f s, main road %.2f s" % [gallery_time, road_time])
	road.queue_free()
	await process_frame

	# Venice 03: holding the wake charges turbo; win and loss both finish the stage.
	var win = await _make(2, 280.0)
	await _drive(win, [[280.0, 290.0, 0.0], [290.0, 560.0, "rival"], [560.0, 2000.0, 0.0]], 2000.0, 120.0)
	check(win.harbor.wake_gains >= 1, "V03 wake charged turbo %d time(s)" % win.harbor.wake_gains)
	check(win.player.ended, "V03 stage finishes after the regatta (wake line)")
	print("V03 wake line: beaten=%s retries=%d" % [win.harbor.rival_beaten, win.retries])
	var won_result: bool = win.harbor.rival_beaten
	win.queue_free()
	await process_frame
	var lose = await _make(2, 280.0)
	await _drive(lose, [[280.0, 2000.0, 2.5]], 2000.0, 120.0)
	check(lose.harbor.race_done and not lose.harbor.rival_beaten and lose.player.ended, "V03 a lost regatta still finishes the stage")
	lose.queue_free()
	await process_frame
	var dock = await _make(2, 330.0)
	await _drive(dock, [[330.0, 470.0, 6.4], [470.0, 2000.0, 0.0]], 600.0, 60.0)
	check(dock.stamp_taken, "V03 dock ramp jump collects the « Rame » stamp in the air")
	print("V03 dock line: beaten=%s retries=%d" % [dock.harbor.rival_beaten, dock.retries])
	check(won_result or dock.harbor.rival_beaten, "V03 the regatta can be won")
	dock.queue_free()
	await process_frame

	# Venice 04: the lantern alley holds the mask; the theatre cart leaves a lane.
	var alley = await _make(3, 360.0)
	await _drive(alley, [[360.0, 412.0, -4.0], [412.0, 488.0, -4.6], [488.0, 520.0, 0.0]], 500.0)
	check(alley.stamp_taken and alley.harbor.gates_passed >= 3 and alley.retries == 0, "V04 alley: three lanterns and the « Masque »")
	alley.queue_free()
	await process_frame

	# Venice 05: both final lines reach the finish.
	var jump = await _make(4, 1180.0)
	await _drive(jump, [[1180.0, 1250.0, 0.0], [1250.0, 1345.0, 4.4], [1345.0, 2000.0, 0.0]], 2000.0)
	check(jump.harbor.final_ring and jump.stamp_taken and jump.player.ended, "V05 inner jump: ring, « Fanion » between the flags, finish")
	jump.queue_free()
	await process_frame
	var curve = await _make(4, 1180.0)
	await _drive(curve, [[1180.0, 2000.0, -2.0]], 2000.0)
	check(curve.player.ended and curve.retries == 0, "V05 outer curve reaches the line cleanly")
	curve.queue_free()
	await process_frame

	# Deliberate collision: ejection, recovery, finish after recovery.
	var crash = await _make(1, 20.0)
	await _drive(crash, [[20.0, 45.0, 2.6]], 37.0, 20.0)
	for k: int in range(150):
		await physics_frame
	await _drive(crash, [[0.0, 2000.0, 0.0]], 2000.0, 120.0)
	print("crash test: retries=%d ended=%s d=%.0f" % [crash.retries, crash.player.ended, crash.track.distance_at(crash.player.position.z)])
	check(crash.retries >= 1 and crash.player.ended, "deliberate crash: ejection, recovery and finish")
	crash.queue_free()
	await process_frame

	# Training: passage replay stored apart from the campaign record.
	var train = await _make(4, 1180.0, true, 1440.0)
	train.start_race()
	await _drive(train, [[1180.0, 2000.0, 0.0]], 2000.0)
	for k: int in range(5):
		await physics_frame
	check(train.training_done and train.records.best == 0.0, "training ends at the passage and leaves campaign records alone")
	train.queue_free()
	await process_frame

	# Precision avoidance pays once, after a clean pass only.
	var near = await _make(2, 80.0)
	near.near_misses.clear()
	var hits := 0
	near.near_pending[999] = near.crash_serial
	near.crash_serial += 1
	near._near_check(999, near.player.position + Vector3(1.5, 0, 0), near.player.position.z + 5.0)
	check(not near.near_misses.has(999) or near.score == 0, "precision bonus withheld after a crash in the window")
	near.queue_free()
	print("FAILURES: ", failures)
	quit()
