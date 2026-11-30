extends Node
var finger: int = -1
var steer: float = 0.0
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and finger == -1:
			finger = event.index
			steer = 0.0
		elif not event.pressed and event.index == finger:
			finger = -1
			steer = 0.0
	elif event is InputEventScreenDrag and event.index == finger:
		steer = clampf(steer + event.relative.x / maxf(get_viewport().get_visible_rect().size.x, 1.0) * 5.0, -1.0, 1.0)
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		reset()
func reset() -> void:
	finger = -1
	steer = 0.0
func axis() -> float:
	if finger != -1:
		return steer
	return float(Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A))
