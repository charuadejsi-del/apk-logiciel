extends Node3D
## Two authored camera shots using the actual bridge and rider meshes.
const Track = preload("res://scripts/gameplay/track_geometry.gd")
const Sled = preload("res://scripts/gameplay/sled_controller.gd")
const Gondola = preload("res://assets/models/gondola.glb")
const CUT := 1.73

var track: Track
var player: Sled
var camera: Camera3D
var boat: Node3D
var spray: GPUParticles3D

func build(geometry: Track, rider: Sled, view: Camera3D) -> void:
	track = geometry
	player = rider
	camera = view
	boat = Gondola.instantiate() as Node3D
	boat.rotation.y = -PI * 0.5
	add_child(boat)
	spray = GPUParticles3D.new()
	spray.amount = 32
	spray.lifetime = 0.34
	spray.one_shot = true
	spray.emitting = false
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.spread = 64.0
	motion.initial_velocity_min = 1.5
	motion.initial_velocity_max = 4.6
	motion.gravity = Vector3(0, -8.0, 0)
	motion.scale_min = 0.22
	motion.scale_max = 0.78
	spray.process_material = motion
	var fleck := SphereMesh.new()
	fleck.radius = 0.095
	fleck.height = 0.19
	fleck.radial_segments = 6
	fleck.rings = 3
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#b5f4ff")
	fleck.material = material
	spray.draw_pass_1 = fleck
	add_child(spray)

func pose(seconds: float) -> void:
	var water := track.point(16.5) - Vector3.UP * 3.35
	var t := smoothstep(0.0, CUT, seconds)
	boat.position = water + Vector3(15.2 - t * 10.9, 0.025 * sin(seconds * 11.0), 0.35)
	if seconds < CUT:
		camera.fov = 58.0
		camera.position = water + Vector3(20.0 - t * 9.4, 0.66 + t * 0.47, 2.8 - t * 0.82)
		camera.look_at(boat.position + Vector3(-1.25, 0.60, -0.60), Vector3.UP)
		player.position = track.point(11.0) + Vector3.UP * 0.65
		return
	var glide := smoothstep(CUT, 3.95, seconds)
	var d := lerpf(11.0, 23.0, glide)
	player.position = track.point(d) + Vector3.UP * (0.65 + sin(PI * glide) * 0.24)
	var tangent := track.tangent_at(d)
	player.visual.rotation.y = atan2(-tangent.x, -tangent.z)
	player.visual.rotation.z = -sin(PI * glide) * 0.16
	camera.fov = lerpf(65.0, 69.0, glide)
	camera.position = track.point(d - lerpf(2.3, 5.0, glide), lerpf(9.0, 4.8, glide)) + Vector3.UP * lerpf(2.2, 4.0, glide)
	camera.look_at(track.point(d + 3.25) + Vector3.UP * 1.05, Vector3.UP)
	if seconds > 2.81 and seconds < 3.02 and not spray.emitting:
		spray.position = player.position + Vector3(0.0, -0.4, 0.48)
		spray.restart()
		spray.emitting = true
