extends "res://tests/m2_suite.gd"
## Reproducible contact geometry without a mock player, enemy or damage path.
const C = preload("res://src/core/combat_constants.gd")
const Room = preload("res://src/world/dungeon_room.tscn")
const Wisp = preload("res://src/entities/projectiles/wisp_projectile.gd")
const Gadget = preload("res://src/entities/projectiles/gadget_projectile.gd")
const Fan = preload("res://src/entities/projectiles/fan_volley.gd")
const Spirit = preload("res://src/art/spirit_effect.gd")
const FX = preload("res://src/art/combat_effect.gd")
const DT: float = 1.0/60
var level: Stage
var hero: Player
var trip: Run


func exercise() -> bool:
	await _legacy_fan()
	await _sniper()
	await _bats()
	await _shield()
	await _mage()
	await _impacts()
	await _gear()
	await _charms()
	await _marks()
	await _guard_magic()
	return true


func _place(room: String = "r3", x: float = 125.0) -> void:
	trip = Run.new()
	trip.start(7726,{},Gen.M35)
	trip.current = room
	trip.visits[room] = Run.Visit.new()
	trip.position = Vector2(x,239)
	_attach()
	for i: int in level.foes.size():
		level.foes[i].position = Vector2(level.room.walk_end()-36-i*27,135)
	await _ticks(3)


func _attach() -> void:
	HitstopManager.clear()
	InputRouter.clear()
	if is_instance_valid(level):
		level.free()
	level = Room.instantiate() as Stage
	level.run = trip
	add_child(level)
	hero = level.player
	for enemy: Enemy in level.foes:
		enemy.set_physics_process(false)


func _reload(label: String) -> bool:
	level.capture()
	var record := trip.serialize()
	var fresh := Run.new()
	if not _check(SaveManager.save_run(1,record)==OK and fresh.restore(SaveManager.load_run(1)),"live JSON · " + label):
		return false
	trip = fresh
	_attach()
	return true


func _first(kind: int, dx: float, y: float = 239) -> Enemy:
	for enemy: Enemy in level.foes:
		if enemy.kind == kind:
			enemy.position = Vector2(hero.position.x+dx,y)
			enemy.facing = -1
			enemy._attack_cooldown = 0
			return enemy
	return null


func _shot() -> Wisp:
	for child: Node in level.get_children():
		if child is Wisp and not child.is_queued_for_deletion():
			return child
	return null


func _legacy_fan() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/m2_run.json"))
	trip = Run.new()
	if not _check(trip.restore(raw),"load original M2 shot"):
		return
	_attach()
	_check(hero._attack != null and hero._attack_frame == 8.0 and trip.state.drawn_weapon()==Weapons.FAN,"M2 fan hit frame")
	var fan: Fan
	for child: Node in level.get_children():
		if child is Fan:
			fan = child
	_check(fan != null and fan.rank == 0 and fan.affix == &"" and is_equal_approx(fan._age,0.05),"unmodified outbound volley preserved")
	if await _reload("second load of v1 room"):
		_check(level.room.layout == Gen.LEGACY and level.foes.size()==raw.progress.r1.foes.size(),"v1 room still has its own original spawn order")
		await _ticks(16)
		_check(hero._attack == null,"resume finishes original swing normally")


func _sniper() -> void:
	await _place()
	var bow := _first(Gen.ARCHER,153)
	bow._tick_archer(DT,hero)
	_check(is_equal_approx(bow._windup_left,0.55),"archer starts 550ms warning")
	var initial: Vector2 = bow.aim
	hero.position.x += 17
	for i: int in 24:
		bow._tick_archer(DT,hero)
	var fixed: Vector2 = bow.aim
	_check(fixed.x==initial.x+17 and is_equal_approx(bow._windup_left,0.15),"sight follows for first 24 frames")
	hero.position.x -= 42
	for i: int in 8:
		bow._tick_archer(DT,hero)
	_check(bow.aim==fixed and _shot()==null,"no retarget or premature shot in final 9 frames")
	hero.position.x = fixed.x
	if not await _reload("laser lock"):
		return
	bow = level.foes[1]
	_check(bow.aim.is_equal_approx(fixed),"last aim vector survives reload")
	bow._tick_archer(DT,hero)
	var shot := _shot()
	if not _check(shot!=null and shot.arrow and shot.damage==18 and not shot.reflected,"piercing arrow released on frame 33"):
		return
	var heading: Vector2 = shot._heading
	hero.position.y -= 35
	await _ticks(2)
	_check(shot._heading.is_equal_approx(heading),"arrow never homes after release")
	hero.position.y = 239
	if not await _reload("piercing arrow outbound"):
		return
	shot = _shot()
	bow = level.foes[1]
	if not _check(shot and shot.arrow and shot._source==bow,"owner identity survives reload"):
		return
	shot.global_position = hero.combat_center()+Vector2(14,0)
	_check(hero.begin_parry(),"umbrella available")
	await _ticks(2)
	_check(shot.reflected and shot.damage==45 and hero.state.hp==100,"real swept collision reflects 2.5x")
	if not await _reload("reflected arrow"):
		return
	shot = _shot()
	bow = level.foes[1]
	_check(shot != null and shot.reflected and shot.damage==45,"reflection bonus restored exactly once")
	await _ticks(23)
	_check(not bow.is_alive() and trip.kills==1 and trip.defeated[Gen.ARCHER-1]==1,"reflected arrow kills own marksman")
	await _place()
	bow = _first(Gen.ARCHER,128)
	var next := Wisp.new()
	level.add_child(next)
	next.global_position = hero.combat_center()+Vector2(12,0)
	next.launch(Vector2.LEFT,bow,hero,true)
	hero.begin_dash()
	await _ticks(3)
	_check(hero.state.hp==100 and next.passed and not next.is_queued_for_deletion(),"piercing arrow continues beyond iframes")
	hero._invulnerable_left = 0.0
	_check(not next.try_impact() and hero.state.hp==100,"one flight cannot hit twice")


func _bats() -> void:
	await _place("r5",230)
	var bat := _first(Gen.BAT,102,146)
	_check(bat.maximum_hp==27 and bat.motion_mode==CharacterBody2D.MOTION_MODE_FLOATING,"fragile flying bat")
	bat._attack_cooldown = 0.5
	bat._tick_bat(DT,hero)
	_check(not bat.velocity.is_zero_approx(),"orbit motion before swoop")
	bat._attack_cooldown = 0
	bat._tick_bat(DT,hero)
	var fixed: Vector2 = bat.aim
	_check(bat._windup_left>0 and bat._lunge_left==0,"screech before release")
	hero.position.x -= 46
	for i: int in 23:
		bat._tick_bat(DT,hero)
	_check(bat.aim==fixed and bat._lunge_left>0 and bat._dive_vector.x<0 and bat._dive_vector.y>0,"diagonal dive fixed on old position")
	if await _reload("bat swoop"):
		bat = level.foes[0]
		bat._tick_bat(DT,hero)
		_check(is_equal_approx(bat.velocity.length(),289) and bat.velocity.x<0,"swoop speed survives resume")
		bat._lunge_left = 0.0
		bat.position.y = 222
		bat._tick_bat(DT,hero)
		_check(bat.velocity.y<0,"bat pulls back after missing")
	var hit := _first(Gen.BAT,10,226)
	hit._lunge_left = 0.15
	hit._has_swung = false
	hit._tick_bat(DT,hero)
	_check(hero.state.hp==88 and hit._has_swung,"one swoop contact costs 12 HP")


func _shield() -> void:
	await _place()
	var sentry := _first(Gen.SHIELD,43)
	hero.state.receive_damage(10)
	var hp: float = sentry.health
	hero.use_weapon(0)
	await _ticks(5)
	_check(sentry.health==hp and sentry.block_left > 0 and hero._rebound_left>0,"light attack rings off shield")
	_check(hero.state.hp==90 and hero.state.energy==0 and hero._swing_hits.has(sentry),"blocked swing grants no rally or charge, single contact")
	_check(HitstopManager.frozen() and is_equal_approx(C.SHIELD_STOP,0.025),"block microfreeze")
	var sparks: int = 0
	for child: Node in level.get_children():
		if child is Spirit and (child as Spirit).kind==&"block":
			sparks += 1
	_check(sparks==1,"single blue spark fan")
	HitstopManager.clear()
	await _ticks(3)
	_check(sentry.health==hp and sentry.receive_player_hit(8,Vector2.ZERO,false,hero,&"normal",18,&"heavy")==8,"heavy penetrates raised shield")
	await _place()
	sentry = _first(Gen.SHIELD,57)
	hero.state.equip_weapon(0,Weapons.BLADES)
	hero.refresh_equipment()
	hero.begin_dash()
	await _ticks(14)
	_check(hero.position.x > sentry.position.x,"dash through shield")
	hero.facing = -1
	_check(hero.use_weapon(0),"start rear strike")
	await _ticks(3)
	_check(is_equal_approx(sentry.last_damage,8.5*1.6) and sentry.block_left==0,"dual blades crit from rear")
	await _place()
	sentry = _first(Gen.SHIELD,30)
	sentry._lunge_left = 0.18
	hero.begin_parry()
	sentry._tick_shield(DT,hero)
	_check(is_equal_approx(sentry.stun_left,C.PARRY_STUN) and hero.state.hp==100,"shield bash parry stuns")
	_check(sentry.receive_player_hit(11,Vector2.ZERO,false,hero)==11,"shield lowered throughout stun")
	await _place()
	sentry = _first(Gen.SHIELD,34)
	var far := _first(Gen.GUARD,96)
	hero.state.take_relic(Relics.RIFT)
	hero.position.y = 200
	await _ticks(1)
	_check(hero.use_weapon(0,true) and hero._is_dive,"aerial dive begins")
	await _until(func() -> bool: return hero._attack_fx,45)
	_check(sentry.stun_left>1 and sentry.health<sentry.maximum_hp and sentry.block_left==0,"dive shatters shield")
	_check(far.health < far.maximum_hp and hero._strike._reach == 102,"rift doubles both live reach and fissure")
	_check(FX._bounds(&"dive",102).size.x >= 300,"fissure has room for extended flares")


func _mage() -> void:
	await _place("r3",95)
	var mage := _first(Gen.MAGE,152)
	var guard := _first(Gen.GUARD,95)
	var bat := _first(Gen.BAT,57,178)
	mage._tick_mage(DT,hero)
	_check(guard.warded() and not bat.warded() and not mage.warded(),"single closest live ally protected")
	_check(guard.receive_player_hit(20,Vector2.ZERO,false,hero)==10,"live ward halves incoming damage")
	_check(is_equal_approx(mage._windup_left,0.65) and mage.aim==Vector2(95,240),"ground below real player locked for 650ms")
	for i: int in 38:
		mage._tick_mage(DT,hero)
	_check(hero.state.hp==100 and mage._windup_left>0,"pillar does not erupt early")
	if not await _reload("one frame before pillar with live ward"):
		return
	mage = level.foes[5]
	guard = level.foes[0]
	_check(guard.warded() and is_equal_approx(mage._windup_left,DT),"aura and warning timer resume together")
	hero.begin_parry()
	mage._tick_mage(DT,hero)
	_check(hero.state.hp==71 and hero.state.energy==0,"frame 39 pillar cannot be reflected")
	HitstopManager.clear()
	guard.position.x -= 250
	_check(not guard.warded(),"moving outside aura clears reduction")
	guard.position.x += 250
	mage.receive_player_hit(110,Vector2.ZERO,false,hero)
	_check(not guard.warded() and guard.receive_player_hit(20,Vector2.ZERO,false,hero)==20,"killing caster immediately removes ward")
	await _place()
	mage = _first(Gen.MAGE,133)
	mage._tick_mage(DT,hero)
	hero.position.x += 36
	for i: int in 39:
		mage._tick_mage(DT,hero)
	_check(hero.state.hp==100 and mage._lunge_left>0,"moving out of locked circle avoids the pillar")
	hero.position = Vector2(162,147)
	mage._attack_cooldown = 0
	mage._tick_mage(DT,hero)
	_check(mage.aim.y==176,"mage targets the correct one-way surface")


func _impacts() -> void:
	await _place()
	for kind: int in [Gen.ARCHER,Gen.BAT,Gen.SHIELD,Gen.MAGE]:
		var foe := _first(kind,34)
		var hp: float = foe.health
		foe.apply_blossom(hero)
		foe.receive_player_hit(2,Vector2(230,-21),false,hero,&"normal",18,&"heavy")
		_check(foe._sprite.scale.is_equal_approx(Vector2(0.84,1.18)) and foe._flash_left>0 and foe.velocity.x>200,"squash and flash " + str(kind))
		foe._try_wall_slam(230)
		_check(is_equal_approx(foe.health,hp-2.5) and foe.stun_left>0,"wall damage and stun " + str(kind))
		HitstopManager.clear()
		for i: int in 6:
			foe._physics_process(DT)
		_check(foe.squash_left==0 and foe._sprite.scale==Vector2.ONE,"90ms return " + str(kind))
		foe.blossom.until_tick = DT
		foe._physics_process(DT)
		_check(is_equal_approx(foe.health,hp-5.5) and foe.blossom.stacks==1,"blossom damage " + str(kind))
		foe.position.x += 400
	var guard := _first(Gen.GUARD,42)
	HitstopManager.clear()
	guard.receive_player_hit(999,Vector2.ZERO,true,hero)
	HitstopManager.impact(&"heavy")
	var extra: float = (HitstopManager._freeze_until-Time.get_ticks_usec())/1.0e6
	_check(extra >= 0.083 and extra <= 0.091,"execution adds 25ms to a 65ms heavy impact")
	var frozen: int = HitstopManager._freeze_until
	HitstopManager.finisher()
	_check(HitstopManager._freeze_until==frozen,"one execution accent per frame even on multikill")
	_check(trip.state.streak==1 and level.pickups.size()==4 and trip.state.crystals==0 and trip.state.coins==0,"death creates bodies and no currency yet")


func _gear() -> void:
	await _place()
	var guard := _first(Gen.GUARD,41)
	hero.state.equip_weapon(0,Weapons.MAIN_ID,2,Weapons.BLOSSOM)
	hero.state.proc_roll = 4
	hero.use_weapon(0)
	await _ticks(5)
	_check(guard.blossom.stacks==1 and is_equal_approx(guard.last_damage,17*1.35),"proc and rank on actual Homa strike")
	await _place("r14")
	var elite := _first(Gen.GOLEM,36)
	hero.state.equip_weapon(0,Weapons.MAIN_ID,1,Weapons.SUNDER)
	hero.use_weapon(0)
	await _ticks(5)
	_check(elite.poise==73 and is_equal_approx(elite.last_damage,17*1.18),"sunder scales elite poise independently")
	await _place()
	hero.state.equip_weapon(0,Weapons.MAIN_ID,1,Weapons.SWIFT)
	hero.use_weapon(0)
	hero._advance_frame(4.5*DT)
	_check(is_equal_approx(0+hero._attack_frame,5),"swift shortens startup by 10 percent")
	hero._advance_frame(3.0*DT)
	_check(is_equal_approx(hero._attack_frame,8),"swift preserves all active frames")
	hero._advance_frame(9.0*DT)
	_check(is_equal_approx(hero._attack_frame,18) and Frames.get_attack(1).recovery==10,"swift does not mutate frame table")
	await _place()
	guard = _first(Gen.GUARD,80)
	guard.health = 8.5
	hero.state.equip_weapon(0,Weapons.FAN,1,Weapons.REAPER)
	hero.refresh_equipment()
	hero.use_weapon(0)
	await _ticks(7)
	hero.state.equip_weapon(0,Weapons.BANE,2,Weapons.CRUEL)
	hero.refresh_equipment()
	if not await _reload("detached refined fan after swap"):
		return
	var fan: Fan
	for child: Node in level.get_children():
		if child is Fan:
			fan = child
	_check(fan != null and fan.affix==Weapons.REAPER and fan.rank==1,"detached fan retains initial affix and rank")
	await _ticks(15)
	guard = level.foes[0]
	_check(not guard.is_alive() and guard.reaper_kill,"detached +1 fan kills over base damage")
	var money: int = 0
	for item: Stage.Pickup in level.pickups:
		if item.kind == &"coin":
			money += item.value
	_check(money==11 and hero.state.coins==0,"reaper adds two actual coins to the pending bag")


func _charms() -> void:
	await _place()
	hero.state.take_relic(Relics.FRENZY)
	hero.state.take_relic(Relics.TRAIL)
	hero.state.on_kill()
	_check(hero.begin_skill() and hero.state.streak==1,"skill presses HP without taking an enemy hit")
	hero.receive_enemy_attack(12,null,Vector2.ZERO,false)
	_check(hero.state.hp==63 and hero._hurt_left==0 and hero._cast_left>0 and hero.state.streak==0,"hyperarmour preserves action but still takes damage")
	HitstopManager.clear()
	await _ticks(16)
	var guard := _first(Gen.GUARD,40)
	hero.begin_dash()
	await _ticks(14)
	var count: int = trip.visit().trails.size()
	_check(count>=3 and trip.visit().trails[0].pos[1]==240 and trip.visit().trails[0].left>2.2,"dash leaves ground-bound 2.5s trail")
	_check(guard.health <= guard.maximum_hp - (9+8)*1.45+0.01 and guard.trail_left>0,"dash and pyre have independent damage")
	if await _reload("residual fire field"):
		_check(trip.visit().trails.size()==count and level.foes[0].trail_left>0,"pyre does not tick twice on reload")
		await _ticks(152)
		_check(trip.visit().trails.is_empty(),"trail expires after 2.5s")
	await _place()
	hero.state.take_relic(Relics.COUPON)
	var foe := _first(Gen.GUARD,42)
	hero.state.hp = 1
	hero.state.streak = 8
	_check(hero.receive_enemy_attack(19,null,Vector2.ZERO,false) and hero.state.coupon_used and hero.state.hp==1,"coupon triggers even at 1 HP")
	_check(is_equal_approx(hero._invulnerable_left,2.0) and foe.velocity.x>0 and hero.state.streak==0,"rescue repels nearby foes and shields for two seconds")
	_check(not hero.receive_enemy_attack(19,null,Vector2.ZERO,false),"rescue bypasses immediate follow-up")
	await _place()
	hero.state.take_relic(Relics.PAPER)
	hero.state.paper_ready = true
	hero.state.streak = 3
	_check(not hero.receive_enemy_attack(33,null,Vector2.ZERO,false) and not hero.state.paper_ready and hero.state.streak==3,"paper cancels contact and keeps streak")
	# At x=286 the knockback triggers the floor spikes. An execution
	# pauses combat clocks, so test it separately from the 60 Hz boundary.
	await _place()
	guard = _first(Gen.GUARD,161)
	hero.state.take_relic(Relics.FEAST)
	hero.state.energy = 100
	hero.begin_ultimate()
	HitstopManager.clear()
	await _ticks(1)
	_check(not guard.is_alive() and guard.trap_left>0 and trip.kills==1 and HitstopManager._kill_frame>=0,"sweep into spikes triggers a single execution")
	await _place("r3",75)
	guard = _first(Gen.GUARD,161)
	hero.state.take_relic(Relics.FEAST)
	hero.state.energy = 100
	_check(hero.begin_ultimate() and is_equal_approx(hero._ghost._ult_reach,170.1),"feast extends ghost path 35 percent")
	_check(guard.last_damage==58 and hero._invulnerable_left==FX.SWEEP_DURATION,"feast hits beyond old radius and covers full ghost")
	HitstopManager.clear()
	await _ticks(32)
	_check(not hero.receive_enemy_attack(11,null,Vector2.ZERO,false),"invincible after original cast ends and ghost still sweeps")
	await _ticks(2)
	_check(guard.is_alive() and guard.trap_left==0 and not hero.receive_enemy_attack(11,null,Vector2.ZERO,false),"feast still protects on tick 34 away from hazards")
	await _ticks(1)
	_check(hero.receive_enemy_attack(11,null,Vector2.ZERO,false),"invulnerability ends with ghost")

	# A player can move and turn during the last quarter second of Q.
	await _place("r3",75)
	guard = _first(Gen.GUARD,161)
	hero.state.take_relic(Relics.FEAST)
	hero.state.energy = 100
	hero.begin_ultimate()
	HitstopManager.clear()
	hero._tick_timers(0.42)
	hero._ghost._process(0.42)
	hero.facing = -1
	hero.position.x += 20
	var at: Vector2 = hero._ghost.global_position
	var guard_hp: float = guard.health
	var energy: float = hero.state.energy
	level.capture()
	var invalid := trip.serialize()
	invalid.combat.hero.sweep.age = FX.SWEEP_DURATION
	_check(not Run.new().restore(invalid),"expired ghost pose is rejected")
	if await _reload("active ghost after cast ends"):
		_check(hero._ghost.global_position.is_equal_approx(at) and hero._ghost._ult_direction==1 and is_equal_approx(hero._ghost._wake._age,0.42)
				and hero._cast_left==0 and is_equal_approx(hero._invulnerable_left,0.15) and hero.state.energy==energy
				and level.foes[0].health==guard_hp,"reload preserves ghost pose and protection without replaying damage or cost")


func _marks() -> void:
	await _place()
	var guard := _first(Gen.GUARD,21)
	var bow := _first(Gen.ARCHER,57)
	var shield := _first(Gen.SHIELD,110)
	hero.state.take_relic(Relics.PLAGUE)
	guard.apply_blossom(hero)
	guard.receive_player_hit(200,Vector2.ZERO,false,hero)
	_check(bow.blossom.stacks==2 and bow.last_damage==13,"marked death transfers two layers and erupts")
	_check(shield.blossom.stacks==0,"no out-of-radius infection")
	bow.receive_player_hit(99,Vector2.ZERO,false,hero)
	_check(shield.blossom.stacks==2 and trip.kills==2,"second generation is attributed once")
	await _place()
	hero.state.take_relic(Relics.PLAGUE)
	guard = _first(Gen.GUARD,21)
	shield = _first(Gen.SHIELD,61)
	guard.health = 1
	guard.apply_blossom(hero)
	_check(hero.tactics.detonate() and not guard.is_alive() and trip.kills==1,"seal on a marked carrier is lethal once")
	_check(shield.blossom.stacks==2 and shield.last_damage==13,"seal preserves newly transmitted plague until the next detonation")
	await _place()
	guard = _first(Gen.GUARD,34)
	hero.state.take_relic(Relics.EROSION)
	guard.apply_blossom(hero)
	_check(hero.tactics.detonate() and guard.exposed_left==3.0,"seal applies erosion after blast")
	_check(guard.receive_player_hit(8,Vector2.ZERO,false,hero)==10,"25 percent vulnerability")
	HitstopManager.clear()
	guard._physics_process(3)
	_check(guard.exposed_left==0 and guard.receive_player_hit(8,Vector2.ZERO,false,hero)==8,"erosion ends at three seconds")


func _guard_magic() -> void:
	await _place()
	var guard := _first(Gen.GUARD,63)
	hero.state.take_relic(Relics.TRINITY)
	hero.state.take_relic(Relics.MIRROR)
	hero.state.take_relic(Relics.GUARD)
	hero.state.hp = 78
	hero.begin_parry()
	hero.receive_enemy_attack(11,guard,guard.combat_center())
	_check(hero.state.hp==84 and hero.state.energy==40,"three parry charms coexist")
	if await _reload("parry trio"):
		var count: int = 0
		for child: Node in level.get_children():
			if child is Gadget and (child as Gadget).trinity:
				count += 1
		_check(count==3,"exactly three restored wisps")
		await _ticks(52)
		_check(level.foes[0].health==79-42,"all three home and damage the same foe")
