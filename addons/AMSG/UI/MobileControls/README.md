# Mobile Controls (Touch)

Adds on-screen touch controls for **every** existing PC input action in this
project's Input Map, without modifying `PlayerController.gd` or any other
gameplay script.

## How it works

- Registered as an **autoload** called `MobileControls`
  (`Project Settings > Autoload`), so it's present in every scene
  automatically - no need to add it to `MovementTestMap.tscn` or `Player.tscn`.
- On `_ready()` it only shows itself if `OS.has_feature("mobile")` or
  `DisplayServer.is_touchscreen_available()` is true. On desktop/editor it
  stays invisible and does nothing.
- Every control (joystick, look pad, buttons) works by dispatching a real
  `InputEventAction` (for buttons/joystick) or a synthetic
  `InputEventMouseMotion` (for the look pad) through
  `Input.parse_input_event()`. Because these are genuine input events, they
  work with **both** styles of input-checking code already in the project:
  - `Input.is_action_pressed()` / `is_action_just_pressed()` /
    `get_action_strength()` (used in `PlayerController._physics_process`)
  - `event.is_action_pressed()` checked directly inside `_input()`
    (used for `fire`, `ragdoll`, `EnableSDFGI`)

## Layout

- **Left side**: floating virtual joystick -> `forward` / `back` / `left` / `right`.
- **Right side**: drag-to-look pad -> camera look (same as mouse motion).
- **Bottom-right cluster**: `jump` (big) with a compact 2x2 grid above it:
  `interaction`, `aim`, `crouch`, `sprint`. (`sprint` cycles the game's own
  Walk -> Run -> Sprint gait on each tap - there's only one `sprint` action
  in the Input Map, no separate "run" action, so one button covers both.)
- **Top-right "..." button**: opens a secondary panel with the less-common
  actions: `flashlight`, `ragdoll`, `switch_camera_view`, `pause`,
  `show_panel`, `show_debug`, `switch_distance_matching`, `EnableSDFGI`, `exit`.

## Customizing

- To test on desktop, select the `MobileControls` autoload node in the
  running scene tree (Remote tab) and set `force_show = true`, or just
  temporarily flip the `@export var force_show` default to `true` in
  `mobile_controls.gd`. You can also use Godot's built-in
  **Debug > Customize Run Instances > "Emulate Touchscreen"** option.
- Button sizes/positions are defined by constants (`BIG`, `MED`, `SMALL`,
  `EDGE`, `GAP`) and the `_anchor_corner()` helper at the top of
  `mobile_controls.gd` - tweak those, or the `row` / `entries` arrays, to
  rearrange or relabel buttons.
- To bind a new PC action you add later, just add one line to the `row` or
  `entries` array (`["your_action", "LABEL"]`) - no other code needed.
- `pointing/emulate_mouse_from_touch` is left at Godot's default (`true`),
  so regular menu/UI buttons (e.g. `test_ui.tscn`) keep working normally on
  touch. The joystick, look pad, and action buttons here don't use mouse
  emulation at all - they read raw `InputEventScreenTouch`/`ScreenDrag`
  directly, so they work correctly alongside it. One tiny edge case: if the
  very first finger a player puts down in a session happens to be on the
  look pad (rather than the joystick), that first drag may also generate an
  auto-emulated mouse-motion event, briefly doubling the camera turn speed
  for that one touch. It self-resolves as soon as a second finger is used
  and is minor enough not to be worth disabling mouse emulation globally
  (which would break menu buttons, as we saw).
