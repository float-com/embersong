extends "res://tests/record_night.gd"
## Real-input gameplay recorder & delivery verifier for M3B (1280x720, 60 FPS).
## Zero teleports, zero HP edits, zero frozen AI, zero win injection.
## Modes (after `--`):
##   (default)               Empty slot 1, seed 7726 -> Title -> Hub (Weapon Rack + Wuwang Gate)
##                           -> Wuwang Slope -> Boss Gate (auto-exports pre-Boss entry checkpoint)
##                           -> Boss Arena (3-hit parry break + Phase 2 Blood Moon + kill)
##                           -> Reward Wall -> Hub -> depart Heat 1!
##   --no-umbrella           Empty slot 1 -> equip 2nd main weapon replacing Umbrella -> beat Boss without Umbrella!
##   --boss-demo             Load genuine pre-Boss checkpoint (from default run or fast play) ->
##                           cinematic Boss battle (P1 + 3-hit break + P2 + slow-mo kill + Reward + Hub).
##   --death-restart         Empty slot 1 -> Hub -> Dungeon -> real combat death -> settlement -> Hub -> fresh run!
##   --export-boss-entry=P   Optional explicit path to export the genuine pre-Boss-entry checkpoint.

const HubScript = preload("res://src/world/wangsheng_hub.gd")
const BossArenaScript = preload("res://src/world/boss_arena.gd")
const BossScript = preload("res://src/entities/enemies/boss_wuwang.gd")
const Patterns = preload("res://src/core/boss_patterns.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")

const SHARED_ENTRY_RUN: String = "embersong-m3b-boss-entry.json"
const SHARED_ENTRY_META: String = "embersong-m3b-boss-meta.json"

var _no_umbrella: bool = false
var _boss_demo: bool = false
var _death_restart: bool = false
var _export_boss_entry: String = ""
var _from_checkpoint: String = ""
var _orig_settings: String = ""
var _start_frame: int = 0
var _allow_defeat: bool = false


func _tick(count: int = 1) -> void:
	for _i: int in count:
		if bad:
			return
		await get_tree().physics_frame
		while HitstopManager.frozen():
			await get_tree().physics_frame
		ticks += 1
		if not _allow_defeat and is_instance_valid(hero) and hero.state.hp <= 0.0:
			_error("DEFEAT")
			return


func _status() -> void:
	if is_instance_valid(game) and is_instance_valid(game.level) and is_instance_valid(hero):
		super._status()


func _go(x: float, y: float = 240) -> void:
	if bad:
		return
	for i: int in 700:
		if bad:
			return
		var p := hero.position
		var dx: float = x - p.x
		var dir := signf(dx) if absf(dx) > 4.0 else 0.0
		if hero.is_on_floor() and absf(dx) < 7.0 and absf(p.y - y) < 3.0:
			_drive(0)
			await _tick(5)
			return
		if hero.is_on_floor() and p.y < y - 3.0:
			_drive(0, true)
			_jump(true)
			await _tick()
			_jump(false)
		elif hero.is_on_floor() and p.y > y + 3.0:
			var to := _step_up(x, y)
			await _leap(to.x, to.y)
		else:
			if hero.is_on_floor() and hero.is_on_wall() and dir != 0.0:
				# Hop cleanly over 16px stone terrace steps (e.g. r7 x=580)!
				_drive(dir)
				_jump(true)
				await _tick(3)
				_jump(false)
				continue
			var escaping: bool = false
			if speedrun and hero._can_dash():
				for foe: Enemy in game.level.foes:
					var gap := foe.position - p
					if foe.is_alive() and absf(gap.y) < 35.0 and gap.x * dir > 0.0 and gap.x * dir < 50.0:
						_drive(dir)
						_act(&"dash")
						escaping = true
						break
			if not escaping and not _danger(dir):
				if hero.velocity.y >= 0.0:
					_jump(false)
				_drive(dir)
				_guard()
			await _tick()
	_error("blocked on route to " + str(Vector2(x, y)))


func _configure() -> void:
	super._configure()
	_orig_settings = SettingsManager.get_settings_path()
	SettingsManager.configure_path(temp.path_join("settings.cfg"))
	SettingsManager.reset_defaults()
	app.layout_version = Gen.CURRENT
	app.expedition_version = Builder.Run.VERSION
	app.fixed_seed = "7726"
	speedrun = true
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--no-umbrella":
			_no_umbrella = true
		elif arg == "--boss-demo":
			_boss_demo = true
		elif arg == "--death-restart":
			_death_restart = true
		elif arg.begins_with("--export-boss-entry="):
			_export_boss_entry = arg.trim_prefix("--export-boss-entry=")
		elif arg.begins_with("--from="):
			_from_checkpoint = arg.trim_prefix("--from=")
	if _boss_demo and _from_checkpoint.is_empty():
		var shared_run: String = OS.get_temp_dir().path_join(SHARED_ENTRY_RUN)
		if FileAccess.file_exists(shared_run):
			_from_checkpoint = shared_run
	if not _from_checkpoint.is_empty() and FileAccess.file_exists(_from_checkpoint):
		var run_txt: String = FileAccess.get_file_as_string(_from_checkpoint)
		if not run_txt.is_empty():
			var rf := FileAccess.open(temp.path_join("slot_1_run.json"), FileAccess.WRITE)
			rf.store_string(run_txt)
			rf.close()
		var shared_meta: String = OS.get_temp_dir().path_join(SHARED_ENTRY_META)
		if FileAccess.file_exists(shared_meta):
			var meta_txt: String = FileAccess.get_file_as_string(shared_meta)
			if not meta_txt.is_empty():
				var mf := FileAccess.open(temp.path_join("slot_1_meta.json"), FileAccess.WRITE)
				mf.store_string(meta_txt)
				mf.close()


func _exit_tree() -> void:
	if not _orig_settings.is_empty():
		SettingsManager.configure_path(_orig_settings)


func _stamp(label: String) -> void:
	var f: int = Engine.get_process_frames() - _start_frame
	var sec: float = float(f) / 60.0
	print("M3B_TIMELINE [%02d:%05.2f | frame %5d] %s" % [int(sec) / 60, fmod(sec, 60.0), f, label])


func _hub_go(hub: HubScript, target_x: float) -> void:
	if bad or not is_instance_valid(hub):
		return
	var p_hero: Hero = hub.player
	for _i: int in 600:
		if bad:
			return
		var dx: float = target_x - p_hero.position.x
		if absf(dx) <= 10.0:
			_drive(0)
			await _tick(4)
			return
		_drive(signf(dx))
		await _tick()
	_error("hub navigation timed out reaching x=%.1f" % target_x)


func _station_x(hub: HubScript, id: StringName) -> float:
	for st: HubScript.Station in hub.stations:
		if st.id == id:
			return st.at.x
	return 480.0


func _depart_from_hub(heat: int, inspect_rack: bool) -> bool:
	var hub: HubScript = app.hub
	if not is_instance_valid(hub):
		_error("expected Wangsheng Hub before departing")
		return false
	if inspect_rack:
		_stamp("Hub: walking to Weapon Rack")
		await _hub_go(hub, _station_x(hub, &"weapon_rack"))
		_press(KEY_F)
		await _tick(4)
		if not hub.menu.visible:
			_error("Weapon Rack menu did not open")
			return false
		await _hold(24)
		_press(KEY_4) # Confirm loadout
		await _tick(4)
	_stamp("Hub: walking to Wuwang Gate (Heat %d)" % heat)
	await _hub_go(hub, _station_x(hub, &"wuwang_gate"))
	_press(KEY_F)
	await _tick(4)
	if not hub.menu.visible:
		_error("Wuwang Gate menu did not open")
		return false
	await _hold(20)
	_press((KEY_1 + heat) as Key)
	await _tick(6)
	if not is_instance_valid(app.dungeon):
		_error("departing Hub at Heat %d did not launch Dungeon" % heat)
		return false
	game = app.dungeon
	hero = game.level.player
	_stamp("Dungeon entered at room %s (heat=%d weapons=%s)" % [game.run.current, game.run.heat, str(game.run.state.weapon_slots)])
	return true


func _traverse_to_boss_gate(replace_umbrella: bool) -> bool:
	# Walk straight through the main progression spine r0 -> ... -> BOSS_GATE via real inputs & combat.
	if replace_umbrella:
		# r0 always offers a main weapon chest (site_0); equip it into slot 2 (KEY_2) to drop Umbrella!
		await _use(&"weapon")
		await _choice(1) # Replace slot 2 (Umbrella) with 2nd main weapon!
		_stamp("Replaced Umbrella with 2nd main weapon: %s" % str(hero.state.weapon_slots))
		if hero.state.weapon_slots.has(Weapons.OFF_ID):
			_error("failed replacing Umbrella with second main weapon")
			return false
	await _use(&"gadget")
	await _choice(1)
	if not _boss_demo:
		await _use(&"poem")
		await _choice(0)
	# Walk r0 -> r1 -> ... until BOSS_GATE is reached!
	for step: int in range(1, 16):
		if bad:
			return false
		var cur_room: Gen.Room = game.run.room()
		if cur_room.kind == Gen.BOSS_GATE:
			break
		var next_id: String = "r%d" % step
		if not cur_room.gates.has(next_id):
			break
		await _use(&"arch", next_id)
		if bad:
			return false
		var room: Gen.Room = game.run.room()
		if room.kind == Gen.BOSS_GATE:
			break
		if room.kind == Gen.AMBUSH or (not room.spawns.is_empty() and step in [1, 2]):
			await _fight()
		if bad:
			return false
		if room.kind == Gen.ALTAR:
			if hero.state.hp < 95.0:
				await _use(&"heal")
			await _use(&"altar")
			await _choice(0, 24)
		elif room.kind == Gen.SHOP and hero.state.hp < 95.0:
			await _use(&"heal")
	if game.run.room().kind != Gen.BOSS_GATE:
		_error("did not reach BOSS_GATE (stopped at %s)" % game.run.current)
		return false
	_stamp("Reached BOSS_GATE (%s) hp=%.0f/%.0f weapons=%s" % [
		game.run.current, hero.state.hp, hero.state.max_hp, str(hero.state.weapon_slots)
	])
	# Claim speed vault full heal + 15 crystals, keeping Staff of Homa (decline replacing Homa with vault weapon)!
	if game.run.speed_open():
		await _use(&"vault_speed")
		await _back()
	return not bad


func _save_shared_boss_entry() -> void:
	if bad or not is_instance_valid(game):
		return
	game.checkpoint()
	var run_src: String = temp.path_join("slot_1_run.json")
	var meta_src: String = temp.path_join("slot_1_meta.json")
	var run_txt: String = FileAccess.get_file_as_string(run_src)
	if run_txt.is_empty():
		return
	var targets: Array[String] = [OS.get_temp_dir().path_join(SHARED_ENTRY_RUN)]
	if not _export_boss_entry.is_empty():
		targets.append(_export_boss_entry)
	for dst: String in targets:
		DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
		var wf := FileAccess.open(dst, FileAccess.WRITE)
		if wf != null:
			wf.store_string(run_txt)
			wf.close()
	var meta_txt: String = FileAccess.get_file_as_string(meta_src)
	if not meta_txt.is_empty():
		var mf := FileAccess.open(OS.get_temp_dir().path_join(SHARED_ENTRY_META), FileAccess.WRITE)
		if mf != null:
			mf.store_string(meta_txt)
			mf.close()
	_stamp("Exported genuine pre-Boss entry checkpoint (bytes=%d)" % run_txt.length())


func _enter_boss_through_gate() -> BossArenaScript:
	await _use(&"finish")
	await _tick(4)
	if not game.menu.visible:
		_error("Boss Gate confirmation modal did not open")
		return null
	await _hold(24)
	_press(KEY_1) # Enter Blood Moon Arena!
	await _tick(6)
	if not is_instance_valid(app.boss_arena):
		_error("confirming Boss Gate did not launch BossArena")
		return null
	var arena: BossArenaScript = app.boss_arena
	hero = arena.player
	_stamp("Entered Blood Moon Boss Arena! boss_hp=%.0f weapons=%s" % [
		arena.boss.maximum_hp, str(hero.state.weapon_slots)
	])
	return arena


func _safe_pillar_x(boss: BossScript, cur_x: float) -> float:
	# Find the closest floor x >= 44px away from every active/warning Flame Pillar.
	var best_x: float = cur_x
	var best_dist: float = INF
	for probe: int in range(88, 796, 18):
		var px: float = float(probe)
		var clear: bool = true
		for p: Dictionary in boss.pillars:
			if float(p.age) + 0.35 >= float(p.delay) and absf(px - float(p.x)) < Patterns.PILLAR_WIDTH * 0.5 + 22.0:
				clear = false
				break
		if clear:
			var d: float = absf(px - cur_x)
			if d < best_dist:
				best_dist = d
				best_x = px
	return best_x


func _fight_boss(arena: BossArenaScript, use_umbrella: bool) -> Dictionary:
	var boss: BossScript = arena.boss
	var state := hero.state
	var start_f: int = Engine.get_process_frames()
	var saw_p2: bool = false
	var saw_break: bool = false
	var swapped_dual: bool = false
	var last_dodge_tick: int = -30
	var parry_cd_guard: int = -10
	var last_boss_move: StringName = &""
	var last_combo_p: int = -1

	for step: int in 9000:
		if bad:
			break
		if not is_instance_valid(arena):
			break
		if arena.ended:
			break
		if arena._kill_timer >= 0.0:
			_drive(0)
			_jump(false)
			await _tick()
			continue
		if boss.move != last_boss_move or boss.combo_parries != last_combo_p:
			last_boss_move = boss.move
			last_combo_p = boss.combo_parries
			if boss.move in [&"iai_triple", &"wall_charge", &"leap_wisps", &"teleport_backstab", &"flame_pillars", &"kneel"]:
				_stamp("Boss move=%s stage=%d combo_parries=%d boss_hp=%.0f hero_hp=%.0f adx=%.0f" % [
					String(boss.move), boss.move_stage, boss.combo_parries, boss.health, state.hp, absf(boss.global_position.x - hero.position.x)
				])
		if boss.phase >= 2 and not saw_p2:
			saw_p2 = true
			_stamp("Boss entered Phase 2 Blood Moon! boss_hp=%.0f hero_hp=%.0f" % [boss.health, state.hp])
		if boss._parry_break_count > 0 and not saw_break:
			saw_break = true
			_stamp("Boss 3-hit Iai PARRY BREAK achieved! kneel=%.2fs" % boss.kneel_left)

		var dx: float = boss.global_position.x - hero.position.x
		var adx: float = absf(dx)
		var face: float = 1.0 if dx >= 0.0 else -1.0
		var need_drive: float = 0.0
		var did_defense: bool = false

		# 1. Flask healing whenever HP dips below 54%
		if state.hp < state.max_hp * 0.54 and state.flasks_remaining > 0 and hero._action_available():
			_act(&"use_flask")

		# 2. Check incoming unreflected wisps near Hu Tao (tight 32px range so parry ALWAYS connects & resets cd!)
		var near_wisp: Wisp = null
		var wisp_range: float = 32.0 if (use_umbrella and boss.move == &"iai_triple") else 46.0
		for child: Node in arena.get_children():
			if child is Wisp and not (child as Wisp).reflected:
				if (child as Wisp).global_position.distance_to(hero.combat_center()) < wisp_range:
					near_wisp = child as Wisp
					break
		if near_wisp != null:
			if use_umbrella and state.parry_cd <= 0.0 and hero._action_available() and step - parry_cd_guard > 8:
				_drive(signf(near_wisp.global_position.x - hero.position.x))
				_act(&"parry")
				parry_cd_guard = step
				did_defense = true
			elif (not use_umbrella or boss.move != &"iai_triple") and hero._can_dash() and step - last_dodge_tick > 16:
				_drive(face)
				_act(&"dash")
				last_dodge_tick = step
				did_defense = true

		# 3. Check Flame Pillars danger zone
		var in_pillar: bool = false
		if not did_defense and not boss.pillars.is_empty():
			for p: Dictionary in boss.pillars:
				if float(p.age) + 0.15 >= float(p.delay) and absf(hero.position.x - float(p.x)) < Patterns.PILLAR_WIDTH * 0.5 + 16.0:
					in_pillar = true
					break
			if in_pillar:
				var safe_x: float = _safe_pillar_x(boss, hero.position.x)
				var sdir: float = signf(safe_x - hero.position.x)
				need_drive = sdir
				if hero._can_dash() and absf(safe_x - hero.position.x) > 26.0 and step - last_dodge_tick > 18:
					_drive(sdir)
					_act(&"dash")
					last_dodge_tick = step
				did_defense = true

		# 4. Boss-specific telegraph counters!
		if not did_defense:
			if boss.move == &"wall_charge":
				# Unparryable red charge -> leap cleanly over the charging Boss!
				if (boss.move_stage == 0 and boss._windup_left < 0.14) or (boss.move_stage == 1 and adx < 180.0):
					if hero.is_on_floor():
						_drive(-face if adx < 85.0 else face)
						_jump(true)
						await _tick(2)
						_jump(false)
						continue
					elif not hero._air_jump_used and hero.velocity.y > -20.0 and hero.position.y > 165.0:
						_drive(face)
						_jump(true)
						await _tick(2)
						_jump(false)
						continue
					elif hero._can_dash() and adx < 85.0 and step - last_dodge_tick > 18:
						_drive(face)
						_act(&"dash")
						last_dodge_tick = step
						did_defense = true
			elif boss.move == &"iai_triple":
				if use_umbrella:
					# Stay cleanly inside melee strike range and parry ALL 3 strikes for the 2.2s kneel break!
					if adx > 52.0:
						need_drive = face
					elif adx < 22.0:
						need_drive = -face
					var strike_imminent: bool = (boss._windup_left > 0.0 and boss._windup_left <= 0.085) or (boss._lunge_left > 0.0 and adx < 88.0)
					if strike_imminent and state.parry_cd <= 0.0 and hero._action_available() and step - parry_cd_guard > 6:
						_drive(face)
						_act(&"parry")
						parry_cd_guard = step
					did_defense = true
				else:
					# No-umbrella: dodge with Butterfly Dash or jump over!
					var danger_iai: bool = (boss._windup_left > 0.0 and boss._windup_left <= 0.16) or (boss._lunge_left > 0.0 and adx < 110.0)
					if danger_iai and adx < 120.0:
						if hero._can_dash() and step - last_dodge_tick > 16:
							_drive(face)
							_act(&"dash")
							last_dodge_tick = step
							did_defense = true
						elif hero.is_on_floor():
							_jump(true)
							need_drive = -face
							did_defense = true
			elif boss.move == &"teleport_backstab":
				if (boss.move_stage == 1 and boss._windup_left > 0.0 and boss._windup_left <= 0.07) or (boss.move_stage == 2 and adx < 92.0):
					if use_umbrella and state.parry_cd <= 0.0 and hero._action_available() and step - parry_cd_guard > 8:
						_drive(face)
						_act(&"parry")
						parry_cd_guard = step
						did_defense = true
					elif not use_umbrella and hero._can_dash() and step - last_dodge_tick > 16:
						_drive(face)
						_act(&"dash")
						last_dodge_tick = step
						did_defense = true

		# 5. Offense when safe / Boss kneeling / Boss recovering!
		if not did_defense:
			if hero.velocity.y >= 0.0:
				_jump(false)
			if not use_umbrella and not swapped_dual and boss.phase >= 2 and hero._action_available():
				_act(&"swap_weapons")
				swapped_dual = true
			# Drop off flanking platform once safe
			if hero.is_on_floor() and hero.position.y < float(Patterns.FLOOR_Y) - 10.0 and boss.move != &"wall_charge":
				_drive(0, true)
				_jump(true)
				await _tick()
				_jump(false)
				continue
			# Before first 3-hit parry break in Umbrella mode, stay poised at mid-range when Boss is about to act
			# or nearing Phase 2 threshold so we cleanly showcase the 3-hit consecutive Iai parry break!
			var bait_iai: bool = use_umbrella and not saw_break and boss.phase == 1 and (
				(boss.move == &"idle" and boss._attack_cooldown < 0.40)
				or boss.health <= boss.maximum_hp * 0.68
			)
			if boss.invuln_left > 0.0:
				need_drive = -face if adx < 110.0 else (face if adx > 160.0 else 0.0)
			elif bait_iai:
				need_drive = face if adx > 54.0 else (-face if adx < 34.0 else 0.0)
			else:
				var desired_reach: float = 54.0 if state.drawn_weapon() == Weapons.MAIN_ID else 44.0
				need_drive = face if adx > desired_reach else 0.0
				if hero._action_available():
					if not state.skill_active() and state.skill_cd <= 0.0 and state.hp > state.max_hp * 0.45 and adx < 160.0:
						_act(&"skill")
					elif state.energy >= 100.0 and adx < 112.0:
						_drive(face)
						_act(&"ultimate")
					elif state.gadget_cds[0] <= 0.0 and adx > 40.0 and adx < 160.0:
						_drive(face)
						_act(&"gadget_1")
					elif state.gadget_cds[1] <= 0.0 and (boss.blossom.stacks >= 1 or state.gadget_slots[1] == Gadgets.LANTERN) and adx < 220.0:
						_act(&"gadget_2")
					elif adx <= desired_reach + 14.0 and absf(boss.global_position.y - hero.position.y) < 42.0:
						_drive(face)
						_act(&"attack")

		_drive(need_drive)
		await _tick()

	_drive(0)
	_jump(false)
	var dur_sec: float = float(Engine.get_process_frames() - start_f) / 60.0
	return {
		"cleared": is_instance_valid(arena) and arena.cleared,
		"ended": is_instance_valid(arena) and arena.ended,
		"duration": dur_sec,
		"parry_breaks": arena.boss._parry_break_count if is_instance_valid(arena) else 0,
		"saw_p2": saw_p2,
		"boss_hit_taken": arena.run.boss_hit_taken if is_instance_valid(arena) else true,
		"hero_hp": hero.state.hp if is_instance_valid(hero) else 0.0,
		"weapons": hero.state.weapon_slots.duplicate() if is_instance_valid(hero) else [],
	}


func _route() -> void:
	_start_frame = Engine.get_process_frames()
	if _death_restart:
		await _run_death_restart()
		return
	if _boss_demo:
		await _run_boss_demo()
		return
	if _no_umbrella:
		await _run_no_umbrella()
		return
	await _run_full_m3b()


func _run_full_m3b() -> void:
	_stamp("FULL M3B START (empty slot 1, seed 7726)")
	var meta_before: Dictionary = SaveManager.load_meta(1).duplicate(true)
	await _hold(12)
	_press(KEY_ENTER) # Title New Game -> Wangsheng Hub!
	await _tick(6)
	if not await _depart_from_hub(0, true):
		return
	if not await _traverse_to_boss_gate(false):
		return
	_save_shared_boss_entry()
	var arena: BossArenaScript = await _enter_boss_through_gate()
	if arena == null:
		return
	var stats: Dictionary = await _fight_boss(arena, true)
	_stamp("Boss Fight finished: cleared=%s dur=%.2fs parry_breaks=%d saw_p2=%s hit_taken=%s hp=%.0f" % [
		str(stats.cleared), float(stats.duration), int(stats.parry_breaks),
		str(stats.saw_p2), str(stats.boss_hit_taken), float(stats.hero_hp)
	])
	if not bool(stats.cleared) or not bool(stats.saw_p2) or int(stats.parry_breaks) < 1:
		_error("Full M3B Boss fight missed clear, Phase 2, or 3-hit parry break (%s)" % str(stats))
		return
	# Hold Reward Wall briefly then press KEY_1 to return to Wangsheng Hub!
	await _hold(30)
	_press(KEY_1)
	await _tick(8)
	if not is_instance_valid(app.hub):
		_error("Reward Wall Return to Hub did not land in Wangsheng Hub")
		return
	var meta_after: Dictionary = SaveManager.load_meta(1).duplicate(true)
	_stamp("Settled in Hub: crystals %d -> %d | highest_heat %d -> %d | boss_kills=%d | outfits=%s" % [
		int(meta_before.soul_crystals), int(meta_after.soul_crystals),
		int(meta_before.highest_heat), int(meta_after.highest_heat),
		int(meta_after.get("boss_kills", 0)), str(meta_after.unlocked_outfits)
	])
	if int(meta_after.highest_heat) < 1 or int(meta_after.soul_crystals) <= int(meta_before.soul_crystals):
		_error("Settlement did not unlock Heat 1 or grant Soul Crystals")
		return
	# Depart Heat 1 from Wuwang Gate via real inputs!
	if not await _depart_from_hub(1, false):
		return
	if app.dungeon.run.heat != 1:
		_error("Heat 1 departure did not launch Heat 1 run")
		return
	_stamp("Heat 1 departure confirmed! room=%s heat=%d" % [app.dungeon.run.current, app.dungeon.run.heat])
	print("M3B_FULL_RUN_COMPLETE")


func _run_no_umbrella() -> void:
	_stamp("NO-UMBRELLA M3B START (empty slot 1, seed 7726)")
	await _hold(10)
	_press(KEY_ENTER) # Title -> Hub
	await _tick(6)
	if not await _depart_from_hub(0, false):
		return
	if not await _traverse_to_boss_gate(true):
		return
	var arena: BossArenaScript = await _enter_boss_through_gate()
	if arena == null:
		return
	if arena.run.state.weapon_slots.has(Weapons.OFF_ID):
		_error("No-Umbrella run unexpectedly carried Umbrella")
		return
	var stats: Dictionary = await _fight_boss(arena, false)
	_stamp("No-Umbrella Boss finished: cleared=%s dur=%.2fs saw_p2=%s weapons=%s hp=%.0f" % [
		str(stats.cleared), float(stats.duration), str(stats.saw_p2), str(stats.weapons), float(stats.hero_hp)
	])
	if not bool(stats.cleared) or not bool(stats.saw_p2):
		_error("No-Umbrella Boss fight failed (%s)" % str(stats))
		return
	await _hold(20)
	_press(KEY_1) # Return to Hub
	await _tick(8)
	if not is_instance_valid(app.hub):
		_error("No-Umbrella Return to Hub failed")
		return
	print("M3B_NO_UMBRELLA_COMPLETE")


func _run_boss_demo() -> void:
	_stamp("BOSS DEMO START (source=%s)" % (_from_checkpoint if not _from_checkpoint.is_empty() else "fresh-run"))
	await _hold(30)
	if app.title.can_continue():
		# Resume genuine pre-Boss checkpoint from BOSS_GATE!
		_press(KEY_ENTER)
		await _tick(6)
		game = app.dungeon
		if not is_instance_valid(game):
			_error("Boss Demo failed resuming pre-Boss checkpoint")
			return
		hero = game.level.player
	else:
		_press(KEY_ENTER)
		await _tick(6)
		if not await _depart_from_hub(0, false):
			return
		if not await _traverse_to_boss_gate(false):
			return
	var arena: BossArenaScript = await _enter_boss_through_gate()
	if arena == null:
		return
	var stats: Dictionary = await _fight_boss(arena, true)
	_stamp("Boss Demo finished: cleared=%s dur=%.2fs parry_breaks=%d saw_p2=%s" % [
		str(stats.cleared), float(stats.duration), int(stats.parry_breaks), str(stats.saw_p2)
	])
	if not bool(stats.cleared) or not bool(stats.saw_p2) or int(stats.parry_breaks) < 1:
		_error("Boss Demo missed clear, Phase 2, or 3-hit parry break (%s)" % str(stats))
		return
	# Hold Reward Wall ~2.5s so viewer can read crystal bill & unlocks clearly!
	await _hold(150)
	_press(KEY_1) # Return to Wangsheng Hub
	await _tick(8)
	if not is_instance_valid(app.hub):
		_error("Boss Demo Return to Hub failed")
		return
	_stamp("Boss Demo returned to Wangsheng Hub")
	await _hold(110)
	print("M3B_BOSS_DEMO_COMPLETE")


func _run_death_restart() -> void:
	_stamp("DEATH-RESTART START (empty slot 1, seed 7726)")
	await _hold(8)
	_press(KEY_ENTER) # Title -> Hub
	await _tick(6)
	if not await _depart_from_hub(0, false):
		return
	# Walk to r1 where live enemies engage Hu Tao; stand & let enemies defeat Hu Tao legitimately!
	await _use(&"arch", "r1")
	if bad:
		return
	_allow_defeat = true
	_stamp("Standing in r1 for legitimate enemy combat defeat")
	var died: bool = false
	for _i: int in 3600:
		if game.ended and not game.cleared:
			died = true
			break
		# Walk toward nearest live enemy so enemy engages immediately without hacking HP!
		var foe: Enemy = null
		for f: Enemy in game.level.foes:
			if f.is_alive():
				foe = f
				break
		if foe != null:
			var dx: float = foe.position.x - hero.position.x
			_drive(signf(dx) if absf(dx) > 22.0 else 0.0)
		await _tick()
	_drive(0)
	if not died:
		_allow_defeat = false
		_error("Death-restart run did not reach legitimate combat defeat")
		return
	_stamp("Legitimate combat defeat settled! Return to Hub -> fresh run")
	await _hold(20)
	_press(KEY_1) # Return to Hub from death report!
	await _tick(8)
	_allow_defeat = false
	if not is_instance_valid(app.hub):
		_error("Death report Return to Hub failed")
		return
	if SaveManager.has_run(1):
		_error("Death settlement left stale active run")
		return
	if not await _depart_from_hub(0, false):
		return
	_stamp("Fresh restart run launched cleanly! room=%s hp=%.0f" % [app.dungeon.run.current, app.dungeon.run.state.hp])
	print("M3B_DEATH_RESTART_COMPLETE")
