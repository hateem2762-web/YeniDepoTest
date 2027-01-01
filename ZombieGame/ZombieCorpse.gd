extends Node3D
class_name ZombieCorpse
## Physical ragdoll-style corpse assembled from independent rigid body parts.
## Bullet impulse is applied to the part closest to the impact point, so
## headshots send the head snapping back and drops the body convincingly.

const SKIN_PARTS := ["head", "forearm_l", "forearm_r"]
const LIFETIME := 22.0

var _parts: Array[RigidBody3D] = []


func setup(source_transform: Transform3D, shot_dir: Vector3, hit_point: Vector3, body_scale: float, skin_color: Color, clothes_color: Color):
	# Root carries no scale: part offsets and mesh sizes already include body_scale.
	global_transform = Transform3D(Basis(), source_transform.origin)
	var dir := shot_dir.normalized() if shot_dir.length_squared() > 0.001 else Vector3.FORWARD
	var skin_mat := _material(skin_color)
	var clothes_mat := _material(clothes_color)
	var dark_mat := _material(Color(0.12, 0.11, 0.11))

	# part name, local offset (foot-relative), size, mass, material
	var spec := [
		["head", Vector3(0.0, 1.60, 0.02), Vector3(0.27, 0.28, 0.26), 2.0, skin_mat],
		["torso", Vector3(0.0, 1.20, 0.0), Vector3(0.46, 0.58, 0.26), 9.0, clothes_mat],
		["pelvis", Vector3(0.0, 0.86, 0.0), Vector3(0.38, 0.22, 0.24), 5.0, clothes_mat],
		["upper_arm_l", Vector3(-0.33, 1.34, 0.04), Vector3(0.13, 0.38, 0.13), 2.0, clothes_mat],
		["upper_arm_r", Vector3(0.33, 1.34, 0.04), Vector3(0.13, 0.38, 0.13), 2.0, clothes_mat],
		["forearm_l", Vector3(-0.36, 0.98, 0.08), Vector3(0.11, 0.36, 0.11), 1.4, skin_mat],
		["forearm_r", Vector3(0.36, 0.98, 0.08), Vector3(0.11, 0.36, 0.11), 1.4, skin_mat],
		["thigh_l", Vector3(-0.14, 0.58, 0.0), Vector3(0.16, 0.44, 0.16), 4.5, clothes_mat],
		["thigh_r", Vector3(0.14, 0.58, 0.0), Vector3(0.16, 0.44, 0.16), 4.5, clothes_mat],
		["shin_l", Vector3(-0.14, 0.22, 0.0), Vector3(0.12, 0.40, 0.12), 2.5, dark_mat],
		["shin_r", Vector3(0.14, 0.22, 0.0), Vector3(0.12, 0.40, 0.12), 2.5, dark_mat],
	]

	var closest_name := "torso"
	var closest_dist := INF
	for entry in spec:
		var part_name: String = entry[0]
		var offset: Vector3 = entry[1]
		var size: Vector3 = entry[2]
		var mass: float = entry[3]
		var mat: StandardMaterial3D = entry[4]

		# source_transform.basis already contains the zombie's own scale & yaw.
		var world_pos: Vector3 = source_transform.origin + source_transform.basis * offset
		var d := world_pos.distance_to(hit_point)
		if d < closest_dist:
			closest_dist = d
			closest_name = part_name

		var body := RigidBody3D.new()
		body.name = "Part_" + part_name
		body.mass = mass
		body.collision_layer = 16
		body.collision_mask = 1
		body.linear_damp = 1.5
		body.angular_damp = 1.2
		body.global_position = world_pos
		body.global_rotation = source_transform.basis.get_euler()
		add_child(body)

		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size * body_scale
		mesh.mesh = box
		mesh.material_override = mat
		body.add_child(mesh)

		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size * body_scale
		shape.shape = box_shape
		body.add_child(shape)

		# General backward collapse + a bit of upward pop
		body.linear_velocity = dir * randf_range(1.2, 2.6) + Vector3(randf_range(-0.6, 0.6), randf_range(0.4, 1.6), randf_range(-0.6, 0.6))
		body.angular_velocity = Vector3(randf_range(-5.0, 5.0), randf_range(-4.0, 4.0), randf_range(-5.0, 5.0))
		_parts.append(body)

	# Extra ballistic impulse on the struck body part (headshots are dramatic)
	var hit_part := get_node_or_null("Part_" + closest_name) as RigidBody3D
	if hit_part:
		hit_part.apply_impulse(dir * (14.0 if closest_name == "head" else 8.0) + Vector3(0.0, 3.0, 0.0), hit_point - hit_part.global_position)

	await get_tree().create_timer(LIFETIME).timeout
	if !is_instance_valid(self):
		return
	var tw := create_tween()
	for p in _parts:
		if is_instance_valid(p):
			tw.tween_property(p, "scale", Vector3.ZERO, 1.5)
	await tw.finished
	if is_instance_valid(self):
		queue_free()


static func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	return m
