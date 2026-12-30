extends Node

const WeaponCatalog = preload("res://src/core/weapon_catalog.gd")
const OutfitCatalog = preload("res://src/core/outfit_catalog.gd")
const Expedition = preload("res://src/core/dungeon_run.gd")

const DEFAULT_DIRECTORY: String = "user://saves"
const SCHEMA_VERSION: int = 1
const FIRST_SLOT: int = 1
const LAST_SLOT: int = 3
const META: StringName = &"meta"
const RUN: StringName = &"run"

var _save_directory: String = DEFAULT_DIRECTORY


func configure_directory(path: String) -> void:
	_save_directory = path if not path.is_empty() else DEFAULT_DIRECTORY


func get_save_directory() -> String:
	return _save_directory


func default_meta() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"unlocked_weapons": [String(WeaponCatalog.MAIN_ID), String(WeaponCatalog.OFF_ID)],
		"unlocked_outfits": [String(OutfitCatalog.DEFAULT_ID)],
		"equipped_outfit": String(OutfitCatalog.DEFAULT_ID),
		"achievements": {},
		"meta_upgrades": {
			"flask_limit": 1,
			"starting_coins": 0,
			"retained_coin_fraction": 0.0,
			"random_starting_weapon": false,
			"shop_rerolls": 0,
		},
		"soul_crystals": 0,
		"discovered_lore": [],
		"highest_heat": 0,
		"lifetime_stats": {
			"runs": 0, "clears": 0, "kills": 0, "perfect_parries": 0, "best_clear_seconds": 0.0,
		},
	}


func default_run() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"seed": "0",
		"room_map": {},
		"room_id": "",
		"explored_rooms": [],
		"hp": 100.0,
		"flasks_remaining": 1,
		"weapons": [String(WeaponCatalog.MAIN_ID), String(WeaponCatalog.OFF_ID)],
		"skills": [],
		"relics": [],
		"coins": 0,
		"curse": 0,
		"elapsed_seconds": 0.0,
	}


func load_meta(slot: int) -> Dictionary:
	var data: Dictionary = _load(slot, META)
	return default_meta() if data.is_empty() else data


func save_meta(slot: int, data: Dictionary) -> Error:
	return _save(slot, META, data)


func load_run(slot: int) -> Dictionary:
	return _load(slot, RUN)


func save_run(slot: int, data: Dictionary) -> Error:
	var normalized: Dictionary = data.duplicate(true)
	# JSON numbers pass through a double on read. Store full 64-bit seeds as strings.
	if normalized.get("seed") is int:
		normalized["seed"] = str(normalized["seed"])
	return _save(slot, RUN, normalized)


func has_run(slot: int) -> bool:
	return not _peek(slot, RUN).is_empty()


func is_slot_protected(slot: int) -> bool:
	return has_newer_save(slot) or has_unreadable_save(slot)


func _has_future_layer(slot: int, layer: StringName) -> bool:
	if not _valid_slot(slot):
		return false
	var path: String = _layer_path(slot, layer)
	return _future_schema(_read_json(path)) or _future_schema(_read_json(path + ".bak"))


func has_newer_save(slot: int) -> bool:
	# A valid older backup can be inspected without being able to write
	# either layer. Avoid starting a game that can never be settled.
	return _has_future_layer(slot, META) or _has_future_layer(slot, RUN)


func has_layer_files(slot: int, layer: StringName) -> bool:
	if not _valid_slot(slot):
		return false
	var path: String = _layer_path(slot, layer)
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


func has_unreadable_layer(slot: int, layer: StringName) -> bool:
	if not has_layer_files(slot, layer) or has_newer_save(slot):
		return false
	var path: String = _layer_path(slot, layer)
	return not _valid_schema(_read_json(path), layer) and not _valid_schema(_read_json(path + ".bak"), layer)


func has_unreadable_save(slot: int) -> bool:
	return has_unreadable_layer(slot, RUN) or has_unreadable_layer(slot, META)


func _is_settled_data(run_data: Dictionary, meta_data: Dictionary) -> bool:
	return (
		not run_data.is_empty()
		and run_data.get("mode") == Expedition.MODE
		and not String(run_data.get("run_id", "")).is_empty()
		and run_data.get("run_id") == meta_data.get("settled_run")
	)


func slot_state(slot: int) -> StringName:
	if not _valid_slot(slot):
		return &"empty"
	if has_newer_save(slot):
		return &"future"
	if has_unreadable_save(slot):
		return &"corrupted"
	var run_data: Dictionary = _peek(slot, RUN)
	if run_data.is_empty():
		return &"empty"
	var meta_data: Dictionary = _peek(slot, META)
	if _is_settled_data(run_data, meta_data):
		return &"empty"
	return &"playable"


func clear_unreadable_slot(slot: int) -> Error:
	# Only callable after explicit player opt-in; never deletes future versions.
	if not _valid_slot(slot):
		return ERR_INVALID_PARAMETER
	if has_newer_save(slot):
		return ERR_FILE_UNRECOGNIZED
	for layer: StringName in [RUN, META]:
		if has_unreadable_layer(slot, layer):
			var path: String = _layer_path(slot, layer)
			for candidate: String in [path + ".bak", path]:
				if FileAccess.file_exists(candidate):
					var err: Error = DirAccess.remove_absolute(candidate)
					if err != OK:
						return err
	return OK


func settle(slot: int, run: Expedition, cleared: bool) -> Error:
	# Write the award and its receipt together, *then* remove the checkpoint.
	# If deletion is interrupted, retrying never pays out the run twice.
	if not _valid_slot(slot) or run == null:
		return ERR_INVALID_PARAMETER
	if has_newer_save(slot) or has_unreadable_save(slot):
		return ERR_FILE_UNRECOGNIZED
	var checkpoint: Dictionary = load_run(slot)
	var meta: Dictionary = load_meta(slot)
	var paid: bool = meta.get("settled_run", "") == run.run_id and not run.run_id.is_empty()
	if checkpoint.is_empty() and paid:
		return OK
	if checkpoint.get("run_id") != run.run_id or run.run_id.is_empty():
		return ERR_ALREADY_IN_USE
	if not paid:
		var stats: Dictionary = meta.lifetime_stats
		stats.runs = int(stats.runs) + 1
		stats.kills = int(stats.kills) + run.kills
		stats.perfect_parries = int(stats.perfect_parries) + run.parries
		if cleared:
			stats.clears = int(stats.clears) + 1
			if stats.best_clear_seconds == 0 or run.elapsed < stats.best_clear_seconds:
				stats.best_clear_seconds = run.elapsed
		meta.soul_crystals = int(meta.soul_crystals) + run.state.crystals
		meta["settled_run"] = run.run_id
		var result: Error = save_meta(slot, meta)
		if result != OK:
			return result
	return clear_run(slot)


func playable_run(slot: int) -> Dictionary:
	var data: Dictionary = load_run(slot)
	if _is_settled_data(data, load_meta(slot)):
		# A previous terminal write succeeded but shutdown preceded deletion.
		# Never remove or rotate any files on a protected slot.
		if not is_slot_protected(slot):
			clear_run(slot)
		return {}
	return data


func clear_run(slot: int) -> Error:
	if not _valid_slot(slot):
		return ERR_INVALID_PARAMETER
	if has_newer_save(slot) or has_unreadable_save(slot):
		return ERR_FILE_UNRECOGNIZED
	var path: String = _layer_path(slot, RUN)
	# Removing the backup first avoids exposing a deleted checkpoint on a later load.
	for candidate: String in [path + ".bak", path]:
		if FileAccess.file_exists(candidate):
			var result: Error = DirAccess.remove_absolute(candidate)
			if result != OK:
				return result
	return OK


func _layer_path(slot: int, layer: StringName) -> String:
	return _save_directory.path_join("slot_%d_%s.json" % [slot, layer])


func _valid_slot(slot: int) -> bool:
	return slot >= FIRST_SLOT and slot <= LAST_SLOT


func _peek(slot: int, layer: StringName) -> Dictionary:
	if not _valid_slot(slot):
		return {}
	var path: String = _layer_path(slot, layer)
	var current: Dictionary = _read_json(path)
	if _valid_schema(current, layer):
		return current
	var backup: Dictionary = _read_json(path + ".bak")
	if _valid_schema(backup, layer):
		return backup
	return {}


func _load(slot: int, layer: StringName) -> Dictionary:
	if not _valid_slot(slot):
		return {}
	var path: String = _layer_path(slot, layer)
	var current: Dictionary = _read_json(path)
	if _valid_schema(current, layer):
		return current
	var backup: Dictionary = _read_json(path + ".bak")
	if not _valid_schema(backup, layer):
		return {}
	# A future version or unreadable layer locks the entire slot read-only.
	# Still return a valid backup for display/inspection without mutating disk
	# or emitting a misleading recovery signal.
	if has_newer_save(slot) or has_unreadable_save(slot):
		return backup
	if _atomic_write(path, JSON.stringify(backup, "\t", true, true)) == OK:
		_emit(&"save_recovered", slot, layer)
	return backup


func _save(slot: int, layer: StringName, data: Dictionary) -> Error:
	if not _valid_slot(slot) or not _valid_schema(data, layer):
		return ERR_INVALID_PARAMETER
	if has_newer_save(slot) or has_unreadable_save(slot):
		return ERR_FILE_UNRECOGNIZED
	var result: Error = DirAccess.make_dir_recursive_absolute(_save_directory)
	if result != OK:
		return result
	var path: String = _layer_path(slot, layer)
	var current: Dictionary = _read_json(path)
	if _valid_schema(current, layer):
		# Rotate only a valid primary into the recovery file.
		result = _atomic_write(path + ".bak", JSON.stringify(current, "\t", true, true))
		if result != OK:
			return result
	result = _atomic_write(path, JSON.stringify(data, "\t", true, true))
	if result == OK:
		_emit(&"save_completed", slot, layer)
	return result


func _atomic_write(path: String, payload: String) -> Error:
	var temporary: String = "%s.%d.%d.tmp" % [path, OS.get_process_id(), Time.get_ticks_usec()]
	var file: FileAccess = FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(payload)
	file.flush()
	var result: Error = file.get_error()
	file.close()
	if result == OK:
		result = DirAccess.rename_absolute(temporary, path)
	if result != OK and FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(temporary)
	return result


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parser: JSON = JSON.new()
	var result: Error = parser.parse(file.get_as_text())
	file.close()
	if result != OK or not parser.data is Dictionary:
		return {}
	return parser.data as Dictionary


func _future_schema(data: Dictionary) -> bool:
	var version: Variant = data.get("schema_version")
	var expedition: Variant = data.get("expedition_version")
	if _nonnegative_number(expedition) and float(expedition) > Expedition.VERSION:
		return true
	# Layouts are versioned independently of the save envelope. Never repair
	# a newer map in place with a playable backup from an older game.
	var layout: Variant = data.get("layout_version")
	if _nonnegative_number(layout) and float(layout) > Expedition.Generator.CURRENT:
		return true
	return _nonnegative_number(version) and float(version) > float(SCHEMA_VERSION)


func _valid_schema(data: Dictionary, layer: StringName) -> bool:
	var version: Variant = data.get("schema_version")
	if not _nonnegative_number(version) or float(version) != float(SCHEMA_VERSION):
		return false
	if layer == META:
		return (
			_string_array(data.get("unlocked_weapons")) and _string_array(data.get("unlocked_outfits"))
			and data.get("equipped_outfit") is String and _valid_achievements(data.get("achievements"))
			and _valid_upgrades(data.get("meta_upgrades")) and _counter(data.get("soul_crystals"))
			and _string_array(data.get("discovered_lore")) and _counter(data.get("highest_heat"))
			and float(data["highest_heat"]) <= 2.0 and _valid_stats(data.get("lifetime_stats"))
		)
	if data.has("mode") or data.has("expedition_version") or data.has("run_id"):
		return Expedition.valid_data(data)
	var seed: Variant = data.get("seed")
	return (
		seed is String and String(seed).is_valid_int()
		and data.get("room_map") is Dictionary and data.get("room_id") is String
		and _string_array(data.get("explored_rooms")) and _nonnegative_number(data.get("hp"))
		and _counter(data.get("flasks_remaining")) and _string_array(data.get("weapons"))
		and _string_array(data.get("skills")) and _string_array(data.get("relics"))
		and _counter(data.get("coins")) and _counter(data.get("curse"))
		and _nonnegative_number(data.get("elapsed_seconds"))
	)


func _valid_stats(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var stats: Dictionary = value
	for key: String in ["runs", "clears", "kills", "perfect_parries"]:
		if not _counter(stats.get(key)):
			return false
	return _nonnegative_number(stats.get("best_clear_seconds"))


func _valid_upgrades(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var upgrades: Dictionary = value
	var limit: Variant = upgrades.get("flask_limit")
	var retained: Variant = upgrades.get("retained_coin_fraction")
	return (
		_counter(limit) and float(limit) >= 1 and float(limit) <= 4
		and _nonnegative_number(retained) and float(retained) <= 1.0
		and _counter(upgrades.get("starting_coins")) and _counter(upgrades.get("shop_rerolls"))
		and upgrades.get("random_starting_weapon") is bool
	)


func _valid_achievements(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for record: Variant in (value as Dictionary).values():
		if not record is Dictionary:
			return false
		var fields: Dictionary = record
		if not _nonnegative_number(fields.get("timestamp")) or not _counter(fields.get("progress")):
			return false
	return true


func _counter(value: Variant) -> bool:
	return _nonnegative_number(value) and float(value) == floorf(float(value))


func _nonnegative_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value) >= 0.0


func _string_array(value: Variant) -> bool:
	if not value is Array:
		return false
	for item: Variant in value as Array:
		if not item is String:
			return false
	return true


func _emit(event: StringName, slot: int, layer: StringName) -> void:
	var bus: Node = get_node_or_null("/root/GameEvents") if is_inside_tree() else null
	if bus != null and bus.has_signal(event):
		bus.emit_signal(event, slot, layer)
