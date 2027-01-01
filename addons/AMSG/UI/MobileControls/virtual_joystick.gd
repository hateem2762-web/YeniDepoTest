extends Control
class_name MobileVirtualJoystick
## Floating touch joystick. Appears wherever the player first touches inside
## its zone, and drives the SAME 4 Input actions the keyboard uses
## (forward/back/left/right) with an analog strength, by dispatching real
## InputEventAction events. This means PlayerController.gd's existing
## Input.get_action_strength() calls work completely unchanged.

var action_up := "forward"
var action_down := "back"
var action_left := "left"
var action_right := "right"

var knob_radius := 60.0
var deadzone := 0.15

var _touch_index := -1
var _base_center := Vector2.ZERO
var _base_panel : Panel
var _knob_panel : Panel

const BASE_SIZE := 140.0
const KNOB_SIZE := 64.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_base_panel = Panel.new()
	_base_panel.size = Vector2(BASE_SIZE, BASE_SIZE)
	_base_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base_panel.visible = false
	_style(_base_panel, Color(1, 1, 1, 0.10), BASE_SIZE)
	add_child(_base_panel)

	_knob_panel = Panel.new()
	_knob_panel.size = Vector2(KNOB_SIZE, KNOB_SIZE)
	_knob_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knob_panel.visible = false
	_style(_knob_panel, Color(1, 1, 1, 0.32), KNOB_SIZE)
	add_child(_knob_panel)


func _style(p: Panel, color: Color, sz: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = Color(1, 1, 1, 0.5)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(sz / 2.0))
	p.add_theme_stylebox_override("panel", sb)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			if _touch_index == -1 and get_global_rect().has_point(event.position) and not _over_button(event.position):
				_touch_index = event.index
				_base_center = event.position
				_base_panel.global_position = _base_center - _base_panel.size / 2.0
				_knob_panel.global_position = _base_center - _knob_panel.size / 2.0
				_base_panel.visible = true
				_knob_panel.visible = true
				get_viewport().set_input_as_handled()
		else:
			if event.index == _touch_index:
				_reset()
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == _touch_index:
			_update_knob(event.position)
			get_viewport().set_input_as_handled()


func _over_button(pos: Vector2) -> bool:
	for b in get_tree().get_nodes_in_group("mobile_action_buttons"):
		if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			return true
	return false


func _update_knob(pos: Vector2) -> void:
	var delta: Vector2 = pos - _base_center
	var clamped: Vector2 = delta.limit_length(knob_radius)
	_knob_panel.global_position = _base_center + clamped - _knob_panel.size / 2.0

	var norm: Vector2 = clamped / knob_radius
	var strength: float = norm.length()
	if strength < deadzone:
		_release_axes()
		return

	var scaled: Vector2 = norm * ((strength - deadzone) / (1.0 - deadzone))
	_axis(action_right, clampf(scaled.x, 0.0, 1.0))
	_axis(action_left, clampf(-scaled.x, 0.0, 1.0))
	_axis(action_down, clampf(scaled.y, 0.0, 1.0))
	_axis(action_up, clampf(-scaled.y, 0.0, 1.0))


func _axis(action: String, strength: float) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	if strength > 0.02:
		ev.pressed = true
		ev.strength = strength
	else:
		ev.pressed = false
	Input.parse_input_event(ev)


func _release_axes() -> void:
	_axis(action_up, 0.0)
	_axis(action_down, 0.0)
	_axis(action_left, 0.0)
	_axis(action_right, 0.0)


func force_release() -> void:
	_reset()


func _reset() -> void:
	_touch_index = -1
	_base_panel.visible = false
	_knob_panel.visible = false
	_release_axes()
