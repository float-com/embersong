extends "res://tests/m2_suite.gd"
## M3B.4 regression suite covering the 3 P0/P1 save ownership & counter overflow fixes:
## 1. P0: Boss Gate handoff carries has_persisted_checkpoint so an interleaved replacement
##    run B (main=B, bak=B) is NEVER overwritten by BossArena's deferred or manual checkpoint.
## 2. P1: Pre-kill immediate achievement/lore/outfit writes verify slot ownership read-only
##    so stale runs NEVER pollute a replacement slot's meta or recreate files on a deleted slot.
## 3. P1: Overflowing float counters (1e20 / 2e20) are rejected before int conversion in both
##    Run.valid_data() and SaveManager, falling back cleanly to healthy .bak.

const AppScene = preload("res://src/world/embersong.tscn")
const App = preload("res://src/world/embersong.gd")
const BossArenaScene = preload("res://src/world/boss_arena.tscn")
const BossArenaScript = preload("res://src/world/boss_arena.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")

var screen: SubViewport


func exercise() -> bool:
	var prev_cfg: String = SettingsManager.get_settings_path()
	var cfg_path: String = temp.path_join("m3b4_settings.cfg")
	SettingsManager.configure_path(cfg_path)
	SettingsManager.reset_defaults()

	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.world_2d = World2D.new()
	add_child(screen)

	await _item1_gate_handoff_preserves_replacement()
	await _item2_stale_kill_meta_isolation()
	await _item3_overflowing_counter_rejection()

	SettingsManager.configure_path(prev_cfg)
	return true


func _clear_slots() -> void:
	for fname: String in DirAccess.get_files_at(temp):
		if fname.begins_with("slot_"):
			DirAccess.remove_absolute(temp.path_join(fname))


func _write_json(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t", true, true))
	f.close()


func _slot_hashes(slot: int) -> Dictionary:
	var out: Dictionary = {}
	for name: String in [
		"slot_%d_meta.json" % slot, "slot_%d_meta.json.bak" % slot,
		"slot_%d_run.json" % slot, "slot_%d_run.json.bak" % slot,
	]:
		var p: String = temp.path_join(name)
		out[name] = FileAccess.get_sha256(p) if FileAccess.file_exists(p) else "<missing>"
	return out


func _make_boss_run(run_seed: int = 7726, heat: int = 0) -> Run:
	var r := Run.new()
	r.start(run_seed, SaveManager.default_meta(), Gen.CURRENT, heat, Run.VERSION)
	r.current = r.map.gate_id
	r.visits[r.current] = Run.Visit.new()
	r.enter_boss_arena()
	return r


func _spawn_boss_arena(slot: int, r: Run) -> BossArenaScript:
	HitstopManager.clear()
	InputRouter.clear()
	var a := BossArenaScene.instantiate() as BossArenaScript
	a.save_slot = slot
	a.run = r
	screen.add_child(a)
	return a


func _write_replacement_b(slot: int) -> String:
	var clean: Dictionary = SaveManager.default_meta()
	var b := Run.new()
	b.start(3258, clean, Gen.CURRENT, 0, Run.VERSION)
	for _i: int in 2:
		SaveManager.save_meta(slot, clean)
		SaveManager.save_run(slot, b.serialize())
	return b.run_id


func _item1_gate_handoff_preserves_replacement() -> void:
	# 1a. Interleaved Run B (main=B, bak=B) written during Boss Gate handoff MUST survive
	# BOTH BossArena's deferred auto-checkpoint AND manual interact checkpoint byte-for-byte!
	_clear_slots()
	var r_a := Run.new()
	r_a.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
	r_a.current = r_a.map.gate_id
	r_a.visits[r_a.current] = Run.Visit.new()
	SaveManager.save_run(1, r_a.serialize())
	var app := AppScene.instantiate() as App
	screen.add_child(app)
	app._play(r_a)
	await _ticks(3)
	var g := app.dungeon
	for pt: Stage.Point in g.level.points:
		if pt.type == &"finish":
			g.level.player.position = pt.at
	var state_box: Dictionary = {"b_id": "", "hashes": {}}
	g.boss_arena_requested.connect(func(_old: Run) -> void:
		state_box["b_id"] = _write_replacement_b(1)
		state_box["hashes"] = _slot_hashes(1)
	)
	var opened_gate: bool = g.interact() and g._mode == &"finish"
	g._choice(0)
	await _ticks(6)
	var a := app.boss_arena
	var hashes_after_auto: Dictionary = _slot_hashes(1)
	var auto_err: Error = a.last_save if is_instance_valid(a) else ERR_BUG
	InputRouter.buffer_action(&"interact")
	await _ticks(4)
	var hashes_after_manual: Dictionary = _slot_hashes(1)
	var manual_err: Error = a.last_save if is_instance_valid(a) else ERR_BUG
	var main_raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(temp.path_join("slot_1_run.json")))
	var bak_raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(temp.path_join("slot_1_run.json.bak")))
	var b_id: String = String(state_box["b_id"])
	_check(opened_gate and is_instance_valid(a) and r_a.has_persisted_checkpoint
		and auto_err == ERR_ALREADY_IN_USE and manual_err == ERR_ALREADY_IN_USE
		and hashes_after_auto == state_box["hashes"] and hashes_after_manual == state_box["hashes"]
		and String(main_raw.get("run_id", "")) == b_id and String(bak_raw.get("run_id", "")) == b_id,
		"M3B.4 Item1 Boss Gate handoff preserves interleaved replacement run B main+bak+meta across auto and manual checkpoints")
	get_tree().paused = false
	app.free()
	await get_tree().process_frame

	# 1b. Normal Gate handoff (same run, no replacement) still saves BossArena checkpoint cleanly!
	_clear_slots()
	var r_ok := Run.new()
	r_ok.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
	r_ok.current = r_ok.map.gate_id
	r_ok.visits[r_ok.current] = Run.Visit.new()
	SaveManager.save_run(1, r_ok.serialize())
	var app2 := AppScene.instantiate() as App
	screen.add_child(app2)
	app2._play(r_ok)
	await _ticks(3)
	for pt: Stage.Point in app2.dungeon.level.points:
		if pt.type == &"finish":
			app2.dungeon.level.player.position = pt.at
	app2.dungeon.interact()
	app2.dungeon._choice(0)
	await _ticks(6)
	var a2 := app2.boss_arena
	var disk_ok: Dictionary = SaveManager.peek_run(1)
	_check(is_instance_valid(a2) and a2.last_save == OK
		and String(disk_ok.get("run_id", "")) == r_ok.run_id
		and String(disk_ok.extras.stage) == "boss_arena",
		"M3B.4 Item1 normal Boss Gate handoff continues saving BossArena checkpoint cleanly")
	get_tree().paused = false
	app2.free()
	await get_tree().process_frame


func _item2_stale_kill_meta_isolation() -> void:
	# 2a. Slot replaced by B BEFORE lethal low-HP Blossom Seal hit: ZERO meta/bak/run mutations!
	# 2b. Slot deleted BEFORE lethal low-HP Blossom Seal hit: ZERO file recreation!
	for mode: String in ["before_hit", "deleted"]:
		_clear_slots()
		var r := _make_boss_run(7726, 0)
		r.state.hp = 10.0
		var a := _spawn_boss_arena(1, r)
		await _ticks(4)
		a.boss._enter_kneel(false)
		HitstopManager.clear()
		a.boss.health = 1.0
		a.boss.phase = 2
		a.boss.phase2_triggered = true
		a.boss.invuln_left = 0.0
		a.boss.blossom.apply(3)
		a.checkpoint()
		if mode == "deleted":
			SaveManager.delete_slot(1)
		else:
			_write_replacement_b(1)
		var hashes_before: Dictionary = _slot_hashes(1)
		InputRouter.buffer_action(&"gadget_2")
		await _ticks(5)
		var meta_after: Dictionary = SaveManager.peek_meta(1)
		_check(a.boss.health == 0.0 and a._mode == &"slot_conflict"
			and _slot_hashes(1) == hashes_before
			and not Achievements.is_unlocked(meta_after, Achievements.FIRST_SEAL)
			and not Achievements.is_unlocked(meta_after, Achievements.EDGE_OF_DEATH)
			and not (meta_after.unlocked_outfits as Array).has(String(Outfits.REINDEER_ID))
			and int(meta_after.lifetime_stats.clears) == 0,
			"M3B.4 Item2 stale lethal seal (%s) triggers slot_conflict without mutating or recreating meta/run files" % mode)
		get_tree().paused = false
		a.free()
		await get_tree().process_frame

	# 2c. Stale DungeonBuilder cannot write achievements or lore to a replacement slot!
	_clear_slots()
	var r_d := Run.new()
	r_d.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
	var g := Builder.new()
	g.save_slot = 1
	g.run = r_d
	screen.add_child(g)
	await _ticks(3)
	g.checkpoint()
	_write_replacement_b(1)
	var dun_hashes: Dictionary = _slot_hashes(1)
	GameEvents.seal_detonated.emit({"carriers": 2, "in_dungeon": true})
	GameEvents.enemy_killed_detail.emit({"kind": Gen.GOLEM, "is_elite": true, "is_boss": false, "pre_hp_fraction": 0.10, "in_dungeon": true})
	g._poem(&"moon_ferry")
	await _ticks(2)
	var m_dun: Dictionary = SaveManager.peek_meta(1)
	_check(_slot_hashes(1) == dun_hashes
		and not Achievements.is_unlocked(m_dun, Achievements.FIRST_SEAL)
		and not Achievements.is_unlocked(m_dun, Achievements.EDGE_OF_DEATH)
		and (m_dun.discovered_lore as Array).is_empty(),
		"M3B.4 Item2 stale DungeonBuilder refuses writing achievements or lore into replacement slot")
	get_tree().paused = false
	g.free()
	await get_tree().process_frame


func _item3_overflowing_counter_rejection() -> void:
	_clear_slots()
	var a := _spawn_boss_arena(1, _make_boss_run(7726, 0))
	await _ticks(4)
	a.checkpoint()
	var healthy: Dictionary = SaveManager.peek_run(1)
	get_tree().paused = false
	a.free()
	await get_tree().process_frame

	var p: String = temp.path_join("slot_1_run.json")
	# Both equal overflowing (1e20 / 1e20) and unequal overflowing (1e20 / 2e20) MUST be rejected
	# and fall back cleanly to healthy .bak with live=0, checkpoint=OK, and clean Boss kill!
	for inner_val: float in [1e20, 2e20]:
		var bad: Dictionary = healthy.duplicate(true)
		bad.extras.boss_parry_breaks = 1e20
		bad.extras.boss.parry_breaks = inner_val
		_write_json(p + ".bak", healthy)
		_write_json(p, bad)
		var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
		var chosen: Dictionary = SaveManager.playable_run(1)
		var r_rec := Run.new()
		var ok_rec: bool = r_rec.restore(chosen)
		var a_rec := _spawn_boss_arena(1, r_rec)
		await _ticks(4)
		var cp_err: Error = a_rec.checkpoint()
		a_rec.boss.receive_player_hit(a_rec.boss.maximum_hp * 2.0, Vector2.ZERO, true, a_rec.player)
		await _ticks(3)
		_check(not Run.valid_data(parsed) and Run.valid_data(healthy)
			and ok_rec and int(chosen.extras.boss.parry_breaks) == 0 and r_rec.boss_parry_breaks == 0
			and a_rec.boss._parry_break_count == 0 and cp_err == OK
			and a_rec._mode == &"" and a_rec.last_save == OK,
			"M3B.4 Item3 overflowing parry_breaks (1e20 / %s) rejected cleanly with healthy .bak fallback" % str(inner_val))
		get_tree().paused = false
		a_rec.free()
		await get_tree().process_frame

	# Also verify outer=0/inner=1e20, kills=1e20, meta.soul_crystals=1e20 rejected while normal matched/omitted pass!
	var bad_inner_only: Dictionary = healthy.duplicate(true); bad_inner_only.extras.boss.parry_breaks = 1e20
	var bad_kills: Dictionary = healthy.duplicate(true); bad_kills.kills = 1e20
	var ok_matched: Dictionary = healthy.duplicate(true); ok_matched.extras.boss_parry_breaks = 2; ok_matched.extras.boss.parry_breaks = 2
	var ok_omitted: Dictionary = healthy.duplicate(true); ok_omitted.extras.boss.erase("parry_breaks")
	var bad_meta: Dictionary = SaveManager.default_meta(); bad_meta.soul_crystals = 1e20
	_check(not Run.valid_data(bad_inner_only) and not Run.valid_data(bad_kills)
		and Run.valid_data(ok_matched) and Run.valid_data(ok_omitted)
		and SaveManager.save_meta(2, bad_meta) == ERR_INVALID_PARAMETER,
		"M3B.4 Item3 safe counter bound rejects 1e20 across run and meta while preserving normal matched/omitted counts")
