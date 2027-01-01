extends CharacterBody3D
class_name Zombie
## AI zombie: hears gunshots, sees the player, shambles/runs toward them,
## swipes in melee, reacts to hits with stagger + blood, and collapses into a
## physical ragdoll corpse when killed. Head and body have separate hit zones.

signal killed(zombie: Zombie, hit_zone: String, hit_position: Vector3)
signal hit(zombie: Zombie, headshot: bool)

enum State { WANDER, CHASE, WINDUP, RECOVER }

@export_group("Stats")
@export var zombie_type: String = "shambler"
@export var max_health: float = 100.0
@export var walk_speed: float = 1.15
@export var chase_speed: float = 2.5
@export var attack_damage: float = 11.0
@export var attack_range: float = 1.45
@export var attack_cooldown: float = 1.35
@export var sight_range: float = 34.0
@export var hearing_range: float = 26.0
@export var knockback_resistance: float = 0.35

@export_group("Appearance")
@export var skin_color: Color = Color(0.42, 0.48, 0.36)
@export var clothes_color: Color = Color(0.21, 0.23, 0.22)

@onready var visual: Node3D = $Visual
@onready var torso_pivot: Node3D = $Visual/Hips/TorsoPivot
@onready var head_pivot: Node3D = $Visual/Hips/TorsoPivot/HeadPivot
@onready var arm_l: Node3D = $Visual/Hips/TorsoPivot/ArmL
@onready var arm_r: Node3D = $Visual/Hips/TorsoPivot/ArmR
@onready var forearm_l: Node3D = $Visual/Hips/TorsoPivot/ArmL/ForearmL
@onready var forearm_r: Node3D = $Visual/Hips/TorsoPivot/ArmR/ForearmR
@onready var leg_l: Node3D = $Visual/Hips/LegL
@onready var leg_r: Node3D = $Visual/Hips/LegR
@onready var knee_l: Node3D = $Visual/Hips/LegL/KneeL
@onready var knee_r: Node3D = $Visual/Hips/LegR/KneeR
@onready var head_hitbox: Area3D = $Visual/Hips/TorsoPivot/HeadPivot/HeadHitbox
@onready var sight_ray: RayCast3D = $SightRay
@onready var left_whisker: RayCast3D = $LeftWhisker
@onready var right_whisker: RayCast3D = $RightWhisker
@onready var growl_player: AudioStreamPlayer3D = $GrowlPlayer
@onready var attack_player: AudioStreamPlayer3D = $AttackPlayer

var health: float
var is_dead: bool = false
var state: State = State.WANDER

var _target: Node3D
var _alert_memory: float = 0.0
var _noise_target: Vector3 = Vector3.INF
var _last_seen_pos: Vector3 = Vector3.INF
var _wander_dir: Vector3 = Vector3.FORWARD
var _wander_timer: float = 0.0
var _attack_timer: float = 0.0
var _windup_left: float = 0.0
var _recover_left: float = 0.0
var _stagger_timer: float = 0.0
var _stagger_dir: float = 0.0
var _phase: float = 0.0
var _growl_timer: float = 0.0
var _skin_material: StandardMaterial3D
var _clothes_material: StandardMaterial3D
var _facing: float = 0.0


func _ready():
	add_to_group("zombie")
	health = max_health
	set_meta("hit_zone", "body")
	head_hitbox.set_meta("zombie", self)
	head_hitbox.set_meta("hit_zone", "head")

	_skin_material = StandardMaterial3D.new()
	_skin_material.albedo_color = skin_color
	_skin_material.roughness = 0.88
	_clothes_material = StandardMaterial3D.new()
	_clothes_material.albedo_color = clothes_color
	_clothes_material.roughness = 0.95
	for mesh in find_children("*", "MeshInstance3D", true, false):
		if mesh.is_in_group("zombie_skin"):
			mesh.material_override = _skin_material
		elif mesh.is_in_group("zombie_clothes"):
			mesh.material_override = _clothes_material

	_phase = randf_range(0.0, TAU)
	_growl_timer = randf_range(2.0, 9.0)
	_attack_timer = randf_range(0.0, 0.6)
	_wander_dir = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
	_facing = randf_range(-PI, PI)
	visual.rotation.y = _facing


func setup(type_name: String, wave: int = 1):
	zombie_type = type_name
	var wave_scale := 1.0 + float(maxi(wave - 1, 0)) * 0.07
	match type_name:
		"runner":
			max_health = 62.0 * wave_scale
			walk_speed = 2.0
			chase_speed = 4.2 + minf(float(wave) * 0.08, 0.8)
			attack_damage = 8.0
			attack_cooldown = 1.0
			attack_range = 1.3
			skin_color = Color(0.52, 0.36, 0.34)
			clothes_color = Color(0.28, 0.16, 0.16)
			scale = Vector3(0.96, 0.96, 0.96)
		"brute":
			max_health = 320.0 * wave_scale
			walk_speed = 0.9
			chase_speed = 1.85 + minf(float(wave) * 0.04, 0.4)
			attack_damage = 24.0
			attack_cooldown = 1.8
			attack_range = 1.75
			skin_color = Color(0.36, 0.43, 0.31)
			clothes_color = Color(0.16, 0.17, 0.15)
			scale = Vector3(1.32, 1.32, 1.32)
		_:
			max_health = 105.0 * wave_scale
			walk_speed = 1.15
			chase_speed = 2.45 + minf(float(wave) * 0.05, 0.6)
			attack_damage = 11.0
			attack_cooldown = 1.35
			attack_range = 1.45
			skin_color = Color(0.42, 0.49, 0.36)
			clothes_color = Color(0.21, 0.23, 0.22)
			scale = Vector3.ONE
	health = max_health
	if _skin_material:
		_skin_material.albedo_color = skin_color
		_clothes_material.albedo_color = clothes_color


func hear_noise(pos: Vector3, radius: float):
	if is_dead:
		return
	if global_position.distance_to(pos) <= radius:
		_alert_memory = maxf(_alert_memory, 10.0)
		_noise_target = pos
		if state == State.WANDER:
			state = State.CHASE


func alert():
	if is_dead:
		return
	_alert_memory = maxf(_alert_memory, 9.0)
	if state == State.WANDER:
		state = State.CHASE


func _physics_process(delta: float):
	if is_dead:
		return

	if !is_on_floor():
		velocity.y -= 19.0 * delta
	else:
		velocity.y = -0.5

	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_stagger_timer = maxf(_stagger_timer - delta, 0.0)
	_alert_memory = maxf(_alert_memory - delta, 0.0)

	var player := get_tree().get_first_node_in_group("player") as Node3D
	var player_pos := Vector3.INF
	var dist_to_player := INF
	var sees_player := false
	if player and _is_player_alive(player):
		player_pos = player.global_position
		dist_to_player = global_position.distance_to(player_pos)
		if dist_to_player <= sight_range:
			sees_player = _has_line_of_sight(player_pos)
			if sees_player:
				_alert_memory = 9.0
				_last_seen_pos = player_pos

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed := chase_speed if _alert_memory > 0.0 else walk_speed
	var goal_dir := _steering_direction(player_pos, dist_to_player, sees_player, delta)

	if state == State.WINDUP:
		_windup_left -= delta
		horizontal = horizontal.lerp(Vector3.ZERO, minf(delta * 10.0, 1.0))
		if _windup_left <= 0.0:
			_perform_attack(player, player_pos, dist_to_player)
			state = State.RECOVER
			_recover_left = attack_cooldown
	elif state == State.RECOVER:
		_recover_left -= delta
		horizontal = horizontal.lerp(Vector3.ZERO, minf(delta * 5.0, 1.0))
		if _recover_left <= 0.0:
			state = State.CHASE if _alert_memory > 0.0 else State.WANDER
	else:
		if sees_player and dist_to_player <= attack_range and _attack_timer <= 0.0 and is_on_floor():
			state = State.WINDUP
			_windup_left = 0.30 if zombie_type != "runner" else 0.20
		else:
			var target_speed := speed if _alert_memory > 0.0 else (walk_speed * 0.55 if state == State.WANDER and _wander_timer > 0.0 else 0.0)
			horizontal = horizontal.lerp(goal_dir * target_speed, minf(delta * 5.5, 1.0))
			if state == State.WANDER:
				_wander_timer -= delta
				if _wander_timer <= 0.0:
					_wander_timer = randf_range(1.5, 4.5)
					_wander_dir = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()

	if goal_dir.length_squared() > 0.01:
		var desired_angle := atan2(-goal_dir.x, -goal_dir.z)
		_facing = lerp_angle(_facing, desired_angle, minf(delta * 7.0, 1.0))

	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()
	_animate(delta, horizontal.length())

	_growl_timer -= delta
	if _growl_timer <= 0.0:
		_growl_timer = randf_range(6.0, 15.0)
		if dist_to_player < 22.0:
			_play_voice("zombie_growl", randf_range(-5.0, -1.0))


func _is_player_alive(player: Node) -> bool:
	var combat := player.get_node_or_null("CombatSystem") as CombatSystem
	if combat:
		return !combat.is_dead
	return !player.get_meta("dead", false)


func _has_line_of_sight(player_pos: Vector3) -> bool:
	var chest := player_pos + Vector3(0.0, 1.1, 0.0)
	sight_ray.target_position = chest - global_position
	sight_ray.force_raycast_update()
	if !sight_ray.is_colliding():
		return true
	var collider := sight_ray.get_collider() as Node
	if collider and (collider == _target or collider.is_in_group("player")):
		return true
	return sight_ray.get_collision_point().distance_to(chest) < 0.9


func _steering_direction(player_pos: Vector3, dist_to_player: float, sees_player: bool, delta: float) -> Vector3:
	var desired := Vector3.ZERO
	if sees_player:
		desired = player_pos - global_position
		desired.y = 0.0
		if desired.length_squared() > 0.001:
			desired = desired.normalized()
	elif _alert_memory > 0.0:
		var goal := Vector3.INF
		if _noise_target != Vector3.INF and global_position.distance_to(_noise_target) > 1.5:
			goal = _noise_target
		elif _last_seen_pos != Vector3.INF:
			goal = _last_seen_pos
		if goal != Vector3.INF:
			desired = goal - global_position
			desired.y = 0.0
			desired = desired.normalized()
	else:
		desired = _wander_dir

	if desired.length_squared() < 0.001:
		return Vector3.ZERO

	# Whisker raycasts provide cheap local obstacle avoidance around crates/walls.
	left_whisker.target_position = desired.rotated(Vector3.UP, 0.45) * 1.5
	right_whisker.target_position = desired.rotated(Vector3.UP, -0.45) * 1.5
	left_whisker.force_raycast_update()
	right_whisker.force_raycast_update()
	var left_blocked := left_whisker.is_colliding()
	var right_blocked := right_whisker.is_colliding()
	if left_blocked and !right_blocked:
		desired = desired.rotated(Vector3.UP, -0.85)
	elif right_blocked and !left_blocked:
		desired = desired.rotated(Vector3.UP, 0.85)
	elif left_blocked and right_blocked:
		desired = desired.rotated(Vector3.UP, PI * 0.7 if sin(_phase) > 0.0 else -PI * 0.7)
	return desired.normalized()


func _perform_attack(player: Node, player_pos: Vector3, dist_to_player: float):
	attack_player.pitch_scale = randf_range(0.9, 1.15)
	var snd := SoundLib.get_sound("zombie_screech")
	if snd:
		attack_player.stream = snd
		attack_player.play()
	_attack_timer = attack_cooldown
	if !player or dist_to_player > attack_range + 0.4 or !_is_player_alive(player):
		return
	var combat := player.get_node_or_null("CombatSystem") as CombatSystem
	if combat and combat.has_method("damage"):
		var hit_point := player_pos + Vector3(0.0, 1.2, 0.0)
		combat.damage(attack_damage, multiplayer.get_unique_id(), hit_point, 0.0, "")
		SoundLib.play_2d("player_hurt", -3.0, randf_range(0.9, 1.1))
		FX.blood_spray(hit_point - (player_pos - global_position).normalized() * 0.25, (player_pos - global_position).normalized(), false, Vector3.ZERO)


func _animate(delta: float, horizontal_speed: float):
	var ratio := clampf(horizontal_speed / maxf(chase_speed, 0.1), 0.0, 1.4)
	var hunch := 0.16 if zombie_type == "runner" else (0.06 if zombie_type == "brute" else 0.12)
	_phase += delta * (4.0 + ratio * 7.5)
	var s := sin(_phase)
	var c := cos(_phase)

	visual.rotation.y = _facing
	visual.position.y = absf(s) * 0.035 * ratio

	torso_pivot.rotation.x = hunch + ratio * 0.10 + (_stagger_timer / 0.25) * 0.25
	torso_pivot.rotation.z = s * 0.09 * ratio + sin(_stagger_timer * 20.0) * _stagger_dir * 0.18 * (_stagger_timer / 0.25)

	head_pivot.rotation.z = sin(_phase * 0.7) * 0.12 + 0.08
	head_pivot.rotation.x = -hunch * 0.6 + c * 0.05 * ratio

	# Outstretched, asymmetric zombie arms; raised during attack windup.
	var arm_base := 0.95 + (0.15 if zombie_type == "runner" else 0.0)
	if state == State.WINDUP:
		arm_base = 1.65
	elif state == State.RECOVER:
		arm_base = 0.35
	arm_l.rotation.x = arm_base + s * 0.22 * ratio
	arm_r.rotation.x = arm_base - s * 0.22 * ratio
	arm_l.rotation.z = -0.18 + sin(_phase * 0.5) * 0.06
	arm_r.rotation.z = 0.18 - sin(_phase * 0.5) * 0.06
	forearm_l.rotation.x = 0.35 if state != State.RECOVER else 0.05
	forearm_r.rotation.x = 0.28 if state != State.RECOVER else 0.05

	# Lurching gait
	var leg_amp := 0.62 * ratio
	leg_l.rotation.x = s * leg_amp
	leg_r.rotation.x = -s * leg_amp
	knee_l.rotation.x = maxf(0.0, -s) * 0.75 * ratio
	knee_r.rotation.x = maxf(0.0, s) * 0.75 * ratio


func take_damage(amount: float, hit_point: Vector3, shot_dir: Vector3, hit_zone: String = "body", attacker: Node = null):
	if is_dead:
		return
	var headshot := hit_zone == "head"
	var dmg := amount
	health -= dmg
	alert()
	if attacker and attacker is Node3D:
		_last_seen_pos = attacker.global_position

	FX.blood_spray(hit_point, shot_dir, headshot)
	SoundLib.play_3d("headshot" if headshot else "flesh_hit", hit_point, 0.0, randf_range(0.92, 1.08))
	hit.emit(self, headshot)

	if health <= 0.0:
		_die(hit_point, shot_dir, hit_zone)
	else:
		var impulse := (5.5 if headshot else 3.4) * (1.0 - knockback_resistance)
		if zombie_type == "brute":
			impulse *= 0.4
		velocity += shot_dir.normalized() * impulse
		_stagger_timer = 0.25
		_stagger_dir = randf_range(-1.0, 1.0)


func _die(hit_point: Vector3, shot_dir: Vector3, hit_zone: String):
	is_dead = true
	collision_layer = 0
	collision_mask = 0
	head_hitbox.collision_layer = 0
	SoundLib.play_3d("zombie_death", global_position + Vector3(0.0, 1.4, 0.0), 2.0, randf_range(0.9, 1.1))
	FX.spawn_corpse(global_transform, shot_dir, hit_point, scale.x, skin_color, clothes_color)
	FX.floor_blood(global_position, hit_zone == "head")
	killed.emit(self, hit_zone, hit_point)
	queue_free()


func _play_voice(key: String, volume_db: float):
	var snd := SoundLib.get_sound(key)
	if snd:
		growl_player.stream = snd
		growl_player.volume_db = volume_db
		growl_player.pitch_scale = randf_range(0.88, 1.12)
		growl_player.play()
