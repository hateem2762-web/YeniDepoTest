extends CanvasLayer
class_name ZombieHUD
## Zombie-survival HUD: dynamic crosshair, hitmarkers, wave/kill counters,
## health, ammo, weapon slots, announcements, damage vignette and game over.

signal restart_requested

@onready var crosshair_top: ColorRect = $Crosshair/Top
@onready var crosshair_bottom: ColorRect = $Crosshair/Bottom
@onready var crosshair_left: ColorRect = $Crosshair/Left
@onready var crosshair_right: ColorRect = $Crosshair/Right
@onready var crosshair_dot: ColorRect = $Crosshair/Dot
@onready var hitmarker: Control = $Crosshair/Hitmarker
@onready var hitmarker_color: Color = Color(1, 1, 1, 1)

@onready var wave_label: Label = $WaveLabel
@onready var zombies_label: Label = $ZombiesLabel
@onready var kills_label: Label = $KillsLabel
@onready var health_bar: ProgressBar = $BottomLeft/HealthBar
@onready var health_label: Label = $BottomLeft/HealthLabel
@onready var ammo_label: Label = $BottomRight/AmmoLabel
@onready var weapon_label: Label = $BottomRight/WeaponLabel
@onready var slots_label: Label = $BottomRight/SlotsLabel
@onready var announcement_label: Label = $Announcement
@onready var damage_vignette: ColorRect = $DamageVignette
@onready var game_over: Control = $GameOver
@onready var game_over_stats: Label = $GameOver/Panel/VBox/StatsLabel
@onready var restart_button: Button = $GameOver/Panel/VBox/RestartButton

var _spread: float = 0.0
var _hitmarker_time: float = 0.0
var _health_ratio: float = 1.0
var _vignette_flash: float = 0.0
var _announcement_time: float = 0.0
var _current_slot: int = 0


func _ready():
	game_over.visible = false
	hitmarker.visible = false
	announcement_label.visible = false
	damage_vignette.modulate.a = 0.0
	restart_button.pressed.connect(func(): restart_requested.emit())
	if _is_touch_layout():
		_apply_touch_layout()


func _is_touch_layout() -> bool:
	var mc := get_node_or_null("/root/MobileControls")
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available() or (mc != null and mc.get("force_show") == true)


## On touch devices, move health/ammo to the upper edge so the lower screen
## stays clear for the virtual joystick and combat buttons.
func _apply_touch_layout():
	var bottom_left := get_node_or_null("BottomLeft") as VBoxContainer
	var bottom_right := get_node_or_null("BottomRight") as VBoxContainer
	if bottom_left:
		var hint := bottom_left.get_node_or_null("HintLabel") as Control
		if hint:
			hint.visible = false
		bottom_left.anchor_top = 0.0
		bottom_left.anchor_bottom = 0.0
		bottom_left.offset_left = 24.0
		bottom_left.offset_top = 72.0
		bottom_left.offset_right = 310.0
		bottom_left.offset_bottom = 145.0
		bottom_left.grow_vertical = 0
		var bar := bottom_left.get_node_or_null("HealthBar") as ProgressBar
		if bar:
			bar.custom_minimum_size = Vector2(240, 20)
	if bottom_right:
		bottom_right.anchor_left = 0.5
		bottom_right.anchor_right = 0.5
		bottom_right.anchor_top = 0.0
		bottom_right.anchor_bottom = 0.0
		bottom_right.offset_left = -145.0
		bottom_right.offset_top = 68.0
		bottom_right.offset_right = 145.0
		bottom_right.offset_bottom = 180.0
		bottom_right.grow_horizontal = 2
		bottom_right.grow_vertical = 0
		weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ammo_label.add_theme_font_size_override("font_size", 40)
		slots_label.visible = false


func _process(delta: float):
	_spread = lerpf(_spread, 0.0, minf(delta * 9.0, 1.0))
	_vignette_flash = maxf(_vignette_flash - delta * 1.7, 0.0)
	if _hitmarker_time > 0.0:
		_hitmarker_time -= delta
		hitmarker.visible = _hitmarker_time > 0.0

	if _announcement_time > 0.0:
		_announcement_time -= delta
		if _announcement_time <= 0.0:
			announcement_label.visible = false

	# Low health leaves a constant red pulse, hits add a brief bright flash.
	var low_health := clampf((0.45 - _health_ratio) / 0.45, 0.0, 1.0)
	var pulse := low_health * (0.12 + 0.07 * sin(Time.get_ticks_msec() * 0.004))
	damage_vignette.modulate.a = minf(_vignette_flash + pulse, 0.75)

	_layout_crosshair()


func _layout_crosshair():
	var center := get_viewport().get_visible_rect().size * 0.5
	var gap := 9.0 + _spread
	var cx := int(center.x)
	var cy := int(center.y)
	crosshair_top.position = Vector2(cx - 1, cy - gap - 11)
	crosshair_bottom.position = Vector2(cx - 1, cy + gap + 1)
	crosshair_left.position = Vector2(cx - gap - 11, cy - 1)
	crosshair_right.position = Vector2(cx + gap + 1, cy - 1)
	crosshair_dot.position = Vector2(cx - 1, cy - 1)
	hitmarker.position = Vector2(cx - 16, cy - 16)


func kick_crosshair(amount: float = 8.0):
	_spread = minf(_spread + amount, 30.0)


func show_hitmarker(headshot: bool, killed: bool):
	_hitmarker_time = 0.20 if killed else 0.12
	hitmarker.visible = true
	for child in hitmarker.get_children():
		if child is ColorRect:
			child.color = Color(1.0, 0.18, 0.12, 1.0) if headshot or killed else Color(1.0, 1.0, 1.0, 0.95)
	hitmarker.scale = Vector2(1.3, 1.3) if killed else Vector2.ONE


func set_wave(wave: int):
	wave_label.text = "DALĞA %d" % wave


func set_counts(remaining: int, kills: int):
	zombies_label.text = "ZOMBİLƏR: %d" % remaining
	kills_label.text = "ÖLDÜRÜLƏN: %d" % kills


func set_health(current: float, maximum: float):
	_health_ratio = clampf(current / maxf(maximum, 1.0), 0.0, 1.0)
	health_bar.max_value = maximum
	health_bar.value = current
	health_label.text = "CAN  %d / %d" % [int(ceil(current)), int(maximum)]


func set_ammo(current_ammo: int, reserve_ammo: int, reloading: bool = false):
	ammo_label.text = "DOLDURULUR..." if reloading else "%d / %d" % [current_ammo, reserve_ammo]
	ammo_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.25) if current_ammo <= 3 else Color(0.95, 0.95, 0.92))


func set_weapon(name: String, slot: int):
	weapon_label.text = name
	_current_slot = slot
	var names := ["[1] TABANÇA", "[2] TÜFƏNG", "[3] AVTOMAT"]
	for i in range(names.size()):
		if i == _current_slot:
			names[i] = "[%d] ▸ %s" % [i + 1, names[i].substr(4)]
	slots_label.text = "   ".join(names)


func announce(text: String, duration: float = 2.6):
	announcement_label.text = text
	announcement_label.visible = true
	_announcement_time = duration


func flash_damage():
	_vignette_flash = 0.42


func show_game_over(wave: int, kills: int):
	game_over.visible = true
	game_over_stats.text = "%d dalğaya qədər yaşadın   •   %d zombi öldürdün" % [wave, kills]
	if _is_touch_layout():
		restart_button.text = "YENİDƏN BAŞLA"
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
