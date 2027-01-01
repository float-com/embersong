extends Node
## Play the complete 12-room layout through the player input router, with
## active AI and a temporary save directory. The driver moves to room sites
## and reacts to live telegraphs. No state edits, forced kills or teleports.
## With Movie Maker the menu holds are lengthened to keep text readable.

const App = preload("res://src/world/embersong.gd")
const Scene = preload("res://src/world/embersong.tscn")
const Stage = preload("res://src/world/dungeon_room.gd")
const Builder = preload("res://src/world/dungeon_builder.gd")
const Hero = preload("res://src/entities/player/player_controller.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Wisp = preload("res://src/entities/projectiles/wisp_projectile.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
var app: App
var game: Builder
var hero: Hero
var film: bool = DisplayServer.get_name() != "headless"
var bad: bool = false
var ticks: int = 0
var temp: String
var original: String


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_launch.call_deferred()


func _launch() -> void:
	original = SaveManager.get_save_directory()
	temp = OS.get_temp_dir().path_join("wuwang-route-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(temp) != OK:
		get_tree().quit(1)
		return
	SaveManager.configure_directory(temp)
	app = Scene.instantiate() as App
	_configure()
	add_child(app)
	await _route()
	_drive(0)
	_jump(false)
	get_tree().paused = false
	HitstopManager.clear()
	# Flush the Vorbis player while Movie Maker still pumps audio. Keep the
	# last picture visible through the 360 ms fade, even on a failed take.
	app.process_mode = Node.PROCESS_MODE_DISABLED
	SfxSynth.stop_bgm()
	await get_tree().create_timer(.52,true,false,true).timeout
	for frame: int in 6:
		await get_tree().process_frame
	app.free()
	SaveManager.configure_directory(original)
	for file: String in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(file))
	DirAccess.remove_absolute(temp)
	get_tree().quit(1 if bad else 0)


func _configure() -> void:
	app.layout_version = App.Generator.LEGACY
	app.expedition_version = Builder.Run.LEGACY_V2
	app.fixed_seed = "7726"


func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		get_viewport().push_input(event, true)


func _drive(x: float, down: bool = false) -> void:
	for key: StringName in [&"move_left", &"move_right", &"move_down"]:
		Input.action_release(key)
	if x != 0:
		Input.action_press(&"move_right" if x > 0 else &"move_left", clampf(absf(x), 0.5, 1.0))
	if down:
		Input.action_press(&"move_down")


func _jump(held: bool) -> void:
	Input.action_release(&"jump")
	if held:
		Input.action_press(&"jump")
		InputRouter.buffer_action(&"jump")


func _act(name: StringName) -> void:
	InputRouter.buffer_action(name)


func _tick(n: int = 1) -> void:
	for i: int in n:
		if bad:
			return
		await get_tree().physics_frame
		while HitstopManager.frozen():
			await get_tree().physics_frame
		ticks += 1
		if is_instance_valid(game) and game.ended and not game.cleared:
			_error("DEFEAT")
			return


func _hold(n: int) -> void:
	await _tick(n if film else 4)


func _error(reason: String) -> void:
	if not bad:
		print("ERROR ", reason," at t=", ticks)
		_status()
	bad = true


func _status() -> void:
	if not is_instance_valid(hero):
		return
	var foes: Array[String] = []
	for e: Enemy in game.level.foes:
		if e.is_alive():
			foes.append("%d %s %.1f" % [e.kind, str(e.position.round()), e.health])
	print("%d %s %s  HP %.1f  Q %.0f  E %.1f  kills %d parries %d  foes " % [
		ticks, game.run.current, hero.position.round(), hero.state.hp, hero.state.energy,
		hero.state.skill_left, game.run.kills, game.run.parries], foes)


func _go(x: float, y: float = 240) -> void:
	if bad:
		return
	for i: int in 340:
		if bad:
			return
		var offset := x - hero.position.x
		if absf(offset) < 6 and absf(hero.position.y - y) < 3 and hero.is_on_floor():
			_drive(0)
			await _tick(5)
			return
		if hero.is_on_floor() and hero.position.y < y - 4:
			_drive(0, true)
			_jump(true)
			await _tick()
			_jump(false)
		elif hero.is_on_floor() and hero.position.y > y + 4:
			await _leap(x, y)
		else:
			_drive(signf(offset) if absf(offset) > 5 else 0.0)
			_guard()
			await _tick()
	_error("Cannot reach "+str(Vector2(x, y)))


# Steer toward a landing while accounting for air deceleration. A second
# jump is only needed if the first apex cannot reach the platform.
func _leap(x: float, y: float) -> void:
	_jump(true)
	var second: bool = false
	for j: int in 94:
		if bad:
			return
		if j > 1 and hero.is_on_floor():
			break
		var offset := x - hero.position.x
		var aim: float = offset - hero.velocity.x * 0.061
		_drive(clampf(aim/14.0, -1.0, 1.0) if absf(aim) > 3 else 0.0)
		if j > 1 and hero.velocity.y >= 0 and not second and (hero.position.y > y - 6 or absf(offset) > 40):
			_jump(true)
			second = true
		elif j > 1 and hero.velocity.y >= 0:
			_jump(false)
		_guard()
		await _tick()
	_drive(0)
	_jump(false)
	await _tick(3)


func _choice(which: int, delay: int = 69) -> void:
	await _hold(delay)
	if bad:
		return
	if not game.menu.visible:
		_error("expected menu")
		return
	_press([KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6][which])
	await _tick(3)


func _use(kind: StringName, exit: String = "") -> void:
	if bad:
		return
	for p: Stage.Point in game.level.points:
		if p.type != kind or p.dest != exit or p.used:
			continue
		await _go(p.at.x, p.at.y)
		if bad:
			return
		if game.level.nearest() != p:
			_error("wrong point "+String(kind))
			return
		_act(&"interact")
		await _tick(3)
		if kind == &"arch":
			hero = game.level.player
			_status()
			if game.run.current != exit or game.last_save != OK:
				_error("failed transition to "+exit)
		return
	_error("missing point "+String(kind))


func _guard() -> bool:
	if not hero.state.weapon_slots.has(Weapons.OFF_ID) or hero.state.parry_cd > 0 or not hero._action_available():
		return false
	for item: Node in game.level.get_children():
		if item is Wisp and not item.reflected:
			var d: Vector2 = hero.combat_center() - item.global_position
			if d.length() < 23 and item._heading.dot(d.normalized()) > 0.70:
				_act(&"parry")
				return true
	for e: Enemy in game.level.foes:
		if not e.is_alive() or e.kind != Enemy.GUARD:
			continue
		var offset := e.position - hero.position
		if absf(offset.x) < 39 and absf(offset.y) < 20 and (e._lunge_left > 0 or (e._windup_left > 0 and e._windup_left < 0.06)):
			_act(&"parry")
			return true
	return false


func _fight(urgent: bool = false, spend_q: bool = false) -> void:
	if bad:
		return
	var state := hero.state
	var fan := state.drawn_weapon() == Weapons.FAN
	var reach: float = 102 if fan else (63 if state.drawn_weapon() == Weapons.SCYTHE else 30)
	var hop: int = -10
	for i: int in 1800:
		if bad:
			return
		if game.level.enemies_left() == 0:
			break
		var nearest: Enemy
		var best := INF
		var marks := 0
		for e: Enemy in game.level.foes:
			if e.is_alive():
				var diff: Vector2 = e.position - hero.position
				var dist: float = absf(diff.x) + absf(diff.y) * 1.65
				if dist < best:
					best = dist
					nearest = e
				marks += e.blossom.stacks
		var d: Vector2 = nearest.combat_center() - hero.combat_center()
		var h: float = absf(d.x)
		var face: float = signf(d.x)
		var line: bool = absf(d.y) < (23.0 if fan else 21.0)
		var dx: float = face if h > reach * 0.77 or (not line and h > 29) else 0.0
		var retreat := hero.position.x - face * 60
		if fan and h < 64.0 and line and nearest.kind == Enemy.GUARD and retreat > 25 and retreat < 617:
			dx = -face
		if state.hp < 32 and state.flasks_remaining > 0:
			_act(&"use_flask")
		for k: int in 2:
			if state.gadget_cds[k] > 0:
				continue
			var gadget: StringName = state.gadget_slots[k]
			if ((gadget == Gadgets.LANTERN and best < 355)
				or (gadget == Gadgets.SEAL and marks >= 2)
				or (gadget == Gadgets.BOMB and 52 < h and h < 172 and hero.facing == face and line)):
				_act(&"gadget_1" if k == 0 else &"gadget_2")
		if not _guard() and hero._action_available():
			if urgent and not state.skill_active() and state.skill_cd <= 0 and h < 157 and state.hp > 40:
				_act(&"skill")
			elif spend_q and state.energy >= 100 and h < 109 and absf(d.y) < 50:
				dx = face
				_act(&"ultimate")
			elif h <= reach and line:
				dx = face
				_act(&"attack")
			elif not fan and h < 61 and h > 35 and line and hero._can_dash() and state.drawn_weapon() == Weapons.BLADES:
				dx = face
				_act(&"dash")
		if hero.is_on_floor() and i > hop + 6:
			if d.y < -29 and h < 96:
				_jump(true)
				hop = i
			elif d.y > 36:
				_drive(0, true)
				_jump(true)
				await _tick()
				_jump(false)
				continue
		elif hero.velocity.y >= 0 and d.y< -18 and not hero._air_jump_used and not hero.is_on_floor():
			_jump(true)
		elif hero.velocity.y >= 0:
			_jump(false)
		_drive(dx)
		await _tick()
		if i%240 == 239:
			_status()
	_jump(false)
	_drive(0)
	if not bad and game.level.enemies_left() > 0:
		_error("battle timed out")
	await _tick(18)
	_status()


func _resume() -> void:
	if bad:
		return
	_act(&"pause")
	await _tick(3)
	await _choice(2)
	await _hold(73)
	if not app.title.visible or not app.title.can_continue():
		_error("return to title")
		return
	_press(KEY_ENTER)
	await _tick(3)
	game = app.dungeon
	hero = game.level.player
	_status()


# Wait for each tell before dealing any damage to the elite.
func _duel() -> void:
	if bad:
		return
	var elite: Enemy = game.level.foes[0]
	await _go(270)
	var original_hp: float = hero.state.hp
	var deflections: int = game.run.parries
	var dodge: bool = false
	for i: int in 240:
		if bad:
			return
		if not dodge and elite.smash and elite._windup_left > 0 and elite._windup_left < 0.18:
			_drive(1.0)
			_act(&"dash")
			dodge = true
		elif dodge and not elite.smash and elite._windup_left > 0 and elite._windup_left < 0.13:
			_act(&"parry")
		elif dodge and game.run.parries > deflections:
			break
		elif dodge and hero._dash_left <= 0:
			var dx: float = elite.position.x + 41 - hero.position.x
			_drive(signf(dx) if absf(dx) > 4 else 0.0)
		else:
			_drive(0.0)
		await _tick()
	_drive(0.0)
	if not dodge or hero.state.hp < original_hp or game.run.parries == deflections or elite.poise > 0:
		_error("missed elite counter")
	else:
		print("Red smash dodged. Gold sweep parried, poise=", elite.poise)


func _climb() -> void:
	if bad:
		return
	var ledges := game.run.room().platforms
	await _go(ledges[0].get_center().x)
	for platform: Rect2i in ledges:
		await _go(platform.get_center().x, platform.position.y)


# These IDs and the expected loot totals belong to the pinned seed 7726.
func _route() -> void:
	await _hold(101)
	_press(KEY_ENTER)
	await _tick(5)
	game = app.dungeon
	if not is_instance_valid(game):
		_error("No game")
		return
	hero = game.level.player
	_status()
	await _use(&"weapon")
	await _choice(0, 91)
	await _use(&"gadget")
	await _choice(1)
	await _use(&"poem")
	await _choice(0, 85)
	await _use(&"arch","r1")
	await _fight()
	await _resume()
	if not bad and hero.position.y > 114:
		await _go(164, 176)
		await _go(336, 112)
	await _use(&"arch","r9")
	await _use(&"curse")
	await _choice(0, 85)
	await _fight(true, true)
	await _use(&"arch","r1")
	await _use(&"weapon")
	await _choice(0)
	await _use(&"arch","r2")
	await _fight()
	await _use(&"poem")
	await _choice(0)
	await _climb()
	await _use(&"arch","r3")
	await _fight(true, true)
	await _use(&"arch","r4")
	await _fight()
	await _climb()
	await _use(&"arch","r5")
	if not bad and hero.state.hp < 90:
		await _use(&"heal")
	await _use(&"altar")
	await _choice(2, 97)
	await _use(&"arch","r10")
	await _duel()
	await _fight(true, true)
	await _use(&"spoils")
	await _choice(0)
	await _use(&"arch","r5")
	await _use(&"arch","r6")
	await _fight(true, true)
	await _go(510)
	for i: int in 180:
		if bad or game.run.visit().broken():
			break
		if hero._action_available():
			_drive(1)
			_act(&"attack")
		else:
			_drive(0)
		await _tick()
	_drive(0)
	await _tick(20)
	await _use(&"arch","r11")
	await _use(&"poem")
	await _choice(0, 87)
	await _use(&"arch","r6")
	await _use(&"arch","r7")
	await _use(&"shop")
	await _choice(0)
	await _choice(0)
	await _use(&"arch","r8")
	if not bad:
		_act(&"map")
		await _tick(3)
		await _hold(108)
		_press(KEY_ESCAPE)
		await _tick(5)
	await _use(&"finish")
	await _choice(0)
	await _hold(108)
	if not bad:
		var meta := SaveManager.load_meta(game.save_slot)
		print("EXIT ", game.cleared, " soul ", meta.soul_crystals," lore ", meta.discovered_lore, " ticks ", ticks)
		if (meta.soul_crystals != 33 or game.run.kills != 21 or not game.cleared
			or game.run.visits.size() != 12 or game.run.state.curse > 0
			or meta.discovered_lore.size() != 3 or SaveManager.has_run(game.save_slot)):
			_error("missed a room or settlement")
