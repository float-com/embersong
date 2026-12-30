extends "res://tests/m2_suite.gd"
## M3.5.1 P0 save protection & multi-version compatibility checks through
## SaveManager, TitleScreen and Embersong (not just Run.restore).

const App = preload("res://src/world/embersong.gd")
const Scene = preload("res://src/world/embersong.tscn")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const Fan = preload("res://src/entities/projectiles/fan_volley.gd")

var app: App


func exercise() -> bool:
	await _all_four_versions_round_trip()
	await _old_save_with_backup_and_cancel()
	await _corruption_protection_and_recovery()
	await _future_version_all_four_files()
	await _three_slot_isolation_and_tamper()
	return true


func _boot() -> void:
	if is_instance_valid(app):
		app.free()
	app = Scene.instantiate() as App
	app.layout_version = Gen.CURRENT
	app.expedition_version = Run.LEGACY_V2
	app.fixed_seed = "7726"
	add_child(app)


func _write_raw(filename: String, text: String) -> String:
	var path: String = temp.path_join(filename)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	return path


func _read_raw(filename: String) -> String:
	var path: String = temp.path_join(filename)
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func _clear_temp_files() -> void:
	for name: String in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(name))


func _all_four_versions_round_trip() -> void:
	# 1. Genuine M2 v1 fixture (with live Fan volley)
	_clear_temp_files()
	var m2_text: String = FileAccess.get_file_as_string("res://tests/fixtures/m2_run.json")
	_write_raw("slot_1_run.json", m2_text)
	_boot()
	_check(app.title.slot == 1 and app.title.can_continue() and SaveManager.slot_state(1) == &"playable",
		"M2 v1 fixture recognized as playable by SaveManager & TitleScreen")
	_key(KEY_ENTER)
	await _ticks(3)
	_check(app.dungeon != null and app.dungeon.run.map.layout == Gen.LEGACY and app.dungeon.run.current == "r1",
		"M2 v1 fixture launches live dungeon in original layout 1 room r1")
	var has_fan: bool = false
	for child: Node in app.dungeon.level.get_children():
		if child is Fan:
			has_fan = true
	_check(has_fan, "M2 v1 live Fan volley restored in scene")
	_check(app.dungeon.checkpoint() == OK, "M2 v1 first re-save succeeds")
	var m2_save1: Dictionary = SaveManager.load_run(1)
	_check(app.dungeon.checkpoint() == OK, "M2 v1 second re-save succeeds")
	var m2_save2: Dictionary = SaveManager.load_run(1)
	_check(m2_save1.layout_version == Gen.LEGACY and m2_save2.layout_version == Gen.LEGACY and m2_save1.room_id == m2_save2.room_id,
		"M2 v1 preserves layout 1 and room across two consecutive saves")

	# 2. Genuine M3A v2 fixture (from commit 5e22c56)
	_clear_temp_files()
	var m3a_text: String = FileAccess.get_file_as_string("res://tests/fixtures/m3a_run.json")
	var m3a_orig: Dictionary = JSON.parse_string(m3a_text)
	_write_raw("slot_1_run.json", m3a_text)
	_boot()
	_check(app.title.can_continue() and SaveManager.slot_state(1) == &"playable",
		"M3A v2 fixture from 5e22c56 recognized as playable by TitleScreen")
	_key(KEY_ENTER)
	await _ticks(3)
	_check(app.dungeon != null and app.dungeon.run.map.layout == Gen.M3A and not app.dungeon.run.map.craft_v2,
		"M3A v2 restores in pure M3A layout without craft_v2 mutation")
	var m3a_run: Run = app.dungeon.run
	_check(m3a_run.current == String(m3a_orig.room_id) and m3a_run.kills == int(m3a_orig.kills) and m3a_run.poems == ["moon_ferry"],
		"M3A v2 preserves room, kills, and lore")
	_check(m3a_run.visits["r0"].taken.has("site_0") and m3a_run.state.weapon_slots[0] == Weapons.BANE,
		"M3A v2 preserves claimed reward and equipment")
	_check(app.dungeon.level.foes[0].blossom.stacks > 0 and not app.dungeon.level.foes[2].is_alive(),
		"M3A v2 preserves enemy marks and defeated foe states")
	_check(app.dungeon.checkpoint() == OK, "M3A v2 first re-save succeeds")
	var m3a_s1: Dictionary = SaveManager.load_run(1)
	_check(app.dungeon.checkpoint() == OK, "M3A v2 second re-save succeeds")
	var m3a_s2: Dictionary = SaveManager.load_run(1)
	_check(not m3a_s1.room_map.r0.has("biome") and not m3a_s2.room_map.r0.has("biome") and m3a_s1.room_map == m3a_s2.room_map,
		"M3A v2 stays byte-compatible across two saves without duplicating rewards")

	# 3. Genuine M3.5 v2 fixture (from pre-M3.5.1 working tree)
	_clear_temp_files()
	var m35_text: String = FileAccess.get_file_as_string("res://tests/fixtures/m35_run.json")
	var m35_orig: Dictionary = JSON.parse_string(m35_text)
	_write_raw("slot_1_run.json", m35_text)
	_boot()
	_check(app.title.can_continue() and SaveManager.slot_state(1) == &"playable",
		"M3.5 v2 fixture recognized as playable by TitleScreen")
	_key(KEY_ENTER)
	await _ticks(3)
	var m35_run: Run = app.dungeon.run
	_check(m35_run.map.layout == Gen.M3A and m35_run.map.craft_v2 and m35_run.current == "r3",
		"M3.5 v2 restores with original craft_v2 map geometry")
	_check(m35_run.visit().broken_slabs == [0] and m35_run.state.scrolls == [2, 2, 1] and m35_run.state.reforge_count == 2,
		"M3.5 v2 preserves broken slabs, scrolls, and reforge count")
	_check(m35_run.state.coins == int(m35_orig.coins) and m35_run.visit().taken.has("site_1") and not m35_run.visit().taken.has("site_0"),
		"M3.5 v2 preserves coins, claimed scroll, and unclaimed gadget")
	_check(Synergy.valid_item_synergies(Gadgets.BOMB, m35_run.state.gadget_synergy_list(0), 2),
		"M3.5 v2 legacy Bomb vs_behind normalized into valid Bomb synergy for free")
	_check(app.dungeon.checkpoint() == OK, "M3.5 v2 first re-save succeeds")
	var m35_s1: Dictionary = SaveManager.load_run(1)
	_boot()
	_key(KEY_ENTER)
	await _ticks(3)
	_check(app.dungeon.checkpoint() == OK, "M3.5 v2 second reload & save succeeds")
	var m35_s2: Dictionary = SaveManager.load_run(1)
	_check(m35_s1.extras.gadget_synergies == m35_s2.extras.gadget_synergies and m35_s1.room_map == m35_s2.room_map,
		"M3.5 v2 normalized synergies and layout remain idempotent across two reloads")

	# 4. Fresh M3.5.1 Layout v3 run (including sunken crypt position Y=320)
	_clear_temp_files()
	var v3 := Run.new()
	v3.start(7726, {}, Gen.CURRENT)
	v3.current = "r3"
	v3.visits["r3"] = Run.Visit.new()
	v3.visits["r3"].broken_slabs.append(0)
	v3.position = Vector2(468.0, float(Gen.CRYPT_Y))
	v3.state.take_scroll(Synergy.NETHER)
	_check(SaveManager.save_run(1, v3.serialize()) == OK, "M3.5.1 v3 sunken crypt run writes to disk")
	_boot()
	_key(KEY_ENTER)
	await _ticks(3)
	_check(app.dungeon != null and app.dungeon.run.map.layout == Gen.CURRENT and is_equal_approx(app.dungeon.level.player.position.y, float(Gen.CRYPT_Y)),
		"M3.5.1 v3 restores live inside sunken crypt at Y=320")
	_check(app.dungeon.checkpoint() == OK and app.dungeon.checkpoint() == OK, "M3.5.1 v3 two consecutive saves succeed")


func _old_save_with_backup_and_cancel() -> void:
	_clear_temp_files()
	var m3a_text: String = FileAccess.get_file_as_string("res://tests/fixtures/m3a_run.json")
	var m2_text: String = FileAccess.get_file_as_string("res://tests/fixtures/m2_run.json")
	_write_raw("slot_1_run.json", m3a_text)
	_write_raw("slot_1_run.json.bak", m2_text)
	_boot()
	_check(app.title.can_continue() and app.title.choice == 0 and SaveManager.slot_state(1) == &"playable",
		"old primary + old backup highlights Continue and is not misread as empty")
	# Click New Run -> must ask overwrite confirmation; cancelling leaves bytes identical
	_tap(app.title.item_rect(1).get_center())
	_check(app.menu.visible and app.dungeon == null, "New Run on old save opens overwrite confirmation")
	_key(KEY_ESCAPE)
	_check(not app.menu.visible and _read_raw("slot_1_run.json") == m3a_text and _read_raw("slot_1_run.json.bak") == m2_text,
		"cancelling overwrite leaves old primary and backup byte-identical")


func _corruption_protection_and_recovery() -> void:
	# 1. Corrupt primary + valid M3A backup -> recovers via SaveManager & TitleScreen
	_clear_temp_files()
	var m3a_text: String = FileAccess.get_file_as_string("res://tests/fixtures/m3a_run.json")
	_write_raw("slot_1_run.json", "{ broken primary json")
	_write_raw("slot_1_run.json.bak", m3a_text)
	_boot()
	_check(app.title.can_continue() and SaveManager.slot_state(1) == &"playable",
		"corrupt primary with valid old backup recovers as playable")
	_key(KEY_ENTER)
	await _ticks(3)
	_check(app.dungeon != null and app.dungeon.run.map.layout == Gen.M3A, "recovered M3A backup launches cleanly")

	# 2. Both primary and backup corrupted -> protected, NEVER treated as empty or silently overwritten
	_clear_temp_files()
	var bad_main: String = "{ corrupted run primary"
	var bad_bak: String = "{\"mode\":\"wuwang\",\"bad\":true}"
	_write_raw("slot_1_run.json", bad_main)
	_write_raw("slot_1_run.json.bak", bad_bak)
	_boot()
	_check(SaveManager.slot_state(1) == &"corrupted" and not app.title.can_continue(),
		"double-corrupted slot reports corrupted state and disables Continue")
	# Attempting New Run opens protection dialog instead of silently overwriting
	_tap(app.title.item_rect(1).get_center())
	_check(app.menu.visible and app.dungeon == null, "clicking New Run on corrupted slot opens protection dialog")
	# Cancel / return leaves BOTH corrupted files completely untouched
	_key(KEY_ESCAPE)
	_check(not app.menu.visible and _read_raw("slot_1_run.json") == bad_main and _read_raw("slot_1_run.json.bak") == bad_bak,
		"cancelling protection dialog preserves corrupted primary & backup untouched")
	# Choosing option 0 (switch slot) moves to slot 2 without touching slot 1
	_tap(app.title.item_rect(1).get_center())
	_key(KEY_1)
	_check(app.title.slot == 2 and _read_raw("slot_1_run.json") == bad_main and _read_raw("slot_1_run.json.bak") == bad_bak,
		"choosing switch-slot from protection dialog leaves slot 1 files untouched")

	# 3. Only corrupted .bak present (no primary) -> also protected, not treated as empty
	_clear_temp_files()
	_write_raw("slot_1_run.json.bak", bad_bak)
	_boot()
	_check(SaveManager.slot_state(1) == &"corrupted" and not app.title.can_continue(),
		"corrupt backup alone is protected and not treated as empty")
	_tap(app.title.item_rect(1).get_center())
	_check(app.menu.visible and app.dungeon == null, "New Run with corrupt backup alone triggers protection dialog")
	_key(KEY_ESCAPE)
	_check(_read_raw("slot_1_run.json.bak") == bad_bak and not FileAccess.file_exists(temp.path_join("slot_1_run.json")),
		"cancelling leaves corrupt backup untouched and creates no primary")

	# 4. Explicit opt-in clear (option 2) clears corrupted files and starts new run
	_tap(app.title.item_rect(1).get_center())
	_key(KEY_3)
	await _ticks(3)
	_check(app.dungeon != null and SaveManager.slot_state(1) == &"playable",
		"explicit opt-in reset clears corrupted slot and starts fresh v3 run")


func _future_version_all_four_files() -> void:
	var cases: Array[Dictionary] = [
		{"file": "slot_1_meta.json", "payload": JSON.stringify({"schema_version": 99}, "\t", true, true), "layer": &"meta"},
		{"file": "slot_1_meta.json.bak", "payload": JSON.stringify({"schema_version": 99}, "\t", true, true), "layer": &"meta"},
		{"file": "slot_1_run.json", "payload": JSON.stringify({"schema_version": 1, "mode": "wuwang", "expedition_version": 99}, "\t", true, true), "layer": &"run"},
		{"file": "slot_1_run.json.bak", "payload": JSON.stringify({"schema_version": 1, "mode": "wuwang", "expedition_version": 2, "layout_version": 99}, "\t", true, true), "layer": &"run"},
	]
	var dummy_run := Run.new()
	dummy_run.start(7726, {}, Gen.CURRENT)
	for entry: Dictionary in cases:
		_clear_temp_files()
		var fname: String = entry.file
		var payload: String = entry.payload
		_write_raw(fname, payload)
		# Also put a valid older file on the sibling path so fallback inspection & rotation are tested!
		if fname == "slot_1_run.json":
			_write_raw("slot_1_run.json.bak", JSON.stringify(dummy_run.serialize(), "\t", true, true))
		elif fname == "slot_1_run.json.bak":
			_write_raw("slot_1_run.json", JSON.stringify(dummy_run.serialize(), "\t", true, true))
		_boot()
		_check(SaveManager.has_newer_save(1) and SaveManager.slot_state(1) == &"future" and not app.title.can_continue(),
			"future version in %s locks slot read-only" % fname)
		# TitleScreen click cannot start or alter bytes
		_tap(app.title.item_rect(1).get_center())
		_check(app.menu.visible and app.dungeon == null, "title blocks start for future " + fname)
		_key(KEY_ENTER)
		# Direct SaveManager write/clear/settle/playable_run cannot bypass protection
		_check(SaveManager.save_run(1, dummy_run.serialize()) == ERR_FILE_UNRECOGNIZED,
			"save_run refuses future " + fname)
		_check(SaveManager.save_meta(1, SaveManager.default_meta()) == ERR_FILE_UNRECOGNIZED,
			"save_meta refuses future " + fname)
		_check(SaveManager.clear_run(1) == ERR_FILE_UNRECOGNIZED, "clear_run refuses future " + fname)
		_check(SaveManager.clear_unreadable_slot(1) == ERR_FILE_UNRECOGNIZED, "clear_unreadable_slot refuses future " + fname)
		_check(SaveManager.settle(1, dummy_run, true) == ERR_FILE_UNRECOGNIZED, "settle refuses future " + fname)
		var _inspected: Dictionary = SaveManager.playable_run(1)
		_check(_read_raw(fname) == payload, "original bytes of %s preserved 100%% verbatim" % fname)


func _three_slot_isolation_and_tamper() -> void:
	_clear_temp_files()
	var m3a_text: String = FileAccess.get_file_as_string("res://tests/fixtures/m3a_run.json")
	var bad_text: String = "{ corrupt slot 2 }"
	var future_text: String = JSON.stringify({"schema_version": 1, "mode": "wuwang", "expedition_version": 2, "layout_version": 99})
	_write_raw("slot_1_run.json", m3a_text)
	_write_raw("slot_2_run.json", bad_text)
	_write_raw("slot_3_run.json", future_text)
	_boot()
	_check(SaveManager.slot_state(1) == &"playable" and SaveManager.slot_state(2) == &"corrupted" and SaveManager.slot_state(3) == &"future",
		"mixed 3-slot states recognized independently")
	# Cycle slots, enter practice, attempt checkpoint, return, restart app
	_key(KEY_RIGHT) # slot 2
	_check(app.title.slot == 2 and not app.title.can_continue(), "slot 2 corrupted cannot continue")
	_tap(app.title.item_rect(2).get_center(), false) # Practice mode on corrupted slot 2
	await _ticks(2)
	_check(app.practice != null and app.practice.save_checkpoint() == ERR_FILE_UNRECOGNIZED,
		"practice mode refuses to overwrite corrupted slot 2")
	_key(KEY_ESCAPE)
	_key(KEY_2)
	await get_tree().process_frame
	_key(KEY_RIGHT) # slot 3 (future)
	_check(app.title.slot == 3 and not app.title.can_continue(), "slot 3 future cannot continue")
	_tap(app.title.item_rect(2).get_center(), false) # Practice mode on future slot 3
	await _ticks(2)
	_check(app.practice != null and app.practice.save_checkpoint() == ERR_FILE_UNRECOGNIZED,
		"practice mode refuses to overwrite future slot 3")
	_key(KEY_ESCAPE)
	_key(KEY_2)
	await get_tree().process_frame
	_boot()
	_check(_read_raw("slot_1_run.json") == m3a_text and _read_raw("slot_2_run.json") == bad_text and _read_raw("slot_3_run.json") == future_text,
		"cycling slots, practice mode, and restart leave all three slots isolated and verbatim")
	# Tamper rejections: live run must not be mutated on failed restore
	var live := Run.new()
	live.start(7726, {}, Gen.CURRENT)
	live.current = "r3"
	live.visits["r3"] = Run.Visit.new()
	var valid_v3: Dictionary = live.serialize()
	# 1. Forged position below FLOOR_Y when slab is still intact
	var bad_crypt := valid_v3.duplicate(true)
	bad_crypt.position = [436.0, 320.0]
	_check(not live.restore(bad_crypt) and live.current == "r3" and is_equal_approx(live.position.y, 239.0),
		"forged sunken-crypt position with intact slab rejected without mutating live run")
	# 2. Forged position below FLOOR_Y outside crypt X bounds even with broken slab
	var bad_oob := valid_v3.duplicate(true)
	bad_oob.progress.r3["broken_slabs"] = [0]
	bad_oob.position = [120.0, 320.0]
	_check(not Run.valid_data(bad_oob), "forged subterranean position outside crypt bounds rejected")
	# 3. Forged ineligible gadget synergy in v3 save
	var bad_syn := valid_v3.duplicate(true)
	bad_syn.extras.gadget_synergies = [["vs_behind"], []]
	_check(not Run.valid_data(bad_syn), "v3 save rejects ineligible Bomb vs_behind synergy")
	# 4. Forged room map
	var bad_map := valid_v3.duplicate(true)
	bad_map.room_map.r3.crypts = []
	_check(not Run.valid_data(bad_map), "v3 save rejects tampered crypt geometry in room_map")
	if is_instance_valid(app):
		app.free()
