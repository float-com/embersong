extends "res://tests/m2_suite.gd"
## M3B core regression suite:
## - SettingsManager persistence, clamping, corrupt fallback, reset, write failure, F9 vs B
## - 8 Outfits distinct palettes/particles/bows, strict validation, formal vs training isolation
## - Soul Furnace 5 upgrades (levels, costs, total=715, atomic purchase, max/insufficient/protected)
## - Anti-suicide death coin retention, Homa temper deterministic +1, deterministic shop rerolls
## - Heat 0-2 exact HP/ATK/crystal multipliers, unified settlement_bill (no double-counting),
##   step-by-step highest_heat unlock, locked Heat refusal, 3-slot selective delete
## - 18 Achievements strictly 10 visible + 8 hidden, first_parry preserved, provable legacy backfill

const Outfits = preload("res://src/core/outfit_catalog.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")


func exercise() -> bool:
	_settings_manager_checks()
	_outfit_catalog_and_isolation()
	_soul_furnace_and_economy()
	_heat_settlement_and_slot_delete()
	_achievement_catalog_and_backfill()
	return true


func _settings_manager_checks() -> void:
	var prev_path: String = SettingsManager.get_settings_path()
	var cfg_path: String = temp.path_join("settings_test.cfg")
	SettingsManager.configure_path(cfg_path)
	_check(SettingsManager.get_settings_path() == cfg_path, "SettingsManager accepts injectable path before reading formal user://settings.cfg")
	_check(is_equal_approx(SettingsManager.master_volume, 1.0) and is_equal_approx(SettingsManager.sfx_volume, 1.0)
		and is_equal_approx(SettingsManager.shake_scale, 1.0) and SettingsManager.combat_bubbles
		and SettingsManager.touch_mode == "auto" and is_equal_approx(SettingsManager.touch_scale, 1.0)
		and is_equal_approx(SettingsManager.touch_opacity, 0.80) and SettingsManager.touch_preset == "phone"
		and not SettingsManager.show_fps,
		"SettingsManager initializes all 9 defaults cleanly")

	# Persist custom values + out-of-range clamping
	_check(SettingsManager.set_value(&"master_volume", 1.8) == OK and is_equal_approx(SettingsManager.master_volume, 1.0),
		"master_volume clamps upper bound to 1.0")
	_check(SettingsManager.set_value(&"sfx_volume", 0.45) == OK and is_equal_approx(SettingsManager.sfx_volume, 0.45),
		"sfx_volume persists valid value")
	_check(SettingsManager.set_value(&"shake_scale", -0.5) == OK and is_equal_approx(SettingsManager.shake_scale, 0.0),
		"shake_scale clamps lower bound to 0.0")
	_check(SettingsManager.set_value(&"combat_bubbles", false) == OK and not SettingsManager.combat_bubbles,
		"combat_bubbles toggles off and saves")
	_check(SettingsManager.set_value(&"touch_mode", "on") == OK and SettingsManager.default_touch_visible(),
		"touch_mode 'on' forces default_touch_visible true")
	_check(SettingsManager.set_value(&"touch_scale", 1.99) == OK and is_equal_approx(SettingsManager.touch_scale, 1.30),
		"touch_scale clamps upper bound to 1.30")
	_check(SettingsManager.set_value(&"touch_opacity", 0.01) == OK and is_equal_approx(SettingsManager.touch_opacity, 0.20),
		"touch_opacity clamps lower bound to 0.20")
	_check(SettingsManager.set_value(&"touch_preset", "tablet") == OK and SettingsManager.touch_preset == "tablet",
		"touch_preset switches to tablet")
	_check(SettingsManager.set_value(&"show_fps", true) == OK and SettingsManager.show_fps,
		"show_fps toggles on")

	# Cold reload from disk verifies persistence
	SettingsManager.configure_path(cfg_path)
	_check(is_equal_approx(SettingsManager.sfx_volume, 0.45) and is_equal_approx(SettingsManager.shake_scale, 0.0)
		and not SettingsManager.combat_bubbles and SettingsManager.touch_mode == "on"
		and is_equal_approx(SettingsManager.touch_scale, 1.30) and is_equal_approx(SettingsManager.touch_opacity, 0.20)
		and SettingsManager.touch_preset == "tablet" and SettingsManager.show_fps,
		"all 9 settings survive cold reload from isolated settings.cfg")

	# Out-of-range values edited directly in file clamp on load
	var bad_range := FileAccess.open(cfg_path, FileAccess.WRITE)
	bad_range.store_string("[audio]\nmaster_volume=5.0\nsfx_volume=-2.0\n[touch]\nmode=\"bogus\"\nscale=0.1\nopacity=9.0\npreset=\"unknown\"\n")
	bad_range.close()
	SettingsManager.configure_path(cfg_path)
	_check(is_equal_approx(SettingsManager.master_volume, 1.0) and is_equal_approx(SettingsManager.sfx_volume, 0.0)
		and SettingsManager.touch_mode == "auto" and is_equal_approx(SettingsManager.touch_scale, 0.80)
		and is_equal_approx(SettingsManager.touch_opacity, 1.0) and SettingsManager.touch_preset == "phone",
		"out-of-range and unknown string settings clamp/fallback safely on load")

	# Corrupt syntax file falls back cleanly with last_load_recovered=true
	var corrupt := FileAccess.open(cfg_path, FileAccess.WRITE)
	corrupt.store_string("[[[ not valid config ===\n=broken=line")
	corrupt.close()
	SettingsManager.configure_path(cfg_path)
	_check(SettingsManager.last_load_recovered and is_equal_approx(SettingsManager.master_volume, 1.0)
		and SettingsManager.touch_mode == "auto",
		"corrupt settings.cfg falls back cleanly to defaults")

	# Reset defaults restores & writes cleanly
	SettingsManager.set_value(&"show_fps", true)
	_check(SettingsManager.reset_defaults() == OK and not SettingsManager.show_fps and SettingsManager.combat_bubbles,
		"reset_defaults restores all defaults and persists cleanly")

	# Write failure: pointing to a directory path fails gracefully without crashing
	var bad_dir: String = temp.path_join("settings_as_dir")
	DirAccess.make_dir_recursive_absolute(bad_dir)
	var blocker: String = bad_dir.path_join("file.cfg")
	# Create a directory at blocker so rename/write to blocker fails
	DirAccess.make_dir_recursive_absolute(blocker)
	SettingsManager.configure_path(blocker)
	var write_err: Error = SettingsManager.set_value(&"show_fps", true)
	_check(write_err != OK and SettingsManager.last_save_error != OK,
		"settings write failure returns non-OK error code cleanly")
	DirAccess.remove_absolute(blocker)
	DirAccess.remove_absolute(bad_dir)

	# F9 temporary touch preview vs persistent touch_mode & B persistent combat_bubbles semantics
	SettingsManager.configure_path(cfg_path)
	SettingsManager.reset_defaults()
	SettingsManager.set_value(&"touch_mode", "off")
	_check(not SettingsManager.default_touch_visible(), "touch_mode 'off' disables default touch visibility")
	SettingsManager.set_value(&"combat_bubbles", false)
	_check(not SettingsManager.combat_bubbles and SettingsManager.effective_sfx_gain() == 1.0,
		"combat_bubbles persists off while effective_sfx_gain remains 1.0")
	# B6: Master bus carries master_volume; AudioStreamPlayer applies sfx_player_gain() ONLY (no double-multiply!)
	SettingsManager.set_value(&"master_volume", 0.50, false)
	SettingsManager.set_value(&"sfx_volume", 1.00, false)
	var player_gain_half: float = SettingsManager.sfx_player_gain()
	var eff_gain_half: float = SettingsManager.effective_sfx_gain()
	var voice_ok: bool = true
	if SfxSynth._voices.has(&"slash"):
		voice_ok = is_equal_approx((SfxSynth._voices[&"slash"] as AudioStreamPlayer).volume_db, -7.0)
	SettingsManager.set_value(&"master_volume", 0.0, false)
	var gain_muted: float = SettingsManager.sfx_player_gain()
	SettingsManager.reset_defaults()
	_check(is_equal_approx(player_gain_half, 1.0) and is_equal_approx(eff_gain_half, 0.50)
		and voice_ok and is_equal_approx(gain_muted, 0.0),
		"B6 master=0.5 sfx=1.0 applies single attenuation (player_gain=1.0, effective=0.5) and master=0 mutes cleanly")

	# B5: Random starting weapon preserves chosen slot 2 (supporting dual-main no-umbrella builds) without duplicates!
	var m_b5: Dictionary = SaveManager.default_meta()
	m_b5["unlocked_weapons"] = [String(Weapons.MAIN_ID), String(Weapons.OFF_ID), String(Weapons.FAN)]
	m_b5["hub_weapons"] = [String(Weapons.MAIN_ID), String(Weapons.FAN)]
	m_b5["meta_upgrades"]["random_starting_weapon"] = true
	var b5_dual_kept: bool = true
	for s_val: int in [7726, 3, 11]:
		var r_b5 := Run.new()
		r_b5.start(s_val, m_b5, Gen.CURRENT, 0, Run.VERSION)
		if r_b5.state.weapon_slots[1] != Weapons.FAN or r_b5.state.weapon_slots[0] == Weapons.FAN or r_b5.state.weapon_slots.has(Weapons.OFF_ID):
			b5_dual_kept = false
	m_b5["unlocked_weapons"] = [String(Weapons.MAIN_ID), String(Weapons.BANE), String(Weapons.FAN), String(Weapons.OFF_ID)]
	var rolled_slot0: Dictionary[StringName, bool] = {}
	for s_val: int in range(1, 25):
		var r_b5b := Run.new()
		r_b5b.start(s_val, m_b5, Gen.CURRENT, 0, Run.VERSION)
		if r_b5b.state.weapon_slots[1] != Weapons.FAN or r_b5b.state.weapon_slots[0] == Weapons.FAN:
			b5_dual_kept = false
		rolled_slot0[r_b5b.state.weapon_slots[0]] = true
	_check(b5_dual_kept and rolled_slot0.size() >= 2,
		"B5 random starting weapon preserves chosen slot 2 (dual-main safe) and rolls slot 1 without duplicates")
	SettingsManager.set_value(&"master_volume", 0.5)
	SettingsManager.set_value(&"sfx_volume", 0.6)
	_check(is_equal_approx(SettingsManager.effective_sfx_gain(), 0.30),
		"effective_sfx_gain multiplies master_volume * sfx_volume accurately")

	# Restore clean settings path for remaining suites
	SettingsManager.configure_path(prev_path)


func _outfit_catalog_and_isolation() -> void:
	var all: Array[Outfits.Outfit] = Outfits.all_outfits()
	_check(all.size() == 8 and Outfits.ALL_IDS.size() == 8, "OutfitCatalog defines all 8 Hu Tao outfits")
	var expected_ids: Array[StringName] = [
		&"wangsheng_director", &"snow_plum", &"nether_wisp", &"lantern_gilded",
		&"crimson_eclipse", &"plum_shrine", &"cozy_pajamas", &"reindeer_bell",
	]
	var id_match: bool = true
	var palettes: Dictionary[String, bool] = {}
	var distinct_meta: bool = true
	for i: int in expected_ids.size():
		var eid: StringName = expected_ids[i]
		var o: Outfits.Outfit = Outfits.get_outfit(eid)
		if o == null or o.id != eid or o.palette.size() != 8:
			id_match = false
		else:
			var sig := PackedStringArray()
			for c: Color in o.palette:
				sig.append(c.to_html(false))
			palettes["|".join(sig)] = true
			if o.display_name.is_empty() or o.subtitle.is_empty() or o.unlock_condition.is_empty():
				distinct_meta = false
	_check(id_match and palettes.size() == 8 and distinct_meta,
		"all 8 outfit IDs have distinct 8-slot palettes, names, subtitles, and unlock hints")
	_check(Outfits.has_outfit(&"reindeer_bell") and not Outfits.has_outfit(&"nonexistent_outfit")
		and Outfits.valid_id_string("cozy_pajamas") and not Outfits.valid_id_string("fake_skin"),
		"strict outfit validation rejects unknown outfit IDs")

	# Formal hub_outfit vs training equipped_outfit separation:
	# Trying unowned snow_plum in training MUST NOT leak into a formal v3 run!
	var meta: Dictionary = SaveManager.default_meta()
	meta["equipped_outfit"] = String(Outfits.TRIAL_ID)
	meta["unlocked_outfits"] = [String(Outfits.DEFAULT_ID)]
	meta["hub_outfit"] = String(Outfits.DEFAULT_ID)
	var formal := Run.new()
	formal.start(7726, meta, Gen.CURRENT, 0, Run.VERSION)
	_check(formal.state.outfit_id == Outfits.DEFAULT_ID,
		"training trial of unowned snow_plum does not leak into formal v3 run")

	# Owned hub_outfit DOES apply cleanly into formal v3 run
	meta["unlocked_outfits"] = [String(Outfits.DEFAULT_ID), String(Outfits.PAJAMAS_ID)]
	meta["hub_outfit"] = String(Outfits.PAJAMAS_ID)
	var formal2 := Run.new()
	formal2.start(7726, meta, Gen.CURRENT, 0, Run.VERSION)
	_check(formal2.state.outfit_id == Outfits.PAJAMAS_ID,
		"owned hub_outfit applies cleanly into formal v3 run")

	# Corrupt outfit rejected by Run.valid_data
	var bad_save: Dictionary = formal2.serialize()
	bad_save["outfit"] = "corrupted_outfit_xyz"
	_check(not Run.valid_data(bad_save), "Run.valid_data rejects unknown outfit")


func _soul_furnace_and_economy() -> void:
	_check(MetaUpgrades.UPGRADE_IDS.size() == 5 and MetaUpgrades.total_max_cost() == 715,
		"Soul Furnace defines 5 upgrades with exact max total cost 715 crystals")

	# Seed slot 1 with 800 crystals and verify atomic purchases, max cap, insufficient funds, protected refusal
	var meta: Dictionary = SaveManager.default_meta()
	meta["soul_crystals"] = 800
	_check(SaveManager.save_meta(1, meta) == OK, "slot 1 seeded with 800 crystals")

	# Buy every level of every upgrade and verify exact total deducted == 715!
	var spent_total: int = 0
	var all_ok: bool = true
	for uid: StringName in MetaUpgrades.UPGRADE_IDS:
		var cap: int = MetaUpgrades.max_level(uid)
		for _step: int in cap:
			var cur_meta: Dictionary = SaveManager.load_meta(1)
			var cost: int = MetaUpgrades.next_cost(cur_meta, uid)
			var res: Dictionary = SaveManager.purchase_upgrade(1, uid)
			if int(res.error) != OK or int(res.cost) != cost:
				all_ok = false
			spent_total += int(res.cost)
		# Next buy at max level MUST fail cleanly without charging
		var at_max: Dictionary = SaveManager.purchase_upgrade(1, uid)
		if int(at_max.error) != ERR_ALREADY_EXISTS:
			all_ok = false
	var after_all: Dictionary = SaveManager.load_meta(1)
	_check(all_ok and spent_total == 715 and int(after_all.soul_crystals) == 85,
		"all 5 Soul Furnace upgrades buy atomically to max for exact 715 crystals and refuse post-max buys")

	# Insufficient crystals check on slot 2
	var poor: Dictionary = SaveManager.default_meta()
	poor["soul_crystals"] = 10
	SaveManager.save_meta(2, poor)
	var poor_res: Dictionary = SaveManager.purchase_upgrade(2, &"flask_limit")
	_check(int(poor_res.error) == ERR_CANT_ACQUIRE_RESOURCE
		and int(SaveManager.load_meta(2).soul_crystals) == 10,
		"Soul Furnace refuses purchase when crystals are insufficient without mutating balance")

	# Protected future slot refuses purchase cleanly
	var fpath: String = temp.path_join("slot_3_meta.json")
	var f := FileAccess.open(fpath, FileAccess.WRITE)
	f.store_string("{\"schema_version\":999}")
	f.close()
	var prot_res: Dictionary = SaveManager.purchase_upgrade(3, &"flask_limit")
	_check(int(prot_res.error) == ERR_FILE_UNRECOGNIZED,
		"Soul Furnace refuses purchase on future-protected slot")
	DirAccess.remove_absolute(fpath)

	# Anti-suicide death coin retention math:
	# starting_coins=90, dying immediately with 90 -> 0 retained crystals!
	# dying with 190 coins (100 earned) at 40% -> floor(100 * 0.40 / 10) = 4 crystals!
	_check(MetaUpgrades.retained_crystals_on_death(90, 90, 0.40) == 0
		and MetaUpgrades.retained_crystals_on_death(60, 90, 0.40) == 0
		and MetaUpgrades.retained_crystals_on_death(190, 90, 0.40) == 4
		and MetaUpgrades.retained_crystals_on_death(189, 90, 0.40) == 3,
		"anti-suicide death retention excludes starting_coins_granted and floors at 10 coins/crystal")

	# Max upgrades apply deterministically into a fresh v3 run:
	# 4 flasks, 90 starting coins, 2 shop rerolls, guaranteed +1 temper on main weapon (NEVER Umbrella!)
	var max_run := Run.new()
	max_run.start(7726, after_all, Gen.CURRENT, 0, Run.VERSION)
	_check(max_run.state.flask_limit == 4 and max_run.state.flasks_remaining == 4
		and max_run.state.coins == 90 and max_run.starting_coins_granted == 90
		and max_run.shop_rerolls_left == 2 and is_equal_approx(max_run.retained_fraction, 0.40),
		"max Soul Furnace upgrades apply flasks, starting coins, rerolls, and retention to new v3 run")
	_check(max_run.homa_tempered and max_run.state.weapon_ranks[0] == 1
		and max_run.state.weapon_ranks[1] == 0 and max_run.state.weapon_mods[1] == &"",
		"max Homa Temper gives +1 level to main weapon only and never tempers Umbrella")

	# Reloading the saved run MUST NOT re-roll Homa temper or double-grant starting coins!
	var snap: Dictionary = max_run.serialize()
	var reloaded := Run.new()
	_check(reloaded.restore(snap) and reloaded.state.weapon_ranks[0] == 1
		and reloaded.state.weapon_mods[0] == max_run.state.weapon_mods[0]
		and reloaded.state.coins == 90 and reloaded.starting_coins_granted == 90,
		"cold reload preserves Homa temper and starting_coins_granted without re-rolling")

	# Shop reroll determinism: same (seed, room, reroll) produces identical items, different reroll produces distinct stock,
	# and never mutates room map or proc_roll!
	var shop_id: String = _find(max_run, Gen.SHOP)
	var before_roll: int = max_run.state.proc_roll
	var before_map: Dictionary = max_run.map.serialize()
	var stock0_a: Array[StringName] = Gen.shop_stock_for(Weapons.BANE, 7726, shop_id, 0)
	var stock0_b: Array[StringName] = Gen.shop_stock_for(Weapons.BANE, 7726, shop_id, 0)
	var stock1_a: Array[StringName] = Gen.shop_stock_for(Weapons.BANE, 7726, shop_id, 1)
	var stock1_b: Array[StringName] = Gen.shop_stock_for(Weapons.BANE, 7726, shop_id, 1)
	_check(stock0_a == stock0_b and stock1_a == stock1_b and stock0_a.size() == 6 and stock1_a.size() == 6
		and stock0_a != stock1_a and max_run.state.proc_roll == before_roll
		and max_run.map.serialize() == before_map,
		"shop reroll stock is deterministic per (seed, room, reroll) without mutating map or proc_roll")


func _heat_settlement_and_slot_delete() -> void:
	# Exact Heat 0/1/2 multipliers
	_check(is_equal_approx(MetaUpgrades.heat_hp_scale(0), 1.00)
		and is_equal_approx(MetaUpgrades.heat_hp_scale(1), 1.25)
		and is_equal_approx(MetaUpgrades.heat_hp_scale(2), 1.50)
		and is_equal_approx(MetaUpgrades.heat_atk_scale(0), 1.00)
		and is_equal_approx(MetaUpgrades.heat_atk_scale(1), 1.25)
		and is_equal_approx(MetaUpgrades.heat_atk_scale(2), 1.50)
		and is_equal_approx(MetaUpgrades.heat_crystal_scale(0), 1.00)
		and is_equal_approx(MetaUpgrades.heat_crystal_scale(1), 1.40)
		and is_equal_approx(MetaUpgrades.heat_crystal_scale(2), 1.85),
		"Heat 0/1/2 HP, ATK, and crystal multipliers match exact spec")

	# Unified settlement bill single-application check (NO double-counting Heat bonus!)
	var bill_win: Dictionary = MetaUpgrades.settlement_bill(Run.VERSION, 24, 6, 10, true, true, 1, 0, 0, 0.0, 50)
	# subtotal = 24 + 6 + 10 + 18 (boss) = 58; Heat 1 = 1.40 -> heat_bonus = roundi(58 * 0.40) = 23; total = 81; after = 131!
	_check(int(bill_win.base) == 24 and int(bill_win.elite) == 6 and int(bill_win.vaults) == 10
		and int(bill_win.boss) == 18 and int(bill_win.subtotal) == 58
		and int(bill_win.heat_bonus) == 23 and int(bill_win.retained) == 0
		and int(bill_win.total) == 81 and int(bill_win.after) == 131,
		"Heat 1 Boss win settlement bill applies 1.40x once with exact breakdown")

	# Death settlement with earned coins vs starting coins (anti-suicide!)
	var bill_dead: Dictionary = MetaUpgrades.settlement_bill(Run.VERSION, 10, 0, 0, false, false, 1, 190, 90, 0.40, 20)
	# subtotal = 10; heat_bonus = roundi(10 * 0.40) = 4; retained = floor((190 - 90) * 0.40 / 10) = 4; total = 18; after = 38!
	_check(int(bill_dead.retained) == 4 and int(bill_dead.boss) == 0
		and int(bill_dead.subtotal) == 10 and int(bill_dead.heat_bonus) == 4
		and int(bill_dead.total) == 18 and int(bill_dead.after) == 38,
		"death settlement retains 40% of earned coins only and applies Heat multiplier once")

	# Step-by-step highest_heat unlock: clearing Heat 0 twice NEVER unlocks Heat 2!
	var fresh_m: Dictionary = SaveManager.default_meta()
	SaveManager.save_meta(2, fresh_m)
	var h0_a := Run.new()
	h0_a.start(7726, SaveManager.load_meta(2), Gen.CURRENT, 0, Run.VERSION)
	SaveManager.save_run(2, h0_a.serialize())
	h0_a.boss_defeated = true
	_check(SaveManager.settle(2, h0_a, true) == OK and int(SaveManager.load_meta(2).highest_heat) == 1,
		"first Heat 0 Boss clear unlocks Heat 1")
	var h0_b := Run.new()
	h0_b.start(7727, SaveManager.load_meta(2), Gen.CURRENT, 0, Run.VERSION)
	SaveManager.save_run(2, h0_b.serialize())
	h0_b.boss_defeated = true
	_check(SaveManager.settle(2, h0_b, true) == OK and int(SaveManager.load_meta(2).highest_heat) == 1,
		"repeating Heat 0 clear does NOT skip to Heat 2")
	var h1 := Run.new()
	h1.start(7728, SaveManager.load_meta(2), Gen.CURRENT, 1, Run.VERSION)
	SaveManager.save_run(2, h1.serialize())
	h1.boss_defeated = true
	_check(SaveManager.settle(2, h1, true) == OK and int(SaveManager.load_meta(2).highest_heat) == 2,
		"clearing Heat 1 Boss unlocks Heat 2")

	# Selective 3-slot deletion: deleting slot 2 removes ONLY slot 2 files, preserves slots 1 & 3 + settings.cfg!
	var s1_before: Dictionary = SaveManager.load_meta(1)
	var s3_meta: Dictionary = SaveManager.default_meta()
	s3_meta["soul_crystals"] = 333
	SaveManager.save_meta(3, s3_meta)
	var dummy_cfg: String = temp.path_join("settings.cfg")
	var cf := FileAccess.open(dummy_cfg, FileAccess.WRITE)
	cf.store_string("[audio]\nmaster_volume=0.8\n")
	cf.close()
	_check(SaveManager.delete_slot(2) == OK
		and not FileAccess.file_exists(temp.path_join("slot_2_meta.json"))
		and not FileAccess.file_exists(temp.path_join("slot_2_run.json"))
		and int(SaveManager.load_meta(1).soul_crystals) == int(s1_before.soul_crystals)
		and int(SaveManager.load_meta(3).soul_crystals) == 333
		and FileAccess.file_exists(dummy_cfg),
		"delete_slot removes only target slot files and preserves sibling slots and settings.cfg")
	DirAccess.remove_absolute(dummy_cfg)

	# Future-protected slot refuses delete_slot cleanly
	var fp: String = temp.path_join("slot_3_run.json")
	var ff := FileAccess.open(fp, FileAccess.WRITE)
	ff.store_string("{\"schema_version\":999}")
	ff.close()
	_check(SaveManager.delete_slot(3) == ERR_FILE_UNRECOGNIZED and FileAccess.file_exists(fp),
		"delete_slot refuses future-protected slot without deleting files")
	DirAccess.remove_absolute(fp)


func _achievement_catalog_and_backfill() -> void:
	_check(Achievements.visible_count() == 10 and Achievements.hidden_count() == 8
		and Achievements.ALL_IDS.size() == 18 and Achievements.all_entries().size() == 18,
		"AchievementCatalog defines strictly 10 visible + 8 hidden = 18 achievements")
	_check(Achievements.FIRST_PARRY == &"first_parry" and Achievements.has_id(&"first_parry"),
		"historical first_parry achievement key is preserved")
	var unique_ids: Dictionary[StringName, bool] = {}
	for id: StringName in Achievements.ALL_IDS:
		unique_ids[id] = true
	_check(unique_ids.size() == 18, "all 18 achievement IDs are unique")

	# Legacy backfill: provable stats backfill silently WITHOUT fabricating Boss kills, no-hit, or Heat 1!
	var legacy_m: Dictionary = SaveManager.default_meta()
	legacy_m["lifetime_stats"]["clears"] = 2
	legacy_m["lifetime_stats"]["kills"] = 120
	legacy_m["lifetime_stats"]["perfect_parries"] = 35
	legacy_m["discovered_lore"] = ["moon_ferry", "bamboo_guest", "sea_lights"]
	SaveManager.save_meta(2, legacy_m)
	AchievementService.clear_queue()
	var backfilled: Array[StringName] = AchievementService.check_cumulative(2, true, true)
	var after: Dictionary = SaveManager.load_meta(2)
	_check(backfilled.has(Achievements.FIRST_CLEAR) and backfilled.has(Achievements.KILLS_100)
		and backfilled.has(Achievements.PARRY_30) and backfilled.has(Achievements.HILICHURL_SICK)
		and AchievementService.pending_toasts().is_empty(),
		"legacy backfill silently unlocks provable achievements without spamming toast queue")
	_check(after.unlocked_outfits.has(String(Outfits.TRIAL_ID))
		and after.unlocked_outfits.has(String(Outfits.NETHER_ID))
		and after.unlocked_outfits.has(String(Outfits.SHRINE_ID)),
		"legacy backfill grants corresponding provable outfits (snow_plum, nether_wisp, plum_shrine)")
	_check(not Achievements.is_unlocked(after, Achievements.HEAT_1_CLEAR)
		and not Achievements.is_unlocked(after, Achievements.ZERO_DAMAGE_BUTTERFLY)
		and not after.unlocked_outfits.has(String(Outfits.ECLIPSE_ID)),
		"legacy backfill never fabricates Heat 1, zero-damage Boss, or crimson_eclipse Boss unlock")
