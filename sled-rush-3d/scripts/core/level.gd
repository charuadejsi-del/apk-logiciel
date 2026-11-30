extends Node3D
const PlayerScene = preload("res://scenes/player/Player.tscn")
const CameraScene = preload("res://scenes/player/CameraRig.tscn")
const HUD = preload("res://scripts/core/hud.gd")
var length: float = 156.0
var player: CharacterBody3D
var hud: CanvasLayer
var elapsed: float = 0.0
var retries: int = 0
var materials: Dictionary = {}
func center_at(d: float) -> float:
	return 3.0 * sin(d * 0.045) - 1.4 * sin(d * 0.09)
func height_at(d: float) -> float:
	return 8.0 - d * 0.075 + 1.6 * exp(-pow((d-48.0)/5.0,2.0))
func tangent_at(d: float) -> Vector3:
	return Vector3(center_at(d+0.5)-center_at(d-0.5),0,-1).normalized()
func point(d: float, offset: float = 0.0) -> Vector3:
	var t := tangent_at(d)
	return Vector3(center_at(d),height_at(d),-d) + Vector3(-t.z,0,t.x)*offset
func _ready() -> void:
	_environment()
	_track()
	_decor()
	for d: float in [27.0,65.0,96.0,132.0]:
		var side: float = -2.0 if int(d)%2 == 0 else 2.0
		var p := point(d,side)
		var b := _box(Vector3(1.35,1.25,0.7),p+Vector3.UP*0.625,Color("#d43c42"),true)
		b.add_to_group("hazards")
		_box(Vector3(1.36,0.22,0.72),p+Vector3.UP*0.9,Color.WHITE,false)
	_trigger(48.0,true)
	_trigger(80.0,false)
	for side: float in [-1.0,1.0]:
		_box(Vector3(0.45,3.2,0.45),point(154.0,4.1*side)+Vector3.UP*1.6,Color("#edb54e"),false)
	_box(Vector3(8.6,0.55,0.6),point(154.0)+Vector3.UP*3.0,Color("#edb54e"),false)
	player = PlayerScene.instantiate()
	player.position = point(2.0)+Vector3.UP*0.65
	player.track = self
	add_child(player)
	var camera := CameraScene.instantiate()
	camera.target = player
	camera.track = self
	add_child(camera)
	hud = HUD.new()
	add_child(hud)
	player.recovered.connect(_on_recovered)
	player.finished.connect(_on_finished)

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	if not player.ended:
		elapsed += delta
	hud.update_status(elapsed,player.speed,clampf(-player.position.z/length,0.0,1.0),retries)
	if Input.is_physical_key_pressed(KEY_R):
		get_tree().reload_current_scene()

func _on_recovered() -> void:
	retries += 1
func _on_finished() -> void:
	hud.show_finish(elapsed,retries)

func _environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#b7d9f1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d9e8ff")
	env.ambient_light_energy = 0.75
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-32,0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

func _mat(c: Color) -> StandardMaterial3D:
	if not materials.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		materials[c] = m
	return materials[c]

func _track() -> void:
	# Continuous collision strip, grouped by surface for low draw overhead.
	var vertices := PackedVector3Array()
	var st := SurfaceTool.new()
	var current: int = -1
	for i: int in range(-4,161):
		var section: int = 0 if i < 25 else (1 if i < 72 else (2 if i < 116 else 1))
		if section != current:
			if current != -1:
				_finish_strip(st,current)
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			current = section
		var a := point(float(i),-4.0)
		var b := point(float(i),4.0)
		var c := point(float(i+1),-4.0)
		var d := point(float(i+1),4.0)
		for v: Vector3 in [a,c,b,b,c,d]:
			st.add_vertex(v)
			vertices.append(v)
	_finish_strip(st,current)
	var body := StaticBody3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(vertices)
	shape.backface_collision = true
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	# Narrow visible side edging.
	for i: int in range(0,156,4):
		for side: float in [-1.0,1.0]:
			_box(Vector3(0.23,0.18,3.8),point(float(i),side*4.0),Color("#c5d5dc"),false)

func _finish_strip(st: SurfaceTool, section: int) -> void:
	st.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	var palette: Array[Color] = [Color("#9e9e8c"),Color("#e5f3fc"),Color("#79badb")]
	var m := _mat(palette[section])
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = m
	add_child(mesh)

func _box(size: Vector3, at: Vector3, color: Color, solid: bool) -> Node3D:
	var root: Node3D = StaticBody3D.new() if solid else Node3D.new()
	add_child(root)
	root.position = at
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	mesh.material_override = _mat(color)
	root.add_child(mesh)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		root.add_child(collider)
	return root

func _decor() -> void:
	_box(Vector3(100,0.3,190),Vector3(0,-11,-70),Color("#258dab"),false)
	var colors: Array[Color] = [Color("#e7bc91"),Color("#c98d75"),Color("#ead8ac"),Color("#9fbfc5")]
	for i: int in range(0,156,12):
		for side: float in [-1.0,1.0]:
			var d := float(i)
			var base := point(d,side*8.8)
			var h := 6.0+float(i%5)*0.7
			_box(Vector3(5.6,h,10.0),base+Vector3.UP*(h/2.0-1.0),colors[(int(i/12) + (0 if side<0 else 1))%4],false)
			_box(Vector3(6.0,0.4,10.4),base+Vector3.UP*(h-0.8),Color("#a65345"),false)
			for floor_index: int in range(2):
				for window_index: int in range(3):
					var w := base+Vector3(-side*2.83,1.1+floor_index*2.15,-3.1+window_index*3.0)
					_box(Vector3(0.08,1.25,0.95),w,Color("#31506b"),false)
			if i%24 == 0:
				var pole := point(d,side*3.8)
				_box(Vector3(0.12,2.4,0.12),pole+Vector3.UP*1.2,Color("#304352"),false)
				_box(Vector3(0.38,0.44,0.38),pole+Vector3.UP*2.4,Color("#ffe1a0"),false)

func _trigger(d: float, boost: bool) -> void:
	var p := point(d)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	add_child(area)
	area.position = p+Vector3.UP*1.2
	var shape := BoxShape3D.new()
	shape.size = Vector3(7.7,3.0,1.3)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	area.add_child(cs)
	if boost:
		for offset: float in [-2.2,0.0,2.2]:
			_box(Vector3(1.9,0.07,1.0),point(d,offset)+Vector3.UP*0.06,Color("#ffcb34"),false)
		area.body_entered.connect(func(body: Node3D) -> void:
			if body == player: player.launch())
	else:
		area.body_entered.connect(func(body: Node3D) -> void:
			if body == player: player.checkpoint = point(d+2.0)+Vector3.UP*0.65)
