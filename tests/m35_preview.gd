extends "res://tests/dungeon_preview.gd"
## Directed Vulkan Mobile captures for M3.5 craft overhaul:
## 3 sub-biomes, foreground depth + mist, chain climbing, universal Dive Slam
## slab breach, 3-color scrolls, status synergy bursts and Reforge Furnace.

const Synergy = preload("res://src/core/synergy_catalog.gd")
const BreakableFloor = preload("res://src/world/breakable_floor.gd")
const ClimbChain = preload("res://src/world/climb_chain.gd")


func _sequence() -> bool:
	app.layout_version = Gen.CURRENT
	app._select(1)
	game = app.dungeon
	run = game.run
	hero = game.level.player
	if run.map.layout != Gen.CURRENT:
		return false
	await _ticks(4)
	# Seed realistic mid-run build progression for HUD readability
	run.state.take_scroll(Synergy.CRIMSON)
	run.state.take_scroll(Synergy.CRIMSON)
	run.state.take_scroll(Synergy.CRIMSON)
	run.state.take_scroll(Synergy.NETHER)
	run.state.take_scroll(Synergy.NETHER)
	run.state.take_scroll(Synergy.WANGSHENG)
	run.state.equip_weapon(0, Weapons.MAIN_ID, 2, Weapons.CRUEL, [Synergy.COAT_OIL, Synergy.VS_BURN])
	run.state.equip_gadget(0, Gadgets.BOMB, [Synergy.INFLICT_FROST])
	run.state.equip_gadget(1, Gadgets.SEAL, [Synergy.INFLICT_BURN])
	run.state.coins = 148
	run.state.crystals = 24
	run.state.best_streak = 16
	run.state.streak = 16
	run.elapsed = 142.0
	for i: int in range(1, 10):
		run.visits["r%d" % i] = Run.Visit.new()

	# 1. Indoor Stone Crypt + God-Rays + Sconces + Hu Tao Homa Firelight (AMBUSH)
	var ambush_id: String = _room_of(Gen.AMBUSH)
	_move(ambush_id, Vector2(360.0, 239.0))
	run.visit().wave = 1
	run.visit().wave_left = 0.0
	game.level._spawn_to(mini(5, game.level.room.spawns.size()), false)
	for foe: Enemy in game.level.foes:
		foe.set_physics_process(false)
	if game.level.foes.size() >= 3:
		game.level.foes[0].position = Vector2(458.0, 239.0)
		game.level.foes[0].facing = -1.0
		game.level.foes[1].position = Vector2(236.0, 239.0)
		game.level.foes[1].facing = 1.0
		game.level.foes[2].position = Vector2(492.0, 168.0)
	hero.state.skill_left = 6.5
	hero.facing = 1.0
	hero._update_visuals()
	_position(Vector2(360.0, 239.0))
	await _ticks(6)
	await _m35_still("indoor-crypt")
	# Reset preview-only ambush wave state before leaving so later checkpoint validation stays clean.
	run.visits[ambush_id] = Run.Visit.new()

	# 2. Outdoor Depth: Foreground Parallax + Ground Mist + Stone Terrace + Iron Chain
	var hall_id: String = _room_of(Gen.BAMBOO_HALL)
	_move(hall_id, Vector2(192.0, 184.0))
	hero.state.skill_left = 0.0
	if not game.level.chains.is_empty():
		var chain: ClimbChain = game.level.chains[0]
		hero.position = Vector2(chain.global_position.x, chain.top_y + 52.0)
		hero._chain = chain
		hero.velocity = Vector2.ZERO
		hero._update_visuals()
		game.level._update_camera(0.0, true)
		game.level.camera.force_update_scroll()
	await _ticks(5)
	await _m35_still("outdoor-depth")

	# 3. Universal Aerial Dive Slam breaching Solid Cracked Stone Floor Slab into Sunken Crypt
	_move(hall_id, Vector2(374.0, 223.0))
	hero.state.equip_weapon(0, Weapons.BLADES, 2, Weapons.CRUEL, [Synergy.INFLICT_FROST, Synergy.VS_OIL])
	hero.refresh_equipment()
	if not game.level.slabs.is_empty():
		var slab: BreakableFloor = game.level.slabs[0]
		var cx: float = float(slab.rect.get_center().x)
		var crypt_y: float = float(game.level.room.bottom_floor())
		if game.level.foes.size() >= 1:
			game.level.foes[0].reset_training_state()
			game.level.foes[0].position = Vector2(cx + 8.0, crypt_y - 1.0)
			game.level.foes[0].facing = -1.0
		_position(Vector2(374.0, 223.0))
		await _ticks(5)
		await _m351_still("before-breach")
		_position(Vector2(cx, float(slab.rect.position.y) - 48.0))
		await _ticks(2) # Ensure airborne (not is_on_floor()) before initiating aerial Dive Slam
		hero.use_weapon(0, true)
		for _f: int in 24:
			await _ticks(1)
			if not slab.intact:
				break
		HitstopManager.clear()
		await _ticks(2)
		await _m35_still("slam-breach")
		await _m351_still("after-breach")
		# Wait until Hu Tao lands cleanly inside the sunken crypt at Y=320
		for _l: int in 45:
			HitstopManager.clear()
			await _ticks(1)
			if hero.is_on_floor() and hero.position.y >= crypt_y - 2.0:
				break
		await _ticks(22) # Let dive flames clear so the sunken crypt terrain, chain and scroll read crisply
		game.level._update_camera(0.0, true)
		game.level.camera.force_update_scroll()
		await _ticks(4)
		await _m351_still("inside-crypt")
		# Claim crypt scroll and perform a genuine cold reload from disk inside sunken crypt!
		_position(Vector2(508.0, crypt_y - 1.0))
		await _ticks(2)
		_interact(&"scroll")
		if game.menu.visible:
			game._choice(0)
		var ck_err: Error = game.checkpoint()
		var cold_run := Run.new()
		if ck_err == OK and cold_run.restore(SaveManager.playable_run(1)):
			run = cold_run
			game.run = run
			game._enter()
			hero = game.level.player
			_hold()
			game.level._update_camera(0.0, true)
			game.level.camera.force_update_scroll()
			await _ticks(5)
			await _m351_still("after-resume")
		else:
			printerr("M3.5.1 preview crypt cold reload failed err=", ck_err)
			_ok = false

	# 4. Synergy Build Showcase: Scroll HUD + Oil/Ignite/Burn/Frost/Blossom combat clash
	_move(hall_id, Vector2(468.0, 239.0))
	hero.state.equip_weapon(0, Weapons.MAIN_ID, 2, Weapons.CRUEL, [Synergy.COAT_OIL, Synergy.VS_BURN])
	hero.refresh_equipment()
	hero.state.skill_left = 7.0
	hero.set_health_fraction(0.46)
	hero.facing = 1.0
	_position(Vector2(468.0, 239.0))
	if game.level.foes.size() >= 4:
		var f0: Enemy = game.level.foes[0]
		var f1: Enemy = game.level.foes[4] if game.level.foes.size() > 4 else game.level.foes[1]
		var f2: Enemy = game.level.foes[5] if game.level.foes.size() > 5 else game.level.foes[2]
		f0.reset_training_state()
		f0.position = Vector2(534.0, 239.0)
		f0.facing = -1.0
		f0.apply_frost(hero)
		f0.apply_blossom(hero)
		f0.apply_blossom(hero)
		f1.reset_training_state()
		f1.position = Vector2(576.0, 239.0)
		f1.facing = -1.0
		f1.apply_oil(hero)
		f2.reset_training_state()
		f2.position = Vector2(612.0, 239.0)
		f2.facing = -1.0
		f2.apply_oil(hero)
		f1.apply_burn(hero) # Triggers dramatic Ignite explosion + Burning flames!
		f0._update_visuals()
		f1._update_visuals()
		f2._update_visuals()
	await _ticks(4)
	await _m35_still("synergy-build")

	# 5. Bonus UI checks: Scroll Choice Modal & Reforge Furnace in SHOP
	_move(hall_id, Vector2(184.0, 239.0))
	await _ticks(2)
	_interact(&"scroll")
	if game.menu.visible:
		await _m35_still("scroll-modal")
		game._choice(-1)
	var shop_id: String = _room_of(Gen.SHOP)
	_move(shop_id, Vector2(508.0, 239.0))
	await _ticks(2)
	_interact(&"reforge")
	if game.menu.visible:
		await _m35_still("reforge-modal")
		await _m351_still("reforge-synergy")
		game._choice(-1)
	return _ok


func _room_of(kind: String) -> String:
	var ids: Array[String] = run.map.rooms.keys()
	ids.sort()
	for id: String in ids:
		if run.map.rooms[id].kind == kind:
			return id
	return Gen.ENTRY


func _move(id: String, at: Vector2) -> void:
	HitstopManager.clear()
	run.current = id
	run.visits[id] = Run.Visit.new()
	run.combat = {}
	run.invulnerable = 0
	run.velocity = Vector2.ZERO
	run.position = at
	run.facing = 1.0
	run.state.dash_cd = 0
	run.state.parry_cd = 0
	game._enter()
	hero = game.level.player
	game.hud._notice_left = 0.0
	_hold()


func _position(at: Vector2) -> void:
	hero.position = at
	hero.velocity = Vector2.ZERO
	hero.snap_companion()
	game.level._update_camera(0.0, true)
	game.level.camera.force_update_scroll()


func _m35_still(label: String) -> void:
	game.hud._notice_left = 0.0
	await RenderingServer.frame_post_draw
	var raw: Image = get_viewport().get_texture().get_image()
	if raw.get_format() in [Image.FORMAT_RGBH, Image.FORMAT_RGBAH, Image.FORMAT_RGBF, Image.FORMAT_RGBAF]:
		raw.linear_to_srgb()
	raw.convert(Image.FORMAT_RGBA8)
	if raw.get_size() != get_window().size or raw.get_used_rect().size != raw.get_size():
		printerr("Incomplete M3.5 scene capture: ", label)
		_ok = false
		return
	var filename: String = "m35-" + label + ".png"
	if raw.save_png(output.path_join(filename)) != OK:
		_ok = false
	# Preserve M3.5 baseline PNGs in docs/showcase/ untouched for M3.5 vs M3.5.1 comparison.
	print("Captured M3.5 ", filename, " ", raw.get_size())
	_count += 1


func _m351_still(label: String) -> void:
	game.hud._notice_left = 0.0
	await RenderingServer.frame_post_draw
	var raw: Image = get_viewport().get_texture().get_image()
	if raw.get_format() in [Image.FORMAT_RGBH, Image.FORMAT_RGBAH, Image.FORMAT_RGBF, Image.FORMAT_RGBAF]:
		raw.linear_to_srgb()
	raw.convert(Image.FORMAT_RGBA8)
	if raw.get_size() != get_window().size or raw.get_used_rect().size != raw.get_size():
		printerr("Incomplete M3.5.1 scene capture: ", label)
		_ok = false
		return
	var filename: String = "m351-" + label + ".png"
	if raw.save_png(output.path_join(filename)) != OK:
		_ok = false
	var showcase_dir: String = ProjectSettings.globalize_path("res://docs/showcase/m351")
	DirAccess.make_dir_recursive_absolute(showcase_dir)
	if raw.save_png(showcase_dir.path_join(filename)) != OK:
		_ok = false
	print("Captured M3.5.1 ", filename, " ", raw.get_size())
	_count += 1
