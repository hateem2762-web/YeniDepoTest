extends Node
class_name ZombieDirector
## Wave director for zombie survival mode. Spawns escalating waves of zombies
## around the arena, binds the player's health/weapon signals to the HUD,
## plays horror ambience and handles game over / restart.

signal wave_started(wave: int)
signal wave_cleared(wave: int)
signal zombie_killed(zombie: Zombie, hit_zone: String)

@export var zombie_scene: PackedScene
@export var hud: ZombieHUD
@export var spawn_points: Array[Node3D] = []
@export var max_active_zombies: int = 20
@export var spawn_interval: float = 0.85
@export var intermission: float = 5.0
@export var first_wave_delay: float = 2.5

var wave: int = 0
var kills: int = 0
var is_game_over: bool = false

var _active: Array[Zombie] = []
var _to_spawn: int = 0
var _spawn_timer: float = 0.0
var _intermission_timer: float = 0.0
var _player: Node3D
var _combat: CombatSystem
var _controller: PlayerController
var _ambient: AudioStreamPlayer
var _weapons_bound: Array[WeaponComponent] = []
var _bound: bool = false


func _ready():
	SoundLib.build_all()
	if !zombie_scene:
		zombie_scene = preload("res://ZombieGame/Zombie.tscn")
	if !hud:
		hud = get_node_or_null("HUD") as ZombieHUD
	if spawn_points.is_empty():
		var holder := get_node_or_null("SpawnPoints")
		if holder:
			for child in holder.get_children():
				if child is Node3D:
					spawn_points.append(child)
	if hud:
		hud.restart_requested.connect(restart_game)

	_ambient = AudioStreamPlayer.new()
	_ambient.stream = SoundLib.get_sound("ambient")
	_ambient.volume_db = -17.0
	_ambient.autoplay = true
	add_child(_ambient)

	_intermission_timer = first_wave_delay
	if hud:
		hud.announce("ZOMBİ İSTİLASI  •  HAYTA QAL!", 2.6)


func _process(delta: float):
	if !_bound:
		_try_bind_player()
	if is_game_over:
		return

	if _to_spawn > 0:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0 and _active.size() < max_active_zombies:
			_spawn_one()
			_spawn_timer = spawn_interval * randf_range(0.7, 1.25)
	elif _active.is_empty():
		if wave > 0 and _intermission_timer >= intermission - delta:
			wave_cleared.emit(wave)
			if hud:
				hud.announce("DALĞA %d TƏMİZLƏNDi!" % wave, 2.4)
		_intermission_timer -= delta
		if _intermission_timer <= 0.0:
			_start_next_wave()

	_refresh_counts()


func _try_bind_player():
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if !_player:
		return
	_combat = _player.get_node_or_null("CombatSystem") as CombatSystem
	_controller = _player.get_node_or_null("PlayerController") as PlayerController
	if !_combat or !_controller:
		return
	_bound = true
	if _combat:
		_combat.health_changed.connect(func(cur, mx):
			if hud:
				hud.set_health(cur, mx))
		_combat.damage_taken.connect(func(_amount, _point):
			if hud:
				hud.flash_damage())
		_combat.died.connect(_on_player_died)
		if hud:
			hud.set_health(_combat.attribute_map.attributes["health"].current_value, _combat.attribute_map.attributes["health"].maximum_value)
	if _controller:
		_controller.weapon_switched.connect(_on_weapon_changed)
		for w in _controller.weapon_slots:
			if w:
				_bind_weapon(w)
		if _controller.current_weapon:
			_on_weapon_changed(_controller.current_weapon)


func _bind_weapon(w: WeaponComponent):
	if w in _weapons_bound:
		return
	_weapons_bound.append(w)
	w.ammo_changed.connect(func(cur, reserve):
		if hud and w == _controller.current_weapon:
			hud.set_ammo(cur, reserve, w.is_reloading))
	w.reload_started.connect(func():
		if hud and w == _controller.current_weapon:
			hud.set_ammo(w.current_ammo, w.current_reserve_ammo, true))
	w.reloaded.connect(func():
		if hud and w == _controller.current_weapon:
			hud.set_ammo(w.current_ammo, w.current_reserve_ammo, false))
	w.hit_confirmed.connect(func(headshot, killed, _zone):
		if hud:
			hud.show_hitmarker(headshot, killed))
	w.fired.connect(func():
		if hud:
			hud.kick_crosshair(9.0 if w.pellets > 1 else 4.0))


func _on_weapon_changed(w: WeaponComponent):
	if !w or !hud:
		return
	var slots := _controller.weapon_slots
	var index := slots.find(w)
	hud.set_weapon(w.weapon_display_name, maxi(index, 0))
	hud.set_ammo(w.current_ammo, w.current_reserve_ammo, w.is_reloading)


func _start_next_wave():
	wave += 1
	_to_spawn = 5 + wave * 4
	_spawn_timer = 0.4
	_intermission_timer = intermission
	wave_started.emit(wave)
	SoundLib.play_2d("wave_horn", -5.0)
	if hud:
		hud.set_wave(wave)
		hud.announce("DALĞA %d  —  ZOMBİLƏR GƏLİR!" % wave, 3.0)


func _spawn_one():
	if spawn_points.is_empty():
		return
	var point := _pick_spawn_point()
	if !point:
		return
	var z := zombie_scene.instantiate() as Zombie
	if !z:
		return
	add_child(z)
	z.global_position = point.global_position + Vector3(randf_range(-0.7, 0.7), 0.0, randf_range(-0.7, 0.7))
	z.setup(_pick_type(), wave)
	z.killed.connect(_on_zombie_killed)
	z.tree_exited.connect(func(): _active.erase(z))
	_active.append(z)


func _pick_spawn_point() -> Node3D:
	if spawn_points.size() == 1:
		return spawn_points[0]
	# Pick from three random points and prefer the one farthest from the player
	# so zombies never pop in right next to the player.
	var best: Node3D = null
	var best_dist := -1.0
	for _i in range(3):
		var candidate: Node3D = spawn_points.pick_random()
		var d := 0.0
		if _player:
			d = candidate.global_position.distance_to(_player.global_position)
		else:
			d = randf()
		if d > best_dist:
			best_dist = d
			best = candidate
	return best


func _pick_type() -> String:
	var r := randf()
	if wave >= 3 and r < minf(0.10 + float(wave - 3) * 0.025, 0.28):
		return "brute"
	if wave >= 2 and r < minf(0.22 + float(wave - 2) * 0.05, 0.50):
		return "runner"
	return "shambler"


func _on_zombie_killed(_z: Zombie, hit_zone: String, _hit_point: Vector3):
	kills += 1
	zombie_killed.emit(_z, hit_zone)
	_refresh_counts()
	if hit_zone == "head" and hud:
		hud.announce("BAŞ ATIŞ!", 0.75)


func _refresh_counts():
	if hud:
		hud.set_counts(_to_spawn + _active.size(), kills)


func _on_player_died():
	if is_game_over:
		return
	is_game_over = true
	if _controller:
		_controller.set_controls_enabled(false)
	var mobile_controls := get_node_or_null("/root/MobileControls")
	if mobile_controls and mobile_controls.has_method("set_gameplay_enabled"):
		mobile_controls.call("set_gameplay_enabled", false)
	if hud:
		hud.show_game_over(wave, kills)
	_ambient.volume_db = -26.0


func _input(event: InputEvent):
	if is_game_over and event is InputEventKey and event.pressed and !event.echo and event.keycode == KEY_R:
		restart_game()


func restart_game():
	get_tree().reload_current_scene()
