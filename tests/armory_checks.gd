extends "res://tests/m2_suite.gd"
## Strike tests use real physics frames, the M1.6 body and the same hitboxes
## as the dungeon. Patrols stand still for repeatable contact geometry.

const Wisp = preload("res://src/entities/projectiles/wisp_projectile.gd")
const Bomb = preload("res://src/entities/projectiles/gadget_projectile.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Room = preload("res://src/world/dungeon_room.tscn")
const Gear = preload("res://src/art/armory_art.gd")
const Golem = preload("res://src/art/golem_art.gd")
const Fan = preload("res://src/entities/projectiles/fan_volley.gd")
const Charms = preload("res://src/art/relic_art.gd")
var level: Stage
var hero: Player


func exercise() -> bool:
	await _chains()
	await _contact()
	await _tactics()
	await _reversal()
	await _elite()
	await _save_in_flight()
	await _save_in_swing()
	return true


func _arrange(weapon: StringName, kind: String = Gen.BAMBOO) -> void:
	HitstopManager.clear()
	InputRouter.clear()
	if is_instance_valid(level):
		level.free()
	var trip := Run.new()
	trip.start(7726, {}, Gen.LEGACY)
	trip.current = _find(trip,kind)
	trip.visits[trip.current] = Run.Visit.new()
	trip.position = Vector2(166,239)
	trip.state.equip_weapon(0,weapon)
	level = Room.instantiate() as Stage
	level.run = trip
	add_child(level)
	hero = level.player
	for foe: Enemy in level.foes:
		foe.set_physics_process(false)
		foe.position = Vector2(535,100)
	await _ticks(3)


func _chains() -> void:
	var icons: Array[Texture2D] = []
	for id: StringName in Relics.LEGACY_IDS:
		var item := Charms.icon(id)
		_check(item.normal_texture != null and item.get_size() == Vector2(32,32) and not icons.has(item), "unique relic and normal " + String(id))
		icons.append(item)
	for id: StringName in Weapons.MAINS:
		await _arrange(id,Gen.START)
		var gear := Weapons.get_weapon(id)
		var hit_count: int = 0
		for i: int in gear.attack_count:
			var started: bool = hero.use_weapon(0)
			_check(started and hero._attack_stage == i+1 and not hero._is_dive, "%s ground strike %d" % [id,i+1])
			if not started:
				break
			await _ticks(gear.attacks[i].startup)
			if hero._attack_fx and is_instance_valid(hero._strike):
				hit_count += 1
				if id != Weapons.MAIN_ID:
					var style: StringName = &"execution" if id == Weapons.SCYTHE and i == 1 else gear.effect
					_check(hero._strike._style == style, "%s effect on strike %d" % [id,i+1])
			await _ticks(gear.attacks[i].active + gear.attacks[i].recovery)
		_check(hit_count == gear.attack_count and hero._queued_stage == 1 and hero._attack == null, "%s full-speed chain ends and wraps" % id)
		if id == Weapons.MAIN_ID:
			_check(hero._weapon_sprites[0].visible, "original baked Homa layer")
			continue
		var layer: Sprite2D = hero._gear[0]
		var image: CanvasTexture = layer.texture as CanvasTexture
		_check(layer.visible and image.normal_texture != null and not hero._weapon_sprites[0].visible, "%s replaces only Homa and carries normals" % id)
		var clip := Pixel.player_clip(hero._visual_action)
		var frame: int = clip.index_for(hero._visual_frame)
		var pivot := clip.grip_anchors[frame] - Vector2(clip.frame_size) * 0.5
		_check(layer.position.is_equal_approx(pivot), "%s follows the main grip" % id)
		if id == Weapons.BLADES:
			_check(hero._gear.size() == 2 and hero._gear[1].position.is_equal_approx(clip.offhand_anchors[frame] - Vector2(clip.frame_size)*0.5), "daggers use separate hands")
		hero.facing = -1
		hero._update_visuals()
		_check(layer.flip_h and layer.position.is_equal_approx(pivot*Vector2(-1,1)), "%s follows mirrored grip" % id)
	_check(hero.state.equip_weapon(1,Weapons.BANE), "equip a second primary")
	hero.refresh_equipment()
	_key(KEY_K)
	await _ticks(2)
	_check(hero._weapon.id == Weapons.BANE and hero._attack_stage == 1 and not hero.begin_parry(), "K activates actual slot two without ghost guard")
	await _ticks(12)
	_key(KEY_X)
	await _ticks(2)
	_check(hero.state.weapon_slots == [Weapons.BANE,Weapons.SCYTHE] and hero.state.drawn_slot == 0, "X swaps physical slots")
	await _arrange(Weapons.MAIN_ID)
	_check(hero.begin_parry() and hero.parry_active(), "paper guard active before replacing shield")
	hero.state.equip_weapon(1,Weapons.BLADES)
	hero.refresh_equipment()
	_check(not hero.parry_active() and not hero.begin_parry(), "putting down the umbrella closes its guard immediately")


func _contact() -> void:
	await _arrange(Weapons.BANE)
	var a: Enemy = level.foes[0]
	var b: Enemy = level.foes[1]
	a.position = Vector2(194,240)
	b.position = Vector2(207,240)
	a.apply_blossom(hero)
	hero.use_weapon(0)
	await _ticks(4)
	_check(is_equal_approx(a.last_damage,16.8) and is_equal_approx(b.last_damage,10.5), "Bane marked and unmarked in one thrust")
	await _arrange(Weapons.BLADES)
	a = level.foes[0]
	b = level.foes[1]
	a.position = Vector2(189,240)
	b.position = Vector2(195,240)
	a.facing = 1
	b.facing = -1
	hero.use_weapon(0)
	await _ticks(3)
	_check(is_equal_approx(a.last_damage,13.6) and is_equal_approx(b.last_damage,8.5), "daggers check each target facing")
	await _arrange(Weapons.FAN)
	a = level.foes[0]
	b = level.foes[1]
	a.position = Vector2(185,240)
	b.position = Vector2(242,240)
	hero.use_weapon(0)
	await _until(func() -> bool: return b.health < b.maximum_hp)
	_check(is_equal_approx(a.last_damage,12.8) and b.last_damage == 8.0, "three close petals crit once then pierce to ordinary distant hit")
	hero.position.x -= 22
	await _ticks(48)
	_check(is_equal_approx(a.maximum_hp-a.health,25.6) and is_equal_approx(b.maximum_hp-b.health,20.8), "return homes to moving caster, one hit per victim per leg")
	await _arrange(Weapons.SCYTHE)
	a = level.foes[0]
	a.position = Vector2(229,240)
	a.maximum_hp = 300
	a.health = 300
	hero.use_weapon(0)
	await _ticks(12)
	_check(a.velocity.x < -80 and a.last_damage == 28.0, "scythe first stage pulls into range")
	await _until(func() -> bool: return hero._attack == null)
	a.parry_stun(1.2)
	hero.use_weapon(0)
	await _ticks(17)
	_check(a.velocity.x >= 390 and is_equal_approx(a.last_damage,28 * 1.87 * 1.6), "scythe second stage crits and launches stunned enemy")

func _tactics() -> void:
	await _arrange(Weapons.MAIN_ID)
	var a: Enemy = level.foes[0]
	var b: Enemy = level.foes[1]
	a.position = Vector2(229,240)
	b.position = Vector2(263,240)
	var wisp: Enemy = level.foes[2]
	wisp.position = a.combat_center() + Vector2(-36,0)
	_check(not hero.tactics.activate(1,1) and hero.state.gadget_cds[1] == 0.0, "empty seal costs no cooldown")
	a.apply_blossom(hero)
	a.apply_blossom(hero)
	b.apply_blossom(hero)
	_check(hero.tactics.activate(1,1), "seal triggers on at least one carrier")
	_check(a.last_damage == 54.0 and b.last_damage == 42.0 and wisp.last_damage == 20.0, "chain uses every source stack, clips a bystander once")
	_check(a.stun_left >= 1.2 and b.stun_left >= 1.2 and wisp.stun_left > 0.0 and a.blossom.stacks + b.blossom.stacks == 0, "seal stuns and consumes marks")
	await _arrange(Weapons.MAIN_ID)
	a = level.foes[0]
	b = level.foes[1]
	a.position = Vector2(331,240)
	b.position = Vector2(363,240)
	_key(KEY_1)
	await _ticks(2)
	var shot: Bomb
	for node: Node in level.get_children():
		if node is Bomb:
			shot = node
	_check(shot != null and shot.bomb and shot.velocity.y < 0 and hero.state.gadget_cds[0] > 6.8, "one key throws an arcing bomb")
	var bounced: bool = await _until(func() -> bool: return is_instance_valid(shot) and shot.bounces == 1 and shot.velocity.y < 0, 49)
	_check(bounced, "bomb rebounds on the floor before exploding")
	await _until(func() -> bool: return a.last_damage > 0.0,42)
	_check(a.last_damage == 26 and b.last_damage == 26 and a.blossom.stacks == 1 and b.blossom.stacks == 1, "bomb deals radial damage and marks both victims")
	await _arrange(Weapons.MAIN_ID)
	a = level.foes[0]
	a.position = Vector2(271,240)
	hero.state.equip_gadget(1,Gadgets.LANTERN)
	_key(KEY_2)
	await _ticks(3)
	a.position.y -= 32
	_check(hero.state.lantern_left > 8.9 and hero.tactics._lamp.visible, "second key summons the lamp")
	await _until(func() -> bool: return a.health <= a.maximum_hp - 18,100)
	_check(a.health <= a.maximum_hp - 18 and hero.state.gadget_cds[1] > 9, "lamp repeatedly tracks a moving target")


func _reversal() -> void:
	await _arrange(Weapons.MAIN_ID)
	var lamp := level.foes[2]
	lamp.position = hero.combat_center() + Vector2(82,0)
	lamp._windup_left = 0.01
	lamp._tick_lantern(1.0/60,hero)
	var salvo: Array[Wisp] = []
	for node: Node in level.get_children():
		if node is Wisp:
			salvo.append(node)
	if not _check(salvo.size() == 3, "dungeon lantern telegraphs a three-wisp volley"):
		return
	hero.begin_parry()
	salvo[0].global_position = hero.combat_center() + Vector2(11,0)
	await _ticks(2)
	_check(is_instance_valid(salvo[0]) and salvo[0].reflected and salvo[0].damage == 32.5, "umbrella reflects for 2.5 times damage")
	_check(not is_instance_valid(salvo[1]) and not is_instance_valid(salvo[2]), "parry dispels the two flanking projectiles")
	HitstopManager.clear()
	await _until(func() -> bool: return not lamp.is_alive(),50)
	_check(lamp.health == 0.0 and hero.state.hp == 100.0 and hero.state.energy == 20, "one reflected shot kills the caster without player damage")


func _elite() -> void:
	await _arrange(Weapons.SCYTHE,Gen.ELITE)
	var stone := level.foes[0]
	stone.position = Vector2(209,240)
	stone.receive_player_hit(20,Vector2(220,-55),false,hero,&"normal",32.0)
	_check(stone.velocity == Vector2.ZERO and stone.poise == 68, "armour resists stagger but consumes poise")
	stone.receive_player_hit(28,Vector2(398,-138),false,hero,&"normal",90.0)
	_check(stone.poise == 0 and stone.velocity.x == 398 and stone.stun_left > 1.5, "heavy stroke breaks and launches the golem")
	for i: int in 6:
		_check(Golem.frame(i).normal_texture != null, "golem pose %d normal" % i)
	stone.reset_training_state()
	stone.position = Vector2(209,240)
	stone._attack_cooldown = 0
	stone._tick_golem(1.0/60,hero)
	_check(stone.smash and stone._windup_left > 0.8, "red smash telegraphed")
	hero.begin_parry()
	stone._tick_golem(0.9,hero)
	_check(hero.state.hp == 66.0 and stone.poise == 100, "red smash cannot be parried")
	await _arrange(Weapons.MAIN_ID,Gen.ELITE)
	stone = level.foes[0]
	stone.position = Vector2(208,240)
	stone._windup_left = 0.17
	hero.begin_dash()
	stone.set_physics_process(true)
	await _ticks(14)
	_check(hero.position.x > stone.position.x and hero.state.hp == 100.0, "dash crosses through the red smash")
	await _arrange(Weapons.MAIN_ID,Gen.ELITE)
	stone = level.foes[0]
	stone.position = Vector2(208,240)
	stone.smash = false
	stone._windup_left = 0.05
	hero.begin_parry()
	stone.set_physics_process(true)
	await _ticks(6)
	_check(stone.stun_left > 1.3 and stone.poise == 0 and hero.state.hp == 100 and hero.state.parry_cd == 0, "gold sweep parry breaks poise and refunds cooldown")
	_check(stone.smash, "parried sweep schedules the red smash after recovery")
	stone.receive_player_hit(500,Vector2.ZERO,false,hero)
	_check(level.run.visit().drop_x > 0 and hero.state.coins == 40 and hero.state.crystals == 6, "elite guarantees chest, coins and crystals")
	var before: int = level.points.size()
	stone.receive_player_hit(500,Vector2.ZERO,false,hero)
	_check(level.points.size() == before and level.run.kills == 1, "elite cannot reward the same defeat twice")


func _reload_room() -> bool:
	level.capture()
	var prior := level.run.serialize()
	if not _check(SaveManager.save_run(1,prior) == OK, "mid-combat checkpoint written"):
		return false
	var trip := Run.new()
	var source := SaveManager.load_run(1)
	if not _check(trip.restore(source), "mid-combat data validates"):
		return false
	level.free()
	HitstopManager.clear()
	level = Room.instantiate() as Stage
	level.run = trip
	add_child(level)
	hero = level.player
	for enemy: Enemy in level.foes:
		enemy.set_physics_process(false)
	level.capture()
	_check(_same_live_state(prior,trip.serialize()), "every live field including the active strike and missiles restored")
	return true


# A full-precision JSON round trip of 60 Hz timers can still differ by one
# double ULP. Compare all keys and types, permitting only float roundoff.
func _same_live_state(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	if a is Dictionary:
		if a.size() != b.size():
			return false
		for key: String in a:
			if not b.has(key) or not _same_live_state(a[key],b[key]):
				return false
		return true
	if a is Array:
		if a.size() != b.size():
			return false
		for i: int in a.size():
			if not _same_live_state(a[i],b[i]):
				return false
		return true
	if a is float:
		return absf(a-b) <= 8.9e-16 * maxf(absf(a),absf(b))
	return a == b


func _save_in_flight() -> void:
	await _arrange(Weapons.FAN)
	level.foes[0].position = Vector2(185,240)
	level.foes[1].position = Vector2(242,240)
	level.foes[2].position = Vector2(373,147)
	level.foes[1]._home_heading = 1.0
	hero.use_weapon(0)
	await _until(func() -> bool: return level.foes[0].last_damage > 0)
	_check(is_equal_approx(level.foes[0].last_damage,12.8), "first fan petal has connected before save")
	hero.state.equip_gadget(1,Gadgets.LANTERN)
	hero.tactics.activate(0,-1.0)
	hero.tactics.activate(1,1.0)
	var shot := level.foes[2].launch_wisp() as Wisp
	shot.global_position = Vector2(242,125)
	shot.parry_reflect(hero,2.5)
	HitstopManager.clear()
	await _ticks(2)
	if not await _reload_room():
		return
	var state: Dictionary = level.run.combat
	_check(level.foes[1]._home_heading == 1.0, "a patrolling guard resumes in the same direction")
	_check(state.shots.size() == 4 and hero.state.lantern_left > 0 and hero.state.gadget_cds[0] > 6.0, "save includes fan, bomb, lamp shot and reflected hostile wisp")
	var corrupt := level.run.serialize()
	var shifted := corrupt.duplicate(true)
	shifted.combat.hero.clock += 0.000001
	_check(not _same_live_state(corrupt,shifted), "even a microsecond of timer drift would fail the live comparison")
	for saved: Dictionary in corrupt.combat.shots:
		if saved.kind == "fan":
			saved.hits.append(123)
	_check(not Run.valid_data(corrupt), "malformed hit target is rejected before indexing")
	var fan: Fan
	for node: Node in level.get_children():
		if node is Fan:
			fan = node as Fan
		elif node is Wisp:
			_check((node as Wisp).reflected and (node as Wisp).damage == 32.5, "reflected multiplier survives disk exactly once")
		elif node is Bomb and not (node as Bomb).bomb:
			_check((node as Bomb).target == level.foes[0], "lamp retargets the original foe by spawn index")
			node.queue_free()
	_check(fan != null and fan._hits.has(level.foes[0]), "restored fan remembers which victim was hit")
	await _ticks(14)
	_check(is_equal_approx(level.foes[0].maximum_hp-level.foes[0].health,12.8), "restoring cannot duplicate the outbound hit")
	await _ticks(38)
	_check(is_equal_approx(level.foes[0].maximum_hp-level.foes[0].health,25.6), "fan still connects on return after restore")
	_check(not level.foes[2].is_alive(), "reflected wisp still reaches the right caster")
	_check(level.run.travel("r2") and level.run.combat.is_empty(), "door discards outgoing room projectiles")


func _save_in_swing() -> void:
	await _arrange(Weapons.BANE)
	level.foes[0].position = Vector2(195,240)
	hero.use_weapon(0)
	await _ticks(3)
	_check(hero._attack_fx and hero._attack_stage == 1, "checkpoint on first active frame")
	if not await _reload_room():
		return
	await _ticks(9)
	_check(hero._queued_stage == 2 and is_equal_approx(level.foes[0].maximum_hp-level.foes[0].health,10.5), "resume prevents duplicate melee contact and advances combo")
	hero.use_weapon(0)
	_check(hero._attack_stage == 2, "second stage follows a restored first hit")
	await _arrange(Weapons.MAIN_ID)
	hero.begin_parry()
	await _ticks(4)
	if not await _reload_room():
		return
	_check(hero.parry_active() and hero.state.parry_cd > 0, "remaining active guard window restored")
	await _ticks(8)
	_check(not hero.parry_active(), "resume does not reset the parry clock")
