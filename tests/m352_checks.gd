extends "res://tests/m2_suite.gd"
## M3.5.2 formal regression suite covering:
## P0 unified save protection (4-file byte preservation across Title/Courtyard/Embersong/SaveManager),
## P1 Layout v3 required fields & .bak fallback, projectile snapshot validation,
## P1 Elite chest 7-stage synergy preservation, P1 solid-geometry-aware reachability verifier,
## P2 Reforge & general FieldMenu layout bounds across 1280x720 and narrow viewports.

const App = preload("res://src/world/embersong.gd")
const Scene = preload("res://src/world/embersong.tscn")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const Wisp = preload("res://src/entities/projectiles/wisp_projectile.gd")
const GadgetShot = preload("res://src/entities/projectiles/gadget_projectile.gd")
const UiType = preload("res://src/ui/ui_type.gd")

var _recovered_events: int = 0


func exercise() -> bool:
	GameEvents.save_recovered.connect(_on_save_recovered)
	await _p0_future_and_corrupt_matrix()
	await _p0_corrupt_meta_with_valid_run_dialog()
	await _p0_settled_interrupted_training_save()
	await _p0_healthy_and_recoverable_controls()
	await _p1_v3_required_fields_and_fallback()
	await _p1_projectile_snapshot_validation_and_combat()
	await _p1_elite_chest_seven_stage_synergies()
	await _p1_solid_geometry_reachability_and_climb()
	await _p2_reforge_and_general_modal_bounds()
	if GameEvents.save_recovered.is_connected(_on_save_recovered):
		GameEvents.save_recovered.disconnect(_on_save_recovered)
	return true


func _on_save_recovered(_slot: int, _layer: StringName) -> void:
	_recovered_events += 1


func _clear_temp_files() -> void:
	for name: String in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(name))


func _write_raw(filename: String, text: String) -> void:
	var f := FileAccess.open(temp.path_join(filename), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _slot_files(slot: int) -> Array[String]:
	return [
		"slot_%d_meta.json" % slot,
		"slot_%d_meta.json.bak" % slot,
		"slot_%d_run.json" % slot,
		"slot_%d_run.json.bak" % slot,
	]


func _snapshot_slot(slot: int) -> Dictionary:
	var snap: Dictionary = {}
	for fname: String in _slot_files(slot):
		var path: String = temp.path_join(fname)
		if FileAccess.file_exists(path):
			snap[fname] = FileAccess.get_file_as_bytes(path)
		else:
			snap[fname] = null
	return snap


func _slot_unchanged(before: Dictionary, slot: int) -> bool:
	var after: Dictionary = _snapshot_slot(slot)
	for fname: String in _slot_files(slot):
		var a: Variant = before.get(fname)
		var b: Variant = after.get(fname)
		if (a == null) != (b == null):
			return false
		if a != null and (a as PackedByteArray) != (b as PackedByteArray):
			return false
	return true


func _spawn_app() -> App:
	var app := Scene.instantiate() as App
	app.layout_version = Gen.CURRENT
	app.fixed_seed = "7726"
	add_child(app)
	return app


func _p0_future_and_corrupt_matrix() -> void:
	var dummy_run := Run.new()
	dummy_run.start(7726, {}, Gen.CURRENT)
	var valid_meta: Dictionary = SaveManager.default_meta()
	valid_meta["soul_crystals"] = 219
	var valid_meta_text: String = JSON.stringify(valid_meta, "\t", true, true)
	var valid_run_text: String = JSON.stringify(dummy_run.serialize(), "\t", true, true)
	var future_cases: Array[Dictionary] = [
		{"name": "future_meta_schema", "files": {"slot_1_meta.json": "{\"schema_version\":999}", "slot_1_run.json": valid_run_text}},
		{"name": "future_meta_bak", "files": {"slot_1_meta.json": valid_meta_text, "slot_1_meta.json.bak": "{\"schema_version\":999}", "slot_1_run.json": valid_run_text}},
		{"name": "future_run_schema", "files": {"slot_1_meta.json": valid_meta_text, "slot_1_run.json": "{\"schema_version\":999}"}},
		{"name": "future_run_exp_bak", "files": {"slot_1_meta.json": valid_meta_text, "slot_1_run.json": valid_run_text, "slot_1_run.json.bak": "{\"schema_version\":1,\"mode\":\"wuwang\",\"expedition_version\":99}"}},
		{"name": "future_run_layout_auto", "files": {"slot_1_meta.json": "{damaged", "slot_1_meta.json.bak": valid_meta_text, "slot_1_run.json": "{\"schema_version\":1,\"mode\":\"wuwang\",\"expedition_version\":2,\"layout_version\":99}"}},
	]
	for entry: Dictionary in future_cases:
		_clear_temp_files()
		for fname: String in (entry.files as Dictionary):
			_write_raw(fname, String(entry.files[fname]))
		var before: Dictionary = _snapshot_slot(1)
		_recovered_events = 0
		var app := _spawn_app()
		var after_title_ok: bool = _slot_unchanged(before, 1) and _recovered_events == 0
		_check(SaveManager.slot_state(1) == &"future" and after_title_ok,
			entry.name + " locks slot read-only with 0 writes/recovery signals on title")
		# Read-only inspection of valid backup still works for display without mutating disk
		if entry.name == "future_run_layout_auto":
			_check(int(SaveManager.load_meta(1).get("soul_crystals", 0)) == 219 and _slot_unchanged(before, 1) and _recovered_events == 0,
				"future_run_layout_auto reads valid meta.bak without disk repair or save_recovered signal")
		# Enter TrainingCourtyard and fire C, F, parry, kill, death, return, switch slots, restart
		app._select(2)
		await _ticks(2)
		var outfit_before: StringName = app.practice.player.state.outfit_id
		_key(KEY_C)
		await _ticks(2)
		_check(app.practice.player.state.outfit_id != outfit_before, entry.name + " allows temporary outfit try-on in practice")
		_check(app.practice.save_checkpoint() == ERR_FILE_UNRECOGNIZED, entry.name + " practice F checkpoint rejected")
		GameEvents.perfect_parry.emit()
		GameEvents.enemy_defeated.emit(&"dummy")
		GameEvents.player_defeated.emit()
		await _ticks(2)
		_check(SaveManager.save_meta(1, valid_meta) == ERR_FILE_UNRECOGNIZED
			and SaveManager.save_run(1, dummy_run.serialize()) == ERR_FILE_UNRECOGNIZED
			and SaveManager.clear_run(1) == ERR_FILE_UNRECOGNIZED
			and SaveManager.clear_unreadable_slot(1) == ERR_FILE_UNRECOGNIZED
			and SaveManager.settle(1, dummy_run, true) == ERR_FILE_UNRECOGNIZED,
			entry.name + " rejects all direct SaveManager writes/clears/settlements")
		var bad_meta: Dictionary = SaveManager.default_meta()
		bad_meta["schema_version"] = 999
		_check(SaveManager.save_meta(1, bad_meta) == ERR_INVALID_PARAMETER and SaveManager.save_run(4, SaveManager.default_run()) == ERR_INVALID_PARAMETER,
			entry.name + " preserves ERR_INVALID_PARAMETER validation")
		app._home()
		_key(KEY_RIGHT)
		_key(KEY_LEFT)
		app.free()
		await get_tree().process_frame
		_check(_slot_unchanged(before, 1) and _recovered_events == 0,
			entry.name + " preserves all 4 files (existence & exact bytes) after full lifecycle")

	# Corrupted layer without valid backup: corrupt_meta, broken_run, corrupt_meta_bak_only, double_corrupt_meta
	var corrupt_cases: Array[Dictionary] = [
		{"name": "corrupt_meta_only", "files": {"slot_1_meta.json": "{damaged"}},
		{"name": "corrupt_meta_bak_only", "files": {"slot_1_meta.json.bak": "{damaged"}},
		{"name": "double_corrupt_meta", "files": {"slot_1_meta.json": "{bad1", "slot_1_meta.json.bak": "{bad2"}},
		{"name": "broken_run_with_healthy_meta", "files": {"slot_1_meta.json": valid_meta_text, "slot_1_run.json": "{damaged"}},
	]
	for entry: Dictionary in corrupt_cases:
		_clear_temp_files()
		for fname: String in (entry.files as Dictionary):
			_write_raw(fname, String(entry.files[fname]))
		var before: Dictionary = _snapshot_slot(1)
		_recovered_events = 0
		var app := _spawn_app()
		_check(SaveManager.slot_state(1) == &"corrupted" and not app.title.can_continue() and _slot_unchanged(before, 1),
			entry.name + " reports corrupted and preserves all 4 files on title")
		app._select(2)
		await _ticks(2)
		var outfit_before: StringName = app.practice.player.state.outfit_id
		_key(KEY_C)
		await _ticks(2)
		_check(app.practice.player.state.outfit_id != outfit_before, entry.name + " allows temporary try-on on C")
		_check(app.practice.save_checkpoint() == ERR_FILE_UNRECOGNIZED, entry.name + " practice F refuses overwrite")
		GameEvents.perfect_parry.emit()
		GameEvents.enemy_defeated.emit(&"dummy")
		GameEvents.player_defeated.emit()
		await _ticks(2)
		_check(SaveManager.save_meta(1, valid_meta) == ERR_FILE_UNRECOGNIZED
			and SaveManager.save_run(1, dummy_run.serialize()) == ERR_FILE_UNRECOGNIZED
			and SaveManager.clear_run(1) == ERR_FILE_UNRECOGNIZED
			and SaveManager.settle(1, dummy_run, true) == ERR_FILE_UNRECOGNIZED,
			entry.name + " blocks save/clear/settle without overwriting memory defaults")
		app.free()
		await get_tree().process_frame
		_check(_slot_unchanged(before, 1) and _recovered_events == 0,
			entry.name + " leaves all 4 files byte-identical with no spurious .bak created")


func _p0_corrupt_meta_with_valid_run_dialog() -> void:
	_clear_temp_files()
	var valid_run := Run.new()
	valid_run.start(7726, {}, Gen.CURRENT)
	valid_run.state.coins = 77
	var run_text: String = JSON.stringify(valid_run.serialize(), "\t", true, true)
	_write_raw("slot_1_meta.json", "{damaged")
	_write_raw("slot_1_run.json", run_text)
	var before: Dictionary = _snapshot_slot(1)
	var app := _spawn_app()
	_check(SaveManager.slot_state(1) == &"corrupted" and not app.title.can_continue(),
		"corrupt meta + valid run reports corrupted before player opt-in")
	# 1. Clicking New Run -> Option 2 clears ONLY corrupt meta, then asks explicit overwrite confirmation (does NOT silently replace valid run!)
	app._select(1)
	_check(app.menu.visible and app.dungeon == null, "corrupt meta + valid run opens protection dialog on New Run")
	app._respond(2)
	_check(not FileAccess.file_exists(temp.path_join("slot_1_meta.json"))
		and FileAccess.get_file_as_string(temp.path_join("slot_1_run.json")) == run_text
		and app.dungeon == null and app.menu.visible,
		"clearing corrupt meta preserves valid run and asks explicit confirmation before New Run")
	# Cancel overwrite confirmation -> valid run still completely untouched & playable!
	app._respond(0)
	_check(SaveManager.slot_state(1) == &"playable" and app.title.can_continue()
		and FileAccess.get_file_as_string(temp.path_join("slot_1_run.json")) == run_text,
		"cancelling overwrite after clearing corrupt meta keeps valid run playable verbatim")
	# 2. Clicking Continue on corrupt meta + valid run -> Option 2 clears corrupt meta and offers to resume preserved run!
	_write_raw("slot_1_meta.json", "{damaged")
	app.title.reload_slot(1)
	app._select(0)
	app._respond(2)
	_check(app.menu.visible and app.dungeon == null and FileAccess.get_file_as_string(temp.path_join("slot_1_run.json")) == run_text,
		"clearing corrupt meta from Continue keeps valid run intact and prompts to resume")
	app._respond(0)
	await _ticks(2)
	_check(app.dungeon != null and app.dungeon.run.state.coins == 77,
		"resuming preserved run after clearing corrupt meta restores exact progress")
	app.free()
	await get_tree().process_frame
	# 3. Real mouse-click & keyboard TitleScreen flow for corrupt_meta + valid_run:
	# Continue click is disabled -> New Run click -> Key 3 (clear bad meta only) -> Key 1 (keep valid run) -> Continue click resumes exact run_id & 77 coins!
	_write_raw("slot_1_meta.json", "{damaged")
	_write_raw("slot_1_run.json", run_text)
	app = _spawn_app()
	await _ticks(1)
	_tap(app.title.item_rect(0).get_center())
	await _ticks(1)
	_check(not app.menu.visible and app.dungeon == null,
		"real click on disabled Continue does not bypass corrupted protection")
	_tap(app.title.item_rect(1).get_center())
	await _ticks(1)
	_check(app.menu.visible and app._dialog == &"corrupted",
		"real click on New Run opens corrupted protection dialog")
	_key(KEY_3)
	await _ticks(1)
	_check(app.menu.visible and app._dialog == &"overwrite" and app.dungeon == null
		and FileAccess.get_file_as_string(temp.path_join("slot_1_run.json")) == run_text,
		"real Key 3 clears only corrupt meta and prompts overwrite confirmation without touching valid run")
	_key(KEY_1)
	await _ticks(1)
	_check(not app.menu.visible and app.title.can_continue(),
		"real Key 1 preserves valid run and enables Continue on TitleScreen")
	_tap(app.title.item_rect(0).get_center())
	await _ticks(2)
	_check(app.dungeon != null and app.dungeon.run.run_id == valid_run.run_id and app.dungeon.run.state.coins == 77,
		"real click on Continue resumes exact preserved run_id and 77 coins")
	app.free()
	await get_tree().process_frame
	_check(before.get("slot_1_run.json") != null, "corrupt-meta + valid-run scenario verified end to end")


func _p0_settled_interrupted_training_save() -> void:
	for kind: String in ["empty", "live", "settled", "settled_future"]:
		_clear_temp_files()
		var trip := Run.new()
		trip.start(7726, {}, Gen.CURRENT)
		trip.state.coins = 77
		var meta: Dictionary = SaveManager.default_meta()
		meta["soul_crystals"] = 101
		meta["lifetime_stats"]["runs"] = 4
		if kind != "empty":
			_check(SaveManager.save_run(1, trip.serialize()) == OK, kind + " seeds run file")
		if kind in ["settled", "settled_future"]:
			meta["settled_run"] = trip.run_id
		_check(SaveManager.save_meta(1, meta) == OK, kind + " seeds meta file")
		if kind == "settled_future":
			_write_raw("slot_1_meta.json.bak", "{\"schema_version\":999}")
		var before: Dictionary = _snapshot_slot(1)
		var app := _spawn_app()
		await _ticks(1)
		if kind == "settled":
			# TitleScreen stays strictly read-only even for stale settled runs!
			_check(app.title.slot_status == &"empty" and not app.title.can_continue() and _slot_unchanged(before, 1),
				"settled-but-undeleted run displays empty on TitleScreen without mutating disk on boot")
		elif kind == "settled_future":
			_check(app.title.slot_status == &"future" and _slot_unchanged(before, 1),
				"settled run with future meta backup stays read-only future")
		_tap(app.title.item_rect(2).get_center())
		await _ticks(2)
		_check(app.practice != null, kind + " enters TrainingCourtyard from real Title click")
		_key(KEY_F)
		await _ticks(2)
		var next_err: Error = app.practice.save_checkpoint()
		var saved_run: Dictionary = SaveManager.load_run(1)
		var saved_meta: Dictionary = SaveManager.load_meta(1)
		match kind:
			"empty":
				_check(saved_run.get("room_id", "") == "training_courtyard" and next_err == OK
					and int(saved_meta.soul_crystals) == 101 and int(saved_meta.lifetime_stats.runs) == 4,
					"empty slot practice F saves training_courtyard cleanly")
			"live":
				_check(saved_run.get("room_id", "") == "r0" and saved_run.get("run_id", "") == trip.run_id
					and next_err == ERR_ALREADY_IN_USE and int(saved_meta.soul_crystals) == 101,
					"live unsettled dungeon run stays protected from practice F")
			"settled":
				_check(saved_run.get("room_id", "") == "training_courtyard" and saved_run.get("run_id", "") != trip.run_id
					and next_err == OK and int(saved_meta.soul_crystals) == 101 and int(saved_meta.lifetime_stats.runs) == 4,
					"interrupted-settlement slot lets practice F save training_courtyard without double payout")
			"settled_future":
				_check(next_err == ERR_FILE_UNRECOGNIZED and _slot_unchanged(before, 1),
					"settled run on future-protected slot preserves all 4 files byte-identical")
		app.free()
		await get_tree().process_frame


func _p0_healthy_and_recoverable_controls() -> void:
	# 1. Healthy slot: C, parry, kill, F, death all work normally
	_clear_temp_files()
	var meta: Dictionary = SaveManager.default_meta()
	meta["soul_crystals"] = 12
	_check(SaveManager.save_meta(1, meta) == OK, "healthy slot initial meta save succeeds")
	var app := _spawn_app()
	app._select(2)
	await _ticks(2)
	_key(KEY_C)
	await _ticks(2)
	GameEvents.perfect_parry.emit()
	GameEvents.enemy_defeated.emit(&"dummy")
	_check(app.practice.save_checkpoint() == OK and SaveManager.has_run(1), "healthy practice F saves checkpoint")
	var saved_meta: Dictionary = SaveManager.load_meta(1)
	_check(saved_meta.equipped_outfit == String(Outfits.TRIAL_ID)
		and int(saved_meta.lifetime_stats.perfect_parries) == 1
		and int(saved_meta.lifetime_stats.kills) == 1,
		"healthy practice persists outfit, parry, and kill stats")
	GameEvents.player_defeated.emit()
	await _ticks(2)
	_check(not SaveManager.has_run(1), "healthy practice death clears training checkpoint")
	app.free()
	await get_tree().process_frame

	# 2. Non-future corrupt primary + valid .bak recovers, repairs, emits save_recovered, and allows writes
	_clear_temp_files()
	_write_raw("slot_1_meta.json", "{corrupt")
	_write_raw("slot_1_meta.json.bak", JSON.stringify(meta, "\t", true, true))
	_recovered_events = 0
	var loaded: Dictionary = SaveManager.load_meta(1)
	_check(int(loaded.soul_crystals) == 12 and _recovered_events == 1
		and FileAccess.get_file_as_string(temp.path_join("slot_1_meta.json")).contains("\"soul_crystals\""),
		"non-future corrupt primary + valid backup repairs disk and emits save_recovered")
	loaded["soul_crystals"] = 33
	_check(SaveManager.save_meta(1, loaded) == OK and int(SaveManager.load_meta(1).soul_crystals) == 33,
		"normal write succeeds after non-future backup recovery")


func _p1_v3_required_fields_and_fallback() -> void:
	var good := Run.new()
	good.start(7726, {}, Gen.CURRENT)
	good.current = "r3"
	good.visits["r3"] = Run.Visit.new()
	good.visits["r3"].broken_slabs.append(0)
	good.visits["r3"].taken.append("site_1")
	good.position = Vector2(508.0, float(Gen.CRYPT_Y))
	good.state.take_scroll(Synergy.CRIMSON)
	good.state.reforge_count = 3
	good.state.weapon_synergies = [[Synergy.COAT_OIL], [Synergy.INFLICT_FROST]]
	good.state.gadget_synergies = [[Synergy.INFLICT_BURN], [Synergy.SPREAD_WISP]]
	var base: Dictionary = good.serialize()
	_check(Run.valid_data(base), "v3 run with non-zero scrolls/reforge/synergies validates")

	# Valid initial zero/empty values must still validate
	var fresh := Run.new()
	fresh.start(7726, {}, Gen.CURRENT)
	_check(Run.valid_data(fresh.serialize()), "v3 run with default [1,1,1] scrolls, 0 reforges and empty synergies validates")

	# Test missing + null + wrong type + wrong length + invalid value for all 4 required v3 fields (1 change at a time)
	var sentinel := Run.new()
	sentinel.start(7726, {}, Gen.CURRENT)
	sentinel.state.take_scroll(Synergy.WANGSHENG)
	sentinel.state.reforge_count = 4
	var sentinel_scrolls: Array[int] = sentinel.state.scrolls.duplicate()

	for field: String in ["scrolls", "reforge_count", "weapon_synergies", "gadget_synergies"]:
		var missing: Dictionary = base.duplicate(true)
		missing.extras.erase(field)
		_check(not Run.valid_data(missing) and not sentinel.restore(missing)
			and sentinel.state.scrolls == sentinel_scrolls and sentinel.state.reforge_count == 4,
			"v3 rejects missing " + field + " without mutating live run")
		var nulled: Dictionary = base.duplicate(true)
		nulled.extras[field] = null
		_check(not Run.valid_data(nulled), "v3 rejects null " + field)

	var bad_mutations: Array[Dictionary] = [
		{"label": "scrolls wrong type", "key": "scrolls", "val": "2,1,1"},
		{"label": "scrolls wrong length", "key": "scrolls", "val": [2, 1]},
		{"label": "scrolls out of range", "key": "scrolls", "val": [0, 1, 1]},
		{"label": "reforge_count negative", "key": "reforge_count", "val": -1},
		{"label": "reforge_count string", "key": "reforge_count", "val": "3"},
		{"label": "reforge_count too high", "key": "reforge_count", "val": 100},
		{"label": "weapon_synergies wrong len", "key": "weapon_synergies", "val": [[]]},
		{"label": "weapon_synergies umbrella bonus", "key": "weapon_synergies", "val": [[], ["vs_burn"]]},
		{"label": "gadget_synergies wrong type", "key": "gadget_synergies", "val": "invalid"},
		{"label": "gadget_synergies unknown", "key": "gadget_synergies", "val": [["unknown"], []]},
	]
	for mut: Dictionary in bad_mutations:
		var d: Dictionary = base.duplicate(true)
		d.extras[mut.key] = mut.val
		_check(not Run.valid_data(d), "v3 rejects " + String(mut.label))

	# Disk + TitleScreen fallback when v3 primary is missing extras.scrolls but .bak is valid
	_clear_temp_files()
	var valid_text: String = JSON.stringify(base, "\t", true, true)
	var corrupt_primary: Dictionary = base.duplicate(true)
	corrupt_primary.extras.erase("scrolls")
	_write_raw("slot_1_run.json", JSON.stringify(corrupt_primary, "\t", true, true))
	_write_raw("slot_1_run.json.bak", valid_text)
	var app := _spawn_app()
	_check(SaveManager.slot_state(1) == &"playable" and app.title.can_continue(),
		"v3 primary missing scrolls with valid .bak remains playable via backup")
	app._select(0)
	await _ticks(3)
	var trip: Run = app.dungeon.run
	_check(trip.state.scrolls == [2, 1, 1] and trip.state.reforge_count == 3
		and trip.visit().broken_slabs == [0] and trip.visit().taken == ["site_1"]
		and trip.position.y >= float(Gen.CRYPT_Y) - 2.0,
		"Title Continue restores intact .bak scrolls=[2,1,1], reforge=3, broken_slabs=[0], crypt position")
	var scroll_used: bool = false
	for pt: Stage.Point in app.dungeon.level.points:
		if pt.type == &"scroll":
			scroll_used = pt.used
	_check(scroll_used, "recovered crypt scroll pedestal stays marked used (no double claim)")
	_check(app.dungeon.checkpoint() == OK and app.dungeon.checkpoint() == OK, "two consecutive saves after recovery succeed")
	var persisted: Dictionary = SaveManager.load_run(1)
	_check(persisted.extras.scrolls == [2.0, 1.0, 1.0] or persisted.extras.scrolls == [2, 1, 1],
		"consecutive saves preserve recovered scrolls")
	app.free()
	await get_tree().process_frame

	# Without .bak, missing scrolls enters protected corrupted state
	_clear_temp_files()
	_write_raw("slot_1_run.json", JSON.stringify(corrupt_primary, "\t", true, true))
	_check(SaveManager.slot_state(1) == &"corrupted" and SaveManager.save_run(1, base) == ERR_FILE_UNRECOGNIZED,
		"v3 missing scrolls without backup enters protected corrupted state")

	# Historical M2 v1, M3A v2, M3.5 v2 fixtures remain valid
	for fixture: String in ["m2_run.json", "m3a_run.json", "m35_run.json"]:
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/" + fixture))
		var hist := Run.new()
		_check(Run.valid_data(raw) and hist.restore(raw), "historical compatibility preserved for " + fixture)


func _p1_projectile_snapshot_validation_and_combat() -> void:
	var base_run := Run.new()
	base_run.start(7726, {}, Gen.CURRENT)
	base_run.current = "r3"
	base_run.visits["r3"] = Run.Visit.new()
	var game := Builder.new()
	game.save_slot = 2
	game.run = base_run
	add_child(game)
	for e: Enemy in game.level.foes:
		e.set_physics_process(false)
	game.level.capture()
	var base: Dictionary = base_run.serialize()

	var arrow_base: Dictionary = {
		"kind": "arrow", "start": [432.0, 220.0], "vector": [1.0, 0.0],
		"life": 1.0, "owner": 0, "passed": false, "reflected": true,
	}
	var shot_cases: Array[Dictionary] = [
		{"label": "legacy reflected arrow without syns", "shot": arrow_base.duplicate(true), "ok": true},
		{"label": "valid reflected arrow with 1 umbrella syn", "shot": arrow_base.merged({"syns": ["inflict_frost"]}, true), "ok": true},
		{"label": "valid reflected wisp with 2 unique umbrella syns", "shot": arrow_base.merged({"kind": "wisp", "syns": ["coat_oil", "inflict_frost"]}, true), "ok": true},
		{"label": "duplicate parry synergies", "shot": arrow_base.merged({"syns": ["spread_wisp", "spread_wisp"]}, true), "ok": false},
		{"label": "unknown parry synergy", "shot": arrow_base.merged({"syns": ["unknown"]}, true), "ok": false},
		{"label": "ineligible bonus synergy on umbrella shot", "shot": arrow_base.merged({"syns": ["vs_burn"]}, true), "ok": false},
		{"label": "more than 2 parry synergies", "shot": arrow_base.merged({"syns": ["coat_oil", "inflict_burn", "inflict_frost"]}, true), "ok": false},
		{"label": "non-reflected arrow carrying syns", "shot": arrow_base.merged({"reflected": false, "syns": ["inflict_frost"]}, true), "ok": false},
		{"label": "non-reflected wisp carrying empty syns", "shot": arrow_base.merged({"kind": "wisp", "reflected": false, "syns": []}, true), "ok": false},
		{"label": "wrong syns type (string)", "shot": arrow_base.merged({"syns": "inflict_frost"}, true), "ok": false},
		{"label": "wrong syns element type (int)", "shot": arrow_base.merged({"syns": [42]}, true), "ok": false},
		{"label": "trinity shot with syn_wisp=true", "shot": {"kind": "trinity", "start": [200.0, 220.0], "vector": [100.0, -50.0], "age": 0.2, "bounces": 0, "target": 0, "syn_wisp": true}, "ok": true},
		{"label": "bomb shot smuggling syn_wisp=true", "shot": {"kind": "bomb", "start": [200.0, 220.0], "vector": [100.0, -50.0], "age": 0.2, "bounces": 0, "target": -1, "syn_wisp": true}, "ok": false},
		{"label": "bomb shot smuggling syn_wisp=false", "shot": {"kind": "bomb", "start": [200.0, 220.0], "vector": [100.0, -50.0], "age": 0.2, "bounces": 0, "target": -1, "syn_wisp": false}, "ok": false},
		{"label": "lamp shot smuggling syn_wisp=true", "shot": {"kind": "lamp", "start": [200.0, 220.0], "vector": [100.0, -50.0], "age": 0.2, "bounces": 0, "target": 0, "syn_wisp": true}, "ok": false},
		{"label": "lamp shot smuggling syn_wisp=false", "shot": {"kind": "lamp", "start": [200.0, 220.0], "vector": [100.0, -50.0], "age": 0.2, "bounces": 0, "target": 0, "syn_wisp": false}, "ok": false},
		{"label": "trinity shot with non-bool syn_wisp", "shot": {"kind": "trinity", "start": [200.0, 220.0], "vector": [100.0, -50.0], "age": 0.2, "bounces": 0, "target": 0, "syn_wisp": "yes"}, "ok": false},
		{"label": "bomb shot smuggling syns", "shot": {"kind": "bomb", "start": [200.0, 220.0], "vector": [100.0, -50.0], "age": 0.2, "bounces": 0, "target": -1, "syns": ["inflict_frost"]}, "ok": false},
	]
	for sc: Dictionary in shot_cases:
		var d: Dictionary = base.duplicate(true)
		d.combat.shots = [sc.shot]
		_check(Run.valid_data(d) == bool(sc.ok), ("accepts " if sc.ok else "rejects ") + String(sc.label))

	# Live combat: reflect arrow with Umbrella [inflict_frost], swap hands AFTER reflecting, reload, verify 18->45 & single frost proc!
	var hero := game.level.player
	var foe: Enemy = game.level.foes[0]
	hero.state.equip_weapon(1, Weapons.OFF_ID, 0, &"", [Synergy.INFLICT_FROST])
	hero.refresh_equipment()
	hero.position = Vector2(200.0, 239.0)
	foe.reset_training_state()
	foe.position = Vector2(290.0, 239.0)
	var arrow := Wisp.new()
	game.level.add_child(arrow)
	arrow.global_position = hero.combat_center() + Vector2(10.0, 0.0)
	arrow.launch(Vector2.LEFT, foe, hero, true)
	_check(hero.begin_parry(), "Umbrella parries incoming arrow")
	await _ticks(2)
	HitstopManager.clear()
	# Swap hands while reflected arrow is in flight — launch snapshot must survive!
	hero.state.swap_hands()
	hero.refresh_equipment()
	game.level.capture()
	var saved_flight: Dictionary = base_run.serialize()
	var resumed := Run.new()
	_check(resumed.restore(saved_flight), "in-flight reflected arrow restores after hand swap")
	game.run = resumed
	game._enter()
	for e: Enemy in game.level.foes:
		e.set_physics_process(false)
	var target_after: Enemy = game.level.foes[0]
	var hp0: float = target_after.health
	for _t: int in 35:
		HitstopManager.clear()
		await _ticks(1)
		if target_after.health < hp0:
			break
	_check(is_equal_approx(hp0 - target_after.health, 45.0) and target_after.status.frosted(),
		"reloaded reflected arrow keeps 18->45 (2.5x) damage and triggers inflict_frost once after hand swap")
	game.free()
	await get_tree().process_frame


func _p1_elite_chest_seven_stage_synergies() -> void:
	_clear_temp_files()
	var trip := Run.new()
	trip.start(7726, {}, Gen.CURRENT)
	var elite_id: String = ""
	for id: String in trip.map.rooms:
		if trip.map.rooms[id].kind == Gen.ELITE:
			elite_id = id
			break
	_check(not elite_id.is_empty(), "seed 7726 has ELITE room")
	trip.current = elite_id
	trip.visits[elite_id] = Run.Visit.new()
	var game := Builder.new()
	game.save_slot = 2
	game.run = trip
	add_child(game)

	# Stage 1: Generator site
	var spoils_site: Gen.Site = null
	for site: Gen.Site in game.level.room.sites:
		if site.kind == &"spoils":
			spoils_site = site
			break
	_check(spoils_site != null and spoils_site.rank == 2 and spoils_site.affix != &"" and spoils_site.synergies.size() == 2
		and Synergy.valid_item_synergies(spoils_site.item, spoils_site.synergies, 2),
		"Stage 1: Elite spoils Site has rank=2, valid affix, and 2 valid synergies")
	var expected_item: StringName = spoils_site.item
	var expected_rank: int = spoils_site.rank
	var expected_affix: StringName = spoils_site.affix
	var expected_syns: Array[StringName] = spoils_site.synergies.duplicate()

	# Stage 2: Kill drop
	var golem: Enemy = game.level.foes[0]
	golem.receive_player_hit(9999.0, Vector2.ZERO, true, game.level.player, &"critical", 200.0, &"heavy")
	HitstopManager.clear()
	var chest: Stage.Point = null
	for pt: Stage.Point in game.level.points:
		if pt.type == &"spoils":
			chest = pt
			break
	_check(chest != null and chest.item == expected_item and chest.rank == expected_rank
		and chest.affix == expected_affix and chest.synergies == expected_syns,
		"Stage 2: Dropped Elite chest preserves exact item, rank, affix, and 2 synergies")

	# Stage 3: Unopened save & cold reload (no RNG consumption!)
	var roll_before_reload: int = trip.state.proc_roll
	_check(game.checkpoint() == OK, "Stage 3: Unopened elite chest checkpoint succeeds")
	var cold_unopened := Run.new()
	_check(cold_unopened.restore(SaveManager.playable_run(2)), "Stage 3: Unopened elite chest run restores")
	game.run = cold_unopened
	game._enter()
	trip = cold_unopened
	chest = null
	for pt: Stage.Point in game.level.points:
		if pt.type == &"spoils":
			chest = pt
			break
	_check(chest != null and chest.synergies == expected_syns and trip.state.proc_roll == roll_before_reload,
		"Stage 3: Reloaded unopened elite chest reconstructs identical 2 synergies without consuming RNG")

	# Stage 4: Menu preview
	game.level.player.position = chest.at - Vector2.DOWN
	_check(game.interact() and game.menu.visible and game.menu.description.contains(Synergy.describe_list(expected_syns)),
		"Stage 4: Elite chest comparison card displays both generated synergies")

	# Stage 5: Cancel & reopen
	game._choice(-1)
	_check(not game.menu.visible and not chest.used and chest.synergies == expected_syns,
		"Stage 5: Cancelling elite chest leaves chest unused with synergies intact")
	_check(game.interact() and game.menu.visible and game.menu.description.contains(Synergy.describe_list(expected_syns)),
		"Stage 5: Reopening elite chest still displays identical 2 synergies")

	# Stage 6: Actual equip (single claim!)
	game._choice(0)
	_check(trip.state.weapon_slots[0] == expected_item and trip.state.weapon_ranks[0] == expected_rank
		and trip.state.weapon_mods[0] == expected_affix and trip.state.weapon_synergy_list(0) == expected_syns
		and chest.used,
		"Stage 6: Equipping elite chest transfers rank, affix, and both synergies and consumes chest once")
	_check(not game.interact(), "Stage 6: Consumed elite chest cannot be claimed a second time")

	# Stage 7: Post-equip reload + live combat check (inflict_frost + vs_blossom) + reforge isolation
	var after_equip := Run.new()
	_check(after_equip.restore(SaveManager.playable_run(2)) and after_equip.state.weapon_synergy_list(0) == expected_syns,
		"Stage 7: Equipped elite weapon synergies survive disk reload")
	# Move to r3 to verify real combat effects of the equipped weapon's synergies
	after_equip.current = "r3"
	after_equip.visits["r3"] = Run.Visit.new()
	after_equip.position = Vector2(180.0, 239.0)
	game.run = after_equip
	game._enter()
	for e: Enemy in game.level.foes:
		e.set_physics_process(false)
	var hero := game.level.player
	var foe: Enemy = game.level.foes[0]
	var dmg_unmarked: float = hero.state.weapon_hit(32.0, false, false, expected_rank, expected_affix, expected_item, expected_syns, false, false, false, false, false, false)
	var dmg_marked: float = hero.state.weapon_hit(32.0, false, false, expected_rank, expected_affix, expected_item, expected_syns, false, false, true, false, false, false)
	_check(is_equal_approx(dmg_marked, dmg_unmarked * 1.50),
		"Stage 7: Equipped vs_blossom synergy boosts damage by exact +50% on marked targets")
	foe.reset_training_state()
	foe.position = Vector2(212.0, 239.0)
	hero.position = Vector2(180.0, 239.0)
	hero.facing = 1.0
	hero.use_weapon(0, false)
	for _f: int in 45:
		HitstopManager.clear()
		await _ticks(1)
		if foe.status.frosted():
			break
	_check(foe.status.frosted(), "Stage 7: Live swing with equipped elite weapon applies inflict_frost")

	# Reforging the equipped weapon must NEVER mutate the generator's map Site.synergies
	after_equip.state.coins = 200
	var site_before_reforge: Array[StringName] = after_equip.map.rooms[elite_id].sites[0].synergies.duplicate()
	_check(after_equip.state.reforge_weapon(0) and after_equip.state.weapon_synergy_list(0) != expected_syns
		and after_equip.map.rooms[elite_id].sites[0].synergies == site_before_reforge,
		"Stage 7: Reforging equipped elite weapon does not mutate map Site.synergies")
	game.free()
	await get_tree().process_frame


func _p1_solid_geometry_reachability_and_climb() -> void:
	var gen := Gen.new()
	gen.generate(7726, Gen.CURRENT)
	var r3: Gen.Room = gen.rooms["r3"]
	_check(gen.valid() and Gen.valid_room_states(r3) and Gen.valid_jumps(r3, []) and Gen.valid_jumps(r3, [0]),
		"normal 7726/r3 passes full room-state verification (intact sealed & broken open+returnable)")

	# 1. Full blockage (Codex counterexample): floor_segments[0] extends across 400..464
	var orig_seg0: Rect2i = r3.floor_segments[0]
	r3.floor_segments[0] = Rect2i(16, 240, 448, 16)
	var blocked_diag: String = Gen.valid_room_states_diag(r3)
	_check(not Gen.valid_room_states(r3) and not gen.valid()
		and gen.last_error.contains("seed=7726") and gen.last_error.contains("room=r3")
		and blocked_diag.contains("broken=[0]") and blocked_diag.contains("blocked_slab_opening"),
		"full breach occlusion rejected with seed/room/slab/reason diagnostic: " + gen.last_error)

	# 2. Same-process cache check: restoring exact normal geometry must pass again!
	r3.floor_segments[0] = orig_seg0
	_check(Gen.valid_room_states(r3) and gen.valid(),
		"restoring normal geometry in same process passes (no stale cache hit)")

	# 3. Too-narrow single slit (16px < 24px minimum opening width)
	r3.floor_segments[0] = Rect2i(16, 240, 432, 16) # leaves 448..464 = 16px
	var narrow_diag: String = Gen.valid_room_states_diag(r3)
	_check(not Gen.valid_room_states(r3) and narrow_diag.contains("blocked_slab_opening"),
		"too-narrow 16px slit rejected: " + narrow_diag)

	# 4. Split dual narrow slits (12px + 12px = 24px total, neither contiguous slit >= 24px)
	r3.floor_segments[0] = orig_seg0
	r3.floor_segments.append(Rect2i(412, 240, 40, 16))
	var split_diag: String = Gen.valid_room_states_diag(r3)
	_check(not Gen.valid_room_states(r3) and split_diag.contains("blocked_slab_opening"),
		"split 12px+12px narrow slits rejected without summing widths: " + split_diag)
	r3.floor_segments.pop_back()

	# 5. Valid partial occlusion leaving contiguous 44px opening [420..464) around chain x=432
	r3.floor_segments[0] = Rect2i(16, 240, 404, 16) # covers 16..420, open 420..464 (44px)
	_check(Gen.valid_room_states(r3),
		"valid partial occlusion leaving 44px contiguous opening passes")
	r3.floor_segments[0] = orig_seg0

	# 6. Entry reachable, return route cut off (remove crypt chain & return steps, raise 52px chimney walls on lips)
	var orig_chains: Array[Vector3i] = r3.chains.duplicate()
	var orig_steps: Array[Rect2i] = r3.steps.duplicate()
	r3.chains = [orig_chains[0], orig_chains[1]]
	r3.steps = [Rect2i(384, 188, 16, 52), Rect2i(464, 188, 16, 52)]
	var noreturn_diag: String = Gen.valid_room_states_diag(r3)
	_check(not Gen.valid_room_states(r3) and noreturn_diag.contains("no_return_to"),
		"entry-ok but return-cut-off crypt rejected with no_return_to: " + noreturn_diag)
	r3.chains = orig_chains
	r3.steps = orig_steps
	_check(Gen.valid_room_states(r3), "restored r3 passes cleanly after all negative counterexamples")

	# 6B. Full-height solid pillar inside crypt separating drop zone from scroll (Codex M3.5.2 review case)
	r3.steps.append(Rect2i(464, 240, 24, 80))
	var pillar_diag: String = Gen.valid_room_states_diag(r3)
	_check(not Gen.valid_room_states(r3) and not gen.valid()
		and pillar_diag.contains("room=r3") and pillar_diag.contains("broken=[0]") and pillar_diag.contains("unreachable_crypt"),
		"solid ceiling-to-floor pillar inside crypt rejected: " + pillar_diag)
	r3.steps.pop_back()
	_check(Gen.valid_room_states(r3) and gen.valid(), "restoring r3 after pillar passes in same process")

	# 6C. Unsealed 32px bypass gap beside intact slab (Codex M3.5.2 review case)
	var orig_seg1: Rect2i = r3.floor_segments[1]
	r3.floor_segments[1] = Rect2i(496, 240, 448, 16)
	var gap_diag: String = Gen.valid_room_states_diag(r3)
	_check(not Gen.valid_room_states(r3) and not gen.valid()
		and gap_diag.contains("room=r3") and gap_diag.contains("broken=[]") and gap_diag.contains("unsealed_crypt_gap"),
		"unsealed 32px floor gap beside intact slab rejected: " + gap_diag)
	r3.floor_segments[1] = orig_seg1
	_check(Gen.valid_room_states(r3) and gen.valid(), "restoring r3 after unsealed gap passes in same process")

	# 6D. Multi-crypt room verifies each crypt independently (breaking slab 0 cannot permit leak in crypt 1)
	var orig_crypts: Array[Rect2i] = r3.crypts.duplicate()
	var orig_slabs: Array[Rect2i] = r3.slabs.duplicate()
	r3.floor_segments = [Rect2i(16, 240, 384, 16), Rect2i(464, 240, 240, 16), Rect2i(800, 240, 144, 16)]
	r3.slabs.append(Rect2i(704, 240, 64, 16))
	r3.crypts.append(Rect2i(672, 256, 160, 64))
	var multi_diag: String = Gen.valid_jumps_diag(r3, [0])
	_check(not multi_diag.is_empty() and multi_diag.contains("unsealed_crypt_gap"),
		"multi-crypt leak above sealed second crypt rejected when only slab 0 is broken: " + multi_diag)
	r3.floor_segments = [orig_seg0, orig_seg1]
	r3.slabs = orig_slabs
	r3.crypts = orig_crypts
	_check(Gen.valid_room_states(r3) and gen.valid(), "restored r3 passes after multi-crypt check")

	# 6E. M3B/2.1 Low beam clearance boundary (h=26,27,28 rejected vs h=29,30 passable)
	for h: int in [26, 27, 28, 29, 30]:
		r3.steps.append(Rect2i(464, 240, 24, 80 - h))
		var expect_ok: bool = h >= 29
		var beam_diag: String = Gen.valid_room_states_diag(r3)
		var r_ok: bool = Gen.valid_room_states(r3)
		var g_ok: bool = gen.valid()
		if expect_ok:
			_check(r_ok and g_ok and beam_diag.is_empty(),
				"low beam with %dpx clearance passes room & map validation" % h)
		else:
			_check(not r_ok and not g_ok and gen.last_error.contains("seed=7726")
				and beam_diag.contains("room=r3") and beam_diag.contains("broken=[0]")
				and beam_diag.contains("blocker="),
				"low beam with %dpx clearance rejected with blocker diagnostic: %s" % [h, gen.last_error])
		r3.steps.pop_back()
	_check(Gen.valid_room_states(r3) and gen.valid(), "restored r3 passes after low beam sweep")

	# 6F. M3B/2.1 Equivalent solid expressed via floor_segments (both segment orders) & thick low-clearance floor
	r3.floor_segments = [orig_seg0, Rect2i(488, 240, 456, 16), Rect2i(464, 240, 24, 80)]
	var fext_diag: String = Gen.valid_room_states_diag(r3)
	_check(not Gen.valid_room_states(r3) and not gen.valid() and fext_diag.contains("unreachable_crypt") and fext_diag.contains("blocker="),
		"thick floor_segments pillar rejected: " + fext_diag)
	r3.floor_segments = [Rect2i(464, 240, 24, 80), orig_seg0, Rect2i(488, 240, 456, 16)]
	_check(not Gen.valid_room_states(r3) and not gen.valid(),
		"thick floor_segments pillar rejected identically regardless of segment order")
	r3.floor_segments = [orig_seg0, Rect2i(488, 240, 456, 16), Rect2i(464, 240, 24, 52)] # 28px clearance via floor_segments
	_check(not Gen.valid_room_states(r3) and not gen.valid(),
		"thick floor_segments low beam (28px clearance) rejected")
	r3.floor_segments = [orig_seg0, Rect2i(488, 240, 456, 16), Rect2i(464, 240, 24, 51)] # 29px clearance via floor_segments
	_check(Gen.valid_room_states(r3) and gen.valid(),
		"thick floor_segments with 29px clearance passes")
	r3.floor_segments = [orig_seg0, orig_seg1]
	# Continuous vertical passage check: S-bend (left slice open top 34px, right slice open bottom 30px, 0 overlap!)
	r3.steps.append(Rect2i(464, 290, 12, 30))
	r3.steps.append(Rect2i(476, 240, 12, 50))
	_check(not Gen.valid_room_states(r3) and not gen.valid(),
		"non-continuous S-bend obstacle (each slice >=30px, 0 vertical overlap) rejected")
	r3.steps.pop_back()
	r3.steps.pop_back()
	_check(Gen.valid_room_states(r3) and gen.valid(), "restored r3 passes after floor_segments & S-bend checks")

	# 7. Real 60Hz physics verification of crypt chain exit: W-only falls back, release & re-grab works, W -> W+D exits cleanly, stone stair route works
	var trip := Run.new()
	trip.start(7726, {}, Gen.CURRENT)
	trip.current = "r3"
	trip.visits["r3"] = Run.Visit.new()
	trip.visits["r3"].broken_slabs.append(0)
	trip.position = Vector2(432.0, float(Gen.CRYPT_Y))
	var game := Builder.new()
	game.save_slot = 2
	game.run = trip
	add_child(game)
	for e: Enemy in game.level.foes:
		e.set_physics_process(false)
		e.position = Vector2(880.0, 239.0)
	var hero := game.level.player
	# W-only climbs up through breach and drops back into crypt when no horizontal input is given
	_hold_dir(0.0, -1.0)
	var min_y: float = hero.position.y
	for _i: int in 140:
		await _ticks(1)
		min_y = minf(min_y, hero.position.y)
	_hold_dir(0.0, 0.0)
	await _ticks(15)
	_check(min_y < 210.0 and hero.position.y > 315.0 and not hero.on_chain(),
		"crypt chain W-only vaults straight up (min_y=%.1f) and drops back to crypt without fake teleport" % min_y)
	# Release & re-grab chain, then W -> W+D at Y<=228 exits cleanly to main lane Y=240!
	_hold_dir(0.0, -1.0)
	var grabbed_again: bool = false
	for _i: int in 130:
		await _ticks(1)
		if hero.on_chain():
			grabbed_again = true
		if hero.position.y <= 228.0:
			_hold_dir(1.0, -1.0)
		if hero.is_on_floor() and absf(hero.position.y - 240.0) <= 2.0 and hero.position.x >= 464.0:
			break
	_hold_dir(0.0, 0.0)
	_check(grabbed_again and hero.is_on_floor() and absf(hero.position.y - 240.0) <= 2.0 and hero.position.x >= 464.0,
		"re-grabbing chain and holding W then W+D lands cleanly on main floor (%.1f, %.1f)" % [hero.position.x, hero.position.y])
	game.free()
	await get_tree().process_frame


func _hold_dir(x: float, y: float) -> void:
	for pair: Array in [[&"move_left", x < -0.5], [&"move_right", x > 0.5], [&"move_up", y < -0.5], [&"move_down", y > 0.5]]:
		var act: StringName = pair[0]
		var down: bool = pair[1]
		if down and not Input.is_action_pressed(act):
			Input.action_press(act)
		elif not down and Input.is_action_pressed(act):
			Input.action_release(act)


func _p2_reforge_and_general_modal_bounds() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.world_2d = World2D.new()
	add_child(vp)

	var trip := Run.new()
	trip.start(7726, {}, Gen.CURRENT)
	var shop_id: String = ""
	for id: String in trip.map.rooms:
		if trip.map.rooms[id].kind == Gen.SHOP:
			shop_id = id
			break
	trip.current = shop_id
	trip.visits[shop_id] = Run.Visit.new()
	trip.position = Vector2(508.0, 239.0)
	trip.state.equip_weapon(0, Weapons.SCYTHE, 2, Weapons.CRUEL, [Synergy.INFLICT_BURN, Synergy.VS_FROST])
	trip.state.equip_weapon(1, Weapons.OFF_ID, 0, &"", [Synergy.INFLICT_FROST])
	trip.state.equip_gadget(0, Gadgets.LANTERN, [Synergy.VS_BURN])
	trip.state.equip_gadget(1, Gadgets.SEAL, [Synergy.SPREAD_WISP])
	trip.state.reforge_count = 4
	trip.state.coins = 260
	var game := Builder.new()
	game.save_slot = 2
	game.run = trip
	vp.add_child(game)
	await _ticks(2)

	# 1. Reforge modal at 1280, 760, 540, 500, and ultra-narrow 420 x 720:
	# verify eyebrow/return clearance, description wrapping (no orphan punctuation), outer boxes, AND exact per-row glyph bounds!
	for size_vec: Vector2i in [Vector2i(1280, 720), Vector2i(760, 720), Vector2i(540, 720), Vector2i(500, 720), Vector2i(420, 720)]:
		vp.size = size_vec
		game._reforge_modal()
		var m := game.menu
		var panel: Rect2 = m._panel()
		var hdr: Dictionary = m.header_bounds()
		var hdr_lines: PackedStringArray = hdr.lines
		var hdr_rects: Array[Rect2] = hdr.rects
		var back: Rect2 = hdr.back_rect
		var back_text: Rect2 = hdr.back_text_rect
		var hdr_ok: bool = not hdr_lines.is_empty() and panel.encloses(back) and float(hdr.clearance_to_back_box) >= 8.0 and float(hdr.clearance_to_back_text) >= 24.0
		var joined_hdr: String = " ".join(hdr_lines)
		hdr_ok = hdr_ok and joined_hdr.contains("260") and joined_hdr.contains("85") and joined_hdr.contains("魂币")
		for hr: Rect2 in hdr_rects:
			if not panel.encloses(hr) or hr.intersects(back) or hr.intersects(back_text):
				hdr_ok = false
		var lines: PackedStringArray = m.description_lines()
		var font: Font = UiType.font()
		var all_inside: bool = not lines.is_empty()
		for line: String in lines:
			if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > panel.size.x - 48.0:
				all_inside = false
			if line.length() == 1 and line in ["。", "，", "、"]:
				all_inside = false
		var header_extra: float = float(hdr.extra_h)
		var desc_bottom: float = panel.position.y + 137.0 + header_extra + float(maxi(0, lines.size() - 1)) * 25.0 + 6.0
		var opt0: Rect2 = m._item_rect(0)
		var opts_ok: bool = m.options.size() == 4 and desc_bottom < opt0.position.y - 8.0 and panel.encloses(back)
		var glyphs_ok: bool = true
		for i: int in m.options.size():
			var r: Rect2 = m._item_rect(i)
			opts_ok = opts_ok and panel.encloses(r)
			if i > 0:
				opts_ok = opts_ok and m._item_rect(i - 1).end.y < r.position.y
			var b: Dictionary = m.option_text_bounds(i)
			var lrect: Rect2 = b.label_rect
			var drect: Rect2 = b.detail_rect
			var prect: Rect2 = b.price_rect
			if not r.encloses(lrect) or (drect.size.x > 0.0 and not r.encloses(drect)):
				glyphs_ok = false
			if drect.size.x > 0.0 and lrect.intersects(drect):
				glyphs_ok = false
			if prect.size.x > 0.0:
				if not r.encloses(prect) or lrect.intersects(prect) or drect.intersects(prect):
					glyphs_ok = false
		if size_vec.x >= 760:
			glyphs_ok = glyphs_ok and not bool(m.option_text_bounds(0).stacked) and String(hdr.mode) == "centered"
		elif size_vec.x <= 420:
			glyphs_ok = glyphs_ok and bool(m.option_text_bounds(0).stacked)
		_check(hdr_ok and all_inside and opts_ok and glyphs_ok and m.description.contains(Synergy.UMBRELLA_RULE_HINT),
			"Reforge modal header(%s, gap=%.1f), description, 4 rows, and glyph bounds clean at %dx%d" % [
				String(hdr.mode), float(hdr.clearance_to_back_box), size_vec.x, size_vec.y])
		# Verify BOTH mouse click AND touch tap on Return button dismiss cleanly without spending coins!
		var coins_before: int = trip.state.coins
		var back_center: Vector2 = back.get_center()
		var mouse_ev := InputEventMouseButton.new()
		mouse_ev.button_index = MOUSE_BUTTON_LEFT
		mouse_ev.pressed = true
		mouse_ev.position = back_center
		vp.push_input(mouse_ev, true)
		await _ticks(1)
		_check(not m.visible and trip.state.coins == coins_before,
			"mouse click on Return closes Reforge without spending coins at %dx%d" % [size_vec.x, size_vec.y])
		game._reforge_modal()
		var touch_ev := InputEventScreenTouch.new()
		touch_ev.index = 0
		touch_ev.pressed = true
		touch_ev.position = back_center
		vp.push_input(touch_ev, true)
		await _ticks(1)
		_check(not m.visible and trip.state.coins == coins_before,
			"touch tap on Return closes Reforge without spending coins at %dx%d" % [size_vec.x, size_vec.y])

	# 2. General FieldMenu regression: Scroll (cards), Shop, Weapon Offer (Umbrella 4-line desc), Pause
	vp.size = Vector2i(1280, 720)
	var shop_pt: Stage.Point = null
	for pt: Stage.Point in game.level.points:
		if pt.type == &"shop":
			shop_pt = pt
			break
	game._selected = shop_pt
	game._shop()
	_check(_modal_fits(game.menu), "Shop modal fits cleanly inside panel")
	game._choice(-1)
	game._selected = shop_pt
	game._offer_item(Weapons.OFF_ID, 18, 0, &"", [Synergy.INFLICT_FROST])
	_check(_modal_fits(game.menu), "Umbrella Offer comparison modal (4-line description + cards) has zero overlap")
	game._choice(-1)
	if game.menu.visible:
		game._choice(-1)
	game.pause_run()
	_check(_modal_fits(game.menu), "Pause modal fits cleanly inside panel")
	game._choice(-1)
	var scroll_pt := Stage.Point.new()
	scroll_pt.type = &"scroll"
	scroll_pt.item = &"tri"
	game._selected = scroll_pt
	game._scroll_modal(scroll_pt)
	_check(_modal_fits(game.menu), "Scroll choice card modal fits cleanly inside panel")
	game._choice(-1)

	vp.free()
	await get_tree().process_frame


func _modal_fits(m: Node) -> bool:
	var panel: Rect2 = m.call(&"_panel")
	var lines: PackedStringArray = m.call(&"description_lines")
	var font: Font = UiType.font()
	for line: String in lines:
		if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > panel.size.x - 48.0:
			return false
	if m.options.is_empty():
		return true
	var desc_bottom: float = panel.position.y + 137.0 + float(maxi(0, lines.size() - 1)) * 25.0 + 6.0
	var opt0: Rect2 = m.call(&"_item_rect", 0)
	if desc_bottom >= opt0.position.y - 4.0:
		return false
	for i: int in m.options.size():
		if not panel.encloses(m.call(&"_item_rect", i)):
			return false
	return true
