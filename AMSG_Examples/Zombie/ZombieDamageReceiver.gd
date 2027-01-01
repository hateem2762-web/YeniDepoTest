extends Node


func damage(
	dmg: float,
	_attacker_player_peer_id: int,
	_impact_point: Vector3 = Vector3.ZERO,
	_impact_force: float = 0.0,
	_impact_bone_name: String = ""
) -> void:
	var zombie: Node = get_parent()
	if zombie == null or not zombie.has_method("take_damage"):
		return

	zombie.call("take_damage", dmg)
