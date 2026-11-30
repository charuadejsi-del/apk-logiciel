extends CanvasLayer
signal mute_requested
signal replay_requested
signal menu_requested
signal next_requested
signal journey_requested
signal quality_requested(low: bool)
const SpeedOverlay = preload("res://scripts/core/speed_overlay.gd")
var overlay: SpeedOverlay
var action_label: Label
var info: Label
var progress: ProgressBar
var banner: Label
var sector_label: Label
var coin_label: Label
var result: PanelContainer
var result_label: Label
var margin: MarginContainer
var restart: Button
var quality: Button
var mute: Button
var menu_button: Button
var next_button: Button
var journey_button: Button
var challenge_time := 0.0
var split_hint: Label
var split_time := 0.0
var split_names: Array[String] = ["Pont", "Place", "Arches", "Canal", "Port", "Quartier", "Glace"]
var challenge_label: Label
var medal_label: Label
var split_label: Label
var safe_top: float = 0.0
var safe_bottom: float = 0.0
var flash_time: float = 0.0
var finished: bool = false

func _style(color: Color, radius: int=16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left=14
	s.content_margin_right=14
	s.content_margin_top=8
	s.content_margin_bottom=8
	return s
func _label(value: String, size: int) -> Label:
	var l := Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",Color("#f4f9ff"))
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l
func _button(value: String) -> Button:
	var b := Button.new()
	b.text=value
	b.custom_minimum_size=Vector2(64,48)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_stylebox_override("normal",_style(Color("#18445c")))
	b.add_theme_stylebox_override("pressed",_style(Color("#267fa4")))
	return b
func _ready() -> void:
	overlay=SpeedOverlay.new()
	add_child(overlay)
	margin = MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style := _style(Color(0.035, 0.095, 0.13, 0.74), 13)
	panel_style.content_margin_top = 5
	panel_style.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", panel_style)
	margin.add_child(panel)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 2)
	panel.add_child(stack)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	stack.add_child(row)
	info = _label("", 18)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	coin_label = _label("0 pièces", 15)
	row.add_child(coin_label)
	mute = _button("Son")
	mute.custom_minimum_size = Vector2(58, 44)
	row.add_child(mute)
	mute.toggle_mode = true
	mute.toggled.connect(func(off: bool) -> void:
		mute.text = "Muet" if off else "Son"
		mute_requested.emit()
	)
	quality = _button("60")
	quality.custom_minimum_size = Vector2(46, 44)
	quality.tooltip_text = "Qualité graphique • 30 ou 60 FPS"
	quality.toggle_mode = true
	row.add_child(quality)
	quality.toggled.connect(func(low: bool) -> void:
		set_low_quality(low)
		quality_requested.emit(low)
	)
	var detail := HBoxContainer.new()
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(detail)
	sector_label = _label("", 14)
	sector_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_child(sector_label)
	action_label = _label("0 pts", 15)
	detail.add_child(action_label)
	progress = ProgressBar.new()
	progress.max_value = 100
	progress.show_percentage = false
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.custom_minimum_size.y = 4
	var progress_background := _style(Color("#3f5661"), 2)
	progress_background.content_margin_top = 0
	progress_background.content_margin_bottom = 0
	progress.add_theme_stylebox_override("background", progress_background)
	var progress_fill := progress_background.duplicate() as StyleBoxFlat
	progress_fill.bg_color = Color("#80d6dc")
	progress.add_theme_stylebox_override("fill", progress_fill)
	stack.add_child(progress)
	challenge_label = _label("", 13)
	challenge_label.modulate = Color("#99e6dd")
	stack.add_child(challenge_label)
	banner=_label("Glisse pour diriger",22)
	banner.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	banner.offset_top=-105
	banner.offset_bottom=-60
	restart = _button("↻")
	add_child(restart)
	restart.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	restart.offset_left=-74
	restart.offset_top=-65
	restart.offset_right=-12
	restart.offset_bottom=-12
	restart.pressed.connect(func() -> void: replay_requested.emit())
	result=PanelContainer.new()
	result.add_theme_stylebox_override("panel",_style(Color("#102d40"),24))
	add_child(result)
	result.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result.offset_left=-190
	result.offset_right=190
	result.offset_top=-275
	result.offset_bottom=275
	var contents := VBoxContainer.new()
	result.add_child(contents)
	var title := _label("ARRIVÉE !",38)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	contents.add_child(title)
	medal_label = _label("", 23)
	medal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	medal_label.modulate = Color("#ffd585")
	contents.add_child(medal_label)
	result_label=_label("",17)
	result_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	contents.add_child(result_label)
	split_label = _label("", 14)
	split_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	contents.add_child(split_label)
	journey_button = _button("Carte de voyage")
	contents.add_child(journey_button)
	journey_button.pressed.connect(func() -> void: journey_requested.emit())
	journey_button.hide()
	next_button = _button("Étape suivante")
	contents.add_child(next_button)
	next_button.pressed.connect(func() -> void: next_requested.emit())
	var again := _button("Rejouer")
	contents.add_child(again)
	again.pressed.connect(func() -> void: replay_requested.emit())
	menu_button = _button("Retour à Venise")
	contents.add_child(menu_button)
	menu_button.pressed.connect(func() -> void: menu_requested.emit())
	result.hide()
	split_hint = _label("", 19)
	split_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(split_hint)
	split_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	split_hint.offset_left = -170
	split_hint.offset_right = 170
	split_hint.offset_top = 112
	split_hint.offset_bottom = 142
	challenge_label.hide()
	flash_time=4.0
	get_viewport().size_changed.connect(_update_safe_area)
	_update_safe_area()
func set_muted(value: bool) -> void:
	mute.set_pressed_no_signal(value)
	mute.text = "Muet" if value else "Son"

func set_low_quality(low: bool) -> void:
	quality.set_pressed_no_signal(low)
	quality.text = "30" if low else "60"

func _update_safe_area() -> void:
	var safe_left := 0.0
	var safe_right := 0.0
	safe_top = 0.0
	safe_bottom = 0.0
	if OS.has_feature("android"):
		var screen := DisplayServer.get_display_safe_area()
		var window := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var safe := window.intersection(screen)
		if safe.has_area() and window.size.x > 0:
			var scale := get_viewport().get_visible_rect().size.x / float(window.size.x)
			safe_left = (safe.position.x - window.position.x) * scale
			safe_right = (window.end.x - safe.end.x) * scale
			safe_top = (safe.position.y - window.position.y) * scale
			safe_bottom = (window.end.y - safe.end.y) * scale
	margin.add_theme_constant_override("margin_left", 12 + roundi(safe_left))
	margin.add_theme_constant_override("margin_right", 12 + roundi(safe_right))
	margin.add_theme_constant_override("margin_top", 9 + roundi(safe_top))
	restart.offset_left = -74 - safe_right
	restart.offset_right = -12 - safe_right
	restart.offset_top = -65 - safe_bottom
	restart.offset_bottom = -12 - safe_bottom
	banner.offset_top = -105 - safe_bottom
	banner.offset_bottom = -60 - safe_bottom

func _process(delta: float) -> void:
	if flash_time>0.0:
		flash_time-=delta
		if flash_time<=0.0: banner.text=""
	if challenge_time > 0.0:
		challenge_time -= delta
		if challenge_time <= 0.0:
			challenge_label.hide()
	if split_time > 0.0:
		split_time -= delta
		split_hint.modulate.a = clampf(split_time / 0.4, 0.0, 1.0)

## Objective information shows only when it helps or changes.
func show_challenge(text: String, seconds: float) -> void:
	challenge_label.text = text
	challenge_label.show()
	challenge_time = seconds

## Brief gap to the best run at a memorable point (fountain, regatta, ...).
func show_split(place: String, ahead: float) -> void:
	split_hint.text = "%s  %+.2f s" % [place, ahead]
	split_hint.add_theme_color_override("font_color", Color("#9ff0a8") if ahead <= 0.0 else Color("#ffb38a"))
	split_hint.modulate.a = 1.0
	split_time = 1.8

func show_training(time: float, best: float, label: String) -> void:
	finished = true
	banner.text = ""
	medal_label.text = "ENTRAÎNEMENT"
	var record := "Nouveau meilleur passage !" if best <= 0.0 or time < best else "Meilleur passage  %.2f s" % best
	result_label.text = "%s\n%.2f s\n%s\n(hors records de campagne)" % [label, time, record]
	split_label.text = ""
	next_button.hide()
	journey_button.hide()
	result.show()
func flash(value: String) -> void:
	if finished: return
	banner.text=value
	flash_time=1.1
func update_status(time: float,speed: float,ratio: float,retries: int) -> void:
	info.text = "%.0f km/h  ·  %.1f s  ·  ↻ %d" % [speed * 3.6, time, retries]
	progress.value=ratio*100.0
func set_sector(value: String) -> void:
	sector_label.text=value
func set_coins(value: int) -> void:
	coin_label.text="%d pièces" % value
func show_finish(time: float, retries: int, coins: int, score: int,
		outcome: Dictionary, splits: PackedFloat32Array) -> void:
	finished = true
	banner.text = ""
	medal_label.text = "MÉDAILLE " + str(outcome["medal"])
	var comparison := "Nouveau record !" if outcome["new_record"] else ""
	if comparison.is_empty() and float(outcome["old_best"]) > 0.0:
		comparison = "%+.2f s / record" % float(outcome["delta"])
	var unlocked := ""
	if int(outcome["unlocked"]) & 2:
		unlocked += "
Couleur or débloquée"
	if int(outcome["unlocked"]) & 4:
		unlocked += "
Couleur glace débloquée"
	result_label.text = "%.2f s   ·   %d pts
%d pièces   ·   %d reprises
%s
%s%s" % [
		time, score, coins, retries, comparison,
		"Défi réussi" if outcome["goal"] else "Défi à retenter", unlocked
	]
	var labels: Array[String] = split_names
	var previous: PackedFloat32Array = outcome["previous_splits"]
	var lines := PackedStringArray()
	for index: int in range(mini(labels.size(), splits.size())):
		var diff := "  (%+.1f)" % (splits[index] - previous[index]) if previous.size() == labels.size() else ""
		lines.append("%s  %.1f s%s" % [labels[index], splits[index], diff])
	split_label.text = "
".join(lines)
	result.show()

func set_action(score: int,combo: int,speed: float,turbo: bool,crashing: bool) -> void:
	action_label.text="%d pts   •   x%d%s"%[score,combo,"   TURBO" if turbo else ""]
	overlay.strength=0.0 if finished else clampf((speed-18.0)/24.0,0.0,1.0)
	overlay.crash=crashing
