extends Node
## Per-suite isolation. None of the gameplay fixtures writes to player saves.

const Gen = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const State = preload("res://src/core/run_state.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")
const Frames = preload("res://src/core/frame_data.gd")
const SaveService = preload("res://src/autoload/save_manager.gd")
const Player = preload("res://src/entities/player/player_controller.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Stage = preload("res://src/world/dungeon_room.gd")
const Builder = preload("res://src/world/dungeon_builder.gd")
const Atlas = preload("res://src/ui/dungeon_map.gd")

var assertions: int = 0
var failures: Array[String] = []
var temp: String


func run(saves: SaveService) -> Dictionary:
	process_mode = PROCESS_MODE_ALWAYS
	var previous: String = saves.get_save_directory()
	temp = OS.get_temp_dir().path_join("embersong-m2-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(temp) != OK:
		return {"assertions": 1, "failures": ["M2 save test directory unavailable"]}
	saves.configure_directory(temp)
	HitstopManager.clear()
	InputRouter.clear()
	var complete: bool = await exercise()
	_check(complete and assertions > 0, "M2 suite reached its final check")
	get_tree().paused = false
	for node: Node in get_children():
		node.free()
	InputRouter.clear()
	HitstopManager.clear()
	saves.configure_directory(previous)
	for file: String in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(file))
	_check(DirAccess.remove_absolute(temp) == OK, "M2 isolated saves removed")
	return {"assertions": assertions, "failures": failures}


func exercise() -> bool:
	return false


func _check(result: bool, label: String) -> bool:
	assertions += 1
	if not result:
		failures.append(label)
	return result


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _until(condition: Callable, maximum: int = 120) -> bool:
	for i: int in maximum:
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


func _find(run_data: Run, kind: String) -> String:
	for room: Gen.Room in run_data.map.rooms.values():
		if room.kind == kind:
			return room.id
	return ""


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _tap(at: Vector2, touch: bool = true) -> void:
	for pressed: bool in [true, false]:
		if touch:
			var finger := InputEventScreenTouch.new()
			finger.position = at
			finger.pressed = pressed
			get_viewport().push_input(finger, true)
		else:
			var mouse := InputEventMouseButton.new()
			mouse.position = at
			mouse.pressed = pressed
			mouse.button_index = MOUSE_BUTTON_LEFT
			get_viewport().push_input(mouse, true)


func _joy(button: JoyButton) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventJoypadButton.new()
		event.pressed = pressed
		event.button_index = button
		get_viewport().push_input(event, true)
