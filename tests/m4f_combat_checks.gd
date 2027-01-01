extends "res://tests/m4d_mobile_ux_checks.gd"
## End-to-end input -> attack frames -> body hit -> ammo recovery, without fixtures
## that deliver damage on a weapon's behalf.
const Shot = preload("res://src/entities/projectiles/ranged_volley.gd")
const Wisp = preload("res://src/entities/projectiles/wisp_projectile.gd")
const Checkpoint = preload("res://src/core/combat_snapshot.gd")
const C = preload("res://src/core/combat_constants.gd")
const BossF = preload("res://src/entities/enemies/boss_wuwang.gd")
const Bolt := Weapons.CROSSBOW
const Bow := Weapons.LONGBOW
const Dart := Weapons.KUNAI
var _device: StringName


func exercise() -> bool:
	_device = InputRouter.active_device
	screen = SubViewport.new()
	screen.size = Vector2i(1600,720)
	screen.world_2d = World2D.new()
	add_child(screen)
	await _buttons()
	await _dash_counter()
	await _ranged()
	await _late_darts()
	await _ledger()
	await _cold()
	await _guards()
	await _boundaries()
	_clear_field()
	InputRouter.active_device = _device
	await _ticks(42)
	return true


func _start(id: StringName) -> void:
	HitstopManager.clear()
	_fixture(Vector2(100,239))
	_block(Rect2(0,240,800,42))
	hero.in_dungeon = true
	hero.state.weapon_slots = [Weapons.MAIN_ID,id]
	hero.refresh_equipment()
	await _step(3)


func _foe(x: float, kind := Enemy.GUARD, y := 240.0, frozen := true) -> Enemy:
	var foe: Enemy = BossF.new() if kind == BossF.BOSS_KIND else Enemy.new()
	foe.kind = kind
	foe.in_dungeon = true
	foe.position = Vector2(x,y)
	field.add_child(foe)
	foe.set_physics_process(not frozen)
	return foe


func _shots() -> Array[Shot]:
	var items: Array[Shot] = []
	for node: Node in field.get_children():
		if node is Shot and not node.is_queued_for_deletion(): items.append(node)
	return items


func _step(count: int) -> void:
	for i: int in count:
		HitstopManager.clear()
		await _ticks(1)


func _buttons() -> void:
	await _start(Bolt)
	var touch := Touch.new()
	touch.player = hero
	var hud := Hud.new()
	hud.player = hero
	_check(not hero.begin_parry() and not hero.parry_active() and touch._caption(3) == "射击"
		and hud.ability_slots()[1].role == &"shoot" and touch.ammo_state(3)==Vector2i(8,8), "no shield, no guard, real ammo display")
	Input.action_press(&"move_right")
	InputRouter.touch_action(&"parry",true)
	await _step(3)
	_check(_shots().size()==1 and hero.state.drawn_slot==1 and hero.velocity.x>1 and not hero.parry_active()
		and touch.ammo_state(3)==Vector2i(7,8) and hud.ability_slots()[1].rounds == Vector2i(7,8), "inner touch fires while moving")
	InputRouter.buffer_action(&"jump")
	await _step(13)
	_check(not hero.is_on_floor() and hero.ammunition(1) < 7 and hero.position.x>125, "run jump and hold to fire")
	InputRouter.touch_action(&"parry",false)
	Input.action_release(&"move_right")
	await _step(10)
	InputRouter.buffer_action(&"swap_weapons")
	await _step(1)
	_check(hero.state.weapon_slots==[Bolt,Weapons.MAIN_ID] and touch._caption(0)=="射击" and touch._caption(3)=="副攻", "swap updates both actions")
	InputRouter.buffer_action(&"attack")
	var before := hero.ammunition(0)
	await _step(3)
	_check(hero.ammunition(0)==before-1 and hero.state.drawn_slot==0, "slot zero can fire")
	await _step(12)
	InputRouter.buffer_action(&"parry")
	await _step(2)
	_check(hero.state.drawn_slot==1 and hero._attack!=null and not hero.parry_active(), "inner slot uses melee")
	touch.free()
	hud.free()
	await _start(Weapons.BLADES)
	_check(not hero.begin_parry() and hero.use_weapon(1) and hero._weapon.id==Weapons.BLADES, "two melee weapons can never parry")


func _dash_counter() -> void:
	# The M3A composition starts 48 px from a stationary shield. Turning
	# still needs an attack input, a swept approach and a real blade hit.
	var previous := Engine.physics_ticks_per_second
	for hz: int in [60, 100]:
		Engine.physics_ticks_per_second = hz
		for side: int in [-1, 1]:
			for start_gap: int in [48, 36]:
				await _start(Weapons.BLADES)
				hero.position = Vector2(400, 239)
				var shield := _foe(400.0 + side * start_gap, Enemy.SHIELD)
				shield.facing = -side
				await _step(3)
				hero.facing = side
				var began := hero.begin_dash()
				await _step(ceili(C.DASH_DURATION * hz) + 1)
				var behind := (hero.position.x - shield.position.x) * side
				var clean := began and absf(behind - (C.DASH_DURATION * C.DASH_SPEED - start_gap)) < .1 \
					and shield.health == shield.maximum_hp and bool(hero.collision_mask & Layers.ENEMY)
				hero.facing = -side
				var swung := hero.use_weapon(1)
				await _step(ceili(.18 * hz))
				var dealt := shield.maximum_hp - shield.health
				var expected := dealt > 10 if start_gap == 48 else is_zero_approx(dealt)
				_check(clean and swung and expected and (hero.position.x - shield.position.x) * side >= 14.9,
					"turned dagger after dash hz=%d dir=%d gap=%d landed=%.1f damage=%.2f" % [hz, side, start_gap, behind, dealt])
	Engine.physics_ticks_per_second = previous


func _ranged() -> void:
	for mode: int in 4:
		await _start(Bolt)
		var foe := _foe(175)
		match mode:
			1: foe.apply_blossom(hero)
			2: foe.apply_oil(hero)
			3: foe.apply_burn(hero)
		_check(hero.use_weapon(1) and foe.last_damage==0, "no instant hitscan")
		await _step(13)
		_check(is_equal_approx(foe.last_damage,10.0 if mode==0 else 16.0), "bolt status %d actual %.2f"%[mode,foe.last_damage])
	await _start(Bow)
	var far := _foe(281)
	var second := _foe(178)
	var near := _foe(147)
	hero.use_weapon(1)
	await _step(6)
	_check(_shots().is_empty() and near.last_damage==0, "draw before release")
	await _step(24)
	_check(is_equal_approx(near.last_damage,28.0) and is_equal_approx(second.last_damage,44.8)
		and is_equal_approx(far.last_damage,44.8) and second.velocity.x>C.WALL_SLAM_SPEED, "distance-ordered piercing and second target crit")
	for gap: int in [95,96,170]:
		await _start(Bow)
		var foe := _foe(100+gap)
		hero.use_weapon(1)
		await _step(28)
		_check(is_equal_approx(foe.last_damage,28.0 if gap < 96 else 44.8), "longbow threshold %d damage %.2f"%[gap,foe.last_damage])
	await _start(Bow)
	var ice := _foe(232,Gen.CRYO_SLIME,165)
	_check(ice.family.ice_shell, "ice shell starts intact")
	hero.use_weapon(1)
	await _step(28)
	_check(not ice.family.ice_shell and ice.last_damage>0.0, "fire arrow shatters high ice shell")
	await _start(Bow)
	_block(Rect2(184,102,15,138))
	var cover := _foe(238)
	hero.use_weapon(1)
	await _step(28)
	_check(cover.last_damage==0 and _shots().is_empty(), "world blocks piercing arrows")
	await _start(Dart)
	var quarry := _foe(218)
	hero.use_weapon(1)
	await _step(3)
	var twin := _shots()
	_check(twin.size()==2 and hero.ammunition(1)==5 and twin[0].heading.y<twin[1].heading.y,"one pair one charge, distinct curves")
	quarry.position.y -= 31
	await _step(23)
	_check(is_equal_approx(quarry.maximum_hp-quarry.health,13.0) and hero.magazine.streak==2, "curved pair follows moving victim")
	hero.use_weapon(1)
	await _step(25)
	_check(is_equal_approx(quarry.maximum_hp-quarry.health,29.9) and hero.magazine.streak==1,"third consecutive dart crit, fourth normal")
	var marked := false
	for seed_i: int in range(1,10):
		await _start(Dart)
		var dummy := _foe(163)
		hero.state.proc_roll = seed_i
		hero.use_weapon(1)
		await _step(16)
		if dummy.blossom.stacks == 1:
			marked = true
			break
	_check(marked,"one and only one proc per pair")


func _late_darts() -> void:
	# A dart can travel for longer than 0.52 s. The magazine may refill
	# before either dart hits, even when the player resumes between frames.
	for reload: bool in [false, true]:
		for roll: int in [1, 3]:
			await _start(Dart)
			var foe := _foe(360)
			var foes: Array[Enemy] = [foe]
			hero.state.proc_roll = roll
			hero.use_weapon(1)
			await _step(34)
			var flight := _shots()
			var eligible := flight.size() == 2 and hero.ammunition(1) == 6 and foe.health == foe.maximum_hp
			if reload:
				var snap := {"hero": hero.snapshot(foes), "shots": []}
				for dart: Shot in flight:
					snap.shots.append(dart.snapshot(foes))
					dart.free()
				var disk: Dictionary = JSON.parse_string(JSON.stringify(snap, "", true, true))
				if not Checkpoint.valid(disk, Dart, 1):
					_check(false, "rejecting valid late dart snapshot")
					continue
				var loaded := Checkpoint.restore(disk)
				hero.resume_action(loaded.hero, foes)
				for dart: Dictionary in loaded.shots:
					Shot.new().resume(dart, hero, foes)
			await _step(15)
			var stacks := 1 if roll == 3 else 0
			_check(eligible and hero.ammunition(1) == 6 and hero.magazine.streak == 2 and foe.blossom.stacks == stacks,
				"late pair reload=%s roll=%d ready=%s hits=%d marks=%d" % [reload, roll, eligible, hero.magazine.streak, foe.blossom.stacks])


func _ledger() -> void:
	for id: StringName in Weapons.LAUNCHERS:
		await _start(id)
		var max_rounds: int = Weapons.CAPACITY[id]
		var steps := 28 if id == Bow else 16
		var foe := _foe(138)
		hero.use_weapon(1)
		await _step(steps)
		_check(hero.ammunition(1)==max_rounds-1 and foe.last_damage>0, "ammo embedded " + String(id))
		foe.health = 1
		hero.use_weapon(0)
		await _step(8)
		_check(not foe.is_alive() and hero.ammunition(1)==max_rounds, "melee finish refunds " + String(id))
		await _start(id)
		foe = _foe(168)
		foe.health = 1
		hero.use_weapon(1)
		await _step(steps)
		_check(not foe.is_alive() and hero.ammunition(1)==max_rounds,"own kill refunds " + String(id))
		await _start(id)
		InputRouter.touch_action(&"parry",true)
		await _step((26 if id == Bow else 9) * max_rounds+1)
		InputRouter.touch_action(&"parry",false)
		_check(hero.ammunition(1)==0 and not hero.use_weapon(1),"magazine empty " + String(id))
		await _step(110)
		_check(hero.ammunition(1)==max_rounds,"automatic reload " + String(id))


func _cold() -> void:
	for id: StringName in Weapons.LAUNCHERS:
		await _start(id)
		var foe := _foe(255)
		var foes: Array[Enemy] = [foe]
		hero.use_weapon(1)
		await _step(12 if id==Bow else 4)
		var save := {"hero":hero.snapshot(foes),"shots":[]}
		for shot: Shot in _shots():
			save.shots.append(shot.snapshot(foes))
			shot.free()
		var disk: Dictionary = JSON.parse_string(JSON.stringify(save,"",true,true))
		if not _check(Checkpoint.valid(disk,id,1) and disk.shots.size()==(2 if id==Dart else 1),"valid airborne save " + String(id)):
			continue
		var bad := disk.duplicate(true)
		bad.shots[0].vector = [0,9]
		_check(not Checkpoint.valid(bad,id,1), "reject impossible direction")
		bad = disk.duplicate(true)
		bad.hero.ammo.debts[String(id)].rows[0].foes = [1]
		_check(not Checkpoint.valid(bad,id,1), "reject unknown embedded target")
		var restored := Checkpoint.restore(disk)
		hero.resume_action(restored.hero,foes)
		for shot: Dictionary in restored.shots: Shot.new().resume(shot,hero,foes)
		await _step(25)
		var expected := 13.0 if id==Dart else (44.8 if id==Bow else 10.0)
		_check(is_equal_approx(foe.maximum_hp-foe.health,expected) and hero.ammunition(1)==Weapons.CAPACITY[id]-1,
			"one shot after resume %s actual %.2f" % [id,foe.maximum_hp-foe.health])


func _boundaries() -> void:
	await _start(Dart)
	var protected := _foe(165,Enemy.SHIELD)
	protected.facing=-1
	hero.use_weapon(1)
	await _step(21)
	_check(protected.block_left>0 and protected.health==protected.maximum_hp and hero.magazine.streak==0,
		"two blocked kunai are not credited as two hits")
	await _start(Weapons.WARDEN)
	hero.begin_parry()
	var previous:=hero._parry_left
	hero.state.weapon_slots[1]=Weapons.MIRROR
	hero.refresh_equipment(true)
	var pending:=hero.snapshot([])
	_check(pending.parry_left==0 and not pending.parry_whiff and hero._parry_left==previous,
		"proposed shield swap does not serialize a borrowed 13-frame window")
	hero.state.weapon_slots[1]=Weapons.WARDEN
	hero.refresh_equipment()
	_check(hero._parry_left==previous and hero.parry_active(),"aborted shield swap restores original guard")
	hero.state.weapon_slots[1]=Weapons.MIRROR
	hero.refresh_equipment()
	_check(not hero.parry_active() and hero._parry_left==0,"committed shield swap cannot inherit the old protection")
	for slot: int in 2:
		var key:=InputEventKey.new()
		key.physical_keycode=KEY_J if slot==0 else KEY_K
		var mouse:=InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT
		var pad:=InputEventJoypadButton.new()
		pad.button_index=JOY_BUTTON_X if slot==0 else JOY_BUTTON_RIGHT_SHOULDER
		var action:=&"attack" if slot==0 else &"parry"
		_check(key.is_action(action) and mouse.is_action(action) and pad.is_action(action),"keyboard mouse pad mapping slot %d"%slot)


func _guards() -> void:
	for id: StringName in Weapons.GUARDS:
		await _start(id)
		_check(hero.begin_parry() and hero.parry_active(), "guard opens " + String(id))
		var window := 13 if id == Weapons.WARDEN else 11
		await _step(window-1)
		_check(hero.parry_active(), "last active frame " + String(id))
		await _step(1)
		_check(not hero.parry_active(), "guard enters recovery " + String(id))
		var hp := hero.state.hp
		hero.receive_enemy_attack(20.0,null,Vector2(125,218))
		_check(is_equal_approx(hp-hero.state.hp,7.0 if id==Weapons.WARDEN else 20.0)
			and (id!=Weapons.WARDEN or hero._hurt_left<=0 and hero._parry_left>0),"65% reduction without guard break " + String(id))
		await _start(id)
		hero.position.y = 134
		hero.velocity.y = 50
		InputRouter.touch_action(&"jump",true)
		InputRouter.consume(&"jump")
		await _step(5)
		_check(hero._gliding == (id == Weapons.OFF_ID),"only paper parasol glides " + String(id))
		InputRouter.touch_action(&"jump",false)
		await _start(id)
		var source := _foe(195)
		var shot := Wisp.new()
		field.add_child(shot)
		shot.position = Vector2(115,224)
		shot.launch(Vector2.LEFT,source,hero)
		shot.damage = 12.0
		hero.state.energy = 0.0
		hero.begin_parry()
		hero.receive_enemy_attack(12,shot,shot.position)
		_check(shot.reflected and is_equal_approx(shot.damage,36.0 if id==Weapons.MIRROR else 30.0),
			"reflect multiplier " + String(id))
		var mirror := id==Weapons.MIRROR
		_check(_shots().size()==(3 if mirror else 0) and source.blossom.stacks == (2 if mirror else 0)
			and is_equal_approx(hero.state.energy,C.PARRY_CHARGE+(18.0 if mirror else 0.0)),"mirror only fires three, marks twice and grants energy")
		if mirror:
			shot.free()
			var old := source.health
			await _step(35)
			_check(is_equal_approx(old - source.health,30.0),"three distinct tracking flames land: %.2f %d remaining" % [old-source.health,_shots().size()])
	await _start(Weapons.WARDEN)
	var guard := _foe(139)
	var second := _foe(172)
	var rear := _foe(65)
	var distant := _foe(268)
	hero.begin_parry()
	hero.receive_enemy_attack(12,guard,guard.position)
	_check(guard.velocity.x>C.WALL_SLAM_SPEED and second.velocity.x>C.WALL_SLAM_SPEED
		and rear.last_damage==0 and distant.last_damage==0,"directional copper knockback")
	_check(hero.state.hp==hero.state.max_hp and hero.state.parry_cd<=0,"perfect shield costs no health and permits re-entry")
	_block(Rect2(197,80,16,160))
	second.set_physics_process(true)
	var hit := second.last_damage
	var hp_before := second.health
	await _step(8)
	_check(hit > 0 and is_equal_approx(hp_before-second.health,hit*.25) and second.stun_left > .86, "actual wall slam +25%, 1s stun")
	for kind: int in [Enemy.GOLEM,BossF.BOSS_KIND]:
		await _start(Weapons.WARDEN)
		var elite := _foe(165,kind)
		elite.poise = 155
		hero.begin_parry()
		hero.receive_enemy_attack(5,null,Vector2(121,224))
		_check(elite.poise<=105, "warden crushes elite poise %d actual %.1f" % [kind,elite.poise])
	await _start(Weapons.MIRROR)
	hero.state.swap_hands()
	hero.refresh_equipment()
	InputRouter.buffer_action(&"attack")
	await _step(2)
	_check(hero.parry_active() and hero.state.drawn_weapon()==Weapons.MAIN_ID, "guard in slot zero keeps offensive drawn weapon")
