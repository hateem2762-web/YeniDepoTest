# Mobile Controls (Touch)

On-screen touch controls for the zombie survival mode (and every PC input action).

## How it works

- Registered as an **autoload** called `MobileControls` (`Project Settings > Autoload`), so it is present in every scene automatically.
- On `_ready()` it only shows itself if `OS.has_feature("mobile")` or `DisplayServer.is_touchscreen_available()` is true. On desktop/editor it stays invisible. `ZombieHUD` detects the same condition and moves health/ammo to the top edge so the lower screen stays clear for touch.
- Every control dispatches real `InputEventAction` events (joystick and fire use analog/pressed-released strength), so they work with **both** `Input.is_action_pressed()` / `is_action_just_pressed()` / `get_action_strength()` and `event.is_action_pressed()` checks in gameplay scripts. No gameplay script needs to know these buttons exist.
- On player death, `ZombieDirector` calls `MobileControls.set_gameplay_enabled(false)`: held inputs are released and the buttons disappear so the "YENİDƏN BAŞLA" button is tappable.

## Zombie mode layout

- **Left half**: floating virtual joystick → `forward` / `back` / `left` / `right`.
- **Right half**: drag-to-look pad → camera look (synthetic mouse motion).
- **Bottom-right**: `ATƏŞ` (`fire`, hold for full-auto), `NİŞAN` (`aim`), `DOLDUR` (`reload`), `FƏND` (`interaction`).
- **Bottom-center**: `1 P` / `2 T` / `3 A` → `weapon_1` / `weapon_2` / `weapon_3` (pistol, shotgun, rifle).
- **Left side**: `QAÇ` (`sprint`, tap twice to sprint).
- **Top-right**: `İŞIQ` (`flashlight`), `KAM` (`switch_camera_view`), `DAYAN` (`pause`).

## Customizing / testing on desktop

- Set `@export var force_show := true` in `mobile_controls.gd` (or on the `MobileControls` autoload node in the Remote scene tree while running) to display the controls on desktop, then use **Debug > Customize Run Instances > "Emulate Touchscreen"**.
- Button sizes/positions are plain Control anchors/offsets in `MobileControls.tscn`; edit them in the editor. Each button exposes `action_name`, `label_text` and `button_color`.
- To bind a new PC action, add a `weapon_*`-style action to the Input Map in `project.godot` and add a button node with that `action_name`.
