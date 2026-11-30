extends RefCounted
## Local records are keyed to the current 1,242 m route and ghost sampling rate.
const SAVE_PATH := "user://venice_1242.cfg"
const STEP := 0.10
const MAX_SAMPLES := 6000
const SPLIT_COUNT := 7
const COLORS: Array[Color] = [Color("#0866d8"), Color("#e8a940"), Color("#52ced7")]
const COLOR_NAMES: Array[String] = ["Bleu", "Or vénitien", "Glace"]
const CHALLENGES: Array[String] = ["Devance la gondole", "Collecte 20 pièces", "Termine sans reprise", "Traverse les deux anneaux"]

var save_path := SAVE_PATH
var best := 0.0
var ghost := PackedVector3Array()
var best_splits := PackedFloat32Array()
var runs := 0
var skins := 1
var equipped := 0
var show_ghost := true
var can_save := true

func load_preferences() -> void:
	var file := ConfigFile.new()
	if not can_save or file.load(save_path) != OK:
		return
	best = maxf(float(file.get_value("race", "best", 0.0)), 0.0)
	var samples: Variant = file.get_value("race", "ghost", PackedVector3Array())
	var splits: Variant = file.get_value("race", "splits", PackedFloat32Array())
	if samples is PackedVector3Array and samples.size() >= 2 and samples.size() <= MAX_SAMPLES:
		ghost = samples
	if splits is PackedFloat32Array and splits.size() == SPLIT_COUNT:
		best_splits = splits
	runs = maxi(int(file.get_value("race", "runs", 0)), 0)
	skins = (int(file.get_value("style", "unlocked", 1)) & 7) | 1
	equipped = clampi(int(file.get_value("style", "equipped", 0)), 0, COLORS.size() - 1)
	if not _owns(equipped):
		equipped = 0
	show_ghost = bool(file.get_value("style", "ghost_visible", true))

func save() -> void:
	if not can_save:
		return
	var file := ConfigFile.new()
	file.set_value("race", "best", best)
	file.set_value("race", "ghost", ghost)
	file.set_value("race", "splits", best_splits)
	file.set_value("race", "runs", runs)
	file.set_value("style", "unlocked", skins)
	file.set_value("style", "equipped", equipped)
	file.set_value("style", "ghost_visible", show_ghost)
	# Replace only after the complete new file has been written.
	var temporary := save_path + ".tmp"
	if file.save(temporary) == OK:
		DirAccess.rename_absolute(temporary, save_path)

func challenge() -> String:
	return CHALLENGES[runs % CHALLENGES.size()]

func cycle_color() -> void:
	for step: int in range(1, COLORS.size() + 1):
		var next := (equipped + step) % COLORS.size()
		if _owns(next):
			equipped = next
			save()
			return

func _owns(index: int) -> bool:
	return (skins & (1 << index)) != 0

func finish(time: float, retries: int, coins: int, rival: bool, rings: int, ice: bool,
		samples: PackedVector3Array, splits: PackedFloat32Array) -> Dictionary:
	var mission := challenge()
	var goal := [rival, coins >= 20, retries == 0, rings >= 2][runs % CHALLENGES.size()] as bool
	var medal := "BRONZE"
	if retries == 0 and time <= 44.0:
		medal = "OR"
	elif time <= 49.0:
		medal = "ARGENT"
	var old_best := best
	var previous_splits := best_splits.duplicate()
	var new_record := retries == 0 and (best <= 0.0 or time < best)
	if new_record:
		best = time
		ghost = samples.duplicate()
		best_splits = splits.duplicate()
	var previous_skins := skins
	if rival:
		skins |= 2
	if ice:
		skins |= 4
	runs += 1
	save()
	return {"medal": medal, "challenge": mission, "goal": goal, "new_record": new_record,
		"old_best": old_best, "delta": time - old_best, "unlocked": skins ^ previous_skins,
		"previous_splits": previous_splits}
