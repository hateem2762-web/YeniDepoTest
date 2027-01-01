extends CanvasLayer
## Mobile on-screen touch controls. Every button here is a real node in
## MobileControls.tscn (not built by code), so you can open that scene in
## the Godot editor and drag any button wherever you want - just select it
## and move/resize it like any other Control.
##
## Each button (see mobile_action_button.gd) has two properties you can
## edit in the Inspector:
##   action_name  -> which InputMap action it fires (must match Project
##                   Settings > Input Map exactly, e.g. "crouch", "fire")
##   label_text   -> the text shown on the button
##   button_color -> base tint of the button
##
## Buttons dispatch real InputEventAction events, so gameplay scripts
## (PlayerController.gd, etc.) can't tell a touch from a key press.
##
## Registered as an autoload ("MobileControls") so it's present in every
## scene automatically.

## Force the controls to show even on desktop, useful for quick testing
## with View > "Emulate Touchscreen" or on a touch-capable laptop.
@export var force_show := false
## Toggle off (e.g. on game over) so touches reach the UI instead.
var gameplay_enabled := true


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = _should_show()


func _should_show() -> bool:
	if force_show:
		return true
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()


func is_touch_active() -> bool:
	return visible


func set_gameplay_enabled(enabled: bool) -> void:
	gameplay_enabled = enabled
	visible = enabled and _should_show()
	if !visible:
		_release_all()


func _release_all() -> void:
	for node in get_tree().get_nodes_in_group("mobile_action_buttons"):
		if node.has_method("force_release"):
			node.force_release()
	for node in find_children("*", "MobileVirtualJoystick", true, false):
		node.force_release()
	for node in find_children("*", "MobileTouchLook", true, false):
		node.force_release()
