extends Node
class_name CameraComponent
## Script used to control the camera for the player

@export var networking : PlayerNetworkingComponent
#####################################
#Refrences
@export var SpringArm : SpringArm3D
@export var Camera : Camera3D
@export var PlayerRef : CharacterMovementComponent
@onready var HObject = SpringArm
@onready var VObject = SpringArm
#####################################

var CameraHOffset := 0.0
## How far sideways (meters, local to the SpringArm/camera) the camera sits
## for the shoulder views. This is a real position offset (not a frustum
## h_offset trick), so it rotates naturally with the camera and actually
## looks like an over-the-shoulder shot instead of a subtle lens skew.
## 0.45 matches the plugin's own original right/left-shoulder offset.
var shoulder_offset_amount := 0.45
## Currently applied shoulder offset, smoothly interpolated toward
## [member target_shoulder_offset_x] every physics frame.
var current_shoulder_offset_x := 0.0
var target_shoulder_offset_x := 0.0
## How quickly the camera slides sideways when the shoulder view changes.
var shoulder_offset_smoothing := 6.0

@export var view_angle : Global.view_angle = Global.view_angle.right_shoulder:
	get: return view_angle
	set(Newview_angle):
#		if view_mode == Global.view_mode.first_person:
#			return
		view_angle = Newview_angle
		match Newview_angle:
			Global.view_angle.right_shoulder:
				target_shoulder_offset_x = shoulder_offset_amount
			Global.view_angle.left_shoulder:
				target_shoulder_offset_x = -shoulder_offset_amount
			Global.view_angle.head:
				target_shoulder_offset_x = 0.0

			
@export var view_mode : Global.view_mode = Global.view_mode.third_person :
	get: return view_mode
	set(Newview_mode):
		view_mode = Newview_mode
		if VObject:
			VObject.rotation.x = 0.0
		if SpringArm:
			match view_mode:
				Global.view_mode.first_person:
					view_angle = Global.view_angle.head
					SpringArm.spring_length = -0.4
					VObject = Camera
				Global.view_mode.third_person:
					SpringArm.spring_length = camera_settings.third_person_distance if camera_settings else 1.15
					VObject = SpringArm
			# Switching between FPS/TPS only moves the camera now - it no
			# longer touches rotation_mode. The character always stays in
			# "looking_direction" (TLOU-style: faces wherever the camera
			# looks, joystick back = walks backward) in both views, since
			# that's the default set on CharacterMovementComponent.


var camera_h : float = 0
var camera_v : float = 0
@export var camera_vertical_min : float = -90
@export var camera_vertical_max : float = 90

## Assign a [camera_values] resource to it and change its values to tweak camera settings
@export var camera_settings : camera_values = camera_values.new()
@export var first_person_camera_bone : BoneAttachment3D
var current_fov : float = 90.0
var acceleration_h = 10
var acceleration_v = 10

## Current upward camera kick from weapon recoil (radians), fed by
## [method add_recoil] and eased back out every physics frame.
var recoil_kick : float = 0.0
## How quickly [member recoil_kick] eases back to 0 after a shot.
@export var recoil_decay_speed : float = 9.0

var spring_arm_position_relative_to_player : Vector3
var sway_noise_roll := FastNoiseLite.new()
var sway_noise_yaw := FastNoiseLite.new()
var sway_noise_pos_x := FastNoiseLite.new()
var sway_noise_pos_y := FastNoiseLite.new()
var sway_time : float = 0.0
var current_sway_strength : float = 0.0

func _ready():
	spring_arm_position_relative_to_player = SpringArm.position
	SpringArm.top_level = true

	# Re-apply distance now that camera_settings (possibly a custom resource
	# assigned in the Inspector) is guaranteed to be ready, in case the
	# view_mode setter ran earlier with the fallback value.
	if view_mode == Global.view_mode.third_person:
		SpringArm.spring_length = camera_settings.third_person_distance

	for n in [sway_noise_roll, sway_noise_yaw, sway_noise_pos_x, sway_noise_pos_y]:
		n.seed = randi()
		n.frequency = 1.0

func _physics_process(delta):
	if camera_settings.camera_change_fov_on_speed and PlayerRef.actual_velocity.length() > camera_settings.camera_fov_change_starting_speed:
		smooth_fov(current_fov + clampf((PlayerRef.actual_velocity.length()-camera_settings.camera_fov_change_starting_speed)*(camera_settings.camera_max_fov_change/10.0),0,camera_settings.camera_max_fov_change))

	SpringArm.position = SpringArm.position.lerp((get_parent().global_position + spring_arm_position_relative_to_player) if view_mode == Global.view_mode.third_person else first_person_camera_bone.global_position,(1/camera_settings.camera_inertia) if view_mode == Global.view_mode.third_person else 1.0)
	
	camera_v = clamp(camera_v,deg_to_rad(camera_vertical_min),deg_to_rad(camera_vertical_max))
	HObject.rotation.y = lerp(HObject.rotation.y,camera_h,delta * acceleration_h)
	VObject.rotation.x = lerp(VObject.rotation.x,camera_v,delta * acceleration_v)

	# Weapon recoil: a short upward kick layered on top of the normal look
	# rotation, then eased back out. Works the same in first and third
	# person since it's applied to Camera itself, after VObject's own pitch.
	if recoil_kick > 0.0:
		recoil_kick = lerp(recoil_kick, 0.0, delta * recoil_decay_speed)
		Camera.rotation.x -= recoil_kick

	if view_mode == Global.view_mode.third_person:
		_update_sprint_zoom(delta)

	current_shoulder_offset_x = lerp(current_shoulder_offset_x, target_shoulder_offset_x, delta * shoulder_offset_smoothing)

	if camera_settings.sway_enabled:
		_update_camera_sway(delta)
	elif not Camera.top_level and not reseting:
		Camera.position.x = current_shoulder_offset_x
		Camera.position.y = 0.0
		Camera.rotation.z = 0.0
		Camera.rotation.y = 0.0

	match PlayerRef.rotation_mode:
		Global.rotation_mode.aiming:
			if PlayerRef.gait == Global.gait.sprinting: # character can't sprint while aiming
				PlayerRef.gait = Global.gait.running
			smooth_fov(60.0)
		Global.rotation_mode.velocity_direction:
			smooth_fov(90.0)
		Global.rotation_mode.looking_direction:
			smooth_fov(90.0)


## Pulls the camera closer to the character (lower SpringArm.spring_length)
## while sprinting - grounded and actually moving, in either sprint mode
## (held "sprint" or the dedicated mobile "sprint2" button, since both just
## set gait to sprinting) - and eases back out to the normal distance
## otherwise. Skipped in first person, where spring_length is fixed/negative.
func _update_sprint_zoom(delta: float) -> void:
	var is_sprinting_in_place := PlayerRef.gait == Global.gait.sprinting \
		and PlayerRef.input_is_moving \
		and PlayerRef.movement_state == Global.movement_state.grounded

	var target_distance := camera_settings.sprint_distance if is_sprinting_in_place else camera_settings.third_person_distance
	SpringArm.spring_length = lerp(SpringArm.spring_length, target_distance, delta * camera_settings.sprint_distance_smoothing)


## Natural, noise-driven "handheld" camera sway, God of War Ragnarok style:
## almost nothing while standing still, a light organic wobble while walking/
## running, and a noticeably stronger (but still smooth, non-mechanical) shake
## while sprinting - as if the camera itself is running with the character.
##
## Only Camera.rotation.z (roll), Camera.rotation.y (yaw) and Camera.position
## (x/y) are touched here. Camera.rotation.x is intentionally left alone
## because in first-person mode it's driven by VObject's aim-pitch lerp above,
## so touching it here would fight the look controls.
func _update_camera_sway(delta: float) -> void:
	if Camera.top_level or reseting:
		return

	var target_strength := camera_settings.sway_idle_amount
	var target_frequency := camera_settings.sway_base_frequency

	if PlayerRef.input_is_moving and PlayerRef.movement_state == Global.movement_state.grounded:
		if PlayerRef.gait == Global.gait.sprinting:
			target_strength = camera_settings.sway_sprint_amount
			target_frequency = camera_settings.sway_base_frequency * camera_settings.sway_sprint_frequency_mult
		else:
			target_strength = camera_settings.sway_walk_amount

	current_sway_strength = lerp(current_sway_strength, target_strength, delta * camera_settings.sway_smoothing)
	sway_time += delta * target_frequency

	var roll := sway_noise_roll.get_noise_1d(sway_time)
	var yaw := sway_noise_yaw.get_noise_1d(sway_time * 1.3 + 100.0)
	var pos_x := sway_noise_pos_x.get_noise_1d(sway_time * 1.7 + 250.0)
	var pos_y := sway_noise_pos_y.get_noise_1d(sway_time * 2.1 + 400.0)

	Camera.rotation.z = deg_to_rad(roll * camera_settings.sway_max_roll_degrees) * current_sway_strength
	Camera.rotation.y = deg_to_rad(yaw * camera_settings.sway_max_yaw_degrees) * current_sway_strength
	# Shoulder offset is the base position; the noise jitter rides on top of it.
	Camera.position.x = current_shoulder_offset_x + pos_x * camera_settings.sway_max_position_offset * current_sway_strength
	Camera.position.y = pos_y * camera_settings.sway_max_position_offset * current_sway_strength

## Kicks the camera upward by [param amount] radians (small values, e.g.
## 0.02-0.05); called by WeaponComponent on every shot. Stacks across quick
## shots and eases back out on its own every physics frame.
func add_recoil(amount: float = 0.035) -> void:
	recoil_kick += amount

var changing_view := false
func smooth_fov(_current_fov:float):
	current_fov = _current_fov
	if changing_view:
		return
	changing_view=true
	var tween := create_tween()
	tween.tween_property(Camera,"fov",current_fov,0.1)
	tween.tween_callback(func(): changing_view=false)
	
	

func smooth_camera_transition(pos:Vector3, look_at:Vector3, duration:float = 1.0 ,ease:Tween.EaseType = Tween.EASE_IN_OUT, trans:Tween.TransitionType = Tween.TRANS_LINEAR):
#	Camera.global_position = Camera.to_global(Camera.global_position)
	Camera.top_level = true
	var tween := create_tween()
	tween.set_parallel()
	tween.tween_property(Camera,"position",pos,duration).set_ease(ease).set_trans(trans)
	tween.tween_method(func(arr:Array): Camera.look_at_from_position(arr[0],arr[1]),[Camera.position,look_at],[pos,look_at],duration).set_ease(ease).set_trans(trans)
	
var reseting : bool = false
func reset_camera_transition(smooth_transition: bool = true):
	if Camera.top_level == false:
		return
	if smooth_transition:
		
		if reseting == true:
			return
		reseting = true
		Camera.top_level = false
		var tween := create_tween()
		tween.set_parallel()
		tween.tween_property(Camera,"position",Vector3(0,0,SpringArm.spring_length),1.0)
		tween.tween_property(Camera,"rotation",Vector3.ZERO,1.0)
		tween.tween_callback(func(): reseting=false)
		
	else:
		Camera.rotation = Vector3.ZERO
		Camera.top_level = false
