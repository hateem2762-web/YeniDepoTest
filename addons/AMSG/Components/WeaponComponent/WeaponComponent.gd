extends Node3D
class_name WeaponComponent
## Hitscan firearm (pistol / shotgun / rifle style): fire, ammo/magazine,
## reload, spread, ballistic falloff, headshot multipliers, tracers, casings,
## bullet impacts, blood and noise-based zombie alerting.
##
## Aiming down sights (ADS) is NOT handled here - PlayerController already
## switches CharacterMovementComponent.rotation_mode to Global.rotation_mode.aiming
## on the existing "aim" input, and CameraComponent zooms the FOV for that mode.

signal fired
signal dry_fire
signal reload_started
signal reloaded
## Emitted whenever the ammo counts change, so a UI label can just connect
## to this instead of polling every frame.
signal ammo_changed(current_ammo: int, reserve_ammo: int)
## Emitted when at least one pellet strikes a zombie.
signal hit_confirmed(headshot: bool, killed: bool, hit_zone: String)

@export_group("Ammo")
@export var magazine_size : int = 12
@export var starting_reserve_ammo : int = 48
@export var reload_time : float = 1.6
## true = holding "fire" keeps shooting every [member fire_rate] seconds (rifle).
## false = one shot per press; the trigger has to be released and pressed
## again for the next shot (pistol / shotgun).
@export var full_auto : bool = false
## Minimum time between shots, in seconds.
@export var fire_rate : float = 0.25

@export_group("Damage")
@export var damage : float = 24.0
## Number of rays per shot (1 for pistol/rifle, 8 for a shotgun).
@export var pellets : int = 1
## Cone half-angle in degrees for pellet spread.
@export var spread_degrees : float = 0.35
## Extra multiplier when a shot strikes a zombie's head hitbox.
@export var headshot_multiplier : float = 2.5
@export var max_range : float = 120.0
@export var damage_falloff_start : float = 22.0
@export var min_damage_ratio : float = 0.55

@export_group("Recoil / Feel")
## How hard the camera kicks (see CameraComponent.add_recoil) on every shot.
@export var recoil_per_shot : float = 0.035
@export var noise_radius : float = 26.0
@export var eject_casings : bool = true
@export var weapon_display_name : String = "M9 PISTOL"

@export_group("Sound")
@export var sound_shot : String = "pistol"
@export var sound_dry : String = "dry_fire"
@export var sound_reload : String = "reload"

@export_group("References")
## RayCast3D whose transform defines the aim direction (its -Z axis).
## If left empty, looks for SpringArm3D/Camera/WeaponRayCast on the player.
@export var aim_raycast : RayCast3D
@export var muzzle : Node3D
@export var muzzle_flash : Node3D
@export var audio_player : AudioStreamPlayer3D
@export var fire_sound : AudioStream
@export var dry_fire_sound : AudioStream
@export var reload_sound : AudioStream

var current_ammo : int
var current_reserve_ammo : int
var is_reloading : bool = false

var _fire_cooldown : float = 0.0
var _reload_time_left : float = 0.0
var _muzzle_flash_time_left : float = 0.0
const MUZZLE_FLASH_DURATION := 0.055
## World + zombies + zombie head hitboxes.
const HIT_MASK := 1 | 4 | 8


func _ready():
	current_ammo = magazine_size
	current_reserve_ammo = starting_reserve_ammo
	if muzzle_flash:
		muzzle_flash.visible = false

	if !aim_raycast:
		var player_root := get_tree().get_first_node_in_group("player")
		if player_root:
			aim_raycast = player_root.get_node_or_null("SpringArm3D/Camera/WeaponRayCast")
	if aim_raycast:
		aim_raycast.enabled = false

	call_deferred("emit_signal", "ammo_changed", current_ammo, current_reserve_ammo)


func _process(delta):
	if _fire_cooldown > 0.0:
		_fire_cooldown = max(_fire_cooldown - delta, 0.0)

	if is_reloading:
		_reload_time_left -= delta
		if _reload_time_left <= 0.0:
			_finish_reload()

	if _muzzle_flash_time_left > 0.0:
		_muzzle_flash_time_left -= delta
		if _muzzle_flash_time_left <= 0.0 and muzzle_flash:
			muzzle_flash.visible = false


## Attempts to fire one shot. Safe to call every frame "fire" is held -
## fire_rate/ammo/reload all gate it internally. Returns true if a shot was
## actually fired.
func try_fire() -> bool:
	if is_reloading or _fire_cooldown > 0.0:
		return false

	if current_ammo <= 0:
		_play_key("dry_fire", sound_dry, dry_fire_sound)
		dry_fire.emit()
		return false

	_fire_cooldown = fire_rate
	current_ammo -= 1
	ammo_changed.emit(current_ammo, current_reserve_ammo)

	_play_key("pistol" if sound_shot.is_empty() else sound_shot, sound_shot, fire_sound)
	_flash_muzzle()
	_apply_recoil()
	_do_hitscan()
	_eject_casing()
	_alert_nearby_zombies()
	fired.emit()
	return true


## Starts a reload if the magazine isn't already full and there's reserve
## ammo to reload with. Returns true if a reload actually started.
func start_reload() -> bool:
	if is_reloading or current_ammo >= magazine_size or current_reserve_ammo <= 0:
		return false
	is_reloading = true
	_reload_time_left = reload_time
	_play_key("reload", sound_reload, reload_sound)
	reload_started.emit()
	return true


func _finish_reload():
	is_reloading = false
	var needed := magazine_size - current_ammo
	var taken := min(needed, current_reserve_ammo)
	current_ammo += taken
	current_reserve_ammo -= taken
	ammo_changed.emit(current_ammo, current_reserve_ammo)
	reloaded.emit()


func _do_hitscan():
	if !aim_raycast:
		return
	var player_root := get_tree().get_first_node_in_group("player")
	var origin: Vector3 = aim_raycast.global_position
	var basis: Basis = aim_raycast.global_transform.basis
	var forward: Vector3 = -basis.z
	var right: Vector3 = basis.x
	var up: Vector3 = basis.y
	var space := get_world_3d().direct_space_state
	var spread := tan(deg_to_rad(spread_degrees))
	var muzzle_pos: Vector3 = muzzle.global_position if muzzle else origin
	var any_hit := false
	var any_headshot := false
	var any_killed := false
	var zone_reported := "body"

	for i in range(max(pellets, 1)):
		var dir := (forward + right * randf_range(-spread, spread) + up * randf_range(-spread, spread)).normalized()
		var end := origin + dir * max_range
		var query := PhysicsRayQueryParameters3D.create(origin, end, HIT_MASK, [player_root.get_rid()] if player_root else [])
		query.collide_with_areas = true
		query.collide_with_bodies = true
		var result := space.intersect_ray(query)
		var hit_point: Vector3 = result["position"] if !result.is_empty() else end
		var hit_normal: Vector3 = result["normal"] if !result.is_empty() else -dir

		FX.tracer(muzzle_pos, hit_point)
		if result.is_empty():
			continue

		var collider = result["collider"]
		if !(collider is Node):
			continue

		var zone: String = collider.get_meta("hit_zone", "body")
		var zombie_target = collider.get_meta("zombie", null)
		if zombie_target == null and collider.has_method("take_damage"):
			zombie_target = collider

		if zombie_target != null:
			var dist := origin.distance_to(hit_point)
			var falloff := 1.0
			if dist > damage_falloff_start:
				falloff = maxf(min_damage_ratio, 1.0 - (dist - damage_falloff_start) / maxf(max_range - damage_falloff_start, 1.0) * (1.0 - min_damage_ratio))
			var final_damage: float = damage * falloff * (headshot_multiplier if zone == "head" else 1.0)
			zombie_target.take_damage(final_damage, hit_point, dir, zone, player_root)
			any_hit = true
			if zone == "head":
				any_headshot = true
			if zombie_target.get("is_dead") == true:
				any_killed = true
			zone_reported = zone
		elif collider.find_child("CombatSystem", true, false) is CombatSystem:
			var combat := collider.find_child("CombatSystem", true, false)
			combat.damage(damage * headshot_multiplier if zone == "head" else damage, multiplayer.get_unique_id(), hit_point, 0.0, "")
		else:
			FX.impact_sparks(hit_point, hit_normal)

	if any_hit:
		hit_confirmed.emit(any_headshot, any_killed, zone_reported)


func _flash_muzzle():
	if !muzzle_flash:
		return
	muzzle_flash.visible = true
	_muzzle_flash_time_left = MUZZLE_FLASH_DURATION
	for light in muzzle_flash.find_children("*", "OmniLight3D", true, false):
		light.light_energy = randf_range(7.0, 11.0)


func _apply_recoil():
	if recoil_per_shot <= 0.0:
		return
	var player_root := get_tree().get_first_node_in_group("player")
	if !player_root:
		return
	var camera_component = player_root.get_node_or_null("CameraComponent")
	if camera_component and camera_component.has_method("add_recoil"):
		camera_component.add_recoil(recoil_per_shot * randf_range(0.85, 1.15))


func _eject_casing():
	if !eject_casings:
		return
	var player_root := get_tree().get_first_node_in_group("player")
	if !player_root:
		return
	var cam := player_root.get_node_or_null("SpringArm3D/Camera")
	var right := cam.global_transform.basis.x if cam else Vector3.RIGHT
	var up := cam.global_transform.basis.y if cam else Vector3.UP
	var pos: Vector3 = muzzle.global_position if muzzle else global_position
	FX.shell_casing(pos + right * 0.05, right, up)


func _alert_nearby_zombies():
	var player_root := get_tree().get_first_node_in_group("player")
	if player_root:
		FX.alert_zombies(player_root.global_position, noise_radius)


func _play_key(default_key: String, custom_key: String, custom_stream: AudioStream):
	if custom_stream:
		_play_sound(custom_stream)
		return
	var stream := SoundLib.get_sound(default_key if custom_key.is_empty() else custom_key)
	if stream:
		_play_sound(stream)


func _play_sound(stream: AudioStream):
	if !stream or !audio_player:
		return
	audio_player.stream = stream
	audio_player.pitch_scale = randf_range(0.95, 1.05)
	audio_player.play()
