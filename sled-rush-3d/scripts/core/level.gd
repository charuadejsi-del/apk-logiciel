extends Node3D
const PlayerScene = preload("res://scenes/player/Player.tscn")
const CameraScene = preload("res://scenes/player/CameraRig.tscn")
const Sled = preload("res://scripts/gameplay/sled_controller.gd")
const ChaseCamera = preload("res://scripts/gameplay/camera_rig.gd")
const Track = preload("res://scripts/gameplay/track_geometry.gd")
const HUD = preload("res://scripts/core/hud.gd")
const RideAudio = preload("res://scripts/core/ride_audio.gd")
const RideFX = preload("res://scripts/gameplay/ride_fx.gd")
var audio: RideAudio
var score: int = 0
var combo: int = 1
var combo_time: float = 0.0
var moving_hazards: Array[StaticBody3D] = []
var hazard_positions: Array[Vector3] = []
var near_misses: Dictionary = {}
var coins: int = 0
var pickups: Array[Area3D] = []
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
	_box(Vector3(8.5,0.45,0.55),track.point(418.0)+Vector3.UP*5.6,Color("#d4a640"),false)
	_add_coins()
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
	audio = RideAudio.new()
	add_child(audio)
	hud.mute_requested.connect(audio.toggle)
	player.launched.connect(func() -> void:
		audio.play_event("boost")
		hud.flash("TURBO !")
	)
	var fx := RideFX.new()
	fx.rider = player
	add_child(fx)
	player.crashed.connect(_on_crashed)
	player.landed.connect(func() -> void:
		_reward(100,"SAUT RÉUSSI")
		audio.play_event("land")
	)
	player.recovered.connect(_on_recovered)
	player.finished.connect(_on_finished)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	if not player.ended:
		elapsed += delta
	var distance: float = track.distance_at(player.position.z)
	combo_time = maxf(0.0,combo_time-delta)
	if combo_time<=0.0: combo=1
	for i: int in range(moving_hazards.size()):
		var hazard := moving_hazards[i]
		var origin := hazard_positions[i]
		hazard.position.x = origin.x+sin(elapsed*2.4+float(i))*0.55
		if not player.ended and player.crash_time<=0.0 and not near_misses.has(i) and absf(player.position.z-origin.z)<1.2 and absf(player.position.x-hazard.position.x)>1.1 and absf(player.position.x-hazard.position.x)<2.0:
			near_misses[i]=true
			_reward(50,"DE JUSTESSE")
	hud.update_status(elapsed,player.speed,clampf(distance/Track.LENGTH,0.0,1.0),retries)
	hud.set_sector(Track.SECTOR_NAMES[track.sector(distance)])
	hud.set_coins(coins)
	hud.set_action(score,combo,player.speed,player.boost_time>0.0,player.crash_time>0.0)
	audio.update_ride(player.speed,player.water_mode,player.ended or player.crash_time>0.0)
	for pickup: Area3D in pickups:
		if is_instance_valid(pickup):
			pickup.rotate_y(delta*3.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R and not restart_requested:
		restart_requested = true
		get_tree().reload_current_scene()

func _on_crashed() -> void:
	combo=1
	combo_time=0.0
	audio.play_event("hit")
	hud.flash("CHOC !")
	if DisplayServer.get_name()!="headless": Input.vibrate_handheld(100)

func _on_recovered() -> void:
	retries += 1
	combo=1
	combo_time=0.0
	hud.flash("Reprise !")
func _on_finished() -> void:
	audio.play_event("finish")
	hud.show_finish(elapsed,retries,coins,score)

func _environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("#558dbd")
	atmosphere.sky_horizon_color = Color("#d9e5eb")
	atmosphere.ground_bottom_color = Color("#a1b4c4")
	atmosphere.ground_horizon_color = Color("#d9e5eb")
	sky.sky_material = atmosphere
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d9e8ff")
	env.ambient_light_energy = 0.58
	env.fog_enabled = true
	env.fog_light_color = Color("#c4def1")
	env.fog_density = 0.0035
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-39,-57,0)
	sun.light_energy = 1.12
	sun.light_color = Color("#fff0d9")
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
			_box(Vector3(0.24,0.18,5.4),track.point(float(i),side*Track.HALF_WIDTH),Color("#b8cad5"),false)
	# Stone paving stripes are purely visual; physics remains a smooth ramp.
	for i: int in range(0,45,4):
		_box(Vector3(8.0,0.05,0.09),track.point(float(i))+Vector3.UP*0.03,Color("#777e7c"),false)

func _finish_strip(st: SurfaceTool, section: int) -> void:
	st.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	var palette: Array[Color] = [Color("#9e9e8c"),Color("#a9c4d5"),Color("#c5dce4"),Color("#2299b9"),Color("#b7ccda"),Color("#80c3ea")]
	if section == 3:
		var water := ShaderMaterial.new()
		water.shader = preload("res://assets/materials/water.gdshader")
		mesh.material_override = water
	else:
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/materials/ground.gdshader")
		m.set_shader_parameter("base_color",palette[section])
		m.set_shader_parameter("surface_kind",section)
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

func _embankments() -> void:
	# Continuous visual terrain outside the unchanged playable collider.
	# It follows the slope and curve, including the level canal section.
	for side: float in [-1.0,1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in range(-12,434):
			var d: float = float(i)
			var e: float = d+1.0
			var a := track.point(d,side*4.2)
			var b := track.point(d,side*5.8)
			var c := track.point(e,side*4.2)
			var q := track.point(e,side*5.8)
			a.y -= 0.12
			c.y -= 0.12
			b.y = track.height_at(d)-0.16
			q.y = track.height_at(e)-0.16
			var far_a := track.point(d,side*30.0)
			var far_b := track.point(e,side*30.0)
			far_a.y = b.y-0.1
			far_b.y = q.y-0.1
			for v: Vector3 in [a,c,b,b,c,q,b,q,far_a,far_a,q,far_b]:
				st.add_vertex(v)
		st.generate_normals()
		var surface := MeshInstance3D.new()
		surface.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#b5b1a6")
		mat.roughness = 0.92
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		surface.material_override = mat
		add_child(surface)

func _decor() -> void:
	_embankments()
	var colors: Array[Color] = [Color("#ce9371"),Color("#b96d60"),Color("#e0bc85"),Color("#8ba9a7"),Color("#d7b6a0"),Color("#d8d0ad")]
	var trim := Color("#e9d9c0")
	var roof := Color("#884e43")
	var glass := Color("#304e65")
	var stone := Color("#918879")
	for i: int in range(0,420,12):
		for side: float in [-1.0,1.0]:
			var d := float(i)
			var style: int = (int(i/12)+(0 if side<0.0 else 3))%6
			var setback: float = 10.5 if track.sector(d)==1 or track.sector(d)==4 else 9.2
			var width: float = 5.4+float(style%2)*0.6
			var depth: float = 13.0+float(style%3)*1.5
			var base := track.point(d,side*setback)
			# The platform extends down to the lowest sampled grade across the footprint.
			var half_span: float = depth/(2.0*Track.LONG_SCALE)
			var low: float = minf(track.height_at(d-half_span),track.height_at(d+half_span))
			var high: float = maxf(track.height_at(d-half_span),track.height_at(d+half_span))
			for j: int in range(1,9):
				var sample: float = track.height_at(lerpf(d-half_span,d+half_span,float(j)/9.0))
				low = minf(low,sample)
				high = maxf(high,sample)
			base.y = high+0.06
			var foundation_height: float = base.y-low+0.85
			_box(Vector3(width+0.5,foundation_height,depth+0.5),base-Vector3.UP*foundation_height*0.5,stone,false)
			var floors: int = 3+style%3
			var h: float = 1.0+float(floors)*1.65
			_box(Vector3(width,h,depth),base+Vector3.UP*h*0.5,colors[style],false)
			_box(Vector3(width+0.48,0.35,depth+0.55),base+Vector3.UP*(h+0.12),roof,false)
			_box(Vector3(width-0.8,0.36,depth-0.7),base+Vector3.UP*(h+0.45),Color("#d9e3e7"),false)
			_box(Vector3(width+0.22,0.23,depth+0.22),base+Vector3.UP*0.22,trim,false)
			var face_x: float = -side*(width*0.5+0.04)
			for floor_index: int in range(floors):
				var y: float = 1.05+float(floor_index)*1.65
				for window_index: int in range(3):
					var z: float = (float(window_index)-1.0)*depth*0.27
					var w := base+Vector3(face_x,y,z)
					_box(Vector3(0.12,1.40,1.10),w,trim,false)
					_box(Vector3(0.15,1.13,0.79),w+Vector3(-side*0.09,0,0),glass,false)
					_box(Vector3(0.17,0.07,0.85),w+Vector3(-side*0.16,0.09,0),trim,false)
					_box(Vector3(0.17,1.13,0.065),w+Vector3(-side*0.16,0,0),trim,false)
					for shutter: float in [-1.0,1.0]:
						_box(Vector3(0.13,1.22,0.30),w+Vector3(-side*0.10,0,shutter*0.66),Color("#416c60") if style%2==0 else Color("#795844"),false)
					_box(Vector3(0.30,0.13,1.35),w+Vector3(-side*0.13,-0.73,0),trim,false)
					if floor_index==1 and (style+window_index)%2==0:
						_box(Vector3(0.9,0.17,1.48),w+Vector3(-side*0.49,-0.74,0),stone,false)
						_box(Vector3(0.07,0.48,1.44),w+Vector3(-side*0.88,-0.45,0),Color("#404d55"),false)
				_box(Vector3(0.15,0.15,depth),base+Vector3(face_x,y+0.79,0),trim,false)
			# Recessed entrance and architrave.
			_box(Vector3(0.17,1.85,1.30),base+Vector3(face_x,0.93,0),Color("#654638"),false)
			_box(Vector3(0.23,0.22,1.65),base+Vector3(face_x,1.96,0),trim,false)
			for edge: float in [-1.0,1.0]:
				_box(Vector3(0.20,h,0.25),base+Vector3(face_x,h*0.5,edge*(depth*0.5-0.18)),trim,false)
			if i%24 == 0:
				var pole := track.point(d,side*4.9)
				_box(Vector3(0.32,0.24,0.32),pole+Vector3.UP*0.1,stone,false)
				_box(Vector3(0.12,2.4,0.12),pole+Vector3.UP*1.2,Color("#304352"),false)
				_box(Vector3(0.38,0.44,0.38),pole+Vector3.UP*2.4,Color("#ffe1a0"),false)
				_box(Vector3(0.53,0.12,0.53),pole+Vector3.UP*2.67,Color("#304352"),false)
			if track.sector(d)==3:
				_box(Vector3(1.6,0.65,17.6),track.point(d,side*5.3)-Vector3.UP*0.12,stone,false)
				_box(Vector3(1.75,0.17,17.6),track.point(d,side*5.3)+Vector3.UP*0.25,trim,false)
	# Three original stylized bridges/arches, clear over the playable strip.
	for d: float in [15.0,122.0,197.0]:
		for side: float in [-1.0,1.0]:
			_box(Vector3(0.85,5.8,1.8),track.point(d,side*5.0)+Vector3.UP*2.9,Color("#c9ae91"),false)
		# Segmented masonry arch, with clear opening above the rider.
		for segment: int in range(17):
			var angle: float = PI*float(segment)/16.0
			var arch_point := track.point(d)+Vector3(cos(angle)*5.0,3.1+sin(angle)*2.9,0)
			_box(Vector3(0.9,0.68,1.8),arch_point,Color("#b89c80") if segment%2==0 else Color("#d0b79c"),false)

func _hazard(d: float, side: float, boat: bool) -> void:
	var p := track.point(d,side)
	var size := Vector3(1.3,0.75,3.5) if boat else Vector3(1.35,1.25,0.7)
	var b := _box(size,p+Vector3.UP*size.y/2.0,Color("#253747") if boat else Color("#d43c42"),true)
	b.add_to_group("hazards")
	if boat:
		moving_hazards.append(b as StaticBody3D)
		hazard_positions.append(b.position)
	var stripe := MeshInstance3D.new()
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(1.1,0.16,2.8) if boat else Vector3(1.36,0.22,0.72)
	stripe.mesh = stripe_mesh
	stripe.material_override = _mat(Color("#cc6a40") if boat else Color.WHITE)
	b.add_child(stripe)
	stripe.position.y = 0.9-size.y/2.0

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

func _add_coins() -> void:
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.24
	coin_mesh.bottom_radius = 0.24
	coin_mesh.height = 0.085
	coin_mesh.radial_segments = 16
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("#ffca43")
	gold.metallic = 0.55
	gold.roughness = 0.3
	gold.emission_enabled = true
	gold.emission = Color("#80500d")
	coin_mesh.material = gold
	var sphere := SphereShape3D.new()
	sphere.radius = 0.55
	for section: int in range(6):
		var start: float = Track.CHECKPOINTS[section]+10.0
		var side: float = -1.65 if section%2==0 else 1.65
		for j: int in range(6):
			var d: float = start+float(j)*2.0
			var pickup := Area3D.new()
			pickup.collision_layer = 0
			pickup.collision_mask = 2
			add_child(pickup)
			pickup.position = track.point(d,side)+Vector3.UP*0.7
			var shape := CollisionShape3D.new()
			shape.shape = sphere
			pickup.add_child(shape)
			var mesh := MeshInstance3D.new()
			mesh.mesh = coin_mesh
			mesh.rotation.x = PI/2.0
			pickup.add_child(mesh)
			pickups.append(pickup)
			pickup.body_entered.connect(_collect.bind(pickup))

func _collect(body: Node3D, pickup: Area3D) -> void:
	if body != player or player.ended or player.crash_time>0.0 or pickup.is_queued_for_deletion(): return
	coins += 1
	audio.play_event("coin")
	_reward(10,"+1 PIÈCE")
	pickup.queue_free()

func _reward(points: int, title: String) -> void:
	combo=mini(3,combo+1) if combo_time>0.0 else 1
	combo_time=4.0
	score+=points*combo
	hud.flash("%s  +%d  x%d"%[title,points*combo,combo])
