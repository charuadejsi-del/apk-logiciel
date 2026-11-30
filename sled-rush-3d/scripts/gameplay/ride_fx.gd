extends Node3D
const Sled = preload("res://scripts/gameplay/sled_controller.gd")
var rider: Sled
var particles: GPUParticles3D
var material: ParticleProcessMaterial
var wake: GPUParticles3D
func _ready() -> void:
	if DisplayServer.get_name()=="headless": return
	particles=GPUParticles3D.new()
	particles.amount=38
	particles.lifetime=0.45
	particles.local_coords=false
	material=ParticleProcessMaterial.new()
	material.direction=Vector3(0,0.4,1)
	material.spread=28.0
	material.initial_velocity_min=3.0
	material.initial_velocity_max=8.0
	material.gravity=Vector3(0,-8,0)
	material.scale_min=0.25
	material.scale_max=0.8
	material.color=Color("#e5f5ff")
	particles.process_material=material
	var mesh:=SphereMesh.new()
	mesh.radius=0.10
	mesh.height=0.2
	mesh.radial_segments=6
	mesh.rings=3
	var white:=StandardMaterial3D.new()
	white.albedo_color=Color.WHITE
	white.vertex_color_use_as_albedo=true
	mesh.material=white
	particles.draw_pass_1=mesh
	add_child(particles)
	wake = GPUParticles3D.new()
	wake.amount = 18
	wake.lifetime = 0.46
	wake.local_coords = false
	wake.emitting = false
	var spray := ParticleProcessMaterial.new()
	spray.direction = Vector3(0, 0, 1)
	spray.spread = 38.0
	spray.gravity = Vector3.ZERO
	spray.initial_velocity_min = 0.85
	spray.initial_velocity_max = 1.8
	spray.scale_min = 0.48
	spray.scale_max = 1.22
	spray.color = Color("#90cdd0")
	wake.process_material = spray
	var ripple := SphereMesh.new()
	ripple.radius = 0.34
	ripple.height = 0.034
	ripple.radial_segments = 8
	ripple.rings = 3
	ripple.material = white
	wake.draw_pass_1 = ripple
	wake.position.y = -0.23
	add_child(wake)
func _process(_delta: float) -> void:
	if particles==null or not is_instance_valid(rider): return
	global_position=rider.global_position+Vector3(0,-0.35,0.65)
	rotation.y=rider.visual.rotation.y
	particles.emitting=rider.is_on_floor() and not rider.ended and rider.crash_time<=0.0
	var d := rider.track.distance_at(rider.global_position.z)
	var sector := rider.track.surface(d)
	var palette: Array[Color] = [Color("#a5a096"), Color("#e4edf6"), Color("#a6b4bf"),
		Color("#83d4d8"), Color("#e4edf6"), Color("#8fc3e7")]
	# Material writes are only issued on change: they are not free on mobile GLES3.
	if material.color != palette[sector]:
		material.color = palette[sector]
	var spread := 43.0 if rider.water_mode else 24.0
	if material.spread != spread:
		material.spread = spread
	wake.emitting = particles.emitting and rider.water_mode
	var burst := 12.0 if rider.boost_time > 0.0 else 8.0
	if material.initial_velocity_max != burst:
		material.initial_velocity_max = burst
