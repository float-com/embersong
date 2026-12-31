extends Node

const PlayClock = preload("res://src/core/play_clock.gd")

signal device_changed(device: StringName)

const Combat = preload("res://src/core/combat_constants.gd")
const BUFFER_USEC: int = int(Combat.ACTION_BUFFER * 1_000_000.0)
const JUMP_BUFFER_USEC: int = int(Combat.JUMP_BUFFER * 1_000_000.0)
const ACTIONS: Array[StringName] = [
	&"jump", &"attack", &"parry", &"dash", &"skill", &"ultimate", &"interact",
	&"swap_weapons", &"gadget_1", &"gadget_2", &"reset_training", &"use_flask", &"map", &"pause",
	&"low_hp_training", &"charge_training", &"cycle_outfit", &"toggle_touch", &"toggle_bubbles"
]

var active_device: StringName = &"keyboard"
var gamepad_id: int = -1
var _buffered: Dictionary[StringName, int] = {}
var _released: Dictionary[StringName, int] = {}
var _touch_buttons: Dictionary[StringName, bool] = {}
var _touch_axis: Vector2 = Vector2.ZERO
var _trigger_held: Dictionary[StringName, bool] = {}
var _touch_overlay: Control


func touch_prompts() -> bool:
	return active_device != &"gamepad" and (active_device == &"touch" or OS.has_feature("mobile") or
		SettingsManager.default_touch_visible() or is_instance_valid(_touch_overlay))


func track_touch_overlay(overlay: Control, enabled: bool) -> void:
	if enabled:
		_touch_overlay = overlay
	elif _touch_overlay == overlay:
		_touch_overlay = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("mobile"):
		_set_device(&"touch")


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	observe_device(event)
	_buffer_event(event)


# Menus consume input before it reaches the router. Preserve the physical
# controller for UI hints without queuing the confirmation as an attack.
func observe_device(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
		if absf(motion.axis_value) >= 0.30:
			gamepad_id = event.device
			_set_device(&"gamepad")
	elif event is InputEventJoypadButton:
		gamepad_id = event.device
		_set_device(&"gamepad")
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		_set_device(&"touch")
	elif event is InputEventKey or event is InputEventMouseButton:
		_set_device(&"keyboard")


func _buffer_event(event: InputEvent) -> void:
	for action: StringName in ACTIONS:
		# Hardware triggers emit repeated analogue motion while held.
		if event is InputEventJoypadMotion and action in [&"gadget_1", &"gadget_2"] and event.is_action(action):
			var held: bool = event.is_action_pressed(action)
			if held and not _trigger_held.get(action, false):
				buffer_action(action)
			_trigger_held[action] = held
			continue
		if event.is_action_pressed(action):
			buffer_action(action)
		elif event.is_action_released(action) and (not event is InputEventJoypadMotion or event.is_action(action)):
			_released[action] = PlayClock.usec() + BUFFER_USEC


func axis() -> Vector2:
	var physical: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if _touch_axis.length_squared() > 0.0 and (active_device == &"touch" or physical.is_zero_approx()):
		return _touch_axis
	return physical


func pressed(action: StringName) -> bool:
	return _touch_buttons.get(action, false) or Input.is_action_pressed(action)


func just_released(action: StringName) -> bool:
	var expiry: int = _released.get(action, 0)
	_released.erase(action)
	return expiry > PlayClock.usec() and not pressed(action)


func consume(action: StringName) -> bool:
	var expiry: int = _buffered.get(action, 0)
	_buffered.erase(action)
	return expiry > PlayClock.usec()


func buffer_action(action: StringName) -> void:
	var duration: int = JUMP_BUFFER_USEC if action == &"jump" else BUFFER_USEC
	_buffered[action] = PlayClock.usec() + duration


func touch_action(action: StringName, held: bool) -> void:
	if held:
		_set_device(&"touch")
		if not _touch_buttons.get(action, false):
			buffer_action(action)
		_touch_buttons[action] = true
	else:
		_touch_buttons.erase(action)
		_released[action] = PlayClock.usec() + BUFFER_USEC


func touch_move(direction: Vector2) -> void:
	_touch_axis = direction.limit_length()
	if not direction.is_zero_approx():
		_set_device(&"touch")


func clear() -> void:
	_trigger_held.clear()
	_buffered.clear()
	_released.clear()
	_touch_buttons.clear()
	_touch_axis = Vector2.ZERO


func discard_combat_inputs() -> void:
	# A reset cancels old buffered actions without detaching an active joystick.
	for action: StringName in [&"jump", &"attack", &"parry", &"dash", &"skill", &"ultimate", &"gadget_1", &"gadget_2", &"use_flask", &"swap_weapons"]:
		_buffered.erase(action)
		_released.erase(action)


func gamepad_family() -> StringName:
	var label: String = Input.get_joy_name(gamepad_id).to_lower() if gamepad_id >= 0 else ""
	if "playstation" in label or "dualsense" in label or "dualshock" in label or "ps4" in label or "ps5" in label:
		return &"playstation"
	if "nintendo" in label or "switch" in label or "joy-con" in label:
		return &"nintendo"
	return &"xbox"


func confirm_button() -> String:
	match gamepad_family():
		&"playstation": return "×"
		&"nintendo": return "B"
	return "A"


func _set_device(device: StringName) -> void:
	if device != active_device:
		active_device = device
		device_changed.emit(device)
