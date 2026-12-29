extends Node2D
## Active time and shot delay belong to the hero state so the lantern follows
## through a portal and continues after disk resume, without a free recast.

const Spirit = preload("res://src/art/spirit_effect.gd")
const Relics = preload("res://src/core/relic_catalog.gd")
const C = preload("res://src/core/combat_constants.gd")
const State = preload("res://src/core/run_state.gd")
const Gear = preload("res://src/art/armory_art.gd")
const Effect = preload("res://src/art/combat_effect.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Shot = preload("res://src/entities/projectiles/gadget_projectile.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")

var _clock: float = 0.0
var hero: Node2D
var state: State
var _lamp: Sprite2D


func _ready() -> void:
	hero = get_parent() as Node2D
	_lamp = Sprite2D.new()
	_lamp.texture = Gear.icon(Gadgets.LANTERN)
	_lamp.scale = Vector2.ONE * 0.66
	_lamp.hide()
	add_child(_lamp)
	var light := PointLight2D.new()
	light.texture = Gear.light_texture()
	light.color = Color("#51ffdc")
	light.energy = 1.5
	light.height = 32
	light.texture_scale = 0.9
	_lamp.add_child(light)


func step(delta: float, facing: float) -> void:
	_clock += delta
	if not state.relics.is_empty():
		queue_redraw()
	_lamp.visible = state.lantern_left > 0.0
	if not _lamp.visible:
		return
	var aim := Vector2(-19 * facing, -58 + sin(state.lantern_left * 4) * 3)
	_lamp.position = aim if _lamp.position == Vector2.ZERO else _lamp.position.lerp(aim, 1.0 - exp(-delta * 10))
	if state.shot_left > 0.0:
		return
	var target: Enemy = Shot.nearest(get_tree(), _lamp.global_position, 245)
	if target != null:
		var direction := signf(target.global_position.x - _lamp.global_position.x)
		Shot.new().launch(hero, _lamp.global_position, direction, target)
		state.shot_left = Gadgets.SHOT_INTERVAL
		SfxSynth.play(&"flutter")


func activate(slot: int, facing: float) -> bool:
	if slot not in [0, 1] or state.hp <= 0 or state.gadget_cds[slot] > 0.0:
		return false
	var item: StringName = state.gadget_slots[slot]
	if item == Gadgets.SEAL and not detonate():
		GameEvents.combat_bubble.emit(global_position, "还没种下血梅香呢！")
		return false
	if not state.activate_gadget(slot):
		return false
	if state.relics.has(Relics.HASTE):
		Spirit.new().play(hero.get_parent(),hero.global_position+Vector2(0,-22),&"haste",facing,21)
	if item == Gadgets.BOMB:
		Shot.new().launch(hero, global_position + Vector2(5 * facing, -23), facing)
		SfxSynth.play(&"dash")
	elif item == Gadgets.LANTERN:
		_lamp.position = Vector2(-16 * facing, -55)
		step(0.0, facing)
		SfxSynth.play(&"outfit")
	return true


func release_wisps(direction: float) -> void:
	var start := global_position + Vector2(0,-20)
	var target: Enemy = Shot.nearest(get_tree(),start,290)
	for i: int in range(-1,2):
		var flame := Shot.new()
		flame.launch(hero,start,direction,target,true)
		flame.velocity = Vector2(direction*172,-82).rotated(direction*i*1.23)
	Spirit.new().play(hero.get_parent(),start,&"wisps",direction,25)


func _draw() -> void:
	if not state:
		return
	if state.paper_ready:
		var p := Vector2(18,-33+sin(_clock*3.8)*4)
		Spirit.rim(self,p,8,9,Color(1.28,1.12,0.63,0.74),_clock*2,28)
		Spirit.dot(self,p-Vector2(2,6),Spirit.WHITE,5,4)
		Spirit.dot(self,p-Vector2(5,2),Spirit.GOLD,11,3)
		Spirit.dot(self,p-Vector2(2,2),Spirit.WHITE,5,6)
		Spirit.dot(self,p-Vector2(1,1),Spirit.RED,3,2)
		for x: int in [-2,1]:
			Spirit.dot(self,p+Vector2(x,4),Spirit.GOLD,2,3)
	if state.armor_left > 0:
		Spirit.rim(self,Vector2(0,-14),20,8,Spirit.GOLD,_clock*5)
		for i: int in 4:
			Spirit.flame(self,Vector2(sin(_clock*5+i*PI*0.5)*19,-7),8+3*sin(_clock*14+i),_clock*7+i)
	if state.relics.has(Relics.COUPON) and state.coupon_used and state.hp == 1.0:
		Spirit.glint(self,Vector2(14,-38),Spirit.ICE,2)
	if state.relics.has(Relics.RAGE) and state.is_low_hp():
		Spirit.petal(self,Vector2(-15,-24+sin(6*_clock)*7),_clock,Spirit.PEACH)
	if state.relics.has(Relics.BLOOM):
		for i: int in 5:
			Spirit.dot(self,Vector2(-12,-36)+Vector2.from_angle(i*TAU/5+_clock)*3,Spirit.PEACH,2,2)


func detonate() -> bool:
	# Snapshot *all* marks first. A secondary blast killing another carrier
	# must not suppress that carrier's explosion or count its stacks twice.
	var marks: Dictionary[Enemy, int] = {}
	var nearby: Array[Enemy] = []
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var enemy := node as Enemy
		if enemy == null or enemy.get_parent() != hero.get_parent() or not enemy.is_alive():
			continue
		nearby.append(enemy)
		if enemy.blossom.stacks > 0:
			marks[enemy] = enemy.blossom.stacks
			enemy.blossom.clear()
			Effect.new().play(hero.get_parent(), enemy.combat_center(), &"blossom", 1, Color("#ff486b"))
	if marks.is_empty():
		return false
	var spent_carriers := PackedVector2Array()
	for enemy: Enemy in nearby:
		var total: float = 0.0
		for carrier: Enemy in marks:
			if carrier.combat_center().distance_to(enemy.combat_center()) <= Gadgets.CHAIN_RADIUS:
				total += Gadgets.seal_damage(marks[carrier], carrier == enemy)
		if total > 0.0:
			enemy.parry_stun(Gadgets.STUN)
			enemy.receive_player_hit(float(hero.call(&"blossom_damage", total)), Vector2.ZERO, false, hero, &"blossom", 30, &"spell")
			if not enemy.is_alive() and marks.has(enemy):
				spent_carriers.append(enemy.combat_center())
			if enemy.is_alive() and state.relics.has(Relics.EROSION):
				enemy.exposed_left = C.EROSION_TIME
				Spirit.new().play(hero.get_parent(),enemy.combat_center(),&"seal")
	# Resolve plague after the simultaneous seal. New marks belong to
	# the next cast and a killed carrier still counts as marked.
	if state.relics.has(Relics.PLAGUE):
		for at: Vector2 in spent_carriers:
			hero.call(&"spread_blossom",at)
	var center: Vector2 = marks.keys()[0].combat_center()
	GameEvents.shockwave_requested.emit(center, 0.86)
	HitstopManager.impact(&"heavy", Vector2.UP, center)
	SfxSynth.play(&"seal")
	return true
