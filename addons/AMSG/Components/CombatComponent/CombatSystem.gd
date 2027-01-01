extends Node
class_name CombatSystem

enum {NATURAL_OBJECT=0}
var team_id : int = 0

@export var attribute_map : AttributesManager

var last_attacker_id : int
var is_dead : bool = false

signal health_changed(current_health: float, maximum_health: float)
signal damage_taken(amount: float, impact_point: Vector3)
signal died


func _ready():
	call_deferred("_emit_initial_health")


func _emit_initial_health():
	if attribute_map and attribute_map.attributes.has("health"):
		var attr = attribute_map.attributes["health"]
		health_changed.emit(attr.current_value, attr.maximum_value)


@rpc("any_peer","reliable")
func damage(dmg:float,attacker_player_peer_id:int,impact_point:Vector3=Vector3.ZERO, impact_force:float=0.0, impact_bone_name:String=""):
	if is_dead or !attribute_map or !attribute_map.attributes.has("health"):
		return
	last_attacker_id = attacker_player_peer_id
	var health = attribute_map.attributes["health"]
	health.current_value = maxf(health.current_value - dmg, 0.0)
	health_changed.emit(health.current_value, health.maximum_value)
	damage_taken.emit(dmg, impact_point)
	if health.current_value <= 0.0:
		is_dead = true
		died.emit()


func heal(amount: float):
	if is_dead or !attribute_map or !attribute_map.attributes.has("health"):
		return
	var health = attribute_map.attributes["health"]
	health.current_value = minf(health.current_value + amount, health.maximum_value)
	health_changed.emit(health.current_value, health.maximum_value)
