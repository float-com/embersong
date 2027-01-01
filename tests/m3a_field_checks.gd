extends "res://tests/m2_suite.gd"
## A real DungeonBuilder, physics space and modal stack in an isolated 20:9 viewport.
const C = preload("res://src/core/combat_constants.gd")
const Pickup = preload("res://src/world/spirit_pickup.gd")
const Field = preload("res://src/world/hazard_field.gd")
const UiType = preload("res://src/ui/ui_type.gd")
const DT: float = 1.0/60
var trip: Run
var game: Builder
var screen: SubViewport


func exercise() -> bool:
	screen = SubViewport.new()
	screen.size = Vector2i(1600,720)
	screen.world_2d = World2D.new()
	add_child(screen)
	_camera()
	await _feet()
	_hazards()
	_waves(2)
	_waves(3)
	await _pickups()
	await _modals()
	await _vaults()
	return true


func _enter(id: String, value: int = 7726) -> void:
	if is_instance_valid(game):
		game.free()
	HitstopManager.clear()
	trip = Run.new()
	trip.start(value, {}, Gen.M35, 0, Run.LEGACY_V2)
	trip.current = id
	trip.visits[id] = Run.Visit.new()
	game = Builder.new()
	game.save_slot = 2
	game.run = trip
	screen.add_child(game)
	_freeze_actors()


func _freeze_actors() -> void:
	game.level.player.set_physics_process(false)
	for foe: Enemy in game.level.foes:
		foe.set_physics_process(false)


func _reload(label: String) -> bool:
	var fresh := Run.new()
	if not _check(game.checkpoint()==OK and fresh.restore(SaveManager.playable_run(2)),label + " · snapshot"):
		return false
	trip = fresh
	game.run = trip
	game._enter()
	_freeze_actors()
	return true


func _point(kind: StringName) -> Stage.Point:
	for p: Stage.Point in game.level.points:
		if p.type == kind:
			return p
	return null


func _interact(kind: StringName) -> bool:
	var point := _point(kind)
	if point == null:
		return false
	game.level.player.position = point.at - Vector2.DOWN
	return game.interact()


func _camera() -> void:
	for id: String in ["r0","r3","r5","r9"]:
		_enter(id)
		var level := game.level
		var box := Rect2(level.room.bounds())
		_check(level.stage_bounds == box and level.camera.limit_top == int(box.position.y),"stage matches integer room edges " + id)
		for resolution: Vector2i in [Vector2i(1280,720),Vector2i(1600,720),Vector2i(1152,864)]:
			screen.size = resolution
			var inside: bool = true
			for corner: Vector2 in [box.position,box.end,Vector2(0,240),Vector2(box.end.x,box.position.y)]:
				level.player.position = corner
				level.player.velocity = Vector2(530,-435)
				level._shake(Vector2(1,-1),12)
				for i: int in 6:
					level._update_camera(DT,i==0)
					var half := Vector2(resolution)*0.5/level.camera.zoom
					var center := level.camera.position+level.camera.offset
					inside = inside and box.grow(0.001).encloses(Rect2(center-half,half*2))
			_check(inside,"camera shake is bounded %s %s" % [id,resolution])
	screen.size = Vector2i(1600,720)
	var hud := game.hud
	trip.state.streak = 9
	hud._process(DT)
	trip.state.streak = 11
	hud._process(DT)
	_check(hud._pulse_left>0,"a single area strike crossing ten still pulses")
	trip.state.streak = 0
	hud._process(DT)
	_check(hud._pulse_left==0,"taking a hit dismisses the pulse")
	var hall := game.level
	hall.player.position = Vector2(50,239)
	hall.player.velocity = Vector2.ZERO
	hall._update_camera(DT,true)
	var start: float = hall.camera.position.x
	hall.player.position.x = 710
	hall.player.velocity.x = 185
	hall._update_camera(DT)
	var first: float = hall.camera.position.x
	_check(first > start and first < 450,"damped first camera step on a fast traversal")
	for i: int in 90:
		hall._update_camera(DT)
	_check(hall.camera.position.x > 752 and hall.camera.position.x < 780,"velocity and facing lead the camera")
	hall.player.facing = -1
	hall.player.velocity.x = -185
	for i: int in 90:
		hall._update_camera(DT)
	_check(hall.camera.position.x < 670,"looking back shifts the view to the left")


func _feet() -> void:
	_enter("r3")
	var actors: Array[Enemy] = [game.level.foes[1],game.level.foes[4],game.level.foes[5]]
	for actor: Enemy in actors:
		actor.set_physics_process(true)
		actor._attack_cooldown = 3
		actor.stun_left = 1
	await _ticks(4)
	for actor: Enemy in actors:
		var floor_y: float = 128 if actor.kind==Gen.ARCHER else Gen.FLOOR_Y
		_check(actor.is_on_floor() and absf(actor.position.y-floor_y)<0.25,"grounded feet align with landing "+str(actor.kind))
	var shield := actors[1]
	var spike: Vector3i = game.level.room.hazards[0]
	shield.position.x = spike.x
	shield.receive_player_hit(4,Vector2(120,0),false,game.level.player,&"normal",3,&"heavy")
	await _ticks(2)
	_check(shield.trap_left>0 and shield.health==shield.maximum_hp-30,"live grounded shield can be knocked into spikes")


func _hazards() -> void:
	_enter("r3")
	var field := game.level.field
	var hero := game.level.player
	var guard := game.level.foes[0]
	var needle := Vector2(trip.room().hazards[0].x,239)
	var fire := Vector2(trip.room().hazards[1].x,239)
	hero.position = needle - Vector2(0,15)
	field._physics_process(DT)
	_check(trip.state.hp == 100,"jump above the spike strip")
	hero.position = needle
	hero._invulnerable_left = 0.28
	field._physics_process(DT)
	_check(trip.state.hp == 100,"butterfly dodge crosses spikes")
	hero._invulnerable_left = 0
	trip.state.streak = 9
	field._physics_process(DT)
	_check(trip.state.hp == 87 and trip.state.streak == 0,"spikes deal one contact hit")
	HitstopManager.clear()
	hero.position = fire
	hero._invulnerable_left = 0
	trip.visit().hazard_clock = Field.WARNING-2*DT
	field._physics_process(DT)
	_check(trip.state.hp == 87 and not field.fire_live(),"last warning frame harmless")
	field._physics_process(2*DT)
	_check(trip.state.hp == 69 and field.fire_live(),"ignition deals 18")
	HitstopManager.clear()
	hero.position.x = 60
	guard.position = needle
	var hp := guard.health
	field._physics_process(DT)
	_check(guard.health == hp,"patrolling enemies do not self-farm")
	guard._knockback_left = 0.2
	field._physics_process(DT)
	_check(guard.health == hp-26 and guard.trap_left > 0,"knockback triggers spike bonus")
	HitstopManager.clear()
	field._physics_process(DT)
	_check(guard.health == hp-26,"trap hit debounced")
	guard.trap_left = 0
	guard.position = fire
	field._physics_process(DT)
	_check(guard.health == maxf(0,hp-60),"knocked enemy takes flame bonus")
	HitstopManager.clear()
	var phase := trip.visit().hazard_clock
	if _reload("trap cooldown"):
		_check(is_equal_approx(phase,trip.visit().hazard_clock),"trap phase resumes exactly")


func _kill(foe: Enemy) -> void:
	foe.receive_player_hit(999,Vector2.ZERO,true,game.level.player,&"critical",120,&"heavy")
	HitstopManager.clear()


func _waves(count: int) -> void:
	var search := Run.new()
	for value: int in range(7726,7826):
		search.start(value,{},Gen.M35)
		var id := _find(search,Gen.AMBUSH)
		if search.map.rooms[id].waves.size()==count:
			_enter(id,value)
			break
	if not _check(trip.room().waves.size()==count,"fixture has %d waves" % count):
		return
	for number: int in count:
		var n := trip.room().wave_end(number-1)
		var size := trip.room().waves[number]
		_check(trip.visit().wave==number and trip.visit().wave_left==C.WAVE_WARNING and game.level.foes.size()==n,"ghosts first, bodies later")
		if number==0:
			var edges := game.hud.ambush_sides(Rect2(0,0,560,720))
			_check(edges.x==0 and edges.y>=2,"spawn warning indicates the off-screen flank")
		_check(game.level.locked() and not _interact(&"arch"),"inter-wave seal holds on both doors")
		game.level._physics_process(0.44)
		if not _reload("wave %d telegraph" % number):
			return
		_check(is_equal_approx(trip.visit().wave_left,C.WAVE_WARNING-0.44) and game.level.foes.size()==n,"telegraph does not restart on resume")
		game.level._physics_process(trip.visit().wave_left-DT)
		_check(game.level.enemies_left()==0 and game.level.locked(),"zero active enemies during warning stays locked")
		game.level._physics_process(DT)
		_check(game.level.enemies_left()==size and game.level.foes.size()==size+n,"exact next wave quantity")
		_check(game.level.locked() and not _interact(&"arch"),"living wave blocks crossing")
		_kill(game.level.foes[n])
		if not _reload("wave %d combat" % number):
			return
		_check(game.level.enemies_left()==size-1 and not game.level.foes[n].is_alive(),"no respawn of a fallen member")
		for i: int in range(n+1,n+size):
			_kill(game.level.foes[i])
		_check(trip.kills==size+n and trip.state.streak==trip.kills,"streak and species tally increment per kill")
	_check(not game.level.locked(),"only last wave opens seal")
	_check(game.hud.ambush_sides(Rect2(0,0,560,720))==Vector2i.ZERO,"off-screen pips clear with the seal")
	if _reload("end of ambush"):
		_check(trip.cleared(trip.current) and trip.can_travel(_point(&"arch").dest),"winning roster unlocks route after load")
		_check(game.level.pickups.size()==trip.kills*4 and trip.state.coins==0 and trip.state.crystals==0,"all physical drops persist unpaid")


func _pickups() -> void:
	_enter("r14")
	await _ticks(2)
	var elite := game.level.foes[0]
	_kill(elite)
	if not _check(game.level.pickups.size()==8,"elite fragments into five coins and three crystals"):
		return
	_check(trip.elite_crystals==0 and trip.state.coins==0,"no currency on a distant kill")
	var coin: Pickup = game.level.pickups[0]
	var base := coin.position
	await _ticks(6)
	_check(coin.position.y < base.y and coin.velocity.y<0 and coin.bounces==0,"ballistic ascent before gravity takes over")
	var saved := coin.snapshot()
	if not _reload("airborne coin"):
		return
	coin = game.level.pickups[0]
	_check(coin.position.is_equal_approx(Vector2(saved.pos[0],saved.pos[1])) and is_equal_approx(coin.age,saved.age),"money resumes in flight")
	if not _check(await _until(func() -> bool: return coin.bounces==1,60),"coin ray hits a real floor"):
		return
	_check(coin.velocity.y < 0 and coin.position.y > 231,"floor reverses velocity")
	await _ticks(78)
	var rested: bool = true
	var bank: int = 0
	var shards: int = 0
	for item: Pickup in game.level.pickups:
		rested = rested and item.bounces==Pickup.REST and not item.pull and item.velocity.is_zero_approx()
		if item.kind==&"coin":
			bank += item.value
		else:
			shards += item.value
	_check(rested and bank==40 and shards==6,"drops rest intact over a second outside the magnet radius")
	_check(_point(&"spoils") != null and _point(&"spoils").rank==2 and _point(&"spoils").affix!=&"","elite chest has a golden roll")
	game.level.player.position = Vector2(coin.position.x-93,239)
	await _ticks(2)
	var speed := coin.velocity.length()
	_check(coin.pull and speed>0,"nearby hero captures a resting coin")
	await _ticks(3)
	_check(coin.velocity.length()>speed,"magnet accelerates")
	if not _reload("homing coin"):
		return
	_check(game.level.pickups[0].pull,"pull state persisted")
	game.level.player.position = Vector2(480,239)
	_check(await _until(func() -> bool: return game.level.pickups.is_empty(),56),"all fragments fly to player")
	_check(trip.state.coins==40 and trip.state.crystals==6 and trip.elite_crystals==6 and trip.base_crystals()==0,"elite bank reconciles")
	await _ticks(23)
	var resumed := Run.new()
	_check(resumed.restore(SaveManager.playable_run(2)) and resumed.visit().drops.is_empty() and resumed.elite_crystals==6,"last pickup drives delayed checkpoint")
	if _reload("settled pickup"):
		await _ticks(2)
		_check(game.level.pickups.is_empty() and trip.state.coins==40 and trip.state.crystals==6,"reload never repays money")


func _hidden(label: String) -> void:
	var pad := game.level.touch
	_check(game.menu.visible and get_tree().paused and not pad.overlay_visible() and not pad.is_processing_input(),label+" suspends input before fading")
	_check(not pad._press(39,Vector2(220,610)) and InputRouter.axis().is_zero_approx(),label+" does not steer the hero")
	_check(await _until(func() -> bool: return not pad.visible and is_zero_approx(pad.modulate.a),30),label+" fades while paused")


func _modals() -> void:
	_enter("r0")
	SettingsManager.set_value(&"joystick_mode","floating",false)
	game._show_touch(true)
	await _ticks(2)
	var pad := game.level.touch
	var safe := UiType.safe_rect(screen)
	var attack := pad._button_center(0,safe,pad._layout_scale(safe))
	_check(pad._press(31,Vector2(102,526)) and pad._drag(31,Vector2(218,526)) and InputRouter.axis().x>0.8,"20:9 joystick held")
	_check(pad._press(32,attack) and InputRouter.pressed(&"attack"),"simultaneous touch attack held")
	game.pause_run()
	_check(pad._fingers.is_empty() and not InputRouter.pressed(&"attack") and pad._joystick_id==pad.NO_FINGER,"opening modal cancels both fingers")
	SettingsManager.set_value(&"joystick_mode","fixed",false)
	await _hidden("pause")
	game._choice(1)
	await _hidden("atlas")
	game._choice(-1)
	_check(await _until(func() -> bool: return pad.overlay_visible() and is_equal_approx(pad.modulate.a,1),30),"resume restores requested overlay")
	for kind: StringName in [&"weapon",&"gadget"]:
		if _check(_interact(kind),"start offers " + String(kind)):
			await _hidden(String(kind))
			game._choice(-1)
	_enter("r4")
	game._show_touch(true)
	if _check(_interact(&"altar") and game.menu.options.size()==3 and game.menu.cards,"three relics in altar modal"):
		await _hidden("altar")
		game._choice(0)
		_check(trip.state.relics.size()==1 and game.level.touch.overlay_visible(),"claim returns touch to field")
	_enter("r10")
	game._show_touch(true)
	trip.state.coins = 200
	if _check(_interact(&"shop"),"interact with merchant"):
		await _hidden("shop")
		game._choice(0)
		await _hidden("shop comparison")
		game._choice(-1)
		_check(game._mode==&"shop" and not game.level.touch.visible,"back stays in shop with no one-frame touch leak")
		game._choice(-1)
	game._show_touch(false)
	game.pause_run()
	game._choice(-1)
	await _ticks(12)
	_check(not game.level.touch.visible and not game.level.touch.is_processing_input(),"F9 off survives pause and resume")


func _vaults() -> void:
	_enter("r11")
	trip.arrival = 131.28333
	_check(game.hud.vault_progress(true)=="02:11.28 / 05:00","door timestamp agrees with elapsed seconds")
	trip.arrival = 300.0001
	_check(game.hud.vault_progress(true)=="05:00.01 / 05:00","fractional miss cannot look like a win")
	trip.arrival = 301
	trip.elapsed = 301
	trip.state.best_streak = 24
	_check(not _interact(&"vault_speed") and not _interact(&"vault_chain") and not game.menu.visible,"both sealed doors reject interaction")
	trip.arrival = 300
	_check(game.hud.vault_progress(true)=="05:00.00 / 05:00","exact five minutes remain legible")
	trip.state.best_streak = 25
	trip.state.hp = 15
	trip.state.rally = 13
	game.level.refresh_points()
	_check(_interact(&"vault_speed") and game._mode==&"offer" and game._rank==2,"speed door opens the absolute tier")
	_check(trip.state.hp==trip.state.max_hp and trip.state.rally==0 and trip.state.crystals==15,"heal and 15 crystals paid before weapon choice")
	_check(Weapons.MOD_NAMES[game._affix] in game.menu.eyebrow and "+35%" in game.menu.eyebrow,"comparison names real affix and bonus")
	game._choice(-1)
	if not _reload("refuse speed weapon"):
		return
	trip.state.hp = 88
	_check(_interact(&"vault_speed") and trip.state.hp==88 and trip.state.crystals==15,"declining does not repeat the heal or money")
	var picked := game.menu.choice
	var roll := game._affix
	game._choice(picked)
	_check(trip.state.weapon_mods[picked]==roll and trip.state.weapon_ranks[picked]==2,"accepted roll matches comparison")
	_check(not _interact(&"vault_speed"),"empty equipment chest cannot be used again")
	InputRouter.buffer_action(&"swap_weapons")
	game.level.player._sample_input(Vector2.ZERO,true,0)
	_check(trip.state.weapon_ranks[1-picked]==2 and trip.state.weapon_mods[1-picked]==roll,"in-game X swaps tier and modifier with the weapon")
	if not _reload("swapped +2 and parasol"):
		return
	_check(trip.state.weapon_mods[1-picked]==roll and trip.state.weapon_ranks[picked]==0,"swapped ranks are loadable")
	InputRouter.buffer_action(&"swap_weapons")
	game.level.player._sample_input(Vector2.ZERO,true,0)
	_check(_interact(&"vault_chain") and game._mode==&"bonus" and game.menu.options.size()==3,"chain door gives a three-way choice")
	game._choice(-1)
	_check(trip.state.crystals==15 and trip.state.relics.is_empty(),"cancel before relic pays nothing")
	_interact(&"vault_chain")
	game._choice(1)
	_check(trip.state.relics==[trip.room().offerings[1]] and game._rank==2 and game._mode==&"offer","relic choice transitions to second +2 chest")
	_check(trip.state.crystals==35 and trip.bonus_crystals==35 and trip.base_crystals()==0,"both vault awards reconciled")
	game._choice(-1)
	if not _reload("bonus chest pending"):
		return
	_check(_interact(&"vault_chain") and game._mode==&"offer" and trip.state.relics.size()==1 and trip.state.crystals==35,"only pending weapon restored")
	game._choice(game.menu.choice)
	_check(not _interact(&"vault_chain"),"bonus receipt and weapon receipt both final")
	_check(trip.rating()=="S" and Run.valid_data(trip.serialize()),"both doors resolve to S, valid snapshot")
	game._show_touch(true)
	_check(_interact(&"finish"),"gate asks for confirmation")
	await _hidden("gate")
	game._choice(0)
	await _hidden("result")
	_check(game.menu.report==trip and game.menu.victory and game.last_save==OK,"report references the settled run")
	_check(not SaveManager.has_run(2) and SaveManager.load_meta(2).soul_crystals==35,"one deposit, checkpoint removed")
	_check(SaveManager.settle(2,trip,true)==OK and SaveManager.load_meta(2).soul_crystals==35,"retry is idempotent")
	get_tree().paused = false
