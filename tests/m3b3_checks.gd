extends "res://tests/m2_suite.gd"
## M3B.3 regression suite covering all 6 Codex M3B.2 independent review items:
## 1. Stale terminal retry slot-ownership protection (same-run retry pays once;
##    stale retry after new run / cleared slot / training slot preserves all 4
##    slot files byte-for-byte with zero payout; stale abandon cannot delete another run).
## 2. Boss Flame Pillar non-lethal and lethal hits (100->82 HP and 1->0 HP defeat
##    settle cleanly with zero out-of-bounds array error and halted Boss physics).
## 3. Blossom Seal non-lethal & lethal Boss killing blow + deferred in-run
##    achievements across retry_pending and cold restart (FIRST_SEAL, EDGE_OF_DEATH,
##    REINDEER_ID, strict tamper rejection, and standalone preview isolation).
## 4. Strict Boss snapshot validation (negative/mismatched inner parry_breaks and
##    positive Boss HP 1.0/0.002/0.001/0.0005/0.00001 on victory all rejected and
##    fall back cleanly to healthy .bak).
## 5. Transactional shop purchase under both run-only and meta-only write failures
##    (zero unpaid permanent weapon unlock, full rollback in RAM & disk, clean rebuy).
## 6. Mixed Gamepad + F9 Touch overlay layout across BossArena, Dungeon, and Courtyard
##    (compact 4-cell dock with gamepad button labels preserved, zero overlap against
##    joystick and all right-side touch buttons on both phone and tablet presets).

const BossArenaScene = preload("res://src/world/boss_arena.tscn")
const BossArenaScript = preload("res://src/world/boss_arena.gd")
const Courtyard = preload("res://src/world/training_courtyard.gd")
const HubScene = preload("res://src/world/wangsheng_hub.tscn")
const HubScript = preload("res://src/world/wangsheng_hub.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const Touch = preload("res://src/ui/touch_controls.gd")
const UiType = preload("res://src/ui/ui_type.gd")

var screen: SubViewport


func exercise() -> bool:
	var prev_cfg: String = SettingsManager.get_settings_path()
	var prev_dev: StringName = InputRouter.active_device
	var prev_pad_id: int = InputRouter.gamepad_id
	var cfg_path: String = temp.path_join("m3b3_settings.cfg")
	SettingsManager.configure_path(cfg_path)
	SettingsManager.reset_defaults()

	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.world_2d = World2D.new()
	add_child(screen)

	await _item1_stale_retry_slot_ownership()
	await _item2_flame_pillar_lethal_stability()
	await _item3_seal_kill_and_retry_achievements()
	await _item4_strict_boss_snapshot_validation()
	await _item5_shop_write_failure_atomicity()
	await _item6_mixed_gamepad_touch_layout()

	InputRouter.active_device = prev_dev
	InputRouter.gamepad_id = prev_pad_id
	SettingsManager.configure_path(prev_cfg)
	return true


func _clear_slots() -> void:
	for fname: String in DirAccess.get_files_at(temp):
		if fname.begins_with("slot_"):
			DirAccess.remove_absolute(temp.path_join(fname))
	for dname: String in DirAccess.get_directories_at(temp):
		if dname.begins_with("slot_"):
			_remove_dir_recursive(temp.path_join(dname))


func _remove_dir_recursive(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	for fn: String in DirAccess.get_files_at(dir_path):
		DirAccess.remove_absolute(dir_path.path_join(fn))
	for sub: String in DirAccess.get_directories_at(dir_path):
		_remove_dir_recursive(dir_path.path_join(sub))
	DirAccess.remove_absolute(dir_path)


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


func _tap_vp(vp: Viewport, at: Vector2, touch: bool = false) -> void:
	for pressed: bool in [true, false]:
		if touch:
			var e := InputEventScreenTouch.new()
			e.index = 0
			e.position = at
			e.pressed = pressed
			vp.push_input(e, true)
		else:
			var m := InputEventMouseButton.new()
			m.position = at
			m.pressed = pressed
			m.button_index = MOUSE_BUTTON_LEFT
			vp.push_input(m, true)


func _key_vp(vp: Viewport, code: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = pressed
		vp.push_input(e, true)


func _item1_stale_retry_slot_ownership() -> void:
	# 1a. Same-run retry_pending succeeds and pays exactly once.
	_clear_slots()
	var meta_path: String = temp.path_join("slot_1_meta.json")
	var run_path: String = temp.path_join("slot_1_run.json")
	var r_same := _make_boss_run(7726, 0)
	var a_same := _spawn_boss_arena(1, r_same)
	await _ticks(4)
	a_same.checkpoint()
	var base_meta: Dictionary = SaveManager.default_meta()
	SaveManager.save_meta(1, base_meta)
	_write_json(meta_path, {"schema_version": 999})
	a_same.boss.receive_player_hit(a_same.boss.maximum_hp * 2.0, Vector2.ZERO, true, a_same.player)
	await _ticks(2)
	var entered_pending_same: bool = a_same._mode == &"retry_pending" and a_same.last_save == ERR_FILE_UNRECOGNIZED
	_write_json(meta_path, base_meta)
	_tap_vp(screen, a_same.menu._item_rect(0).get_center(), false)
	await _ticks(3)
	var m_same: Dictionary = SaveManager.load_meta(1)
	_check(entered_pending_same and a_same.ended and a_same._mode == &"result" and a_same.last_save == OK
		and String(m_same.get("settled_run", "")) == r_same.run_id
		and int(m_same.lifetime_stats.clears) == 1
		and not FileAccess.file_exists(run_path) and not FileAccess.file_exists(run_path + ".bak"),
		"M3B.3 Item1 same-run retry_pending settles once and clears run + bak")
	get_tree().paused = false
	a_same.free()
	await get_tree().process_frame

	# 1b. Stale retry_pending after new Run B saved twice to slot 1 (main=B, bak=B):
	# MUST refuse overwrite/pay/clear and keep ALL 4 files of slot 1 byte-for-byte identical!
	_clear_slots()
	var r_old := _make_boss_run(7726, 0)
	var a_old := _spawn_boss_arena(1, r_old)
	await _ticks(4)
	a_old.checkpoint()
	SaveManager.save_meta(1, base_meta)
	_write_json(meta_path, {"schema_version": 999})
	a_old.boss.receive_player_hit(a_old.boss.maximum_hp * 2.0, Vector2.ZERO, true, a_old.player)
	await _ticks(2)
	_write_json(meta_path, base_meta)
	var r_new := Run.new()
	r_new.start(3258, base_meta, Gen.CURRENT, 0, Run.VERSION)
	var s1: Error = SaveManager.save_run(1, r_new.serialize())
	var s2: Error = SaveManager.save_run(1, r_new.serialize())
	var hashes_before: Dictionary = _slot_hashes(1)
	_tap_vp(screen, a_old.menu._item_rect(0).get_center(), false)
	await _ticks(3)
	var hashes_after: Dictionary = _slot_hashes(1)
	var m_after: Dictionary = SaveManager.load_meta(1)
	var disk_after: Dictionary = SaveManager.playable_run(1)
	var ended_before_exit: bool = a_old.ended
	# Esc must not dismiss slot_conflict, and clicking exit emits returned_to_title without touching disk!
	_key_vp(screen, KEY_ESCAPE)
	await _ticks(1)
	var stays_modal: bool = a_old.menu.visible and a_old._mode == &"slot_conflict"
	var exit_state: Dictionary = {"title": false}
	a_old.returned_to_title.connect(func() -> void: exit_state["title"] = true)
	_tap_vp(screen, a_old.menu._item_rect(1).get_center(), false)
	await _ticks(1)
	_check(s1 == OK and s2 == OK and a_old.last_save == ERR_ALREADY_IN_USE
		and not ended_before_exit and a_old.ended
		and stays_modal and bool(exit_state["title"])
		and String(disk_after.get("run_id", "")) == r_new.run_id
		and FileAccess.file_exists(run_path) and FileAccess.file_exists(run_path + ".bak")
		and String(m_after.get("settled_run", "")) == "" and int(m_after.lifetime_stats.clears) == 0
		and hashes_after == hashes_before and _slot_hashes(1) == hashes_before,
		"M3B.3 Item1 stale retry preserves replacement run main+bak+meta byte-for-byte with zero payout and clean exit")
	get_tree().paused = false
	a_old.free()
	await get_tree().process_frame

	# 1c. Stale retry after slot 1 was replaced by a Training Courtyard save (no run_id) OR cleared to empty!
	_clear_slots()
	var r_t := _make_boss_run(7726, 0)
	var a_t := _spawn_boss_arena(1, r_t)
	await _ticks(4)
	a_t.checkpoint()
	SaveManager.save_meta(1, base_meta)
	_write_json(meta_path, {"schema_version": 999})
	a_t.boss.receive_player_hit(a_t.boss.maximum_hp * 2.0, Vector2.ZERO, true, a_t.player)
	await _ticks(2)
	_write_json(meta_path, base_meta)
	var train_snap: Dictionary = SaveManager.default_run()
	train_snap["room_id"] = "training_courtyard"
	SaveManager.save_run(1, train_snap)
	var train_hashes: Dictionary = _slot_hashes(1)
	_tap_vp(screen, a_t.menu._item_rect(0).get_center(), false)
	await _ticks(2)
	var train_preserved: bool = a_t._mode == &"slot_conflict" and a_t.last_save == ERR_ALREADY_IN_USE and _slot_hashes(1) == train_hashes
	# Also verify verify_run_slot rejects cleared/empty slot when require_existing=true
	SaveManager.clear_run(1)
	var empty_rejected: bool = SaveManager.verify_run_slot(1, r_t.run_id, true) == ERR_ALREADY_IN_USE
	_check(train_preserved and empty_rejected,
		"M3B.3 Item1 stale retry refuses overwriting training courtyard save and rejects cleared slot")
	get_tree().paused = false
	a_t.free()
	await get_tree().process_frame

	# 1d. Stale abandon_confirm cannot delete another run that replaced the slot!
	_clear_slots()
	var r_ab := _make_boss_run(7726, 0)
	var a_ab := _spawn_boss_arena(1, r_ab)
	await _ticks(4)
	a_ab.checkpoint()
	var r_other := Run.new()
	r_other.start(4444, base_meta, Gen.CURRENT, 0, Run.VERSION)
	SaveManager.save_run(1, r_other.serialize())
	var other_hashes: Dictionary = _slot_hashes(1)
	a_ab.pause_boss()
	a_ab._on_menu_choice(3) # abandon_confirm
	a_ab._on_menu_choice(1) # confirm abandon
	await _ticks(1)
	_check(a_ab._mode == &"slot_conflict" and a_ab.last_save == ERR_ALREADY_IN_USE
		and _slot_hashes(1) == other_hashes
		and String(SaveManager.playable_run(1).get("run_id", "")) == r_other.run_id,
		"M3B.3 Item1 stale BossArena abandon_confirm refuses clearing another run's slot")
	get_tree().paused = false
	a_ab.free()
	await get_tree().process_frame


func _item2_flame_pillar_lethal_stability() -> void:
	# 2a. Non-lethal flame pillar hit (100 HP -> 82 HP)
	_clear_slots()
	var r_ok := _make_boss_run(7726, 0)
	r_ok.state.hp = 100.0
	var a_ok := _spawn_boss_arena(1, r_ok)
	await _ticks(4)
	a_ok.boss.phase = 2
	a_ok.boss.phase2_triggered = true
	a_ok.boss.health = a_ok.boss.maximum_hp * 0.42
	a_ok.player._invulnerable_left = 0.0
	a_ok.boss.start_move(&"flame_pillars", a_ok.player)
	for _i: int in 90:
		await _ticks(1)
		if not a_ok.boss.pillars.is_empty():
			break
	a_ok.player.position = Vector2(float(a_ok.boss.pillars[0].x), 239.99)
	a_ok.boss.move = &"idle"
	a_ok.boss._attack_cooldown = 99.0
	a_ok.checkpoint()
	await _ticks(60)
	var hp_after_hit: float = r_ok.state.hp
	await _ticks(85)
	_check(is_equal_approx(hp_after_hit, 82.0) and is_equal_approx(r_ok.state.hp, 82.0)
		and not a_ok.ended and r_ok.pending_settlement == ""
		and a_ok.boss.pillars.is_empty(),
		"M3B.3 Item2 non-lethal flame pillar deals 18 damage cleanly (100->82 HP) and expires all pillars")
	get_tree().paused = false
	a_ok.free()
	await get_tree().process_frame

	# 2b. Lethal flame pillar hit (1 HP -> 0 HP) on BOTH index 0 AND mid-loop index 2 settles cleanly with zero crash!
	for target_idx: int in [0, 2]:
		_clear_slots()
		var r_die := _make_boss_run(7726, 0)
		r_die.state.hp = 1.0
		var a_die := _spawn_boss_arena(1, r_die)
		await _ticks(4)
		a_die.boss.phase = 2
		a_die.boss.phase2_triggered = true
		a_die.boss.health = a_die.boss.maximum_hp * 0.42
		a_die.player._invulnerable_left = 0.0
		a_die.boss.start_move(&"flame_pillars", a_die.player)
		for _i: int in 90:
			await _ticks(1)
			if not a_die.boss.pillars.is_empty():
				break
		var pick_idx: int = mini(target_idx, a_die.boss.pillars.size() - 1)
		a_die.player.position = Vector2(float(a_die.boss.pillars[pick_idx].x), 239.99)
		a_die.checkpoint()
		await _ticks(95)
		var m_die: Dictionary = SaveManager.load_meta(1)
		_check(is_equal_approx(r_die.state.hp, 0.0) and a_die.ended and not a_die.cleared
			and r_die.pending_settlement == "defeat" and a_die.boss.pillars.is_empty()
			and not a_die.boss.is_physics_processing()
			and String(m_die.get("settled_run", "")) == r_die.run_id
			and int(m_die.lifetime_stats.runs) == 1 and int(m_die.lifetime_stats.clears) == 0,
			"M3B.3 Item2 lethal flame pillar index %d settles defeat cleanly, clears pillars, and halts Boss physics" % pick_idx)
		get_tree().paused = false
		a_die.free()
		await get_tree().process_frame


func _item3_seal_kill_and_retry_achievements() -> void:
	# 3a. Non-lethal Blossom Seal detonation credits FIRST_SEAL immediately
	_clear_slots()
	var r_nl := _make_boss_run(7726, 0)
	r_nl.state.hp = 10.0
	var a_nl := _spawn_boss_arena(1, r_nl)
	await _ticks(4)
	a_nl.boss._enter_kneel(false)
	HitstopManager.clear()
	a_nl.boss.health = 350.0
	a_nl.boss.phase = 2
	a_nl.boss.phase2_triggered = true
	a_nl.boss.invuln_left = 0.0
	a_nl.boss.blossom.apply(3)
	a_nl.checkpoint()
	InputRouter.buffer_action(&"gadget_2")
	await _ticks(4)
	var m_nl: Dictionary = SaveManager.load_meta(1)
	_check(a_nl.boss.health > 0.0 and a_nl.boss.blossom.stacks == 0
		and Achievements.is_unlocked(m_nl, Achievements.FIRST_SEAL)
		and not Achievements.is_unlocked(m_nl, Achievements.EDGE_OF_DEATH)
		and not (m_nl.unlocked_outfits as Array).has(String(Outfits.REINDEER_ID))
		and String(m_nl.get("settled_run", "")) == "",
		"M3B.3 Item3 non-lethal Blossom Seal credits FIRST_SEAL without premature EDGE_OF_DEATH or settlement")
	get_tree().paused = false
	a_nl.free()
	await get_tree().process_frame

	# 3b. Lethal low-HP Blossom Seal killing blow (healthy storage) credits FIRST_SEAL + EDGE_OF_DEATH + REINDEER_ID!
	_clear_slots()
	var r_lk := _make_boss_run(7726, 0)
	r_lk.state.hp = 10.0
	var a_lk := _spawn_boss_arena(1, r_lk)
	await _ticks(4)
	a_lk.boss._enter_kneel(false)
	HitstopManager.clear()
	a_lk.boss.health = 1.0
	a_lk.boss.phase = 2
	a_lk.boss.phase2_triggered = true
	a_lk.boss.invuln_left = 0.0
	a_lk.boss.blossom.apply(3)
	a_lk.checkpoint()
	InputRouter.buffer_action(&"gadget_2")
	await _ticks(4)
	a_lk._kill_timer = -1.0
	a_lk._settle(true)
	await _ticks(2)
	var m_lk: Dictionary = SaveManager.load_meta(1)
	_check(a_lk.ended and a_lk.cleared and a_lk.boss.health == 0.0
		and Achievements.is_unlocked(m_lk, Achievements.FIRST_SEAL)
		and Achievements.is_unlocked(m_lk, Achievements.EDGE_OF_DEATH)
		and (m_lk.unlocked_outfits as Array).has(String(Outfits.REINDEER_ID))
		and (m_lk.unlocked_outfits as Array).has(String(Outfits.ECLIPSE_ID))
		and String(m_lk.get("settled_run", "")) == r_lk.run_id and int(m_lk.lifetime_stats.clears) == 1,
		"M3B.3 Item3 lethal low-HP Blossom Seal credits FIRST_SEAL, EDGE_OF_DEATH, and winter outfit")
	get_tree().paused = false
	a_lk.free()
	await get_tree().process_frame

	# 3c. Lethal low-HP Blossom Seal with storage blocked -> retry_pending -> recover -> Retry keeps ALL rewards!
	_clear_slots()
	var r_lr := _make_boss_run(7726, 0)
	r_lr.state.hp = 10.0
	var a_lr := _spawn_boss_arena(1, r_lr)
	await _ticks(4)
	a_lr.boss._enter_kneel(false)
	HitstopManager.clear()
	a_lr.boss.health = 1.0
	a_lr.boss.phase = 2
	a_lr.boss.phase2_triggered = true
	a_lr.boss.invuln_left = 0.0
	a_lr.boss.blossom.apply(3)
	a_lr.checkpoint()
	var good_meta: Dictionary = SaveManager.load_meta(1)
	var meta_path: String = temp.path_join("slot_1_meta.json")
	_write_json(meta_path, {"schema_version": 999})
	InputRouter.buffer_action(&"gadget_2")
	await _ticks(4)
	var queued_ok: bool = a_lr._mode == &"retry_pending" and r_lr.earned_achievements.has(String(Achievements.FIRST_SEAL)) and r_lr.earned_achievements.has(String(Achievements.EDGE_OF_DEATH))
	_write_json(meta_path, good_meta)
	_tap_vp(screen, a_lr.menu._item_rect(0).get_center(), false)
	await _ticks(3)
	var m_lr: Dictionary = SaveManager.load_meta(1)
	_check(queued_ok and a_lr.ended and a_lr.cleared
		and Achievements.is_unlocked(m_lr, Achievements.FIRST_SEAL)
		and Achievements.is_unlocked(m_lr, Achievements.EDGE_OF_DEATH)
		and (m_lr.unlocked_outfits as Array).has(String(Outfits.REINDEER_ID))
		and (m_lr.unlocked_outfits as Array).has(String(Outfits.ECLIPSE_ID))
		and String(m_lr.get("settled_run", "")) == r_lr.run_id and int(m_lr.lifetime_stats.clears) == 1,
		"M3B.3 Item3 lethal low-HP Blossom Seal preserves FIRST_SEAL, EDGE_OF_DEATH, and winter outfit across retry_pending")
	var pending_with_ach: Dictionary = r_lr.serialize()
	get_tree().paused = false
	a_lr.free()
	await get_tree().process_frame

	# 3d. Cold restart of persisted pending victory with earned_achievements + strict tamper rejection!
	_clear_slots()
	var bad_settle_only: Dictionary = pending_with_ach.duplicate(true)
	bad_settle_only.extras.earned_achievements = [String(Achievements.ZERO_DAMAGE_BUTTERFLY)]
	var bad_dup: Dictionary = pending_with_ach.duplicate(true)
	bad_dup.extras.earned_achievements = [String(Achievements.FIRST_SEAL), String(Achievements.FIRST_SEAL)]
	var bad_unknown: Dictionary = pending_with_ach.duplicate(true)
	bad_unknown.extras.earned_achievements = ["not_a_real_ach"]
	var r_v2 := Run.new()
	r_v2.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.LEGACY_V2)
	var bad_v2: Dictionary = r_v2.serialize()
	bad_v2.extras["earned_achievements"] = [String(Achievements.FIRST_SEAL)]
	_check(Run.valid_data(pending_with_ach)
		and not Run.valid_data(bad_settle_only)
		and not Run.valid_data(bad_dup)
		and not Run.valid_data(bad_unknown)
		and not Run.valid_data(bad_v2),
		"M3B.3 Item3 earned_achievements accepts legitimate in-run IDs and rejects settlement-only/duplicate/unknown/v2 tampering")
	SaveManager.save_meta(2, SaveManager.default_meta())
	SaveManager.save_run(2, pending_with_ach)
	var r_cold := Run.new()
	var restored_cold: bool = r_cold.restore(SaveManager.load_run(2))
	var a_cold := _spawn_boss_arena(2, r_cold)
	await _ticks(4)
	var m_cold: Dictionary = SaveManager.load_meta(2)
	_check(restored_cold and a_cold.ended and a_cold.cleared
		and Achievements.is_unlocked(m_cold, Achievements.FIRST_SEAL)
		and Achievements.is_unlocked(m_cold, Achievements.EDGE_OF_DEATH)
		and (m_cold.unlocked_outfits as Array).has(String(Outfits.REINDEER_ID))
		and SaveManager.slot_state(2) == &"empty",
		"M3B.3 Item3 cold reload of pending victory grants deferred earned_achievements atomically once")
	get_tree().paused = false
	a_cold.free()
	await get_tree().process_frame

	# 3e. Standalone F6 preview NEVER records or persists achievements on lethal seal detonation!
	_clear_slots()
	SaveManager.save_meta(1, SaveManager.default_meta())
	var pre_hashes: Dictionary = _slot_hashes(1)
	var prev_arena := BossArenaScene.instantiate() as BossArenaScript
	screen.add_child(prev_arena)
	await _ticks(4)
	prev_arena.run.state.hp = 10.0
	prev_arena.boss._enter_kneel(false)
	HitstopManager.clear()
	prev_arena.boss.health = 1.0
	prev_arena.boss.invuln_left = 0.0
	prev_arena.boss.blossom.apply(3)
	InputRouter.buffer_action(&"gadget_2")
	await _ticks(4)
	_check(prev_arena.is_standalone_preview() and prev_arena.boss.health == 0.0
		and prev_arena.boss.blossom.stacks == 0 and prev_arena.run.boss_defeated
		and prev_arena.run.earned_achievements.is_empty()
		and _slot_hashes(1) == pre_hashes,
		"M3B.3 Item3 standalone F6 preview kills Boss cleanly yet never records or writes achievements")
	get_tree().paused = false
	prev_arena.free()
	await get_tree().process_frame

	# 3f. Umbrella INFLICT_BURN parry-ignite killing blow on oiled low-HP Boss still credits FIRST_PARRY & run.parries!
	_clear_slots()
	var r_pi := _make_boss_run(7726, 0)
	r_pi.state.weapon_synergies[1] = [Synergy.INFLICT_BURN]
	var a_pi := _spawn_boss_arena(1, r_pi)
	await _ticks(4)
	a_pi.boss.health = 1.0
	a_pi.boss.phase = 2
	a_pi.boss.phase2_triggered = true
	a_pi.boss.invuln_left = 0.0
	a_pi.boss.status.oil_left = 4.0
	a_pi.checkpoint()
	a_pi.player._resolve_perfect_parry(a_pi.boss, a_pi.boss.combat_center())
	await _ticks(2)
	var m_pi: Dictionary = SaveManager.load_meta(1)
	var disk_pi: Dictionary = SaveManager.load_run(1)
	_check(a_pi.boss.health == 0.0 and r_pi.boss_defeated and r_pi.parries == 1
		and int(disk_pi.get("parries", 0)) == 1
		and r_pi.earned_achievements.has(String(Achievements.FIRST_PARRY))
		and Achievements.is_unlocked(m_pi, Achievements.FIRST_PARRY),
		"M3B.3 Item3 Umbrella parry-ignite lethal blow credits FIRST_PARRY and persists run.parries before terminal freeze")
	get_tree().paused = false
	a_pi.free()
	await get_tree().process_frame


func _item4_strict_boss_snapshot_validation() -> void:
	_clear_slots()
	var r := _make_boss_run(7726, 0)
	var a := _spawn_boss_arena(1, r)
	await _ticks(4)
	a.checkpoint()
	var healthy: Dictionary = SaveManager.load_run(1)
	get_tree().paused = false
	a.free()
	await get_tree().process_frame

	# 4a. Negative or mismatched inner boss.parry_breaks MUST be rejected, falling back cleanly to healthy .bak!
	var neg_inner: Dictionary = healthy.duplicate(true)
	neg_inner.extras.boss.parry_breaks = -1
	var mis_high: Dictionary = healthy.duplicate(true)
	mis_high.extras.boss.parry_breaks = 2
	var mis_low: Dictionary = healthy.duplicate(true)
	mis_low.extras.boss_parry_breaks = 2
	mis_low.extras.boss.parry_breaks = 0
	var matched_two: Dictionary = healthy.duplicate(true)
	matched_two.extras.boss_parry_breaks = 2
	matched_two.extras.boss.parry_breaks = 2
	var omitted_legacy: Dictionary = healthy.duplicate(true)
	omitted_legacy.extras.boss.erase("parry_breaks")
	var bad_marks: Dictionary = healthy.duplicate(true)
	bad_marks.extras.boss.marks = 6
	var bloom_5_marks: Dictionary = healthy.duplicate(true)
	bloom_5_marks.extras.boss.marks = 5
	var bad_kneel: Dictionary = healthy.duplicate(true)
	bad_kneel.extras.boss.move = "idle"
	bad_kneel.extras.boss.kneel_left = 999.0
	var bad_p1_trig: Dictionary = healthy.duplicate(true)
	bad_p1_trig.extras.boss.phase = 1
	bad_p1_trig.extras.boss.phase2_triggered = true
	var bad_slash_type: Dictionary = healthy.duplicate(true)
	bad_slash_type.extras.boss.slash_hit_done = "yes"
	var bad_last_move: Dictionary = healthy.duplicate(true)
	bad_last_move.extras.boss.last_move = "impossible"
	var bad_oil: Dictionary = healthy.duplicate(true)
	bad_oil.extras.boss.oil = -1.0
	_check(not Run.valid_data(neg_inner) and not Run.valid_data(mis_high) and not Run.valid_data(mis_low)
		and Run.valid_data(matched_two) and Run.valid_data(omitted_legacy) and Run.valid_data(bloom_5_marks)
		and not Run.valid_data(bad_marks) and not Run.valid_data(bad_kneel) and not Run.valid_data(bad_p1_trig)
		and not Run.valid_data(bad_slash_type)
		and not Run.valid_data(bad_last_move) and not Run.valid_data(bad_oil),
		"M3B.3 Item4 boss snapshot allows Relics.BLOOM 5 stacks while rejecting bad parry_breaks, kneel, phase, and invalid inner fields")

	var p: String = temp.path_join("slot_1_run.json")
	_write_json(p + ".bak", healthy)
	_write_json(p, neg_inner)
	var chosen: Dictionary = SaveManager.playable_run(1)
	var r_rec := Run.new()
	var ok_rec: bool = r_rec.restore(chosen)
	var a_rec := _spawn_boss_arena(1, r_rec)
	await _ticks(4)
	var cp_after: Error = a_rec.last_save
	a_rec.boss.receive_player_hit(a_rec.boss.maximum_hp * 2.0, Vector2.ZERO, true, a_rec.player)
	await _ticks(2)
	_check(ok_rec and int(chosen.extras.boss.get("parry_breaks", -9)) == 0
		and cp_after == OK and r_rec.boss_parry_breaks == 0 and a_rec.boss._parry_break_count == 0
		and a_rec._mode == &"" and a_rec.last_save == OK,
		"M3B.3 Item4 bad inner parry_breaks falls back to healthy .bak and checkpoints/kills cleanly")
	get_tree().paused = false
	a_rec.free()
	await get_tree().process_frame

	# 4b. Positive Boss HP on pending == "victory" (1.0, 0.002, 0.001, 0.0005, 0.00001) MUST ALL be rejected!
	_clear_slots()
	SaveManager.save_meta(1, SaveManager.default_meta())
	_write_json(p + ".bak", healthy)
	var base_vic: Dictionary = healthy.duplicate(true)
	base_vic.extras.boss_defeated = true
	base_vic.extras.pending_settlement = "victory"
	base_vic.extras.boss.hp = 0.0
	var exact_zero_ok: bool = Run.valid_data(base_vic)
	var all_pos_rejected: bool = true
	for life: float in [1.0, 0.002, 0.001, 0.0005, 0.00001]:
		var alt: Dictionary = base_vic.duplicate(true)
		alt.extras.boss.hp = life
		_write_json(p, alt)
		if Run.valid_data(alt) or String(SaveManager.peek_run(1).extras.pending_settlement) != "":
			all_pos_rejected = false
	var loaded_bak: Dictionary = SaveManager.playable_run(1)
	var r_v := Run.new()
	r_v.restore(loaded_bak)
	var a_v := _spawn_boss_arena(1, r_v)
	await _ticks(4)
	var m_v: Dictionary = SaveManager.load_meta(1)
	_check(exact_zero_ok and all_pos_rejected
		and float(loaded_bak.extras.boss.hp) > 100.0
		and not a_v.ended and String(m_v.get("settled_run", "")) == ""
		and int(m_v.lifetime_stats.clears) == 0 and FileAccess.file_exists(p + ".bak"),
		"M3B.3 Item4 pending victory accepts exact 0.0 HP and rejects all positive HPs (including 0.001 and 0.0005) without paying")
	get_tree().paused = false
	a_v.free()
	await get_tree().process_frame


func _item5_shop_write_failure_atomicity() -> void:
	_clear_slots()
	var clean_meta: Dictionary = SaveManager.default_meta()
	SaveManager.save_meta(2, clean_meta)
	var r := Run.new()
	r.start(7726, clean_meta, Gen.CURRENT, 0, Run.VERSION)
	r.current = _find(r, Gen.SHOP)
	r.visits[r.current] = Run.Visit.new()
	r.state.coins = 100
	var g := Builder.new()
	g.save_slot = 2
	g.run = r
	screen.add_child(g)
	await _ticks(3)
	var shop_pt: Stage.Point = null
	for pt: Stage.Point in g.level.points:
		if pt.type == &"shop":
			shop_pt = pt
			g._selected = pt
	g.checkpoint()

	# 5a. Run-only write failure (slot_2_run.json.bak is a non-empty dir while meta is writable):
	# MUST roll back coins/weapons/taken AND NEVER unlock dragons_bane in meta!
	g._shop()
	await get_tree().process_frame
	var buy_idx: int = g._stock.find(&"dragons_bane")
	if buy_idx < 0:
		for i: int in g._stock.size():
			if g._stock[i] in Weapons.MAINS and g.menu.options[i].enabled:
				buy_idx = i
				break
	var chosen_w: StringName = g._stock[buy_idx]
	_tap_vp(screen, g.menu._item_rect(buy_idx).get_center(), true)
	await get_tree().process_frame
	var run_bak: String = temp.path_join("slot_2_run.json.bak")
	if FileAccess.file_exists(run_bak):
		DirAccess.remove_absolute(run_bak)
	DirAccess.make_dir_absolute(run_bak)
	_write_json(run_bak.path_join("block.json"), {})
	_tap_vp(screen, g.menu._item_rect(1).get_center(), true)
	await get_tree().process_frame
	var m_run_fail: Dictionary = SaveManager.load_meta(2)
	var run_disk_fail := Run.new()
	var run_disk_ok: bool = run_disk_fail.restore(SaveManager.playable_run(2))
	_check(g._mode == &"offer_error" and g.last_save != OK
		and g.run.state.coins == 100
		and g.run.state.weapon_slots == [Weapons.MAIN_ID, Weapons.OFF_ID]
		and g.run.visit().taken.is_empty()
		and run_disk_ok and run_disk_fail.state.coins == 100 and run_disk_fail.visit().taken.is_empty()
		and not (m_run_fail.unlocked_weapons as Array).has(String(chosen_w)),
		"M3B.3 Item5 run-only write failure rolls back purchase in RAM/disk and never grants free permanent weapon")
	_remove_dir_recursive(run_bak)
	_tap_vp(screen, g.menu._item_rect(0).get_center(), true)
	await get_tree().process_frame

	# 5b. Meta-only write failure (slot_2_meta.json.bak is a non-empty dir while run IS writable):
	# MUST roll back run both in RAM AND on disk, with zero permanent unlock!
	g._selected = shop_pt
	g._shop()
	await get_tree().process_frame
	_tap_vp(screen, g.menu._item_rect(buy_idx).get_center(), true)
	await get_tree().process_frame
	var meta_bak: String = temp.path_join("slot_2_meta.json.bak")
	if FileAccess.file_exists(meta_bak):
		DirAccess.remove_absolute(meta_bak)
	DirAccess.make_dir_absolute(meta_bak)
	_write_json(meta_bak.path_join("block.json"), {})
	_tap_vp(screen, g.menu._item_rect(1).get_center(), true)
	await get_tree().process_frame
	var m_meta_fail: Dictionary = SaveManager.load_meta(2)
	var disk_meta_fail := Run.new()
	var disk_meta_ok: bool = disk_meta_fail.restore(SaveManager.playable_run(2))
	var bak_after_meta_fail: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(temp.path_join("slot_2_run.json.bak")))
	var bak_clean: bool = bak_after_meta_fail is Dictionary and int(bak_after_meta_fail.get("coins", -1)) == 100
	_check(g._mode == &"offer_error" and g.last_save != OK
		and g.run.state.coins == 100
		and g.run.state.weapon_slots == [Weapons.MAIN_ID, Weapons.OFF_ID]
		and g.run.visit().taken.is_empty()
		and disk_meta_ok and disk_meta_fail.state.coins == 100 and disk_meta_fail.visit().taken.is_empty()
		and bak_clean
		and not (m_meta_fail.unlocked_weapons as Array).has(String(chosen_w)),
		"M3B.3 Item5 meta-only write failure rolls back run in RAM and disk without poisoning .bak or deducting coins")
	_remove_dir_recursive(meta_bak)
	_tap_vp(screen, g.menu._item_rect(0).get_center(), true)
	await get_tree().process_frame

	# 5c. After storage recovers, deliberate purchase into slot 2 commits atomically to both run and meta!
	g._selected = shop_pt
	g._shop()
	await get_tree().process_frame
	_tap_vp(screen, g.menu._item_rect(buy_idx).get_center(), true)
	await get_tree().process_frame
	_tap_vp(screen, g.menu._item_rect(1).get_center(), true)
	await _ticks(2)
	var disk_ok := Run.new()
	var ok_final: bool = disk_ok.restore(SaveManager.playable_run(2))
	var m_final: Dictionary = SaveManager.load_meta(2)
	_check(ok_final and g.last_save == OK and not g.menu.visible
		and g.run.state.coins == 65 and disk_ok.state.coins == 65
		and g.run.state.weapon_slots == [Weapons.MAIN_ID, chosen_w]
		and disk_ok.state.weapon_slots == [Weapons.MAIN_ID, chosen_w]
		and disk_ok.visit().taken.has("sold_" + String(chosen_w))
		and (m_final.unlocked_weapons as Array).has(String(chosen_w)),
		"M3B.3 Item5 recovery + deliberate slot 2 purchase commits 65 coins and permanent unlock cleanly")
	get_tree().paused = false
	g.free()
	await get_tree().process_frame


func _dock_clears_touch(dock: Rect2, touch: Touch, vp: Viewport) -> bool:
	if not dock.has_area():
		return false
	var safe: Rect2 = UiType.safe_rect(vp)
	var k: float = touch._layout_scale(safe)
	# Check left joystick bounding box
	var joy_center: Vector2 = safe.end - Vector2(safe.size.x - 145.0 * k, 117.0 * k)
	var joy_r: float = Touch.JOYSTICK_RADIUS * k
	var joy_box := Rect2(joy_center - Vector2.ONE * joy_r, Vector2.ONE * joy_r * 2.0)
	if dock.intersects(joy_box):
		return false
	# Check every right-side touch button bounding box
	for idx: int in Touch.ACTIONS.size():
		var c: Vector2 = touch._button_center(idx, safe, k)
		var r: float = touch._radius(idx) * k
		var btn_box := Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2.0)
		if dock.intersects(btn_box):
			return false
	return true


func _item6_mixed_gamepad_touch_layout() -> void:
	_clear_slots()
	# 6a. BossArena mixed F9 touch + gamepad across 1280x720, 1600x720 (20:9), and 1280x960 (4:3)
	# on BOTH phone & tablet presets (including max touch_scale = 1.30)!
	var r_boss := _make_boss_run(7726, 0)
	r_boss.state.equip_weapon(1, Weapons.FAN, 0, &"")
	r_boss.state.weapon_slots.reverse()
	var a := _spawn_boss_arena(1, r_boss)
	await _ticks(3)
	a.boss.set_physics_process(false)
	var pad_ev := InputEventJoypadButton.new()
	pad_ev.device = -1
	pad_ev.button_index = JOY_BUTTON_LEFT_STICK
	pad_ev.pressed = true
	InputRouter.observe_device(pad_ev)
	a._show_touch(false)
	var desk_slots: Array = a.hud.ability_slots()
	a._show_touch(true)
	var mixed_slots: Array = a.hud.ability_slots()
	var all_res_clear: bool = true
	for vp_sz: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1280, 960)]:
		screen.size = vp_sz
		for preset: String in ["phone", "tablet"]:
			for sc: float in [1.0, 1.30]:
				SettingsManager.set_value(&"touch_preset", preset)
				SettingsManager.set_value(&"touch_scale", sc)
				if not _dock_clears_touch(a.hud.ability_dock_rect(), a.touch, screen):
					all_res_clear = false
	screen.size = Vector2i(1280, 720)
	SettingsManager.set_value(&"touch_preset", "phone")
	SettingsManager.set_value(&"touch_scale", 1.0)
	# Pure touch (touch_shown=true): 4 cells with "就绪"; touch_shown=false + touch device: keyboard labels (not "触控")!
	var touch_ev := InputEventScreenTouch.new()
	touch_ev.index = 0
	touch_ev.pressed = true
	InputRouter.observe_device(touch_ev)
	var pure_touch_slots: Array = a.hud.ability_slots()
	var pure_clear: bool = _dock_clears_touch(a.hud.ability_dock_rect(), a.touch, screen)
	a._show_touch(false)
	var hidden_touch_slots: Array = a.hud.ability_slots()
	_check(desk_slots.size() == 6
		and mixed_slots.size() == 4
		and mixed_slots[0].key_label == "X" and mixed_slots[1].key_label == "RB"
		and mixed_slots[2].key_label == "LT" and mixed_slots[3].key_label == "RT"
		and all_res_clear
		and pure_touch_slots.size() == 4 and pure_touch_slots[0].key_label == "就绪" and pure_clear
		and hidden_touch_slots.size() == 6 and hidden_touch_slots[0].key_label != "触控",
		"M3B.3 Item6 BossArena mixed F9 touch + gamepad clears touch controls across 16:9/20:9/4:3 phone/tablet/1.3x and fixes hidden touch labels")
	a.free()
	await get_tree().process_frame

	# 6b. DungeonBuilder, TrainingCourtyard, AND WangshengHub mixed F9 touch + gamepad zero-overlap checks!
	InputRouter.observe_device(pad_ev)
	SettingsManager.set_value(&"touch_preset", "tablet")
	SettingsManager.set_value(&"touch_scale", 1.0)
	var r_d := Run.new()
	r_d.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
	var g := Builder.new()
	g.save_slot = 2
	g.run = r_d
	screen.add_child(g)
	await _ticks(3)
	g._show_touch(true)
	var dun_slots: Array = g.hud.ability_slots()
	var dun_clear: bool = _dock_clears_touch(g.hud.ability_dock_rect(), g.level.touch, screen)
	g.free()
	await get_tree().process_frame

	var court := Courtyard.new()
	court.save_slot = 1
	screen.add_child(court)
	await _ticks(3)
	court.touch.set_overlay(true)
	court.hud.set_touch_shown(true)
	var court_slots: Array = court.hud.ability_slots()
	var court_clear: bool = _dock_clears_touch(court.hud.ability_dock_rect(), court.touch, screen)
	court.free()
	await get_tree().process_frame

	var hub := HubScene.instantiate() as HubScript
	hub.save_slot = 1
	screen.add_child(hub)
	await _ticks(3)
	hub.player.state.weapon_slots = [Weapons.SCYTHE, Weapons.BLADES]
	hub.touch.set_overlay(true)
	hub.hud.set_touch_shown(true)
	var hub_slots: Array = hub.hud.ability_slots()
	var hub_clear: bool = _dock_clears_touch(hub.hud.ability_dock_rect(), hub.touch, screen)
	hub.free()
	await get_tree().process_frame
	SettingsManager.reset_defaults()
	_check(dun_slots.size() == 4 and dun_slots[0].key_label == "X" and dun_clear
		and court_slots.size() == 4 and court_slots[0].key_label == "X" and court_clear
		and hub_slots.size() == 4 and hub_slots[0].key_label == "X" and hub_clear,
		"M3B.3 Item6 Dungeon, Training Courtyard, and Wangsheng Hub (5-char weapons) clear touch controls under mixed gamepad + F9")
