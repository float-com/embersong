extends "res://tests/record_m3b.gd"
## Screen gestures only, from a blank slot to a settled victory. Optional
## RUN_CAPTURE_DIR must point to an isolated directory, never to player data.
const Field = preload("res://src/ui/field_menu.gd")
var artifact: String
var timeline: Array[Dictionary] = []
var events: FileAccess
var trace: FileAccess
var last_room := ""
var goal_met := false
var jumps := 0
var tap_counts := {}
var last_bgm := &""
var seen_kill := false
var reload_check := false
var lit_pillar_frames := 0
var landed_high := false
var seen_acts := {}
var engaged := {}
var doors := 0
var stick_mode := "fixed"
var seen_zones: Array[String] = []
var longest_stall := 0
var _idle_ticks := 0
var _lastx := -1.0
var _last_hp := -1.0
var _last_drift := Vector2.INF

func _revision() -> String:
	return "M4E"


func _launch() -> void:
	artifact = OS.get_environment("RUN_CAPTURE_DIR")
	if artifact.is_empty():
		artifact = OS.get_temp_dir().path_join("m4e-run-%s"%Time.get_ticks_usec())
	if DirAccess.make_dir_recursive_absolute(artifact)!=OK:
		get_tree().quit(41)
		return
	var args := OS.get_cmdline_user_args()
	reload_check = "--reopen" in args
	stick_mode = "floating" if "--floating" in args else "fixed"

	temp = artifact.path_join("saves")
	if reload_check: artifact = artifact.path_join("reopen")
	if DirAccess.make_dir_recursive_absolute(artifact)!=OK:
		get_tree().quit(41)
		return
	events = FileAccess.open(artifact.path_join("touch.csv"),FileAccess.WRITE)
	trace = FileAccess.open(artifact.path_join("trace.csv"),FileAccess.WRITE)
	if not events or not trace:
		get_tree().quit(42)
		return
	events.store_line("frame,tick,id,event,x,y")
	trace.store_line("frame,tick,area,x,y,vx,vy,hp,energy,foes,kills,boss_hp,phase,paused")
	SaveManager.configure_directory(temp)
	SettingsManager.configure_path(artifact.path_join("settings.cfg"))
	SettingsManager.set_value(&"touch_mode","on")
	SettingsManager.set_value(&"master_volume",0.55)
	SettingsManager.set_value(&"joystick_mode",stick_mode)
	if DisplayServer.get_name() == "headless":
		get_window().size = Vector2i(1600,720)
	PlayClock.capture_fps = 60
	touch = true
	film = true
	speedrun = true
	checking = "--audit" in args
	set_physics_process(checking)
	var rev := _revision()
	app = Scene.instantiate() as App
	app.fixed_seed = "7728"
	app.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(app)
	var captured_seed := app.fixed_seed
	_start_frame = Engine.get_process_frames()
	print(rev,"_RUN revision=",rev," seed=",app.fixed_seed," layout=",app.layout_version," version=",app.expedition_version," viewport=",get_viewport().get_visible_rect().size," driver=",DisplayServer.get_name()," stick=",stick_mode," slot=",SaveManager.slot_state(1))
	if reload_check:
		await _inspect_after_restart()
	elif SaveManager.has_run(1) or not SaveManager.peek_meta(1).is_empty() and not SaveManager.peek_meta(1).get("settled_run","").is_empty():
		_error("A fresh empty slot is required")
	else:
		await _route()
	if not goal_met and not bad:
		_error("Unfinished run")
	get_tree().paused = false
	if is_instance_valid(app):
		app.process_mode = Node.PROCESS_MODE_DISABLED
	HitstopManager.clear()
	SfxSynth.stop_bgm()
	for n: int in 42:
		await get_tree().process_frame
	if is_instance_valid(app): app.free()
	var report := {"revision":rev,"seed":captured_seed,"success":goal_met and not bad,"stick":stick_mode,"taps":taps,"drags":drags,"jumps":jumps,"actions":tap_counts,"areas":seen_zones,"events":timeline,"wall_stall":longest_stall,"frames":Engine.get_process_frames(),"movement_samples":ticks,
		"acts":seen_acts,"monsters":engaged,"pillars":lit_pillar_frames,"doors":doors,"triple":landed_high,"snapshots":snapshots}
	var log := FileAccess.open(artifact.path_join("run.json"),FileAccess.WRITE)
	log.store_string(JSON.stringify(report,"\t",false,true))
	log.close()
	events.close()
	trace.close()
	print(rev,"_RUN_COMPLETE success=",goal_met and not bad," fingers=",taps," drags=",drags," jumps=",jumps," max_stall_ticks=",longest_stall," actions=",tap_counts," areas=",seen_zones)
	get_tree().quit(0 if goal_met and not bad else 1)

func _stamp(label: String) -> void:
	var f := Engine.get_process_frames()
	timeline.append({"frame":f,"label":label})
	print(_revision()," [%03d.%02d s | %06d] %s" % [f/60,roundi(f%60*100.0/60.0),f,label])

func _menu() -> Field:
	if is_instance_valid(app.hub): return app.hub.menu
	if is_instance_valid(app.dungeon): return app.dungeon.menu
	if is_instance_valid(app.boss_arena): return app.boss_arena.menu
	return app.menu

func _pad() -> Controls:
	if is_instance_valid(app.hub): return app.hub.touch
	if is_instance_valid(app.dungeon) and is_instance_valid(app.dungeon.level): return app.dungeon.level.touch
	if is_instance_valid(app.boss_arena): return app.boss_arena.touch
	return null

func _finger(id: int, at: Vector2, held: bool) -> void:
	if bad: return
	events.store_line("%d,%d,%d,%s,%.5f,%.5f" % [Engine.get_process_frames(),Engine.get_physics_frames(),id,"down" if held else "up",at.x,at.y])
	super._finger(id,at,held)

func _press(key: Key) -> void:
	if bad: return
	if key == KEY_ENTER and app.title.visible:
		_stamp("Start game")
		_tap(app.title.item_rect(app.title.primary_index()).get_center())
		return
	if key == KEY_F:
		_act(&"interact")
		return
	var menu := _menu()
	if not is_instance_valid(menu) or not menu.visible:
		_error("No menu to tap for key %s" % key)
		return
	if key == KEY_ESCAPE:
		_stamp("Dismiss "+menu.title)
		_tap(menu._back_rect().get_center())
	elif key >= KEY_1 and key <= KEY_6:
		var i := int(key)-KEY_1
		if i >= menu.options.size() or not menu.options[i].enabled:
			_error("Inactive choice %s [%s]" % [menu.title,i])
			return
		_stamp("Select %s / %s" % [menu.title,menu.options[i].label])
		_tap(menu._item_rect(i).get_center())
	else:
		_error("Unsupported touch mapping "+str(key))

func _button(action: StringName) -> Vector2:
	if bad: return Vector2.ZERO
	var pad := _pad()
	if is_instance_valid(pad) and pad.overlay_visible():
		var safe := Type.safe_rect(get_viewport())
		for i: int in Controls.ACTIONS.size():
			if pad.button_visible(i) and pad._action(i)==action:
				return pad._button_center(i,safe,pad._layout_scale(safe))
	_error("Missing visible input %s in %s" % [action,last_room])
	return Vector2.ZERO

func _jump(held: bool) -> void:
	if bad: return
	var pad := _pad()
	if not is_instance_valid(pad) or not pad.overlay_visible(): return
	if pad._fingers.has(1):
		_finger(1,_button(&"jump"),false)
	if held:
		jumps += 1
		_finger(1,_button(&"jump"),true)

func _act(action: StringName) -> void:
	if bad: return
	tap_counts[action] = int(tap_counts.get(action,0))+1
	if action in [&"ultimate",&"use_flask",&"skill"]:
		_stamp("Action "+String(action))
	if action == &"pause":
		_tap(app.dungeon.hud.pause_box().get_center())
	elif action == &"map":
		_tap(app.dungeon.hud.map_box().get_center())
	else:
		_tap(_button(action))

func _drive(x: float, down: bool = false) -> void:
	if bad: return
	var pad := _pad()
	if not is_instance_valid(pad) or not pad.overlay_visible(): return
	if x==0 and not down:
		if pad._joystick_id == 0:
			_finger(0,pad._joystick_start,false)
			_last_drift = Vector2.INF
		return
	var safe := Type.safe_rect(get_viewport())
	var k := pad._layout_scale(safe)
	if pad._joystick_id != 0:
		var home := Controls._home(safe,k)
		_finger(0,home if stick_mode=="fixed" else home+Vector2(67,-44),true)
		_last_drift = Vector2.INF
	if pad._joystick_id != 0:
		_error("No left joystick response")
		return
	var dir := Vector2(x,float(down)).limit_length()
	if dir.is_equal_approx(_last_drift): return
	_last_drift = dir
	var distance := (0.10+0.90*dir.length())*Controls.JOYSTICK_RADIUS*k
	if stick_mode=="floating":
		distance /= 1.7
	var move := InputEventScreenDrag.new()
	move.index = 0
	move.position = pad._joystick_start+dir.normalized()*distance
	events.store_line("%d,%d,0,drag,%.5f,%.5f" % [Engine.get_process_frames(),Engine.get_physics_frames(),move.position.x,move.position.y])
	get_viewport().push_input(move,true)
	drags += 1

func _hold(frames: int) -> void:
	if bad: return
	await _tick(maxi(frames,68))

func _tick(count: int = 1) -> void:
	for n: int in count:
		if bad: return
		await super._tick(1)
		_observe()

func _observe() -> void:
	if not is_instance_valid(app): return
	var room := "cover"
	var f := Engine.get_process_frames()
	var p: Hero
	var foes := 0
	var kills := 0
	var hp_boss := -1.0
	var phase := 0
	if is_instance_valid(app.hub):
		room = "hub"
		p = app.hub.player
	elif is_instance_valid(app.dungeon) and is_instance_valid(app.dungeon.level):
		room = app.dungeon.run.current
		p = app.dungeon.level.player
		foes = app.dungeon.level.enemies_left()
		kills = app.dungeon.run.kills
		var level := app.dungeon.level
		if level.room.is_wing():
			var act := level.room.act_index(p.position.x)
			var label: String = Gen.Wings.ACT_NAMES[level.room.kind][act]
			if not seen_acts.has(label):
				seen_acts[label] = f
				_stamp("Act "+label+" at "+str(p.position.round()))
		for e: Enemy in level.foes:
			if e.kind<8 or engaged.has(str(e.kind)) or not e.is_alive(): continue
			if (e._windup_left>0 or e._lunge_left>0) and absf(e.position.x-p.position.x)<300:
				engaged[str(e.kind)] = f
				_stamp("Enemy tell "+str(e.kind)+" at "+str(e.position.round()))
		if room != last_room:
			_stamp("Enter %s %s foes=%d hp=%.1f" % [room,Gen.NAMES.get(app.dungeon.run.room().kind,"?"),foes,p.state.hp])
	elif is_instance_valid(app.boss_arena):
		var arena := app.boss_arena
		room = "settlement" if arena.ended else "boss"
		p = arena.player
		kills = arena.run.kills
		hp_boss = arena.boss.health
		phase = arena.boss.phase
		for pillar: Dictionary in arena.boss.pillars:
			if pillar.age >= pillar.delay+pillar.warn and pillar.age < pillar.delay+pillar.warn+pillar.life:
				if lit_pillar_frames==0: _stamp("Live red plum eruption")
				lit_pillar_frames += 1
				break
		if not seen_kill and hp_boss<=0.0:
			seen_kill=true
			_stamp("Boss falls hp=%.2f player=%.2f" % [hp_boss,p.state.hp])
	if room != last_room:
		if room in ["hub","cover","boss","settlement"]: _stamp("Enter "+room)
		last_room=room
		seen_zones.append(room)
	if SfxSynth._bgm_track != last_bgm:
		last_bgm=SfxSynth._bgm_track
		_stamp("Music "+String(last_bgm))
	if not is_instance_valid(p): return
	if _last_hp != p.state.hp:
		if _last_hp >= 0: print("HP %d %s %.2f -> %.2f" % [f,room,_last_hp,p.state.hp])
		_last_hp=p.state.hp
	if absf(InputRouter.axis().x)>0.5 and absf(p.position.x-_lastx)<0.05 and p.is_on_floor() and p.is_on_wall() and not get_tree().paused:
		_idle_ticks+=1
		longest_stall=maxi(longest_stall,_idle_ticks)
	else: _idle_ticks=0
	_lastx=p.position.x
	if f%3 == 0:
		trace.store_line("%d,%d,%s,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%d,%d,%.2f,%d,%d" % [f,ticks,room,p.position.x,p.position.y,p.velocity.x,p.velocity.y,p.state.hp,p.state.energy,foes,kills,hp_boss,phase,int(get_tree().paused)])
	if f>30000 and not bad:
		_error("Input route timed out")

func _route() -> void:
	_stamp("Blank slot 1, heat 0, start")
	await _tick(144)
	_press(KEY_ENTER)
	await _tick(83)
	if not await _depart_from_hub(0,false): return
	if not await _traverse_to_boss_gate(_no_umbrella): return
	var arena: BossArenaScript = await _enter_boss_through_gate()
	if not is_instance_valid(arena): return
	var stats: Dictionary = await _fight_boss(arena,not _no_umbrella)
	if bad: return
	var settlement := SaveManager.last_settlement_result.duplicate(true)
	var meta := SaveManager.peek_meta(1)
	_stamp("Outcome hp=%.2f kills=%d parries=%d breaks=%d p2=%s clear=%s rating=%s clocks=%.2f" % [stats.hero_hp,arena.run.kills,arena.run.parries,stats.parry_breaks,stats.saw_p2,stats.cleared,arena.run.rating(),arena.run.elapsed])
	if not (arena.ended and arena.cleared and arena.run.boss_defeated and arena.last_save == OK and stats.saw_p2 and seen_kill and arena.menu.visible):
		_error("Did not receive a genuine victory")
		return
	if not landed_high or lit_pillar_frames<12 or engaged.size()!=4 or seen_acts.size()!=11 or doors!=4:
		_error("Missing filmed milestone "+str([landed_high,lit_pillar_frames,engaged,seen_acts,doors]))
		return
	var file := FileAccess.open(artifact.path_join("receipt.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(settlement,"\t",false,true))
	file.close()
	if not (meta.get("settled_run","") == arena.run.run_id and int(meta.get("highest_heat",-1)) == 1 and int(meta.get("boss_kills",0)) == 1 and not SaveManager.has_run(1)):
		_error("Unexpected save state following victory "+str(meta.keys()))
		return
	_stamp("Paid crystals=%d heat=%d victories=%d" % [meta.soul_crystals,meta.highest_heat,meta.boss_kills])
	await _tick(246)
	_press(KEY_1)
	await _tick(119)
	if not is_instance_valid(app.hub) or SaveManager.peek_meta(1).get("settled_run","")!=settlement.get("run_id","missing") or SaveManager.has_run(1):
		_error("Victory did not return to the hub cleanly")
		return
	_stamp("Returned to hub, persisted receipt and no active checkpoint")
	SfxSynth.stop_bgm()
	await _tick(38)
	goal_met=true

func _inspect_after_restart() -> void:
	await _tick(8)
	var meta := SaveManager.peek_meta(1)
	_stamp("Cold start slot=%s continue=%s victories=%s heat=%s crystals=%s" % [SaveManager.slot_state(1),app.title.can_continue(),meta.get("boss_kills"),meta.get("highest_heat"),meta.get("soul_crystals")])
	if app.title.can_continue() or SaveManager.has_run(1) or int(meta.get("highest_heat",0)) != 1 or int(meta.get("boss_kills",0))!=1:
		_error("Cold boot meta failure")
		return
	_press(KEY_ENTER)
	await _tick(24)
	if not await _depart_from_hub(1,false): return
	var reloaded := SaveManager.peek_meta(1)
	goal_met = app.dungeon.run.heat == 1 and reloaded.soul_crystals==meta.soul_crystals and int(reloaded.boss_kills)==1
	_stamp("Heat 1 launched with no repeated payout "+str(goal_met))

func _guard() -> bool:
	if hero.state.parry_cd<=0 and hero._action_available():
		for foe: Enemy in game.level.foes:
			if not foe.is_alive() or not foe.family: continue
			var diff := foe.combat_center()-hero.combat_center()
			if foe._lunge_left>0 and absf(diff.x)<54 and absf(diff.y)<40:
				_act(&"parry")
				return true
	return super._guard()


func _danger(dx: float) -> bool:
	if super._danger(dx): return true
	for foe: Enemy in game.level.foes:
		var diff := foe.position-hero.position
		# If a collision with a charging enemy is supporting the feet,
		# step to its side instead of issuing a drop through solid terrain.
		if foe.is_alive() and hero.is_on_floor() and not hero._on_one_way_platform() and diff.y>=21 and diff.y<=43 and absf(diff.x)<22:
			_drive(-1 if diff.x>=0 else 1)
			return true
		if foe.family and foe.family.ticking() and foe.family.death_left<.18 and diff.length()<70 and hero._can_dash():
			_drive(-1 if diff.x>=0 else 1)
			_act(&"dash")
			return true
	return false


func _triple() -> void:
	var reward: Stage.Point
	for site: Stage.Point in game.level.points:
		if site.type==&"scroll" and site.at.y<100: reward = site
	if reward==null:
		_error("High board missing")
		return
	_drive(1)
	while hero.position.x<reward.at.x-136 and not bad:
		await _tick()
	_stamp("Triple takeoff %s, 3 frame taps 6 apart"%hero.position)
	var stable := 0
	for frame: int in 85:
		if bad: return
		if frame in [0,6,12]: _jump(true)
		if frame in [3,9,15]: _jump(false)
		var gap := reward.at.x-hero.position.x-hero.velocity.x*.059
		_drive(clampf(gap/15,-1,1) if absf(gap)>2 else 0.0)
		await _tick()
		if hero.is_on_floor() and absf(hero.position.y-reward.at.y)<1:
			stable += 1
			if stable>=8: break
		else:
			stable = 0
	_drive(0)
	if stable<8 or game.level.nearest()!=reward:
		_error("Failed high board %s"%hero.position)
		return
	landed_high = true
	_stamp("Landed directly on %s, stabilized %d ticks"%[hero.position,stable])
	_act(&"interact")
	await _tick(4)
	await _choice(0)


func _arch(dest: String) -> void:
	var target: Stage.Point
	for p: Stage.Point in game.level.points:
		if p.type==&"arch" and p.dest==dest: target = p
	if not is_instance_valid(target) or game.level.locked():
		_error("No open arch to "+dest)
		return
	if target.at.y<Gen.FLOOR_Y:
		await _use(&"arch",dest)
		doors += 1
		return
	for i: int in 410:
		if bad: return
		var d := target.at-hero.position
		_drive(signf(d.x))
		if game.level.nearest()==target and _pad().button_visible(8) and absf(d.x)<14:
			var target_finger := _pad()._joystick_id
			_act(&"interact")
			await _tick(3)
			if game.run.current!=dest or game.last_save!=OK or _pad()._joystick_id!=target_finger or target_finger!=0:
				_error("Interrupted crossing "+dest)
				return
			doors += 1
			hero = game.level.player
			_stamp("Stick retained into %s x=%.2f vx=%.2f"%[dest,hero.position.x,hero.velocity.x])
			return
		if hero.is_on_floor() and d.y>20:
			_drive(0,true)
			_jump(true)
		else: _jump(false)
		await _tick()
	_error("Could not reach the arch "+dest)


func _traverse_to_boss_gate(_replace: bool) -> bool:
	if game.run.room().layout!=Gen.SEAMLESS_V4:
		_error("Expected default layout 4")
		return false
	await _triple()
	if bad: return false
	for dest: String in ["r1","r2","r3","r4"]:
		_status()
		await _fight()
		if bad: return false
		var hall := game.run.room()
		if hall.is_wing():
			if hall.kind!=Gen.AMBUSH:
				await _use(&"altar")
				await _choice(0)
			for site: Stage.Point in game.level.points:
				if site.type==&"heal" and not site.used and site.at.x>hall.width-256 and hero.state.hp<hero.state.max_hp-1:
					await _go(site.at.x,site.at.y)
					if bad: return false
					_act(&"interact")
					await _tick(12)
			if hall.kind==Gen.START:
				_act(&"map")
				await _tick(4)
				await _back()
		await _arch(dest)
		if bad: return false
	if game.run.current!=game.run.map.gate_id: return false
	if game.run.speed_open():
		await _use(&"vault_speed")
		await _back()
	return not bad
