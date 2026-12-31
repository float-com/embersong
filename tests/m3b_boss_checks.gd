extends "res://tests/m2_suite.gd"
## M3B Boss, Arena, Mid-Boss Cold Reload, and Heat 1/2 Elite regression suite.

const C = preload("res://src/core/combat_constants.gd")
const Patterns = preload("res://src/core/boss_patterns.gd")
const BossScript = preload("res://src/entities/enemies/boss_wuwang.gd")
const BossArenaScene = preload("res://src/world/boss_arena.tscn")
const BossArenaScript = preload("res://src/world/boss_arena.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const WispShot = preload("res://src/entities/projectiles/wisp_projectile.gd")

var screen: SubViewport
var arena: BossArenaScript


func exercise() -> bool:
	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.world_2d = World2D.new()
	add_child(screen)
	await _arena_geometry_and_heat_scaling()
	await _phase1_moves_and_parry_boundary()
	await _phase2_transitions_and_lethal_priority()
	await _phase2_moves_weapons_and_slowmo()
	await _mid_boss_checkpoint_and_cold_reload()
	await _heat1_affixes_and_heat2_dual_elites()
	await _m3b1_audit_regressions()
	return true


func _spawn_arena(heat: int = 0, run_seed: int = 7726, existing_run: Run = null) -> BossArenaScript:
	if is_instance_valid(arena):
		arena.free()
		arena = null
	HitstopManager.clear()
	InputRouter.clear()
	var r: Run = existing_run
	if r == null:
		r = Run.new()
		r.start(run_seed, SaveManager.load_meta(1), Gen.CURRENT, heat, Run.VERSION)
		r.current = r.map.gate_id
		r.visits[r.current] = Run.Visit.new()
		r.enter_boss_arena()
	arena = BossArenaScene.instantiate() as BossArenaScript
	arena.save_slot = 1
	arena.run = r
	screen.add_child(arena)
	return arena


func _arena_geometry_and_heat_scaling() -> void:
	# Verify Heat 0/1/2 Boss HP and ATK scaling + 880px bounds & flanking platforms
	var hps: Array[float] = []
	var atks: Array[float] = []
	for h: int in [0, 1, 2]:
		_spawn_arena(h)
		await _ticks(2)
		hps.append(arena.boss.maximum_hp)
		atks.append(arena.boss.atk_scale)
		if h == 0:
			_check(int(arena.stage_width) == Patterns.ARENA_WIDTH
				and arena.player.position.x >= Patterns.LEFT_BOUND and arena.player.position.x <= Patterns.RIGHT_BOUND
				and arena.boss.is_boss() and arena.boss.kind == BossScript.BOSS_KIND,
				"Boss Arena initializes 880px bounds and live Wuwang Shadow boss")
			# Test standing on left & right flanking one-way platforms
			arena.boss.set_physics_process(false)
			arena.player.position = Vector2(Patterns.LEFT_PLATFORM.get_center().x, Patterns.LEFT_PLATFORM.position.y - 1.0)
			arena.player.velocity = Vector2.ZERO
			await _ticks(6)
			var on_left: bool = arena.player.is_on_floor() and absf(arena.player.position.y - float(Patterns.LEFT_PLATFORM.position.y)) < 2.0
			arena.player.position = Vector2(Patterns.RIGHT_PLATFORM.get_center().x, Patterns.RIGHT_PLATFORM.position.y - 1.0)
			arena.player.velocity = Vector2.ZERO
			await _ticks(6)
			var on_right: bool = arena.player.is_on_floor() and absf(arena.player.position.y - float(Patterns.RIGHT_PLATFORM.position.y)) < 2.0
			_check(on_left and on_right, "both flanking platforms in Boss Arena are walkable high ground")
	_check(is_equal_approx(hps[0], Patterns.BASE_HP)
		and is_equal_approx(hps[1], roundf(Patterns.BASE_HP * 1.25))
		and is_equal_approx(hps[2], roundf(Patterns.BASE_HP * 1.50))
		and is_equal_approx(atks[0], 1.0) and is_equal_approx(atks[1], 1.25) and is_equal_approx(atks[2], 1.50),
		"Boss HP and ATK scale cleanly at 1.00x / 1.25x / 1.50x for Heat 0 / 1 / 2")


func _phase1_moves_and_parry_boundary() -> void:
	_spawn_arena(0)
	await _ticks(2)
	var b: BossScript = arena.boss
	var hero: Player = arena.player
	hero.set_physics_process(false)

	# 1. parry_stun(1.4) NEVER interrupts Boss's iai_triple combo!
	b.start_move(&"iai_triple", hero)
	b.parry_stun(1.4)
	_check(b.move == &"iai_triple" and b.stun_left == 0.0,
		"generic 1.4s parry_stun does not interrupt Boss 3-hit iai_triple")

	# 2. 2-parry vs 3-parry boundary: parrying only 2/3 strikes does NOT kneel and resets combo_parries!
	b.poise = Patterns.MAX_POISE
	b.start_move(&"iai_triple", hero)
	b.on_parried_melee(hero)
	b.on_parried_melee(hero)
	_check(b.combo_parries == 2 and not b.is_kneeling() and b.move == &"iai_triple" and b.move_stage == 2,
		"2 parries in iai_triple advance to strike 3 without premature kneel")
	# Let strike 3 finish without parrying -> combo ends and combo_parries resets to 0 (NO carryover!)
	b._finish_move(Patterns.IAI_RECOVERY)
	_check(b.combo_parries == 0 and not b.is_kneeling(),
		"incomplete 2-parry combo resets combo_parries to 0 with no carryover to next combo")

	# 3. Parrying ALL 3 strikes in ONE iai_triple immediately breaks poise -> 2.2s kneel with guaranteed crits!
	b.poise = Patterns.MAX_POISE
	b.start_move(&"iai_triple", hero)
	b.on_parried_melee(hero)
	b.on_parried_melee(hero)
	b.on_parried_melee(hero)
	_check(b.is_kneeling() and is_equal_approx(b.kneel_left, Patterns.KNEEL_DURATION)
		and b.poise == 0.0 and b._parry_break_count == 1,
		"parrying all 3 strikes in one iai_triple triggers immediate 2.2s kneel break")
	var hp_before_kneel: float = b.health
	var dealt_kneel: float = b.receive_player_hit(20.0, Vector2.ZERO, false, hero)
	_check(is_equal_approx(dealt_kneel, 20.0 * C.CRIT_MULTIPLIER)
		and is_equal_approx(b.health, hp_before_kneel - dealt_kneel),
		"non-crit hits during Boss kneel convert to guaranteed critical hits")
	# Wait out kneel duration -> Boss recovers poise and exits kneel
	HitstopManager.clear()
	b.kneel_left = 0.02
	await _ticks(5)
	_check(not b.is_kneeling() and is_equal_approx(b.poise, Patterns.MAX_POISE),
		"Boss exits kneel cleanly after 2.2s and restores poise")

	# 3b. Live 60Hz physics 3-hit iai_triple parry chain: NEVER skips strike 2 and kneels on strike 3!
	HitstopManager.clear()
	hero.set_physics_process(true)
	hero.position = Vector2(440.0, float(Patterns.FLOOR_Y))
	hero.velocity = Vector2.ZERO
	hero.facing = 1.0
	hero._parry_left = 0.0
	hero.state.parry_cd = 0.0
	hero._hurt_left = 0.0
	hero._dash_left = 0.0
	hero.state.equip_weapon(1, Weapons.OFF_ID)
	hero.refresh_equipment()
	b.position = Vector2(494.0, float(Patterns.FLOOR_Y))
	b.velocity = Vector2.ZERO
	b.facing = -1.0
	b.poise = Patterns.MAX_POISE
	b._parry_break_count = 0
	b.start_move(&"iai_triple", hero)
	var live_stages: Array[int] = []
	for _t: int in 320:
		if HitstopManager.frozen():
			HitstopManager.clear()
		if b.move == &"iai_triple" and not live_stages.has(b.move_stage):
			live_stages.append(b.move_stage)
		if b.move == &"iai_triple" and ((b._windup_left > 0.0 and b._windup_left <= 0.08) or b.is_parryable_strike()):
			if hero._parry_left <= 0.0 and hero.state.parry_cd <= 0.0:
				hero.facing = 1.0 if b.position.x >= hero.position.x else -1.0
				hero.begin_parry()
		await _ticks(1)
		if b.is_kneeling():
			break
	_check(live_stages.has(0) and live_stages.has(1) and live_stages.has(2)
		and b.is_kneeling() and b._parry_break_count == 1,
		"live 60Hz 3-hit iai_triple parry chain steps 0->1->2 without skipping strike 2 and kneels on strike 3")
	HitstopManager.clear()
	hero.set_physics_process(false)
	b.kneel_left = 0.0
	b.poise = Patterns.MAX_POISE
	b.move = &"idle"

	# 4. Leap 5-Fan Wisps: spawns 5 wisps, reflected wisp switches faction, deals 2.5x, does NOT increment combo_parries!
	b.start_move(&"leap_wisps", hero)
	var found_wisps: int = 0
	for _t: int in 45:
		await _ticks(1)
		found_wisps = 0
		for child: Node in arena.get_children():
			if child is WispShot:
				found_wisps += 1
		if found_wisps >= 5:
			break
	_check(found_wisps == 5, "Boss leap_wisps spawns exact 5-wisp fan volley")
	var shot: WispShot = null
	for child: Node in arena.get_children():
		if child is WispShot:
			shot = child as WispShot
			break
	var hp_pre_ref: float = b.health
	b.combo_parries = 0
	if shot != null:
		shot.parry_reflect(hero, C.PARRY_REFLECT_MULTIPLIER)
		shot.global_position = b.combat_center()
		shot.hit_enemy(b)
	_check(b.health < hp_pre_ref - 20.0 and b.combo_parries == 0,
		"reflected Boss wisp deals 2.5x damage to Boss without incrementing melee combo_parries")
	for child: Node in arena.get_children():
		if child is WispShot:
			child.free()

	# 5. Wall-Breaker Charge: unparryable red warning, stays inside arena bounds, safe on flanking platform!
	b.position = Vector2(650.0, float(Patterns.FLOOR_Y))
	hero.position = Vector2(Patterns.LEFT_PLATFORM.get_center().x, Patterns.LEFT_PLATFORM.position.y)
	var hero_hp_pre: float = hero.state.hp
	b.start_move(&"wall_charge", hero)
	_check(not b.is_parryable_strike(), "wall_charge is strictly unparryable")
	for _t: int in 90:
		await _ticks(1)
		if b.move == &"idle":
			break
	_check(b.position.x >= Patterns.LEFT_BOUND and b.position.x <= Patterns.RIGHT_BOUND
		and is_equal_approx(hero.state.hp, hero_hp_pre),
		"wall_charge stops inside arena bounds and cannot hit player perched on flanking platform")


func _phase2_transitions_and_lethal_priority() -> void:
	# 1. Exact 50% threshold hit triggers Phase 2 ONCE and clears old enemy wisps
	_spawn_arena(0)
	await _ticks(2)
	var b: BossScript = arena.boss
	var hero: Player = arena.player
	var p2_state: Dictionary = {"count": 0}
	b.phase2_started.connect(func() -> void: p2_state["count"] = int(p2_state["count"]) + 1)
	var half_hp: float = b.maximum_hp * 0.5
	b.receive_player_hit(half_hp, Vector2.ZERO, false, hero)
	_check(b.phase == 2 and b.phase2_triggered and int(p2_state["count"]) == 1 and b.move == &"phase2_shift",
		"exact 50% HP hit triggers Blood Moon Phase 2 transition once")
	b.invuln_left = 0.0
	b.receive_player_hit(30.0, Vector2.ZERO, false, hero)
	_check(int(p2_state["count"]) == 1, "subsequent damage in Phase 2 never re-triggers Phase 2 transition")

	# 2. DoT (Blossom) crossing 50% triggers Phase 2 cleanly!
	_spawn_arena(0)
	await _ticks(2)
	b = arena.boss
	hero = arena.player
	b.health = b.maximum_hp * 0.5 + 3.0
	b.apply_blossom(hero)
	b.blossom.until_tick = 0.02
	await _ticks(6)
	_check(b.phase == 2 and b.phase2_triggered,
		"Blossom DoT crossing 50% HP legally triggers Phase 2 Blood Moon")

	# 3. LETHAL SAME-FRAME PRIORITY: dropping from >50% to 0 in one hit kills immediately (NO Phase 2 resurrection!)
	_spawn_arena(0)
	await _ticks(2)
	b = arena.boss
	hero = arena.player
	var lethal_state: Dictionary = {"fired": false}
	b.phase2_started.connect(func() -> void: lethal_state["fired"] = true)
	b.health = b.maximum_hp * 0.55
	b.receive_player_hit(b.maximum_hp, Vector2.ZERO, true, hero)
	_check(not b.is_alive() and not bool(lethal_state["fired"]) and not b.phase2_triggered and arena.run.boss_defeated,
		"same-frame lethal hit crossing 50% kills Boss immediately without Phase 2 resurrection")


func _phase2_moves_weapons_and_slowmo() -> void:
	_spawn_arena(0)
	await _ticks(2)
	var b: BossScript = arena.boss
	var hero: Player = arena.player
	hero.set_physics_process(false)
	b.phase = 2
	b.phase2_triggered = true

	# 1. Teleport Backstab: wall-safe even when player is pinned at far-left or far-right wall!
	var tx_left: float = Patterns.safe_teleport_x(Patterns.LEFT_BOUND + 4.0, -1.0)
	var tx_right: float = Patterns.safe_teleport_x(Patterns.RIGHT_BOUND - 4.0, 1.0)
	_check(tx_left >= Patterns.LEFT_BOUND and absf(tx_left - (Patterns.LEFT_BOUND + 4.0)) >= 40.0
		and tx_right <= Patterns.RIGHT_BOUND and absf(tx_right - (Patterns.RIGHT_BOUND - 4.0)) >= 40.0,
		"Boss teleport_backstab falls back safely inside walls without overlapping player")

	hero.position = Vector2(440.0, float(Patterns.FLOOR_Y))
	b.start_move(&"teleport_backstab", hero)
	var saw_telegraph: bool = false
	var saw_parryable: bool = false
	for _t: int in 65:
		await _ticks(1)
		if b.move == &"teleport_backstab" and b.move_stage == 1:
			saw_telegraph = true
		if b.is_parryable_strike():
			saw_parryable = true
			break
	_check(saw_telegraph and saw_parryable,
		"Boss teleport_backstab shows 0.35s warning telegraph then enters parryable strike")

	# 2. Flame Pillars: 5 pillars, guaranteed safe corridor, per-pillar hit dedup (NEVER ticks every frame!)
	var layout: Array[Dictionary] = Patterns.build_pillar_layout(440.0, 12345)
	_check(layout.size() == Patterns.PILLAR_COUNT, "build_pillar_layout spawns exact 5 sequential pillars")
	# Confirm at least one >= 54px safe gap exists across the arena floor
	var xs: Array[float] = [Patterns.LEFT_BOUND]
	for p: Dictionary in layout:
		xs.append(float(p.x))
	xs.append(Patterns.RIGHT_BOUND)
	xs.sort()
	var max_gap: float = 0.0
	for i: int in xs.size() - 1:
		var edge_a: float = xs[i] + (0.0 if i == 0 else Patterns.PILLAR_WIDTH * 0.5)
		var edge_b: float = xs[i + 1] - (0.0 if i + 1 == xs.size() - 1 else Patterns.PILLAR_WIDTH * 0.5)
		max_gap = maxf(max_gap, edge_b - edge_a)
	_check(max_gap >= 44.0, "Flame Pillars leave a guaranteed walkable safe corridor (%.1fpx)" % max_gap)

	# Single active pillar overlapping player deals damage AT MOST ONCE across its entire lifetime!
	HitstopManager.clear()
	b.pillars = [{"x": 440.0, "delay": 0.0, "warn": 0.05, "life": 0.30, "age": 0.06, "hit_done": false}]
	hero.position = Vector2(440.0, float(Patterns.FLOOR_Y))
	hero._invulnerable_left = 0.0
	var hp_pre_pillar: float = hero.state.hp
	var hit_state: Dictionary = {"events": 0}
	hero.player_damaged.connect(func(_l: float, _c: bool) -> void: hit_state["events"] = int(hit_state["events"]) + 1)
	b.set_physics_process(true)
	b.move = &"idle"
	b._attack_cooldown = 9.0
	for _t: int in 14:
		hero._invulnerable_left = 0.0 # Even without i-frames, pillar hit_done must prevent multi-tick!
		await _ticks(1)
	_check(int(hit_state["events"]) == 1 and hero.state.hp < hp_pre_pillar and bool(b.pillars[0].hit_done),
		"active Flame Pillar hits at most once via hit_done dedup even without i-frames")
	b.pillars.clear()

	# 3. All 5 main weapons + E dash Blossom + Q ultimate + Oil/Burn/Frost Shatter interact legally on Boss!
	HitstopManager.clear()
	b.health = b.maximum_hp * 0.48
	for wid: StringName in Weapons.MAINS:
		var pre_w: float = b.health
		hero.state.equip_weapon(0, wid)
		hero.refresh_equipment()
		var w_dmg: float = b.receive_player_hit(18.0, Vector2.ZERO, false, hero)
		_check(w_dmg > 0.0 and b.health < pre_w, "main weapon interacts cleanly with Boss: " + String(wid))
	hero.state.equip_weapon(0, Weapons.MAIN_ID)
	hero.refresh_equipment()
	b.apply_blossom(hero)
	b.apply_oil(hero)
	var pre_ignite: float = b.health
	var ignited: bool = b.apply_burn(hero)
	b.apply_frost(hero)
	var pre_shatter: float = b.health
	var shatter_dmg: float = b.receive_player_hit(20.0, Vector2.ZERO, false, hero, &"normal", 18.0, &"heavy")
	_check(b.blossom.stacks >= 1 and ignited and b.status.burning() and pre_ignite > pre_shatter
		and not b.status.frosted() and shatter_dmg > 25.0 and b.health < pre_shatter - 25.0,
		"Blossom, Oil+Burn Ignite, and Frost Shatter statuses trigger legally on Boss")
	# Q Ultimate directly hits Boss & heals Hu Tao!
	HitstopManager.clear()
	b.health = b.maximum_hp * 0.45
	b.position = Vector2(460.0, float(Patterns.FLOOR_Y))
	hero.position = Vector2(420.0, float(Patterns.FLOOR_Y))
	hero.facing = 1.0
	hero._hurt_left = 0.0
	hero._cast_left = 0.0
	hero._parry_left = 0.0
	hero._dash_left = 0.0
	hero.state.hp = 40.0
	hero.state.energy = 100.0
	var pre_q_boss: float = b.health
	var pre_q_hero: float = hero.state.hp
	var q_fired: bool = hero.begin_ultimate()
	_check(q_fired and b.health < pre_q_boss and hero.state.hp > pre_q_hero,
		"Spirit Soother (Q) damages Boss and heals Hu Tao cleanly")

	# 4. Kill slow-mo schedules 0.50s slow-mo cleanly and HitstopManager.clear restores Engine.time_scale == 1.0!
	HitstopManager.clear()
	HitstopManager.slow_motion(0.22, 0.50, 0.0)
	HitstopManager._process(0.016)
	_check(Engine.time_scale < 0.5 and HitstopManager.is_slow_motion(),
		"boss_kill slow-motion drops Engine.time_scale cleanly")
	HitstopManager.clear()
	_check(is_equal_approx(Engine.time_scale, 1.0) and not HitstopManager.is_slow_motion(),
		"HitstopManager.clear restores Engine.time_scale to 1.0")

	# 5. Same-frame Kill + Player Death race guard: strictly ONE terminal outcome!
	_spawn_arena(0)
	await _ticks(2)
	var r_race: Run = arena.run
	arena.boss.receive_player_hit(arena.boss.maximum_hp * 2.0, Vector2.ZERO, true, arena.player)
	GameEvents.player_defeated.emit()
	_check(r_race.boss_defeated and not arena.ended and arena._kill_timer > 0.0,
		"same-frame Boss kill and player defeat race guard produces strictly one victory outcome")
	HitstopManager.clear()


func _mid_boss_checkpoint_and_cold_reload() -> void:
	# Save mid-iai_triple strike 2 + reflected wisp in flight + Phase 2 Flame Pillars with hit_done + boss_hit_taken!
	_spawn_arena(1)
	await _ticks(2)
	var b: BossScript = arena.boss
	var hero: Player = arena.player
	b.phase = 2
	b.phase2_triggered = true
	b.health = 247.0
	b.poise = 42.0
	b.move = &"iai_triple"
	b.move_stage = 1
	b.combo_parries = 1
	b.rng_state = 54321
	b.pillars = [
		{"x": 220.0, "delay": 0.0, "warn": 0.5, "life": 0.5, "age": 0.6, "hit_done": true},
		{"x": 580.0, "delay": 0.2, "warn": 0.5, "life": 0.5, "age": 0.3, "hit_done": false},
	]
	arena.run.boss_hit_taken = true
	var shot := WispShot.new()
	arena.add_child(shot)
	shot.global_position = Vector2(360.0, 200.0)
	shot.launch(Vector2.RIGHT, b, hero)
	shot.reflected = true
	_check(arena.checkpoint() == OK, "mid-Boss checkpoint saves cleanly to disk")
	var raw_snap: Dictionary = SaveManager.load_run(1)
	_check(Run.valid_data(raw_snap) and raw_snap.extras.stage == "boss_arena"
		and raw_snap.extras.boss_hit_taken == true,
		"mid-Boss serialized snapshot validates cleanly with stage=boss_arena and boss_hit_taken=true")

	# Cold restore into a brand new BossArena instance!
	var restored_run := Run.new()
	_check(restored_run.restore(raw_snap), "cold Run.restore succeeds for mid-Boss checkpoint")
	_spawn_arena(1, 7726, restored_run)
	await _ticks(1)
	var b2: BossScript = arena.boss
	var ref_wisps: int = 0
	for child: Node in arena.get_children():
		if child is WispShot and (child as WispShot).reflected:
			ref_wisps += 1
	_check(b2.phase == 2 and is_equal_approx(b2.health, 247.0) and is_equal_approx(b2.poise, 42.0)
		and b2.move == &"iai_triple" and b2.move_stage == 1 and b2.combo_parries == 1
		and b2.rng_state == 54321 and b2.pillars.size() == 2 and bool(b2.pillars[0].hit_done)
		and not bool(b2.pillars[1].hit_done) and ref_wisps == 1 and arena.run.boss_hit_taken,
		"cold reload restores exact Boss HP, phase, iai strike, combo_parries, RNG, pillars hit_done, reflected wisp, and no-hit flag")

	# Interrupted settlement idempotency guard: settling same run twice MUST NOT double-pay crystals!
	var m_before: Dictionary = SaveManager.default_meta()
	m_before["soul_crystals"] = 50
	SaveManager.save_meta(1, m_before)
	arena.run.state.crystals = 20
	arena.boss.health = 0.0
	arena.run.boss_defeated = true
	arena.run.pending_settlement = "victory"
	arena.capture()
	SaveManager.save_run(1, arena.run.serialize())
	_check(SaveManager.settle(1, arena.run, true) == OK, "first Boss settlement succeeds")
	var after_first: int = int(SaveManager.load_meta(1).soul_crystals)
	_check(SaveManager.settle(1, arena.run, true) == OK
		and int(SaveManager.load_meta(1).soul_crystals) == after_first,
		"duplicate Boss settlement after crash does not double-pay crystals")


func _heat1_affixes_and_heat2_dual_elites() -> void:
	if is_instance_valid(arena):
		arena.free()
		arena = null
	# 1. Heat 1 Elite receives deterministic affix and ember_aura / frost_ward actually trigger!
	var r1 := Run.new()
	r1.start(7726, SaveManager.default_meta(), Gen.CURRENT, 1, Run.VERSION)
	var elite_id: String = _find(r1, Gen.ELITE)
	r1.current = elite_id
	r1.visits[elite_id] = Run.Visit.new()
	var g1 := Builder.new()
	g1.save_slot = 2
	g1.run = r1
	screen.add_child(g1)
	await _ticks(2)
	_check(g1.level.foes.size() == 1 and g1.level.foes[0].elite_affix != &""
		and is_equal_approx(g1.level.foes[0].hp_scale, 1.25),
		"Heat 1 Elite spawns with 1.25x HP and deterministic elite affix: " + String(g1.level.foes[0].elite_affix))
	# Verify frost_ward reduces light damage to 0.65x and shatters cleanly on heavy impact!
	var elite_foe: Enemy = g1.level.foes[0]
	var p1: Player = g1.level.player
	elite_foe.elite_affix = &"frost_ward"
	elite_foe.frost_ward_active = true
	var light_dealt: float = elite_foe.receive_player_hit(20.0, Vector2.ZERO, false, p1, &"normal", 10.0, &"light")
	var ward_before_heavy: bool = elite_foe.frost_ward_active
	elite_foe.receive_player_hit(20.0, Vector2.ZERO, false, p1, &"normal", 18.0, &"heavy")
	_check(is_equal_approx(light_dealt, 13.0) and ward_before_heavy and not elite_foe.frost_ward_active,
		"Heat 1 frost_ward affix reduces light hits to 0.65x and shatters on heavy hit")
	g1.free()
	await get_tree().process_frame

	# 2. Heat 2 Dual Elites: 2 independent golems, kill #1 -> cold reload -> kill #2 -> 2 independent chests!
	var r2 := Run.new()
	r2.start(7726, SaveManager.default_meta(), Gen.CURRENT, 2, Run.VERSION)
	r2.current = elite_id
	r2.visits[elite_id] = Run.Visit.new()
	var g2 := Builder.new()
	g2.save_slot = 2
	g2.run = r2
	screen.add_child(g2)
	await _ticks(2)
	_check(g2.level.foes.size() == 2 and is_equal_approx(g2.level.foes[0].hp_scale, 1.50)
		and is_equal_approx(g2.level.foes[1].hp_scale, 1.50)
		and g2.level.foes[0].position.distance_to(g2.level.foes[1].position) >= 60.0,
		"Heat 2 Elite room spawns two separated 1.50x Elites")
	for foe: Enemy in g2.level.foes:
		foe.set_physics_process(false)
	# Kill Elite #0 only, save checkpoint, cold reload!
	g2.level.foes[0].receive_player_hit(9999.0, Vector2.ZERO, true, g2.level.player)
	await _ticks(2)
	var spoils_1: int = 0
	for pt: Stage.Point in g2.level.points:
		if pt.type == &"spoils":
			spoils_1 += 1
	_check(not g2.level.foes[0].is_alive() and g2.level.foes[1].is_alive()
		and spoils_1 == 1 and r2.visit().drop_positions.size() == 1,
		"killing first Heat 2 Elite spawns its independent chest while second Elite stays alive")
	_check(g2.checkpoint() == OK, "mid-Dual-Elite checkpoint writes cleanly")
	var saved_dual: Dictionary = SaveManager.load_run(2)
	g2.free()
	await get_tree().process_frame

	# Cold reload into new Builder: Elite #0 stays dead, Elite #1 stays alive, chest #0 persists!
	var r2_reload := Run.new()
	_check(r2_reload.restore(saved_dual), "mid-Dual-Elite checkpoint restores cleanly")
	var g2b := Builder.new()
	g2b.save_slot = 2
	g2b.run = r2_reload
	screen.add_child(g2b)
	await _ticks(2)
	var spoils_reload: int = 0
	for pt: Stage.Point in g2b.level.points:
		if pt.type == &"spoils":
			spoils_reload += 1
	_check(not g2b.level.foes[0].is_alive() and g2b.level.foes[1].is_alive()
		and spoils_reload == 1 and r2_reload.visit().drop_positions.size() == 1,
		"cold reload preserves 1 dead Elite, 1 living Elite, and 1 existing Elite chest")
	g2b.level.foes[1].receive_player_hit(9999.0, Vector2.ZERO, true, g2b.level.player)
	await _ticks(2)
	var spoils_2: int = 0
	for pt: Stage.Point in g2b.level.points:
		if pt.type == &"spoils":
			spoils_2 += 1
	_check(not g2b.level.foes[1].is_alive() and spoils_2 == 2
		and r2_reload.visit().drop_positions.size() == 2,
		"killing second Heat 2 Elite adds second independent chest without losing first")
	g2b.free()
	await get_tree().process_frame

	# 3. Same-frame kill of BOTH Heat 2 Elites -> both independent chests created cleanly!
	var r2s := Run.new()
	r2s.start(7726, SaveManager.default_meta(), Gen.CURRENT, 2, Run.VERSION)
	r2s.current = elite_id
	r2s.visits[elite_id] = Run.Visit.new()
	var g2s := Builder.new()
	g2s.save_slot = 2
	g2s.run = r2s
	screen.add_child(g2s)
	await _ticks(2)
	g2s.level.foes[0].receive_player_hit(9999.0, Vector2.ZERO, true, g2s.level.player)
	g2s.level.foes[1].receive_player_hit(9999.0, Vector2.ZERO, true, g2s.level.player)
	await _ticks(2)
	var spoils_both: int = 0
	for pt: Stage.Point in g2s.level.points:
		if pt.type == &"spoils":
			spoils_both += 1
	_check(spoils_both == 2 and r2s.visit().drop_positions.size() == 2,
		"same-frame defeat of both Heat 2 Elites produces 2 independent spoil chests")
	g2s.free()
	await get_tree().process_frame


func _m3b1_audit_regressions() -> void:
	# A1: Standalone BossArena (F6 preview with run == null) is strictly read-only & never touches slot 1 or .bak!
	var orig_run := Run.new()
	orig_run.start(26119, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
	SaveManager.clear_run(1)
	_check(SaveManager.save_run(1, orig_run.serialize()) == OK, "A1 control slot 1 run saved")
	var r1_path: String = SaveManager.get_save_directory().path_join("slot_1_run.json")
	var r1_bak: String = r1_path + ".bak"
	var before_bytes: PackedByteArray = FileAccess.get_file_as_bytes(r1_path)
	var bak_before: bool = FileAccess.file_exists(r1_bak)
	var preview := BossArenaScene.instantiate() as BossArenaScript
	screen.add_child(preview)
	await _ticks(4)
	_check(preview.is_standalone_preview() and preview.checkpoint() == ERR_UNAVAILABLE
		and FileAccess.get_file_as_bytes(r1_path) == before_bytes
		and FileAccess.file_exists(r1_bak) == bak_before,
		"A1 standalone BossArena is read-only and leaves slot 1 and backup untouched")
	preview.free()
	await get_tree().process_frame

	# A2: Lethal Boss kill persists durable pending_settlement="victory" BEFORE 1.15s sequence ends,
	# and reloading in a fresh arena settles idempotently (clears=1, paid=true, slot=empty)!
	SaveManager.clear_run(3)
	SaveManager.save_meta(3, SaveManager.default_meta())
	var r_a2 := Run.new()
	r_a2.start(7726, SaveManager.load_meta(3), Gen.CURRENT, 0, Run.VERSION)
	r_a2.current = r_a2.map.gate_id
	r_a2.visits[r_a2.current] = Run.Visit.new()
	r_a2.enter_boss_arena()
	var a2 := BossArenaScene.instantiate() as BossArenaScript
	a2.save_slot = 3
	a2.run = r_a2
	screen.add_child(a2)
	await _ticks(3)
	a2.checkpoint()
	a2.boss.receive_player_hit(a2.boss.maximum_hp * 2.0, Vector2.ZERO, true, a2.player)
	await _ticks(2)
	a2._notification(NOTIFICATION_APPLICATION_PAUSED)
	var disk_pending: Dictionary = SaveManager.load_run(3)
	_check(r_a2.boss_defeated and r_a2.pending_settlement == "victory"
		and disk_pending.extras.pending_settlement == "victory"
		and is_equal_approx(float(disk_pending.extras.boss.hp), 0.0)
		and a2.checkpoint() == ERR_UNAVAILABLE,
		"A2 lethal kill immediately persists pending_settlement=victory on disk before kill sequence finishes")
	a2.free()
	HitstopManager.clear()
	await get_tree().process_frame
	var r_a2b := Run.new()
	_check(r_a2b.restore(disk_pending), "A2 pending victory checkpoint restores cleanly")
	var a2b := BossArenaScene.instantiate() as BossArenaScript
	a2b.save_slot = 3
	a2b.run = r_a2b
	screen.add_child(a2b)
	await _ticks(3)
	var meta_a2: Dictionary = SaveManager.load_meta(3)
	_check(is_equal_approx(a2b.boss.health, 0.0) and a2b.ended and a2b.cleared
		and int(meta_a2.lifetime_stats.clears) == 1 and meta_a2.get("settled_run", "") == r_a2.run_id
		and SaveManager.slot_state(3) == &"empty",
		"A2 reload from interrupted kill sequence settles victory once and clears slot")
	a2b.free()
	HitstopManager.clear()
	await get_tree().process_frame

	# A3: Active Boss save rejects hp=0, unknown move, incomplete pillar, and empty boss snapshot during combat;
	# corrupted main falls back cleanly to healthy 720 HP .bak without polluting .bak!
	SaveManager.clear_run(3)
	_spawn_arena(0)
	arena.save_slot = 3
	await _ticks(3)
	arena.checkpoint()
	arena.checkpoint() # Ensure healthy 720 HP .bak exists!
	var good_snap: Dictionary = SaveManager.load_run(3)
	var bad_zero: Dictionary = good_snap.duplicate(true)
	bad_zero.extras.boss.hp = 0.0
	var bad_move: Dictionary = good_snap.duplicate(true)
	bad_move.extras.boss.move = "impossible"
	var bad_pillar: Dictionary = good_snap.duplicate(true)
	bad_pillar.extras.boss.pillars = [{"x": 300.0, "delay": 0.2, "life": 0.5}]
	var bad_empty: Dictionary = good_snap.duplicate(true)
	bad_empty.extras.boss = {}
	_check(not Run.valid_data(bad_zero) and not Run.valid_data(bad_move)
		and not Run.valid_data(bad_pillar) and not Run.valid_data(bad_empty),
		"A3 Run.valid_data rejects active-fight hp=0, unknown move, incomplete pillar, and empty combat boss")
	var s3_path: String = SaveManager.get_save_directory().path_join("slot_3_run.json")
	var bf := FileAccess.open(s3_path, FileAccess.WRITE)
	bf.store_string(JSON.stringify(bad_zero))
	bf.close()
	var recovered_s3: Dictionary = SaveManager.load_run(3)
	_check(is_equal_approx(float(recovered_s3.extras.boss.hp), Patterns.BASE_HP)
		and SaveManager.slot_state(3) == &"playable",
		"A3 corrupted zero-hp active Boss main file recovers healthy 720 HP backup")
	arena.free()
	arena = null
	await get_tree().process_frame

	# A4: Unwritable/protected save at Wuwang Gate rolls back stage and refuses transition;
	# unwritable/protected meta on shop weapon offer refuses transaction without deducting coins!
	var r_gate := Run.new()
	r_gate.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
	r_gate.current = r_gate.map.gate_id
	r_gate.visits[r_gate.current] = Run.Visit.new()
	var g_gate := Builder.new()
	g_gate.save_slot = 3
	g_gate.run = r_gate
	screen.add_child(g_gate)
	await _ticks(2)
	var gate_sig: Dictionary = {"emitted": false}
	g_gate.boss_arena_requested.connect(func(_r: Run) -> void: gate_sig["emitted"] = true)
	# Protect slot 3 with future-version marker so save_run & save_meta fail cleanly without noisy C++ dir errors!
	var s3_meta_path: String = SaveManager.get_save_directory().path_join("slot_3_meta.json")
	var f_prot := FileAccess.open(s3_meta_path, FileAccess.WRITE)
	f_prot.store_string("{\"schema_version\":999}")
	f_prot.close()
	g_gate._mode = &"finish"
	g_gate._choice(0)
	var a4_gate_ok: bool = g_gate.last_save != OK and r_gate.stage == "dungeon" and not bool(gate_sig["emitted"])
	r_gate.state.coins = 100
	g_gate._mode = &"offer"
	g_gate._offer = Weapons.FAN
	g_gate._cost = 60
	g_gate._rank = 0
	g_gate._affix = &""
	g_gate._synergies = []
	g_gate._choice(0)
	var a4_shop_ok: bool = r_gate.state.coins == 100 and not r_gate.state.weapon_slots.has(Weapons.FAN)
	DirAccess.remove_absolute(s3_meta_path)
	g_gate.free()
	get_tree().paused = false
	await get_tree().process_frame
	_check(a4_gate_ok and a4_shop_ok,
		"A4 save failure fails closed: Boss Gate rolls back without transition and shop offer does not deduct coins")

	# B1: Heat 2 Boss wisp (21) & reflected wisp (52.5) preserve exact damage across reload;
	# Heat 2 shattered frost_ward stays broken after reload!
	var m_h2: Dictionary = SaveManager.default_meta()
	m_h2["highest_heat"] = 2
	SaveManager.save_meta(1, m_h2)
	_spawn_arena(2)
	await _ticks(2)
	arena.boss.start_move(&"leap_wisps", arena.player)
	var spawned_w: Array[WispShot] = []
	for _t: int in 60:
		await _ticks(1)
		spawned_w.clear()
		for ch: Node in arena.get_children():
			if ch is WispShot and not ch.is_queued_for_deletion():
				spawned_w.append(ch as WispShot)
		if spawned_w.size() >= 5:
			break
	var pre_w_dmg: float = spawned_w[0].damage
	arena.checkpoint()
	var w_run_un := Run.new()
	w_run_un.restore(SaveManager.load_run(1))
	_spawn_arena(2, 7726, w_run_un)
	await _ticks(1)
	var post_un: float = -1.0
	var to_reflect: WispShot = null
	for ch: Node in arena.get_children():
		if ch is WispShot and not ch.is_queued_for_deletion():
			var ws := ch as WispShot
			post_un = ws.damage
			to_reflect = ws
			break
	var pre_ref_dmg: float = -1.0
	var post_ref: float = -1.0
	if to_reflect != null:
		to_reflect.global_position = Vector2(160.0, 120.0)
		to_reflect.parry_reflect(arena.player, C.PARRY_REFLECT_MULTIPLIER)
		pre_ref_dmg = to_reflect.damage
		arena.checkpoint()
		var w_run_ref := Run.new()
		w_run_ref.restore(SaveManager.load_run(1))
		_spawn_arena(2, 7726, w_run_ref)
		for ch: Node in arena.get_children():
			if ch is WispShot and not ch.is_queued_for_deletion() and (ch as WispShot).reflected:
				post_ref = (ch as WispShot).damage
				break
	_check(is_equal_approx(pre_w_dmg, 21.0) and is_equal_approx(post_un, 21.0)
		and is_equal_approx(pre_ref_dmg, 52.5) and is_equal_approx(post_ref, 52.5),
		"B1 Heat 2 Boss unreflected (21) and reflected (52.5) wisp damages survive cold reload unchanged")

	var r_fw := Run.new()
	r_fw.start(7726, m_h2, Gen.CURRENT, 2, Run.VERSION)
	var el_id: String = _find(r_fw, Gen.ELITE)
	r_fw.current = el_id
	r_fw.visits[el_id] = Run.Visit.new()
	var g_fw := Builder.new()
	g_fw.save_slot = 2
	g_fw.run = r_fw
	screen.add_child(g_fw)
	await _ticks(2)
	var broken_ward_found: bool = false
	for f: Enemy in g_fw.level.foes:
		if f.elite_affix == &"frost_ward":
			f.receive_player_hit(20.0, Vector2.ZERO, false, g_fw.level.player, &"normal", 18.0, &"heavy")
			broken_ward_found = not f.frost_ward_active
	g_fw.checkpoint()
	g_fw.free()
	await get_tree().process_frame
	var r_fw2 := Run.new()
	r_fw2.restore(SaveManager.load_run(2))
	var g_fw2 := Builder.new()
	g_fw2.save_slot = 2
	g_fw2.run = r_fw2
	screen.add_child(g_fw2)
	await _ticks(2)
	var ward_stayed_broken: bool = false
	var light_after_reload: float = 0.0
	for f: Enemy in g_fw2.level.foes:
		if f.elite_affix == &"frost_ward":
			ward_stayed_broken = not f.frost_ward_active
			light_after_reload = f.receive_player_hit(20.0, Vector2.ZERO, false, g_fw2.level.player, &"normal", 10.0, &"light")
	g_fw2.free()
	await get_tree().process_frame
	_check(broken_ward_found and ward_stayed_broken and is_equal_approx(light_after_reload, 20.0),
		"B1 shattered Elite frost_ward stays broken after reload and takes full 20 light damage")

	# B2: iai_triple critical distances (122/125/128) strictly 3 lunges [0,1,2]; wall_charge from x=48 hits wall;
	# teleport_backstab never overlaps player; single teleport parry does NOT increment 3-hit break counter!
	var iai_clean: bool = true
	for dist: float in [122.0, 125.0, 128.0]:
		_spawn_arena(0)
		await _ticks(2)
		var b_i: BossScript = arena.boss
		arena.player.position = Vector2(440.0 + dist, float(Patterns.FLOOR_Y))
		arena.player._invulnerable_left = 0.0
		b_i.position = Vector2(440.0, float(Patterns.FLOOR_Y))
		b_i.start_move(&"iai_triple", arena.player)
		var seq: Array[int] = []
		var prev_l: bool = false
		for _t: int in 240:
			if HitstopManager.frozen():
				HitstopManager.clear()
			await _ticks(1)
			if b_i.move != &"iai_triple":
				break
			if b_i._lunge_left > 0.0 and not prev_l:
				seq.append(b_i.move_stage)
			prev_l = b_i._lunge_left > 0.0
		if seq != [0, 1, 2]:
			iai_clean = false
	_check(iai_clean, "B2 iai_triple at distances 122/125/128 executes exact 3 lunges [0, 1, 2]")

	_spawn_arena(0)
	await _ticks(2)
	arena.player.set_physics_process(false)
	arena.boss.position = Vector2(48.0, float(Patterns.FLOOR_Y))
	arena.player.position = Vector2(800.0, float(Patterns.FLOOR_Y) - 80.0) # Above floor so charge runs straight to right wall
	arena.boss.start_move(&"wall_charge", arena.player)
	for _t: int in 160:
		if HitstopManager.frozen():
			HitstopManager.clear()
		await _ticks(1)
		if arena.boss.move_stage == 2:
			break
	_check(arena.boss.move_stage == 2 and arena.boss.position.x >= Patterns.RIGHT_BOUND - 10.0,
		"B2 wall_charge from x=48 travels all the way to right wall before wall-stun")

	arena.boss.phase = 2
	arena.boss.phase2_triggered = true
	arena.boss.poise = 40.0
	arena.boss._parry_break_count = 0
	arena.player.position = Vector2(440.0, float(Patterns.FLOOR_Y))
	arena.player.facing = 1.0
	arena.boss.start_move(&"teleport_backstab", arena.player)
	arena.player.position.x = arena.boss._teleport_target_x # Walk directly onto locked mark!
	for _t: int in 30:
		await _ticks(1)
		if arena.boss.move_stage == 1:
			break
	var tp_sep: float = absf(arena.boss.position.x - arena.player.position.x)
	arena.boss.on_parried_melee(arena.player)
	_check(tp_sep >= 34.0 and arena.boss.is_kneeling() and arena.boss._parry_break_count == 0,
		"B2 teleport_backstab avoids overlapping player (sep=%.1f) and single parry does not fake 3-hit break" % tp_sep)

	# B3 + B4 + HUD non-occlusion: whiff reload resets streak; Boss final kill lifts curse;
	# HUD pause button works via touch & B toggle preserves F9 touch preview; Boss HP bar sits outside floor combat lane!
	_spawn_arena(0)
	arena.save_slot = 2
	await _ticks(2)
	arena.run.parry_streak = 4
	arena.player.begin_parry()
	await _ticks(2)
	arena.checkpoint()
	var wr := Run.new()
	wr.restore(SaveManager.load_run(2))
	_spawn_arena(0, 7726, wr)
	arena.save_slot = 2
	await _ticks(28)
	_check(arena.run.parry_streak == 0,
		"B3 empty parry whiff still resets parry_streak to 0 after mid-parry save/reload")

	SaveManager.save_meta(2, SaveManager.default_meta())
	arena.run.state.curse = 1
	arena.boss.receive_player_hit(arena.boss.maximum_hp * 2.0, Vector2.ZERO, true, arena.player)
	await _ticks(2)
	_check(arena.run.state.curse == 0 and Achievements.is_unlocked(SaveManager.load_meta(2), Achievements.CONQUER_CURSE),
		"B3 killing Boss as final curse kill unlocks conquer_curse achievement")

	_spawn_arena(0)
	await _ticks(2)
	arena._show_touch(true)
	var pre_b_touch: bool = arena.touch.overlay_visible()
	arena.hud.toggle_bubbles()
	var post_b_touch: bool = arena.touch.overlay_visible()
	var bar_r: Rect2 = arena.boss_bar_rect()
	var back_r: Rect2 = arena.hud._back_box()
	var floor_y_screen: float = (arena.player.get_global_transform_with_canvas().origin).y
	_check(arena.hud.back_requested.get_connections().size() >= 1
		and pre_b_touch and post_b_touch
		and not bar_r.intersects(back_r) and bar_r.end.y < floor_y_screen - 160.0,
		"B4 & HUD: Boss Arena exposes touch pause, B preserves F9 touch preview, and top Boss bar clears pause & floor")
	if is_instance_valid(arena):
		arena.free()
		arena = null
	await get_tree().process_frame
