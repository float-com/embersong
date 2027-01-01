extends "res://tests/record_expedition.gd"
## Run with --fixed-fps 60, with or without Movie Maker. The same inputs move
## a live player through a seeded game, including both directions of the towers.
## No actor repositioning, grants, forced kills or level transitions.
const Gen = preload("res://src/core/dungeon_generator.gd")
const PlayClock = preload("res://src/core/play_clock.gd")
const Type = preload("res://src/ui/ui_type.gd")
const Controls = preload("res://src/ui/touch_controls.gd")
const TRAVEL_STICK: float = 0.8
var checking: bool = false
var snapshots: int = 0
var projectile_frames: int = 0
var drop_frames: int = 0
var pending_frames: int = 0
var sweep_frames: int = 0
var taps: int = 0
var drags: int = 0
var touch: bool = false
var tour: bool = false
var staff: bool = false
var survey: bool = false
var speedrun: bool = false
var last_danger: int = -50
var last_chase_hop: int = -50


func _configure() -> void:
	PlayClock.capture_fps = 60
	checking = "--audit" in OS.get_cmdline_user_args()
	set_physics_process(checking)
	touch = "--touch" in OS.get_cmdline_user_args()
	if not film:
		# The dummy display starts at 64×64 even with --resolution. Size the
		# window itself so the shipping expand settings and hitboxes are used.
		get_window().size = Vector2i(1600,720) if touch else Vector2i(1280,720)
		# Optionally reproduce the whole recorded input timeline, including
		# menu dwell. A few of these inputs change which tick a trap fires on.
		film = "--movie-timing" in OS.get_cmdline_user_args()
	tour = "--tour" in OS.get_cmdline_user_args()
	survey = tour or "--survey" in OS.get_cmdline_user_args()
	staff = "--staff" in OS.get_cmdline_user_args()
	speedrun = "--rush" in OS.get_cmdline_user_args()
	# Historical routing, room ids and settlement assertions belong to v3.
	app.layout_version = Gen.M35
	app.expedition_version = Builder.Run.LEGACY_V2
	app.fixed_seed = "7729" if survey else "7726"


# Optional checkpoint stress test. Sample the running game, not scripted
# poses, then deserialize into an independent run without reloading the level.
func _physics_process(_delta: float) -> void:
	if not checking or bad or Engine.get_physics_frames()%30 or get_tree().paused:
		return
	if not is_instance_valid(game) or game.ended or game._transitioning or not is_instance_valid(hero):
		return
	game.level.capture()
	var current := game.run
	var raw: Dictionary = JSON.parse_string(JSON.stringify(current.serialize(),"",true,true))
	var restored := Builder.Run.new()
	if not restored.restore(raw):
		_error("invalid live checkpoint, frame %d" % Engine.get_physics_frames())
		return
	var rebuilt: Dictionary = JSON.parse_string(JSON.stringify(restored.serialize(),"",true,true))
	for key: String in raw:
		if raw[key] != rebuilt.get(key):
			_error("checkpoint drift in %s, frame %d" % [key,Engine.get_physics_frames()])
			return
	snapshots += 1
	projectile_frames += int(not raw.combat.shots.is_empty())
	drop_frames += int(not current.visit().drops.is_empty())
	pending_frames += int(current.visit().wave_left>0)
	sweep_frames += int(raw.combat.hero.has("sweep"))


# Touch runs go through the viewport, including all title and menu choices.
# F9 is the only keyboard event, to show the mobile controls on desktop.
func _finger(id: int, at: Vector2, held: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = at
	event.pressed = held
	get_viewport().push_input(event,true)
	if held:
		taps += 1


func _tap(at: Vector2) -> void:
	_finger(2,at,true)
	_finger(2,at,false)


func _press(key: Key) -> void:
	if not touch or key == KEY_F9:
		super._press(key)
	elif key == KEY_ENTER and app.title.visible:
		_tap(app.title.item_rect(0 if app.title.can_continue() else 1).get_center())
	elif key == KEY_ESCAPE and game.menu.visible:
		_tap(game.menu._back_rect().get_center())
	elif key >= KEY_1 and key <= KEY_6 and game.menu.visible:
		_tap(game.menu._item_rect(key-KEY_1).get_center())
	else:
		_error("unexpected menu action")


func _drive(x: float, down: bool = false) -> void:
	if not touch:
		super._drive(x,down)
		return
	if not is_instance_valid(hero) or bad:
		return
	var overlay := game.level.touch
	if x == 0 and not down:
		if overlay._joystick_id == 0:
			_finger(0,overlay._joystick_start,false)
		return
	if hero.is_on_floor() and game.level.enemies_left()==0:
		x *= TRAVEL_STICK
	var safe := Type.safe_rect(get_viewport())
	var scale := overlay._layout_scale(safe)
	if overlay._joystick_id != 0:
		_finger(0,Vector2(safe.position.x+145*scale,safe.end.y-117*scale),true)
	if overlay._joystick_id != 0:
		_error("stick not responding")
		return
	var dir := Vector2(x,float(down)).limit_length()
	# Invert the physical deadzone, leaving the overlay to do the mapping.
	var distance := (0.14+0.86*dir.length()) * Controls.JOYSTICK_RADIUS * scale
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.position = overlay._joystick_start + dir.normalized()*distance
	get_viewport().push_input(event,true)
	drags += 1


func _button(action: StringName) -> Vector2:
	var safe := Type.safe_rect(get_viewport())
	var overlay := game.level.touch
	for i: int in Controls.ACTIONS.size():
		if overlay._action(i) == action:
			return overlay._button_center(i,safe,overlay._layout_scale(safe))
	_error("missing touch control "+String(action))
	return Vector2.ZERO


func _jump(held: bool) -> void:
	if not touch:
		super._jump(held)
		return
	if bad or not is_instance_valid(hero):
		return
	var button := _button(&"jump")
	if game.level.touch._fingers.has(1):
		_finger(1,button,false)
	if held:
		_finger(1,button,true)


func _act(action: StringName) -> void:
	if not touch:
		super._act(action)
	elif action == &"pause":
		_tap(game.hud.pause_box().get_center())
	elif action == &"map":
		_tap(game.hud.map_box().get_center())
	else:
		_tap(_button(action))


func _status() -> void:
	super._status()
	if is_instance_valid(game) and game.run:
		print("frame %d    %.2fs   chain %d/%d   bank %d   roll %s" % [
			Engine.get_process_frames(),game.run.elapsed,game.run.state.streak,game.run.state.best_streak,
			game.run.state.crystals,game.run.state.drawn_weapon()])


func _guard() -> bool:
	if super._guard():
		return true
	if not hero.state.weapon_slots.has(Weapons.OFF_ID) or hero.state.parry_cd>0 or not hero._action_available():
		return false
	for foe: Enemy in game.level.foes:
		if not foe.is_alive():
			continue
		var d := foe.combat_center()-hero.combat_center()
		var release: bool = foe._windup_left>0 and foe._windup_left<0.105
		if (foe.kind==Enemy.BAT and foe._lunge_left>0 and d.length()<37
				or foe.kind==Enemy.SHIELD and (release or foe._lunge_left>0) and d.length()<43
				or foe.kind==Enemy.GOLEM and not foe.smash and release and d.length()<65):
			_act(&"parry")
			return true
	return false


func _danger(dx: float) -> bool:
	if ticks-last_danger<9 or hero._dash_left>0 or hero._hurt_left>0:
		return false
	for foe: Enemy in game.level.foes:
		if not foe.is_alive() or foe._windup_left<=0 or foe._windup_left>0.19:
			continue
		var d := foe.global_position-hero.position
		if ((foe.kind==Enemy.MAGE and absf(foe.aim.x-hero.position.x)<37)
				or (foe.kind==Enemy.GOLEM and foe.smash and absf(d.x)<80)):
			if hero._can_dash():
				_drive(signf(d.x))
				_act(&"dash")
				last_danger = ticks
				return true
	if not hero.is_on_floor() or hero.position.y<236:
		return false
	for trap: Vector3i in game.level.room.hazards:
		if trap.z==Gen.FIRE and game.run.visit().hazard_clock>1.46 and game.run.visit().hazard_clock<2.91:
			continue
		var offset: float = trap.x-hero.position.x
		if absf(offset)>57 or (absf(offset)>31 and dx*offset<=0):
			continue
		var dir := signf(dx) if dx!=0 else -signf(offset)
		_drive(dir)
		if hero._can_dash() and absf(offset)<39 and absf(offset)>22:
			_act(&"dash")
		else:
			_jump(true)
		last_danger = ticks
		return true
	return false


func _go(x: float, y: float = 240) -> void:
	if bad:
		return
	for i: int in 700:
		if bad:
			return
		var p := hero.position
		var dx: float = x-p.x
		var dir := signf(dx) if absf(dx)>4 else 0.0
		if hero.is_on_floor() and absf(dx)<7 and absf(p.y-y)<3:
			_drive(0)
			await _tick(5)
			return
		if hero.is_on_floor() and hero.is_on_wall() and dir!=0.0 and ticks-last_chase_hop>24:
			last_chase_hop = ticks
			_drive(dir)
			_jump(true)
			await _tick(3)
			_jump(false)
		elif hero.is_on_floor() and p.y<y-3:
			_drive(0,true)
			_jump(true)
			await _tick()
			_jump(false)
		elif hero.is_on_floor() and p.y>y+3:
			var to := _step_up(x,y)
			await _leap(to.x,to.y)
		else:
			var escaping: bool = false
			if speedrun and hero._can_dash():
				for foe: Enemy in game.level.foes:
					var gap := foe.position-p
					if foe.is_alive() and absf(gap.y)<35 and gap.x*dir>0 and gap.x*dir<50:
						_drive(dir)
						_act(&"dash")
						escaping = true
						break
			if not escaping and not _danger(dir):
				if hero.velocity.y>=0:
					_jump(false)
				_drive(dir)
				_guard()
			await _tick()
	_error("blocked on route to "+str(Vector2(x,y)))


func _step_up(x: float, y: float) -> Vector2:
	var p := hero.position
	if p.y-y<101:
		return Vector2(x,y)
	var best := INF
	var waypoint := Vector2(x,y)
	for surface: Rect2i in game.run.room().platforms:
		var spot := Vector2(surface.get_center().x,surface.position.y)
		var rise: float = p.y-spot.y
		if rise<4 or rise>104 or spot.y<y-3:
			continue
		var reach := absf(p.x-spot.x)
		var cost := absf(spot.x-x)*0.4 + reach*0.32 + maxf(0,reach-128)*2.2 - rise
		if cost<best:
			best = cost
			waypoint = spot
	return waypoint


# Aim through the actual slab over the sealing floor, including the
# asymmetric approach where part of the opening sits above a stair.
func _chase_crypt(below: bool, toward: float) -> void:
	var room := game.run.room()
	var slab := room.slabs[0]
	var slit := float(slab.get_center().x)+9.0
	var start_y := float(slab.position.y)
	if not hero.is_on_floor():
		_drive(clampf((slit-hero.position.x)/16.0,-1,1))
		_jump(false)
		await _tick()
		return
	if below and hero.position.y<start_y-2:
		_drive(0,true)
		_jump(true)
		await _tick()
		_jump(false)
		return
	var delta := slit-hero.position.x
	if absf(delta)>7:
		_drive(clampf(delta/20.0,-1,1))
		if hero.is_on_wall() and ticks-last_chase_hop>24:
			last_chase_hop = ticks
			_jump(true)
			await _tick(3)
			_jump(false)
		await _tick()
		return
	_drive(0)
	if below:
		if not hero._action_available():
			await _tick()
			return
		_jump(true)
		await _tick(11)
		_jump(false)
		_drive(0,true)
		await _tick()
		_jump(true)
		await _tick(2)
		_jump(false)
		_drive(0)
		await _tick(19)
		print("CHASE_DIVE ",game.run.current," ",hero.position)
	else:
		_jump(true)
		for j: int in 48:
			if bad: return
			await _tick()
			if j>2 and hero.is_on_floor(): break
			if j>1 and hero.velocity.y>=0 and hero.air_jumps_used==0: _jump(true)
			if hero.position.y<start_y-7:
				_drive(toward)
		_jump(false)


func _fight(urgent: bool = true, spend_q: bool = true) -> void:
	if bad:
		return
	var state := hero.state
	var fan: bool = state.drawn_weapon()==Weapons.FAN
	var reach: float = 105 if fan else (58 if state.drawn_weapon()==Weapons.SCYTHE else 38)
	var prior_x := hero.position.x
	var prior_dir := 0.0
	var stalled := 0
	for i: int in 3600:
		if bad:
			return
		if game.level.enemies_left()==0:
			if game.level.locked():
				_drive(0)
				await _tick()
				continue
			break
		var nearest: Enemy
		var best := INF
		var marks := 0
		var leading := INF
		if game.level.room.is_wing():
			for foe: Enemy in game.level.foes:
				if foe.is_alive(): leading = minf(leading,foe.position.x)
		for foe: Enemy in game.level.foes:
			if foe.is_alive():
				var diff: Vector2 = foe.position - hero.position
				var dist: float = absf(diff.x) + absf(diff.y)*1.18
				# Finish high perches before sprinting another screen east.
				if game.level.room.is_wing() and diff.y < -90 and absf(diff.x) < 126:
					dist = absf(diff.x)*.7 - diff.y*.28
				if foe.position.y>Gen.FLOOR_Y+22.0 and hero.position.y<=Gen.FLOOR_Y+20:
					dist += 155
				if foe.kind==Enemy.MAGE:
					dist *= 0.85
				if foe.position.x>leading+242:
					dist += 1250
				if dist<best:
					best=dist
					nearest=foe
				marks += foe.blossom.stacks
		if not game.level.room.crypts.is_empty():
			var under := nearest.position.y>Gen.FLOOR_Y+22.0
			if under != (hero.position.y>Gen.FLOOR_Y+20.0):
				await _chase_crypt(under,signf(nearest.position.x-hero.position.x))
				continue
		var d := nearest.combat_center()-hero.combat_center()
		var h := absf(d.x)
		var face := signf(d.x)
		var line: bool = absf(d.y)<(21 if fan else 24)
		var dx: float = face if h>reach*0.76 or (not line and h>22) else 0
		var retreat := hero.position.x-face*60
		if fan and h<62 and line and nearest.kind in [Enemy.GUARD,Enemy.SHIELD] and retreat>25 and retreat<game.run.room().walk_end()-20:
			dx = -face
		if state.hp<39 and state.flasks_remaining>0 and state.curse==0:
			_act(&"use_flask")
		for k: int in 2:
			if state.gadget_cds[k]>0:
				continue
			var gadget: StringName = state.gadget_slots[k]
			if ((gadget==Gadgets.LANTERN and best<328)
				or (gadget==Gadgets.SEAL and marks>=2)
				or (gadget==Gadgets.BOMB and h>48 and h<171 and hero.facing==face and line)):
				_act(&"gadget_1" if k==0 else &"gadget_2")
		# Only assist a held chase against a real riser. Do not interrupt
		# stationary attacks, intentional drops, hit reactions or air control.
		var blocked := dx!=0.0 and dx==prior_dir and absf(hero.position.x-prior_x)<.35
		prior_x = hero.position.x
		prior_dir = dx
		stalled = stalled+1 if blocked and hero.is_on_floor() and hero.is_on_wall() else 0
		if stalled>=2 and ticks-last_chase_hop>=24 and hero._action_available() and h>reach:
			last_chase_hop = ticks
			stalled = 0
			print("CHASE_HOP tick=",ticks," at=",hero.position," room=",game.run.current," dx=",dx)
			_drive(dx)
			_jump(true)
			await _tick(3)
			_jump(false)
			continue
		if _danger(dx):
			await _tick()
			continue
		if not _guard() and hero._action_available():
			if urgent and not state.skill_active() and state.skill_cd<=0 and best<200 and state.hp>43:
				_act(&"skill")
			elif spend_q and state.energy>=100 and h<116 and absf(d.y)<70:
				dx = face
				_act(&"ultimate")
			elif nearest.kind==Enemy.SHIELD and not fan and nearest.stun_left<=0 and h<50 and nearest.facing*face<0 and line and hero._can_dash():
				dx = face
				_act(&"dash")
			elif h<=reach and line:
				dx = face
				_act(&"attack")
		if hero.is_on_floor() and ticks-last_danger>6:
			if d.y < -26 and absf(d.y)>108 and game.run.room().vertical():
				var step := _step_up(nearest.position.x,nearest.position.y)
				await _leap(step.x,step.y)
				continue
			if d.y< -26 and h<112:
				_jump(true)
			elif d.y>32 and hero.position.y<235:
				_drive(0,true)
				_jump(true)
				await _tick()
				_jump(false)
				continue
		elif hero.velocity.y>=0 and d.y< -15 and hero.air_jumps_used<(2 if game.level.room.is_wing() else 1) and not hero.is_on_floor():
			_jump(true)
		elif hero.velocity.y>=0:
			_jump(false)
		_drive(dx)
		await _tick()
		if i%480==479:
			_status()
	_jump(false)
	_drive(0)
	if not bad and not game.level.room.crypts.is_empty() and hero.position.y>Gen.FLOOR_Y+20:
		for i: int in 90:
			await _chase_crypt(false,1)
			if bad or hero.position.y<=Gen.FLOOR_Y: break
	if not bad and game.level.enemies_left()>0:
		_error("battle timed out")
	await _tick(25)
	_status()


func _secret(dest: String) -> void:
	if bad:
		return
	var source: String = game.run.current
	await _go(game.run.room().wall_x()-28)
	for i: int in 220:
		if bad or game.run.visit().broken():
			break
		if hero._action_available():
			_drive(1)
			_act(&"attack")
		else:
			_drive(0)
		await _tick()
	_drive(0)
	await _tick(21)
	await _use(&"arch",dest)
	await _inspect()
	await _use(&"poem")
	await _choice(0,90)
	if not bad and not tour and hero.state.hp<96:
		await _use(&"heal")
	await _use(&"cache")
	if staff and not survey:
		await _choice(0)
	else:
		await _back()
	await _use(&"arch",source)


func _back() -> void:
	if bad:
		return
	await _hold(73)
	_press(KEY_ESCAPE)
	await _tick(4)


func _sweep() -> void:
	for i: int in 12:
		if bad or game.level.pickups.is_empty():
			break
		var where: Vector2 = game.level.pickups.front().position
		var y: float = game.level.room.ground_below(where)
		await _go(clampf(where.x,42,game.level.room.walk_end()-24),y)
		await _tick(29)


func _inspect() -> void:
	if not tour or bad:
		return
	for p: Stage.Point in game.level.points:
		if p.type not in [&"gadget",&"weapon",&"heal"] or p.used:
			continue
		if p.type==&"heal" and hero.state.hp>=99:
			continue
		await _use(p.type)
		if p.type!=&"heal":
			await _back()


func _route() -> void:
	await _hold(53)
	if DisplayServer.get_name()=="headless":
		var expected := Vector2(1600,720) if touch else Vector2(1280,720)
		if not get_viewport().get_visible_rect().size.is_equal_approx(expected):
			_error("headless viewport " + str(get_viewport().get_visible_rect()))
			return
	_press(KEY_ENTER)
	await _tick(5)
	game = app.dungeon
	if not is_instance_valid(game):
		_error("no run")
		return
	hero = game.level.player
	if touch and not game.touch_enabled:
		_press(KEY_F9)
		await _tick(3)
	_status()
	if tour:
		await _use(&"weapon")
		await _back()
	elif not survey and not staff:
		await _use(&"weapon")
		await _choice(0)
	await _use(&"gadget")
	await _choice(1)
	if not speedrun:
		await _use(&"poem")
		await _choice(0)
	await _use(&"arch","r1")
	await _fight(false,false)
	if tour:
		await _sweep()
		await _inspect()
	if not speedrun:
		await _resume()
		if touch and not game.touch_enabled:
			_press(KEY_F9)
			await _tick(3)
		await _use(&"arch","r14" if survey else "r12")
		await _use(&"curse")
		await _choice(0)
		await _fight()
		if tour:
			await _sweep()
		await _use(&"cursed_cache")
		if survey and not staff:
			await _choice(0)
		else:
			await _back()
		await _use(&"arch","r1")
	for i: int in range(2,14 if survey else 12):
		if bad:
			return
		var id := "r%d" % i
		await _use(&"arch",id)
		if bad:
			return
		var room := game.run.room()
		if room.kind==Gen.BOSS_GATE:
			break
		if not room.spawns.is_empty() and (not speedrun or room.kind==Gen.AMBUSH):
			await _fight()
			if survey:
				await _sweep()
		if bad:
			return
		if room.kind==Gen.SHAFT and not speedrun:
			await _use(&"poem")
			await _choice(0)
		if not room.spawns.is_empty():
			await _inspect()
		if room.kind==Gen.ALTAR:
			if hero.state.hp<97:
				await _use(&"heal")
			await _use(&"altar")
			await _choice(2 if i==4 else 0,96)
		if room.kind==Gen.SHOP:
			await _use(&"shop")
			if tour:
				await _choice(0)
				await _back()
			await _back()
		if not speedrun:
			for dest: String in room.gates:
				if bad or int(dest.substr(1))<(14 if survey else 12):
					continue
				var other: Gen.Room = game.run.map.rooms[dest]
				if other.kind==Gen.SECRET:
					await _secret(dest)
				elif other.kind in [Gen.BAMBOO_HALL,Gen.ELITE]:
					await _use(&"arch",dest)
					await _fight()
					if survey:
						await _sweep()
					await _inspect()
					if not bad:
						await _use(&"spoils" if other.kind==Gen.ELITE else &"cache")
						await _back()
						await _use(&"arch",id)
	if bad:
		return
	_act(&"map")
	await _tick(3)
	await _back()
	if game.run.speed_open():
		await _use(&"vault_speed")
		await _choice(0)
	if game.run.chain_open():
		await _use(&"vault_chain")
		await _choice(1)
		await _choice(0)
	await _use(&"finish")
	await _choice(0)
	await _hold(125)
	if bad:
		return
	var meta := SaveManager.load_meta(game.save_slot)
	var run := game.run
	_status()
	print("NIGHT    seed %d    visited %d    foes %d    %.2fs to gate    max chain %d    vaults +%d    soul %d    poems %d    rank %s    frame %d" % [
		run.run_seed,run.visits.size(),run.kills,run.arrival,run.state.best_streak,run.bonus_crystals,
		meta.soul_crystals,run.poems.size(),run.rating(),Engine.get_process_frames()])
	if not game.cleared or SaveManager.has_run(game.save_slot) or meta.soul_crystals!=run.state.crystals:
		_error("settlement")
	if speedrun and not run.speed_open():
		_error("missed five minute door")
	elif not speedrun and (run.visits.size()!=run.map.rooms.size() or run.kills!=(65 if survey else 46)
			or meta.discovered_lore.size()!=3 or run.state.curse>0):
		_error("incomplete exploration")
	if checking:
		print("Checkpoint round trips %d    with shots %d    drops %d    wave telegraphs %d    Q sweeps %d" % [
			snapshots,projectile_frames,drop_frames,pending_frames,sweep_frames])
		if snapshots<100 or projectile_frames==0 or drop_frames==0 or pending_frames==0:
			_error("missing checkpoint coverage")
	if touch:
		print("Viewport %s    ScreenTouch presses %d    ScreenDrag moves %d" % [get_viewport().get_visible_rect().size,taps,drags])
		if taps<100 or drags<1000:
			_error("missing screen gestures")
	if staff and not survey and not speedrun and not touch:
		if run.state.best_streak<40 or run.rating()!="S" or run.bonus_crystals!=35 or run.parries<6:
			_error("staff route missed a parry, streak or vault")
	if tour and (run.base_crystals()!=71 or run.elite_crystals!=6):
		_error("left crystals on the exploration route")
