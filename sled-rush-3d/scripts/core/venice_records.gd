extends RefCounted
## Local records, one file per stage. Venice 01 keeps its historic file so records, ghost,
## colours and choices from V0.5.0 carry over unchanged. A campaign summary is kept apart.
const Campaign = preload("res://scripts/campaign/campaign.gd")
const SAVE_PATH := "user://venice_1242.cfg"
const SUMMARY_PATH := "user://venice_campaign.cfg"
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
var stage := 0
var completed := false
var best_medal := ""
var summary_path := SUMMARY_PATH

func configure(index: int) -> void:
	stage = index
	save_path = SAVE_PATH if index == 0 else "user://venice_%02d_v%d.cfg" % [index + 1, Campaign.VERSION]

func load_preferences() -> void:
	var file := ConfigFile.new()
	if can_save and stage > 0:
		_load_shared_style()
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
	if stage == 0:
		skins = (int(file.get_value("style", "unlocked", 1)) & 7) | 1
		equipped = clampi(int(file.get_value("style", "equipped", 0)), 0, COLORS.size() - 1)
		if not _owns(equipped):
			equipped = 0
		show_ghost = bool(file.get_value("style", "ghost_visible", true))
	completed = bool(file.get_value("race", "completed", runs > 0))
	best_medal = str(file.get_value("race", "medal", medal_for(best, 0) if best > 0.0 else ""))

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
	file.set_value("race", "completed", completed)
	file.set_value("race", "medal", best_medal)
	# Replace only after the complete new file has been written.
	var temporary := save_path + ".tmp"
	if file.save(temporary) == OK:
		DirAccess.rename_absolute(temporary, save_path)

func _load_shared_style() -> void:
	# Colours and ghost visibility are player-wide settings kept in the Venice 01 file.
	var style := ConfigFile.new()
	if style.load(SAVE_PATH) != OK:
		return
	skins = (int(style.get_value("style", "unlocked", 1)) & 7) | 1
	equipped = clampi(int(style.get_value("style", "equipped", 0)), 0, COLORS.size() - 1)
	if not _owns(equipped):
		equipped = 0
	show_ghost = bool(style.get_value("style", "ghost_visible", true))

func challenge() -> String:
	if stage > 0:
		return Campaign.CHALLENGES[stage]
	return CHALLENGES[runs % CHALLENGES.size()]

func medal_for(time: float, retries: int) -> String:
	var limits: Array = Campaign.MEDALS[stage]
	if retries == 0 and time <= float(limits[0]):
		return "OR"
	if time <= float(limits[1]):
		return "ARGENT"
	return "BRONZE"

static func medal_rank(medal: String) -> int:
	return ["", "BRONZE", "ARGENT", "OR"].find(medal)

func _write_summary() -> void:
	if not can_save:
		return
	var file := ConfigFile.new()
	file.load(summary_path)
	var key := "stage_%d" % (stage + 1)
	file.set_value(key, "completed", completed)
	file.set_value(key, "best", best)
	file.set_value(key, "medal", best_medal)
	file.set_value("campaign", "last_stage", stage)
	file.save(summary_path)

## Reads the campaign summary, migrating a V0.5.0 install from the Venice 01 record file.
static func load_summary(path := SUMMARY_PATH, legacy_path := SAVE_PATH, force := false) -> Dictionary:
	var file := ConfigFile.new()
	if DisplayServer.get_name() == "headless" and not force:
		pass
	elif file.load(path) != OK:
		var legacy := new()
		legacy.save_path = legacy_path
		legacy.summary_path = path
		legacy.load_preferences()
		if legacy.runs > 0:
			legacy._write_summary()
			file.load(path)
	var stages: Array = []
	for index: int in range(Campaign.COUNT):
		var key := "stage_%d" % (index + 1)
		stages.append({"completed": bool(file.get_value(key, "completed", false)),
			"best": float(file.get_value(key, "best", 0.0)), "medal": str(file.get_value(key, "medal", ""))})
	for index: int in range(Campaign.COUNT):
		stages[index]["unlocked"] = index == 0 or bool(stages[index - 1]["completed"])
	var last := clampi(int(file.get_value("campaign", "last_stage", 0)), 0, Campaign.COUNT - 1)
	return {"stages": stages, "last": last}

## The stage that "Jouer" continues: the first unfinished unlocked stage, else the last played.
static func next_stage(summary: Dictionary) -> int:
	var stages: Array = summary["stages"]
	for index: int in range(stages.size()):
		if stages[index]["unlocked"] and not stages[index]["completed"]:
			return index
	return int(summary["last"])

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
	if stage > 0:
		goal = rival
	var medal := medal_for(time, retries)
	completed = true
	if medal_rank(medal) > medal_rank(best_medal):
		best_medal = medal
	var old_best := best
	var previous_splits := best_splits.duplicate()
	var new_record := retries == 0 and (best <= 0.0 or time < best)
	if new_record:
		best = time
		ghost = samples.duplicate()
		best_splits = splits.duplicate()
	var previous_skins := skins
	if stage == 0 and rival:
		skins |= 2
	if stage == 0 and ice:
		skins |= 4
	runs += 1
	save()
	_write_summary()
	return {"medal": medal, "challenge": mission, "goal": goal, "new_record": new_record,
		"old_best": old_best, "delta": time - old_best, "unlocked": skins ^ previous_skins,
		"previous_splits": previous_splits}
