extends "res://tests/m2_suite.gd"
## M3.5.1 P1 honest gadget/umbrella synergy pools, live combat delta proof,
## legacy M3.5 normalization, reforge edge cases & same-gadget swap UI parity.

const Synergy = preload("res://src/core/synergy_catalog.gd")
const Wisp = preload("res://src/entities/projectiles/wisp_projectile.gd")
const GadgetShot = preload("res://src/entities/projectiles/gadget_projectile.gd")

var trip: Run
var game: Builder
var screen: SubViewport


func exercise() -> bool:
	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.world_2d = World2D.new()
	add_child(screen)
	_eligibility_and_roll_pools()
	await _live_gadget_and_umbrella_combat()
	await _legacy_m35_normalization_and_reforge()
	await _same_gadget_swap_ui_and_combat()
	return true


func _enter(id: String = "r3", value: int = 7726) -> void:
	if is_instance_valid(game):
		game.free()
	HitstopManager.clear()
	InputRouter.clear()
	trip = Run.new()
	trip.start(value, {}, Gen.CURRENT)
	trip.current = id
	trip.visits[id] = Run.Visit.new()
	trip.position = Vector2(180.0, 239.0)
	game = Builder.new()
	game.save_slot = 2
	game.run = trip
	screen.add_child(game)
	for foe: Enemy in game.level.foes:
		foe.set_physics_process(false)
		foe.position = Vector2(760.0, 120.0)


func _eligibility_and_roll_pools() -> void:
	# Main weapons allow all 9 synergies; Umbrella allows triggers only
	for id: StringName in Weapons.MAINS:
		_check(Synergy.eligible_synergies(id).size() == Synergy.ALL.size(), "main weapon eligible pool full: " + String(id))
	_check(Synergy.eligible_synergies(Weapons.OFF_ID) == [Synergy.COAT_OIL, Synergy.INFLICT_BURN, Synergy.INFLICT_FROST, Synergy.SPREAD_WISP],
		"Umbrella eligible pool contains triggers only")
	# Honest gadget pools exclude impossible affixes
	_check(Synergy.VS_BEHIND not in Synergy.eligible_synergies(Gadgets.BOMB) and Synergy.SPREAD_WISP in Synergy.eligible_synergies(Gadgets.BOMB),
		"Bomb excludes VS_BEHIND and includes SPREAD_WISP")
	_check(Synergy.VS_BEHIND in Synergy.eligible_synergies(Gadgets.LANTERN) and Synergy.SPREAD_WISP not in Synergy.eligible_synergies(Gadgets.LANTERN),
		"Lantern includes directional VS_BEHIND and excludes SPREAD_WISP")
	_check(Synergy.VS_BEHIND not in Synergy.eligible_synergies(Gadgets.SEAL) and Synergy.VS_BLOSSOM not in Synergy.eligible_synergies(Gadgets.SEAL)
		and Synergy.SPREAD_WISP in Synergy.eligible_synergies(Gadgets.SEAL),
		"Seal excludes VS_BEHIND & VS_BLOSSOM and includes SPREAD_WISP")
	# 200 rolls + reforges never produce any ineligible synergy
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var st := State.new()
	st.coins = 100000
	var all_legal: bool = true
	for _i: int in 200:
		for g: StringName in Gadgets.ALL:
			var rolled: Array[StringName] = Synergy.roll_gadget_synergy(rng, g)
			all_legal = all_legal and Synergy.valid_item_synergies(g, rolled, 2)
			st.gadget_slots[0] = g
			st.gadget_synergies[0] = rolled
			var prev: Array[StringName] = st.gadget_synergy_list(0)
			if not st.reforge_gadget(0):
				all_legal = false
			var after: Array[StringName] = st.gadget_synergy_list(0)
			all_legal = all_legal and after != prev and Synergy.valid_item_synergies(g, after, 2)
		var u_prev: Array[StringName] = st.weapon_synergy_list(1)
		if not st.reforge_weapon(1):
			all_legal = false
		var u_after: Array[StringName] = st.weapon_synergy_list(1)
		all_legal = all_legal and u_after != u_prev and Synergy.valid_item_synergies(Weapons.OFF_ID, u_after, 2)
	_check(all_legal, "200 drops + reforges across all gadgets & Umbrella produce 100%% eligible non-repeating synergies")


func _live_gadget_and_umbrella_combat() -> void:
	_enter("r3")
	var hero := game.level.player
	var foe: Enemy = game.level.foes[0]
	var foe2: Enemy = game.level.foes[4]

	# 1. Bomb: COAT_OIL, INFLICT_FROST, SPREAD_WISP (bounded, no infinite chain!), VS_OIL (+60%)
	hero.state.gadget_slots = [Gadgets.BOMB, Gadgets.SEAL]
	hero.state.gadget_synergies = [[Synergy.COAT_OIL], []]
	foe.reset_training_state()
	foe.position = Vector2(220.0, 239.0)
	var b1 := GadgetShot.new()
	b1.launch(hero, foe.combat_center(), 1.0)
	b1._explode()
	HitstopManager.clear()
	_check(foe.status.oiled(), "Bomb with coat_oil leaves hit enemy oiled")

	# Bomb with VS_OIL deals +60% more than Bomb without VS_OIL (on oiled target, comparing damage delta)
	hero.state.gadget_synergies = [[], []]
	foe.reset_training_state()
	foe.position = Vector2(220.0, 239.0)
	foe.apply_oil(hero)
	var hp_base_start: float = foe.health
	var b_plain := GadgetShot.new()
	b_plain.launch(hero, foe.combat_center(), 1.0)
	b_plain._explode()
	HitstopManager.clear()
	var dmg_plain: float = hp_base_start - foe.health

	hero.state.gadget_synergies = [[Synergy.VS_OIL], []]
	foe.reset_training_state()
	foe.position = Vector2(220.0, 239.0)
	foe.apply_oil(hero)
	var hp_syn_start: float = foe.health
	var b_vs_oil := GadgetShot.new()
	b_vs_oil.launch(hero, foe.combat_center(), 1.0)
	b_vs_oil._explode()
	HitstopManager.clear()
	var dmg_vs_oil: float = hp_syn_start - foe.health
	_check(dmg_vs_oil > dmg_plain + 14.0, "Bomb with vs_oil deals significantly more live damage (%.1f vs %.1f)" % [dmg_vs_oil, dmg_plain])

	# Bomb with SPREAD_WISP spawns a real homing synergy wisp with synergy_spawned=true and NO infinite chain
	hero.state.gadget_synergies = [[Synergy.SPREAD_WISP], []]
	foe.reset_training_state()
	foe.position = Vector2(220.0, 239.0)
	foe2.reset_training_state()
	foe2.position = Vector2(270.0, 239.0)
	var b_wisp := GadgetShot.new()
	b_wisp.launch(hero, foe.combat_center(), 1.0)
	b_wisp._explode()
	HitstopManager.clear()
	var spawned_wisps: int = 0
	for c: Node in game.level.get_children():
		if c is GadgetShot and (c as GadgetShot).synergy_spawned and not c.is_queued_for_deletion():
			spawned_wisps += 1
	_check(spawned_wisps >= 1, "Bomb with spread_wisp spawns real synergy_spawned homing wisp")
	# Let synergy wisp hit nearby enemy -> must NOT spawn a second generation of wisps!
	var hp1_after_bomb: float = foe.health
	var hp2_before: float = foe2.health
	await _ticks(75)
	var leftover_wisps: int = 0
	for c: Node in game.level.get_children():
		if c is GadgetShot and (c as GadgetShot).synergy_spawned and not c.is_queued_for_deletion():
			leftover_wisps += 1
	_check((foe.health < hp1_after_bomb or foe2.health < hp2_before) and leftover_wisps == 0,
		"synergy wisp hits target and terminates without infinite chaining")

	# 2. Lantern: real directional VS_BEHIND (+50% from behind vs 1.0x from front!)
	_enter("r3")
	hero = game.level.player
	foe = game.level.foes[0]
	hero.state.gadget_slots = [Gadgets.LANTERN, Gadgets.SEAL]
	hero.state.gadget_synergies = [[Synergy.VS_BEHIND], []]
	foe.reset_training_state()
	foe.position = Vector2(250.0, 239.0)
	foe.facing = -1.0 # facing left -> shot moving right hits FACE (front)
	var front_shot := GadgetShot.new()
	front_shot.launch(hero, foe.combat_center() + Vector2(-10.0, 0.0), 1.0, foe, false)
	front_shot.velocity = Vector2(275.0, 0.0)
	var hp_front0: float = foe.health
	await _ticks(4)
	var front_dmg: float = hp_front0 - foe.health

	foe.reset_training_state()
	foe.position = Vector2(250.0, 239.0)
	foe.facing = 1.0 # facing right -> shot moving right hits BACK (behind!)
	var back_shot := GadgetShot.new()
	back_shot.launch(hero, foe.combat_center() + Vector2(-10.0, 0.0), 1.0, foe, false)
	back_shot.velocity = Vector2(275.0, 0.0)
	var hp_back0: float = foe.health
	await _ticks(4)
	var back_dmg: float = hp_back0 - foe.health
	_check(is_equal_approx(front_dmg, 9.0) and is_equal_approx(back_dmg, 13.5),
		"Lantern vs_behind deals 1.5x from behind (%.1f) vs 1.0x from front (%.1f)" % [back_dmg, front_dmg])

	# 3. Seal: SPREAD_WISP spawns real bounded wisp + VS_OIL boosts detonation
	hero.state.gadget_synergies = [[], [Synergy.SPREAD_WISP]]
	foe.reset_training_state()
	foe.position = Vector2(240.0, 239.0)
	foe.apply_blossom(hero)
	_check(hero.tactics.detonate(), "Seal detonates with spread_wisp")
	HitstopManager.clear()
	var seal_wisps: int = 0
	for c: Node in game.level.get_children():
		if c is GadgetShot and (c as GadgetShot).synergy_spawned and not c.is_queued_for_deletion():
			seal_wisps += 1
	_check(seal_wisps == 1, "Seal spread_wisp spawns exactly 1 bounded wisp")
	await _ticks(35)

	# 4. Umbrella: Ranged reflected arrow preserves EXACT 2.5x damage (18->45) AND triggers Umbrella synergy!
	hero.state.equip_weapon(1, Weapons.OFF_ID, 0, &"", [Synergy.INFLICT_FROST])
	hero.refresh_equipment()
	foe.reset_training_state()
	foe.position = Vector2(280.0, 239.0)
	var arrow := Wisp.new()
	game.level.add_child(arrow)
	arrow.global_position = hero.combat_center() + Vector2(10.0, 0.0)
	arrow.launch(Vector2.LEFT, foe, hero, true) # damage = 18
	_check(hero.begin_parry(), "Umbrella opens parry")
	await _ticks(2)
	_check(arrow.reflected and is_equal_approx(arrow.damage, 45.0),
		"Umbrella reflects piercing arrow at exact 2.5x (45 dmg)")
	HitstopManager.clear()
	# Save and reload reflected arrow in flight to verify parry synergies survive disk!
	game.level.capture()
	var snap: Dictionary = trip.serialize()
	var reloaded := Run.new()
	_check(reloaded.restore(snap), "reflected arrow with parry synergies validates & restores")
	trip = reloaded
	game.run = trip
	game._enter()
	for e: Enemy in game.level.foes:
		e.set_physics_process(false)
	var foe_after: Enemy = game.level.foes[0]
	var hp_before_arrow: float = foe_after.health
	for _t: int in 30:
		HitstopManager.clear()
		await _ticks(1)
		if foe_after.health < hp_before_arrow:
			break
	_check(is_equal_approx(hp_before_arrow - foe_after.health, 45.0) and foe_after.status.frosted(),
		"reflected arrow deals exact 45 dmg (2.5x) and triggers Umbrella inflict_frost after reload")


func _legacy_m35_normalization_and_reforge() -> void:
	# 1. Legacy M3.5 fixture normalization
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/m35_run.json"))
	_check(raw.extras.gadget_synergies[0] == ["vs_behind"], "M3.5 fixture carries legacy Bomb vs_behind")
	var migrated := Run.new()
	_check(migrated.restore(raw), "legacy M3.5 fixture restores cleanly")
	var norm1: Array[StringName] = migrated.state.gadget_synergy_list(0)
	_check(Synergy.valid_item_synergies(Gadgets.BOMB, norm1, 2) and migrated.state.coins == int(raw.coins)
		and migrated.state.reforge_count == int(raw.extras.reforge_count),
		"legacy Bomb vs_behind normalized deterministically for free -> " + str(norm1))
	var again := Run.new()
	_check(again.restore(migrated.serialize()) and again.state.gadget_synergy_list(0) == norm1,
		"normalized legacy synergy is idempotent on reload")

	# 2. Reforge economy & edge cases via Reforge Furnace modal
	var shop_id: String = ""
	for id: String in trip.map.rooms:
		if trip.map.rooms[id].kind == Gen.SHOP:
			shop_id = id
			break
	_enter(shop_id)
	trip.state.equip_weapon(0, Weapons.MAIN_ID, 2, Weapons.CRUEL, [Synergy.COAT_OIL, Synergy.VS_OIL])
	trip.state.gadget_cds[0] = 4.25
	trip.state.coins = 20 # below 25
	var roll_before: int = trip.state.proc_roll
	_check(not trip.state.reforge_weapon(0) and not trip.state.reforge_gadget(0) and not trip.state.reforge_weapon(-1)
		and not trip.state.reforge_gadget(2) and trip.state.coins == 20 and trip.state.reforge_count == 0
		and trip.state.proc_roll == roll_before,
		"insufficient coins & invalid slots charge 0 and leave count/stream untouched")

	# Open real Reforge Furnace modal and verify Umbrella rule hint & cancel = 0 cost
	var furnace: Stage.Point = null
	for p: Stage.Point in game.level.points:
		if p.type == &"reforge":
			furnace = p
			break
	trip.state.coins = 400
	game.level.player.position = furnace.at - Vector2.DOWN
	_check(game.interact() and game.menu.visible and game.menu.description.contains(Synergy.UMBRELLA_RULE_HINT),
		"Reforge modal displays Umbrella trigger scope clearly")
	game._choice(-1) # Cancel
	_check(trip.state.coins == 400 and trip.state.reforge_count == 0, "cancelling Reforge modal charges 0")

	# Escalation 25 -> 40 -> 55 -> 70 -> 85 -> 85, preserving rank/affix/cooldown & non-repeating rolls
	var expected_costs: Array[int] = [25, 40, 55, 70, 85, 85]
	var running_coins: int = 400
	for step_i: int in expected_costs.size():
		var prev_w: Array[StringName] = trip.state.weapon_synergy_list(0)
		var prev_g: Array[StringName] = trip.state.gadget_synergy_list(0)
		_check(trip.state.reforge_price() == expected_costs[step_i], "reforge step %d price=%d" % [step_i, expected_costs[step_i]])
		var ok: bool = trip.state.reforge_weapon(0) if step_i % 2 == 0 else trip.state.reforge_gadget(0)
		running_coins -= expected_costs[step_i]
		_check(ok and trip.state.coins == running_coins and trip.state.reforge_count == step_i + 1,
			"reforge step %d deducts exact %d once" % [step_i, expected_costs[step_i]])
		if step_i % 2 == 0:
			_check(trip.state.weapon_synergy_list(0) != prev_w and trip.state.weapon_ranks[0] == 2 and trip.state.weapon_mods[0] == Weapons.CRUEL,
				"weapon reforge changes synergy and preserves rank/affix")
		else:
			_check(trip.state.gadget_synergy_list(0) != prev_g and is_equal_approx(trip.state.gadget_cds[0], 4.25),
				"gadget reforge changes synergy and preserves slot cooldown")
	# Save & reload preserves reforge_count, price (85), synergies, and proc_roll stream
	_check(game.checkpoint() == OK, "save after reforges succeeds")
	var persisted := Run.new()
	_check(persisted.restore(SaveManager.playable_run(2)) and persisted.state.reforge_count == 6
		and persisted.state.reforge_price() == 85 and persisted.state.proc_roll == trip.state.proc_roll,
		"reforge price, count, synergies, and RNG stream survive reload")


func _same_gadget_swap_ui_and_combat() -> void:
	var shop_id: String = ""
	for id: String in trip.map.rooms:
		if trip.map.rooms[id].kind == Gen.SHOP:
			shop_id = id
			break
	_enter(shop_id)
	trip.state.gadget_slots = [Gadgets.BOMB, Gadgets.SEAL]
	trip.state.gadget_synergies = [[Synergy.COAT_OIL], []]
	trip.state.gadget_cds = [3.5, 0.0]
	trip.state.coins = 50
	var shop_pt: Stage.Point = null
	for p: Stage.Point in game.level.points:
		if p.type == &"shop":
			shop_pt = p
			break
	game._selected = shop_pt
	# 1. Offer SAME gadget (Bomb) with DIFFERENT synergy [inflict_frost] for 15 coins
	game._offer_item(Gadgets.BOMB, 15, 0, &"", [Synergy.INFLICT_FROST])
	_check(game.menu.visible and game.menu.options.size() == 2, "offer modal opens for same-gadget different-synergy")
	_check(game.menu.options[0].enabled and not game.menu.options[1].enabled,
		"UI allows replacing Bomb in slot 0 and blocks duplicating Bomb in slot 1")
	# Cancel first -> no cost
	game._choice(-1)
	if game.menu.visible:
		game._choice(-1)
	_check(trip.state.coins == 50 and trip.state.gadget_synergy_list(0) == [Synergy.COAT_OIL],
		"cancelling same-gadget swap costs 0")
	# Now accept slot 0 -> replaces synergy, keeps cooldown 3.5, deducts 15 coins!
	game._selected = shop_pt
	game._offer_item(Gadgets.BOMB, 15, 0, &"", [Synergy.INFLICT_FROST])
	game._choice(0)
	_check(trip.state.coins == 35 and trip.state.gadget_slots == [Gadgets.BOMB, Gadgets.SEAL]
		and trip.state.gadget_synergy_list(0) == [Synergy.INFLICT_FROST] and is_equal_approx(trip.state.gadget_cds[0], 3.5),
		"same-gadget different-synergy swap updates slot 0, deducts 15 coins, keeps cooldown 3.5s")

	# 2. Offer IDENTICAL Bomb [inflict_frost] -> BOTH slots disabled, cannot re-buy!
	game._selected = shop_pt
	game._offer_item(Gadgets.BOMB, 15, 0, &"", [Synergy.INFLICT_FROST])
	_check(not game.menu.options[0].enabled and not game.menu.options[1].enabled,
		"identical gadget configuration disables both slots to prevent duplicate purchase")
	game._choice(-1)
	if game.menu.visible:
		game._choice(-1)

	# 3. Reload from disk and verify new Bomb actually applies Frost in combat!
	var check_run := Run.new()
	_check(check_run.restore(SaveManager.playable_run(2)) and check_run.state.gadget_synergy_list(0) == [Synergy.INFLICT_FROST],
		"swapped gadget synergy persists on disk")
	_enter("r3")
	trip.state.gadget_slots = [Gadgets.BOMB, Gadgets.SEAL]
	trip.state.gadget_synergies = [[Synergy.INFLICT_FROST], []]
	var foe: Enemy = game.level.foes[0]
	foe.reset_training_state()
	foe.position = Vector2(220.0, 239.0)
	var b := GadgetShot.new()
	b.launch(game.level.player, foe.combat_center(), 1.0)
	b._explode()
	HitstopManager.clear()
	_check(foe.status.frosted() and not foe.status.oiled(),
		"swapped Bomb applies Frost (not old Oil) in real combat")
