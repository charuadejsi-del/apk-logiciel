extends CanvasLayer
var info: Label
var progress: ProgressBar
var banner: Label
var sector_label: Label
func _ready() -> void:
	var margin := MarginContainer.new()
	add_child(margin)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	margin.add_theme_constant_override("margin_left",18)
	margin.add_theme_constant_override("margin_right",18)
	margin.add_theme_constant_override("margin_top",24)
	var stack := VBoxContainer.new()
	margin.add_child(stack)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := Label.new()
	title.text = "SLED RUSH 3D  /  VENISE"
	title.add_theme_font_size_override("font_size",24)
	stack.add_child(title)
	info = Label.new()
	info.add_theme_font_size_override("font_size",20)
	stack.add_child(info)
	sector_label = Label.new()
	sector_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(sector_label)
	progress = ProgressBar.new()
	progress.max_value = 100
	progress.show_percentage = false
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.custom_minimum_size.y = 9
	stack.add_child(progress)
	banner = Label.new()
	banner.text = "Glisse le doigt pour diriger"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(banner)
	var restart := Button.new()
	restart.text = "Recommencer"
	restart.custom_minimum_size = Vector2(160,52)
	stack.add_child(restart)
	restart.pressed.connect(func() -> void: get_tree().reload_current_scene())
func update_status(time: float, speed: float, ratio: float, retries: int) -> void:
	info.text = "%.1f s   |   %.0f km/h   |   %d reprises" % [time,speed*3.6,retries]
	progress.value = ratio*100.0
func show_finish(time: float, retries: int) -> void:
	banner.text = "ARRIVÉE ! %.1f s — %d reprises" % [time,retries]

func set_sector(value: String) -> void:
	sector_label.text = value
