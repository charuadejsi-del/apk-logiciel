extends Node3D
## Temporary physical ejection: torso and limbs linked by pin joints; tube is independent.
var torso: RigidBody3D
var tube: RigidBody3D

func setup(visual: Node3D, travel: Vector3) -> void:
	var pieces: Array[Node] = visual.get_children()
	var origin: Vector3 = visual.global_position
	tube = _body("LooseTube",origin+Vector3.DOWN*0.32,0.52,1.0)
	torso = _body("EjectedRider",origin+Vector3.UP*0.2,0.29,2.8)
	# Details follow their anatomical part instead of creating dozens of loose bodies.
	var groups: Dictionary = {"tube":tube,"torso":torso}
	for node: Node in pieces:
		var part := node as MeshInstance3D
		if part == null: continue
		var group: String = str(part.get_meta("crash_group","torso"))
		if not groups.has(group):
			var limb := _body(group,part.global_position,0.12,0.35)
			groups[group] = limb
			limb.linear_velocity = travel*0.35+Vector3.UP*4.0
			limb.angular_velocity = Vector3(2.0,1.0,-1.0)
			var joint := PinJoint3D.new()
			add_child(joint)
			joint.global_position = part.global_position.lerp(torso.global_position,0.42)
			joint.node_a = joint.get_path_to(torso)
			joint.node_b = joint.get_path_to(limb)
		_copy(part,groups[group] as RigidBody3D)
	tube.linear_velocity = travel*0.48+Vector3(2.0,1.8,0.0)
	tube.angular_velocity = Vector3(3.0,4.0,2.0)
	torso.linear_velocity = travel*0.32+Vector3(-2.4,5.0,0.0)
	torso.angular_velocity = Vector3(4.0,-1.0,3.0)

func _body(label: String, at: Vector3, radius: float, body_mass: float) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = label
	body.mass = body_mass
	body.collision_layer = 0
	body.collision_mask = 1
	body.continuous_cd = true
	body.linear_damp = 0.9
	var shape := SphereShape3D.new()
	shape.radius = radius
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	body.global_position = at
	return body

func _copy(part: MeshInstance3D, body: RigidBody3D) -> void:
	var copy := MeshInstance3D.new()
	copy.mesh = part.mesh
	copy.material_override = part.material_override
	body.add_child(copy)
	copy.global_transform = part.global_transform
