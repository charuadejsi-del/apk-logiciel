extends Node3D
const PlayerScene = preload("res://scenes/player/Player.tscn")
const CameraScene = preload("res://scenes/player/CameraRig.tscn")
const Sled = preload("res://scripts/gameplay/sled_controller.gd")
const ChaseCamera = preload("res://scripts/gameplay/camera_rig.gd")
const Track = preload("res://scripts/gameplay/track_geometry.gd")
const HUD = preload("res://scripts/core/hud.gd")
var track: Track = Track.new()
var player: Sled
var hud: HUD
var elapsed: float = 0.0
var retries: int = 0
var materials: Dictionary = {}
var batches: Dictionary = {}
var restart_requested: bool = false

func _ready() -> void:
	_environment()
	_track()
	_decor()
	for d: float in [28.0,60.0,80.0,100.0,127.0,180.0,235.0,278.0,300.0,348.0,398.0]:
		var side: float = -2.5 if int(d)%3==0 else 2.5
		_hazard(d,side,track.sector(d)==3)
	for d: float in Track.BOOSTS:
		_boost(d)
	for side: float in [-1.0,1.0]:
		_box(Vector3(0.48,3.6,0.48),track.point(419.0,side*4.0)+Vector3.UP*1.8,Color("#d4a640"),false)
	_box(Vector3(8.5,0.55,0.55),track.point(419.0)+Vector3.UP*3.6,Color("#d4a640"),false)
	_flush_batches()
	player = PlayerScene.instantiate() as Sled
	player.position = track.point(2.0)+Vector3.UP*0.65
	player.track = track
	add_child(player)
	var camera := CameraScene.instantiate() as ChaseCamera
	camera.target = player
	camera.track = track
	add_child(camera)
	hud = HUD.new()
	add_child(hud)
	player.recovered.connect(_on_recovered)
	player.finished.connect(_on_finished)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	if not player.ended:
		elapsed += delta
	var distance: float = -player.position.z
	hud.update_status(elapsed,player.speed,clampf(distance/Track.LENGTH,0.0,1.0),retries)
	hud.set_sector(Track.SECTOR_NAMES[track.sector(distance)])

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R and not restart_requested:
		restart_requested = true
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
	env.fog_enabled = true
	env.fog_light_color = Color("#c4def1")
	env.fog_density = 0.008
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-32,0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 65.0
	add_child(sun)

func _mat(c: Color) -> StandardMaterial3D:
	if not materials.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		materials[c] = m
	return materials[c] as StandardMaterial3D

func _track() -> void:
	# Six sectors share one continuous mesh collider. Cross-sections sample the half-pipe.
	var vertices := PackedVector3Array()
	var st := SurfaceTool.new()
	var current: int = -1
	for i: int in range(-8,426):
		var section: int = track.sector(float(i))
		if section != current:
			if current != -1:
				_finish_strip(st,current)
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			current = section
		for j: int in range(12):
			var x0: float = -Track.HALF_WIDTH+float(j)*Track.HALF_WIDTH/6.0
			var x1: float = x0+Track.HALF_WIDTH/6.0
			var a := track.point(float(i),x0)
			var b := track.point(float(i),x1)
			var c := track.point(float(i+1),x0)
			var d := track.point(float(i+1),x1)
			for v: Vector3 in [a,c,b,b,c,d]:
				st.set_smooth_group(0)
				st.add_vertex(v)
				vertices.append(v)
	_finish_strip(st,current)
	var body := StaticBody3D.new()
	body.name = "ContinuousTrackCollider"
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(vertices)
	shape.backface_collision = true
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	for i: int in range(0,420,4):
		for side: float in [-1.0,1.0]:
			_box(Vector3(0.24,0.18,3.6),track.point(float(i),side*Track.HALF_WIDTH),Color("#b8cad5"),false)
	# Stone paving stripes are purely visual; physics remains a smooth ramp.
	for i: int in range(0,45,2):
		_box(Vector3(8.0,0.05,0.09),track.point(float(i))+Vector3.UP*0.03,Color("#777e7c"),false)

func _finish_strip(st: SurfaceTool, section: int) -> void:
	st.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	var palette: Array[Color] = [Color("#9e9e8c"),Color("#e5f3fc"),Color("#c5dce4"),Color("#2299b9"),Color("#edf6ff"),Color("#80c3ea")]
	if section == 3:
		var water := ShaderMaterial.new()
		water.shader = preload("res://assets/materials/water.gdshader")
		mesh.material_override = water
	else:
		var m := _mat(palette[section])
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.22 if section == 5 else 0.8
		mesh.material_override = m
	add_child(mesh)

func _box(size: Vector3, at: Vector3, color: Color, solid: bool) -> Node3D:
	if not solid:
		# Spatially chunk repeated primitives to avoid one draw call per window.
		var key: String = str(size)+str(color)+str(floori(-at.z/40.0))
		if not batches.has(key):
			batches[key] = {"size":size,"color":color,"positions":[]}
		batches[key]["positions"].append(at)
		return null
	var root := StaticBody3D.new()
	add_child(root)
	root.position = at
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	mesh.material_override = _mat(color)
	root.add_child(mesh)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	root.add_child(collider)
	return root

func _flush_batches() -> void:
	for key: String in batches:
		var data: Dictionary = batches[key]
		var cube := BoxMesh.new()
		cube.size = data["size"]
		cube.material = _mat(data["color"])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cube
		var positions: Array = data["positions"]
		mm.instance_count = positions.size()
		for i: int in range(positions.size()):
			mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,positions[i]))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		add_child(node)
	batches.clear()

func _decor() -> void:
	var colors: Array[Color] = [Color("#e7bc91"),Color("#c98d75"),Color("#ead8ac"),Color("#9fbfc5")]
	for i: int in range(0,420,12):
		for side: float in [-1.0,1.0]:
			var d := float(i)
			var base := track.point(d,side*8.7)
			var h := 7.0+float(i%3)*0.7
			_box(Vector3(5.6,h,10.0),base+Vector3.UP*(h/2.0-1.0),colors[(int(i/12)+(0 if side<0 else 1))%4],false)
			_box(Vector3(6.0,0.4,10.4),base+Vector3.UP*(h-0.8),Color("#a65345"),false)
			for floor_index: int in range(2):
				for window_index: int in range(3):
					var w := base+Vector3(-side*2.83,1.1+floor_index*2.15,-3.1+window_index*3.0)
					_box(Vector3(0.08,1.4,1.0),w,Color("#31506b"),false)
					_box(Vector3(0.16,0.15,1.35),w-Vector3.UP*0.76,Color("#e5d8c1"),false)
			if i%24 == 0:
				var pole := track.point(d,side*4.5)
				_box(Vector3(0.12,2.4,0.12),pole+Vector3.UP*1.2,Color("#304352"),false)
				_box(Vector3(0.38,0.44,0.38),pole+Vector3.UP*2.4,Color("#ffe1a0"),false)
			if track.sector(d)==3:
				_box(Vector3(1.6,0.4,11.8),track.point(d,side*5.3)+Vector3.UP*0.12,Color("#c4b49a"),false)
	# Three original stylized bridges/arches, clear over the playable strip.
	for d: float in [15.0,122.0,197.0]:
		for side: float in [-1.0,1.0]:
			_box(Vector3(0.85,5.8,1.8),track.point(d,side*5.0)+Vector3.UP*2.9,Color("#c9ae91"),false)
		_box(Vector3(10.8,0.85,1.8),track.point(d)+Vector3.UP*5.6,Color("#c9ae91"),false)

func _hazard(d: float, side: float, boat: bool) -> void:
	var p := track.point(d,side)
	var size := Vector3(1.3,0.75,3.5) if boat else Vector3(1.35,1.25,0.7)
	var b := _box(size,p+Vector3.UP*size.y/2.0,Color("#253747") if boat else Color("#d43c42"),true)
	b.add_to_group("hazards")
	_box(Vector3(1.1,0.16,2.8) if boat else Vector3(1.36,0.22,0.72),p+Vector3.UP*0.9,Color("#cc6a40") if boat else Color.WHITE,false)

func _boost(d: float) -> void:
	var p := track.point(d)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	add_child(area)
	area.position = p+Vector3.UP*1.3
	var shape := BoxShape3D.new()
	shape.size = Vector3(8.4,4.0,1.6)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	area.add_child(cs)
	for offset: float in [-2.4,0.0,2.4]:
		_box(Vector3(2.0,0.08,1.15),track.point(d,offset)+Vector3.UP*0.09,Color("#ffc934"),false)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body == player:
			player.launch()
	)
