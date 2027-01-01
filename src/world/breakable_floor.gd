extends StaticBody2D
## Breakable cracked stone floor slab sealing sunken crypts or elevated decks.
## Layout v3 floor slabs are solid WORLD colliders so normal Down+Jump cannot bypass them.

const BiomeArt = preload("res://src/art/biome_art.gd")
const Layers = preload("res://src/core/collision_layers.gd")
const Effect = preload("res://src/art/combat_effect.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")

signal shattered(slab_index: int)

var slab_index: int = 0
var rect: Rect2i
var intact: bool = true
var solid_floor: bool = true
var _sprite: Sprite2D
var _glow: PointLight2D
var _collider: CollisionShape2D
var _debris: Array[Dictionary] = []
var _clock: float = 0.0


func setup(index: int, area: Rect2i, already_broken: bool = false, is_solid: bool = true) -> void:
	slab_index = index
	rect = area
	intact = not already_broken
	solid_floor = is_solid
	position = Vector2(area.position)
	collision_layer = (Layers.WORLD if solid_floor else Layers.ONE_WAY) if intact else 0
	collision_mask = 0
	z_index = 1
	add_to_group(&"breakable_floors")


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(rect.size.x, 16.0 if solid_floor else 8.0)
	_collider = CollisionShape2D.new()
	_collider.position = shape.size * 0.5
	_collider.shape = shape
	_collider.one_way_collision = not solid_floor
	_collider.one_way_collision_margin = 2.0
	_collider.disabled = not intact
	add_child(_collider)

	_sprite = Sprite2D.new()
	_sprite.texture = BiomeArt.slab(true)
	_sprite.centered = false
	_sprite.visible = intact
	add_child(_sprite)

	_glow = PointLight2D.new()
	_glow.position = Vector2(rect.size.x * 0.5, 8.0)
	_glow.texture = BiomeArt.light_texture()
	_glow.color = Color("#79f2da")
	_glow.energy = 0.68
	_glow.texture_scale = 0.72
	_glow.height = 18.0
	_glow.enabled = intact
	add_child(_glow)


func covers_slam(feet_pos: Vector2) -> bool:
	if not intact:
		return false
	return (
		feet_pos.x >= float(rect.position.x) - 10.0
		and feet_pos.x <= float(rect.end.x) + 10.0
		and feet_pos.y >= float(rect.position.y) - 24.0
		and feet_pos.y <= float(rect.position.y) + 18.0
	)


func shatter(hero: Node2D = null) -> bool:
	if not intact:
		return false
	intact = false
	collision_layer = 0
	if is_instance_valid(_collider):
		_collider.disabled = true
	if is_instance_valid(_sprite):
		_sprite.visible = false
	if is_instance_valid(_glow):
		_glow.enabled = false
	var center := Vector2(rect.position) + Vector2(rect.size.x * 0.5, 8.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4099 + slab_index * 131 + rect.position.x
	for i: int in 14:
		var sx: float = rng.randf_range(4.0, float(rect.size.x) - 4.0)
		var sy: float = rng.randf_range(0.0, 12.0)
		var vel := Vector2(rng.randf_range(-92.0, 92.0), rng.randf_range(-78.0, 46.0))
		var col: Color = [Color("#4a5d7c"), Color("#2c344d"), Color("#79f2da"), Color("#edaf64")][i % 4]
		_debris.append({
			"pos": Vector2(sx, sy), "vel": vel, "size": rng.randi_range(2, 5),
			"life": rng.randf_range(0.38, 0.68), "max_life": 0.68, "color": col
		})
	Effect.new().play(get_parent(), center, &"dive", 1.0, Color("#8ceee0"), 42.0)
	GameEvents.shockwave_requested.emit(center, 0.72)
	# Exact 60 ms slab-break hitstop + single downward shake (keeps heavy 65 ms untouched).
	HitstopManager.impact(&"slab_break", Vector2.DOWN, center)
	SfxSynth.play(&"slab_break")
	# Shockwave stuns & damages enemies below the breach ONLY with unobstructed line of sight.
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var ray_from: Vector2 = center + Vector2(0.0, 12.0)
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		var target_pos: Vector2 = enemy.combat_center()
		var diff: Vector2 = target_pos - center
		if absf(diff.x) > 64.0 or diff.y < -6.0 or diff.y > 112.0:
			continue
		var query := PhysicsRayQueryParameters2D.create(ray_from, target_pos, Layers.WORLD, [get_rid()])
		var hit_wall: Dictionary = space.intersect_ray(query)
		if not hit_wall.is_empty():
			continue
		enemy.parry_stun(1.0)
		enemy.receive_player_hit(28.0, Vector2(signf(diff.x) * 90.0, -70.0), false, hero, &"normal", 36.0, &"dive")
	shattered.emit(slab_index)
	queue_redraw()
	return true


func _physics_process(delta: float) -> void:
	_clock += delta
	if intact:
		if is_instance_valid(_glow):
			_glow.energy = 0.52 + 0.24 * (0.5 + 0.5 * sin(_clock * 3.4 + float(slab_index)))
		queue_redraw()
		return
	if _debris.is_empty():
		return
	var alive: Array[Dictionary] = []
	for chunk: Dictionary in _debris:
		chunk["life"] = float(chunk["life"]) - delta
		if float(chunk["life"]) <= 0.0:
			continue
		var vel: Vector2 = chunk["vel"]
		vel.y += 460.0 * delta
		chunk["vel"] = vel
		chunk["pos"] = Vector2(chunk["pos"]) + vel * delta
		alive.append(chunk)
	_debris = alive
	queue_redraw()


func _draw() -> void:
	if intact and solid_floor:
		for mote: int in 7:
			var t := fposmod(_clock*.64+mote*.37,1.0)
			var x := 9+mote*8+roundf(sin(mote+t*5)*2)
			draw_rect(Rect2(x,16+floorf(t*21),2 if mote%3==0 else 1,1),Color(1.5,1.13,.6,.9*(1.0-t)))
		# Soft cellar glow seeping upward through the hairline stone fissures.
		var pulse: float = 0.16 + 0.10 * sin(_clock * 3.4 + float(slab_index))
		for i: int in 3:
			var bx: float = 14.0 + float(i) * 18.0
			draw_line(Vector2(bx, 1.0), Vector2(bx + (i - 1) * 3.0, -10.0), Color(0.55, 0.96, 0.88, pulse), 2.0)
	for chunk: Dictionary in _debris:
		var pos: Vector2 = chunk["pos"]
		var sz: float = float(chunk["size"])
		var alpha: float = clampf(float(chunk["life"]) / float(chunk["max_life"]), 0.0, 1.0)
		var c: Color = chunk["color"]
		draw_rect(Rect2(pos.round(), Vector2(sz, sz)), Color(c.r, c.g, c.b, alpha))
