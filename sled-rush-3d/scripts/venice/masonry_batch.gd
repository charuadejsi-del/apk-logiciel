extends RefCounted
## Combines nearby static architectural details by material. Colors are per vertex.
var frame := Transform3D.IDENTITY
var material_ids: Dictionary = {}
var surface: SurfaceTool
var chunk: int = 0

func quad(kind: String, color: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if surface == null:
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material_id: float = float(material_ids[kind])
	var points := [frame * a, frame * b, frame * c, frame * d]
	var normal: Vector3 = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
	for index: int in [0, 1, 2, 0, 2, 3]:
		surface.set_color(color)
		surface.set_uv(Vector2(material_id, 0))
		surface.set_normal(normal)
		surface.add_vertex(points[index])

func box(kind: String, color: Color, center: Vector3, size: Vector3) -> void:
	var low := center - size * 0.5
	var high := center + size * 0.5
	var a := Vector3(low.x, low.y, low.z)
	var b := Vector3(high.x, low.y, low.z)
	var c := Vector3(high.x, high.y, low.z)
	var d := Vector3(low.x, high.y, low.z)
	var e := Vector3(low.x, low.y, high.z)
	var f := Vector3(high.x, low.y, high.z)
	var g := Vector3(high.x, high.y, high.z)
	var h := Vector3(low.x, high.y, high.z)
	quad(kind, color, a, b, c, d)
	quad(kind, color, f, e, h, g)
	quad(kind, color, e, a, d, h)
	quad(kind, color, b, f, g, c)
	quad(kind, color, d, c, g, h)
	quad(kind, color, e, f, b, a)

func beam(kind: String, color: Color, a: Vector3, b: Vector3, thickness: float, depth: float) -> void:
	var saved_frame := frame
	var angle := atan2(b.y - a.y, b.x - a.x)
	frame = frame * Transform3D(Basis(Vector3.BACK, angle), (a + b) * 0.5)
	box(kind, color, Vector3.ZERO, Vector3(a.distance_to(b), thickness, depth))
	frame = saved_frame

func flush(parent: Node3D, material: ShaderMaterial, label: String) -> void:
	if surface == null:
		return
	var instance := MeshInstance3D.new()
	instance.name = "%s_%02d" % [label, chunk]
	surface.set_material(material)
	surface.index()
	instance.mesh = surface.commit()
	parent.add_child(instance)
	surface = null
	chunk += 1
