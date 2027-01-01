extends "res://tests/record_m4e.gd"
## One uncut touch-only route. Seed, hands and inputs are the only controls.
## Select a fresh empty save folder with RUN_CAPTURE_DIR. --bolts uses the crossbow.
var archery := false
var _last_release := -300
var _last_ring := -300
var shots_fired := 0
var _seen_ticket := 0
var _watched: Hero


func _revision() -> String:
	return "M4F"


func _depart_from_hub(heat: int, _inspect: bool) -> bool:
	var hub := app.hub
	archery = "--bolts" in OS.get_cmdline_user_args()
	_no_umbrella = archery
	await _hub_go(hub,_station_x(hub,&"weapon_rack"))
	_press(KEY_F)
	await _tick(83)
	_press(KEY_2)
	await _tick(105)
	_press(KEY_3 if archery else KEY_4)
	await _tick(71)
	_press(KEY_4)
	await _tick(16)
	if not await super._depart_from_hub(heat,false): return false
	var expected := Weapons.CROSSBOW if archery else Weapons.WARDEN
	if hero.state.weapon_slots!=[Weapons.MAIN_ID,expected]:
		_error("Unexpected loadout "+str(hero.state.weapon_slots))
		return false
	return true


func _act(action: StringName) -> void:
	# Save the burst for the end of the blood moon sweep. No enemy or clock edits.
	if not archery and is_instance_valid(app.boss_arena) and app.boss_arena.boss.phase==2 and lit_pillar_frames<55:
		if action in [&"ultimate",&"skill",&"gadget_1",&"gadget_2",&"attack"]: return
	super._act(action)


func _guard() -> bool:
	if not hero._action_available(): return false
	if archery:
		if hero.ammunition(1)<=0 or ticks-_last_release<8: return false
		for e: Enemy in game.level.foes:
			if not e.is_alive() or e.process_mode==Node.PROCESS_MODE_DISABLED: continue
			var d:=e.combat_center()-hero.combat_center()
			if d.x*hero.facing>56 and d.x*hero.facing<184 and absf(d.y)<54 and e.kind!=Enemy.SHIELD:
				_act(&"parry")
				_last_release=ticks
				return true
		return false
	if hero.state.parry_cd>0: return false
	for e: Enemy in game.level.foes:
		if not e.is_alive(): continue
		var d:=e.combat_center()-hero.combat_center()
		var soon := e._windup_left>0 and e._windup_left<.11
		if d.length()<(64 if e.kind==Enemy.GOLEM else 42) and (soon or e._lunge_left>0):
			_drive(signf(d.x))
			_act(&"parry")
			return true
	for node: Node in game.level.get_children():
		if node is Wisp and not node.reflected and node.global_position.distance_to(hero.combat_center())<33:
			_act(&"parry")
			return true
	return false


func _observe() -> void:
	super._observe()
	if not is_instance_valid(hero): return
	if hero!=_watched:
		_watched=hero
		_seen_ticket=0
	if hero.magazine.serial>_seen_ticket:
		_seen_ticket=hero.magazine.serial
		shots_fired+=1
		if shots_fired<=5 or shots_fired%8==0: _stamp("Crossbow fired "+str(shots_fired))
	if hero._cast_pose==&"parry" and hero._cast_left>0 and ticks-_last_ring>18:
		_stamp("Perfect guard "+String(hero.state.guard_id()))
		_last_ring=ticks


func _climb_up() -> void:
	_drive(0)
	_drive(0,true)
	var pad := _pad()
	var movement := InputEventScreenDrag.new()
	movement.index=0
	movement.position=pad._joystick_start-Vector2(0,Controls.JOYSTICK_RADIUS*pad._layout_scale(Type.safe_rect(get_viewport())))
	events.store_line("%d,%d,0,drag,%.5f,%.5f"%[Engine.get_process_frames(),Engine.get_physics_frames(),movement.position.x,movement.position.y])
	get_viewport().push_input(movement,true)
	_last_drift=Vector2.UP
	drags+=1


func _fight(urgent: bool=true, spend_q: bool=true) -> void:
	await super._fight(urgent,spend_q)
	if bad or game.run.room().kind!=Gen.START: return
	var chain_x: float=game.run.room().acts[3]+396
	await _go(chain_x)
	if bad: return
	_stamp("Climb start "+str(hero.position))
	_climb_up()
	await _tick(23)
	if not hero.on_chain():
		_error("Climb not latched at "+str(hero.position))
		return
	_drive(0)
	await _tick(15)
	_stamp("Slide down "+str(hero.position))
	_drive(0,true)
	await _tick(10)
	_climb_up()
	for i: int in 70:
		await _tick()
		if hero._climb.vault_left>0: break
	_stamp("Vault "+str(hero.position))
	_drive(0)
	await _tick(15)
	if not hero.is_on_floor() or absf(hero.position.y-152)>1.0:
		_error("Failed chain dismount "+str(hero.position))
		return
	_stamp("Chain landed "+str(hero.position))
