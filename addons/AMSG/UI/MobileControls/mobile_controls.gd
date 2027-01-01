extends CanvasLayer
## Mobile on-screen touch controls. Every button here is a real node in
## MobileControls.tscn (not built by code), so you can open that scene in
## the Godot editor and drag any button wherever you want - just select it
## and move/resize it like any other Control.
##
## Each button (see mobile_action_button.gd) has two properties you can
## edit in the Inspector:
##   action_name -> which InputMap action it fires (must match Project
##                  Settings > Input Map exactly, e.g. "crouch", "sprint")
##   label_text  -> the text shown on the button
##
## Buttons dispatch real InputEventAction events, so no existing PC script
## (PlayerController.gd, etc.) needs to change - it can't tell the
## difference between a key press and a touch on these controls.
##
## Registered as an autoload ("MobileControls") so it's present in every
## scene automatically.

## Force the controls to show even on desktop, useful for quick testing
## with View > "Emulate Touchscreen".
@export var force_show := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = _should_show()


## Menu screens call this with false so the overlay does not take their touches.
func set_active(active: bool) -> void:
	if not active:
		for b in get_tree().get_nodes_in_group("mobile_action_buttons"):
			b.release()
		$Root/Joystick._reset()
		$Root/LookPad._touch_index = -1
	$Root.visible = active


func _should_show() -> bool:
	if force_show:
		return true
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
