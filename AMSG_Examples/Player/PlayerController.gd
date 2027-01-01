extends Node
class_name PlayerController

#####################################
#Controls Settings
@export var OnePressJump := false
@export var UsingSprintToggle := false
@export var UsingCrouchToggle := false
#####################################

@export var character_component : PlayerGameplayComponent
@export var networking : PlayerNetworkingComponent
@export var weapon_component : WeaponComponent
## All weapons carried by the player (1 = pistol, 2 = shotgun, 3 = rifle).
@export var weapon_slots : Array[WeaponComponent] = []

signal weapon_switched(weapon: WeaponComponent)

var current_weapon : WeaponComponent
var controls_the_possessed_character:bool=false
var peer_id:int
var inputs :int
var input_vector :Vector2
var h_rotation :float
#var v_rotation :float
var previous_rotation_mode 
var direction := Vector3.ZERO

#####################################
#Locks System
@export var lock_system : LockSystem
#####################################

@export var mouse_sensitivity : float = 0.01




func _ready():
	SoundLib.build_all()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	possess_character(character_component,true)
	_init_weapons()


func _init_weapons():
	if weapon_slots.is_empty() and weapon_component:
		weapon_slots.append(weapon_component)
	for i in range(weapon_slots.size()):
		var w := weapon_slots[i]
		if w == null:
			continue
		w.visible = (i == 0)
		if i > 0:
			w.process_mode = Node.PROCESS_MODE_DISABLED
	if !weapon_slots.is_empty():
		_switch_weapon(0)


func _switch_weapon(index: int):
	if index < 0 or index >= weapon_slots.size():
		return
	var next_weapon := weapon_slots[index]
	if next_weapon == null or next_weapon == current_weapon:
		return
	if current_weapon:
		current_weapon.visible = false
		current_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	current_weapon = next_weapon
	weapon_component = current_weapon
	current_weapon.visible = true
	current_weapon.process_mode = Node.PROCESS_MODE_INHERIT
	weapon_switched.emit(current_weapon)


func set_controls_enabled(enabled: bool):
	controls_the_possessed_character = enabled
	if enabled:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func possess_character(p_character_component:CharacterMovementComponent,control:bool):
	if character_component:
		character_component.camera_root.Camera.current = false
	controls_the_possessed_character = control
	character_component = p_character_component
	character_component.camera_root.Camera.current = networking.is_local_authority()


func _physics_process(delta):
	if !networking.is_local_authority() or !controls_the_possessed_character:
		return
	
	if lock_system != null && lock_system.is_locked:
		return
	
	#------------------ Input Movement ------------------#
	h_rotation = character_component.camera_root.HObject.transform.basis.get_euler().y
	var v_rotation = character_component.camera_root.VObject.transform.basis.get_euler().x
	
	if Input.is_action_pressed("forward") || Input.is_action_pressed("back") || Input.is_action_pressed("right") || Input.is_action_pressed("left") :
		direction = Vector3(Input.get_action_strength("right") - Input.get_action_strength("left"),
			remap(v_rotation,-PI/2,PI/2,-1.0,1.0) if character_component.is_flying == true else 0.0,
			Input.get_action_strength("back") - Input.get_action_strength("forward"))
		direction = direction.rotated(Vector3.UP,h_rotation).normalized()
		if character_component.gait == Global.gait.sprinting :
			character_component.add_movement_input(direction, character_component.current_movement_data.sprint_speed,character_component.current_movement_data.sprint_acceleration)
		elif character_component.gait == Global.gait.running:
			character_component.add_movement_input(direction, character_component.current_movement_data.run_speed,character_component.current_movement_data.run_acceleration)
		else:
			character_component.add_movement_input(direction, character_component.current_movement_data.walk_speed,character_component.current_movement_data.walk_acceleration)
		
	
	#------------------ Input Crouch ------------------#
	# Crouch feature disabled: no button/key triggers it, character stance
	# is simply always kept "standing". Left as a comment (not deleted)
	# so nothing in the animation tree / movement component breaks.
	if character_component.stance != Global.stance.standing:
		character_component.stance = Global.stance.standing
	#------------------ Sprint ------------------#
	if UsingSprintToggle:
		if Input.is_action_just_pressed("sprint"):
			if character_component.gait == Global.gait.walking:
				character_component.gait = Global.gait.running  
			elif character_component.gait == Global.gait.running:
				character_component.gait = Global.gait.sprinting
			elif character_component.gait == Global.gait.sprinting:
				character_component.gait = Global.gait.walking
	else:
		if Input.is_action_just_pressed("sprint"):
			if character_component.gait == Global.gait.walking:
				character_component.gait = Global.gait.running
			elif character_component.gait == Global.gait.running:
				character_component.gait = Global.gait.sprinting
		if Input.is_action_just_released("sprint"):
			if character_component.gait == Global.gait.sprinting or character_component.gait == Global.gait.walking:
				character_component.gait = Global.gait.walking
			elif character_component.gait == Global.gait.running:
				await get_tree().create_timer(0.4).timeout
				if character_component.gait == Global.gait.running:
					character_component.gait = Global.gait.walking
	#------------------ Sprint 2 (Mobile - dedicated fast-run button) ------------------#
	# Lets mobile players jump straight to full sprint with one dedicated button,
	# instead of having to tap "Sprint" twice like on PC (Shift, Shift again).
	if Input.is_action_just_pressed("sprint2"):
		character_component.gait = Global.gait.sprinting
	if Input.is_action_just_released("sprint2"):
		if character_component.gait == Global.gait.sprinting:
			character_component.gait = Global.gait.walking
	#------------------ Input Aim ------------------#
	if Input.is_action_pressed("aim"):
		if character_component.rotation_mode != Global.rotation_mode.aiming:
			previous_rotation_mode = character_component.rotation_mode
			character_component.rotation_mode = Global.rotation_mode.aiming
	else:
		if character_component.rotation_mode == Global.rotation_mode.aiming:
			character_component.rotation_mode = previous_rotation_mode
	#------------------ Weapon (Fire / Reload) ------------------#
	if current_weapon:
		var wants_to_fire := Input.is_action_pressed("fire") if current_weapon.full_auto else Input.is_action_just_pressed("fire")
		if wants_to_fire:
			current_weapon.try_fire()
		if Input.is_action_just_pressed("reload"):
			current_weapon.start_reload()
	#------------------ Jump ------------------#
	# Jump feature disabled: no button/key calls character_component.jump()
	# anymore. Left as a comment (not deleted) so nothing in the movement
	# component breaks if you ever want to turn it back on.

	#------------------ Interaction ------------------#
	if Input.is_action_just_pressed("interaction"):
		character_component.camera_root.Camera.get_node("InteractionRaycast").Interact()

	if Input.is_action_just_pressed("show_debug"):
		pass
	if Input.is_action_just_pressed("switch_distance_matching"):
		character_component.pose_warping_active = !character_component.pose_warping_active

	
var view_changed_recently = false
func _input(event):
	if !Engine.is_editor_hint():
		# Action-based weapon switching works for both keyboard keys and the
		# on-screen mobile weapon buttons (which dispatch InputEventAction).
		if event.is_action_pressed("weapon_1"):
			_switch_weapon(0)
		elif event.is_action_pressed("weapon_2"):
			_switch_weapon(1)
		elif event.is_action_pressed("weapon_3"):
			_switch_weapon(2)
		elif event.is_action_pressed("weapon_next") and weapon_slots.size() > 1:
			var next_idx := (weapon_slots.find(current_weapon) + 1) % weapon_slots.size()
			_switch_weapon(next_idx)
		elif event.is_action_pressed("weapon_prev") and weapon_slots.size() > 1:
			var prev_idx := (weapon_slots.find(current_weapon) - 1 + weapon_slots.size()) % weapon_slots.size()
			_switch_weapon(prev_idx)
		if event is InputEventKey and event.pressed and !event.echo:
			match event.keycode:
				KEY_F1:
					DebugDraw3D.debug_enabled = !DebugDraw3D.debug_enabled
				KEY_F2:
					DebugDraw2D.debug_enabled = !DebugDraw2D.debug_enabled

	if event is InputEventMouseMotion:
		if !networking.is_local_authority() or !character_component or !controls_the_possessed_character:
			return
		character_component.camera_root.camera_h += -event.relative.x * mouse_sensitivity
		character_component.camera_root.camera_v += -event.relative.y * mouse_sensitivity
	#------------------ Change Camera View ------------------#
	if Input.is_action_just_released("switch_camera_view"):
		if view_changed_recently == false:
			view_changed_recently = true
			character_component.camera_root.view_angle = character_component.camera_root.view_angle + 1 if character_component.camera_root.view_angle < 2 else 0
			await get_tree().create_timer(0.3).timeout
			view_changed_recently = false
		else:
			view_changed_recently = false
	if Input.is_action_just_pressed("switch_camera_view"):
		await get_tree().create_timer(0.2).timeout
		if view_changed_recently == false:
			character_component.camera_root.view_mode = character_component.camera_root.view_mode + 1 if character_component.camera_root.view_mode < 1 else 0
			view_changed_recently = true
	if networking.is_local_authority():
		if event.is_action_pressed("EnableSDFGI"):
			var postprocess = preload("res://AMSG_Examples/Maps/default_env.tres")
			postprocess.sdfgi_enabled = not postprocess.sdfgi_enabled
			postprocess.ssil_enabled = not postprocess.ssil_enabled
			postprocess.ssao_enabled = not postprocess.ssao_enabled
			postprocess.ssr_enabled = not postprocess.ssr_enabled
			postprocess.glow_enabled = not postprocess.glow_enabled
	if event.is_action_pressed("ragdoll"):
		character_component.ragdoll = true


		if character_component.rotation_mode == Global.rotation_mode.velocity_direction:
			if character_component.camera_root != null:
				if character_component.camera_root.view_mode == Global.view_mode.first_person:
					character_component.camera_root.view_mode = Global.view_mode.third_person
					
	if event.is_action_pressed("pause"):
		if(lock_system.contains_lock("pauseGame")):
			lock_system.remove_lock("pauseGame")
		else:
			lock_system.add_lock("pauseGame")
