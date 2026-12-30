extends "res://tests/m2_suite.gd"
## Real title, HUD and pause inputs. Teleport only to interactable positions
## between scenarios. The shaft test uses horizontal input and jumps alone.

const App = preload("res://src/world/embersong.gd")
const Scene = preload("res://src/world/embersong.tscn")
const Type = preload("res://src/ui/ui_type.gd")
const SEED: String = "7726"
var app: App
var game: Builder
var trip: Run
var slot: int = 3


func exercise() -> bool:
	_boot()
	if not await _start():
		return false
	await _gear_and_input()
	await _curse_and_resume()
	if not await _main_path():
		return false
	await _death()
	return true


func _boot() -> void:
	app = Scene.instantiate() as App
	app.layout_version = App.Generator.LEGACY
	app.expedition_version = Run.LEGACY_V2
	app.fixed_seed = SEED
	add_child(app)


func _start() -> bool:
	_check(app.title.visible and not app.title.can_continue() and app.title.choice == 1, "empty slot selects new game")
	var path := temp.path_join("slot_1_meta.json")
	var future := FileAccess.open(path,FileAccess.WRITE)
	var payload := JSON.stringify({"schema_version":SaveManager.SCHEMA_VERSION+1})
	future.store_string(payload)
	future.close()
	_key(KEY_ENTER)
	_check(app.menu.visible and app.dungeon == null and not SaveManager.has_run(1), "future meta prevents unfinishable expedition")
	_check(FileAccess.get_file_as_string(path) == payload, "newer save was not rewritten")
	_key(KEY_ENTER)
	DirAccess.remove_absolute(path)
	_tap(app.title.item_rect(3).position + Vector2(332,29))
	_check(app.title.slot == 3, "touch selects slot 3")
	_key(KEY_RIGHT)
	_check(app.title.slot == 1, "keyboard cycles slots")
	_joy(JOY_BUTTON_DPAD_LEFT)
	_check(app.title.slot == 3, "d-pad cycles slots")
	_joy(JOY_BUTTON_A)
	await _ticks(3)
	if not _check(app.dungeon != null, "gamepad enters the selected expedition"):
		return false
	game = app.dungeon
	trip = game.run
	_check(InputRouter.active_device == &"gamepad" and game.level.player._attack == null, "pad menu confirmation carries input hints into play without swinging")
	_check(trip.current == Gen.ENTRY and trip.run_seed == SEED.to_int() and game.save_slot == slot, "start uses chosen slot and deterministic seed")
	_check(SaveManager.has_run(slot) and not SaveManager.has_run(1) and not SaveManager.has_run(2), "new run writes only selected file")
	return true


func _at(kind: StringName, dest: String = "") -> Stage.Point:
	for point: Stage.Point in game.level.points:
		if point.type == kind and point.dest == dest:
			game.level.player.position = point.at - Vector2(0,0.1)
			game.level.player.velocity = Vector2.ZERO
			return point
	_check(false,"missing point %s %s" % [kind,dest])
	return null


func _use(kind: StringName) -> Stage.Point:
	var point := _at(kind)
	_check(game.interact(),"interact with %s in %s" % [kind,trip.current])
	return point


func _door(dest: String, already_there: bool = false) -> bool:
	if not already_there:
		_at(&"arch",dest)
	_key(KEY_F)
	var moved: bool = await _until(func() -> bool: return trip.current == dest,12)
	if not _check(moved,"F crosses to " + dest):
		return false
	_hold_foes()
	var saved := SaveManager.load_run(slot)
	_check(saved.get("room_id") == dest and saved.get("explored_rooms",[]).size() == trip.visits.size(), "door records current room and fog " + dest)
	return true


func _hold_foes() -> void:
	for foe: Enemy in game.level.foes:
		foe.set_physics_process(false)


func _eliminate(foe: Enemy) -> void:
	foe.receive_player_hit(500,Vector2.ZERO,false,game.level.player)


func _gear_and_input() -> void:
	_key(KEY_F9)
	await _ticks(2)
	var touch := game.level.touch
	_check(touch.overlay_visible() and touch._action(6) == &"gadget_1" and touch._action(7) == &"gadget_2", "F9 exposes both real tactical buttons")
	var safe: Rect2 = Type.safe_rect(get_viewport())
	var scale_factor: float = touch._layout_scale(safe)
	_tap(touch._button_center(6,safe,scale_factor),false)
	await _ticks(3)
	_check(trip.state.gadget_cds[0] > 6.9 and trip.state.gadget_cds[1] == 0, "mouse simulation casts only gadget 1")
	_tap(game.hud.map_box().get_center())
	await _ticks(2)
	_check(get_tree().paused and game.menu.run_map == trip, "minimap tap opens atlas")
	_tap(game.hud.map_box().get_center())
	_check(not get_tree().paused and touch.overlay_visible(), "close atlas restores touch")
	for key: Key in [KEY_TAB,KEY_M]:
		_key(key)
		await _ticks(2)
		_check(game.menu.visible and game.menu.run_map == trip, "keyboard map shortcut " + OS.get_keycode_string(key))
		_key(key)
	_key(KEY_F9)
	await _ticks(2)
	_check(not touch.visible, "F9 can return to physical input")
	var weapon := _at(&"weapon")
	_key(KEY_F)
	await _ticks(2)
	_check(game.menu.cards and game.menu.options.size() == 2 and game.menu.title == Weapons.get_weapon(weapon.item).display_name, "weapon compare shows both destination cards")
	_key(KEY_1)
	_check(weapon.used and trip.state.weapon_slots == [weapon.item, Weapons.OFF_ID], "one key replaces first slot only")
	var gadget := _use(&"gadget")
	_tap(game.menu._item_rect(1).get_center())
	_check(gadget.used and trip.state.gadget_slots == [Gadgets.BOMB, Gadgets.LANTERN], "touch equips lantern in second slot")
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.0
	get_viewport().push_input(trigger,true)
	await _ticks(2)
	_check(trip.state.lantern_left > 8.9 and trip.state.gadget_cds[1] > 10.9, "right trigger launches lantern")
	get_viewport().push_input(trigger,true)
	_check(not InputRouter.consume(&"gadget_2"), "controller trigger remains edge-triggered")
	trigger.axis_value = 0.0
	get_viewport().push_input(trigger,true)
	var poem := _use(&"poem")
	_key(KEY_ENTER)
	_use(&"poem")
	_key(KEY_ESCAPE)
	_check(SaveManager.load_meta(slot).discovered_lore == [String(poem.item)], "rereading a poem grants one permanent entry")
	trip.state.receive_damage(55)
	_key(KEY_R)
	await _ticks(2)
	_check(trip.state.hp == 85.0 and trip.state.flasks_remaining == 0, "R drinks instead of resetting a dungeon")
	trip.state.lantern_left = 0


func _curse_and_resume() -> void:
	await _door("r1")
	var curse := _find(trip,Gen.CURSED_CHEST)
	await _door(curse)
	_check(game.level.foes.is_empty(), "wardens asleep until contract is accepted")
	_use(&"curse")
	_key(KEY_ESCAPE)
	_check(trip.state.curse == 0 and trip.visit().taken.is_empty(), "cancel does not open curse chest")
	_use(&"curse")
	_key(KEY_1)
	_hold_foes()
	_check(game.level.foes.size() == 5 and trip.state.curse == 5, "curse wakes five wardens")
	_eliminate(game.level.foes[0])
	_eliminate(game.level.foes[1])
	game.level.foes[2].apply_blossom(game.level.player)
	game.level.foes[3].parry_stun(1.4)
	trip.state.energy = 67.25
	_tap(game.hud.pause_box().get_center(),false)
	await _ticks(2)
	_check(game.menu.visible and get_tree().paused, "pause button stops simulation")
	var stamp: float = trip.elapsed
	await _ticks(4)
	_check(trip.elapsed == stamp, "paused run time stays frozen")
	_key(KEY_3)
	await get_tree().process_frame
	await _ticks(2)
	if not _check(app.title.visible and app.title.choice == 0 and app.title.can_continue(), "save and return highlights continue"):
		return
	var before := SaveManager.load_run(slot)
	_check(before.curse == 3 and before.kills == 2 and before.room_id == curse, "on-disk unfinished curse")
	_tap(app.title.item_rect(1).get_center())
	_check(app.menu.visible and app.menu.choice == 0, "overwrite requires explicit confirmation")
	_key(KEY_ESCAPE)
	_check(SaveManager.load_run(slot) == before, "declining overwrite is lossless")
	_tap(app.title.item_rect(2).get_center(),false)
	await _ticks(2)
	_check(app.practice != null and app.practice.save_checkpoint() == ERR_ALREADY_IN_USE, "practice cannot replace expedition checkpoint")
	_key(KEY_ESCAPE)
	_key(KEY_2)
	await get_tree().process_frame
	_check(app.title.visible and SaveManager.load_run(slot) == before, "practice return leaves adventure untouched")
	app.free()
	_boot()
	app.title.reload_slot(slot)
	_key(KEY_ENTER)
	game = app.dungeon
	trip = game.run
	_hold_foes()
	game.level.capture()
	var restored := Run.new()
	_check(restored.restore(before) and trip.serialize() == restored.serialize(), "cold boot restores complete live room and hero state")
	_check(trip.state.curse == 3 and game.level.enemies_left() == 3 and game.level.foes[2].blossom.stacks == 1 and game.level.foes[3].stun_left > 1.0, "fallen wardens, marks and stuns survive restart")
	for foe: Enemy in game.level.foes:
		if foe.is_alive():
			_eliminate(foe)
	await _ticks(2)
	_check(trip.state.curse == 0 and trip.kills == 5, "remaining three kills lift restored curse")
	await _door("r1")
	await _door(curse)
	_check(game.level.enemies_left() == 0 and _at(&"curse").used and not game.interact(), "revisiting cannot farm wardens or duplicate chest")
	await _door("r1")

func _main_path() -> bool:
	await _door("r2")
	_use(&"poem")
	_key(KEY_ENTER)
	if not await _climb():
		return false
	await _door("r3",true)
	await _door("r4")
	await _door("r5")
	trip.state.hp = 24
	var lantern := _use(&"heal")
	_check(trip.state.hp == 59 and lantern.used and not game.interact(), "healing lantern restores 35 percent only once")
	var altar := _use(&"altar")
	_check(game.menu.options.size() == 3 and game.menu.cards, "three schools at altar")
	var blessing: StringName = trip.room().offerings[1]
	_key(KEY_2)
	_check(altar.used and trip.state.relics == [blessing] and not game.interact(), "one permanent choice per altar per trip")
	var elite := _find(trip,Gen.ELITE)
	await _door(elite)
	_eliminate(game.level.foes[0])
	await _ticks(2)
	var coins: int = trip.state.coins
	await _door("r5")
	await _door(elite)
	_check(game.level.enemies_left() == 0 and trip.state.coins == coins, "elite does not respawn or pay twice")
	var drop := _use(&"spoils")
	_key(KEY_2)
	_check(trip.state.weapon_slots[1] == Weapons.SCYTHE and drop.used, "returning to an elite drop can replace the umbrella")
	await _door("r5")
	await _door("r6")
	_at(&"arch","r7")
	_check(game.level.locked() and not game.interact() and not trip.can_travel("r7"), "sealed ambush blocks exits")
	for foe: Enemy in game.level.foes:
		_eliminate(foe)
	await _ticks(3)
	_check(not game.level.locked() and trip.can_travel("r7"), "last guard unseals the room")
	var hidden := _at(&"arch",trip.map.secret_id)
	_check(not hidden.image.visible and not game.interact(), "secret arch starts invisible and unusable")
	var hero: Player = game.level.player
	hero.position = Vector2(513,239)
	hero.facing = 1
	await _ticks(2)
	for i: int in 2:
		_check(hero.use_weapon(0), "swing against the veiled wall")
		await _until(func() -> bool: return hero._attack_fx, 18)
		HitstopManager.clear()
		await _until(func() -> bool: return hero._attack == null, 60)
		_check(trip.visit().cracks == i+1, "one crack per active swing")
	_check(hidden.image.visible and trip.can_travel(trip.map.secret_id), "normal hits open the concealed arch")
	if not await _door(trip.map.secret_id):
		return false
	_use(&"poem")
	_key(KEY_ENTER)
	_check(SaveManager.load_meta(slot).discovered_lore.size() == 3, "all three poems recorded before settlement")
	await _door("r6")
	_check(trip.visit().broken() and not game.level.locked() and game.level._wall == null, "unlocked ambush and broken wall persist")
	await _door("r7")
	var shop := _use(&"shop")
	var price: int = shop.price
	coins = trip.state.coins
	_key(KEY_1)
	_check(game.menu.cards and trip.state.coins == coins, "merchant comparison costs nothing")
	_key(KEY_ESCAPE)
	_check(game.menu.title == "往生行商" and trip.state.coins == coins, "cancel returns to shop")
	_key(KEY_1)
	_key(KEY_1)
	_check(trip.state.coins == coins-price and trip.state.weapon_slots[0] == shop.item, "merchant exchanges exactly once after choosing a slot")
	_use(&"shop")
	_check(not game.menu.options[0].enabled and game.menu.options[0].detail == "已售", "sold stock is unavailable")
	_key(KEY_ESCAPE)
	await _door(trip.map.gate_id)
	_check(trip.visits.size() == trip.map.rooms.size() and game.last_save == OK, "all rooms including every branch reached and saved")
	_use(&"finish")
	_key(KEY_2)
	_check(not game.ended and SaveManager.has_run(slot), "gate confirmation can be declined")
	_use(&"finish")
	var amount: int = trip.state.crystals
	_key(KEY_1)
	var meta: Dictionary = SaveManager.load_meta(slot)
	_check(game.ended and game.cleared and game.last_save == OK and not SaveManager.has_run(slot), "final gate settles and removes run")
	_check(meta.lifetime_stats.clears == 1 and meta.soul_crystals == amount and meta.discovered_lore.size() == 3, "clear awards crystals and preserves lore")
	_key(KEY_ENTER)
	await get_tree().process_frame
	await _ticks(2)
	_check(app.title.visible and not app.title.can_continue() and app.title.choice == 1, "cleared run no longer highlighted")
	print("Cold resume and route: %d rooms, %d kills, %d crystals, %d poems" % [trip.visits.size(),trip.kills,amount,meta.discovered_lore.size()])
	return true


func _climb() -> bool:
	# Input-driven proof of a long switchback, with neither glide nor dash.
	var hero := game.level.player
	var slots: Array[StringName] = trip.state.weapon_slots.duplicate()
	trip.state.equip_weapon(1,Weapons.BLADES)
	hero.refresh_equipment()
	var goal: float = trip.room().platforms[0].get_center().x
	for i: int in 150:
		if absf(hero.position.x-goal) < 5:
			break
		InputRouter.touch_move(Vector2.RIGHT * signf(goal-hero.position.x))
		await _ticks(1)
	InputRouter.touch_move(Vector2.ZERO)
	await _ticks(8)
	for ledge: Rect2i in trip.room().platforms:
		goal = ledge.get_center().x
		InputRouter.touch_action(&"jump",true)
		var jumped: bool = false
		var second: bool = false
		for i: int in 85:
			var difference: float = goal - hero.position.x
			InputRouter.touch_move(Vector2.RIGHT * clampf((difference-hero.velocity.x*0.061)/14.0,-1,1))
			if jumped and hero.velocity.y >= 0 and not second:
				second = true
				InputRouter.touch_action(&"jump",false)
				InputRouter.touch_action(&"jump",true)
			await _ticks(1)
			jumped = jumped or not hero.is_on_floor()
			if jumped and hero.is_on_floor():
				break
		InputRouter.touch_move(Vector2.ZERO)
		InputRouter.touch_action(&"jump",false)
		await _ticks(5)
		if not _check(hero.is_on_floor() and absf(hero.position.y-ledge.position.y)<1.0, "actual shaft landing %s at %s" % [ledge.position,hero.position]):
			return false
	trip.state.weapon_slots = slots
	hero.refresh_equipment()
	return _check(game.level.nearest() != null and game.level.nearest().dest == "r3", "shaft summit reached without teleport, dash or umbrella")


func _death() -> void:
	var earned: int = SaveManager.load_meta(slot).soul_crystals
	_key(KEY_ENTER)
	game = app.dungeon
	trip = game.run
	await _door("r1")
	await _door(_find(trip,Gen.CURSED_CHEST))
	_use(&"curse")
	_key(KEY_1)
	_hold_foes()
	await _ticks(27)
	var hero: Player = game.level.player
	hero.receive_enemy_attack(1.0,game.level.foes[0],hero.position-Vector2.RIGHT)
	var meta := SaveManager.load_meta(slot)
	_check(game.ended and not game.cleared and hero.state.hp == 0 and not SaveManager.has_run(slot), "real damage under curse ends the run")
	_check(meta.soul_crystals == earned + 7 and meta.lifetime_stats.clears == 1 and meta.lifetime_stats.runs == 2, "death pays earned currency without counting a clear")
	_key(KEY_ENTER)
	await get_tree().process_frame
	await _ticks(2)
	_check(app.title.visible and app.title.meta.soul_crystals == earned+7, "return refreshes permanent slot summary")
