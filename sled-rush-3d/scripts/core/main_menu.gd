extends Node3D
## Application flow: veil (matches the Android/Godot splash) → shader prewarm → 3-shot opening
## signed "powerd by Fares" → Venice menu → stage loading → countdown → race → results.

const Race = preload("res://scenes/levels/Level_01.tscn")
const Level = preload("res://scripts/core/level.gd")
const Opening = preload("res://scripts/venice/opening_shot.gd")
const Records = preload("res://scripts/core/venice_records.gd")
const Campaign = preload("res://scripts/campaign/campaign.gd")
const LogoIntro = preload("res://scripts/ui/logo_intro.gd")
const CREDIT := "Powerd by Fares Kahoul"
const SPLASH_COLOR := Color(0.043, 0.098, 0.176, 1)
const COUNTDOWN_SECONDS := 3.0
const INPUT_GUARD := 0.35
const PREWARM_FRAMES := 3

enum Screen { VEIL, INTRO, MENU, STAGES, LOADING, COUNTDOWN, RACE, PAUSED, JOURNEY }

var screen := Screen.VEIL
var clock := 0.0
var guard := 0.0
var frames := 0
var level: Level
var opening: Opening
var logo: LogoIntro
var menu_clock := 0.0
var motif_played := false
var stage := 0
var summary: Dictionary = {}
var muted := false
var low := false
var arabic := false
var switching := false
var resume_screen := Screen.MENU
var training_mode := false
var challenge_hint: Label
var journey_panel: PanelContainer
var journey_rows: VBoxContainer

var overlay: CanvasLayer
var veil: ColorRect
var veil_logo: TextureRect
var veil_text: Label
var shade: ColorRect
var credit_band: ColorRect
var credit: Label
var title: Label
var strap: Label
var intro_skip: Button
var menu_box: VBoxContainer
var stage_label: Label
var stage_detail: Label
var play: Button
var stages_button: Button
var sound: Button
var quality: Button
var ghost: Button
var style: Button
var stage_panel: PanelContainer
var stage_rows: VBoxContainer
var counter: Label
var pause_panel: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	arabic = OS.get_locale_language() == "ar"
	summary = Records.load_summary()
	stage = Records.next_stage(summary)
	_build_interface()
	_create_level(0)
	low = Engine.max_fps == 30
	muted = level.audio.muted
	opening = Opening.new()
	level.add_child(opening)
	opening.build(level.track, level.player, level.camera, level.streetscape.masonry, level.streetscape.batch.material_ids)
	logo.pose(0.0)
	opening.logo_radius = logo.opening_radius
	opening.pose(0.0)
	_refresh()
	_apply_screen()

func _process(delta: float) -> void:
	clock += delta
	guard = maxf(0.0, guard - delta)
	match screen:
		Screen.VEIL:
			frames += 1
			# Compile every material once behind the opaque veil, then reveal the opening.
			if frames == 1:
				level.prewarm_begin()
			elif frames == 1 + PREWARM_FRAMES:
				level.prewarm_end()
				opening.pose(0.0)
				_change_screen(Screen.INTRO)
				level.audio.play_event("drop")
		Screen.INTRO:
			logo.pose(clock)
			opening.logo_radius = logo.opening_radius
			opening.pose(clock)
			logo.visible = clock < LogoIntro.DIVE_END + 0.05
			title.modulate.a = smoothstep(Opening.SHOT_3, Opening.SHOT_3 + 0.5, clock)
			strap.modulate.a = smoothstep(Opening.SHOT_3 + 0.4, Opening.SHOT_3 + 0.9, clock)
			var sign := smoothstep(Opening.SHOT_3 + 0.1, Opening.SHOT_3 + 0.7, clock)
			credit.modulate.a = sign
			credit_band.modulate.a = sign
			intro_skip.modulate.a = smoothstep(0.4, 0.8, clock)
			if clock >= Opening.SHOT_3 and not motif_played:
				motif_played = true
				level.audio.play_event("motif")
			if clock >= Opening.DURATION:
				_show_menu()
		Screen.MENU, Screen.STAGES:
			menu_clock += delta
			if is_instance_valid(opening):
				opening.pose(Opening.DURATION + menu_clock)
			else:
				var turn := sin(menu_clock * 0.19) * 0.33
				_preview(13.0 + turn, 5.8 + turn, 3.8, 22.0)
			menu_box.modulate.a = smoothstep(0.0, 0.3, clock)
		Screen.LOADING:
			frames += 1
			if frames == 2:
				level.prewarm_begin()
			elif frames == 2 + PREWARM_FRAMES:
				level.prewarm_end()
				_start_countdown()
		Screen.COUNTDOWN:
			veil.color.a = 1.0 - smoothstep(0.0, 0.3, clock)
			veil_text.modulate.a = veil.color.a
			counter.text = str(ceili(COUNTDOWN_SECONDS - clock))
			var phase := fposmod(clock, 1.0)
			counter.scale = Vector2.ONE * lerpf(1.24, 1.0, smoothstep(0.0, 0.35, phase))
			if clock >= COUNTDOWN_SECONDS:
				_change_screen(Screen.RACE)
				level.start_race()
				level.hud.flash(_words("C’EST PARTI !", "انطلق!"))

func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_PAUSED and what != NOTIFICATION_APPLICATION_FOCUS_OUT:
		return
	match screen:
		Screen.VEIL, Screen.INTRO:
			if is_instance_valid(opening):
				_show_menu()
		Screen.COUNTDOWN:
			clock = 0.0
		Screen.RACE:
			if is_instance_valid(level) and not level.player.ended:
				resume_screen = Screen.RACE
				get_tree().paused = true
				level.audio.set_driving(false)
				_change_screen(Screen.PAUSED)

func _preview(d: float, side: float, height: float, focus: float) -> void:
	level.camera.position = level.track.point(d, side) + Vector3.UP * height
	level.camera.look_at(level.track.point(focus) + Vector3.UP * 1.1, Vector3.UP)

func _menu_pose() -> void:
	var d := 19.0
	level.player.position = level.track.point(d) + Vector3.UP * 0.66
	level.player.visual.rotation = Vector3.ZERO
	var tangent := level.track.tangent_at(d)
	level.player.visual.rotation.y = atan2(-tangent.x, -tangent.z)
	level.camera.fov = 69.0
	_preview(13.0, 5.8, 3.8, 22.0)

func _show_menu() -> void:
	if screen != Screen.INTRO and screen != Screen.VEIL:
		return
	if screen == Screen.VEIL and frames >= 1:
		level.prewarm_end()
	logo.visible = false
	if is_instance_valid(opening):
		opening.finish()
		opening.pose(Opening.DURATION)
	else:
		_menu_pose()
	if not motif_played:
		motif_played = true
		level.audio.play_event("motif")
	_change_screen(Screen.MENU)

func _accepting() -> bool:
	return guard <= 0.0 and not switching

func _launch(index: int, train := false) -> void:
	if not _accepting() or not (screen in [Screen.MENU, Screen.STAGES, Screen.JOURNEY]):
		return
	if not summary["stages"][index]["unlocked"] or (train and not summary["stages"][index]["completed"]):
		return
	stage = index
	training_mode = train
	_load_stage(index)

func _load_stage(index: int) -> void:
	switching = true
	get_tree().paused = false
	veil_text.text = Campaign.title(index, arabic)
	if training_mode:
		veil_text.text += "\n" + _words("Entraînement · ", "تدريب · ") + _passage(index)
	_change_screen(Screen.LOADING)
	call_deferred("_rebuild", index)

func _rebuild(index: int) -> void:
	if is_instance_valid(level):
		remove_child(level)
		level.queue_free()
	_create_level(index, training_mode)
	level.set_menu_preferences(low, muted)
	frames = 0
	switching = false

func _start_countdown() -> void:
	var at: float = level.training_from if training_mode else 2.0
	level.player.position = level.track.point(at) + Vector3.UP * 0.65
	var tangent := level.track.tangent_at(at)
	level.player.visual.rotation.y = atan2(-tangent.x, -tangent.z)
	_preview(at - 4.2, 0.0, 3.2, at + 4.0)
	# The optional objective is presented once, before the start.
	var goal: String = level.challenge_text()
	challenge_hint.text = (_words("Passage : ", "المقطع: ") + _passage(stage)) if training_mode else (
		(_words("Défi : ", "التحدي: ") + goal) if goal != "" else "")
	_change_screen(Screen.COUNTDOWN)
	counter.text = "3"
	counter.pivot_offset = counter.size * 0.5

func _change_screen(next: Screen) -> void:
	screen = next
	clock = 0.0
	guard = INPUT_GUARD
	_apply_screen()

func _apply_screen() -> void:
	var menu := screen == Screen.MENU
	veil.visible = screen in [Screen.LOADING, Screen.COUNTDOWN]
	if screen == Screen.LOADING:
		veil.color.a = 1.0
	veil_logo.visible = false
	logo.visible = screen == Screen.VEIL or (screen == Screen.INTRO and clock < LogoIntro.DIVE_END + 0.05)
	veil_text.visible = screen in [Screen.LOADING, Screen.COUNTDOWN]
	veil_text.modulate.a = 1.0
	shade.visible = menu or screen == Screen.STAGES or screen == Screen.JOURNEY
	credit.visible = screen in [Screen.INTRO, Screen.MENU, Screen.STAGES]
	credit_band.visible = credit.visible
	if screen != Screen.INTRO:
		credit.modulate.a = 1.0
		credit_band.modulate.a = 1.0
	title.visible = screen in [Screen.INTRO, Screen.MENU]
	strap.visible = title.visible
	if menu:
		title.modulate.a = 1.0
		strap.modulate.a = 1.0
	intro_skip.visible = screen == Screen.INTRO
	menu_box.visible = menu
	stage_panel.visible = screen == Screen.STAGES
	counter.visible = screen == Screen.COUNTDOWN
	challenge_hint.visible = screen == Screen.COUNTDOWN
	journey_panel.visible = screen == Screen.JOURNEY
	pause_panel.visible = screen == Screen.PAUSED
	if menu:
		play.disabled = false
		play.grab_focus()

func _passage(index: int) -> String:
	return Campaign.PASSAGES_AR[index] if arabic else str(Campaign.PASSAGES[index][0])

func _create_level(index: int, train := false) -> void:
	level = Race.instantiate() as Level
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	level.stage_index = index
	if train:
		level.training = true
		level.training_from = float(Campaign.PASSAGES[index][1])
		level.training_to = float(Campaign.PASSAGES[index][2])
	level.waiting_for_start = true
	level.replay_requested.connect(_queue_restart.bind("replay"))
	level.menu_requested.connect(_queue_restart.bind("menu"))
	level.next_requested.connect(_queue_restart.bind("next"))
	level.finished_stage.connect(_on_stage_finished)
	add_child(level)
	level.hud.journey_requested.connect(_queue_restart.bind("journey"))

func _on_stage_finished(index: int, _outcome: Dictionary) -> void:
	summary = Records.load_summary()
	level.hud.journey_button.visible = true
	if index == Campaign.COUNT - 1:
		level.hud.result_label.text += "\n\n" + _campaign_report()
	_refresh()

func _campaign_report() -> String:
	var lines := PackedStringArray([_words("BILAN DE VENISE", "حصيلة البندقية")])
	var total := 0.0
	for index: int in range(Campaign.COUNT):
		var info: Dictionary = summary["stages"][index]
		var best: float = info["best"]
		total += best
		lines.append("%02d  %s  %s" % [index + 1, info["medal"] if info["medal"] != "" else "—",
			("%.1f s" % best) if best > 0.0 else "—"])
	lines.append(_words("Total sans reprise  %.1f s", "المجموع  %.1f ث") % total)
	return "\n".join(lines)

func _queue_restart(action: String) -> void:
	if switching:
		return
	switching = true
	call_deferred("_restart", action)

func _restart(action: String) -> void:
	low = Engine.max_fps == 30
	muted = level.audio.muted
	switching = false
	summary = Records.load_summary()
	if action == "next" and stage < Campaign.COUNT - 1 and summary["stages"][stage + 1]["unlocked"]:
		stage += 1
		_load_stage(stage)
		return
	if action == "replay":
		_load_stage(stage)
		return
	training_mode = false
	remove_child(level)
	level.queue_free()
	_create_level(stage)
	level.set_menu_preferences(low, muted)
	_refresh()
	_menu_pose()
	_change_screen(Screen.JOURNEY if action == "journey" else Screen.MENU)

func _refresh() -> void:
	sound.text = _words("Son coupé", "الصوت مغلق") if muted else _words("Son activé", "الصوت شغّال")
	quality.text = "30 FPS" if low else "60 FPS"
	var style_records := Records.new()
	style_records.load_preferences()
	ghost.text = _words("Fantôme : oui", "الشبح: نعم") if style_records.show_ghost else _words("Fantôme : non", "الشبح: لا")
	style.text = Records.COLOR_NAMES[style_records.equipped]
	var info: Dictionary = summary["stages"][stage]
	stage_label.text = Campaign.title(stage, arabic)
	var best: float = info["best"]
	var done := 0
	for entry: Dictionary in summary["stages"]:
		done += 1 if entry["completed"] else 0
	stage_detail.text = "%s   ·   %s   ·   %d/5" % [
		(_words("Record %.2f s", "الرقم %.2f ث") % best) if best > 0.0 else _words("Pas encore de record", "لا رقم بعد"),
		info["medal"] if info["medal"] != "" else "—", done]
	play.text = _words("Jouer", "العب")
	for child: Node in stage_rows.get_children():
		child.queue_free()
	for index: int in range(Campaign.COUNT):
		var entry: Dictionary = summary["stages"][index]
		var row := _button("", false)
		row.custom_minimum_size.y = 60.0
		row.add_theme_font_size_override("font_size", 17)
		var state := ""
		if not entry["unlocked"]:
			state = _words("Verrouillée", "مقفلة")
		elif entry["completed"]:
			state = "%s · %s" % [entry["medal"] if entry["medal"] != "" else "✓",
				("%.1f s" % float(entry["best"])) if float(entry["best"]) > 0.0 else _words("terminée", "منتهية")]
		else:
			state = _words("À découvrir", "جديدة")
		row.text = "%s\n%s" % [Campaign.title(index, arabic), state]
		row.disabled = not entry["unlocked"]
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.pressed.connect(_launch.bind(index, false))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		line.add_child(row)
		if entry["completed"]:
			var drill := _button(_words("Passage", "مقطع"), false)
			drill.custom_minimum_size = Vector2(96, 60)
			drill.add_theme_font_size_override("font_size", 15)
			drill.pressed.connect(_launch.bind(index, true))
			line.add_child(drill)
		stage_rows.add_child(line)
	_refresh_journey()

## Personal travel card: route taken, stamps, a challenge still open, and direct replays.
func _refresh_journey() -> void:
	for child: Node in journey_rows.get_children():
		child.queue_free()
	var passport: int = summary.get("passport", 0)
	var count := 0
	for k: int in range(Campaign.COUNT):
		count += 1 if passport & (1 << k) else 0
	var open_goal := ""
	for k: int in range(1, Campaign.COUNT):
		if summary["stages"][k]["unlocked"] and not summary["stages"][k]["goal"]:
			open_goal = "%02d · %s" % [k + 1, Campaign.CHALLENGES[k]]
			break
	journey_rows.add_child(_label(_words("Passeport  %d/5 tampons", "جواز السفر  %d/5 طوابع") % count, 18, Color("#ffd585")))
	if count == Campaign.COUNT:
		journey_rows.add_child(_label(_words("Bouée « Carnaval de Venise » débloquée", "عوامة «كرنفال البندقية» مفتوحة"), 15, Color("#f5a3c7")))
	for k: int in range(Campaign.COUNT):
		var entry: Dictionary = summary["stages"][k]
		var stamp := ("✓ " if passport & (1 << k) else "· ") + (Campaign.STAMPS_AR[k] if arabic else Campaign.STAMPS[k])
		var info := "%02d  %s   %s\n%s   %s" % [k + 1, entry["medal"] if entry["medal"] != "" else "—",
			("%.1f s" % float(entry["best"])) if float(entry["best"]) > 0.0 else "",
			str(entry["path"]) if str(entry["path"]) != "" else "—", stamp]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		var text := _label(info, 14, Color("#e0f5f6"))
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(text)
		if entry["unlocked"]:
			var again := _button(_words("Étape", "مرحلة"), false)
			again.custom_minimum_size = Vector2(70, 46)
			again.add_theme_font_size_override("font_size", 14)
			again.pressed.connect(_launch.bind(k, false))
			line.add_child(again)
		if entry["completed"]:
			var drill := _button(_words("Passage", "مقطع"), false)
			drill.custom_minimum_size = Vector2(78, 46)
			drill.add_theme_font_size_override("font_size", 14)
			drill.pressed.connect(_launch.bind(k, true))
			line.add_child(drill)
		journey_rows.add_child(line)
	if open_goal != "":
		journey_rows.add_child(_label(_words("Défi encore accessible : ", "تحدٍّ متاح: ") + open_goal, 14, Color("#8df0dc")))

func _words(french: String, arab: String) -> String:
	return arab if arabic else french

func _safe_bottom() -> float:
	if not OS.has_feature("android"):
		return 0.0
	var screen_rect := DisplayServer.get_display_safe_area()
	var window := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var safe := window.intersection(screen_rect)
	if not safe.has_area() or window.size.y <= 0:
		return 0.0
	return float(window.end.y - safe.end.y) * get_viewport().get_visible_rect().size.y / float(window.size.y)

func _build_interface() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 6
	add_child(overlay)
	shade = ColorRect.new()
	shade.color = Color(0.035, 0.061, 0.10, 0.34)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	logo = LogoIntro.new()
	overlay.add_child(logo)

	title = _label("SLED RUSH 3D", 47, Color("#f1f7ff"))
	overlay.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 70
	title.offset_bottom = 132
	title.modulate.a = 0.0
	strap = _label("— WORLD TOUR", 22, Color("#8df0dc"))
	overlay.add_child(strap)
	strap.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	strap.offset_top = 130
	strap.offset_bottom = 162
	strap.modulate.a = 0.0

	menu_box = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 12)
	overlay.add_child(menu_box)
	menu_box.set_anchor(SIDE_LEFT, 0.09, true)
	menu_box.set_anchor(SIDE_RIGHT, 0.91, true)
	menu_box.set_anchor(SIDE_TOP, 0.50, true)
	stage_label = _label("", 21, Color("#e0f5f6"))
	stage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_box.add_child(stage_label)
	stage_detail = _label("", 16, Color("#bcece7"))
	menu_box.add_child(stage_detail)
	play = _button("Jouer", true)
	play.pressed.connect(func() -> void:
		if not _accepting() or screen != Screen.MENU:
			return
		play.disabled = true
		_launch(stage)
	)
	menu_box.add_child(play)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	menu_box.add_child(row)
	stages_button = _button(_words("Étapes", "المراحل"), false)
	stages_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stages_button.pressed.connect(func() -> void:
		if _accepting():
			_change_screen(Screen.STAGES)
	)
	row.add_child(stages_button)
	sound = _button("", false)
	sound.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sound.pressed.connect(func() -> void:
		if not _accepting():
			return
		muted = not muted
		level.set_menu_preferences(low, muted, true)
		_refresh()
	)
	row.add_child(sound)
	var extras := HBoxContainer.new()
	extras.add_theme_constant_override("separation", 10)
	menu_box.add_child(extras)
	quality = _button("", false)
	quality.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quality.pressed.connect(func() -> void:
		if not _accepting():
			return
		low = not low
		level.set_menu_preferences(low, muted, true)
		_refresh()
	)
	extras.add_child(quality)
	ghost = _button("", false)
	ghost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ghost.pressed.connect(func() -> void:
		if not _accepting():
			return
		var prefs := Records.new()
		prefs.load_preferences()
		prefs.show_ghost = not prefs.show_ghost
		prefs.save()
		level.records.show_ghost = prefs.show_ghost
		_refresh()
	)
	extras.add_child(ghost)
	style = _button("", false)
	style.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style.pressed.connect(func() -> void:
		if not _accepting():
			return
		var prefs := Records.new()
		prefs.load_preferences()
		prefs.cycle_color()
		level.records.equipped = prefs.equipped
		level.apply_race_style()
		_refresh()
	)
	extras.add_child(style)

	stage_panel = PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.04, 0.12, 0.18, 0.93)
	panel_style.set_corner_radius_all(20)
	panel_style.set_content_margin_all(14)
	stage_panel.add_theme_stylebox_override("panel", panel_style)
	overlay.add_child(stage_panel)
	stage_panel.set_anchor(SIDE_LEFT, 0.06, true)
	stage_panel.set_anchor(SIDE_RIGHT, 0.94, true)
	stage_panel.set_anchor(SIDE_TOP, 0.10, true)
	stage_panel.set_anchor(SIDE_BOTTOM, 0.86, true)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 9)
	stage_panel.add_child(list)
	list.add_child(_label(_words("VENISE · 5 ÉTAPES", "البندقية · 5 مراحل"), 24, Color("#8df0dc")))
	stage_rows = VBoxContainer.new()
	stage_rows.add_theme_constant_override("separation", 8)
	stage_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_child(stage_rows)
	var back := _button(_words("Retour", "رجوع"), false)
	back.pressed.connect(func() -> void:
		if _accepting():
			_change_screen(Screen.MENU)
	)
	list.add_child(back)

	# A calm band so the signature stays readable over any shot.
	credit_band = ColorRect.new()
	credit_band.color = Color(0.02, 0.05, 0.08, 0.55)
	credit_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(credit_band)
	credit = _label(CREDIT, 21, Color("#e6fff9"))
	credit.add_theme_constant_override("outline_size", 6)
	overlay.add_child(credit)
	var bottom := _safe_bottom()
	credit_band.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	credit_band.offset_top = -62 - bottom
	credit_band.offset_bottom = 0
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	credit.offset_top = -52 - bottom
	credit.offset_bottom = -14 - bottom

	intro_skip = _button(_words("Passer", "تخطّي"), false)
	overlay.add_child(intro_skip)
	intro_skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	intro_skip.offset_left = -136
	intro_skip.offset_right = -18
	intro_skip.offset_top = 22
	intro_skip.offset_bottom = 72
	intro_skip.pressed.connect(func() -> void:
		if screen == Screen.INTRO and clock > 0.3:
			_show_menu()
	)

	journey_panel = PanelContainer.new()
	var journey_style := StyleBoxFlat.new()
	journey_style.bg_color = Color(0.04, 0.12, 0.18, 0.94)
	journey_style.set_corner_radius_all(20)
	journey_style.set_content_margin_all(12)
	journey_panel.add_theme_stylebox_override("panel", journey_style)
	overlay.add_child(journey_panel)
	journey_panel.set_anchor(SIDE_LEFT, 0.04, true)
	journey_panel.set_anchor(SIDE_RIGHT, 0.96, true)
	journey_panel.set_anchor(SIDE_TOP, 0.07, true)
	journey_panel.set_anchor(SIDE_BOTTOM, 0.88, true)
	var journey_list := VBoxContainer.new()
	journey_list.add_theme_constant_override("separation", 6)
	journey_panel.add_child(journey_list)
	journey_list.add_child(_label(_words("CARTE DE VOYAGE · VENISE", "خريطة الرحلة · البندقية"), 22, Color("#8df0dc")))
	journey_rows = VBoxContainer.new()
	journey_rows.add_theme_constant_override("separation", 6)
	journey_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	journey_list.add_child(journey_rows)
	var journey_back := _button(_words("Retour à Venise", "العودة إلى البندقية"), false)
	journey_back.pressed.connect(func() -> void:
		if _accepting():
			_change_screen(Screen.MENU)
	)
	journey_list.add_child(journey_back)
	challenge_hint = _label("", 20, Color("#ffd585"))
	challenge_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay.add_child(challenge_hint)
	challenge_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	challenge_hint.offset_left = -230
	challenge_hint.offset_right = 230
	challenge_hint.offset_top = 110
	challenge_hint.offset_bottom = 170
	counter = _label("", 100, Color("#fbf4d8"))
	overlay.add_child(counter)
	counter.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	counter.offset_left = -82
	counter.offset_right = 82
	counter.offset_top = -90
	counter.offset_bottom = 90
	counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	pause_panel = _button(_words("Pause\nToucher pour reprendre", "إيقاف مؤقت\nالمس للمتابعة"), true)
	overlay.add_child(pause_panel)
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var clear := StyleBoxFlat.new()
	clear.bg_color = Color(0.03, 0.07, 0.11, 0.72)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		pause_panel.add_theme_stylebox_override(state, clear)
	pause_panel.add_theme_color_override("font_color", Color("#f1f7ff"))
	pause_panel.pressed.connect(func() -> void:
		if screen != Screen.PAUSED or clock < 0.25:
			return
		get_tree().paused = false
		level.audio.set_driving(true)
		level.player.controls.reset()
		screen = Screen.RACE
		_apply_screen()
	)

	veil = ColorRect.new()
	veil.color = SPLASH_COLOR
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil_logo = TextureRect.new()
	veil_logo.texture = preload("res://assets/brand/foreground.png")
	veil_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	veil_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(veil_logo)
	veil_logo.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	veil_logo.offset_left = -150
	veil_logo.offset_right = 150
	veil_logo.offset_top = -150
	veil_logo.offset_bottom = 150
	veil_text = _label("", 24, Color("#e0f5f6"))
	veil_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay.add_child(veil_text)
	veil_text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	veil_text.offset_left = -230
	veil_text.offset_right = 230
	veil_text.offset_top = -40
	veil_text.offset_bottom = 40

func _label(value: String, pixels: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_outline_color", Color("#112038"))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(value: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 68.0 if primary else 53.0
	button.add_theme_font_size_override("font_size", 28 if primary else 18)
	var base := Color("#92edd9") if primary else Color("#102f47")
	var ink := Color("#11253c") if primary else Color("#f3f9ff")
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(18 if primary else 14)
		box.bg_color = base if state == "normal" else base.lightened(0.11) if state == "hover" else base.darkened(0.17) if state == "pressed" else base.darkened(0.45)
		button.add_theme_stylebox_override(state, box)
	var focus := StyleBoxFlat.new()
	focus.set_corner_radius_all(18 if primary else 14)
	focus.set_border_width_all(2)
	focus.border_color = Color("#f2fcff")
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_disabled_color", ink.darkened(0.3) if primary else Color("#6f8796"))
	return button
