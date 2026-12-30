extends RefCounted

const Constants = preload("res://src/core/combat_constants.gd")
const CollisionLayers = preload("res://src/core/collision_layers.gd")
const FrameData = preload("res://src/core/frame_data.gd")
const CombatMath = preload("res://src/core/combat_math.gd")
const WeaponCatalog = preload("res://src/core/weapon_catalog.gd")
const OutfitCatalog = preload("res://src/core/outfit_catalog.gd")
const RunState = preload("res://src/core/run_state.gd")
const SaveService = preload("res://src/autoload/save_manager.gd")

var _assertions: int = 0
var _failures: Array[String] = []


func run(save_manager: SaveService) -> Dictionary:
	_assertions = 0
	_failures.clear()
	_check_frame_data()
	_check_catalogs()
	_check_combat_math()
	_check_run_state()
	_check_saves(save_manager)
	return {"assertions": _assertions, "failures": _failures.duplicate()}


func _check(condition: bool, label: String) -> void:
	_assertions += 1
	if not condition:
		_failures.append(label)


func _near(value: float, expected: float, label: String) -> void:
	_check(is_equal_approx(value, expected), "%s (expected %.5f, got %.5f)" % [label, expected, value])


func _check_frame_data() -> void:
	_check(Constants.PHYSICS_HZ == 60, "Combat runs at 60 Hz")
	_near(Constants.COYOTE_TIME * Constants.PHYSICS_HZ, 6.0, "Six-frame coyote window")
	_near(Constants.ACTION_BUFFER * Constants.PHYSICS_HZ, 9.0, "Nine-frame action buffer")
	_check(CollisionLayers.WORLD == 1 and CollisionLayers.INTERACTABLE == 256, "Layer bits 1 through 9")
	_check(FrameData.get_attack(1).total_frames() == 18, "Spear thrust 18 frames")
	_check(FrameData.get_attack(2).total_frames() == 22, "Spear sweep 22 frames")
	_check(FrameData.get_attack(3).total_frames() == 30, "Spear finisher 30 frames")
	_check(FrameData.get_dive().active == 6, "Dive impact has six active frames")
	_check(FrameData.get_parry().active == 11, "Parry eleven-frame active window")
	_near(Constants.PARRY_WINDOW, 11.0 / 60.0, "183 ms parry at 60 Hz")
	_check(FrameData.get_attack(0) == null, "Out-of-range ground combo is rejected")


func _check_catalogs() -> void:
	var spear: WeaponCatalog.Weapon = WeaponCatalog.get_weapon(WeaponCatalog.MAIN_ID)
	var umbrella: WeaponCatalog.Weapon = WeaponCatalog.get_weapon(WeaponCatalog.OFF_ID)
	_check(spear != null and spear.attack_count == 3 and spear.aerial != null, "Spear ground plus aerial data")
	_check(umbrella != null and umbrella.guard != null and umbrella.attack_count == 0, "Umbrella defensive slot")
	_check(WeaponCatalog.default_slots().size() == 2, "Two starting weapon slots")
	_check(WeaponCatalog.get_weapon(&"undefined") == null, "Unknown weapon rejected")
	var default_outfit: OutfitCatalog.Outfit = OutfitCatalog.get_outfit(OutfitCatalog.DEFAULT_ID)
	var trial: OutfitCatalog.Outfit = OutfitCatalog.get_outfit(OutfitCatalog.TRIAL_ID)
	_check(default_outfit.palette.size() == 8 and trial.palette.size() == 8, "Each outfit has eight palette slots")
	_check(default_outfit.palette[3] != trial.palette[3], "Trial outfit has a distinct coat")
	_check(default_outfit.bow_color != trial.bow_color, "Companion accessory changes palette")
	_check(default_outfit.afterimage_color != trial.afterimage_color, "Afterimage changes palette")
	_check(trial.training_trial and not default_outfit.training_trial, "Snow outfit is marked as a training trial")
	_check(OutfitCatalog.cycle(OutfitCatalog.cycle(trial.id)) == trial.id, "Outfit toggle round trip")
	_check(OutfitCatalog.get_outfit(&"undefined").id == default_outfit.id, "Invalid outfit falls back")


func _check_combat_math() -> void:
	_near(CombatMath.main_damage(10.0, false, false, false), 10.0, "Normal damage")
	_near(CombatMath.fire_damage(10.0, true, false), 14.5, "Empowered fire damage +45%")
	_near(CombatMath.fire_damage(10.0, false, true), 13.3, "Low health fire damage +33%")
	_near(CombatMath.fire_damage(10.0, true, true), 17.8, "Fire bonuses both apply")
	_near(CombatMath.main_damage(10.0, false, true, true), 16.0, "Critical damage 1.6x")
	_near(CombatMath.attack_speed(true), 1.12, "Low health attack speed +12%")
	_check(CombatMath.is_spear_critical(3, true, false), "Low health finisher is critical")
	_check(CombatMath.is_spear_critical(FrameData.DIVE_STAGE, true, false), "Low health dive is critical")
	_check(not CombatMath.is_spear_critical(2, true, false), "Low health sweep does not guarantee critical")
	_check(CombatMath.is_spear_critical(1, false, true), "Parry guarantees a critical")
	_near(CombatMath.ultimate_damage(50.0, true), 70.0, "Low health ultimate damage +40%")
	_near(CombatMath.ultimate_heal(100.0, 3, false), 24.0, "Normal ultimate counts actual hit targets")
	_near(CombatMath.ultimate_heal(100.0, 7, true), 80.0, "Low health heal doubles and caps at five targets")
	_near(CombatMath.wall_slam_damage(80.0, 189.99), 0.0, "Below-threshold wall collision")
	_near(CombatMath.wall_slam_damage(80.0, -190.0), 20.0, "Inclusive wall threshold and 25% damage")
	_near(Constants.WALL_SLAM_STUN, 1.0, "Wall slam stun one second")
	var blossom: CombatMath.Blossom = CombatMath.Blossom.new()
	for index: int in range(4):
		blossom.apply()
	_check(blossom.stacks == 3, "Blossom stack cap")
	_near(blossom.tick(1.49), 0.0, "Blossom does not pulse early")
	_near(blossom.tick(0.01), 9.0, "Blossom pulses per stack at 1.5 seconds")
	_near(blossom.tick(4.5), 27.0, "Blossom resolves all pulses through expiration")
	_check(blossom.stacks == 0, "Blossom expires at six seconds")
	blossom.apply()
	blossom.tick(1.0)
	blossom.apply()
	_near(blossom.tick(0.5), 6.0, "Applying another mark preserves pulse cadence")


func _check_run_state() -> void:
	var state: RunState = RunState.new()
	_check(state.activate_skill(), "Skill activation succeeds")
	_near(state.hp, 75.0, "Skill costs 25% of current HP")
	_near(state.rally, 0.0, "Skill costs create no Rally pool")
	_near(state.skill_left, 8.0, "Skill initial duration")
	_near(state.skill_cd, 12.0, "Skill cooldown")
	_check(not state.activate_skill(), "Skill cannot restart during cooldown")
	for index: int in range(9):
		state.on_kill()
	_near(state.skill_left, 12.0, "Skill kill extension capped at four seconds")
	state.tick(12.0)
	_check(not state.skill_active(), "Skill expires after duration")
	state.hp = 1.0
	_check(state.activate_skill(), "Skill can activate at one HP")
	_near(state.hp, 1.0, "Skill preserves one HP")
	state.reset()
	state.hp = 50.0
	_check(state.is_low_hp(), "Half-health passive inclusive threshold")
	state.hp = 50.01
	_check(not state.is_low_hp(), "Passive off just above half health")
	_near(state.receive_damage(20.0), 20.0, "Incoming damage removed")
	_near(state.rally, 20.0, "Lost HP displayed as orange Rally")
	_near(state.recover_rally(100.0), 14.0, "Rally caps recovery at 70%")
	_near(state.recover_rally(100.0), 0.0, "Rally pool is consumed")
	state.receive_damage(10.0)
	state.tick(2.8)
	_near(state.recover_rally(100.0), 0.0, "Rally expires after 2.8 seconds")
	state.parry_cd = 0.6
	state.perfect_parry()
	_near(state.energy, 20.0, "Parry adds 20 energy")
	_near(state.parry_cd, 0.0, "Parry resets its cooldown")
	_check(state.consume_parry_critical() and not state.consume_parry_critical(), "Parry critical consumed once")
	state.perfect_parry()
	state.tick(1.5)
	_check(not state.consume_parry_critical(), "Parry critical expires in 1.5 seconds")
	_near(state.activate_ultimate(1), -1.0, "Ultimate requires full energy")
	state.gain_energy(200.0)
	_near(state.energy, 100.0, "Energy caps at 100")
	state.hp = 45.0
	_near(state.activate_ultimate(1), 16.0, "Half-health cast heals 16% per target")
	_near(state.hp, 61.0, "Ultimate applies healing")
	_near(state.energy, 0.0, "Ultimate consumes full charge")


func _check_saves(save_manager: SaveService) -> void:
	var old_directory: String = save_manager.get_save_directory()
	var directory: String = "user://embersong_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	save_manager.configure_directory(directory)
	var meta_path: String = directory.path_join("slot_1_meta.json")
	var run_path: String = directory.path_join("slot_1_run.json")
	_check(not save_manager.has_run(1), "Empty slot cannot continue")
	var first_meta: Dictionary = save_manager.default_meta()
	first_meta["soul_crystals"] = 7
	first_meta["equipped_outfit"] = String(OutfitCatalog.TRIAL_ID)
	first_meta["achievements"] = {"first_parry": {"timestamp": 154, "progress": 1}}
	_check(save_manager.save_meta(1, first_meta) == OK, "Metadata first write")
	var first_run: Dictionary = save_manager.default_run()
	first_run["seed"] = -9223372036854775807
	first_run["room_id"] = "courtyard_east"
	first_run["explored_rooms"] = ["courtyard_east"]
	first_run["hp"] = 45.0
	_check(save_manager.save_run(1, first_run) == OK and save_manager.has_run(1), "Checkpoint first write")
	var read_run: Dictionary = save_manager.load_run(1)
	_check(read_run.get("seed") == "-9223372036854775807", "64-bit run seed survives JSON")
	_check(read_run.get("room_id") == "courtyard_east" and read_run.get("hp") == 45.0, "Run room and HP round trip")
	var read_meta: Dictionary = save_manager.load_meta(1)
	_check(read_meta.get("equipped_outfit") == String(OutfitCatalog.TRIAL_ID), "Equipped outfit persists")
	var achievements: Dictionary = read_meta.get("achievements", {}) as Dictionary
	_check(achievements.has("first_parry"), "Achievement record persists")
	var slot2_meta: Dictionary = save_manager.default_meta()
	slot2_meta["soul_crystals"] = 99
	_check(save_manager.save_meta(2, slot2_meta) == OK, "Second slot write")
	var slot3_run: Dictionary = save_manager.default_run()
	slot3_run["room_id"] = "separate_room"
	_check(save_manager.save_run(3, slot3_run) == OK, "Third slot write")
	_check(save_manager.load_meta(1).get("soul_crystals") == 7 and save_manager.load_meta(2).get("soul_crystals") == 99, "Metadata slots isolated")
	_check(not save_manager.has_run(2) and save_manager.load_run(3).get("room_id") == "separate_room", "Checkpoint slots isolated")
	_check(save_manager.load_meta(3).get("soul_crystals") == 0, "Checkpoint cannot overwrite metadata")

	first_meta["soul_crystals"] = 11
	first_run["hp"] = 31.0
	_check(save_manager.save_meta(1, first_meta) == OK and FileAccess.file_exists(meta_path + ".bak"), "Metadata backup rotated")
	_check(save_manager.save_run(1, first_run) == OK and FileAccess.file_exists(run_path + ".bak"), "Checkpoint backup rotated")
	_check(save_manager.load_meta(1).get("soul_crystals") == 11, "Atomic rename replaces current metadata")
	_check(save_manager.load_run(1).get("hp") == 31.0, "Atomic rename replaces current run")
	_check(_write_raw(meta_path, "{ damaged metadata"), "Metadata corruption fixture")
	_check(_write_raw(run_path, "{\"schema_version\":999}"), "Run version fixture")
	var meta_before_future: String = FileAccess.get_file_as_string(meta_path)
	var meta_bak_before_future: String = FileAccess.get_file_as_string(meta_path + ".bak")
	var run_before_future: String = FileAccess.get_file_as_string(run_path)
	var run_bak_before_future: String = FileAccess.get_file_as_string(run_path + ".bak")
	_check(save_manager.load_meta(1).get("soul_crystals") == 7, "Corrupt metadata read-only fallback from backup")
	_check(save_manager.load_run(1).get("hp") == 45.0, "Unsupported run schema read-only fallback from backup")
	_check(FileAccess.get_file_as_string(run_path) == run_before_future and FileAccess.get_file_as_string(meta_path) == meta_before_future, "Future slot inspection preserves all primaries without auto-repair")
	_check(save_manager.save_run(1, first_run) == ERR_FILE_UNRECOGNIZED, "Older build cannot overwrite a newer save")
	first_meta["soul_crystals"] = 42
	_check(save_manager.save_meta(1, first_meta) == ERR_FILE_UNRECOGNIZED
		and FileAccess.get_file_as_string(meta_path) == meta_before_future
		and FileAccess.get_file_as_string(meta_path + ".bak") == meta_bak_before_future
		and FileAccess.get_file_as_string(run_path) == run_before_future
		and FileAccess.get_file_as_string(run_path + ".bak") == run_bak_before_future,
		"Future run rejects cross-layer metadata write and preserves all four files")
	# Separate non-future slot verifies write-after-corruption and backup preservation.
	var slot2_meta_path: String = directory.path_join("slot_2_meta.json")
	slot2_meta["soul_crystals"] = 105
	_check(save_manager.save_meta(2, slot2_meta) == OK and FileAccess.file_exists(slot2_meta_path + ".bak"), "Non-future slot rotates metadata backup")
	_check(_write_raw(slot2_meta_path, "{}"), "Non-future corruption fixture")
	slot2_meta["soul_crystals"] = 142
	_check(save_manager.save_meta(2, slot2_meta) == OK, "Write after corruption succeeds on non-future slot")
	_check(_write_raw(slot2_meta_path, "{}"), "Post-write corruption fixture")
	_check(save_manager.load_meta(2).get("soul_crystals") == 99, "Invalid primary never overwrites good backup")
	first_meta["schema_version"] = 999
	_check(save_manager.save_meta(1, first_meta) == ERR_INVALID_PARAMETER, "Future metadata schema rejected on write")
	_check(save_manager.save_run(4, save_manager.default_run()) == ERR_INVALID_PARAMETER, "Invalid slot rejected")
	_check(save_manager.clear_run(1) == ERR_FILE_UNRECOGNIZED and FileAccess.get_file_as_string(run_path).contains("999"), "Death cannot remove a checkpoint from a future version")
	_check(_write_raw(run_path, "{ damaged run"), "Run corruption fixture")
	_check(save_manager.load_run(1).get("hp") == 45.0 and FileAccess.get_file_as_string(run_path).contains("courtyard_east"), "Broken run restored and repaired from .bak")
	var invalid_meta: Dictionary = save_manager.default_meta()
	invalid_meta["meta_upgrades"]["flask_limit"] = 5
	_check(save_manager.save_meta(1, invalid_meta) == ERR_INVALID_PARAMETER, "Reject invalid upgrade range")
	invalid_meta = save_manager.default_meta()
	invalid_meta["lifetime_stats"]["kills"] = "broken"
	_check(save_manager.save_meta(1, invalid_meta) == ERR_INVALID_PARAMETER, "Reject invalid nested statistic")
	invalid_meta = save_manager.default_meta()
	invalid_meta["achievements"]["broken"] = {"progress": -1}
	_check(save_manager.save_meta(1, invalid_meta) == ERR_INVALID_PARAMETER, "Reject incomplete achievements")
	_check(save_manager.load_meta(1).get("soul_crystals") == 7, "Failed validation preserves good data")
	var clean: bool = true
	for filename: String in DirAccess.get_files_at(directory):
		clean = clean and not filename.ends_with(".tmp")
	_check(clean, "Successful writes and restores leave no temp files")
	_check(save_manager.clear_run(1) == OK and not FileAccess.file_exists(run_path + ".bak"), "Clearing run also clears its backup")
	_check(not save_manager.has_run(1) and save_manager.has_run(3), "Run clear stays within selected slot")
	_check(save_manager.load_meta(1).get("soul_crystals") == 7, "Run clear preserves metadata")
	save_manager.configure_directory(old_directory)
	for file: String in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)


func _write_raw(path: String, payload: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(payload)
	file.close()
	return true
