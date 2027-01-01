extends Node
class_name ZombieFX
## Autoload ("FX") for all zombie-combat visual effects:
## blood spray + splatter marks, bullet tracers, shell casings, impact sparks,
## ragdoll corpses and noise-based zombie alerting.

const MAX_DECALS := 90
const CORPSE_SCENE := preload("res://ZombieGame/ZombieCorpse.tscn")

var _blood_tex: ImageTexture
var _scorch_tex: ImageTexture
var _decal_queue: Array[Node3D] = []
var _droplet_mesh: SphereMesh
var _spark_mesh: SphereMesh
var _tracer_mesh: CylinderMesh
var _blood_material: StandardMaterial3D
var _scorch_material: StandardMaterial3D
var _tracer_material: StandardMaterial3D
var _casing_material: StandardMaterial3D
var _casing_mesh: CylinderMesh


func _ready():
	_blood_tex = _make_splatter_texture(false)
	_scorch_tex = _make_splatter_texture(true)

	_droplet_mesh = SphereMesh.new()
	_droplet_mesh.radius = 1.0
	_droplet_mesh.height = 2.0
	_droplet_mesh.radial_segments = 6
	_droplet_mesh.rings = 4

	_spark_mesh = SphereMesh.new()
	_spark_mesh.radius = 1.0
	_spark_mesh.height = 2.0
	_spark_mesh.radial_segments = 5
	_spark_mesh.rings = 3

	_tracer_mesh = CylinderMesh.new()
	_tracer_mesh.top_radius = 0.005
	_tracer_mesh.bottom_radius = 0.005
	_tracer_mesh.height = 1.0
	_tracer_mesh.radial_segments = 5

	_casing_mesh = CylinderMesh.new()
	_casing_mesh.top_radius = 0.005
	_casing_mesh.bottom_radius = 0.005
	_casing_mesh.height = 0.022
	_casing_mesh.radial_segments = 6

	_blood_material = StandardMaterial3D.new()
	_blood_material.texture_albedo = _blood_tex
	_blood_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blood_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blood_material.roughness = 0.25
	_blood_material.render_priority = 2

	_scorch_material = StandardMaterial3D.new()
	_scorch_material.texture_albedo = _scorch_tex
	_scorch_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_scorch_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_scorch_material.roughness = 1.0
	_scorch_material.render_priority = 2

	_tracer_material = StandardMaterial3D.new()
	_tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_material.albedo_color = Color(1.0, 0.87, 0.55)
	_tracer_material.emission_enabled = true
	_tracer_material.emission = Color(1.0, 0.72, 0.28)
	_tracer_material.emission_energy_multiplier = 2.5
	_tracer_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_casing_material = StandardMaterial3D.new()
	_casing_material.albedo_color = Color(0.72, 0.52, 0.16)
	_casing_material.metallic = 0.9
	_casing_material.roughness = 0.25


## Procedural radial splatter texture (irregular core, streaks and droplets).
static func _make_splatter_texture(scorch: bool) -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99173 if scorch else 42119
	var center := Vector2(size * 0.5, size * 0.5)
	var base_color := Color(0.05, 0.04, 0.04) if scorch else Color(0.36, 0.015, 0.015)
	# Random angular lobes make the stain edge irregular / organic.
	var lobes := []
	for i in range(14):
		lobes.append({"angle": rng.randf_range(0.0, TAU), "width": rng.randf_range(0.18, 0.55), "reach": rng.randf_range(0.24, 0.44)})
	for y in range(size):
		for x in range(size):
			var p := Vector2(x, y) - center
			var dist := p.length() / (size * 0.5)
			var ang := p.angle()
			var reach := 0.32
			for lobe in lobes:
				var da := absf(angle_difference(ang, lobe["angle"]))
				reach = maxf(reach, lobe["reach"] * exp(-da * da / (lobe["width"] * lobe["width"])))
			var alpha := clampf((reach - dist) * 12.0, 0.0, 1.0)
			if alpha > 0.0:
				var shade := rng.randf_range(0.75, 1.15)
				img.set_pixel(x, y, Color(base_color.r * shade, base_color.g * shade, base_color.b * shade, alpha * (0.88 if not scorch else 0.72)))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	# Small satellite droplets around the main stain
	for i in range(26 if not scorch else 10):
		var ang := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(0.38, 0.92) * (size * 0.5)
		var cx := int(center.x + cos(ang) * r)
		var cy := int(center.y + sin(ang) * r)
		var rad := rng.randi_range(1, 4 if not scorch else 2)
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				var px := cx + dx
				var py := cy + dy
				if px < 0 or px >= size or py < 0 or py >= size:
					continue
				if dx * dx + dy * dy <= rad * rad:
					img.set_pixel(px, py, Color(base_color.r, base_color.g, base_color.b, rng.randf_range(0.5, 0.95)))
	return ImageTexture.create_from_image(img)


static func angle_difference(a: float, b: float) -> float:
	var d := fmod(a - b + PI, TAU) - PI
	return absf(d)


## A burst of blood droplets travelling along `direction` plus a splatter mark
## on the surface the shot struck.
func blood_spray(pos: Vector3, direction: Vector3, headshot: bool = false, surface_normal: Vector3 = Vector3.ZERO):
	var dir := direction.normalized() if direction.length_squared() > 0.001 else Vector3.UP
	var count := 26 if headshot else 15
	var particles := CPUParticles3D.new()
	particles.process_material = _blood_particle_material(dir, count, 2.8 if headshot else 1.8, 6.8 if headshot else 4.8, Color(0.48, 0.015, 0.015, 1.0))
	particles.mesh = _droplet_mesh
	particles.amount = count
	particles.lifetime = 0.75
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.emitting = true
	particles.transform = Transform3D(Quaternion(Vector3.UP, dir), pos + dir * 0.03)
	get_tree().current_scene.add_child(particles)
	_cleanup_after(particles, 1.1)

	if surface_normal.length_squared() > 0.1:
		add_splatter(pos, surface_normal.normalized(), headshot)


func _blood_particle_material(dir: Vector3, _count: int, vmin: float, vmax: float, color: Color) -> ParticleProcessMaterial:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 62.0
	pm.initial_velocity_min = vmin
	pm.initial_velocity_max = vmax
	pm.gravity = Vector3(0.0, -11.0, 0.0)
	pm.damping_min = 0.2
	pm.damping_max = 1.5
	pm.scale_min = 0.018
	pm.scale_max = 0.055
	pm.color = color
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.06
	return pm


## Flat splatter quad placed slightly off a wall / floor hit point.
func add_splatter(pos: Vector3, normal: Vector3, headshot: bool = false, size_scale: float = 1.0):
	var n := normal.normalized()
	var quad := MeshInstance3D.new()
	quad.mesh = PlaneMesh.new()
	var plane := quad.mesh as PlaneMesh
	var s := (0.42 if headshot else 0.28) * size_scale
	plane.size = Vector2(s, s)
	plane.subdivision_width = 0
	plane.subdivision_depth = 0
	quad.material_override = _blood_material
	var rotation := Quaternion(Vector3.UP, n) * Quaternion(Vector3.UP, randf_range(0.0, TAU))
	quad.transform = Transform3D(rotation, pos + n * 0.014)
	get_tree().current_scene.add_child(quad)
	_track_decal(quad)



## Blood pool where a zombie collapses; raycasts down to find the floor.
func floor_blood(pos: Vector3, headshot: bool = false):
	var world := get_viewport().world_3d
	if !world:
		return
	var space := world.direct_space_state
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 0.4, 0.0), pos - Vector3(0.0, 4.0, 0.0), 1)
	var result := space.intersect_ray(query)
	if !result.is_empty():
		add_splatter(result["position"], result["normal"], headshot, 2.0)

func scorch_mark(pos: Vector3, normal: Vector3):
	var n := normal.normalized()
	var quad := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.14, 0.14)
	quad.mesh = plane
	quad.material_override = _scorch_material
	quad.transform = Transform3D(Quaternion(Vector3.UP, n), pos + n * 0.012)
	get_tree().current_scene.add_child(quad)
	_track_decal(quad)


func _track_decal(node: Node3D):
	_decal_queue.append(node)
	while _decal_queue.size() > MAX_DECALS:
		var old: Node3D = _decal_queue.pop_front()
		if is_instance_valid(old):
			old.queue_free()


## Concrete / metal sparks where a bullet hits the environment.
func impact_sparks(pos: Vector3, normal: Vector3):
	var n := normal.normalized()
	var particles := CPUParticles3D.new()
	var pm := _blood_particle_material(n, 0, 1.5, 4.5, Color(1.0, 0.78, 0.32, 1.0))
	pm.gravity = Vector3(0.0, -7.0, 0.0)
	pm.scale_min = 0.008
	pm.scale_max = 0.02
	pm.spread = 48.0
	particles.process_material = pm
	particles.mesh = _spark_mesh
	particles.amount = 9
	particles.lifetime = 0.35
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.emitting = true
	particles.transform = Transform3D(Quaternion(Vector3.UP, n), pos + n * 0.02)
	get_tree().current_scene.add_child(particles)
	_cleanup_after(particles, 0.7)
	scorch_mark(pos, n)


## Short-lived glowing bullet streak from the gun muzzle to the impact point.
func tracer(from: Vector3, to: Vector3):
	var delta := to - from
	var dist := delta.length()
	if dist < 0.05:
		return
	var line := MeshInstance3D.new()
	line.mesh = _tracer_mesh
	line.material_override = _tracer_material
	line.transform = Transform3D(Quaternion(Vector3.UP, delta / dist), (from + to) * 0.5) * Transform3D().scaled(Vector3(1.0, dist, 1.0))
	get_tree().current_scene.add_child(line)
	var tw := create_tween()
	tw.tween_property(line, "visible", false, 0.055)
	tw.tween_callback(line.queue_free)


## Ejected brass casing popping out of the weapon's ejection port.
func shell_casing(pos: Vector3, right_dir: Vector3, up_dir: Vector3):
	var casing := MeshInstance3D.new()
	casing.mesh = _casing_mesh
	casing.material_override = _casing_material
	casing.global_position = pos
	get_tree().current_scene.add_child(casing)
	var side := right_dir.normalized() * randf_range(0.25, 0.45) + up_dir.normalized() * randf_range(0.35, 0.6)
	var peak := pos + side
	var land := pos + side * 1.4 + Vector3(0.0, -0.85, 0.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(casing, "global_position", peak, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(casing, "global_position", land, 0.85).set_delay(0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(casing, "rotation", Vector3(randf_range(4.0, 12.0), randf_range(4.0, 12.0), randf_range(4.0, 12.0)), 0.9)
	tw.set_parallel(false)
	tw.tween_callback(casing.queue_free)


func spawn_corpse(source_transform: Transform3D, shot_direction: Vector3, hit_point: Vector3, zombie_scale: float = 1.0, skin_color: Color = Color(0.42, 0.5, 0.38), clothes_color: Color = Color(0.22, 0.24, 0.22)):
	var corpse = CORPSE_SCENE.instantiate()
	get_tree().current_scene.add_child(corpse)
	corpse.setup(source_transform, shot_direction, hit_point, zombie_scale, skin_color, clothes_color)


## Gunshots / sprinting draw nearby zombies toward the noise.
func alert_zombies(pos: Vector3, radius: float):
	for z in get_tree().get_nodes_in_group("zombie"):
		if is_instance_valid(z) and z.has_method("hear_noise"):
			z.hear_noise(pos, radius)


func _cleanup_after(node: Node, seconds: float):
	var timer := get_tree().create_timer(seconds)
	await timer.timeout
	if is_instance_valid(node):
		node.queue_free()
