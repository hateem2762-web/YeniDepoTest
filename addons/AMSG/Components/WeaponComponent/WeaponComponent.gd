extends Node3D
class_name WeaponComponent
## Hitscan firearm (pistol/rifle style): fire, ammo/magazine, reload.
##
## Aiming down sights (ADS) is NOT handled here - PlayerController already
## switches CharacterMovementComponent.rotation_mode to Global.rotation_mode.aiming
## on the existing "aim" input, and CameraComponent zooms the FOV to 60 for
## that mode. This component only needs to be told to fire/reload; call
## [method try_fire] once per shot and [method start_reload] on the reload
## input from whatever drives this weapon (see PlayerController.gd).

signal fired
signal dry_fire
signal reload_started
signal reloaded
## Emitted whenever the ammo counts change, so a UI label can just connect
## to this instead of polling every frame.
signal ammo_changed(current_ammo: int, reserve_ammo: int)

@export_group("Ammo")
@export var magazine_size : int = 12
@export var starting_reserve_ammo : int = 48
@export var reload_time : float = 1.6
## true = holding "fire" keeps shooting every [member fire_rate] seconds (rifle).
## false = one shot per press; the trigger has to be released and pressed
## again for the next shot (pistol).
@export var full_auto : bool = false
## Minimum time between shots, in seconds.
@export var fire_rate : float = 0.25

@export_group("Damage")
@export var damage : float = 15.0

@export_group("Recoil / Feel")
## How hard the camera kicks (see CameraComponent.add_recoil) on every shot.
@export var recoil_per_shot : float = 0.035

@export_group("References")
## RayCast3D the shot is traced along. If left empty, this component looks
## for a node in the "player" group and tries to find
## "SpringArm3D/Camera/WeaponRayCast" on it automatically (that's where the
## example character keeps it), so you usually don't need to set this by hand.
@export var aim_raycast : RayCast3D
@export var muzzle : Node3D
## Whatever should flash briefly on fire (a light, a mesh, or a small node
## grouping both together) - just needs a "visible" property to toggle.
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
## Short flash duration, in seconds, for [member muzzle_flash].
const MUZZLE_FLASH_DURATION := 0.05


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
		aim_raycast.enabled = true

	# Deferred so anything listening (UI) has had a chance to connect first.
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
		_play_sound(dry_fire_sound)
		dry_fire.emit()
		return false

	_fire_cooldown = fire_rate
	current_ammo -= 1
	ammo_changed.emit(current_ammo, current_reserve_ammo)

	_play_sound(fire_sound)
	_flash_muzzle()
	_apply_recoil()
	_do_hitscan()
	fired.emit()
	return true


## Starts a reload if the magazine isn't already full and there's reserve
## ammo to reload with. Returns true if a reload actually started.
func start_reload() -> bool:
	if is_reloading or current_ammo >= magazine_size or current_reserve_ammo <= 0:
		return false
	is_reloading = true
	_reload_time_left = reload_time
	_play_sound(reload_sound)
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
	aim_raycast.force_raycast_update()
	if !aim_raycast.is_colliding():
		return

	var collider = aim_raycast.get_collider()
	if !(collider is Node):
		return

	var hit_point : Vector3 = aim_raycast.get_collision_point()
	var combat_system : Node = collider.find_child("CombatSystem", true, false)
	if combat_system and combat_system.has_method("damage"):
		combat_system.damage(damage, multiplayer.get_unique_id(), hit_point, 0.0, "")


func _flash_muzzle():
	if !muzzle_flash:
		return
	muzzle_flash.visible = true
	_muzzle_flash_time_left = MUZZLE_FLASH_DURATION


func _apply_recoil():
	if recoil_per_shot <= 0.0:
		return
	var player_root := get_tree().get_first_node_in_group("player")
	if !player_root:
		return
	var camera_component = player_root.get_node_or_null("CameraComponent")
	if camera_component and camera_component.has_method("add_recoil"):
		camera_component.add_recoil(recoil_per_shot)


func _play_sound(stream: AudioStream):
	if !stream or !audio_player:
		return
	audio_player.stream = stream
	audio_player.pitch_scale = randf_range(0.95, 1.05)
	audio_player.play()
