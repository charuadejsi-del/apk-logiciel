extends Control
## The launcher logo, split in three layers cut from assets/brand/foreground.png, drawn at exactly
## the size and place of the Godot boot splash (native pixels, centred), then animated:
## drop and waves (0-0.8 s), tube slides under the arch while the view dives into the opening,
## which becomes a window onto the 3D bridge vault (0.8-2.2 s).
const SPLASH_COLOR := Color(0.043, 0.098, 0.176, 1)
const ART := 432.0
## Opening of the arch in artwork pixels: centre of the round top and inner radius / foot.
const OPENING_CENTER := Vector2(216.0, 178.0)
const OPENING_RADIUS := 72.0
const OPENING_FOOT := 232.0
const DIVE_START := 0.8
const DIVE_END := 2.2

var arc: TextureRect
var tube: TextureRect
var wave: TextureRect
var veil: ColorRect
var art: Control
var veil_material: ShaderMaterial
var wave_material: ShaderMaterial
var arc_material: ShaderMaterial
var time := 0.0
var base_scale := 1.0
var opening_radius := 0.0

const VEIL_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color;
uniform vec2 size;        // veil size in canvas units
uniform vec2 center;      // canvas units
uniform float radius;     // canvas units
uniform float foot;       // canvas y of the opening's base
uniform float open = 0.0; // 0: opaque veil, 1: the opening shows the 3D scene
void fragment() {
	vec2 p = UV * size;
	float inside_round = step(length(p - center), radius) * step(p.y, center.y);
	float inside_body = step(abs(p.x - center.x), radius) * step(center.y, p.y) * step(p.y, foot);
	float hole = clamp(inside_round + inside_body, 0.0, 1.0);
	COLOR = vec4(tint.rgb, tint.a * (1.0 - hole * open));
}
"""

const WAVE_SHADER := """
shader_type canvas_item;
uniform float t = 0.0;
uniform float amp = 0.0;
void vertex() {}
void fragment() {
	vec2 uv = UV;
	uv.y += sin(uv.x * 18.0 - t * 5.0) * amp + sin(uv.x * 7.0 + t * 3.1) * amp * 0.6;
	COLOR = texture(TEXTURE, uv);
}
"""

const ARC_SHADER := """
shader_type canvas_item;
uniform float sweep = -1.0;  // position of the warm glint along the arch, 0..1
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 d = UV - vec2(0.5, 0.398);
	float angle = atan(d.y, d.x);            // -PI..0 on the round part
	float along = clamp(1.0 - (angle + 3.14159) / 3.14159, 0.0, 1.0);
	if (d.y > 0.0) { along = d.x < 0.0 ? 0.0 : 1.0; }
	float glint = exp(-pow((along - sweep) * 9.0, 2.0));
	c.rgb += vec3(1.0, 0.82, 0.48) * glint * 0.65 * c.a;
	COLOR = c;
}
"""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil = ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil_material = ShaderMaterial.new()
	var vs := Shader.new()
	vs.code = VEIL_SHADER
	veil_material.shader = vs
	veil_material.set_shader_parameter("tint", SPLASH_COLOR)
	veil.material = veil_material
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art = Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = Vector2(ART, ART)
	add_child(art)
	arc = _layer("res://assets/brand/logo_arc.png")
	arc_material = ShaderMaterial.new()
	var a := Shader.new()
	a.code = ARC_SHADER
	arc_material.shader = a
	arc.material = arc_material
	wave = _layer("res://assets/brand/logo_wave.png")
	wave_material = ShaderMaterial.new()
	var w := Shader.new()
	w.code = WAVE_SHADER
	wave_material.shader = w
	wave.material = wave_material
	tube = _layer("res://assets/brand/logo_tube.png")
	tube.pivot_offset = Vector2(216.0, 250.0)
	get_viewport().size_changed.connect(_layout)
	_layout()
	pose(0.0)

func _layer(path: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load(path)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2(ART, ART)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.add_child(rect)
	return rect

## Same rule as the engine's boot splash (fullsize off): native pixels, centred, shrunk only if
## the artwork is wider or taller than the window.
func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var window := Vector2(DisplayServer.window_get_size())
	if window.x <= 0.0 or DisplayServer.get_name() == "headless":
		window = view
	var pixel := view.x / window.x
	var fit := minf(1.0, minf(window.x / ART, window.y / ART))
	base_scale = pixel * fit
	queue_redraw()

func pose(seconds: float) -> void:
	time = seconds
	var view := get_viewport().get_visible_rect().size
	# Dive into the arch: the zoom pivots on the opening.
	var dive := smoothstep(DIVE_START + 0.15, DIVE_END, seconds)
	var zoom := base_scale * (1.0 + pow(dive, 2.6) * 14.0)
	var pivot := OPENING_CENTER
	var start := view * 0.5 + (pivot - Vector2(ART, ART) * 0.5) * base_scale
	var pivot_screen := start.lerp(view * 0.5, smoothstep(DIVE_START, DIVE_START + 0.5, seconds))
	art.scale = Vector2(zoom, zoom)
	art.position = pivot_screen - pivot * zoom
	# 0-0.8 s: waves ripple, a warm glint runs along the arch, the tube lifts.
	wave_material.set_shader_parameter("t", seconds)
	wave_material.set_shader_parameter("amp", 0.012 * smoothstep(0.25, 0.6, seconds))
	arc_material.set_shader_parameter("sweep", lerpf(-0.2, 1.2, clampf((seconds - 0.15) / 0.65, 0.0, 1.0)))
	var lift := -9.0 * smoothstep(0.3, 0.75, seconds)
	# 0.8-2.2 s: the tube tips forward and slides up through the opening, shrinking into depth.
	var slide := smoothstep(DIVE_START, DIVE_START + 0.9, seconds)
	tube.position = Vector2(0.0, lift - slide * 52.0)
	tube.rotation = -0.10 * smoothstep(DIVE_START, DIVE_START + 0.3, seconds) * (1.0 - slide * 0.5)
	tube.scale = Vector2.ONE * lerpf(1.0, 0.55, slide)
	tube.modulate.a = 1.0 - smoothstep(DIVE_START + 0.55, DIVE_START + 0.95, seconds)
	wave.modulate.a = 1.0 - smoothstep(DIVE_START + 0.3, DIVE_START + 0.8, seconds)
	# The opening turns into a window onto the bridge vault while it is still in shadow.
	veil_material.set_shader_parameter("size", view)
	veil_material.set_shader_parameter("center", art.position + OPENING_CENTER * zoom)
	veil_material.set_shader_parameter("radius", OPENING_RADIUS * zoom)
	veil_material.set_shader_parameter("foot", art.position.y + OPENING_FOOT * zoom)
	veil_material.set_shader_parameter("open", smoothstep(DIVE_START + 0.45, DIVE_START + 0.8, seconds))
	opening_radius = OPENING_RADIUS * zoom
	arc.modulate.a = 1.0 - smoothstep(DIVE_END - 0.35, DIVE_END, seconds)
	veil.modulate.a = 1.0 - smoothstep(DIVE_END - 0.25, DIVE_END, seconds)
	queue_redraw()

func _draw() -> void:
	# The drop: falls onto the upper wave, then a short ripple.
	var s := art.scale.x
	var drop_t := clampf(time / 0.42, 0.0, 1.0)
	var surface := art.position + Vector2(255.0, 292.0) * s
	if time < 0.42:
		var y := lerpf(art.position.y + 60.0 * s, surface.y, drop_t * drop_t)
		draw_circle(Vector2(surface.x, y), 4.2 * s, Color("#bfefff"))
		draw_circle(Vector2(surface.x, y - 3.0 * s), 2.6 * s, Color("#bfefff"))
	elif time < 1.1:
		var r := (time - 0.42) / 0.68
		var alpha := 0.85 * (1.0 - r)
		draw_arc(surface, (6.0 + r * 26.0) * s, PI, TAU, 24, Color(0.75, 0.94, 1.0, alpha), 1.6 * s)
		draw_arc(surface, (3.0 + r * 15.0) * s, PI, TAU, 18, Color(0.75, 0.94, 1.0, alpha * 0.7), 1.2 * s)
