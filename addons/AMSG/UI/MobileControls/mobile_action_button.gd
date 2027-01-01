extends Control
class_name MobileActionButton
## A round touch button that presses/releases a normal Godot Input action.
## It dispatches a real InputEventAction, so every script in the project that
## reads that action - whether via Input.is_action_pressed()/
## is_action_just_pressed()/get_action_strength(), or by checking the event
## itself in _input() (event.is_action_pressed(...)) - works exactly the
## same as if a key or mouse button had been used. No PC scripts need to
## know this button exists.

## Name of the InputMap action this button triggers (e.g. "jump", "fire").
@export var action_name : String = ""
## Text shown on the button (keep it short, e.g. "JUMP").
@export var label_text : String = ""
## Base tint of the button; released / pressed states are derived from it.
@export var button_color : Color = Color(1, 1, 1, 0.18)

var touch_index := -1
var _panel : Panel
var _label : Label


func _ready() -> void:
	add_to_group("mobile_action_buttons")
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_panel = Panel.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

	_label = Label.new()
	_label.text = label_text
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	_label.add_theme_font_size_override("font_size", 15)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)

	_apply_style(false)


func _apply_style(pressed: bool) -> void:
	if _panel == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(button_color.r, button_color.g, button_color.b, minf(button_color.a + 0.42, 0.95)) if pressed else button_color
	sb.border_color = Color(1, 1, 1, 0.65)
	sb.set_border_width_all(2)
	var radius := int(minf(size.x, size.y) / 2.0)
	sb.set_corner_radius_all(radius)
	_panel.add_theme_stylebox_override("panel", sb)


## Call this after changing .size at runtime so the circle radius stays correct.
func refresh_style() -> void:
	_apply_style(touch_index != -1)


## Release a held button (e.g. when the player dies or controls are hidden).
func force_release() -> void:
	if touch_index != -1:
		touch_index = -1
		_send_action(false)
		_apply_style(false)


func _input(event: InputEvent) -> void:
	if action_name == "" or not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			if touch_index == -1 and get_global_rect().has_point(event.position):
				touch_index = event.index
				_send_action(true)
				_apply_style(true)
				get_viewport().set_input_as_handled()
		else:
			if event.index == touch_index:
				touch_index = -1
				_send_action(false)
				_apply_style(false)
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == touch_index and not get_global_rect().has_point(event.position):
			# Finger slid off the button -> release, like lifting off a key.
			touch_index = -1
			_send_action(false)
			_apply_style(false)


## Dispatches a real InputEventAction (not just Input.action_press/release).
## This both updates Input.is_action_pressed()/is_action_just_pressed() AND
## delivers a genuine event to every _input(event) handler, so scripts that
## check event.is_action_pressed()/is_action_released() directly (like the
## fire/ragdoll/EnableSDFGI handling in PlayerController.gd) work correctly
## too - not just scripts that poll the Input singleton.
func _send_action(pressed: bool, strength: float = 1.0) -> void:
	var ev := InputEventAction.new()
	ev.action = action_name
	ev.pressed = pressed
	ev.strength = strength
	Input.parse_input_event(ev)
