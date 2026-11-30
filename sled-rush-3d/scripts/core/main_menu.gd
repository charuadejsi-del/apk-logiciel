extends Node3D

const Race = preload("res://scenes/levels/Level_01.tscn")
const Level = preload("res://scripts/core/level.gd")
const Opening = preload("res://scripts/venice/opening_shot.gd")
const Records = preload("res://scripts/core/venice_records.gd")
const INTRO_SECONDS := 4.05
const COUNTDOWN_SECONDS := 3.0

enum Screen { INTRO, MENU, COUNTDOWN, RACE }

var screen := Screen.INTRO
var clock := 0.0
var level: Level
var menu: VBoxContainer
var subtitle: Label
var title: Label
var strap: Label
var intro_skip: Button
var play: Button
var sound: Button
var quality: Button
var counter: Label
var shade: ColorRect
var credit: Label
var cut: ColorRect
var opening: Opening
var record_line: Label
var ghost: Button
var style: Button
var muted := false
var low := false
var arabic := false
var switching := false

func _ready() -> void:
	arabic = OS.get_locale_language() == "ar"
	_build_interface()
	_create_level()
	low = Engine.max_fps == 30
	muted = level.audio.muted
	_refresh_options()
	opening = Opening.new()
	add_child(opening)
	opening.build(level.track, level.player, level.camera)
	_apply_screen()
	_intro_pose(0.0)

func _process(delta: float) -> void:
	clock += delta
	match screen:
		Screen.INTRO:
			_intro_pose(clock)
			title.modulate.a = smoothstep(2.54, 3.19, clock)
			strap.modulate.a = title.modulate.a
			credit.modulate.a = smoothstep(2.58, 3.34, clock)
			cut.color.a = 0.86 * (1.0 - smoothstep(0.0, 0.17, absf(clock - Opening.CUT)))
			if clock >= INTRO_SECONDS:
				_show_menu()
		Screen.MENU:
			var turn := sin(clock * 0.19) * 0.33
			_preview(13.0 + turn, 5.8 + turn, 3.8, 22.0)
		Screen.COUNTDOWN:
			counter.text = str(ceili(COUNTDOWN_SECONDS - clock))
			var phase := fposmod(clock, 1.0)
			counter.scale = Vector2.ONE * lerpf(1.24, 1.0, smoothstep(0.0, 0.35, phase))
			if clock >= COUNTDOWN_SECONDS:
				_change_screen(Screen.RACE)
				level.start_race()
				level.hud.flash(_words("C’EST PARTI !", "انطلق!"))

func _intro_pose(t: float) -> void:
	opening.pose(t)

func _menu_pose() -> void:
	var d := 19.0
	level.player.position = level.track.point(d) + Vector3.UP * 0.66
	level.player.visual.rotation.z = 0.0
	var tangent := level.track.tangent_at(d)
	level.player.visual.rotation.y = atan2(-tangent.x, -tangent.z)
	level.camera.fov = 69.0
	_preview(13.0, 5.8, 3.8, 22.0)

func _preview(d: float, side: float, height: float, focus: float) -> void:
	level.camera.position = level.track.point(d, side) + Vector3.UP * height
	level.camera.look_at(level.track.point(focus) + Vector3.UP * 1.1, Vector3.UP)

func _show_menu() -> void:
	if screen != Screen.INTRO:
		return
	opening.queue_free()
	_menu_pose()
	_change_screen(Screen.MENU)

func _start_countdown() -> void:
	if screen != Screen.MENU and not switching:
		return
	level.set_menu_preferences(low, muted)
	level.player.position = level.track.point(2.0) + Vector3.UP * 0.65
	level.player.visual.rotation.y = atan2(-level.track.tangent_at(2.0).x, -level.track.tangent_at(2.0).z)
	_preview(-2.2, 0.0, 3.2, 6.0)
	_change_screen(Screen.COUNTDOWN)
	counter.text = "3"
	counter.pivot_offset = counter.size * 0.5

func _change_screen(next: Screen) -> void:
	screen = next
	clock = 0.0
	_apply_screen()

func _apply_screen() -> void:
	shade.visible = screen == Screen.INTRO or screen == Screen.MENU
	cut.visible = screen == Screen.INTRO
	credit.visible = screen == Screen.INTRO or screen == Screen.MENU
	credit.modulate.a = 1.0 if screen == Screen.MENU else 0.0
	intro_skip.visible = screen == Screen.INTRO
	menu.visible = screen == Screen.INTRO or screen == Screen.MENU
	subtitle.visible = screen == Screen.MENU
	play.visible = screen == Screen.MENU
	sound.get_parent().visible = screen == Screen.MENU
	ghost.get_parent().visible = screen == Screen.MENU
	record_line.visible = screen == Screen.MENU
	if screen == Screen.INTRO:
		title.modulate.a = 0.0
	if screen == Screen.MENU:
		title.modulate.a = 1.0
		strap.modulate.a = 1.0
		play.grab_focus()
	counter.visible = screen == Screen.COUNTDOWN

func _create_level() -> void:
	level = Race.instantiate() as Level
	level.waiting_for_start = true
	level.replay_requested.connect(_queue_restart.bind(false))
	level.menu_requested.connect(_queue_restart.bind(true))
	add_child(level)

func _queue_restart(back_to_menu: bool) -> void:
	if switching:
		return
	switching = true
	call_deferred("_restart", back_to_menu)

func _restart(back_to_menu: bool) -> void:
	low = Engine.max_fps == 30
	muted = level.audio.muted
	remove_child(level)
	level.queue_free()
	_create_level()
	level.set_menu_preferences(low, muted)
	_refresh_options()
	if back_to_menu:
		_menu_pose()
		_change_screen(Screen.MENU)
	else:
		_start_countdown()
	switching = false

func _refresh_options() -> void:
	sound.text = _words("Son coupé", "الصوت مغلق") if muted else _words("Son activé", "الصوت شغّال")
	quality.text = "30 FPS" if low else "60 FPS"
	var best := level.records.best
	record_line.text = ((_words("Record  %.2f s", "الرقم القياسي  %.2f ث") % best)
		if best > 0.0 else _words("Record  —", "الرقم القياسي  —"))
	ghost.text = _words("Fantôme : oui", "الشبح: نعم") if level.records.show_ghost else _words("Fantôme : non", "الشبح: لا")
	style.text = Records.COLOR_NAMES[level.records.equipped]

func _words(french: String, arab: String) -> String:
	return arab if arabic else french

func _build_interface() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 6
	add_child(overlay)
	shade = ColorRect.new()
	shade.color = Color(0.035, 0.061, 0.10, 0.32)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cut = ColorRect.new()
	cut.color = Color(0.02, 0.05, 0.08, 0.0)
	cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(cut)
	cut.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	menu = VBoxContainer.new()
	menu.add_theme_constant_override("separation", 14)
	overlay.add_child(menu)
	menu.set_anchor(SIDE_LEFT, 0.10, true)
	menu.set_anchor(SIDE_RIGHT, 0.90, true)
	menu.set_anchor(SIDE_TOP, 0.08, true)
	title = _label("SLED RUSH 3D", 47, Color("#f1f7ff"))
	menu.add_child(title)
	strap = _label("WORLD TOUR", 18, Color("#8df0dc"))
	menu.add_child(strap)
	strap.modulate.a = 0.0

	var lower := VBoxContainer.new()
	lower.add_theme_constant_override("separation", 13)
	overlay.add_child(lower)
	lower.set_anchor(SIDE_LEFT, 0.12, true)
	lower.set_anchor(SIDE_RIGHT, 0.88, true)
	lower.set_anchor(SIDE_TOP, 0.58, true)
	subtitle = _label(_words("VENISE 01 · 1 242 m", "البندقية 01 · 1 242 م"), 22, Color("#e0f5f6"))
	lower.add_child(subtitle)
	play = _button(_words("Commencer à jouer", "ابدأ اللعب"), true)
	play.pressed.connect(_start_countdown)
	lower.add_child(play)
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 12)
	lower.add_child(options)
	sound = _button("", false)
	sound.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_child(sound)
	sound.pressed.connect(func() -> void:
		muted = not muted
		level.set_menu_preferences(low, muted, true)
		_refresh_options()
	)
	quality = _button("", false)
	quality.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_child(quality)
	quality.pressed.connect(func() -> void:
		low = not low
		level.set_menu_preferences(low, muted, true)
		_refresh_options()
	)

	var extras := HBoxContainer.new()
	extras.add_theme_constant_override("separation", 12)
	lower.add_child(extras)
	ghost = _button("", false)
	ghost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extras.add_child(ghost)
	ghost.pressed.connect(func() -> void:
		level.records.show_ghost = not level.records.show_ghost
		level.records.save()
		_refresh_options()
	)
	style = _button("", false)
	style.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extras.add_child(style)
	style.pressed.connect(func() -> void:
		level.records.cycle_color()
		level.apply_race_style()
		_refresh_options()
	)
	record_line = _label("", 18, Color("#bcece7"))
	lower.add_child(record_line)

	credit = _label("Powered by Fares", 20, Color("#d4fcf5"))
	overlay.add_child(credit)
	credit.set_anchor(SIDE_LEFT, 0.19, true)
	credit.set_anchor(SIDE_RIGHT, 0.81, true)
	credit.set_anchor(SIDE_TOP, 0.942, true)

	intro_skip = _button(_words("Passer", "تخطّي"), false)
	overlay.add_child(intro_skip)
	intro_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	intro_skip.offset_left = -154
	intro_skip.offset_top = -94
	intro_skip.offset_right = -24
	intro_skip.offset_bottom = -40
	intro_skip.pressed.connect(_show_menu)
	counter = _label("", 100, Color("#fbf4d8"))
	overlay.add_child(counter)
	counter.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	counter.offset_left = -82
	counter.offset_right = 82
	counter.offset_top = -90
	counter.offset_bottom = 90
	counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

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
	button.add_theme_font_size_override("font_size", 28 if primary else 20)
	var base := Color("#92edd9") if primary else Color("#102f47")
	var ink := Color("#11253c") if primary else Color("#f3f9ff")
	for state: String in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(18 if primary else 14)
		box.bg_color = base if state == "normal" else base.lightened(0.11) if state == "hover" else base.darkened(0.17)
		button.add_theme_stylebox_override(state, box)
	var focus := StyleBoxFlat.new()
	focus.set_corner_radius_all(18 if primary else 14)
	focus.set_border_width_all(2)
	focus.border_color = Color("#f2fcff")
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, ink)
	return button
