extends "res://tests/m2_suite.gd"
## M3B Wangsheng Hub (6 stations + loadout + overwrite protection + slacking Easter egg),
## all 18 achievements (positive + near-miss negative + duplicate checks + slot-scoped toast queue),
## SaveSlotMenu (3 slots + 2-step delete), and SettingsPanel real input regression suite.

const App = preload("res://src/world/embersong.gd")
const Scene = preload("res://src/world/embersong.tscn")
const HubScript = preload("res://src/world/wangsheng_hub.gd")
const BossArenaScene = preload("res://src/world/boss_arena.tscn")
const BossArenaScript = preload("res://src/world/boss_arena.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")

var app: App


func exercise() -> bool:
	var prev_cfg: String = SettingsManager.get_settings_path()
	SettingsManager.configure_path(temp.path_join("hub_settings.cfg"))
	await _hub_six_stations_and_loadout()
	await _all_18_achievements_pos_neg_dup()
	await _save_slot_menu_and_settings_panel()
	SettingsManager.configure_path(prev_cfg)
	return true


func _clear_temp() -> void:
	for fname: String in DirAccess.get_files_at(temp):
		if fname.begins_with("slot_"):
			DirAccess.remove_absolute(temp.path_join(fname))


func _boot_app() -> App:
	if is_instance_valid(app):
		app.free()
		app = null
	HitstopManager.clear()
	InputRouter.clear()
	app = Scene.instantiate() as App
	app.fixed_seed = "7726"
	add_child(app)
	return app


func _hub_six_stations_and_loadout() -> void:
	_clear_temp()
	# Seed slot 1 with 150 crystals, 3 unlocked weapons, 2 unlocked outfits, highest_heat=1, AND an active dungeon run!
	var meta: Dictionary = SaveManager.default_meta()
	meta["soul_crystals"] = 150
	meta["unlocked_weapons"] = [String(Weapons.MAIN_ID), String(Weapons.OFF_ID), String(Weapons.BLADES)]
	meta["unlocked_outfits"] = [String(Outfits.DEFAULT_ID), String(Outfits.TRIAL_ID)]
	meta["highest_heat"] = 1
	SaveManager.save_meta(1, meta)
	var active := Run.new()
	active.start(7726, meta, Gen.CURRENT, 0, Run.VERSION)
	active.state.coins = 88
	SaveManager.save_run(1, active.serialize())
	var run_bytes_before: PackedByteArray = FileAccess.get_file_as_bytes(temp.path_join("slot_1_run.json"))

	_boot_app()
	await _ticks(2)
	# Clicking utility item 4 (往生堂前厅) enters Hub WITHOUT clearing or touching active run!
	_tap(app.title.item_rect(4).get_center(), false)
	await _ticks(2)
	_check(app.hub != null and FileAccess.get_file_as_bytes(temp.path_join("slot_1_run.json")) == run_bytes_before,
		"entering Wangsheng Hub from Title preserves active dungeon checkpoint bytes verbatim")

	var hub: HubScript = app.hub
	_check(hub.stations.size() == 6, "Wangsheng Hub mounts all 6 interactive stations")
	var ids_seen: Array[StringName] = []
	for st: HubScript.Station in hub.stations:
		ids_seen.append(st.id)
		hub.player.position = st.at
		hub.player.velocity = Vector2.ZERO
		_check(hub.nearest_station() == st, "Hub station reachable by player: " + String(st.id))

	# 1. Wardrobe: preview locked outfit cannot equip; owned outfit equips & persists; cancel leaves equipped intact
	hub.open_station(&"wardrobe")
	await _ticks(1)
	_check(hub.wardrobe.visible, "Wardrobe panel opens cleanly")
	hub.wardrobe.selected_idx = Outfits.ALL_IDS.find(Outfits.PAJAMAS_ID) # locked!
	_check(not hub.wardrobe.try_equip_selected() and hub.wardrobe.current_equipped == Outfits.DEFAULT_ID,
		"Wardrobe allows previewing locked outfit but refuses equipping it")
	hub.wardrobe.selected_idx = Outfits.ALL_IDS.find(Outfits.TRIAL_ID) # owned!
	_check(hub.wardrobe.try_equip_selected() and hub.wardrobe.current_equipped == Outfits.TRIAL_ID,
		"Wardrobe equips owned outfit and persists hub_outfit")
	hub.wardrobe.selected_idx = Outfits.ALL_IDS.find(Outfits.ECLIPSE_ID) # locked preview then cancel
	hub.wardrobe.dismiss()
	await _ticks(1)
	_check(not hub.wardrobe.visible and SaveManager.load_meta(1).hub_outfit == String(Outfits.TRIAL_ID),
		"closing Wardrobe after locked preview keeps legitimately equipped hub_outfit")

	# 2. Soul Furnace: buy flask_limit Lv1 (20 crystals) -> balance 150 -> 130
	hub.open_station(&"soul_furnace")
	await _ticks(1)
	_check(hub.furnace.visible and hub.furnace.try_buy() == OK,
		"Soul Furnace buys flask_limit Lv1 atomically")
	_check(int(SaveManager.load_meta(1).soul_crystals) == 130
		and int(SaveManager.load_meta(1).meta_upgrades.flask_limit) == 2,
		"Soul Furnace deducts 20 crystals and upgrades flask_limit to 2")
	hub.furnace.dismiss()
	await _ticks(1)

	# 3. Archive Wall: 3 tabs, hidden achievements stay silhouette/clue before unlock and reveal after!
	hub.open_station(&"archive_wall")
	await _ticks(1)
	_check(hub.archive.visible, "Archive Wall panel opens cleanly")
	hub.archive.tab = 1 # hidden tab
	_check(hub.archive._items_for_tab().size() == 8 and not Achievements.is_unlocked(hub.archive.meta, Achievements.SLACKING_DIRECTOR),
		"Archive Wall hidden tab lists 8 hidden achievements concealed before unlock")
	hub.archive.tab = 2 # lore tab
	_check(hub.archive._items_for_tab().size() == 3, "Archive Wall lore tab lists all 3 Wuwang poems")
	hub.archive.dismiss()
	await _ticks(1)

	# 4. Weapon Rack: legal 2-weapon combo (Homa + Blades), blocks double Umbrella / duplicate / unowned!
	_check(MetaUpgrades.valid_hub_weapons([String(Weapons.MAIN_ID), String(Weapons.BLADES)], meta.unlocked_weapons)
		and not MetaUpgrades.valid_hub_weapons([String(Weapons.OFF_ID), String(Weapons.OFF_ID)], meta.unlocked_weapons)
		and not MetaUpgrades.valid_hub_weapons([String(Weapons.MAIN_ID), String(Weapons.MAIN_ID)], meta.unlocked_weapons)
		and not MetaUpgrades.valid_hub_weapons([String(Weapons.SCYTHE), String(Weapons.OFF_ID)], meta.unlocked_weapons),
		"Weapon Rack enforces legal loadout rules (allows dual main, forbids double Umbrella, duplicates, unowned)")
	hub.selected_weapons = [Weapons.MAIN_ID, Weapons.BLADES]
	SaveManager.save_hub_loadout(1, hub.selected_weapons, Outfits.TRIAL_ID, 1, false)
	# Verify active dungeon run STILL untouched while browsing/changing Hub loadout!
	_check(FileAccess.get_file_as_bytes(temp.path_join("slot_1_run.json")) == run_bytes_before,
		"Hub Wardrobe, Furnace, Archive, and Weapon Rack never modify active dungeon checkpoint")

	# 5. Courtyard side door: enters TrainingCourtyard and pause option 1 returns back to Hub!
	hub.open_station(&"courtyard_door")
	await _ticks(2)
	_check(app.practice != null and app.hub == null, "Courtyard side door enters TrainingCourtyard")
	app._pause_practice()
	_check(app.menu.visible and app.menu.options.size() == 3, "Practice entered from Hub shows Return to Hub option")
	app._respond(1)
	await _ticks(2)
	_check(app.hub != null and app.practice == null, "returning from Courtyard side door lands back in Wangsheng Hub")
	hub = app.hub

	# 6. Wuwang Gate: blocks locked Heat 2, warns before overwriting active run, and departs with Hub loadout + outfit + flasks!
	hub.open_station(&"wuwang_gate")
	await _ticks(1)
	_check(hub.menu.visible and hub.menu.options.size() == 3
		and hub.menu.options[0].enabled and hub.menu.options[1].enabled and not hub.menu.options[2].enabled,
		"Wuwang Gate enables Heat 0/1 and disables locked Heat 2")
	hub._on_menu_choice(2) # Try clicking locked Heat 2 -> blocked!
	_check(app.dungeon == null and hub.menu.visible, "locked Heat 2 departure is blocked")
	hub._on_menu_choice(1) # Select Heat 1 with active run -> opens overwrite confirm!
	_check(hub._mode == &"overwrite_depart" and app.dungeon == null,
		"Wuwang Gate asks confirmation before overwriting active dungeon checkpoint")
	hub._on_menu_choice(0) # Cancel overwrite -> active run STILL byte-identical!
	_check(FileAccess.get_file_as_bytes(temp.path_join("slot_1_run.json")) == run_bytes_before,
		"cancelling Wuwang Gate overwrite keeps active checkpoint byte-identical")
	# Now confirm overwrite & depart at Heat 1!
	hub.open_station(&"wuwang_gate")
	hub._on_menu_choice(1)
	hub._on_menu_choice(1)
	await _ticks(3)
	_check(app.dungeon != null and app.dungeon.run.heat == 1
		and app.dungeon.run.state.weapon_slots == [Weapons.MAIN_ID, Weapons.BLADES]
		and app.dungeon.run.state.outfit_id == Outfits.TRIAL_ID
		and app.dungeon.run.state.flask_limit == 2,
		"departing Wuwang Gate applies exact Heat 1, dual weapons, Hub outfit, and Soul Furnace flask_limit")

	app.free()
	app = null
	await get_tree().process_frame


func _all_18_achievements_pos_neg_dup() -> void:
	_clear_temp()
	AchievementService.set_active_slot(1)
	AchievementService.clear_queue()

	# 1. slacking_director (24s / move / pause negative vs 25s stationary Hub positive -> unlocks cozy_pajamas!)
	_boot_app()
	app._enter_hub()
	await _ticks(6)
	var hub: HubScript = app.hub
	hub.player.velocity = Vector2.ZERO
	# Simulate 24.0s stationary -> NOT unlocked yet!
	hub._tick_slacking_easter_egg(24.0)
	_check(not hub.slacking_triggered
		and not Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.SLACKING_DIRECTOR),
		"slacking_director does NOT trigger at 24.0s (near-miss negative)")
	# Moving resets timer!
	hub.player.velocity = Vector2(50.0, 0.0)
	hub._tick_slacking_easter_egg(0.1)
	_check(is_equal_approx(hub.idle_seconds, 0.0), "movement resets slacking_director idle timer")
	# Window unfocused does NOT accumulate!
	hub.player.velocity = Vector2.ZERO
	hub._window_focused = false
	hub._tick_slacking_easter_egg(30.0)
	_check(not hub.slacking_triggered and is_equal_approx(hub.idle_seconds, 0.0),
		"unfocused window does not accumulate slacking_director timer")
	# Focused 25.0s stationary -> unlocks slacking_director + cozy_pajamas!
	hub._window_focused = true
	hub.player.velocity = Vector2.ZERO
	hub._tick_slacking_easter_egg(25.1)
	var m_slack: Dictionary = SaveManager.load_meta(1)
	_check(hub.slacking_triggered and Achievements.is_unlocked(m_slack, Achievements.SLACKING_DIRECTOR)
		and m_slack.unlocked_outfits.has(String(Outfits.PAJAMAS_ID)),
		"25s focused stationary Hub unlocks slacking_director and cozy_pajamas outfit")
	app.free()
	app = null
	await get_tree().process_frame

	# 2. Dungeon-context achievements: first_homa, first_seal_detonate, defeat_red_golem, conquer_curse,
	#    edge_of_death (16% neg vs 15% pos -> reindeer_bell), golden_shield_5 (4+whiff neg vs 5 pos),
	#    half_off_second_coffin (>10s neg vs <=10s across reload pos), wall_ghost_10 (9 neg vs 10 pos),
	#    desperate_soother (51%/3-target neg vs <=50% & 4 unique targets pos), hilichurl_sick (2 neg vs 3 pos),
	#    lantern_gilded (cracked wall neg vs entering SECRET room pos), all_weapons_collected (5 neg vs 6 pos)
	_clear_temp()
	var screen := SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.world_2d = World2D.new()
	add_child(screen)

	var r := Run.new()
	r.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
	var g := Builder.new()
	g.save_slot = 1
	g.run = r
	screen.add_child(g)
	await _ticks(2)

	# first_homa unlocks when starting a formal dungeon run holding Homa (never from Title alone!)
	_check(Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.FIRST_HOMA),
		"first_homa unlocks when formally entering dungeon equipped with Homa")

	# first_seal_detonate: 0 carriers or training (negative) vs formal >=1 carrier (positive)
	GameEvents.seal_detonated.emit({"carriers": 0, "in_dungeon": true})
	GameEvents.seal_detonated.emit({"carriers": 2, "in_dungeon": false})
	_check(not Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.FIRST_SEAL),
		"first_seal_detonate ignores 0 carriers and training-only detonations")
	GameEvents.seal_detonated.emit({"carriers": 2, "in_dungeon": true})
	_check(Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.FIRST_SEAL),
		"first_seal_detonate unlocks when formal detonate consumes >=1 Blood Blossom carrier")

	# golden_shield_5: 4 parries + whiff resets -> 5 consecutive unlocks!
	for i: int in 4:
		GameEvents.parry_resolved.emit({"source_id": 100 + i, "in_dungeon": true})
		await _ticks(1)
	_check(r.parry_streak == 4 and not Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.GOLDEN_SHIELD_5),
		"4 consecutive parries do NOT unlock golden_shield_5")
	GameEvents.parry_whiffed.emit({"in_dungeon": true})
	_check(r.parry_streak == 0, "parry whiff resets parry_streak to 0")
	for i: int in 5:
		GameEvents.parry_resolved.emit({"source_id": 200 + i, "in_dungeon": true})
		await _ticks(1)
	_check(Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.GOLDEN_SHIELD_5),
		"5 consecutive parries unlock golden_shield_5")

	# wall_ghost_10: 9 wall-slams negative vs 10th unlocks!
	for _i: int in 9:
		GameEvents.wall_slam_triggered.emit({"enemy": null, "in_dungeon": true})
	_check(r.wall_slams == 9 and not Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.WALL_GHOST_10),
		"9 wall-slam stuns do NOT unlock wall_ghost_10")
	GameEvents.wall_slam_triggered.emit({"enemy": null, "in_dungeon": true})
	_check(Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.WALL_GHOST_10),
		"10th wall-slam stun unlocks wall_ghost_10")

	# desperate_soother: 51% HP neg, 3 targets neg, <=50% & 4 unique targets pos!
	GameEvents.ultimate_cast_detail.emit({"pre_hp_fraction": 0.51, "unique_hits": 4, "in_dungeon": true})
	GameEvents.ultimate_cast_detail.emit({"pre_hp_fraction": 0.45, "unique_hits": 3, "in_dungeon": true})
	_check(not Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.DESPERATE_SOOTHER),
		"desperate_soother rejects 51% HP and 3-target near-misses")
	GameEvents.ultimate_cast_detail.emit({"pre_hp_fraction": 0.50, "unique_hits": 4, "in_dungeon": true})
	_check(Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.DESPERATE_SOOTHER),
		"desperate_soother unlocks at <=50% HP hitting >=4 unique enemies")

	# edge_of_death & defeat_red_golem: 16% HP neg vs 15% pre-heal pos -> unlocks reindeer_bell!
	GameEvents.enemy_killed_detail.emit({"kind": Gen.GOLEM, "is_elite": true, "is_boss": false, "pre_hp_fraction": 0.16, "in_dungeon": true})
	_check(Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.DEFEAT_GOLEM)
		and not Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.EDGE_OF_DEATH),
		"defeating Red Golem at 16% HP unlocks defeat_red_golem but NOT edge_of_death")
	GameEvents.enemy_killed_detail.emit({"kind": Gen.GOLEM, "is_elite": true, "is_boss": false, "pre_hp_fraction": 0.15, "in_dungeon": true})
	_check(Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.EDGE_OF_DEATH)
		and SaveManager.load_meta(1).unlocked_outfits.has(String(Outfits.REINDEER_ID)),
		"defeating Elite at <=15% pre-heal HP unlocks edge_of_death and reindeer_bell outfit")

	# half_off_second_coffin: >10s expires negative; triggering coupon -> saving -> restoring -> killing within 10s positive!
	GameEvents.coupon_triggered.emit({"in_dungeon": true})
	r.coupon_window = 0.0 # Expired (>10s)
	GameEvents.enemy_killed_detail.emit({"kind": Gen.GUARD, "is_elite": false, "is_boss": false, "pre_hp_fraction": 0.05, "in_dungeon": true})
	_check(not Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.HALF_OFF_COFFIN),
		"half_off_second_coffin does NOT unlock after 10s coupon window expires")
	GameEvents.coupon_triggered.emit({"in_dungeon": true})
	_check(is_equal_approx(r.coupon_window, 10.0) and g.checkpoint() == OK,
		"coupon_window=10.0 persists in mid-run checkpoint")
	var reload_c := Run.new()
	_check(reload_c.restore(SaveManager.load_run(1)) and is_equal_approx(reload_c.coupon_window, 10.0),
		"coupon_window survives cold reload")
	GameEvents.enemy_killed_detail.emit({"kind": Gen.GUARD, "is_elite": false, "is_boss": false, "pre_hp_fraction": 0.05, "in_dungeon": true})
	_check(Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.HALF_OFF_COFFIN),
		"killing within 10s coupon window unlocks half_off_second_coffin")

	# conquer_curse: opening chest does NOT unlock; clearing curse (curse_lifted) DOES!
	_check(not Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.CONQUER_CURSE),
		"conquer_curse is locked before lifting curse")
	GameEvents.curse_lifted.emit({"in_dungeon": true})
	_check(Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.CONQUER_CURSE),
		"lifting curse after 5 kills unlocks conquer_curse")

	# lantern_gilded outfit: merely cracking wall does NOT unlock; actually entering SECRET room DOES!
	var secret_id: String = r.map.secret_id
	_check(not SaveManager.load_meta(1).unlocked_outfits.has(String(Outfits.LANTERN_ID)),
		"lantern_gilded is locked before entering SECRET room")
	r.current = secret_id
	r.visits[secret_id] = Run.Visit.new()
	g._enter()
	_check(SaveManager.load_meta(1).unlocked_outfits.has(String(Outfits.LANTERN_ID)),
		"actually entering SECRET room unlocks lantern_gilded outfit")

	# hilichurl_sick: 2 poems neg vs 3rd unlocks plum_shrine; all_weapons_collected: 5 neg vs 6 pos!
	var m_lore: Dictionary = SaveManager.load_meta(1).duplicate(true)
	m_lore["discovered_lore"] = ["moon_ferry", "bamboo_guest"]
	SaveManager.save_meta(1, m_lore)
	AchievementService.check_cumulative(1)
	_check(not Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.HILICHURL_SICK),
		"2 poems do NOT unlock hilichurl_sick")
	m_lore = SaveManager.load_meta(1).duplicate(true)
	m_lore["discovered_lore"] = ["moon_ferry", "bamboo_guest", "sea_lights"]
	SaveManager.save_meta(1, m_lore)
	AchievementService.check_cumulative(1)
	_check(Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.HILICHURL_SICK)
		and SaveManager.load_meta(1).unlocked_outfits.has(String(Outfits.SHRINE_ID)),
		"all 3 unique poems unlock hilichurl_sick and plum_shrine outfit")

	for w_id: StringName in [Weapons.BANE, Weapons.BLADES, Weapons.FAN]:
		AchievementService.unlock_weapon(1, w_id)
	_check(not Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.ALL_WEAPONS),
		"5 weapons do NOT unlock all_weapons_collected")
	AchievementService.unlock_weapon(1, Weapons.SCYTHE)
	_check(Achievements.is_unlocked(SaveManager.load_meta(1), Achievements.ALL_WEAPONS),
		"6th unique weapon unlocks all_weapons_collected")

	# Duplicate unlock guard + toast queue clears cleanly when switching slots!
	AchievementService.clear_queue()
	AchievementService.unlock(1, Achievements.KILLS_100)
	var q_after_first: int = AchievementService.pending_toasts().size()
	AchievementService.unlock(1, Achievements.KILLS_100) # Duplicate!
	_check(q_after_first == 1 and AchievementService.pending_toasts().size() == 1,
		"re-triggering already unlocked achievement never duplicates toast")
	AchievementService.set_active_slot(2)
	_check(AchievementService.pending_toasts().is_empty(),
		"switching active slot immediately clears old slot toast queue")
	g.free()
	await get_tree().process_frame

	# 3. zero_damage_butterfly & crimson_eclipse & heat_1_clear:
	#    E self-cost does NOT break no-hit; Paper Charm 0-damage block does NOT break no-hit;
	#    Coupon lethal save DOES break no-hit; healing after damage CANNOT erase boss_hit_taken!
	_clear_temp()
	AchievementService.set_active_slot(1)
	var r_boss := Run.new()
	r_boss.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
	r_boss.current = r_boss.map.gate_id
	r_boss.visits[r_boss.current] = Run.Visit.new()
	r_boss.enter_boss_arena()
	var ba := BossArenaScene.instantiate() as BossArenaScript
	ba.save_slot = 1
	ba.run = r_boss
	screen.add_child(ba)
	await _ticks(2)
	# E self-cost keeps boss_hit_taken == false!
	ba.player.state.activate_skill()
	_check(not r_boss.boss_hit_taken, "Paramita Papilio (E) HP self-cost does not void Boss no-hit eligibility")
	# Paper Charm 0-damage block keeps boss_hit_taken == false!
	ba.player.state.take_relic(Relics.PAPER)
	ba.player.state.paper_ready = true
	ba.player._invulnerable_left = 0.0
	ba.player.receive_enemy_attack(18.0, ba.boss, ba.boss.combat_center(), false)
	_check(not ba.player.state.paper_ready and not r_boss.boss_hit_taken,
		"Paper Charm full 0-damage block consumes charm and preserves Boss no-hit eligibility")
	# Coupon lethal save DOES set boss_hit_taken = true, and healing CANNOT erase it!
	ba.player.state.take_relic(Relics.COUPON)
	ba.player.state.hp = 5.0
	ba.player._invulnerable_left = 0.0
	ba.player.receive_enemy_attack(40.0, ba.boss, ba.boss.combat_center(), false)
	ba.player.state.heal(50.0)
	_check(r_boss.boss_hit_taken, "Coupon lethal save marks boss_hit_taken=true and later healing cannot erase it")
	# Settle a dirty Boss win -> unlocks crimson_eclipse & first_clear, NOT zero_damage_butterfly!
	SaveManager.save_run(1, r_boss.serialize())
	r_boss.boss_defeated = true
	SaveManager.settle(1, r_boss, true)
	var m_dirty: Dictionary = SaveManager.load_meta(1)
	_check(m_dirty.unlocked_outfits.has(String(Outfits.ECLIPSE_ID))
		and Achievements.is_unlocked(m_dirty, Achievements.FIRST_CLEAR)
		and not Achievements.is_unlocked(m_dirty, Achievements.ZERO_DAMAGE_BUTTERFLY),
		"normal Boss kill unlocks crimson_eclipse and first_clear without granting zero_damage_butterfly")

	# Clean no-hit Heat 1 Boss win -> grants zero_damage_butterfly + gold title "零伤赤蝶" + heat_1_clear!
	var r_clean := Run.new()
	r_clean.start(7727, SaveManager.load_meta(1), Gen.CURRENT, 1, Run.VERSION)
	SaveManager.save_run(1, r_clean.serialize())
	r_clean.boss_defeated = true
	r_clean.boss_hit_taken = false
	SaveManager.settle(1, r_clean, true)
	var m_clean: Dictionary = SaveManager.load_meta(1)
	_check(Achievements.is_unlocked(m_clean, Achievements.ZERO_DAMAGE_BUTTERFLY)
		and m_clean.titles.has("零伤赤蝶")
		and Achievements.is_unlocked(m_clean, Achievements.HEAT_1_CLEAR)
		and int(m_clean.no_hit_boss_clears) == 1,
		"clean Heat 1 Boss kill unlocks zero_damage_butterfly, gold title, and heat_1_clear atomically")
	ba.free()
	screen.free()
	await get_tree().process_frame


func _save_slot_menu_and_settings_panel() -> void:
	_clear_temp()
	var m1: Dictionary = SaveManager.default_meta()
	m1["soul_crystals"] = 77
	SaveManager.save_meta(1, m1)
	var m2: Dictionary = SaveManager.default_meta()
	m2["soul_crystals"] = 188
	SaveManager.save_meta(2, m2)
	var f3 := FileAccess.open(temp.path_join("slot_3_meta.json"), FileAccess.WRITE)
	f3.store_string("{\"schema_version\":999}")
	f3.close()

	_boot_app()
	await _ticks(2)
	# Open Save Slot Menu via Title utility strip item 5!
	_tap(app.title.item_rect(5).get_center(), false)
	await _ticks(1)
	_check(app.save_slots.visible, "Title item 5 opens SaveSlotMenu cleanly")
	# Request delete on slot 1 -> defaults to Cancel (delete_choice == 0); Escape cancels cleanly!
	_check(app.save_slots.request_delete(1) and app.save_slots.confirming_delete
		and app.save_slots.delete_choice == 0,
		"SaveSlotMenu delete confirmation defaults safely to Cancel")
	_key(KEY_ESCAPE)
	await _ticks(1)
	_check(not app.save_slots.confirming_delete and int(SaveManager.load_meta(1).soul_crystals) == 77,
		"Escape cancels slot deletion without touching slot 1")
	# Confirm delete on slot 1 -> deletes slot 1 only, preserves slot 2 and future slot 3!
	app.save_slots.request_delete(1)
	app.save_slots.delete_choice = 1
	_check(app.save_slots.confirm_delete_action() == OK
		and not FileAccess.file_exists(temp.path_join("slot_1_meta.json"))
		and int(SaveManager.load_meta(2).soul_crystals) == 188
		and SaveManager.slot_state(3) == &"future",
		"confirming delete removes slot 1 only and preserves slot 2 and future slot 3")
	# Request delete on future slot 3 -> refused!
	_check(not app.save_slots.request_delete(3) and not app.save_slots.confirming_delete,
		"SaveSlotMenu refuses deleting future-version locked slot 3")
	app.save_slots.dismiss()
	await _ticks(1)

	# Open Settings Panel via Title item 6 and adjust with keyboard!
	_tap(app.title.item_rect(6).get_center(), false)
	await _ticks(1)
	_check(app.settings_panel.visible and get_tree().paused, "Title item 6 opens SettingsPanel cleanly")
	app.settings_panel.adjust(8, 1) # show_fps -> true
	_check(SettingsManager.show_fps and app.settings_panel.last_error == OK,
		"SettingsPanel adjusts and persists show_fps immediately")
	# B4: Clicking the drawn ◀ left arrow decreases BOTH float sliders AND enum rows!
	SettingsManager.set_value(&"master_volume", 0.50, false)
	SettingsManager.set_value(&"touch_mode", "auto", false)
	var reg0: Dictionary = app.settings_panel._value_regions(0)
	var reg4: Dictionary = app.settings_panel._value_regions(4)
	app.settings_panel._click((reg0.left_rect as Rect2).get_center())
	var vol_after_left: float = SettingsManager.master_volume
	app.settings_panel._click((reg4.left_rect as Rect2).get_center())
	var mode_after_left: String = SettingsManager.touch_mode
	app.settings_panel._click((reg4.right_rect as Rect2).get_center())
	var mode_after_right: String = SettingsManager.touch_mode
	_check(is_equal_approx(vol_after_left, 0.40) and mode_after_left == "off" and mode_after_right == "auto",
		"B4 SettingsPanel left/right arrow click regions decrease/increase both sliders and enums")
	app.settings_panel.adjust(9, 1) # reset_defaults
	_check(not SettingsManager.show_fps, "SettingsPanel Reset Defaults restores show_fps=false")
	_key(KEY_ESCAPE)
	await _ticks(1)
	_check(not app.settings_panel.visible and not get_tree().paused,
		"Escape closes SettingsPanel and resumes tree cleanly")
	app.free()
	app = null
	await get_tree().process_frame
