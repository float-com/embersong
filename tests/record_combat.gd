extends Node
## Reproducible 60 Hz game capture. Only the training targets' roaming AI is
## held. All player movement, parry detection, damage and sound go through
## the normal game paths. Run via --write-movie (see M1_PLAYTEST.md).

const Court = preload("res://src/world/training_courtyard.gd")
const Scene = preload("res://src/world/training_courtyard.tscn")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Projectile = preload("res://src/entities/projectiles/wisp_projectile.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const LEAD: int = 12
const DURATION: int = 15 * 60
var _court: Court
var _frame: int = -LEAD
var _observed: Dictionary[StringName, bool] = {}
var _fireball: Projectile
var _guard: bool = false
var _parries: int = 0
var _heals: int = 0
var _combo: bool = false
var _advance: bool = false
var _last_pose: StringName = &""


func _ready() -> void:
	_record.call_deferred()


func _key(code: Key, held: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _record() -> void:
	var temp: String = OS.get_temp_dir().path_join("embersong-take-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(temp) != OK:
		get_tree().quit(1)
		return
	var original: String = SaveManager.get_save_directory()
	SaveManager.configure_directory(temp)
	var fallback: bool = "--fallback" in OS.get_cmdline_user_args()
	Pixel.refresh_external_sprites(temp if fallback else Pixel.SPRITE_DIRECTORY)
	_court = Scene.instantiate() as Court
	_court._refresh_left = 60.0
	add_child(_court)
	_court.sentinel.set_physics_process(false)
	_court.wisp.set_physics_process(false)
	GameEvents.damage_number.connect(_number)
	GameEvents.perfect_parry.connect(_deflected)
	var correct: bool = true
	for tick: int in LEAD + DURATION + 6:
		_frame = tick - LEAD
		_choreograph()
		await get_tree().process_frame
		var pose: StringName = _court.player._visual_action
		if pose != _last_pose:
			_observed[pose] = true
			_last_pose = pose
			print("TAKE ", _frame, " ", pose, " ", _court.player.position.round(), " target ", _court.dummy.position.round())
		correct = correct and _court.player._sprite.texture.get_width() == (48 if fallback else 128)
	for pose: StringName in [&"idle", &"run", &"jump", &"glide", &"dive_slam", &"dash", &"parry", &"attack_1", &"attack_2", &"attack_3", &"skill_e", &"ult_q"]:
		if not _observed.has(pose):
			printerr("Missing take: ", pose)
			correct = false
	correct = correct and _parries == 1 and _heals == 2 and _court.player.state.outfit_id == Outfits.TRIAL_ID
	print("TAKE ", "48" if fallback else "128", " poses ", _observed.size(), " parry ", _parries, " heals ", _heals, " OK=", correct)
	SfxSynth.stop_bgm()
	await get_tree().create_timer(.52,true,false,true).timeout
	_court.queue_free()
	await get_tree().process_frame
	HitstopManager.clear()
	InputRouter.clear()
	SaveManager.configure_directory(original)
	var isolated := DirAccess.open(temp)
	for item: String in isolated.get_files():
		isolated.remove(item)
	DirAccess.remove_absolute(temp)
	get_tree().quit(0 if correct else 1)


func _choreograph() -> void:
	match _frame:
		53, 456, 707:
			_tap(KEY_J)
			_combo = true
		155, 409, 635:
			_tap(KEY_R)
		166:
			_key(KEY_D, true)
			_key(KEY_SPACE, true)
		174: _key(KEY_D, false)
		182: _key(KEY_SPACE, false)
		185: _key(KEY_SPACE, true)
		235:
			_key(KEY_SPACE, false)
			_key(KEY_S, true)
			_tap(KEY_J)
		242: _key(KEY_S, false)
		270: _fireball = _court.wisp.launch_wisp() as Projectile
		283: _key(KEY_D, true)
		301: _key(KEY_D, false)
		417, 693: _tap(KEY_H)
		427: _tap(KEY_E)
		542, 793: _tap(KEY_L)
		562, 811: _tap(KEY_G)
		573, 821: _tap(KEY_Q)
		645: _tap(KEY_C)
	if not _guard and is_instance_valid(_fireball) and _court.player.combat_center().distance_to(_fireball.global_position) < 28.0:
		_guard = true
		_tap(KEY_K)
	# Walk through recovery into the next attack as the dummy moves back.
	if _combo:
		if _court.player._attack_stage == 3:
			_combo = false
			_key(KEY_D, false)
			_advance = false
		elif _court.player._attack == null and _court.player._queued_stage in [2, 3]:
			_tap(KEY_J)
		elif not _advance and is_instance_valid(_court.player._strike):
			_key(KEY_D, true)
			_advance = true


func _number(where: Vector2, amount: float, kind: StringName) -> void:
	if kind == &"heal":
		_heals += 1
	print("EVENT ", _frame, " ", kind, " ", snappedf(amount, 0.01), " at ", where.round())


func _deflected() -> void:
	_parries += 1
