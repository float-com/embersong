extends "res://tests/m2_suite.gd"
## M3B.2 regression suite covering all 5 fix items with positive, negative,
## cross-scene, real-input, fault-injection, and 4-file SHA-256 protection checks:
## 1. Terminal Boss kill/defeat checkpoints (Ghost Bomb 2nd bounce, Plum Fan final frame,
##    early control, Title Continue recovery, 3rd-launch idempotency, stage-1/stage-2
##    write failure retry without double-pay, same-frame race, strict live shot limits,
##    M3B.1 legacy pending save compatibility).
## 2. Shop & free weapon chest unlock failure modal (both recovery timings with real
##    touch/mouse clicks, deliberate slot-2 repurchase, zero bleed, protection intact).
## 3. Complete 5-state v3 pending_settlement matrix (all positive/negative combinations,
##    zero-write Title preview, healthy .bak recovery, 4-file SHA-256 read-only guard).
## 4. Dynamic Boss HUD & prompts (default, dual-main, real X hand-swap, Umbrella-in-slot-0,
##    cold reload, keyboard/Xbox/PS/Nintendo/touch devices, live cooldowns, zero regressions).
## 5. Training Courtyard F9 temporary preview vs B persistent toggle (PC auto/on/off,
##    restart persistence, live scale/opacity/preset refresh, held touch/stick release,
##    cross-scene cold-init hygiene).

const App = preload("res://src/world/embersong.gd")
const AppScene = preload("res://src/world/embersong.tscn")
const BossArenaScene = preload("res://src/world/boss_arena.tscn")
const BossArenaScript = preload("res://src/world/boss_arena.gd")
const CombatSnapshot = preload("res://src/core/combat_snapshot.gd")
const Courtyard = preload("res://src/world/training_courtyard.gd")
const HubScene = preload("res://src/world/wangsheng_hub.tscn")
const HubScript = preload("res://src/world/wangsheng_hub.gd")
const Armory = preload("res://src/art/armory_art.gd")
const Volley = preload("res://src/entities/projectiles/fan_volley.gd")
const GadgetShot = preload("res://src/entities/projectiles/gadget_projectile.gd")

var screen: SubViewport


func exercise() -> bool:
	var prev_cfg: String = SettingsManager.get_settings_path()
	var prev_dev: StringName = InputRouter.active_device
	var cfg_path: String = temp.path_join("m3b2_settings.cfg")
	SettingsManager.configure_path(cfg_path)
	SettingsManager.reset_defaults()

	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.world_2d = World2D.new()
	add_child(screen)

	await _item1_terminal_checkpoints_and_retries()
	await _item2_shop_and_chest_failure_modal()
	await _item3_pending_settlement_matrix_and_protection()
	await _item4_boss_hud_dual_weapons_and_devices()
	await _item5_courtyard_f9_preview_and_cross_scene(cfg_path)

	InputRouter.active_device = prev_dev
	SettingsManager.configure_path(prev_cfg)
	return true


func _clear_slots() -> void:
	for fname: String in DirAccess.get_files_at(temp):
		if fname.begins_with("slot_"):
			DirAccess.remove_absolute(temp.path_join(fname))


func _slot_hashes(slot: int) -> Dictionary:
	var out: Dictionary = {}
	for name: String in [
		"slot_%d_meta.json" % slot, "slot_%d_meta.json.bak" % slot,
		"slot_%d_run.json" % slot, "slot_%d_run.json.bak" % slot
	]:
		var p: String = temp.path_join(name)
		if FileAccess.file_exists(p):
			out[name] = FileAccess.get_sha256(p)
		else:
			out[name] = "<missing>"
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


func _tap_vp(vp: Viewport, at: Vector2, touch: bool = true) -> void:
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


func _item1_terminal_checkpoints_and_retries() -> void:
	_clear_slots()
	# 1a. Physical 3-slot projectile kills (Ghost Bomb 2nd bounce at x=505, Plum Fan final outbound frame at x=423,
	#     Plum Fan early-hit control at x=385), direct disk read BEFORE pause/2nd save, reopen settlement, & 3rd launch!
	var run_ids: Dictionary[int, String] = {}
	for slot: int in [1, 2, 3]:
		var r := _make_boss_run(7726, 0)
		if slot == 1:
			r.state.equip_gadget(0, Gadgets.BOMB)
		else:
			r.state.equip_weapon(0, Weapons.FAN, 0, &"")
		run_ids[slot] = r.run_id
		var a := _spawn_boss_arena(slot, r)
		await _ticks(4)
		a.boss._enter_kneel(false)
		HitstopManager.clear()
		a.boss.phase = 2
		a.boss.phase2_triggered = true
		a.boss.health = 1.0
		a.player.position = Vector2(300.0, 239.99)
		a.player.facing = 1.0
		a.boss.position = Vector2(505.0 if slot == 1 else (423.0 if slot == 2 else 385.0), 239.99)
		var pre_save: Error = a.checkpoint()
		if slot == 1:
			InputRouter.buffer_action(&"gadget_1")
		else:
			InputRouter.buffer_action(&"attack")
		for _t: int in 100:
			await _ticks(1)
			if r.boss_defeated:
				break
		var disk: Dictionary = SaveManager.load_run(slot)
		var meta_mid: Dictionary = SaveManager.load_meta(slot)
		_check(pre_save == OK and r.boss_defeated and a.last_save == OK
			and a._kill_timer > 0.0 and not a.ended
			and Run.valid_data(disk)
			and String(disk.extras.pending_settlement) == "victory"
			and float(disk.extras.boss.hp) == 0.0
			and String(disk.run_id) == r.run_id
			and disk.combat.get("shots") is Array and (disk.combat.shots as Array).is_empty()
			and String(meta_mid.get("settled_run", "")) != r.run_id,
			"Item1 slot %d physical projectile kill immediately persists valid pending_settlement=victory with empty shots" % slot)
		# Simulate app pause/exit mid-sequence (must NOT overwrite or settle yet)
		a._notification(NOTIFICATION_APPLICATION_PAUSED)
		a.free()
		HitstopManager.clear()
		await get_tree().process_frame

	# Reopen slots 1 & 2 via BossArena cold reload; reopen slot 3 via real Title "Continue" click!
	for slot: int in [1, 2]:
		var raw: Dictionary = SaveManager.load_run(slot)
		var r2 := Run.new()
		var ok_r: bool = r2.restore(raw)
		var a2 := _spawn_boss_arena(slot, r2)
		await _ticks(4)
		var m_after: Dictionary = SaveManager.load_meta(slot)
		var has_shots: bool = false
		for ch: Node in a2.get_children():
			if ch is Volley or ch is GadgetShot:
				has_shots = true
		_check(ok_r and a2.ended and a2.cleared and a2.boss.health == 0.0 and not has_shots
			and String(m_after.get("settled_run", "")) == run_ids[slot]
			and int(m_after.lifetime_stats.clears) == 1
			and int(m_after.get("boss_kills", 0)) == 1
			and SaveManager.slot_state(slot) == &"empty",
			"Item1 slot %d cold reopen settles victory once with zero mounted shots and clears run" % slot)
		var crystals_once: int = int(m_after.soul_crystals)
		# 3rd-launch idempotency check
		var third_playable: Dictionary = SaveManager.playable_run(slot)
		var third_settle: Error = SaveManager.settle(slot, r2, true)
		var m_third: Dictionary = SaveManager.load_meta(slot)
		_check(third_playable.is_empty() and third_settle == OK
			and int(m_third.soul_crystals) == crystals_once
			and int(m_third.lifetime_stats.clears) == 1
			and int(m_third.get("boss_kills", 0)) == 1,
			"Item1 slot %d 3rd-launch check is empty and never double-pays crystals or clears" % slot)
		get_tree().paused = false
		a2.free()
		await get_tree().process_frame

	# Slot 3 recovery through real TitleScreen -> Continue!
	var app := AppScene.instantiate() as App
	app.fixed_seed = "7726"
	screen.add_child(app)
	await _ticks(2)
	app.title.reload_slot(3)
	_check(app.title.can_continue() and SaveManager.slot_state(3) == &"playable",
		"Item1 slot 3 pending victory appears playable on Title before Continue")
	app._select(0)
	await _ticks(5)
	var m3: Dictionary = SaveManager.load_meta(3)
	_check(app.boss_arena != null and app.boss_arena.ended and app.boss_arena.cleared
		and String(m3.get("settled_run", "")) == run_ids[3]
		and int(m3.lifetime_stats.clears) == 1
		and SaveManager.slot_state(3) == &"empty",
		"Item1 slot 3 real Title Continue completes pending victory settlement and clears checkpoint")
	get_tree().paused = false
	app.free()
	await get_tree().process_frame

	# 1b. Legitimate lethal Boss defeat -> persists pending_settlement="defeat" with hp==0 -> reload settles once!
	_clear_slots()
	var r_def := _make_boss_run(7726, 0)
	r_def.state.hp = 5.0
	var a_def := _spawn_boss_arena(1, r_def)
	await _ticks(3)
	a_def.player._invulnerable_left = 0.0
	a_def.checkpoint()
	a_def.player.receive_enemy_attack(30.0, a_def.boss, a_def.boss.combat_center(), false)
	await _ticks(2)
	var m_def: Dictionary = SaveManager.load_meta(1)
	_check(a_def.ended and not a_def.cleared and r_def.state.hp == 0.0
		and r_def.pending_settlement == "defeat"
		and String(m_def.get("settled_run", "")) == r_def.run_id
		and int(m_def.lifetime_stats.runs) == 1 and int(m_def.lifetime_stats.clears) == 0
		and SaveManager.slot_state(1) == &"empty",
		"Item1 legitimate lethal Boss hit persists hp=0 pending defeat and settles defeat once")
	# Simulate crash right after pending-defeat disk write (before meta receipt) and verify cold reopen!
	var pending_defeat_raw: Dictionary = r_def.serialize()
	_check(Run.valid_data(pending_defeat_raw) and float(pending_defeat_raw.hp) == 0.0
		and String(pending_defeat_raw.extras.pending_settlement) == "defeat"
		and float(pending_defeat_raw.extras.boss.hp) > 0.0,
		"Item1 captured pending-defeat payload satisfies v3 schema (hp=0, alive boss, pending=defeat)")
	get_tree().paused = false
	a_def.free()
	await get_tree().process_frame
	_clear_slots()
	SaveManager.save_run(2, pending_defeat_raw)
	var r_def2 := Run.new()
	var ok_def2: bool = r_def2.restore(SaveManager.load_run(2))
	var a_def2 := _spawn_boss_arena(2, r_def2)
	await _ticks(4)
	var m_def2: Dictionary = SaveManager.load_meta(2)
	_check(ok_def2 and a_def2.ended and not a_def2.cleared
		and String(m_def2.get("settled_run", "")) == r_def.run_id
		and int(m_def2.lifetime_stats.runs) == 1 and int(m_def2.lifetime_stats.clears) == 0
		and SaveManager.slot_state(2) == &"empty",
		"Item1 cold reopen of persisted pending-defeat checkpoint settles defeat once without reviving combat")
	get_tree().paused = false
	a_def2.free()
	await get_tree().process_frame

	# 1c. Same-frame victory/defeat race guard (strictly ONE outcome in either order!)
	_clear_slots()
	var r_race := _make_boss_run(7726, 0)
	var a_race := _spawn_boss_arena(1, r_race)
	await _ticks(3)
	a_race.checkpoint()
	a_race.boss.receive_player_hit(a_race.boss.maximum_hp * 2.0, Vector2.ZERO, true, a_race.player)
	GameEvents.player_defeated.emit()
	await _ticks(2)
	_check(r_race.boss_defeated and r_race.pending_settlement == "victory" and r_race.state.hp > 0.0 and a_race._kill_timer > 0.0,
		"Item1 same-frame Boss kill + player_defeated locks strictly one victory outcome")
	a_race.free()
	await get_tree().process_frame

	_clear_slots()
	var r_race2 := _make_boss_run(7726, 0)
	r_race2.state.hp = 5.0
	var a_race2 := _spawn_boss_arena(1, r_race2)
	await _ticks(3)
	a_race2.player._invulnerable_left = 0.0
	a_race2.checkpoint()
	a_race2.player.receive_enemy_attack(50.0, a_race2.boss, a_race2.boss.combat_center(), false)
	a_race2.boss.receive_player_hit(a_race2.boss.maximum_hp * 2.0, Vector2.ZERO, true, a_race2.player)
	await _ticks(2)
	_check(not r_race2.boss_defeated and r_race2.pending_settlement == "defeat" and not a_race2.cleared,
		"Item1 same-frame player defeat + Boss lethal hit locks strictly one defeat outcome")
	get_tree().paused = false
	a_race2.free()
	await get_tree().process_frame

	# 1d. Stage-1 terminal write failure -> freezes combat, warns user, preserves old checkpoint, retries cleanly without double-pay!
	_clear_slots()
	var r_fail := _make_boss_run(7726, 0)
	var a_fail := _spawn_boss_arena(1, r_fail)
	await _ticks(3)
	a_fail.checkpoint()
	var old_disk_before: String = FileAccess.get_file_as_string(temp.path_join("slot_1_run.json"))
	# Inject future version in slot_1_meta.json so save_run fails with ERR_FILE_UNRECOGNIZED (zero engine error log!)
	var meta1_path: String = temp.path_join("slot_1_meta.json")
	var orig_meta1: Dictionary = SaveManager.default_meta()
	SaveManager.save_meta(1, orig_meta1)
	var mf := FileAccess.open(meta1_path, FileAccess.WRITE)
	mf.store_string(JSON.stringify({"schema_version": 999}))
	mf.close()
	a_fail.boss.receive_player_hit(a_fail.boss.maximum_hp * 2.0, Vector2.ZERO, true, a_fail.player)
	await _ticks(2)
	var old_disk_after_fail: String = FileAccess.get_file_as_string(temp.path_join("slot_1_run.json"))
	var warns_correctly: bool = a_fail.menu.visible and "终局尚未写入，退出可能丢失本次结果" in a_fail.menu.description
	var frozen_ok: bool = not a_fail.ended and a_fail._kill_timer < 0.0 and a_fail._mode == &"retry_pending" and not a_fail.boss.is_physics_processing() and not a_fail.player.is_physics_processing()
	# Esc / Cancel MUST NOT dismiss the pending-write retry modal!
	_key_vp(screen, KEY_ESCAPE)
	await _ticks(1)
	var cannot_dismiss: bool = a_fail.menu.visible and a_fail._mode == &"retry_pending"
	_check(a_fail.last_save != OK and warns_correctly and frozen_ok and cannot_dismiss and old_disk_after_fail == old_disk_before,
		"Item1 stage-1 terminal write failure freezes combat, warns user, blocks Esc dismiss, and preserves old checkpoint")
	# Restore writable storage and click Retry!
	mf = FileAccess.open(meta1_path, FileAccess.WRITE)
	mf.store_string(JSON.stringify(orig_meta1))
	mf.close()
	_tap_vp(screen, a_fail.menu._item_rect(0).get_center(), false)
	await _ticks(2)
	var m_retry: Dictionary = SaveManager.load_meta(1)
	_check(a_fail.ended and a_fail.cleared and a_fail.last_save == OK
		and String(m_retry.get("settled_run", "")) == r_fail.run_id
		and int(m_retry.lifetime_stats.clears) == 1 and int(m_retry.get("boss_kills", 0)) == 1
		and SaveManager.slot_state(1) == &"empty",
		"Item1 stage-1 retry writes pending record, settles meta once, and clears checkpoint cleanly")
	get_tree().paused = false
	a_fail.free()
	await get_tree().process_frame

	# 1d-ii. Stage-2a (meta write failure) & Stage-2b (receipt written, clear_run failed) retry inside BossArena!
	_clear_slots()
	var r_s2 := _make_boss_run(7726, 0)
	var a_s2 := _spawn_boss_arena(2, r_s2)
	await _ticks(3)
	a_s2.checkpoint()
	a_s2.boss.receive_player_hit(a_s2.boss.maximum_hp * 2.0, Vector2.ZERO, true, a_s2.player)
	await _ticks(2)
	# Pending outcome is already saved on disk; now make slot_2_meta future-version so Stage-2 settle fails!
	var meta2_path: String = temp.path_join("slot_2_meta.json")
	var orig_meta2: Dictionary = SaveManager.default_meta()
	SaveManager.save_meta(2, orig_meta2)
	var mf2 := FileAccess.open(meta2_path, FileAccess.WRITE)
	mf2.store_string(JSON.stringify({"schema_version": 999}))
	mf2.close()
	a_s2._kill_timer = -1.0
	a_s2._settle(true)
	await _ticks(1)
	var s2a_ok: bool = not a_s2.ended and a_s2._mode == &"retry" and a_s2._retry_stage == &"meta" and a_s2.menu.title == "结算未写入"
	# Restore writable meta and click Retry -> completes Stage-2 settlement cleanly once!
	mf2 = FileAccess.open(meta2_path, FileAccess.WRITE)
	mf2.store_string(JSON.stringify(orig_meta2))
	mf2.close()
	_tap_vp(screen, a_s2.menu._item_rect(0).get_center(), false)
	await _ticks(2)
	var m_s2_after: Dictionary = SaveManager.load_meta(2)
	var crystals_s2: int = int(m_s2_after.soul_crystals)
	_check(s2a_ok and a_s2.ended and a_s2.cleared and String(m_s2_after.get("settled_run", "")) == r_s2.run_id
		and int(m_s2_after.lifetime_stats.clears) == 1 and SaveManager.slot_state(2) == &"empty",
		"Item1 stage-2a BossArena meta write failure keeps ended=false and retries cleanly once")
	get_tree().paused = false
	a_s2.free()
	await get_tree().process_frame

	# Stage-2b leftover run retry cleans run file idempotently with zero double payout
	SaveManager.save_run(2, r_s2.serialize())
	var retry_clean_err: Error = SaveManager.settle(2, r_s2, true)
	var m_paid_after: Dictionary = SaveManager.load_meta(2)
	_check(retry_clean_err == OK and SaveManager.slot_state(2) == &"empty"
		and not FileAccess.file_exists(temp.path_join("slot_2_run.json"))
		and int(m_paid_after.soul_crystals) == crystals_s2
		and int(m_paid_after.lifetime_stats.clears) == 1
		and int(m_paid_after.get("boss_kills", 0)) == 1,
		"Item1 stage-2b leftover run retry cleans run file idempotently with zero double payout")

	# 1e. Live mid-fight projectile validation remains STRICT (bounces=2 and fan age>duration still REJECTED!)
	var bad_bomb_rec: Dictionary = CombatSnapshot.terminal_record()
	bad_bomb_rec.shots = [{"kind": "bomb", "start": [300.0, 220.0], "vector": [100.0, 120.0], "age": 1.1, "bounces": 2, "target": -1}]
	var bad_fan_rec: Dictionary = CombatSnapshot.terminal_record()
	bad_fan_rec.shots = [{"kind": "fan", "rank": 0, "affix": "", "start": [300.0, 225.0], "vector": [414.0, 221.0], "duration": 0.296875, "age": 0.300, "side": 1.0, "returning": false, "forced": false, "stage": 1, "hits": [0]}]
	var good_fan_rec: Dictionary = CombatSnapshot.terminal_record()
	good_fan_rec.shots = [{"kind": "fan", "rank": 0, "affix": "", "start": [300.0, 225.0], "vector": [414.0, 221.0], "duration": 0.296875, "age": 0.200, "side": 1.0, "returning": false, "forced": false, "stage": 1, "hits": [0]}]
	_check(not CombatSnapshot.valid(bad_bomb_rec, Weapons.MAIN_ID, 1)
		and not CombatSnapshot.valid(bad_fan_rec, Weapons.FAN, 1)
		and CombatSnapshot.valid(good_fan_rec, Weapons.FAN, 1),
		"Item1 live combat snapshot validation still strictly rejects bomb bounces=2 and fan age>duration while allowing valid in-flight fan")

	# 1f. Legacy M3B.1 pending victory save (carrying non-empty valid fan shot) stays valid and settles WITHOUT remounting shot!
	_clear_slots()
	var r_leg := _make_boss_run(7726, 0)
	r_leg.state.equip_weapon(0, Weapons.FAN, 0, &"")
	var a_leg := _spawn_boss_arena(3, r_leg)
	await _ticks(2)
	a_leg.boss.health = 0.0
	r_leg.boss_defeated = true
	r_leg.pending_settlement = "victory"
	a_leg._capture_terminal_state()
	r_leg.combat = good_fan_rec
	var leg_raw: Dictionary = r_leg.serialize()
	a_leg.free()
	await get_tree().process_frame
	var leg_valid: bool = Run.valid_data(leg_raw)
	SaveManager.save_run(3, leg_raw)
	var r_leg2 := Run.new()
	r_leg2.restore(SaveManager.load_run(3))
	var a_leg2 := _spawn_boss_arena(3, r_leg2)
	await _ticks(4)
	var mounted_volley: bool = false
	for ch: Node in a_leg2.get_children():
		if ch is Volley:
			mounted_volley = true
	_check(leg_valid and not mounted_volley and a_leg2.ended and a_leg2.cleared
		and SaveManager.slot_state(3) == &"empty",
		"Item1 legacy M3B.1 pending victory save stays valid and settles without remounting saved projectiles")
	get_tree().paused = false
	a_leg2.free()
	await get_tree().process_frame


func _item2_shop_and_chest_failure_modal() -> void:
	_clear_slots()
	var meta_path: String = temp.path_join("slot_2_meta.json")
	var clean_meta: Dictionary = SaveManager.default_meta()
	SaveManager.save_meta(2, clean_meta)

	var make_shop_builder := func() -> Builder:
		var r := Run.new()
		r.start(7726, clean_meta, Gen.CURRENT, 0, Run.VERSION)
		r.current = _find(r, Gen.SHOP)
		r.visits[r.current] = Run.Visit.new()
		r.state.coins = 100
		var b := Builder.new()
		b.save_slot = 2
		b.run = r
		screen.add_child(b)
		return b

	# 2a. Branch A: click "返回" via real touch WHILE storage is STILL unwritable -> modal exits cleanly, zero side effects!
	var g: Builder = make_shop_builder.call()
	await _ticks(3)
	var shop_pt: Stage.Point = null
	for pt: Stage.Point in g.level.points:
		if pt.type == &"shop":
			shop_pt = pt
			g._selected = pt
	g.checkpoint()
	g._shop()
	await get_tree().process_frame
	var buy_idx: int = -1
	for i: int in g._stock.size():
		if g._stock[i] in Weapons.MAINS and g.menu.options[i].enabled:
			buy_idx = i
			break
	var chosen_weapon: StringName = g._stock[buy_idx]
	_tap_vp(screen, g.menu._item_rect(buy_idx).get_center(), true)
	await get_tree().process_frame
	# Block meta with future version before clicking slot 2
	var f := FileAccess.open(meta_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema_version": 999}))
	f.close()
	AchievementService.clear_queue()
	_tap_vp(screen, g.menu._item_rect(1).get_center(), true)
	await get_tree().process_frame
	_check(g.menu.visible and g.menu.title == "收录写入失败" and g._mode == &"offer_error"
		and g._offer == &"" and g._cost == 0
		and g.run.state.coins == 100
		and g.run.state.weapon_slots == [Weapons.MAIN_ID, Weapons.OFF_ID]
		and g.run.visit().taken.is_empty()
		and AchievementService.pending_toasts().is_empty(),
		"Item2 Branch A unlock failure switches to offer_error, clears offer state, and charges zero coins")
	# Real touch tap on "返回" while still unwritable -> MUST dismiss cleanly!
	_tap_vp(screen, g.menu._item_rect(0).get_center(), true)
	await get_tree().process_frame
	_check(not g.menu.visible and not get_tree().paused and g._mode == &""
		and g.run.state.coins == 100
		and g.run.state.weapon_slots == [Weapons.MAIN_ID, Weapons.OFF_ID]
		and g.run.visit().taken.is_empty(),
		"Item2 Branch A tapping Return while unwritable closes modal with zero purchase")

	# 2b. Branch B (INDEPENDENT): re-trigger failure, RESTORE writability BEFORE clicking Return -> real mouse click MUST NOT purchase!
	g._selected = shop_pt
	g._shop()
	await get_tree().process_frame
	_tap_vp(screen, g.menu._item_rect(buy_idx).get_center(), false)
	await get_tree().process_frame
	_tap_vp(screen, g.menu._item_rect(1).get_center(), false)
	await get_tree().process_frame
	_check(g.menu.visible and g._mode == &"offer_error" and g.menu.options[0].label == "返回",
		"Item2 Branch B re-triggers unlock failure cleanly")
	# Restore writable meta BEFORE clicking Return!
	f = FileAccess.open(meta_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(clean_meta))
	f.close()
	_check(not SaveManager.is_slot_protected(2), "Item2 Branch B storage restored before clicking Return")
	var ret_pos: Vector2 = g.menu._item_rect(0).get_center()
	_tap_vp(screen, ret_pos, false)
	await get_tree().process_frame
	# Even an accidental rapid double-click at the same spot does NOT purchase!
	_tap_vp(screen, ret_pos, false)
	await _ticks(2)
	var disk_b := Run.new()
	var disk_b_ok: bool = disk_b.restore(SaveManager.load_run(2))
	var meta_b: Dictionary = SaveManager.load_meta(2)
	_check(not g.menu.visible and not get_tree().paused and g._mode == &""
		and g.run.state.coins == 100
		and g.run.state.weapon_slots == [Weapons.MAIN_ID, Weapons.OFF_ID]
		and g.run.visit().taken.is_empty()
		and disk_b_ok and disk_b.state.coins == 100
		and disk_b.state.weapon_slots == [Weapons.MAIN_ID, Weapons.OFF_ID]
		and not (meta_b.unlocked_weapons as Array).has(String(chosen_weapon))
		and AchievementService.pending_toasts().is_empty(),
		"Item2 Branch B clicking Return AFTER restoring storage performs zero purchase in RAM, disk run, and meta")

	# 2c. Deliberate user repurchase into slot 2 -> 65 coins, slot 1 Homa intact, slot 2 bought weapon, single sold claim!
	g._selected = shop_pt
	g._shop()
	await get_tree().process_frame
	_tap_vp(screen, g.menu._item_rect(buy_idx).get_center(), false)
	await get_tree().process_frame
	_tap_vp(screen, g.menu._item_rect(1).get_center(), false)
	await _ticks(2)
	var disk_c := Run.new()
	var disk_c_ok: bool = disk_c.restore(SaveManager.load_run(2))
	var meta_c: Dictionary = SaveManager.load_meta(2)
	var sold_key: String = "sold_" + String(chosen_weapon)
	_check(not g.menu.visible and g.run.state.coins == 65
		and g.run.state.weapon_slots == [Weapons.MAIN_ID, chosen_weapon]
		and g.run.visit().taken.count(sold_key) == 1
		and disk_c_ok and disk_c.state.coins == 65
		and disk_c.state.weapon_slots == [Weapons.MAIN_ID, chosen_weapon]
		and (meta_c.unlocked_weapons as Array).has(String(chosen_weapon)),
		"Item2 deliberate repurchase into slot 2 deducts 35 coins (100->65), keeps Homa in slot 1, and records single claim")

	# 2d. Free weapon chest (_cost == 0) unlock failure path (restore before dismissing with Esc!)
	g.run.state.weapon_ranks[0] = 1
	g.run.state.weapon_mods[0] = Weapons.AFFIXES[0]
	var chest_pt := Stage.Point.new()
	chest_pt.key = "site_0"
	chest_pt.type = &"weapon"
	chest_pt.item = Weapons.SCYTHE
	g._selected = chest_pt
	g._offer_item(Weapons.SCYTHE, 0, 1, Weapons.AFFIXES[1], [])
	await get_tree().process_frame
	f = FileAccess.open(meta_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema_version": 999}))
	f.close()
	_tap_vp(screen, g.menu._item_rect(1).get_center(), false)
	await get_tree().process_frame
	f = FileAccess.open(meta_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(meta_c))
	f.close()
	_key_vp(screen, KEY_ESCAPE)
	await get_tree().process_frame
	_check(not g.menu.visible and g._mode == &""
		and g.run.state.weapon_slots == [Weapons.MAIN_ID, chosen_weapon]
		and g.run.state.weapon_ranks[0] == 1 and g.run.state.weapon_mods[0] == Weapons.AFFIXES[0]
		and not g.run.visit().taken.has("site_0")
		and not (SaveManager.load_meta(2).unlocked_weapons as Array).has(String(Weapons.SCYTHE)),
		"Item2 free weapon chest unlock failure + Esc cancel after recovery leaves old weapon rank/affix and chest intact")

	get_tree().paused = false
	g.free()
	await get_tree().process_frame


func _item3_pending_settlement_matrix_and_protection() -> void:
	_clear_slots()
	# Build reference valid snapshots for all 5 legal v3 states
	var r_dun := Run.new()
	r_dun.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
	var s_dun: Dictionary = r_dun.serialize()

	var r_fresh := _make_boss_run(7726, 0)
	var s_fresh: Dictionary = r_fresh.serialize()

	var a_act := _spawn_boss_arena(3, _make_boss_run(7726, 0))
	await _ticks(3)
	a_act.checkpoint()
	var s_act: Dictionary = a_act.run.serialize()
	var s_vic: Dictionary = s_act.duplicate(true)
	s_vic.extras.boss_defeated = true
	s_vic.extras.pending_settlement = "victory"
	s_vic.extras.boss.hp = 0.0
	var s_def: Dictionary = s_act.duplicate(true)
	s_def.hp = 0.0
	s_def.extras.pending_settlement = "defeat"
	a_act.free()
	await get_tree().process_frame

	_check(Run.valid_data(s_dun) and Run.valid_data(s_fresh) and Run.valid_data(s_act)
		and Run.valid_data(s_vic) and Run.valid_data(s_def),
		"Item3 all 5 legal v3 states (dungeon, fresh boss, active boss, pending victory, pending defeat) pass valid_data")

	# Negative matrix — every contradictory state MUST be rejected AND must not mutate a live Run on failed restore!
	var neg_cases: Dictionary[String, Dictionary] = {}
	var c1: Dictionary = s_act.duplicate(true); c1.extras.pending_settlement = "defeat"; neg_cases["full_hp_defeat"] = c1
	var c2: Dictionary = s_dun.duplicate(true); c2.hp = 0.0; c2.extras.pending_settlement = "defeat"; neg_cases["dungeon_fake_defeat_0hp"] = c2
	var c3: Dictionary = s_dun.duplicate(true); c3.extras.pending_settlement = "defeat"; neg_cases["dungeon_fake_defeat_fullhp"] = c3
	var c4: Dictionary = s_dun.duplicate(true); c4.extras.pending_settlement = "victory"; c4.extras.boss_defeated = true; neg_cases["dungeon_fake_victory"] = c4
	var c5: Dictionary = s_dun.duplicate(true); c5.extras.boss = s_act.extras.boss.duplicate(true); neg_cases["dungeon_with_boss"] = c5
	var c6: Dictionary = s_fresh.duplicate(true); c6.hp = 0.0; c6.extras.pending_settlement = "defeat"; neg_cases["empty_boss_pending_defeat"] = c6
	var c7: Dictionary = s_fresh.duplicate(true); c7.extras.pending_settlement = "victory"; c7.extras.boss_defeated = true; neg_cases["empty_boss_pending_victory"] = c7
	var c8: Dictionary = s_vic.duplicate(true); c8.extras.boss.hp = 120.0; neg_cases["alive_boss_pending_victory"] = c8
	var c9: Dictionary = s_act.duplicate(true); c9.extras.boss.hp = 0.0; neg_cases["unsettled_zero_hp_boss"] = c9
	var c10: Dictionary = s_def.duplicate(true); c10.extras.boss.hp = 0.0; neg_cases["defeat_with_dead_boss"] = c10
	var c11: Dictionary = s_def.duplicate(true); c11.extras.boss_defeated = true; neg_cases["defeat_with_boss_defeated"] = c11
	var c12: Dictionary = s_act.duplicate(true); c12.extras.pending_settlement = "bogus"; neg_cases["unknown_pending_enum"] = c12
	var c13: Dictionary = s_act.duplicate(true); c13.extras.boss.pillars = [{"x": 300.0, "delay": 0.2, "life": 0.5}]; neg_cases["incomplete_pillar"] = c13
	var c14: Dictionary = s_def.duplicate(true); c14.max_hp = 0.0; neg_cases["zero_max_hp"] = c14
	var r_v2 := Run.new(); r_v2.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.LEGACY_V2)
	var c15: Dictionary = r_v2.serialize(); c15.extras["heat"] = 0; c15.extras["stage"] = "boss_arena"; c15.extras["pending_settlement"] = "defeat"; neg_cases["v2_with_v3_injection"] = c15

	var all_neg_rejected: bool = true
	var failed_neg: Array[String] = []
	var live_guard := _make_boss_run(7726, 0)
	live_guard.state.coins = 77
	for k: String in neg_cases:
		if Run.valid_data(neg_cases[k]) or live_guard.restore(neg_cases[k]):
			all_neg_rejected = false
			failed_neg.append(k)
	_check(all_neg_rejected and live_guard.state.coins == 77,
		"Item3 all 15 contradictory/corrupted states rejected without mutating live Run (leaks=%s)" % [str(failed_neg)])

	# Main bad (hp=100 + pending="defeat") + healthy .bak -> zero-write Title preview, .bak recovery on playable_run!
	_clear_slots()
	SaveManager.save_meta(3, SaveManager.default_meta())
	SaveManager.save_meta(3, SaveManager.default_meta()) # creates .bak too
	SaveManager.save_run(3, s_act)
	SaveManager.save_run(3, s_act) # creates healthy run.json.bak
	var run3_path: String = temp.path_join("slot_3_run.json")
	var f_mut := FileAccess.open(run3_path, FileAccess.WRITE)
	f_mut.store_string(JSON.stringify(c1))
	f_mut.close()
	var hashes_before_preview: Dictionary = _slot_hashes(3)
	var peek_st: StringName = SaveManager.slot_state(3)
	var peek_r: Dictionary = SaveManager.peek_run(3)
	var app := AppScene.instantiate() as App
	screen.add_child(app)
	await _ticks(2)
	app.title.reload_slot(3)
	await _ticks(1)
	var hashes_after_preview: Dictionary = _slot_hashes(3)
	app.free()
	await get_tree().process_frame
	_check(peek_st == &"playable" and String(peek_r.extras.pending_settlement) == ""
		and hashes_after_preview == hashes_before_preview,
		"Item3 Title preview on bad-main + healthy-bak is strictly zero-write and surfaces healthy backup")
	var recovered: Dictionary = SaveManager.playable_run(3)
	var r_rec := Run.new()
	var ok_rec: bool = r_rec.restore(recovered)
	var a_rec := _spawn_boss_arena(3, r_rec)
	await _ticks(4)
	var bak_after: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(run3_path + ".bak"))
	_check(ok_rec and r_rec.pending_settlement == "" and r_rec.run_id == String(s_act.run_id)
		and not a_rec.ended and a_rec.boss.is_alive() and a_rec.boss.health == float(s_act.extras.boss.hp)
		and SaveManager.load_meta(3).get("settled_run", "") == ""
		and Run.valid_data(bak_after) and String(bak_after.extras.pending_settlement) == "",
		"Item3 playable_run recovers healthy .bak with ended=false, no false receipt, and intact healthy .bak")
	a_rec.free()
	await get_tree().process_frame

	# Both main & .bak contradictory -> 4-file SHA-256 read-only protection!
	for p: String in [run3_path, run3_path + ".bak"]:
		var fb := FileAccess.open(p, FileAccess.WRITE)
		fb.store_string(JSON.stringify(c1))
		fb.close()
	var hashes_corrupt: Dictionary = _slot_hashes(3)
	var cor_state: StringName = SaveManager.slot_state(3)
	var cor_peek: Dictionary = SaveManager.peek_run(3)
	var cor_play: Dictionary = SaveManager.playable_run(3)
	var cor_save: Error = SaveManager.save_run(3, s_act)
	var cor_clear: Error = SaveManager.clear_run(3)
	var cor_settle: Error = SaveManager.settle(3, r_rec, false)
	_check(cor_state == &"corrupted" and SaveManager.is_slot_protected(3)
		and cor_peek.is_empty() and cor_play.is_empty()
		and cor_save == ERR_FILE_UNRECOGNIZED and cor_clear == ERR_FILE_UNRECOGNIZED and cor_settle == ERR_FILE_UNRECOGNIZED
		and _slot_hashes(3) == hashes_corrupt,
		"Item3 both-corrupt slot protects all 4 files byte-for-byte with zero side effects")

	# Future version in run.bak -> 4-file SHA-256 read-only protection even with valid main/meta!
	var fw := FileAccess.open(run3_path, FileAccess.WRITE)
	fw.store_string(JSON.stringify(s_act))
	fw.close()
	var fwb := FileAccess.open(run3_path + ".bak", FileAccess.WRITE)
	fwb.store_string(JSON.stringify({"schema_version": 99}))
	fwb.close()
	var hashes_future: Dictionary = _slot_hashes(3)
	var fut_state: StringName = SaveManager.slot_state(3)
	var fut_save: Error = SaveManager.save_run(3, s_act)
	var fut_del: Error = SaveManager.delete_slot(3)
	var fut_clr: Error = SaveManager.clear_unreadable_slot(3)
	_check(fut_state == &"future" and SaveManager.has_newer_save(3)
		and fut_save == ERR_FILE_UNRECOGNIZED and fut_del == ERR_FILE_UNRECOGNIZED and fut_clr == ERR_FILE_UNRECOGNIZED
		and _slot_hashes(3) == hashes_future,
		"Item3 future-version file in run.bak locks all 4 slot files strictly read-only")


func _item4_boss_hud_dual_weapons_and_devices() -> void:
	_clear_slots()
	InputRouter.active_device = &"keyboard"
	# 4a. Default [Homa, Umbrella]
	var r_def := _make_boss_run(7726, 0)
	var a := _spawn_boss_arena(1, r_def)
	await _ticks(3)
	a.boss.set_physics_process(false)
	var slots_def: Array = a.hud.ability_slots()
	var notice_def: String = a.entry_notice_text()
	var hint_def: String = a.hud.controls_hint_text()
	_check(slots_def.size() == 6
		and slots_def[0].item_id == Weapons.MAIN_ID and slots_def[0].role == &"attack" and slots_def[0].active
		and slots_def[1].item_id == Weapons.OFF_ID and slots_def[1].role == &"parry" and not slots_def[1].active
		and slots_def[2].item_id == r_def.state.gadget_slots[0] and slots_def[3].item_id == r_def.state.gadget_slots[1]
		and "连弹" in notice_def and "J 攻击" in hint_def and "K 弹反" in hint_def and "跳/滑翔" in hint_def,
		"Item4 default [Homa, Umbrella] Boss HUD exposes 6 live cells, parry role on slot 1, and parry entry notice")

	# 4b. Umbrella in Slot 0 via real X swap -> parry role, icon, & parry_cd move strictly to slot 0, while slot 1 attacks with Homa!
	_key(KEY_X)
	await _ticks(2)
	var slots_u0: Array = a.hud.ability_slots()
	var hint_u0: String = a.hud.controls_hint_text()
	# Trigger slot 0 (attack action -> now Umbrella parry!) and verify parry_cd shows ONLY on slot 0 + touch_remaining(0)!
	_key(KEY_J)
	await _ticks(2)
	var slots_u0_cd: Array = a.hud.ability_slots()
	var touch_u0_rem0: float = a.touch._remaining(0)
	var touch_u0_rem3: float = a.touch._remaining(3)
	await _ticks(24)
	# Trigger slot 1 (parry action -> now Homa swing!)
	_key(KEY_K)
	await _ticks(2)
	var homa_swung_slot1: bool = a.player._attack != null and a.player._weapon.id == Weapons.MAIN_ID
	_check(a.player.state.weapon_slots == [Weapons.OFF_ID, Weapons.MAIN_ID]
		and slots_u0[0].item_id == Weapons.OFF_ID and slots_u0[0].role == &"parry"
		and slots_u0[1].item_id == Weapons.MAIN_ID and slots_u0[1].role == &"attack" and slots_u0[1].active
		and "J 弹反" in hint_u0 and "K 攻击" in hint_u0
		and slots_u0_cd[0].cooldown > 0.0 and slots_u0_cd[1].cooldown == 0.0
		and touch_u0_rem0 > 0.0 and touch_u0_rem3 == 0.0
		and homa_swung_slot1
		and a.touch._caption(0) == "弹反" and a.touch._caption(3) == "攻击"
		and a.touch._icon(0) == Armory.icon(Weapons.OFF_ID) and a.touch._icon(3) == Armory.icon(Weapons.MAIN_ID),
		"Item4 Umbrella swapped to slot 0 moves parry label, hint, touch icon/caption/cd to slot 0 and K swings Homa")
	a.free()
	await get_tree().process_frame

	# 4c. Dual Main [Plum Fan, Staff of Homa] -> NO Umbrella, NO parry prompt, BOTH attack keys + real gadget_1 CD, X swap + cold reload!
	var r_dual := _make_boss_run(7726, 0)
	r_dual.state.equip_weapon(1, Weapons.FAN, 0, &"")
	r_dual.state.swap_hands() # -> [plum_fan, staff_of_homa]
	var a2 := _spawn_boss_arena(2, r_dual)
	await _ticks(3)
	a2.boss.set_physics_process(false)
	var slots_dual: Array = a2.hud.ability_slots()
	var notice_dual: String = a2.entry_notice_text()
	var hint_dual: String = a2.hud.controls_hint_text()
	var parry_blocked: bool = not a2.player.begin_parry()
	# Real K (slot 1 = Homa attack) -> drawn_slot becomes 1!
	_key(KEY_K)
	await _ticks(2)
	var drew_slot1: bool = a2.player.state.drawn_slot == 1 and a2.hud.ability_slots()[1].active and a2.player._weapon.id == Weapons.MAIN_ID
	await _ticks(22)
	# Real J (slot 0 = Plum Fan attack) -> drawn_slot moves back to 0!
	_key(KEY_J)
	await _ticks(2)
	var drew_slot0: bool = a2.player.state.drawn_slot == 0 and a2.hud.ability_slots()[0].active and a2.player._weapon.id == Weapons.FAN
	# Real gadget_1 trigger (KEY_1) -> live tactical cooldown reflects in BOTH HUD dock and touch_controls!
	_key(KEY_1)
	await _ticks(2)
	a2._show_touch(true)
	var slots_touch: Array = a2.hud.ability_slots()
	var g0_cd_live: bool = slots_touch[2].cooldown > 0.0 and a2.touch._remaining(6) > 0.0
	# Real touch pause button tap on Boss Arena!
	_tap_vp(screen, a2.hud._back_box().get_center(), true)
	await _ticks(1)
	var touch_pause_ok: bool = a2.menu.visible and a2._mode == &"pause"
	a2._resume_arena()
	await _ticks(1)
	_check(slots_dual.size() == 6
		and slots_dual[0].item_id == Weapons.FAN and slots_dual[0].role == &"attack" and slots_dual[0].icon == Armory.icon(Weapons.FAN)
		and slots_dual[1].item_id == Weapons.MAIN_ID and slots_dual[1].role == &"attack" and slots_dual[1].icon == Armory.icon(Weapons.MAIN_ID)
		and slots_dual[0].cooldown == 0.0 and slots_dual[1].cooldown == 0.0
		and not ("弹反" in notice_dual) and not ("连弹" in notice_dual) and "闪避" in notice_dual and "削韧" in notice_dual
		and not ("弹反" in hint_dual) and not ("滑翔" in hint_dual) and "J 攻击" in hint_dual and "K 攻击" in hint_dual
		and parry_blocked and drew_slot1 and drew_slot0 and g0_cd_live and touch_pause_ok
		and slots_touch.size() == 4
		and a2.touch._caption(0) == "攻击" and a2.touch._caption(3) == "攻击"
		and a2.touch._icon(0) == Armory.icon(Weapons.FAN) and a2.touch._icon(3) == Armory.icon(Weapons.MAIN_ID),
		"Item4 dual-main [Fan, Homa] Boss HUD, touch dock, real J/K attacks, live gadget CD, and touch pause sync with zero parry prompts")

	# Real InputEventJoypadButton switches device to gamepad & verifies exact Xbox mapped labels!
	a2._show_touch(false)
	var pad_ev := InputEventJoypadButton.new()
	pad_ev.button_index = JOY_BUTTON_DPAD_RIGHT
	pad_ev.pressed = true
	InputRouter.observe_device(pad_ev)
	var hint_pad: String = a2.hud.controls_hint_text()
	var slots_pad_cd: Array = a2.hud.ability_slots()
	var g0_pad_cd_text: bool = slots_pad_cd[2].cooldown > 0.0 and slots_pad_cd[2].key_label.ends_with("s")
	a2.player.state.gadget_cds[0] = 0.0
	var slots_pad: Array = a2.hud.ability_slots()
	_check(InputRouter.active_device == &"gamepad"
		and not ("弹反" in hint_pad) and not ("滑翔" in hint_pad)
		and "左摇杆" in hint_pad and "X 攻击" in hint_pad and "RB 攻击" in hint_pad and "MENU 暂停" in hint_pad
		and g0_pad_cd_text
		and slots_pad[0].key_label == "X" and slots_pad[1].key_label == "RB"
		and slots_pad[2].key_label == "LT" and slots_pad[3].key_label == "RT"
		and slots_pad[4].key_label == "B" and slots_pad[5].key_label == "LB",
		"Item4 real gamepad event updates Boss HUD dual-main hint and exact Xbox labels across all 6 dock cells")
	var key_ev := InputEventKey.new(); key_ev.keycode = KEY_D; key_ev.pressed = true
	InputRouter.observe_device(key_ev)

	# Real X hand swap + cold save/reload persistence!
	await _ticks(25)
	_key(KEY_X)
	await _ticks(2)
	var save_swapped: Error = a2.checkpoint()
	a2.free()
	await get_tree().process_frame
	var r_reload := Run.new()
	r_reload.restore(SaveManager.load_run(2))
	var a3 := _spawn_boss_arena(2, r_reload)
	await _ticks(3)
	var slots_reloaded: Array = a3.hud.ability_slots()
	_check(save_swapped == OK and a3.player.state.weapon_slots == [Weapons.MAIN_ID, Weapons.FAN]
		and slots_reloaded[0].item_id == Weapons.MAIN_ID and slots_reloaded[0].active
		and slots_reloaded[1].item_id == Weapons.FAN
		and not ("弹反" in a3.entry_notice_text()),
		"Item4 real X hand swap persists across cold save/reload and keeps Boss HUD synced")
	a3.free()
	await get_tree().process_frame

	# 4d. Zero-regression check: Hub, Courtyard, AND Dungeon HUD (6 desktop / 4 compact touch / map & pause boxes)!
	var hub := HubScene.instantiate() as HubScript
	hub.save_slot = 1
	screen.add_child(hub)
	await _ticks(2)
	var hub_hint: String = hub.hud.controls_hint_text()
	var hub_slots: Array = hub.hud.ability_slots()
	hub.free()
	await get_tree().process_frame
	var court := Courtyard.new()
	court.save_slot = 1
	screen.add_child(court)
	await _ticks(2)
	var court_slots: Array = court.hud.ability_slots()
	var court_hint: String = court.hud.controls_hint_text()
	court.free()
	await get_tree().process_frame
	var r_dh := Run.new()
	r_dh.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
	var b_dh := Builder.new()
	b_dh.save_slot = 1
	b_dh.run = r_dh
	screen.add_child(b_dh)
	await _ticks(2)
	var dh_desk: Array = b_dh.hud.ability_slots()
	b_dh._show_touch(true)
	var dh_touch: Array = b_dh.hud.ability_slots()
	var dh_boxes_ok: bool = b_dh.hud.map_box().size.x > 0.0 and b_dh.hud.pause_box().size.x > 0.0
	b_dh.free()
	await get_tree().process_frame
	_check("F  站点互动" in hub_hint and hub_slots.size() == 4
		and court_slots.size() == 4 and "F  记录断点" in court_hint
		and dh_desk.size() == 6 and dh_touch.size() == 4 and not dh_desk[0].schools.is_empty() and dh_boxes_ok,
		"Item4 shared HUD preserves Wangsheng Hub, Training Courtyard, and Dungeon HUD (6/4 cells, schools, map/pause)")


func _item5_courtyard_f9_preview_and_cross_scene(cfg_path: String) -> void:
	_clear_slots()
	SettingsManager.configure_path(cfg_path)
	SettingsManager.reset_defaults()
	InputRouter.active_device = &"keyboard"

	# 5a. PC auto mode with REAL KEY_F9 / KEY_B events: off -> F9 on -> B stays on -> unrelated settings keep F9 ->
	#     held touch/stick release -> F9 off -> B stays off -> F9 never persisted on disk -> real touch_mode applies!
	var court := Courtyard.new()
	court.save_slot = 1
	screen.add_child(court)
	await _ticks(3)
	var init_vis: bool = court.touch.overlay_visible()
	var bubbles_0: bool = SettingsManager.combat_bubbles
	_key(KEY_F9)
	await _ticks(2)
	var after_f9_on: bool = court.touch.overlay_visible() and court.hud._touch_shown
	# Verify F9 did NOT persist touch_mode to disk (remains "auto")!
	var f9_not_persisted: bool = SettingsManager.touch_mode == "auto"
	_key(KEY_B)
	await _ticks(2)
	var after_b1_vis: bool = court.touch.overlay_visible() and court.hud._touch_shown
	var bubbles_1: bool = SettingsManager.combat_bubbles
	# Unrelated settings (volume, FPS, scale, opacity, preset) MUST update live WITHOUT wiping F9 preview!
	SettingsManager.set_value(&"master_volume", 0.6)
	SettingsManager.set_value(&"show_fps", true)
	SettingsManager.set_value(&"touch_scale", 1.22)
	SettingsManager.set_value(&"touch_opacity", 0.55)
	SettingsManager.set_value(&"touch_preset", "tablet")
	await _ticks(1)
	var style_ok: bool = court.touch.overlay_visible() and is_equal_approx(court.touch.control_scale, 1.22) and is_equal_approx(court.touch.control_opacity, 0.55) and court.touch.layout_preset == "tablet"
	# Hold touch attack + joystick drag while F9 preview is ON, then toggle F9 OFF -> held inputs MUST release!
	# The drag below starts at an arbitrary point and is measured from that finger, not the fixed base.
	SettingsManager.set_value(&"joystick_mode", "floating", false)
	var safe_vp := Rect2(Vector2.ZERO, Vector2(screen.size))
	var k_s: float = court.touch._layout_scale(safe_vp)
	var atk_center: Vector2 = court.touch._button_center(0, safe_vp, k_s)
	var press_btn := InputEventScreenTouch.new(); press_btn.index = 1; press_btn.position = atk_center; press_btn.pressed = true
	screen.push_input(press_btn, true)
	var press_joy := InputEventScreenTouch.new(); press_joy.index = 2; press_joy.position = Vector2(120, 600); press_joy.pressed = true
	screen.push_input(press_joy, true)
	var drag_joy := InputEventScreenDrag.new(); drag_joy.index = 2; drag_joy.position = Vector2(180, 600)
	screen.push_input(drag_joy, true)
	var held_before_hide: bool = InputRouter.pressed(&"attack") and InputRouter.axis().x > 0.3
	_key(KEY_F9)
	await _ticks(2)
	var after_f9_off: bool = not court.touch.overlay_visible() and not court.hud._touch_shown
	var released_after_hide: bool = not InputRouter.pressed(&"attack") and InputRouter.axis().length() < 0.01
	SettingsManager.set_value(&"joystick_mode", "fixed", false)
	_key(KEY_B)
	await _ticks(2)
	var after_b2_off: bool = not court.touch.overlay_visible() and not court.hud._touch_shown
	var bubbles_2: bool = SettingsManager.combat_bubbles
	# Genuinely changing touch_mode MUST apply immediately!
	SettingsManager.set_value(&"touch_mode", "on")
	await _ticks(1)
	var mode_on_applied: bool = court.touch.overlay_visible()
	SettingsManager.set_value(&"touch_mode", "off")
	await _ticks(1)
	var mode_off_applied: bool = not court.touch.overlay_visible()
	court.free()
	await get_tree().process_frame
	_check(not init_vis and after_f9_on and f9_not_persisted and after_b1_vis and bubbles_0 and not bubbles_1
		and style_ok and held_before_hide and after_f9_off and released_after_hide
		and after_b2_off and bubbles_2 and mode_on_applied and mode_off_applied,
		"Item5 Courtyard real KEY_F9/KEY_B survives both ways, keeps auto non-persistent, refreshes styles, releases held inputs, and applies touch_mode")

	# 5b. touch_mode="on" temporary F9 hide + restart restores "on"; touch_mode="off" temp F9 show + restart restores "off"!
	SettingsManager.set_value(&"touch_mode", "on")
	SettingsManager.set_value(&"combat_bubbles", false)
	var c_on := Courtyard.new()
	c_on.save_slot = 1
	screen.add_child(c_on)
	await _ticks(2)
	var on_init: bool = c_on.touch.overlay_visible()
	_key(KEY_F9)
	await _ticks(2)
	var on_hidden: bool = not c_on.touch.overlay_visible()
	_key(KEY_B)
	await _ticks(2)
	var on_stays_hidden: bool = not c_on.touch.overlay_visible() and SettingsManager.combat_bubbles
	c_on.free()
	await get_tree().process_frame
	SettingsManager.configure_path(cfg_path)
	var c_on_re := Courtyard.new()
	c_on_re.save_slot = 1
	screen.add_child(c_on_re)
	await _ticks(2)
	var on_reloaded: bool = c_on_re.touch.overlay_visible() and SettingsManager.touch_mode == "on" and SettingsManager.combat_bubbles
	c_on_re.free()
	await get_tree().process_frame

	SettingsManager.set_value(&"touch_mode", "off")
	var c_off := Courtyard.new()
	c_off.save_slot = 1
	screen.add_child(c_off)
	await _ticks(2)
	var off_init: bool = not c_off.touch.overlay_visible()
	_key(KEY_F9)
	await _ticks(2)
	var off_shown: bool = c_off.touch.overlay_visible()
	_key(KEY_B)
	await _ticks(2)
	var off_stays_shown: bool = c_off.touch.overlay_visible()
	c_off.free()
	await get_tree().process_frame
	SettingsManager.configure_path(cfg_path)
	var c_off_re := Courtyard.new()
	c_off_re.save_slot = 1
	screen.add_child(c_off_re)
	await _ticks(2)
	var off_reloaded: bool = not c_off_re.touch.overlay_visible() and SettingsManager.touch_mode == "off"
	c_off_re.free()
	await get_tree().process_frame
	_check(on_init and on_hidden and on_stays_hidden and on_reloaded
		and off_init and off_shown and off_stays_shown and off_reloaded,
		"Item5 Courtyard F9 temp hide/show works under touch_mode=on/off without persisting and restores cleanly on restart")

	# 5c. Cross-scene cold-init + touch pause + SettingsPanel left/right adjustment across Hub, Dungeon, Boss!
	SettingsManager.set_value(&"touch_mode", "off")
	SettingsManager._loaded = false
	var app := AppScene.instantiate() as App
	app.fixed_seed = "7726"
	screen.add_child(app)
	await _ticks(2)
	app._enter_hub()
	await _ticks(3)
	_key(KEY_F9)
	await _ticks(2)
	_key(KEY_B)
	await _ticks(2)
	var hub_f9_ok: bool = app.hub.touch.overlay_visible()
	# Tap touch pause in Hub -> open SettingsPanel -> adjust master_volume (row 0) via KEY_LEFT -> close -> F9 still ON!
	_tap_vp(screen, app.hub.hud._back_box().get_center(), true)
	await _ticks(1)
	app.hub._on_menu_choice(1) # opens settings_panel
	await _ticks(1)
	var vol_before: float = SettingsManager.master_volume
	app.settings_panel.choice = 0
	_key_vp(screen, KEY_LEFT)
	await _ticks(1)
	var vol_changed: bool = SettingsManager.master_volume < vol_before
	app.settings_panel.dismiss()
	await _ticks(2)
	var hub_after_vol_ok: bool = app.hub.touch.overlay_visible() and vol_changed

	# Dungeon cold-init + touch pause check
	SettingsManager._loaded = false
	var r_d := Run.new()
	r_d.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
	app._play(r_d)
	await _ticks(3)
	_key(KEY_F9)
	await _ticks(2)
	_key(KEY_B)
	await _ticks(2)
	var dun_f9_ok: bool = app.dungeon.level.touch.overlay_visible()
	_tap_vp(screen, app.dungeon.hud.pause_box().get_center(), true)
	await _ticks(2)
	var dun_touch_pause_ok: bool = app.dungeon.menu.visible and app.dungeon._mode == &"pause"
	app.dungeon._resume()
	await _ticks(1)

	# Boss Arena cold-init + touch pause -> SettingsPanel -> adjust touch_mode (row 4) via KEY_RIGHT -> immediate apply!
	SettingsManager._loaded = false
	app._enter_boss_arena(_make_boss_run(7726, 0))
	await _ticks(3)
	_key(KEY_F9)
	await _ticks(2)
	_key(KEY_B)
	await _ticks(2)
	var boss_f9_ok: bool = app.boss_arena.touch.overlay_visible()
	_tap_vp(screen, app.boss_arena.hud._back_box().get_center(), true)
	await _ticks(1)
	app.boss_arena._on_menu_choice(2) # opens settings_panel
	await _ticks(1)
	app.settings_panel.choice = 4 # touch_mode ("off" -> KEY_RIGHT -> "auto" -> desktop false!)
	_key_vp(screen, KEY_RIGHT)
	await _ticks(1)
	app.settings_panel.dismiss()
	await _ticks(2)
	var boss_mode_applied: bool = SettingsManager.touch_mode == "auto" and not app.boss_arena.touch.overlay_visible()
	get_tree().paused = false
	app.free()
	await get_tree().process_frame
	_check(hub_f9_ok and hub_after_vol_ok and dun_f9_ok and dun_touch_pause_ok and boss_f9_ok and boss_mode_applied,
		"Item5 cross-scene Hub/Dungeon/Boss preserve F9 on B & Settings volume edit, support touch pause, and apply Settings touch_mode L/R")
	SettingsManager.reset_defaults()
