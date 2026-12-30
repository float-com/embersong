extends "res://tests/record_night.gd"
## Continuous-input real gameplay recorder for M3.5.1 (1280x720, 60 FPS).
## Zero teleports, zero direct state/chain/slab mutations, zero frozen AI.
## Modes (pass after `--`):
##   --prep-r3=<path>     Play normally from Title -> r0 -> r1 (Blades) -> r2 -> r3 entry, export checkpoint.
##   --from=<path>        Seed isolated temp slot 1 with a normal-play checkpoint before Title boot, then play.
##   --prep-shop=<path>   Play normally from Title -> r10 (Shop) with earned coins, export checkpoint.
##   --reforge-demo       With --from=<shop checkpoint>, demonstrate Reforge Furnace + live synergy combat.

const ClimbChain = preload("res://src/world/climb_chain.gd")
const BreakableFloor = preload("res://src/world/breakable_floor.gd")

var _prep_r3: String = ""
var _prep_shop: String = ""
var _from_checkpoint: String = ""
var _reforge_demo: bool = false
var _start_frame: int = 0


func _configure() -> void:
	super._configure()
	app.layout_version = Gen.CURRENT
	app.fixed_seed = "7726"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--prep-r3="):
			_prep_r3 = arg.trim_prefix("--prep-r3=")
		elif arg.begins_with("--prep-shop="):
			_prep_shop = arg.trim_prefix("--prep-shop=")
		elif arg.begins_with("--from="):
			_from_checkpoint = arg.trim_prefix("--from=")
		elif arg == "--reforge-demo":
			_reforge_demo = true
	if not _from_checkpoint.is_empty():
		var text: String = FileAccess.get_file_as_string(_from_checkpoint)
		if text.is_empty():
			_error("missing checkpoint file " + _from_checkpoint)
		else:
			var f := FileAccess.open(temp.path_join("slot_1_run.json"), FileAccess.WRITE)
			f.store_string(text)
			f.close()


func _stamp(label: String) -> void:
	var f: int = Engine.get_process_frames() - _start_frame
	var sec: float = float(f) / 60.0
	var pos_s: String = str(hero.position.round()) if is_instance_valid(hero) else "title"
	print("M351_TIMELINE [%02d:%05.2f | frame %4d] %s  pos=%s" % [int(sec) / 60, fmod(sec, 60.0), f, label, pos_s])


func _drive_vertical(x: float, y: float) -> void:
	for key: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(key)
	if x > 0.0:
		Input.action_press(&"move_right", clampf(x, 0.5, 1.0))
	elif x < 0.0:
		Input.action_press(&"move_left", clampf(-x, 0.5, 1.0))
	if y < 0.0:
		Input.action_press(&"move_up")
	elif y > 0.0:
		Input.action_press(&"move_down")


func _export_checkpoint(dest_path: String) -> void:
	if bad:
		return
	var saved_text: String = FileAccess.get_file_as_string(temp.path_join("slot_1_run.json"))
	if saved_text.is_empty():
		_error("no saved checkpoint to export")
		return
	DirAccess.make_dir_recursive_absolute(dest_path.get_base_dir())
	var f := FileAccess.open(dest_path, FileAccess.WRITE)
	if f == null:
		_error("cannot write export checkpoint " + dest_path)
		return
	f.store_string(saved_text)
	f.close()
	print("M351_EXPORTED_CHECKPOINT ", dest_path, " bytes=", saved_text.length())


func _route() -> void:
	_start_frame = Engine.get_process_frames()
	if not _prep_r3.is_empty():
		await _run_prep_r3()
		return
	if not _prep_shop.is_empty():
		await _run_prep_shop()
		return
	if _reforge_demo:
		await _run_reforge_demo()
		return
	await _run_crypt_showcase()


func _run_prep_r3() -> void:
	# 100% normal gameplay from Title -> r0 -> r1 (pick up Butterfly Blades!) -> r2 (climb) -> r3 entrance.
	await _hold(8)
	_press(KEY_ENTER)
	await _tick(5)
	game = app.dungeon
	if not is_instance_valid(game):
		_error("no run")
		return
	hero = game.level.player
	await _use(&"gadget") # Lantern in slot 2
	await _choice(1, 6)
	await _use(&"arch", "r1")
	await _fight(false, false)
	await _use(&"weapon") # Butterfly Blades in slot 1 (non-Homa!)
	await _choice(0, 6)
	await _use(&"arch", "r2")
	await _fight(false, false)
	await _use(&"arch", "r3")
	if bad:
		return
	# Pause -> Save & Return to Title so disk checkpoint is an exact normal-play r3 entrance save!
	_act(&"pause")
	await _tick(3)
	await _choice(2, 6)
	await _tick(6)
	_export_checkpoint(_prep_r3)


func _run_prep_shop() -> void:
	# Normal gameplay from Title -> r0..r10 (Shop) arriving with real earned coins (>100) and Butterfly Blades.
	speedrun = true
	await _hold(8)
	_press(KEY_ENTER)
	await _tick(5)
	game = app.dungeon
	if not is_instance_valid(game):
		_error("no run")
		return
	hero = game.level.player
	await _use(&"weapon") # Plum Fan
	await _choice(0, 6)
	await _use(&"gadget") # Lantern
	await _choice(1, 6)
	await _use(&"arch", "r1")
	await _fight(false, false)
	await _sweep()
	await _use(&"weapon") # Butterfly Blades
	await _choice(0, 6)
	for i: int in range(2, 11):
		if bad:
			return
		var id := "r%d" % i
		await _use(&"arch", id)
		if bad:
			return
		var room := game.run.room()
		if room.kind == Gen.SHOP:
			break
		if room.kind in [Gen.SHAFT, Gen.PAGODA_TOWER, Gen.AMBUSH]:
			await _fight(true, true)
			await _sweep()
		elif room.kind == Gen.ALTAR:
			if hero.state.hp < 95.0:
				await _use(&"heal")
			await _use(&"altar")
			await _choice(0, 6)
	if bad:
		return
	_act(&"pause")
	await _tick(3)
	await _choice(2, 6)
	await _tick(6)
	_export_checkpoint(_prep_shop)


func _go(x: float, y: float = 240) -> void:
	if bad:
		return
	for i: int in 700:
		if bad:
			return
		var p := hero.position
		var dx: float = x - p.x
		var dir := signf(dx) if absf(dx) > 4 else 0.0
		if hero.is_on_floor() and absf(dx) < 7 and absf(p.y - y) < 3:
			_drive(0)
			await _tick(5)
			return
		if hero.is_on_floor() and p.y < y - 3:
			if hero.position.y >= 220.0 and hero.position.y <= 228.0:
				# On a 16px stone dais (solid WORLD step): walk straight off toward target!
				_drive(dir)
				await _tick()
				continue
			_drive(0, true)
			_jump(true)
			await _tick()
			_jump(false)
		elif hero.is_on_floor() and p.y > y + 3:
			var to := _step_up(x, y)
			await _leap(to.x, to.y)
		else:
			var escaping: bool = false
			if speedrun and hero._can_dash():
				for foe: Enemy in game.level.foes:
					var gap := foe.position - p
					if foe.is_alive() and absf(gap.y) < 35 and gap.x * dir > 0 and gap.x * dir < 50:
						_drive(dir)
						_act(&"dash")
						escaping = true
						break
			if not escaping and not _danger(dir):
				if hero.is_on_floor() and hero.is_on_wall() and dir != 0.0:
					_drive(dir)
					_jump(true)
					await _tick(5)
					_jump(false)
					continue
				if hero.velocity.y >= 0:
					_jump(false)
				_drive(dir)
				_guard()
			await _tick()
	_error("blocked on route to " + str(Vector2(x, y)))


func _hop_over_spikes_to_slab() -> void:
	# Clean single-jump across spikes (x=296), hop onto carved stone dais (356..392, y=224), step onto solid slab (400..464, y=240).
	await _go(252.0, 240.0)
	_drive_vertical(1.0, 0.0)
	_jump(true)
	await _tick(14)
	_jump(false)
	for _s: int in 42:
		await _tick()
		_guard()
		if hero.is_on_floor() and hero.position.x >= 336.0:
			break
	# Hop cleanly over the 16px stone dais (356..392, y=224) onto the glowing solid cracked slab (432, 240)
	for _step: int in 65:
		var dir: float = 1.0 if hero.position.x < 430.0 else (-1.0 if hero.position.x > 438.0 else 0.0)
		_drive_vertical(dir, 0.0)
		if hero.is_on_floor() and hero.is_on_wall() and dir > 0.0:
			_jump(true)
			await _tick(6)
			_jump(false)
		else:
			await _tick()
		_guard()
		if hero.is_on_floor() and hero.position.x >= 424.0 and hero.position.x <= 442.0 and absf(hero.position.y - 240.0) <= 2.0:
			break
	_drive_vertical(0.0, 0.0)


func _fight_upper_gallery() -> void:
	# Fight live upper Archer & Bats in r3 (ignoring sealed crypt guard at Y=320 and distant east foes).
	for _t: int in 420:
		if bad:
			return
		var target: Enemy = null
		var best: float = INF
		for foe: Enemy in game.level.foes:
			if foe.is_alive() and foe.position.y < 250.0 and foe.position.x < 560.0:
				var dist: float = foe.position.distance_to(hero.position)
				if dist < best:
					best = dist
					target = foe
		if target == null:
			break
		var d: Vector2 = target.combat_center() - hero.combat_center()
		var face: float = signf(d.x) if absf(d.x) > 4.0 else 0.0
		if hero.is_on_floor() and d.y < -30.0:
			await _leap(clampf(target.position.x, 140.0, 420.0), target.position.y)
			continue
		_drive_vertical(face if absf(d.x) > 26.0 else 0.0, 0.0)
		if not _guard() and hero._action_available():
			if absf(d.x) <= 38.0 and absf(d.y) <= 28.0:
				_drive_vertical(face, 0.0)
				_act(&"attack")
			elif hero.state.gadget_cds[1] <= 0.0 and best < 220.0:
				_act(&"gadget_2")
		await _tick()
	_drive_vertical(0.0, 0.0)
	_jump(false)


func _run_crypt_showcase() -> void:
	# 34-42s continuous real-input take in r3 (BAMBOO_HALL, seed 7726) with Butterfly Blades & live AI!
	_stamp("title_screen_ready")
	await _hold(55)
	_press(KEY_ENTER) # Continue from normal-play r3 entrance checkpoint
	await _tick(6)
	game = app.dungeon
	if not is_instance_valid(game):
		_error("failed to continue into r3")
		return
	hero = game.level.player
	_stamp("entered_r3_with_" + String(hero.state.drawn_weapon()))
	await _hold(30)

	# 1. Iron chain #1 (x=122): grab, climb UP past y=176 terrace, climb ALL THE WAY DOWN to solid floor Y=240, walk right!
	await _go(122.0, 240.0)
	_stamp("grab_chain_climb_up")
	_drive_vertical(0.0, -1.0)
	for _u: int in 48:
		await _tick()
		if hero.position.y <= 148.0:
			break
	_drive_vertical(0.0, 0.0)
	await _hold(16)
	_stamp("climb_down_to_solid_floor")
	_drive_vertical(0.0, 1.0)
	for _d: int in 85:
		await _tick()
		if not hero.on_chain() and hero.is_on_floor() and hero.position.y >= 238.0:
			break
	await _tick(12) # Still holding Down on solid floor -> proves zero re-grab!
	if hero.on_chain():
		_error("stuck on chain bottom")
		return
	_stamp("detached_walking_right_without_jump")
	_drive_vertical(1.0, 0.0)
	for _w: int in 36:
		await _tick()
		_guard()
	_drive_vertical(0.0, 0.0)
	await _hold(16)

	# 2. Stand on one-way wooden terrace (y=176) right next to chain -> Hold Down then Jump to drop through!
	await _go(136.0, 176.0)
	await _hold(18)
	_stamp("one_way_platform_down_jump_drop")
	_drive_vertical(0.0, 1.0)
	await _tick(4)
	_jump(true)
	await _tick(2)
	_jump(false)
	_drive_vertical(0.0, 0.0)
	for _dr: int in 32:
		await _tick()
		if hero.is_on_floor() and hero.position.y >= 238.0:
			break
	await _hold(16)

	# 3. Clear nearby upper Archer & Bats with live combat, then drop onto stone dais -> cracked solid slab!
	_stamp("engage_upper_enemies")
	await _fight_upper_gallery()
	# Return cleanly to floor left of spikes if on a high ledge
	if hero.position.y < 235.0:
		await _go(210.0, 240.0)
	_stamp("approach_cracked_slab")
	await _hop_over_spikes_to_slab()
	await _hold(42) # Clear visual beat showing intact solid slab cracks + crypt glow below!
	_stamp("dive_slam_down_jump_non_homa")

	# 4. Real input: Jump -> midair Down + Jump Dive Slam with Butterfly Blades -> shatter slab into sunken crypt Y=320!
	_jump(true)
	await _tick(13)
	_jump(false)
	_drive_vertical(0.0, 1.0)
	await _tick(1)
	_jump(true)
	await _tick(2)
	_jump(false)
	_drive_vertical(0.0, 0.0)
	for _sl: int in 55:
		await _tick()
		if not game.level.slabs[0].intact and hero.is_on_floor() and hero.position.y >= 318.0:
			break
	if game.level.slabs[0].intact or hero.position.y < 316.0:
		_error("failed to breach slab into sunken crypt Y=320")
		return
	_stamp("inside_sunken_crypt_Y320")
	await _hold(24)

	# 5. Fight and defeat the live stunned Crypt Guard inside sunken crypt (Y=320)!
	var crypt_guard: Enemy = game.level.foes[0]
	for _atk: int in 260:
		if bad or not crypt_guard.is_alive():
			break
		var dx: float = crypt_guard.position.x - hero.position.x
		var dir: float = signf(dx) if absf(dx) > 20.0 else 0.0
		_drive_vertical(dir, 0.0)
		if not _guard() and hero._action_available() and absf(dx) <= 34.0:
			_drive_vertical(signf(dx), 0.0)
			_act(&"attack")
		await _tick()
	_drive_vertical(0.0, 0.0)
	await _hold(28)
	_stamp("crypt_guard_defeated")

	# 6. Walk horizontally across sunken crypt floor (Y=320) to claim Power Scroll at (508, 320)!
	await _go(508.0, 320.0)
	await _hold(18)
	_stamp("claim_crypt_scroll")
	_act(&"interact")
	await _tick(4)
	await _choice(0, 72) # Crimson Scroll (hold 1.2s so modal is crystal clear!)
	await _hold(30)

	# 7. Pause -> Save & Return to Title -> Continue Resume directly inside sunken crypt (Y=320)!
	_stamp("pause_save_return_title")
	_act(&"pause")
	await _tick(4)
	await _choice(2, 60)
	await _hold(78)
	if not app.title.visible or not app.title.can_continue():
		_error("title did not highlight continue after crypt save")
		return
	_stamp("resume_inside_crypt")
	_press(KEY_ENTER)
	await _tick(6)
	game = app.dungeon
	hero = game.level.player
	if game.level.slabs[0].intact or hero.position.y < 316.0:
		_error("resume lost crypt position or slab state")
		return
	await _hold(48)

	# 8. Walk left to crypt iron chain (x=432) and climb ALL THE WAY BACK UP to main floor Y=240!
	_stamp("climb_crypt_chain_return")
	await _go(432.0, 320.0)
	await _hold(12)
	_drive_vertical(0.0, -1.0)
	for _cu: int in 110:
		await _tick()
		if hero.position.y <= 228.0:
			_drive_vertical(1.0, -1.0)
		if hero.is_on_floor() and absf(hero.position.y - 240.0) <= 2.0 and hero.position.x >= 464.0:
			break
	_drive_vertical(0.0, 0.0)
	if hero.position.y > 243.0:
		_error("did not return to main floor Y=240")
		return
	_stamp("returned_to_main_floor_Y240")
	await _hold(30)

	# 9. Demonstrate alternate Dive Slam input (Down + Attack) with Butterfly Blades on main lane,
	# then clear the east-lane Bronze Sentinel & Nether Mage and advance to r4!
	_stamp("dive_slam_down_attack_demo")
	_jump(true)
	await _tick(12)
	_jump(false)
	_drive_vertical(0.0, 1.0)
	await _tick(1)
	_act(&"attack")
	await _tick(3)
	_drive_vertical(0.0, 0.0)
	for _land: int in 45:
		await _tick()
		if hero.is_on_floor() and hero._attack == null:
			break
	await _hold(16)
	_stamp("continue_east_lane_combat")
	await _fight(true, true)
	_stamp("east_lane_cleared_crossing_r4")
	await _use(&"arch", "r4")
	await _hold(54)
	_stamp("showcase_complete")


func _run_reforge_demo() -> void:
	# Supplementary ~16s continuous real-input take: Shop Reforge Furnace -> enter r9 -> live Frost + vs_Frost combat!
	_stamp("reforge_title_ready")
	await _hold(36)
	_press(KEY_ENTER)
	await _tick(6)
	game = app.dungeon
	if not is_instance_valid(game):
		_error("failed to continue into shop")
		return
	hero = game.level.player
	_stamp("entered_shop_coins_" + str(hero.state.coins))
	await _use(&"reforge")
	_stamp("opened_reforge_furnace")
	await _choice(0, 66) # Reforge main weapon (25 coins -> inflict_frost!)
	_stamp("reforged_weapon_" + str(hero.state.weapon_synergy_list(0)))
	if hero.state.coins >= hero.state.reforge_price():
		await _choice(2, 66) # Reforge Bomb (40 coins -> vs_frost!)
		_stamp("reforged_gadget_" + str(hero.state.gadget_synergy_list(0)))
	await _back()
	await _tick(10)
	# Cross door back into r9 (BAMBOO_HALL), frost the Mage with Butterfly Blades, then burst with vs_Frost Bomb!
	_stamp("cross_to_r9_live_combat")
	await _use(&"arch", "r9")
	await _tick(10)
	_drive_vertical(-1.0, 0.0)
	for _m: int in 54:
		await _tick()
		_guard()
		if hero.position.x <= 1118.0:
			break
	_drive_vertical(0.0, 0.0)
	_stamp("apply_reforged_frost_and_bomb")
	for _s: int in 36:
		_drive_vertical(-1.0, 0.0)
		if hero._action_available():
			_act(&"attack")
		await _tick()
	_drive_vertical(0.0, 0.0)
	_act(&"gadget_1")
	_stamp("cast_reforged_gadget_1")
	await _tick(54)
	for _c: int in 66:
		var mage_alive: bool = false
		for foe: Enemy in game.level.foes:
			if foe.is_alive() and foe.position.x > 800.0:
				mage_alive = true
				var dir: float = signf(foe.position.x - hero.position.x)
				_drive_vertical(dir if absf(foe.position.x - hero.position.x) > 26.0 else 0.0, 0.0)
				if not _guard() and hero._action_available() and absf(foe.position.x - hero.position.x) <= 42.0:
					_drive_vertical(dir, 0.0)
					_act(&"attack")
				break
		if not mage_alive:
			break
		await _tick()
	_drive_vertical(0.0, 0.0)
	await _hold(48)
	_stamp("reforge_demo_complete")
