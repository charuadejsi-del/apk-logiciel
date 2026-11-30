extends Control
var strength: float=0.0
var phase: float=0.0
var crash: bool=false
func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func _process(delta: float) -> void:
	phase=fmod(phase+delta*(2.0+strength*3.0),1.0)
	queue_redraw()
func _draw() -> void:
	if crash:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.8,0.08,0.02,0.12))
	if strength<0.02: return
	var center:=Vector2(size.x*0.5,size.y*0.54)
	for i: int in range(18):
		var angle: float=TAU*float(i)/18.0
		var direction:=Vector2(cos(angle),sin(angle))
		if absf(direction.x)<0.50: continue
		var f: float=fmod(float(i)*0.271+phase,1.0)
		var p:=center+direction*Vector2(size.x*0.36,size.y*0.43)*(0.7+f*0.7)
		draw_line(p,p+direction*(26.0+strength*65.0),Color(0.84,0.96,1.0,strength*0.52),2.0+strength*2.0,true)
