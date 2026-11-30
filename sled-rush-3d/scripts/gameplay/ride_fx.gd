extends Node3D
const Sled = preload("res://scripts/gameplay/sled_controller.gd")
var rider: Sled
var particles: GPUParticles3D
var material: ParticleProcessMaterial
func _ready() -> void:
	if DisplayServer.get_name()=="headless": return
	particles=GPUParticles3D.new()
	particles.amount=52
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
	mesh.material=white
	particles.draw_pass_1=mesh
	add_child(particles)
func _process(_delta: float) -> void:
	if particles==null or not is_instance_valid(rider): return
	global_position=rider.global_position+Vector3(0,-0.35,0.65)
	rotation.y=rider.visual.rotation.y
	particles.emitting=rider.is_on_floor() and not rider.ended and rider.crash_time<=0.0
	material.color=Color("#78e1f1") if rider.water_mode else Color("#e5f5ff")
	material.initial_velocity_max=12.0 if rider.boost_time>0.0 else 8.0
