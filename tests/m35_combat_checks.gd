extends "res://tests/m2_suite.gd"
## M3.5 live combat tests: universal Dive Slam across all 5 weapons, Oil+Fire Ignite,
## Burn+Blossom dual DoT, Frost slow + Shatter, weapon/gadget/parry synergies and snapshots.

const DiveClock = preload("res://src/core/play_clock.gd")
const Room = preload("res://src/world/dungeon_room.tscn")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const DT: float = 1.0 / 60.0

var level: Stage
var hero: Player
var trip: Run


func exercise() -> bool:
	await _universal_dive_all_weapons()
	await _oil_ignite_and_dual_dot()
	await _frost_slow_and_shatter()
	await _synergy_damage_and_scrolls()
	await _gadget_and_parry_synergies()
	await _status_snapshot_persistence()
	return true


func _place(room_id: String = "r3", x: float = 150.0) -> void:
	trip = Run.new()
	trip.start(7726, {}, Gen.M35)
	trip.current = room_id
	trip.visits[room_id] = Run.Visit.new()
	trip.position = Vector2(x, 239)
	_attach()
	for i: int in level.foes.size():
		level.foes[i].position = Vector2(level.room.walk_end() - 36 - i * 27, 135)
	await _ticks(2)


func _attach() -> void:
	HitstopManager.clear()
	InputRouter.clear()
	if is_instance_valid(level):
		level.free()
	level = Room.instantiate() as Stage
	level.run = trip
	add_child(level)
	hero = level.player
	for enemy: Enemy in level.foes:
		enemy.set_physics_process(false)


func _universal_dive_all_weapons() -> void:
	# Measure the 65 ms hitstop on the same timeline as the 25-tick limit.
	var previous_fps := DiveClock.capture_fps
	var previous_physics := DiveClock.capture_physics
	DiveClock.capture_fps = Engine.physics_ticks_per_second
	DiveClock.capture_physics = true
	await _place("r3", 460.0)
	for id: StringName in Weapons.MAINS:
		hero.state.equip_weapon(0, id)
		hero.refresh_equipment()
		hero.position = Vector2(460.0, 172.0)
		hero.velocity = Vector2.ZERO
		await _ticks(2)
		_check(hero.use_weapon(0, true) and hero._is_dive, "universal aerial dive starts for " + String(id))
		var shield := level.foes[4]
		shield.reset_training_state()
		shield.position = Vector2(468.0, 239.0)
		shield.facing = -1.0
		var landed: bool = false
		for _t: int in 45:
			await _ticks(1)
			if hero.is_on_floor() and shield.stun_left > 0.0:
				landed = true
				break
		_check(landed and shield.health < shield.maximum_hp, "universal dive breaks shield guard for " + String(id))
		for _r: int in 25:
			await _ticks(1)
			if hero._attack == null:
				break
		_check(hero._attack == null, "universal dive completes recovery cleanly for " + String(id))
	HitstopManager.clear()
	DiveClock.capture_fps = previous_fps
	DiveClock.capture_physics = previous_physics


func _oil_ignite_and_dual_dot() -> void:
	await _place("r3", 180.0)
	var a: Enemy = level.foes[0]
	var b: Enemy = level.foes[4]
	a.reset_training_state()
	b.reset_training_state()
	a.position = Vector2(220.0, 239.0)
	b.position = Vector2(252.0, 239.0)
	a.apply_oil(hero)
	_check(a.status.oiled(), "target receives Oil status")
	var hp_a_before: float = a.health
	var hp_b_before: float = b.health
	# Igniting oiled enemy A explodes and splashes Burn + burst onto nearby enemy B
	_check(a.apply_burn(hero), "Fire on Oil triggers Ignite")
	_check(not a.status.oiled() and a.status.burning(), "Ignite consumes Oil and starts Burning on A")
	_check(a.health < hp_a_before - 10.0 and b.health < hp_b_before - 10.0 and b.status.burning(),
		"Ignite splashes burst damage and Burning to nearby enemy B")
	# Blood Blossom and Burning tick independently on the same enemy
	b.set_physics_process(true)
	b.apply_blossom(hero)
	b.blossom.until_tick = 0.05
	b.status.burn_tick = 0.05
	var hp_before_dots: float = b.health
	await _ticks(6)
	var lost: float = hp_before_dots - b.health
	_check(is_equal_approx(lost, 8.5), "Blood Blossom (3.0) and Burning (5.5) DoTs both tick independently (lost %.2f)" % lost)
	b.set_physics_process(false)


func _frost_slow_and_shatter() -> void:
	await _place("r3", 180.0)
	var guard: Enemy = level.foes[0]
	guard.reset_training_state()
	guard.position = Vector2(280.0, 239.0)
	guard.facing = -1.0
	guard.apply_frost(hero)
	_check(guard.status.frosted() and is_equal_approx(guard.status.speed_scale(), Synergy.FROST_SLOW),
		"Frost slows guard to 60% speed")
	guard._windup_left = 0.40
	guard.set_physics_process(true)
	await _ticks(6) # 0.10s real time -> 0.06s AI windup time
	guard.set_physics_process(false)
	_check(guard._windup_left > 0.32 and guard._windup_left < 0.36, "Frost slows AI windup countdown proportionally")
	# Heavy hit triggers Frost Shatter (+35% damage and consumes Frost)
	guard.reset_training_state()
	guard.position = Vector2(220.0, 239.0)
	var normal_hit: float = guard.receive_player_hit(20.0, Vector2.ZERO, false, hero, &"normal", 18.0, &"heavy")
	guard.reset_training_state()
	guard.position = Vector2(220.0, 239.0)
	guard.apply_frost(hero)
	var shatter_hit: float = guard.receive_player_hit(20.0, Vector2.ZERO, false, hero, &"normal", 18.0, &"heavy")
	_check(not guard.status.frosted() and is_equal_approx(shatter_hit, normal_hit * Synergy.SHATTER_BONUS),
		"Heavy impact shatters Frost for +35% burst and consumes Frost")


func _synergy_damage_and_scrolls() -> void:
	await _place("r3", 180.0)
	var target: Enemy = level.foes[4]
	# Equip +2 Dragon's Bane (Crimson/Nether dual-color) with [coat_oil, vs_oil]
	hero.state.equip_weapon(0, Weapons.BANE, 2, Weapons.CRUEL, [Synergy.COAT_OIL, Synergy.VS_OIL])
	hero.refresh_equipment()
	target.reset_training_state()
	target.position = Vector2(215.0, 239.0)
	target.facing = 1.0 # facing away so shield doesn't block
	var first_dmg: float = hero._weapon_impact(target, 20.0, Vector2.ZERO, false, 10.0, &"light", 2, Weapons.CRUEL, 0.0, Weapons.BANE, hero.state.weapon_synergy_list(0))
	_check(target.status.oiled(), "coat_oil weapon synergy oils target on hit")
	var second_dmg: float = hero._weapon_impact(target, 20.0, Vector2.ZERO, false, 10.0, &"light", 2, Weapons.CRUEL, 0.0, Weapons.BANE, hero.state.weapon_synergy_list(0))
	_check(is_equal_approx(second_dmg, first_dmg * 1.60), "vs_oil synergy boosts follow-up hit by +60%")
	# Raise Nether scroll x2 -> dual-color Dragon's Bane scales by 1.15^2 even with Crimson=1
	hero.state.take_scroll(Synergy.NETHER)
	hero.state.take_scroll(Synergy.NETHER)
	target.status.oil_left = 0.0
	var scaled_dmg: float = hero._weapon_impact(target, 20.0, Vector2.ZERO, false, 10.0, &"light", 2, Weapons.CRUEL, 0.0, Weapons.BANE, hero.state.weapon_synergy_list(0))
	_check(is_equal_approx(scaled_dmg, first_dmg * pow(1.15, 2.0)), "Dual-color weapon scales with higher Nether scroll")
	# Pyro skill + Oil triggers live Ignite
	target.reset_training_state()
	target.position = Vector2(215.0, 239.0)
	target.facing = 1.0
	target.apply_oil(hero)
	hero.state.skill_left = 5.0
	hero._weapon_impact(target, 10.0, Vector2.ZERO, false, 10.0, &"light", 0, &"", 0.0, Weapons.MAIN_ID, [])
	_check(not target.status.oiled() and target.status.burning(), "Pyro butterfly dance weapon hit ignites oiled enemy")
	# Spread Wisp synergy on heavy hit spawns a homing wisp projectile
	hero.state.equip_weapon(0, Weapons.SCYTHE, 1, Weapons.SUNDER, [Synergy.SPREAD_WISP])
	hero.refresh_equipment()
	var before_children: int = level.get_child_count()
	hero._weapon_impact(target, 10.0, Vector2.ZERO, false, 10.0, &"heavy", 1, Weapons.SUNDER, 0.0, Weapons.SCYTHE, [Synergy.SPREAD_WISP])
	_check(level.get_child_count() > before_children, "spread_wisp synergy spawns homing flame on heavy strike")


func _gadget_and_parry_synergies() -> void:
	await _place("r3", 180.0)
	var foe: Enemy = level.foes[0]
	foe.reset_training_state()
	foe.position = Vector2(215.0, 239.0)
	# Gadget Seal with inflict_frost applies frost on detonation & scales with Nether scroll
	hero.state.equip_gadget(1, Gadgets.SEAL, [Synergy.INFLICT_FROST])
	hero.state.take_scroll(Synergy.NETHER)
	foe.apply_blossom(hero)
	var hp0: float = foe.health
	_check(hero.tactics.detonate(), "Blossom Seal detonates marked foe")
	_check(foe.status.frosted() and foe.health < hp0 - 20.0, "Blossom Seal synergy applies Frost and scales with Nether scroll")
	# Umbrella perfect parry with inflict_frost freezes melee attacker
	foe.reset_training_state()
	foe.position = Vector2(212.0, 239.0)
	hero.state.equip_weapon(1, Weapons.OFF_ID, 0, &"", [Synergy.INFLICT_FROST])
	hero._parry_left = 0.25
	hero.receive_enemy_attack(15.0, foe, foe.combat_center(), true)
	_check(foe.stun_left > 0.5 and foe.status.frosted(), "Umbrella parry with frost synergy freezes attacker")


func _status_snapshot_persistence() -> void:
	await _place("r3", 180.0)
	var foe: Enemy = level.foes[0]
	foe.reset_training_state()
	foe.position = Vector2(240.0, 239.0)
	foe.apply_oil(hero)
	foe.apply_frost(hero)
	level.capture()
	var data: Dictionary = trip.serialize()
	var fresh := Run.new()
	_check(SaveManager.save_run(1, data) == OK and fresh.restore(SaveManager.load_run(1)), "status snapshot saves and loads cleanly")
	trip = fresh
	_attach()
	var restored: Enemy = level.foes[0]
	_check(restored.status.oiled() and restored.status.frosted(), "enemy Oil and Frost statuses survive cold reload")
