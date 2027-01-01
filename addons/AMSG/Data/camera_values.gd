extends Resource
class_name camera_values


@export var camera_inertia : float = 7.5
@export var camera_change_fov_on_speed : bool = false
@export var camera_max_fov_change : float = 20.0
@export var camera_fov_change_starting_speed : float = 0.0
@export var target_fov : float = 90.0

## How far the camera sits behind the character in third person (SpringArm3D.spring_length).
## Lower values = camera closer to the character.
@export_group("Camera Distance")
@export var third_person_distance : float = 1.15
## Camera distance while sprinting (gait.sprinting) - kept lower than
## [member third_person_distance] so the camera pulls in tight on the
## character's right shoulder while running fast, Days Gone style.
@export var sprint_distance : float = 0.75
## How quickly the camera distance blends between [member third_person_distance]
## and [member sprint_distance] when starting/stopping a sprint. Higher = snappier.
@export var sprint_distance_smoothing : float = 4.0

@export_group("Camera Sway (handheld shake)")
## Master switch for the idle/walk/sprint camera sway effect.
@export var sway_enabled : bool = true
## Sway strength while standing completely still. Keep at 0 for a perfectly steady idle camera.
@export var sway_idle_amount : float = 0.0
## Sway strength while walking or running (sprint button not held).
@export var sway_walk_amount : float = 0.35
## Sway strength while sprinting. Should be noticeably higher than walk for the GoW "camera is running too" feel.
@export var sway_sprint_amount : float = 1.0
## How fast the underlying noise evolves while walking/running. Higher = faster wobble.
@export var sway_base_frequency : float = 1.6
## Multiplies sway_base_frequency while sprinting, so the shake also feels quicker, not just stronger.
@export var sway_sprint_frequency_mult : float = 1.7
## Max camera roll (tilt) in degrees at full (1.0) sway strength.
@export var sway_max_roll_degrees : float = 1.6
## Max camera yaw jitter in degrees at full (1.0) sway strength.
@export var sway_max_yaw_degrees : float = 0.5
## Max positional shake (meters) at full (1.0) sway strength.
@export var sway_max_position_offset : float = 0.03
## How quickly the sway strength blends between idle/walk/sprint (higher = snappier, lower = smoother/more natural).
@export var sway_smoothing : float = 5.0


func _init(_camera_inertia: float = camera_inertia, _camera_change_fov_on_speed: bool = camera_change_fov_on_speed, _camera_max_fov_change: float = camera_max_fov_change,\
	_camera_fov_change_starting_speed : float = camera_fov_change_starting_speed, _target_fov : float = target_fov):
	
	camera_inertia = _camera_inertia
	camera_change_fov_on_speed = _camera_change_fov_on_speed
	camera_max_fov_change = _camera_max_fov_change

	camera_fov_change_starting_speed = _camera_fov_change_starting_speed
	target_fov = _target_fov
