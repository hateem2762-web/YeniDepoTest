extends Node
class_name PlayerSurvival
## Slow out-of-combat health regeneration for zombie survival mode.

@export var combat_system: CombatSystem
@export var regeneration_delay: float = 6.0
@export var regeneration_rate: float = 5.0

var _time_since_damage: float = 0.0


func _ready():
	if combat_system:
		combat_system.damage_taken.connect(func(_amount, _point): _time_since_damage = 0.0)


func _physics_process(delta):
	if !combat_system or combat_system.is_dead:
		return
	_time_since_damage += delta
	if _time_since_damage >= regeneration_delay:
		combat_system.heal(regeneration_rate * delta)
