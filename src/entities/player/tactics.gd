extends Node2D
## Active time and shot delay belong to the hero state so the lantern follows
## through a portal and continues after disk resume, without a free recast.

const State = preload("res://src/core/run_state.gd")
const Gear = preload("res://src/art/armory_art.gd")
const Effect = preload("res://src/art/combat_effect.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Shot = preload("res://src/entities/projectiles/gadget_projectile.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")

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
	if item == Gadgets.BOMB:
		Shot.new().launch(hero, global_position + Vector2(5 * facing, -23), facing)
		SfxSynth.play(&"dash")
	elif item == Gadgets.LANTERN:
		_lamp.position = Vector2(-16 * facing, -55)
		step(0.0, facing)
		SfxSynth.play(&"outfit")
	return true


func detonate() -> bool:
	# Snapshot *all* marks first. A secondary blast killing another carrier
	# must not suppress that carrier's explosion or count its stacks twice.
	var marks: Dictionary[Enemy, int] = {}
	var nearby: Array[Enemy] = []
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		nearby.append(enemy)
		if enemy.blossom.stacks > 0:
			marks[enemy] = enemy.blossom.stacks
			enemy.blossom.clear()
			Effect.new().play(hero.get_parent(), enemy.combat_center(), &"blossom", 1, Color("#ff486b"))
	if marks.is_empty():
		return false
	for enemy: Enemy in nearby:
		var total: float = 0.0
		for carrier: Enemy in marks:
			if carrier.combat_center().distance_to(enemy.combat_center()) <= Gadgets.CHAIN_RADIUS:
				total += Gadgets.seal_damage(marks[carrier], carrier == enemy)
		if total > 0.0:
			enemy.parry_stun(Gadgets.STUN)
			enemy.receive_player_hit(float(hero.call(&"blossom_damage", total)), Vector2.ZERO, false, hero, &"blossom", 30)
	var center: Vector2 = marks.keys()[0].combat_center()
	GameEvents.shockwave_requested.emit(center, 0.86)
	HitstopManager.impact(&"heavy", Vector2.UP, center)
	SfxSynth.play(&"seal")
	return true
