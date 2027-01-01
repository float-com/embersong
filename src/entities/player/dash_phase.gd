extends RefCounted

## Only enemy contact is phased. The hero and any displaced foe still sweep
## against the world, including when a wall blocks the last pixels of travel.
const Layers := preload("res://src/core/collision_layers.gd")
const Enemy := preload("res://src/entities/enemies/training_enemy.gd")
const GRACE := 0.14
const SLIDE := 205.0
var side := 1.0
var touched := false
var flashed := false
var _query := PhysicsShapeQueryParameters2D.new()


func start(direction: float) -> void:
	side = direction
	touched = false
	flashed = false
	_query.collision_mask = Layers.ENEMY
	_query.margin = 0.16


func overlaps(body: CollisionShape2D) -> Array[Enemy]:
	_query.shape = body.shape
	_query.transform = body.global_transform
	var foes: Array[Enemy] = []
	for result: Dictionary in body.get_world_2d().direct_space_state.intersect_shape(_query):
		var foe := result.collider as Enemy
		if foe != null and foe.is_alive() and not foe.is_queued_for_deletion():
			foes.append(foe)
			touched = true
	return foes


func ease_apart(hero: CharacterBody2D, foes: Array[Enemy], delta: float, remaining: float) -> void:
	# At a corner give the foe the part of the slide that the wall absorbed.
	# This is body separation only. It cannot interrupt attacks or stun a boss.
	for foe: Enemy in foes:
		var shape := foe.get_child(0) as CollisionShape2D
		if shape == null:
			continue
		var edge := shape.global_position.x + side * (shape.shape.get_rect().size.x * .5 + 7.35)
		var depth := (edge - hero.global_position.x) * side
		var need := depth if hero.is_on_wall() else depth - SLIDE * remaining
		if need > 0.0:
			foe.move_and_collide(Vector2(-side * minf(need, 300.0 * delta), 0))
