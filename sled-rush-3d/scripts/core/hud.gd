extends CanvasLayer
signal mute_requested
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
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left",16)
	margin.add_theme_constant_override("margin_right",16)
	margin.add_theme_constant_override("margin_top",20)
	var panel := PanelContainer.new()
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",_style(Color(0.025,0.10,0.16,0.84)))
	margin.add_child(panel)
	var stack := VBoxContainer.new()
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(stack)
	var row := HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(row)
	var heading := _label("VENISE  /  01",21)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(heading)
	coin_label=_label("0 pièces",20)
	row.add_child(coin_label)
	var mute := _button("Son")
	row.add_child(mute)
	mute.toggle_mode=true
	mute.toggled.connect(func(off: bool) -> void:
		mute.text="Muet" if off else "Son"
		mute_requested.emit()
	)
	info=_label("",19)
	stack.add_child(info)
	action_label=_label("0 pts",18)
	stack.add_child(action_label)
	sector_label=_label("",15)
	stack.add_child(sector_label)
	progress=ProgressBar.new()
	progress.max_value=100
	progress.show_percentage=false
	progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
	progress.custom_minimum_size.y=8
	progress.add_theme_stylebox_override("background",_style(Color("#355366"),4))
	progress.add_theme_stylebox_override("fill",_style(Color("#42d9ef"),4))
	stack.add_child(progress)
	banner=_label("Glisse pour diriger",22)
	banner.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	banner.offset_top=-105
	banner.offset_bottom=-60
	var restart := _button("↻")
	add_child(restart)
	restart.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	restart.offset_left=-74
	restart.offset_top=-65
	restart.offset_right=-12
	restart.offset_bottom=-12
	restart.pressed.connect(func() -> void: get_tree().reload_current_scene())
	result=PanelContainer.new()
	result.add_theme_stylebox_override("panel",_style(Color("#102d40"),24))
	add_child(result)
	result.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result.offset_left=-190
	result.offset_right=190
	result.offset_top=-130
	result.offset_bottom=130
	var contents := VBoxContainer.new()
	result.add_child(contents)
	var title := _label("ARRIVÉE !",38)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	contents.add_child(title)
	result_label=_label("",23)
	result_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	contents.add_child(result_label)
	var again := _button("Rejouer")
	contents.add_child(again)
	again.pressed.connect(func() -> void: get_tree().reload_current_scene())
	result.hide()
	flash_time=4.0
func _process(delta: float) -> void:
	if flash_time>0.0:
		flash_time-=delta
		if flash_time<=0.0: banner.text=""
func flash(value: String) -> void:
	if finished: return
	banner.text=value
	flash_time=1.1
func update_status(time: float,speed: float,ratio: float,retries: int) -> void:
	info.text="%.1f s    •    %.0f km/h    •    %d reprises" % [time,speed*3.6,retries]
	progress.value=ratio*100.0
func set_sector(value: String) -> void:
	sector_label.text=value
func set_coins(value: int) -> void:
	coin_label.text="%d pièces" % value
func show_finish(time: float,retries: int,coins: int,score: int) -> void:
	finished=true
	banner.text=""
	result_label.text="%.2f s\n%d pièces  •  %d reprises\n%d points" % [time,coins,retries,score]
	result.show()

func set_action(score: int,combo: int,speed: float,turbo: bool,crashing: bool) -> void:
	action_label.text="%d pts   •   x%d%s"%[score,combo,"   TURBO" if turbo else ""]
	overlay.strength=0.0 if finished else clampf((speed-18.0)/24.0,0.0,1.0)
	overlay.crash=crashing
