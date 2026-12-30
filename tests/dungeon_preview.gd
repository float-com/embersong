extends Node
## Deterministic cutaways from the actual application, captured through
## the Mobile renderer. Camera, materials and HUD are production nodes.

const App = preload("res://src/world/embersong.gd")
const Scene = preload("res://src/world/embersong.tscn")
const Run = preload("res://src/core/dungeon_run.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Builder = preload("res://src/world/dungeon_builder.gd")
const Stage = preload("res://src/world/dungeon_room.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Player = preload("res://src/entities/player/player_controller.gd")
const Relics = preload("res://src/core/relic_catalog.gd")

var app: App
var game: Builder
var run: Run
var hero: Player
var output: String
var focus: Dictionary[String,Vector2i] = {}
var _ok: bool = true
var _count: int = 0


func capture(directory: String) -> bool:
	output = directory
	var original: String = SaveManager.get_save_directory()
	var scratch := OS.get_temp_dir().path_join("embersong-m2-preview-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(scratch) != OK:
		return false
	SaveManager.configure_directory(scratch)
	app = Scene.instantiate() as App
	app.layout_version = App.Generator.LEGACY
	app.expedition_version = Run.LEGACY_V2
	app.fixed_seed = "7726"
	add_child(app)
	var complete: bool = await _sequence()
	get_tree().paused = false
	app.free()
	HitstopManager.clear()
	InputRouter.clear()
	SaveManager.configure_directory(original)
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	DirAccess.remove_absolute(scratch)
	print("Wuwang GPU captures: ", _count, " -> ", directory, " ", "OK" if _ok and complete else "FAILED")
	return _ok and complete


func _sequence() -> bool:
	await _ticks(4)
	await _snap("title")
	app._select(1)
	game = app.dungeon
	run = game.run
	hero = game.level.player
	await _ticks(7)
	await _snap("start")
	_interact(&"weapon")
	await _snap("compare")
	game._choice(0)
	_interact(&"poem")
	await _snap("poem")
	game._choice(0)
	_interact(&"gadget")
	await _snap("gadget")
	game._choice(1)
	# Take the actual doorway, save through the pause menu, then continue.
	_interact(&"arch")
	await get_tree().process_frame
	await _ticks(2)
	if run.room().kind != Gen.BAMBOO or game.last_save != OK:
		return false
	hero = game.level.player
	hero.position = Vector2(147,240)
	hero.snap_companion()
	await _ticks(4)
	await _snap("bamboo")
	game.pause_run()
	await _snap("pause")
	game._choice(2)
	await get_tree().process_frame
	await _ticks(2)
	if not app.title.visible or not app.title.can_continue():
		return false
	await _snap("resume")
	app._select(0)
	game = app.dungeon
	run = game.run
	hero = game.level.player
	if run.room().kind != Gen.BAMBOO or run.state.weapon_slots[0] != Weapons.FAN:
		return false
	_hold()
	InputRouter.buffer_action(&"toggle_touch")
	await _ticks(3)
	await _snap("touch")
	InputRouter.buffer_action(&"toggle_touch")
	await _ticks(2)
	await _weapons()
	await _tour()
	return true


func _weapons() -> void:
	for id: StringName in Weapons.MAINS:
		run.state.weapon_slots = [id,Weapons.OFF_ID]
		run.state.drawn_slot = 0
		run.state.hp = 0.45 * run.state.max_hp if id == Weapons.MAIN_ID else run.state.max_hp
		_place(Gen.BAMBOO,Vector2(211,239))
		var label: String = {Weapons.MAIN_ID:"homa",Weapons.BANE:"bane",Weapons.BLADES:"blades",
				Weapons.FAN:"fan",Weapons.SCYTHE:"scythe"}[id]
		var enemy: Enemy = game.level.foes[0]
		enemy.position = Vector2(384,239)
		game.level.foes[1].position = Vector2(440,239)
		game.level.foes[2].position = Vector2(424,140)
		if game.level.foes.size() > 3:
			game.level.foes[3].position = Vector2(287,111)
		await _ticks(3)
		await _snap(label + "-idle")
		var last: int = 2 if id == Weapons.SCYTHE else (3 if id == Weapons.MAIN_ID else 1)
		for stage: int in range(1,last+1):
			if not hero.use_weapon(0):
				_ok = false
				break
			if stage == last:
				enemy.position.x = hero.position.x + float({Weapons.MAIN_ID:70,Weapons.BANE:46,Weapons.BLADES:33,Weapons.FAN:80,Weapons.SCYTHE:76}[id])
				if id == Weapons.BANE:
					enemy.apply_blossom(hero)
				elif id == Weapons.BLADES:
					enemy.facing = 1
				elif id == Weapons.SCYTHE:
					enemy.parry_stun(1.6)
				enemy._update_visuals()
			# A previous take resumes at frame_post_draw, which can land
			# before a different number of fixed physics ticks on each GPU.
			for tick: int in 60:
				if hero._attack_fx:
					break
				await _ticks(1)
			if not hero._attack_fx or not is_instance_valid(hero._strike):
				printerr("No active arc: ",label)
				_ok = false
				break
			if stage == last or id == Weapons.SCYTHE:
				await _ticks(4 if id == Weapons.FAN else 1)
				await _snap("harvest" if stage != last else label)
			if stage < last:
				for i: int in 75:
					if hero._attack == null:
						break
					await _ticks(1)
		if hero._sprite.texture == null or (id != Weapons.MAIN_ID and not hero._gear[0].visible):
			_ok = false
	run.state.weapon_slots = Weapons.default_slots()
	run.state.drawn_slot = 0


func _place(kind: String, at: Vector2) -> void:
	# The cutaways reload the room to reset transient effects between takes.
	for room: Gen.Room in run.map.rooms.values():
		if room.kind == kind:
			run.current = room.id
			break
	run.visits[run.current] = Run.Visit.new()
	run.combat = {}
	run.invulnerable = 0.0
	run.air_jump_used = false
	run.position = at
	run.velocity = Vector2.ZERO
	run.facing = 1
	game._enter()
	hero = game.level.player
	game.hud._notice_left = 0.0
	_hold()


func _hold() -> void:
	for foe: Enemy in game.level.foes:
		foe.set_physics_process(false)


func _interact(type: StringName) -> void:
	for point: Stage.Point in game.level.points:
		if point.type == type:
			hero.position = point.at - Vector2(0,0.1)
			hero.velocity = Vector2.ZERO
			hero.snap_companion()
			game.level._update_camera(0,true)
			game.level.camera.force_update_scroll()
			if not game.interact():
				printerr("Interaction unavailable: ",type)
				_ok = false
			return
	_ok = false
	printerr("Missing site ",type)

func _tour() -> void:
	_place(Gen.CURSED_CHEST,Vector2(238,239))
	await _ticks(3)
	await _snap("curse-chest")
	_interact(&"curse")
	await _snap("contract")
	game._choice(0)
	_hold()
	await _ticks(4)
	await _snap("curse")
	for foe: Enemy in game.level.foes:
		foe.receive_player_hit(400,Vector2.ZERO,false,hero)
	await _ticks(2)
	_place(Gen.SHAFT,Vector2.ZERO)
	var ledge: Rect2i = game.level.room.platforms[4]
	hero.position = Vector2(ledge.get_center().x,ledge.position.y-1)
	hero.snap_companion()
	game.level._update_camera(0,true)
	game.level.camera.force_update_scroll()
	await _ticks(4)
	await _snap("shaft")
	# Include the extra bamboo and shaft along this seed's main path.
	# The map should show a continuous trail even between cutaways.
	var next: int = run.current.trim_prefix("r").to_int() + 1
	while run.map.rooms["r%d" % next].kind != Gen.ALTAR:
		var id: String = "r%d" % next
		run.visits[id] = Run.Visit.new()
		next += 1
	_place(Gen.ALTAR,Vector2(223,239))
	await _ticks(4)
	await _snap("shrine")
	_interact(&"altar")
	await _snap("relics")
	game._choice(1)
	_place(Gen.ELITE,Vector2(297,239))
	var golem := game.level.foes[0]
	golem.position = Vector2(346,239)
	golem._attack_cooldown = 0
	golem.set_physics_process(true)
	await _ticks(16)
	if not golem.smash or golem._windup_left <= 0:
		_ok = false
	await _snap("golem")
	golem._windup_left = 0.08
	hero.begin_dash()
	await _ticks(9)
	await _snap("evade")
	_place(Gen.ELITE,Vector2(297,239))
	golem = game.level.foes[0]
	golem.position = Vector2(346,239)
	golem.smash = false
	golem._attack_cooldown = 0.0
	golem.set_physics_process(true)
	await _ticks(11)
	await _snap("sweep")
	golem._windup_left = 0.16
	hero.begin_parry()
	await _ticks(5)
	await _snap("guard")
	for i: int in 12:
		if golem.poise == 0:
			break
		await _ticks(1)
	if golem.poise != 0:
		_ok = false
	await _snap("break")
	golem.receive_player_hit(500,Vector2.ZERO,false,hero)
	await _ticks(5)
	_place(Gen.AMBUSH,Vector2(236,239))
	await _ticks(4)
	await _snap("ambush")
	var guards := game.level.foes
	guards[0].position.x = 257
	guards[1].position.x = 288
	for i: int in 2:
		guards[i].apply_blossom(hero)
		guards[i]._update_visuals()
	hero.tactics.detonate()
	await _ticks(6)
	await _snap("seal")
	for foe: Enemy in guards:
		foe.receive_player_hit(500,Vector2.ZERO,false,hero)
	await _ticks(5)
	HitstopManager.clear()
	hero.position = Vector2(511,239)
	hero.snap_companion()
	game.level._update_camera(0,true)
	game.level.camera.force_update_scroll()
	await _ticks(28)
	await _snap("wall")
	for hit: int in 2:
		hero.use_weapon(0)
		for i: int in 85:
			await _ticks(1)
			if hero._attack == null:
				break
	if not run.visit().broken():
		printerr("Breakable masonry did not open")
		_ok = false
	await _snap("breach")
	_place(Gen.SECRET,Vector2(225,239))
	await _ticks(5)
	await _snap("secret")
	_place(Gen.SHOP,Vector2(181,239))
	await _ticks(4)
	await _snap("market")
	_interact(&"shop")
	await _snap("shop")
	game._choice(-1)
	_place(Gen.BOSS_GATE,Vector2(368,239))
	await _ticks(4)
	await _snap("gate")
	game.menu.atlas(run)
	await _snap("map")
	game.menu.dismiss()
	_interact(&"finish")
	game._choice(0)
	if game.last_save != OK or not game.cleared:
		_ok = false
	await _snap("clear")


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _snap(label: String) -> void:
	await RenderingServer.frame_post_draw
	var raw := get_viewport().get_texture().get_image()
	if raw.get_format() in [Image.FORMAT_RGBH,Image.FORMAT_RGBAH,Image.FORMAT_RGBF,Image.FORMAT_RGBAF]:
		raw.linear_to_srgb()
	raw.convert(Image.FORMAT_RGBA8)
	if raw.get_size() != Vector2i(1280,720) or raw.get_used_rect().size != raw.get_size():
		printerr("Incomplete Wuwang capture ",label)
		_ok = false
		return
	if is_instance_valid(hero):
		focus[label] = Vector2i(hero.get_global_transform_with_canvas().origin.round())
	if raw.save_png(output.path_join("wuwang-" + label + ".png")) != OK:
		_ok = false
	_count += 1
