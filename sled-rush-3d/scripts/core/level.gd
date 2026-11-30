extends Node3D
signal replay_requested
signal menu_requested
signal next_requested
signal finished_stage(index: int, outcome: Dictionary)
const PlayerScene = preload("res://scenes/player/Player.tscn")
const CameraScene = preload("res://scenes/player/CameraRig.tscn")
const Sled = preload("res://scripts/gameplay/sled_controller.gd")
const ChaseCamera = preload("res://scripts/gameplay/camera_rig.gd")
const Track = preload("res://scripts/gameplay/track_geometry.gd")
const Gondola = preload("res://assets/models/gondola.glb")
const MasonryBatch = preload("res://scripts/venice/masonry_batch.gd")
const Streetscape = preload("res://scripts/venice/streetscape.gd")
const HUD = preload("res://scripts/core/hud.gd")
const RideAudio = preload("res://scripts/core/ride_audio.gd")
const Records = preload("res://scripts/core/venice_records.gd")
const Harbor = preload("res://scripts/venice/harbor.gd")
const RideFX = preload("res://scripts/gameplay/ride_fx.gd")
const Campaign = preload("res://scripts/campaign/campaign.gd")
const StageTrack = preload("res://scripts/campaign/stage_track.gd")
const StageDressing = preload("res://scripts/campaign/stage_dressing.gd")
const StageEvents = preload("res://scripts/campaign/stage_events.gd")
const PontDesCloches = preload("res://scripts/venice/pont_des_cloches.gd")
## Precision avoidance: a moving obstacle passed within this lateral window, cleanly, once.
const NEAR_MIN := 1.1
const NEAR_MAX := 2.0
const LEGACY_SPLITS: Array[String] = ["Pont", "Place", "Arches", "Canal", "Port", "Quartier", "Glace"]
var audio: RideAudio
var score: int = 0
var combo: int = 1
var combo_time: float = 0.0
var moving_hazards: Array[AnimatableBody3D] = []
var hazard_positions: Array[Vector3] = []
var near_misses: Dictionary = {}
var coins: int = 0
var pickups: Array[Area3D] = []
var track: Track = Track.new()
## 0 = Venise 01 (historic layout), 1-4 = data-driven Venise 02-05.
var stage_index := 0
var stage_data: Dictionary = {}
var split_names: Array[String] = LEGACY_SPLITS
## Training: replay a signature passage from an approach point; results kept apart.
var training := false
var training_from := 0.0
var training_to := 0.0
var training_done := false
signal training_finished(time: float, best: float)
var moments: PontDesCloches
var stamp_taken := false
var stamp_node: Node3D
var near_pending: Dictionary = {}
var crash_serial := 0
var was_water := false
var player: Sled
var hud: HUD
var streetscape
var elapsed: float = 0.0
var retries: int = 0
var materials: Dictionary = {}
var batches: Dictionary = {}
var hazard_art := MasonryBatch.new()
var restart_requested: bool = false
var sun: DirectionalLight3D
var settings := ConfigFile.new()
var waiting_for_start := false
var camera: ChaseCamera
var paths: Dictionary = {}
var harbor
var hud_clock := 0.0
var records := Records.new()
var recorded := PackedVector3Array()
var splits := PackedFloat32Array()
var ghost_mesh: MeshInstance3D
var last_split := 0.0
var split_boundaries: Array[float] = [45.0, 145.0, 206.0, Track.HARBOR_START, Track.HARBOR_END, 654.0, Track.LENGTH]
const DISPLAY_SETTINGS := "user://display.cfg"

func _ready() -> void:
	if stage_index > 0:
		stage_data = Campaign.stage(stage_index)
		track = StageTrack.new()
		track.setup(stage_data)
		split_boundaries.clear()
		split_names = []
		for split: Array in stage_data["splits"]:
			split_boundaries.append(float(split[0]))
			split_names.append(str(split[1]))
		split_boundaries[split_boundaries.size() - 1] = track.length
	records.configure(stage_index)
	records.can_save = DisplayServer.get_name() != "headless"
	records.load_preferences()
	_environment()
	_track()
	if stage_index > 0:
		streetscape = StageDressing.new()
		streetscape.name = "VeniceStage%02d" % (stage_index + 1)
		add_child(streetscape)
		streetscape.build_stage(track, stage_data)
	else:
		streetscape = Streetscape.new()
		streetscape.name = "VeniceStreetscape"
		add_child(streetscape)
		streetscape.build(track)
	hazard_art.material_ids = streetscape.batch.material_ids
	if stage_index > 0:
		_build_stage_content()
	else:
		_build_venice01_content()
	_flush_batches()
	player = PlayerScene.instantiate() as Sled
	player.position = track.point(2.0)+Vector3.UP*0.65
	player.track = track
	add_child(player)
	apply_race_style()
	_create_ghost()
	if stage_index > 0:
		harbor = StageEvents.new()
		add_child(harbor)
		harbor.build(track, player, stage_data)
	else:
		harbor = Harbor.new()
		add_child(harbor)
		harbor.build(track, player)
	if not training:
		_place_stamp()
	if stage_index == 0:
		moments = PontDesCloches.new()
		add_child(moments)
		moments.build(track, player, harbor.rival)
	_finish_setup()
	if training:
		var start := track.point(training_from) + Vector3.UP * 0.65
		player.position = start
		player.checkpoint = start
		for i: int in range(track.checkpoints.size()):
			if track.checkpoints[i] <= training_from:
				player.checkpoint_index = i
		if is_instance_valid(ghost_mesh):
			ghost_mesh.queue_free()
		elapsed = 0.0

func _place_stamp() -> void:
	var spot: Array = Campaign.STAMP_SPOTS[stage_index]
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = track.point(float(spot[0]), float(spot[1])) + Vector3.UP * float(spot[2])
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.0
	shape.shape = sphere
	area.add_child(shape)
	stamp_node = Node3D.new()
	area.add_child(stamp_node)
	var disc := MeshInstance3D.new()
	var coin := CylinderMesh.new()
	coin.top_radius = 0.42
	coin.bottom_radius = 0.42
	coin.height = 0.08
	coin.radial_segments = 20
	disc.mesh = coin
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("#b8862f")
	ink.emission_enabled = true
	ink.emission = Color("#ffcf5a")
	ink.emission_energy_multiplier = 0.9
	disc.material_override = ink
	disc.rotation.x = PI * 0.5
	stamp_node.add_child(disc)
	var mark := Label3D.new()
	mark.text = Campaign.STAMPS[stage_index].substr(0, 1)
	mark.font_size = 64
	mark.pixel_size = 0.008
	mark.modulate = Color("#5b2f1a")
	mark.position.z = 0.05
	stamp_node.add_child(mark)
	add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body != player or stamp_taken or player.crash_time > 0.0:
			return
		stamp_taken = true
		records.stamp_taken = true
		audio.play_event("stamp")
		_reward(150, "TAMPON « %s »" % Campaign.STAMPS[stage_index].to_upper())
		area.queue_free()
	)

func _build_venice01_content() -> void:
	for at: Vector2 in [
		Vector2(28, -2.5), Vector2(64, 3.2), Vector2(79, -2.8), Vector2(97, 3.3),
		Vector2(128, -2.7), Vector2(168, -2.6), Vector2(182, 2.85), Vector2(227, 2.8),
		Vector2(254, -3.25), Vector2(274, 3.2), Vector2(312, 2.8), Vector2(337, -3.2),
		Vector2(356, 3.2), Vector2(432, -3.3), Vector2(486, 3.5), Vector2(513, -3.4),
		Vector2(574, -2.8), Vector2(590, 2.7), Vector2(627, -2.6),
		Vector2(669, 3.0), Vector2(694, -3.2), Vector2(716, 3.2), Vector2(772, -2.75),
	]:
		_hazard(at.x, at.y, track.sector(at.x) == 3)
	for d: float in track.boosts:
		_boost(d)
	_boost(325.0, -3.35, 2.4)
	_build_route("Marché", 96.0, -1.0, 2.2, 10.0, Color("#d69338"), "turbo")
	_build_route("Raccourci", 615.0, 1.0, 2.2, 9.0, Color("#5ac6a0"), "launch")
	_build_route("Radeau", 325.0, -1.0, 2.1, 0.0, Color("#e0b14f"), "")
	_add_coins([
		Vector2(12, -1.4), Vector2(55, 2.0), Vector2(85, -4.2), Vector2(117, -3.6),
		Vector2(151, 1.4), Vector2(214, -1.4), Vector2(267, 2.1), Vector2(312, -3.65),
		Vector2(357, -2.1), Vector2(428, -5.5), Vector2(440, 4.5), Vector2(503, -5.4),
		Vector2(581, -1.5), Vector2(602, 4.2), Vector2(630, 3.75), Vector2(668, -1.9),
		Vector2(699, 3.7), Vector2(760, -3.2), Vector2(814, 1.3),
	])

func _build_stage_content() -> void:
	for item: Array in stage_data.get("hazards", []):
		var kind := str(item[2])
		_hazard(float(item[0]), float(item[1]), kind == "boat", kind)
	for pillars: Array in stage_data.get("pillars", []):
		var index := 0
		var d := float(pillars[0]) + 4.0
		while d < float(pillars[1]) - 3.0:
			var lane := float(pillars[2]) * (float(pillars[3]) + (1.2 if index % 2 == 0 else -1.3))
			_hazard(d, lane, false, "pillar")
			d += 9.0
			index += 1
	for d: float in track.boosts:
		_boost(d)
	for launch: Array in stage_data.get("launch", []):
		_boost(float(launch[0]), float(launch[1]), float(launch[2]))
	if stage_data.has("fountain"):
		var f: Array = stage_data["fountain"]
		var basin := StaticBody3D.new()
		basin.position = track.point(float(f[0]), float(f[1]))
		var round := CylinderShape3D.new()
		round.radius = 1.25
		round.height = 2.0
		var cs := CollisionShape3D.new()
		cs.shape = round
		cs.position.y = 1.0
		basin.add_child(cs)
		basin.add_to_group("hazards")
		add_child(basin)
	for pad: Array in stage_data.get("launch_turbo", []):
		_turbo_pad(float(pad[0]), float(pad[1]), float(pad[2]))
	for route: Array in stage_data.get("routes", []):
		_build_route(str(route[0]), float(route[1]), float(route[2]), float(route[3]), float(route[4]), route[5], str(route[6]))
	var lines: Array[Vector2] = []
	for line: Array in stage_data.get("coins", []):
		lines.append(Vector2(float(line[0]), float(line[1])))
	_add_coins(lines)

func _finish_setup() -> void:
	harbor.skill.connect(_reward)
	camera = CameraScene.instantiate() as ChaseCamera
	camera.target = player
	camera.track = track
	add_child(camera)
	hud = HUD.new()
	add_child(hud)
	audio = RideAudio.new()
	add_child(audio)
	hud.mute_requested.connect(func() -> void: set_menu_preferences(Engine.max_fps == 30, not audio.muted, true))
	hud.replay_requested.connect(_replay)
	hud.menu_requested.connect(func() -> void: menu_requested.emit())
	hud.next_requested.connect(func() -> void: next_requested.emit())
	hud.next_button.visible = stage_index < Campaign.COUNT - 1 and not next_requested.get_connections().is_empty()
	hud.menu_button.visible = not menu_requested.get_connections().is_empty()
	hud.challenge_label.text = records.challenge()
	if DisplayServer.get_name() != "headless":
		settings.load(DISPLAY_SETTINGS)
	set_menu_preferences(bool(settings.get_value("display", "low_quality", false)),
		bool(settings.get_value("audio", "muted", false)))
	hud.quality_requested.connect(func(low: bool) -> void: set_menu_preferences(low, audio.muted, true))
	player.launched.connect(func() -> void:
		audio.play_event("boost")
		hud.flash("TURBO !" if player.boost_time > 0.0 else "SAUT !")
	)
	var fx := RideFX.new()
	fx.rider = player
	add_child(fx)
	player.crashed.connect(_on_crashed)
	player.landed.connect(func() -> void:
		if not harbor.landed():
			_reward(100,"SAUT RÉUSSI")
		audio.play_event("land")
	)
	player.recovered.connect(_on_recovered)
	player.finished.connect(_on_finished)
	if stage_index > 0:
		harbor.cue.connect(_on_cue)
		harbor.start_ambience(audio.clips)
	if moments != null:
		moments.cue.connect(_on_cue)
		moments.bell.stream = audio.clips.get("bell")
	audio.set_ambience(stage_index)
	hud.challenge_label.text = ""
	if waiting_for_start:
		player.set_physics_process(false)
		camera.set_physics_process(false)
		hud.hide()
		audio.set_driving(false)

func start_race() -> void:
	waiting_for_start = false
	player.controls.reset()
	player.snap_interpolation()
	player.set_physics_process(true)
	camera.set_physics_process(true)
	hud.show()
	audio.set_driving(true)
	if moments != null:
		moments.race_started()
	if training:
		hud.show_challenge("Entraînement · " + str(Campaign.PASSAGES[stage_index][0]), 2.5)

func challenge_text() -> String:
	return records.challenge()

func _on_cue(key: String) -> void:
	match key:
		"wake_in":
			hud.flash("SILLAGE…")
			audio.play_event("wake")
		"wake_gain":
			audio.play_event("boost")
			hud.show_challenge("Sillage : turbo %d/%d" % [harbor.wake_gains, harbor.WAKE_MAX], 1.4)
		"regatta_won":
			audio.play_event("port_bell")
		"cart":
			audio.duck(0.6)
		"snow":
			audio.play_event("snow")
		"bell":
			pass

func set_menu_preferences(low: bool, muted: bool, persist := false) -> void:
	_apply_quality(low)
	hud.set_low_quality(low)
	audio.set_muted(muted)
	hud.set_muted(muted)
	if persist and DisplayServer.get_name() != "headless":
		settings.set_value("display", "low_quality", low)
		settings.set_value("audio", "muted", muted)
		settings.save(DISPLAY_SETTINGS)

func _replay() -> void:
	if restart_requested:
		return
	restart_requested = true
	if replay_requested.get_connections().is_empty():
		get_tree().reload_current_scene()
	else:
		replay_requested.emit()


func _physics_process(delta: float) -> void:
	if waiting_for_start or not is_instance_valid(player):
		return
	if not player.ended:
		elapsed += delta
	var distance: float = track.distance_at(player.position.z)
	_record_attempt(distance)
	harbor.update(delta, elapsed, distance)
	if moments != null:
		moments.update(delta, elapsed, distance)
	elif waiting_for_start == false and stage_index > 0:
		audio.set_gallery(harbor.in_gallery(distance))
	if player.water_mode and not was_water and player.crash_time <= 0.0:
		audio.play_event("splash")
	was_water = player.water_mode
	if training and not training_done and distance >= training_to:
		training_done = true
		player.ended = true
		player.velocity = Vector3.ZERO
		var best := Records.save_training(stage_index, elapsed)
		training_finished.emit(elapsed, best)
		hud.show_training(elapsed, best, str(Campaign.PASSAGES[stage_index][0]))
	combo_time = maxf(0.0,combo_time-delta)
	if combo_time<=0.0: combo=1
	for i: int in range(moving_hazards.size()):
		var hazard := moving_hazards[i]
		var origin := hazard_positions[i]
		if absf(player.position.z - origin.z) > 110.0:
			continue
		var phase := sin(elapsed * 1.85 + float(i) * 1.6)
		hazard.position.x = origin.x + phase * 1.02
		hazard.rotation.y = phase * 0.09
		_near_check(i, hazard.position, origin.z)
	hud_clock -= delta
	if hud_clock <= 0.0:
		hud_clock = 0.10
		var part := track.sector(distance)
		hud.update_status(elapsed, player.speed, clampf(distance / track.length, 0.0, 1.0), retries)
		hud.set_sector(track.label_at(distance))
		hud.set_coins(coins)
		hud.set_action(score, combo, player.speed, player.boost_time > 0.0, player.crash_time > 0.0)
	audio.update_ride(player.speed, track.sector(distance), player.is_on_floor(), player.boost_time > 0.0, player.ended or player.crash_time > 0.0)

## A close pass is armed while level with the obstacle and only paid once the rider is clearly
## past it with no crash or recovery in between. One reward per obstacle per run.
func _near_check(key: int, at: Vector3, z: float) -> void:
	if near_misses.has(key) or player.ended:
		return
	var along := player.position.z - z
	var side := absf(player.position.x - at.x)
	if player.crash_time <= 0.0 and absf(along) < 1.2 and side > NEAR_MIN and side < NEAR_MAX and not near_pending.has(key):
		near_pending[key] = crash_serial
	if near_pending.has(key) and along < -3.0:
		var clean: bool = near_pending[key] == crash_serial and player.crash_time <= 0.0
		near_pending.erase(key)
		near_misses[key] = true
		if clean:
			combo_time = maxf(combo_time, 1.0)
			_reward(50, "ÉVITEMENT DE PRÉCISION")

func _unhandled_key_input(event: InputEvent) -> void:
	if not waiting_for_start and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		_replay()

func _on_crashed() -> void:
	crash_serial += 1
	harbor.recovered()
	combo=1
	combo_time=0.0
	audio.play_event("hit")
	hud.flash("CHOC !")
	if DisplayServer.get_name()!="headless": Input.vibrate_handheld(100)

func _on_recovered() -> void:
	crash_serial += 1
	harbor.recovered()
	retries += 1
	combo=1
	combo_time=0.0
	hud.flash("Reprise !")
func _on_finished() -> void:
	if training:
		return
	audio.play_event("finale" if stage_index == Campaign.COUNT - 1 else "finish")
	records.last_path = ", ".join(paths.keys()) if not paths.is_empty() else "Voie principale"
	_record_attempt(track.length, true)
	var flag: bool = harbor.rival_beaten
	match stage_index:
		1: flag = harbor.gallery_clean
		3: flag = harbor.goal_total() > 0 and harbor.gates_passed >= harbor.goal_total()
		4: flag = harbor.final_ring and combo_time > 0.0
	var outcome := records.finish(elapsed, retries, coins, flag,
		harbor.passed_rings, harbor.final_ring, recorded, splits)
	outcome["stage"] = stage_index
	hud.split_names = split_names
	hud.show_finish(elapsed, retries, coins, score, outcome, splits)
	finished_stage.emit(stage_index, outcome)
	if is_instance_valid(ghost_mesh):
		ghost_mesh.hide()

func apply_race_style() -> void:
	player.tube_material.albedo_color = Records.COLORS[records.equipped]

func _record_attempt(distance: float, finishing := false) -> void:
	if player.ended and not finishing:
		return
	if recorded.size() < Records.MAX_SAMPLES and elapsed + 0.001 >= float(recorded.size()) * Records.STEP:
		recorded.append(player.position)
	while splits.size() < split_boundaries.size() and distance >= split_boundaries[splits.size()]:
		splits.append(elapsed - last_split)
		last_split = elapsed
		var index := splits.size() - 1
		if not training and records.best_splits.size() == split_boundaries.size() and index < split_boundaries.size() - 1:
			var ahead := 0.0
			for k: int in range(index + 1):
				ahead += splits[k] - records.best_splits[k]
			hud.show_split(split_names[index], ahead)
	if not is_instance_valid(ghost_mesh):
		return
	var frame := elapsed / Records.STEP
	var index := floori(frame)
	if not records.show_ghost or index + 1 >= records.ghost.size():
		ghost_mesh.hide()
		return
	ghost_mesh.position = records.ghost[index].lerp(records.ghost[index + 1], frame - index)
	var separation := ghost_mesh.position.distance_squared_to(player.position)
	ghost_mesh.visible = separation > 1.3 and separation < 8100.0

func _create_ghost() -> void:
	if records.ghost.size() < 2:
		return
	var ring := TorusMesh.new()
	ring.inner_radius = 0.35
	ring.outer_radius = 0.74
	ring.rings = 24
	ring.ring_segments = 8
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.48, 0.91, 1.0, 0.44)
	ghost_mesh = MeshInstance3D.new()
	ghost_mesh.mesh = ring
	ghost_mesh.material_override = material
	ghost_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost_mesh.hide()
	add_child(ghost_mesh)

func _environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var atmosphere := ProceduralSkyMaterial.new()
	var light: Dictionary = stage_data.get("light", {})
	atmosphere.sky_top_color = light.get("top", Color("#558dbd"))
	atmosphere.sky_horizon_color = light.get("horizon", Color("#d9e5eb"))
	atmosphere.ground_bottom_color = Color("#a1b4c4")
	atmosphere.ground_horizon_color = atmosphere.sky_horizon_color
	sky.sky_material = atmosphere
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = light.get("ambient", Color("#d9e8ff"))
	env.ambient_light_energy = 0.40
	env.fog_enabled = true
	env.fog_light_color = light.get("fog", Color("#c4def1"))
	env.fog_density = 0.0032
	world.environment = env
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = light.get("sun", Vector3(-39,-57,0))
	sun.light_energy = light.get("energy", 0.72)
	sun.light_color = light.get("color", Color("#fff0d9"))
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 62.0
	sun.shadow_blur = 1.6
	sun.shadow_bias = 0.075
	sun.shadow_normal_bias = 1.25
	sun.directional_shadow_blend_splits = true
	add_child(sun)

## Forces every material, particle process shader and shadow variant of this level to be
## drawn once (behind an opaque overlay) so the GLES3 driver compiles them before the ride.
## Without it each first appearance compiles mid-race: measured 330–540 ms freezes.
var _prewarm_state: Array = []
func prewarm_begin() -> void:
	_prewarm_state.clear()
	# HUD glyphs are rasterised on first display: draw every digit once behind the veil too.
	if is_instance_valid(hud):
		hud.show()
		hud.update_status(123.4, 98.7, 0.5, 6)
		hud.set_action(5678, 3, 40.0, true, false)
		hud.set_coins(90)
		hud.flash("TURBO ! SAUT RÉUSSI +0123456789 x2 É À")
	for node: Node in find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		_prewarm_state.append([geo, geo.extra_cull_margin, geo.visible])
		geo.extra_cull_margin = 16384.0
		geo.visible = true
		if geo is GPUParticles3D:
			(geo as GPUParticles3D).emitting = true

func prewarm_end() -> void:
	for entry: Array in _prewarm_state:
		var geo := entry[0] as GeometryInstance3D
		if not is_instance_valid(geo):
			continue
		geo.extra_cull_margin = entry[1]
		geo.visible = entry[2]
		if geo is GPUParticles3D:
			(geo as GPUParticles3D).emitting = false
	_prewarm_state.clear()
	if is_instance_valid(hud) and waiting_for_start:
		hud.hide()
		hud.flash_time = 4.0
		hud.banner.text = "Glisse pour diriger"

func _apply_quality(low: bool) -> void:
	Engine.max_fps = 30 if low else 60
	sun.directional_shadow_max_distance = 28.0 if low else 50.0
	sun.shadow_enabled = not low
	camera.far = 112.0 if low else 144.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if low else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	for lamp: Node in get_tree().get_nodes_in_group("stage_lamps") if is_inside_tree() else []:
		(lamp as Light3D).visible = not low

func _mat(c: Color) -> StandardMaterial3D:
	if not materials.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		materials[c] = m
	return materials[c] as StandardMaterial3D

func _track() -> void:
	# Adjacent physics and render chunks reuse the same samples, including the two canal lips.
	var vertices := PackedVector3Array()
	var st := SurfaceTool.new()
	var current: int = -1
	var row := _track_row(-8)
	for i: int in range(-8, track.mesh_end):
		var next_row := _track_row(i + 1)
		if i >= track.gap_start and i < track.gap_end:
			row = next_row
			continue
		var section := track.sector(float(i))
		if section != current or (i > 0 and i % 42 == 0) or i == track.gap_end:
			if current != -1:
				_finish_strip(st, current)
				_track_collision(vertices)
				vertices.clear()
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			current = section
		for j: int in range(12):
			var left := float(j) / 6.0 - 1.0
			var right := float(j + 1) / 6.0 - 1.0
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0),
					Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var position := row[j + corner.x] if corner.y == 0 else next_row[j + corner.x]
				st.set_smooth_group(0)
				st.set_uv(Vector2(left if corner.x == 0 else right, float(i + corner.y)))
				st.add_vertex(position)
				vertices.append(position)
		row = next_row
	_finish_strip(st, current)
	_track_collision(vertices)

func _track_row(distance: int) -> PackedVector3Array:
	var row := PackedVector3Array()
	var d := float(distance)
	var span := track.width_at(d)
	for col: int in range(13):
		row.append(track.point(d, (float(col) / 6.0 - 1.0) * span))
	return row

func _track_collision(vertices: PackedVector3Array) -> void:
	var body := StaticBody3D.new()
	body.name = "ContinuousTrackCollider_%d" % int(-vertices[0].z)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(vertices)
	shape.backface_collision = true
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)

func _finish_strip(st: SurfaceTool, section: int) -> void:
	st.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	var palette: Array[Color] = [Color("#a09785"), Color("#b7cbd9"), Color("#969c9c"), Color("#2299b9"), Color("#b9cbd7"), Color("#6ea8ce")]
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

func _batch_box(size: Vector3, at: Vector3, color: Color) -> void:
	var key := str(size) + str(color) + str(floori(-at.z / 40.0))
	if not batches.has(key):
		batches[key] = {"size": size, "color": color, "positions": []}
	batches[key]["positions"].append(at)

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

func _hazard(d: float, side: float, boat: bool, kind := "") -> void:
	var point := track.point(d, side)
	var body: StaticBody3D
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	if boat:
		var vessel := AnimatableBody3D.new()
		vessel.sync_to_physics = false
		vessel.position = point + Vector3.UP * 0.09
		var model := Gondola.instantiate() as Node3D
		vessel.add_child(model)
		shape.size = Vector3(1.16, 0.46, 3.1)
		collider.position.y = 0.14
		moving_hazards.append(vessel)
		hazard_positions.append(vessel.position)
		body = vessel
	else:
		body = StaticBody3D.new()
		body.position = point
		var style := floori(d) % 4
		if kind == "crate":
			style = 1 + 2 * (floori(d) % 2)
		elif kind == "barrier":
			style = 2 * (floori(d) % 2)
		shape.size = Vector3(1.42, 0.76, 0.69)
		collider.position.y = 0.38
		if kind == "pillar":
			shape.size = Vector3(0.62, 4.2, 0.62)
			collider.position.y = 2.1
			hazard_art.box("stone", Color("#bfb19a"), Vector3(0, 2.1, 0), Vector3(0.62, 4.2, 0.62))
			hazard_art.box("stone", Color("#d9cdb6"), Vector3(0, 0.12, 0), Vector3(0.86, 0.24, 0.86))
			hazard_art.box("stone", Color("#d9cdb6"), Vector3(0, 4.1, 0), Vector3(0.86, 0.24, 0.86))
		elif style == 0 or style == 2:
			_barrier(style == 2)
		else:
			_crate(style == 3)
		hazard_art.flush(body, streetscape.masonry, "StreetHazard")
	collider.shape = shape
	body.add_child(collider)
	body.add_to_group("hazards")
	add_child(body)

func _barrier(iron: bool) -> void:
	var frame := Color("#3e4e54") if iron else Color("#624538")
	var kind := "iron" if iron else "wood"
	for x: float in [-0.57, 0.57]:
		hazard_art.box(kind, frame, Vector3(x, 0.09, 0), Vector3(0.26, 0.18, 0.69))
		hazard_art.box(kind, frame, Vector3(x, 0.37, 0), Vector3(0.13, 0.74, 0.13))
	hazard_art.box("wood", Color("#a64338"), Vector3(0, 0.57, 0), Vector3(1.42, 0.34, 0.16))
	for x: float in [-0.46, 0.0, 0.46]:
		hazard_art.beam("wood", Color("#e5c8a0"), Vector3(x - 0.04, 0.71, 0.085), Vector3(x + 0.04, 0.43, 0.085), 0.13, 0.022)
	hazard_art.box(kind, frame, Vector3(0, 0.25, 0), Vector3(1.27, 0.08, 0.13))

func _crate(canvas: bool) -> void:
	var wood := Color("#925e3c")
	var band := Color("#d0a275")
	hazard_art.box("wood", wood, Vector3(0, 0.35, 0), Vector3(1.40, 0.70, 0.67))
	for x: float in [-0.58, 0.58]:
		hazard_art.box("wood", band, Vector3(x, 0.35, 0.34), Vector3(0.13, 0.70, 0.034))
	for y: float in [0.12, 0.64]:
		hazard_art.box("wood", band, Vector3(0, y, 0.34), Vector3(1.40, 0.12, 0.034))
	hazard_art.beam("wood", band, Vector3(-0.55, 0.15, 0.36), Vector3(0.55, 0.59, 0.36), 0.10, 0.045)
	hazard_art.box("plaster", Color("#a44937") if canvas else Color("#d0aa65"),
		Vector3(0, 0.725, 0), Vector3(1.42, 0.055, 0.69))

## Turbo without a jump, for lanes with a roof or pillars (the Rialto gallery).
func _turbo_pad(d: float, lane: float, width: float) -> void:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = track.point(d, lane) + Vector3.UP * 1.0
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 2.4, 1.6)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	area.add_child(cs)
	add_child(area)
	for offset: float in [-0.3, 0.0, 0.3]:
		var at := track.point(d, lane + offset * width) + Vector3.UP * 0.06
		for arrow_side: float in [-1.0, 1.0]:
			hazard_art.frame = Transform3D(Basis(Vector3.UP, -arrow_side * 0.5), at + Vector3(arrow_side * 0.3, 0, 0))
			hazard_art.box("light", Color("#8df0dc"), Vector3.ZERO, Vector3(0.8, 0.05, 0.22))
	hazard_art.frame = Transform3D.IDENTITY
	hazard_art.flush(self, streetscape.masonry, "TurboPad")
	area.body_entered.connect(func(body: Node3D) -> void:
		if body == player and player.crash_time <= 0.0:
			player.award_turbo()
			audio.play_event("boost")
			hud.flash("TURBO !")
	)

func _boost(d: float, lane: float = 0.0, lane_width: float = 0.0) -> void:
	var width := lane_width if lane_width > 0.0 else track.width_at(d) * 2.0
	var p := track.point(d, lane)
	var floating := track.is_water(d)
	if floating:
		for plank: int in range(-4, 5):
			_batch_box(Vector3(width - 0.15, 0.12, 0.16), p + Vector3(0, 0.01, plank * 0.175), Color("#795c41"))
		for offset: float in [-width * 0.47, width * 0.47]:
			_batch_box(Vector3(0.25, 0.15, 1.59), p + Vector3(offset, 0.05, 0), Color("#324d55"))
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	add_child(area)
	area.position = p+Vector3.UP*1.3
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 4.0, 1.6)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	area.add_child(cs)
	for offset: float in [-0.28, 0.0, 0.28]:
		var at := track.point(d, lane + offset * width) + Vector3.UP * (0.16 if floating else 0.08)
		for arrow_side: float in [-1.0, 1.0]:
			var basis := Basis(Vector3.UP, -arrow_side * 0.50)
			hazard_art.frame = Transform3D(basis, at + Vector3(arrow_side * 0.34, 0, 0))
			hazard_art.box("light", Color("#e6a834"), Vector3.ZERO, Vector3(0.96, 0.055, 0.25))
	hazard_art.frame = Transform3D.IDENTITY
	hazard_art.flush(self, streetscape.masonry, "BoostChevron")
	area.body_entered.connect(func(body: Node3D) -> void:
		if body == player:
			player.launch()
	)

func _add_coins(lines: Array[Vector2]) -> void:
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.24
	coin_mesh.bottom_radius = 0.24
	coin_mesh.height = 0.085
	coin_mesh.radial_segments = 16
	var gold := ShaderMaterial.new()
	gold.shader = preload("res://assets/materials/coin.gdshader")
	coin_mesh.material = gold
	var sphere := SphereShape3D.new()
	sphere.radius = 0.55
	for line: Vector2 in lines:
		var group := MultiMeshInstance3D.new()
		var graphics := MultiMesh.new()
		graphics.transform_format = MultiMesh.TRANSFORM_3D
		graphics.mesh = coin_mesh
		graphics.instance_count = 6
		group.multimesh = graphics
		group.position = track.point(line.x + 4.4, line.y)
		group.visibility_range_end = 55.0
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.custom_aabb = AABB(Vector3(-4.0, -1.5, -8.0), Vector3(8.0, 4.0, 16.0))
		add_child(group)
		for j: int in range(6):
			var d := line.x + float(j) * 1.75
			var pickup := Area3D.new()
			pickup.collision_layer = 0
			pickup.collision_mask = 2
			pickup.position = track.point(d, line.y + sin(float(j) * 0.55) * 0.34) + Vector3.UP * 0.65
			var shape := CollisionShape3D.new()
			shape.shape = sphere
			pickup.add_child(shape)
			graphics.set_instance_transform(j, Transform3D(Basis.IDENTITY, pickup.position - group.position))
			add_child(pickup)
			pickups.append(pickup)
			pickup.body_entered.connect(_collect.bind(pickup, graphics, j))

func _build_route(label: String, d: float, side: float, divide: float, length: float, paint: Color, reward := "") -> void:
	# The divider physically splits a wider street; the central lane stays open.
	var notch := track.width_at(d) - divide
	var lane := side * (divide + notch * 0.52)
	for index: int in range(ceili(length)):
		var along := d - length * 0.5 + float(index)
		var curb := track.point(along, side * divide)
		var body := StaticBody3D.new()
		body.position = curb + Vector3.UP * 0.26
		body.rotation.y = atan2(-track.tangent_at(along).x, -track.tangent_at(along).z)
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.30, 0.52, 1.55)
		var hit := CollisionShape3D.new()
		hit.shape = shape
		body.add_child(hit)
		add_child(body)
		hazard_art.frame = body.transform
		hazard_art.box("stone", paint.darkened(0.35), Vector3.ZERO, shape.size)
		hazard_art.box("light", paint, Vector3.UP * 0.25, Vector3(0.36, 0.10, 1.57))
	var approach := d - length * 0.5 - 6.0
	for index: int in range(3):
		var at := approach - float(index) * 1.8
		var marking := track.point(at, lane - side * float(index) * 0.34)
		for wing: float in [-1.0, 1.0]:
			hazard_art.frame = Transform3D(Basis(Vector3.UP, -wing * 0.44),
				marking + Vector3(wing * 0.24, 0.04, 0.0))
			hazard_art.box("light", paint, Vector3.ZERO, Vector3(0.62, 0.025, 0.14))
	hazard_art.frame = Transform3D.IDENTITY
	hazard_art.flush(self, streetscape.masonry, "RouteDivider")
	var gate := Area3D.new()
	gate.position = track.point(d, lane) + Vector3.UP * 1.25
	gate.collision_layer = 0
	gate.collision_mask = 2
	var box := BoxShape3D.new()
	box.size = Vector3(notch * 0.79, 3.3, 1.55)
	var shape := CollisionShape3D.new()
	shape.shape = box
	gate.add_child(shape)
	add_child(gate)
	var board := Label3D.new()
	board.text = "★ " + label
	board.font_size = 45
	board.pixel_size = 0.011
	board.modulate = paint.lightened(0.3)
	board.outline_size = 10
	board.position.y = 1.75
	board.no_depth_test = false
	board.visibility_range_end = 48.0
	gate.add_child(board)
	gate.body_entered.connect(func(body: Node3D) -> void:
		if waiting_for_start or body != player or player.ended or player.crash_time > 0.0 or paths.has(label):
			return
		paths[label] = true
		_reward(150, label.to_upper())
		if reward == "launch":
			player.launch()
		elif reward == "turbo":
			player.award_turbo()
			audio.play_event("boost")
	)

func _collect(body: Node3D, pickup: Area3D, graphics: MultiMesh, slot: int) -> void:
	if waiting_for_start or body != player or player.ended or player.crash_time>0.0 or pickup.is_queued_for_deletion(): return
	coins += 1
	audio.play_event("coin")
	_reward(10,"+1 PIÈCE")
	graphics.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	pickup.queue_free()

func _reward(points: int, title: String) -> void:
	combo=mini(3,combo+1) if combo_time>0.0 else 1
	combo_time=4.0
	score+=points*combo
	hud.flash("%s  +%d  x%d"%[title,points*combo,combo])
