extends "res://tests/m2_suite.gd"
## M3.5.1 P1 sunken crypt, iron chain detachment, one-way platform drop priority,
## all 5 weapons x 2 real Dive Slam inputs (keyboard, gamepad, F9 touch) & reachability.

const C = preload("res://src/core/combat_constants.gd")
const Layers = preload("res://src/core/collision_layers.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const ClimbChain = preload("res://src/world/climb_chain.gd")
const BreakableFloor = preload("res://src/world/breakable_floor.gd")
const Controls = preload("res://src/ui/touch_controls.gd")
const UiType = preload("res://src/ui/ui_type.gd")

var trip: Run
var game: Builder
var screen: SubViewport


func exercise() -> bool:
	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.world_2d = World2D.new()
	add_child(screen)
	await _all_weapons_real_dive_inputs()
	await _gamepad_and_touch_dive_inputs()
	await _chain_detachment_and_one_way_priority()
	await _sunken_crypt_full_route_and_reload()
	_reachability_100_seeds_and_negative()
	return true


func _enter(id: String = "r3", value: int = 7726) -> void:
	if is_instance_valid(game):
		game.free()
	_release_all()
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
	_freeze_foes()


func _freeze_foes() -> void:
	for foe: Enemy in game.level.foes:
		foe.set_physics_process(false)


func _release_all() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"attack", &"parry", &"dash"]:
		if Input.is_action_pressed(action):
			Input.action_release(action)
	InputRouter.clear()


func _press_action(action: StringName) -> void:
	Input.action_press(action)
	InputRouter.buffer_action(action)


func _release_action(action: StringName) -> void:
	Input.action_release(action)


func _all_weapons_real_dive_inputs() -> void:
	_enter("r3")
	var hero := game.level.player
	# Test ALL 5 main weapons x BOTH real input combos (Down+Jump AND Down+Attack)
	for id: StringName in Weapons.MAINS:
		for combo: String in ["down_jump", "down_attack"]:
			_release_all()
			HitstopManager.clear()
			hero.state.equip_weapon(0, id)
			hero.state.equip_weapon(1, Weapons.OFF_ID)
			hero.refresh_equipment()
			hero.position = Vector2(200.0, 239.0)
			hero.velocity = Vector2.ZERO
			await _ticks(3)
			# Jump naturally into midair
			_press_action(&"jump")
			await _ticks(10)
			_release_action(&"jump")
			await _ticks(2)
			_check(not hero.is_on_floor() and not hero._air_jump_used, "%s %s airborne cleanly before dive" % [id, combo])
			# Hold Down first, then press Jump or Attack
			Input.action_press(&"move_down")
			await _ticks(2)
			var trigger: StringName = &"jump" if combo == "down_jump" else &"attack"
			_press_action(trigger)
			await _ticks(2)
			var started_dive: bool = hero._is_dive and hero._attack != null
			var expected_active: int = Frames.get_dive().active if id == Weapons.MAIN_ID else 5
			_check(started_dive and hero._attack.active == expected_active,
				"%s real %s starts dive (active=%d)" % [id, combo, expected_active])
			_check(not hero._air_jump_used, "%s real %s does not consume double jump" % [id, combo])
			# Keep holding trigger on next frame -> must NOT re-trigger or break
			await _ticks(2)
			_release_action(trigger)
			_release_action(&"move_down")
			var ground_swings_after: int = 0
			var finished: bool = false
			for _f: int in 60:
				await _ticks(1)
				if hero._attack != null and not hero._is_dive:
					ground_swings_after += 1
				if hero.is_on_floor() and hero._attack == null:
					finished = true
					break
			await _ticks(4)
			if hero._attack != null and not hero._is_dive:
				ground_swings_after += 1
			_check(finished and ground_swings_after == 0,
				"%s real %s lands cleanly once without chaining ground attack" % [id, combo])

	# Swap hands (X): slot 0 = Umbrella, slot 1 = Blades -> Umbrella slot parries, main slot dives!
	_release_all()
	hero.state.equip_weapon(0, Weapons.BLADES)
	hero.state.equip_weapon(1, Weapons.OFF_ID)
	hero.refresh_equipment()
	hero.position = Vector2(200.0, 239.0)
	hero.velocity = Vector2.ZERO
	await _ticks(2)
	_press_action(&"swap_weapons")
	await _ticks(2)
	_release_action(&"swap_weapons")
	_check(hero.state.weapon_slots == [Weapons.OFF_ID, Weapons.BLADES] and hero._main_weapon_slot() == 1,
		"X swap puts Umbrella in slot 0 and Blades in slot 1")
	# Midair + Down + Attack (slot 0 = Umbrella) -> must Parry, NEVER dive!
	_press_action(&"jump")
	await _ticks(10)
	_release_action(&"jump")
	Input.action_press(&"move_down")
	_press_action(&"attack")
	await _ticks(2)
	_check(hero.parry_active() and not hero._is_dive, "swapped Umbrella slot on Down+Attack parries instead of diving")
	_release_action(&"attack")
	_release_action(&"move_down")
	for _w: int in 35:
		await _ticks(1)
		if hero.is_on_floor() and hero._parry_left <= 0.0:
			break
	# Midair + Down + Jump after swap -> dives with actual main slot 1 (Blades)!
	_press_action(&"jump")
	await _ticks(10)
	_release_action(&"jump")
	Input.action_press(&"move_down")
	_press_action(&"jump")
	await _ticks(2)
	_check(hero._is_dive and hero._weapon.id == Weapons.BLADES, "swapped Down+Jump dives with actual main weapon slot 1")
	_release_action(&"jump")
	_release_action(&"move_down")
	for _w2: int in 45:
		await _ticks(1)
		if hero.is_on_floor() and hero._attack == null:
			break
	# Midair + Down + Parry key (slot 1 = Blades) -> dives with slot 1!
	_press_action(&"jump")
	await _ticks(10)
	_release_action(&"jump")
	Input.action_press(&"move_down")
	_press_action(&"parry")
	await _ticks(2)
	_check(hero._is_dive and hero._weapon.id == Weapons.BLADES, "swapped Down+Slot2 key dives with Blades")
	_release_all()


func _gamepad_and_touch_dive_inputs() -> void:
	_enter("r3")
	var hero := game.level.player
	hero.state.equip_weapon(0, Weapons.SCYTHE)
	hero.refresh_equipment()
	hero.position = Vector2(200.0, 239.0)
	await _ticks(2)
	# 1. Simulated Gamepad (Down stick + A button in midair, routed through root viewport -> InputRouter)
	var btn_a := InputEventJoypadButton.new()
	btn_a.button_index = JOY_BUTTON_A
	btn_a.pressed = true
	get_viewport().push_input(btn_a, true)
	await _ticks(10)
	btn_a.pressed = false
	get_viewport().push_input(btn_a, true)
	Input.action_press(&"move_down")
	var down_axis := InputEventJoypadMotion.new()
	down_axis.axis = JOY_AXIS_LEFT_Y
	down_axis.axis_value = 1.0
	get_viewport().push_input(down_axis, true)
	await _ticks(1)
	btn_a.pressed = true
	get_viewport().push_input(btn_a, true)
	await _ticks(2)
	_check(hero._is_dive and hero._weapon.id == Weapons.SCYTHE and InputRouter.active_device == &"gamepad",
		"simulated gamepad Down+A triggers Scythe Dive Slam")
	btn_a.pressed = false
	get_viewport().push_input(btn_a, true)
	down_axis.axis_value = 0.0
	get_viewport().push_input(down_axis, true)
	_release_all()
	for _w: int in 45:
		await _ticks(1)
		if hero.is_on_floor() and hero._attack == null:
			break

	# 2. Simulated F9 Touch Controls (virtual joystick dragged down + tap Attack/Jump)
	game._show_touch(true)
	await _ticks(2)
	var touch: Controls = game.level.touch
	var safe: Rect2 = UiType.safe_rect(screen)
	var k: float = touch._layout_scale(safe)
	var jump_pos: Vector2 = touch._button_center(1, safe, k)
	var atk_pos: Vector2 = touch._button_center(0, safe, k)
	var stick_home: Vector2 = Vector2(safe.position.x + 145.0 * k, safe.end.y - 117.0 * k)
	# Jump via touch button
	var t_jump := InputEventScreenTouch.new()
	t_jump.index = 1
	t_jump.position = jump_pos
	t_jump.pressed = true
	screen.push_input(t_jump, true)
	await _ticks(10)
	t_jump.pressed = false
	screen.push_input(t_jump, true)
	# Drag virtual joystick downward
	var t_stick := InputEventScreenTouch.new()
	t_stick.index = 0
	t_stick.position = stick_home
	t_stick.pressed = true
	screen.push_input(t_stick, true)
	var t_drag := InputEventScreenDrag.new()
	t_drag.index = 0
	t_drag.position = stick_home + Vector2(0.0, Controls.JOYSTICK_RADIUS * k)
	screen.push_input(t_drag, true)
	await _ticks(2)
	# Tap Attack button while holding joystick down
	var t_atk := InputEventScreenTouch.new()
	t_atk.index = 2
	t_atk.position = atk_pos
	t_atk.pressed = true
	screen.push_input(t_atk, true)
	await _ticks(2)
	_check(hero._is_dive and hero._weapon.id == Weapons.SCYTHE and InputRouter.active_device == &"touch",
		"simulated F9 touch joystick-down + attack triggers Dive Slam")
	t_atk.pressed = false
	screen.push_input(t_atk, true)
	t_stick.pressed = false
	screen.push_input(t_stick, true)
	game._show_touch(false)
	_release_all()


func _chain_detachment_and_one_way_priority() -> void:
	_enter("r3")
	var hero := game.level.player
	var chain: ClimbChain = game.level.chains[0] # x=122, top=128, bottom=236 (passes one-way platform y=176)
	# 1. Grab from ground with Up, climb past mid one-way platform (y=176), then climb all the way down to Y=240
	hero.position = Vector2(chain.global_position.x, 239.0)
	hero.velocity = Vector2.ZERO
	await _ticks(2)
	Input.action_press(&"move_up")
	await _ticks(35)
	Input.action_release(&"move_up")
	_check(hero.on_chain() and hero.position.y < 165.0, "climbs upward past mid one-way terrace smoothly")
	# Now climb DOWN through mid one-way platform (y=176) all the way to solid ground (Y=240)
	Input.action_press(&"move_down")
	var detached_at_bottom: bool = false
	for _i: int in 80:
		await _ticks(1)
		if not hero.on_chain() and hero.position.y >= 228.0:
			detached_at_bottom = true
			break
	_check(detached_at_bottom, "climbing down through mid platform reaches bottom and detaches automatically")
	# Keep holding Down on solid ground -> must NOT re-grab chain!
	await _ticks(10)
	_check(not hero.on_chain() and hero.is_on_floor(), "holding Down on solid floor does not re-grab chain")
	# Walk Right immediately WITHOUT jumping or releasing Down first
	var x_before_walk: float = hero.position.x
	Input.action_press(&"move_right")
	await _ticks(16)
	Input.action_release(&"move_right")
	Input.action_release(&"move_down")
	_check(not hero.on_chain() and hero.position.x > x_before_walk + 30.0,
		"can walk right immediately after chain bottom detachment without jumping")

	# 2. On chain: Right+Jump leaps off, Attack detaches & swings, Dash detaches & dashes, Hurt detaches
	await _ticks(15)
	hero.position = Vector2(chain.global_position.x, 200.0)
	Input.action_press(&"move_up")
	await _ticks(4)
	Input.action_release(&"move_up")
	_check(hero.on_chain(), "re-grabs chain cleanly after releasing Down")
	Input.action_press(&"move_right")
	_press_action(&"jump")
	await _ticks(2)
	_check(not hero.on_chain() and hero.velocity.x > 80.0 and hero.velocity.y < -200.0,
		"Right+Jump on chain leaps rightward cleanly")
	_release_all()
	await _ticks(20)
	# Attack from chain
	hero.position = Vector2(chain.global_position.x, 200.0)
	Input.action_press(&"move_up")
	await _ticks(4)
	Input.action_release(&"move_up")
	_press_action(&"attack")
	await _ticks(2)
	_check(not hero.on_chain() and hero._attack != null, "Attack detaches from chain and swings")
	_release_all()
	await _ticks(25)
	# Dash from chain
	hero.position = Vector2(chain.global_position.x, 200.0)
	Input.action_press(&"move_up")
	await _ticks(4)
	Input.action_release(&"move_up")
	_press_action(&"dash")
	await _ticks(2)
	_check(not hero.on_chain() and hero._dash_left > 0.0 and hero.state.dash_cd > 0.0,
		"Dash detaches from chain with normal cooldown")
	_release_all()
	await _ticks(35)
	# Hurt detaches from chain cleanly
	hero.position = Vector2(chain.global_position.x, 200.0)
	Input.action_press(&"move_up")
	await _ticks(4)
	Input.action_release(&"move_up")
	hero.receive_enemy_attack(5.0, game.level.foes[0], hero.position + Vector2.RIGHT, false)
	HitstopManager.clear()
	_check(not hero.on_chain() and hero._hurt_left > 0.0, "damage detaches cleanly from chain without stuck lock")
	_release_all()
	await _ticks(25)

	# 3. Standing on one-way wooden platform RIGHT NEXT TO CHAIN: hold Down first, then press Jump -> drops through!
	hero.position = Vector2(chain.global_position.x + 2.0, 175.0)
	hero.velocity = Vector2.ZERO
	await _ticks(4)
	_check(hero.is_on_floor() and hero._on_one_way_platform(), "standing on one-way wooden platform beside chain")
	Input.action_press(&"move_down")
	await _ticks(4) # Hold Down first (4 frames = 67ms)
	_check(not hero.on_chain(), "holding Down briefly on one-way platform does not steal input into chain grab")
	_press_action(&"jump")
	await _ticks(2)
	_check(not hero.on_chain() and not hero._is_dive and hero.velocity.y > 0.0,
		"Down+Jump on one-way platform beside chain drops through (no grab, no upward jump, no slam)")
	_release_all()
	await _ticks(14)
	_check(hero.position.y > 195.0, "actually dropped cleanly below y=176 wooden platform")

	# 4. Standing on INTACT solid cracked floor slab (400..464, Y=240): Down+Jump CANNOT bypass/drop through!
	var slab: BreakableFloor = game.level.slabs[0]
	hero.position = Vector2(slab.rect.get_center().x, 239.0)
	hero.velocity = Vector2.ZERO
	await _ticks(3)
	_check(hero.is_on_floor() and not hero._on_one_way_platform() and slab.collision_layer == Layers.WORLD,
		"intact cracked floor slab is solid WORLD floor")
	Input.action_press(&"move_down")
	await _ticks(2)
	_press_action(&"jump")
	await _ticks(4)
	_release_all()
	_check(slab.intact and hero.position.y < 238.0,
		"Down+Jump on intact solid slab jumps upward and cannot drop through sealed crypt")


func _sunken_crypt_full_route_and_reload() -> void:
	_enter("r3")
	var hero := game.level.player
	var slab: BreakableFloor = game.level.slabs[0]
	var crypt_chain: ClimbChain = null
	for ch: ClimbChain in game.level.chains:
		if ch.requires_slab == 0:
			crypt_chain = ch
			break
	_check(crypt_chain != null and not crypt_chain.can_grab(Vector2(crypt_chain.global_position.x, 239.0), []),
		"crypt return chain is gated until slab 0 is breached")
	# Equip non-Homa weapon (Butterfly Blades)
	hero.state.equip_weapon(0, Weapons.BLADES)
	hero.refresh_equipment()
	# Place a second guard behind solid subterranean bedrock wall to verify wall-LOS check!
	var crypt_guard: Enemy = game.level.foes[0]
	var shielded_foe: Enemy = game.level.foes[4]
	_check(is_equal_approx(crypt_guard.position.y, float(Gen.CRYPT_Y - 1)),
		"crypt guard spawns natively inside sunken crypt at Y=319")
	shielded_foe.reset_training_state()
	shielded_foe.position = Vector2(300.0, float(Gen.CRYPT_Y - 1)) # behind solid masonry at x<352
	var guard_hp0: float = crypt_guard.health
	var shielded_hp0: float = shielded_foe.health

	var slab_meta: Dictionary = {"count": 0, "hitstop": false}
	slab.shattered.connect(func(_idx: int) -> void:
		slab_meta["count"] = int(slab_meta["count"]) + 1
		if HitstopManager.frozen():
			var rem_us: int = HitstopManager._freeze_until - HitstopManager.PlayClock.usec()
			slab_meta["hitstop"] = rem_us >= 50000 and rem_us <= 62000
	)
	# Stand on solid slab -> Jump -> real Down+Jump Dive Slam with Butterfly Blades!
	hero.position = Vector2(slab.rect.get_center().x, 239.0)
	hero.velocity = Vector2.ZERO
	await _ticks(2)
	_press_action(&"jump")
	await _ticks(12)
	_release_action(&"jump")
	Input.action_press(&"move_down")
	_press_action(&"jump")
	await _ticks(2)
	_release_all()
	for _f: int in 45:
		if not slab.intact and HitstopManager.frozen():
			HitstopManager.clear()
		await _ticks(1)
		if not slab.intact and hero.is_on_floor() and hero.position.y >= float(Gen.CRYPT_Y) - 2.0:
			break
	HitstopManager.clear()
	_check(not slab.intact and slab.collision_layer == 0 and 0 in trip.visit().broken_slabs and int(slab_meta["count"]) == 1,
		"real Down+Jump Dive Slam shatters solid slab 0 once and records broken_slabs")
	_check(bool(slab_meta["hitstop"]) and is_equal_approx(C.HEAVY_HITSTOP, 0.065),
		"slab break uses 60ms hitstop while heavy hit remains 65ms")
	_check(crypt_guard.health < guard_hp0 and crypt_guard.stun_left > 0.5,
		"shockwave damages and stuns crypt guard directly underneath")
	_check(is_equal_approx(shielded_foe.health, shielded_hp0) and shielded_foe.stun_left <= 0.0,
		"shockwave line-of-sight does not penetrate unrelated solid walls")
	_check(hero.is_on_floor() and absf(hero.position.y - float(Gen.CRYPT_Y)) <= 1.0,
		"Hu Tao stands stably on true sunken crypt floor Y=320 (>240)")
	# Verify camera bounds cover Y=320 with zero void and HUD does not occlude feet
	game.level._update_camera(0.0, true)
	game.level.camera.force_update_scroll()
	var feet_screen_y: float = (hero.get_global_transform_with_canvas() * Vector2.ZERO).y
	_check(game.level.camera.limit_bottom == game.level.room.bounds().end.y and feet_screen_y < 630.0,
		"sunken crypt camera shows zero void and feet (%.1f) stay above bottom HUD" % feet_screen_y)

	# Defeat the stunned crypt guard at (436, 319) with real attacks, then walk right to Scroll pedestal (508, 320)
	hero.facing = 1.0
	for _atk: int in 20:
		if not crypt_guard.is_alive():
			break
		if hero._action_available():
			_press_action(&"attack")
		await _ticks(2)
		_release_action(&"attack")
		HitstopManager.clear()
		await _ticks(6)
	_check(not crypt_guard.is_alive(), "crypt guard defeated inside sunken crypt")
	Input.action_press(&"move_right")
	for _w: int in 50:
		await _ticks(1)
		if hero.position.x >= 502.0:
			break
	Input.action_release(&"move_right")
	_check(hero.position.x >= 496.0 and absf(hero.position.y - float(Gen.CRYPT_Y)) <= 1.0,
		"walked horizontally inside sunken crypt to Scroll pedestal (508, 320)")
	_check(game.interact() and game.menu.visible and game.menu.options.size() == 3,
		"crypt Power Scroll pedestal opens 3-color modal")
	game._choice(0) # Choose Crimson
	_check(trip.state.scrolls[Synergy.CRIMSON] == 2, "crypt Power Scroll claimed")

	# Checkpoint + COLD RELOAD inside sunken crypt!
	_check(game.checkpoint() == OK, "checkpoint inside sunken crypt succeeds")
	var cold := Run.new()
	_check(cold.restore(SaveManager.playable_run(2)), "cold reload restores sunken crypt run from disk")
	trip = cold
	game.run = trip
	game._enter()
	_freeze_foes()
	hero = game.level.player
	await _ticks(3)
	_check(not game.level.slabs[0].intact and absf(hero.position.y - float(Gen.CRYPT_Y)) <= 1.5,
		"cold reload keeps slab open and Hu Tao inside sunken crypt Y=320")
	var scroll_used: bool = false
	for p: Stage.Point in game.level.points:
		if p.type == &"scroll":
			scroll_used = p.used
	_check(scroll_used, "claimed crypt scroll does not respawn after cold reload")

	# Walk left to crypt return chain (x=432) and climb ALL THE WAY BACK UP to main floor Y=240!
	Input.action_press(&"move_left")
	for _wl: int in 55:
		await _ticks(1)
		if hero.position.x <= 436.0:
			break
	Input.action_release(&"move_left")
	Input.action_press(&"move_up")
	var climbed_out: bool = false
	for _cu: int in 110:
		await _ticks(1)
		if hero.position.y <= 228.0:
			Input.action_press(&"move_right")
		if hero.is_on_floor() and absf(hero.position.y - float(Gen.FLOOR_Y)) <= 1.5 and hero.position.x >= 464.0:
			climbed_out = true
			break
	_release_all()
	_check(climbed_out, "climbs back out of sunken crypt via iron chain onto main floor Y=240")

	# Leave room (r3 -> r2) and re-enter (r2 -> r3): slab stays open!
	_check(trip.travel("r2") and trip.travel("r3"), "travels out of r3 and back into r3")
	game._enter()
	_freeze_foes()
	_check(not game.level.slabs[0].intact and game.level.slabs[0].collision_layer == 0,
		"breached slab opening persists after leaving and re-entering room")


func _reachability_100_seeds_and_negative() -> void:
	var gen := Gen.new()
	var intact_ok: bool = true
	var broken_ok: bool = true
	var crypt_rooms: int = 0
	for i: int in 100:
		var s: int = 7726 + i * 97
		gen.generate(s, Gen.CURRENT)
		if not gen.valid():
			intact_ok = false
			break
		for area: Gen.Room in gen.rooms.values():
			if not area.crypts.is_empty():
				crypt_rooms += 1
				# Intact: main route valid, crypt sealed
				intact_ok = intact_ok and Gen.valid_jumps(area, [])
				# Broken slab 0: slab excluded from safe_surfaces, crypt reachable AND returnable
				var surfs := Gen.safe_surfaces(area, [0])
				for surf: Rect2i in surfs:
					if surf == area.slabs[0]:
						broken_ok = false
				broken_ok = broken_ok and Gen.valid_jumps(area, [0])
	_check(intact_ok and broken_ok and crypt_rooms >= 400,
		"100 Layout v3 seeds pass intact & broken-slab directed reachability (%d crypt rooms)" % crypt_rooms)

	# NEGATIVE TEST: cut off the ONLY return path from a deep crypt -> verifier MUST fail with diagnostic!
	gen.generate(7726, Gen.CURRENT)
	var trapped: Gen.Room = gen.rooms["r3"]
	# Deepen crypt to Y=348 (still inside valid bounds <=352, rise+lip=124 > double-jump reach) and remove return chain & steps!
	trapped.crypts[0] = Rect2i(352, 256, 192, 92) # floor at Y=348
	trapped.chains.clear()
	trapped.steps.clear()
	var diag: String = Gen.valid_jumps_diag(trapped, [0])
	_check(not Gen.valid_room_states(trapped) and diag.contains("no_return_to") and diag.contains("r3"),
		"negative reachability test catches severed return path (%s)" % diag)
