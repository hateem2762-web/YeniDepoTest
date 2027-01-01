extends CharacterBody3D

@export var max_health: float = 45.0
@export var move_speed: float = 2.0
@export var attack_range: float = 1.4
@export var attack_damage: float = 8.0
@export var attack_interval: float = 1.2

var health: float = 45.0
var target: CharacterBody3D = null
var attack_cooldown: float = 0.0
var gravity: float = 9.8


func _ready() -> void:
	health = max_health
	gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity"))


func _physics_process(delta: float) -> void:
	if health <= 0.0:
		return

	attack_cooldown = maxf(attack_cooldown - delta, 0.0)

	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		target = null
		var candidate: Node = get_tree().get_first_node_in_group("player")
		if candidate is CharacterBody3D:
			target = candidate as CharacterBody3D

	var horizontal_direction: Vector3 = Vector3.ZERO
	var horizontal_distance: float = INF

	if target != null:
		var difference: Vector3 = target.global_position - global_position
		difference.y = 0.0
		horizontal_distance = difference.length()

		if horizontal_distance > 0.001:
			horizontal_direction = difference / horizontal_distance
			look_at(
				Vector3(target.global_position.x, global_position.y, target.global_position.z),
				Vector3.UP
			)

		if horizontal_distance > attack_range:
			velocity.x = horizontal_direction.x * move_speed
			velocity.z = horizontal_direction.z * move_speed
		else:
			velocity.x = 0.0
			velocity.z = 0.0

			if absf(target.global_position.y - global_position.y) < 1.6:
				_try_attack()
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	move_and_slide()


func _try_attack() -> void:
	if target == null or attack_cooldown > 0.0:
		return

	var combat: CombatSystem = target.get_node_or_null("CombatSystem") as CombatSystem
	if combat == null or combat.attribute_map == null:
		return

	var health_attribute: GameAttribute = combat.attribute_map.attributes.get("health") as GameAttribute
	if health_attribute == null or health_attribute.current_value <= 0.0:
		return

	attack_cooldown = maxf(attack_interval, 0.01)
	combat.damage(attack_damage, 0)


func take_damage(amount: float) -> void:
	if health <= 0.0 or amount <= 0.0:
		return

	health = maxf(health - amount, 0.0)
	print("Zombi canı: ", health)

	if health <= 0.0:
		queue_free()
