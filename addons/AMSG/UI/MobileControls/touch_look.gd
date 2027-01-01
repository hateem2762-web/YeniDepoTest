extends Control
class_name MobileTouchLook
## Touch-drag area for camera look. Instead of re-implementing camera
## rotation, it converts finger drags into a synthetic InputEventMouseMotion
## and feeds it back into the engine with Input.parse_input_event().
## PlayerController.gd already rotates the camera from InputEventMouseMotion
## in its _input(), so this makes touch-look work with zero changes to the
## existing PC camera code.

## Drag-to-look multiplier (PlayerController applies its own mouse_sensitivity
## on top; 1.0 gives comfortable touch turning without overshooting).
@export var sensitivity := 1.0

var _touch_index := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func force_release() -> void:
	_touch_index = -1


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			if _touch_index == -1 and get_global_rect().has_point(event.position) and not _over_button(event.position):
				_touch_index = event.index
				get_viewport().set_input_as_handled()
		else:
			if event.index == _touch_index:
				_touch_index = -1
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == _touch_index:
			var fake := InputEventMouseMotion.new()
			fake.position = event.position
			fake.global_position = event.position
			fake.relative = event.relative * sensitivity
			fake.velocity = event.velocity
			Input.parse_input_event(fake)
			get_viewport().set_input_as_handled()


func _over_button(pos: Vector2) -> bool:
	for b in get_tree().get_nodes_in_group("mobile_action_buttons"):
		if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			return true
	return false
