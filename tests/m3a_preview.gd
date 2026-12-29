extends "res://tests/dungeon_preview.gd"
## Directed captures. Use the shipping scenes, combat functions, and menus.
## Seed, actor positions, cooldowns and challenge results are explicit fixtures.


func _sequence() -> bool:
	app.layout_version = Gen.CURRENT
	app._select(1)
	game = app.dungeon
	run = game.run
	hero = game.level.player
	if run.map.layout != Gen.CURRENT or run.map.rooms.size() != 15:
		return false
	await _ticks(4)
	run.state.take_relic(Relics.TRAIL)
	run.state.take_relic(Relics.FRENZY)
	run.state.equip_weapon(0,Weapons.MAIN_ID,1,Weapons.SWIFT)
	run.state.energy = 72
	run.state.best_streak = 18
	run.state.streak = 18
	run.elapsed = 154.0
	run.kills = 18
	run.defeated = [5,3,0,3,4,2,1]
	run.state.coins = 123
	run.state.crystals = 18
	for i: int in range(1,10):
		run.visits["r%d"%i] = Run.Visit.new()
	_move("r9",Vector2(115,239))
	await _ticks(4)
	await _still("hall-west")
	_position(Vector2(598,239))
	await _ticks(3)
	await _still("hall-centre")
	_position(Vector2(947,239))
	await _ticks(4)
	await _still("hall-east")
	_move("r5",Vector2(321,69))
	await _ticks(2)
	await _still("tower")
	_position(Vector2(245,-153))
	await _ticks(5)
	await _still("summit")
	_move("r7",Vector2(259,239))
	await _ticks(27)
	await _still("wave")
	_move("r1",Vector2(204,239))
	var guard := game.level.foes[0]
	guard.position.x = 254
	guard._attack_cooldown = 0
	guard.set_physics_process(true)
	await _ticks(10)
	if guard._windup_left<=0:
		printerr("Missing guard windup")
		_ok = false
	await _still("guard")
	_move("r1",Vector2(265,239))
	game.level.foes[0].position.x = 129
	var lantern := game.level.foes[2]
	lantern.position = Vector2(381,174)
	lantern._windup_left = 0.01
	lantern.set_physics_process(true)
	game.level.foes[1].position = Vector2(512,239)
	await _ticks(29)
	await _still("wisp")
	_move("r3",Vector2(210,175))
	game.level.foes[0].position.x = 112
	var archer := game.level.foes[1]
	archer._attack_cooldown = 0
	archer.set_physics_process(true)
	await _ticks(18)
	await _still("archer")
	var bat := game.level.foes[2]
	bat._attack_cooldown = 0
	bat.set_physics_process(true)
	archer.set_physics_process(false)
	archer._windup_left = 0
	archer._update_visuals()
	_position(Vector2(405,239))
	await _ticks(38)
	await _still("bat")
	_move("r3",Vector2(526,239))
	var mage := game.level.foes[5]
	var shield := game.level.foes[4]
	shield.position.x = 586
	mage.position.x = 653
	mage._attack_cooldown = 0
	mage.set_physics_process(true)
	await _ticks(19)
	await _still("mage")
	_move("r3",Vector2(528,239))
	shield = game.level.foes[4]
	shield.position = Vector2(576,239)
	await _ticks(4)
	hero.use_weapon(0)
	for i: int in 19:
		await _ticks(1)
		if shield.block_left > 0:
			break
	if shield.block_left <= 0 or shield.health < shield.maximum_hp:
		printerr("Shield failed to block")
		_ok = false
	await _still("shield")
	_move("r3",Vector2(438,239))
	hero.state.equip_weapon(0,Weapons.BLADES,2,Weapons.CRUEL)
	hero.refresh_equipment()
	shield = game.level.foes[4]
	shield.position = Vector2(486,239)
	await _ticks(3)
	hero.begin_dash()
	await _ticks(14)
	hero.facing = -1
	if not hero.use_weapon(0):
		printerr("Dual blades did not start: ",hero.position,hero._dash_left)
		_ok = false
	for i: int in 24:
		await _ticks(1)
		if shield.health < shield.maximum_hp - 10:
			break
	if shield.health >= shield.maximum_hp - 10:
		printerr("Back attack missed ",hero.position," vs ",shield.position," HP ",shield.health," facing ",hero.facing," / ",shield.facing)
		_ok = false
	await _still("behind")
	await _drops()
	await _rewards()
	return _ok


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
	game.level._update_camera(0,true)
	game.level.camera.force_update_scroll()


func _drops() -> void:
	_move("r14",Vector2(309,239))
	var elite := game.level.foes[0]
	elite.position = Vector2(433,239)
	elite._windup_left = 0.39
	elite._update_visuals()
	await _ticks(3)
	await _still("golem")
	_position(Vector2(252,239))
	elite.receive_player_hit(500,Vector2.ZERO,true,hero)
	HitstopManager.clear()
	await _ticks(21)
	await _still("burst")
	_position(Vector2(254,239))
	await _ticks(58)
	await _still("coins")
	_position(Vector2(328,239))
	await _ticks(5)
	await _still("magnet")
	_position(Vector2(431,239))
	await _ticks(43)
	if not game.level.pickups.is_empty() or game.last_save != OK or run.elite_crystals != 6:
		printerr("Remaining pickups / checkpoint error: ",game.level.pickups.size()," / ",game.last_save)
		_ok = false
	_interact(&"spoils")
	await _still("refine")
	game._choice(-1)


func _rewards() -> void:
	_move("r4",Vector2(283,239))
	await _ticks(2)
	_interact(&"altar")
	await _still("altar")
	game._choice(-1)
	# The review state leaves two live encounters. Build the cleared rooms
	# from their own rosters so red dots, check marks and the report agree.
	run.defeated.fill(0)
	run.kills = 0
	for id: String in ["r1","r2","r3","r5","r6","r7","r14"]:
		_move(id,Vector2(48,239))
		var roster := game.level
		if not roster.room.waves.is_empty():
			run.visit().wave = roster.room.waves.size()-1
			run.visit().wave_left = 0
			roster._spawn_to(roster.room.spawns.size(),false)
		for enemy: Enemy in roster.foes:
			enemy.health = 0
			run.count_kill(enemy.kind)
		roster.capture()
	run.arrival = 274.0
	run.elapsed = 280.0
	run.state.best_streak = 27
	run.state.streak = 27
	run.poems.assign(["moon_ferry","bamboo_guest","sea_lights"])
	for i: int in [10,12,13]:
		run.visits["r%d"%i] = Run.Visit.new()
	run.visits["r3"].cracks = 2
	_move("r11",Vector2(269,239))
	await _ticks(3)
	await _still("vaults")
	_interact(&"vault_speed")
	await _still("speed")
	game._choice(-1)
	_interact(&"vault_chain")
	await _still("chain")
	game._choice(1)
	game._choice(-1)
	game._prepare(&"map")
	game.menu.atlas(run)
	await _still("atlas")
	game._choice(-1)
	var window := get_window()
	var size: Vector2i = window.size
	window.size = Vector2i(1600,720)
	await get_tree().process_frame
	await get_tree().process_frame
	game._show_touch(true)
	await _ticks(6)
	await _still("wide-touch")
	game.pause_run()
	for i: int in 60:
		if not game.level.touch.visible:
			break
		await get_tree().process_frame
	await _still("wide-modal")
	if game.level.touch.visible or game.level.touch.is_processing_input():
		printerr("Incomplete fading: ",game.level.touch.visible," input=",game.level.touch.is_processing_input()," alpha=",game.level.touch.modulate.a)
		_ok = false
	game._choice(-1)
	game._show_touch(false)
	window.size = size
	await get_tree().process_frame
	await _ticks(2)
	_interact(&"finish")
	game._choice(0)
	await _still("result")
	if game.last_save != OK or not game.cleared:
		printerr("Failed to settle: ",game.last_save,game.cleared)
		_ok = false


func _still(label: String) -> void:
	game.hud._notice_left = 0
	await RenderingServer.frame_post_draw
	var raw := get_viewport().get_texture().get_image()
	if raw.get_format() in [Image.FORMAT_RGBH,Image.FORMAT_RGBAH,Image.FORMAT_RGBF,Image.FORMAT_RGBAF]:
		raw.linear_to_srgb()
	raw.convert(Image.FORMAT_RGBA8)
	if raw.get_size() != get_window().size or raw.get_used_rect().size != raw.get_size():
		printerr("Incomplete night scene: ",label)
		_ok = false
	if raw.save_png(output.path_join("m3a-"+label+".png")) != OK:
		_ok = false
	_count += 1
