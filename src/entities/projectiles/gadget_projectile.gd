extends Node2D

const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Gear = preload("res://src/art/armory_art.gd")
const Effect = preload("res://src/art/combat_effect.gd")
const Layers = preload("res://src/core/collision_layers.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Snapshot = preload("res://src/core/combat_snapshot.gd")

var caster: Node2D
var target: Enemy
var velocity: Vector2
var bounces: int = 0
var bomb: bool
var trinity: bool = false
var synergy_spawned: bool = false
var _age: float = 0.0
var _tail: PackedVector2Array = PackedVector2Array()
var _sprite: Sprite2D


func launch(player: Node2D, at: Vector2, direction: float, enemy: Enemy = null, spirit: bool = false) -> void:
	caster = player
	target = enemy
	trinity = spirit
	bomb = enemy == null and not trinity
	velocity = Vector2(171 * direction, -198) if bomb else Vector2(direction * 155, -92)
	add_to_group(&"training_transients")
	player.get_parent().add_child(self)
	global_position = at
	z_index = 6
	var unlit := CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unlit
	_sprite = Sprite2D.new()
	_sprite.texture = Gear.icon(Gadgets.BOMB) if bomb else Pixel.asset(&"wisp_projectile")
	_sprite.scale = Vector2.ONE * (0.68 if bomb else 0.85)
	_sprite.self_modulate = Color(1.22, 1.12, 1.0) if bomb else Color(0.9, 1.46, 1.5)
	if trinity:
		_sprite.self_modulate = Color(0.63,1.4,2.05)
	_sprite.use_parent_material = true
	add_child(_sprite)
	var light := PointLight2D.new()
	light.texture = Pixel.light_texture()
	light.color = Color("#ff8947") if bomb else Color("#61ffe1")
	light.texture_scale = 0.52
	light.height = 24
	light.energy = 1.2
	add_child(light)


func snapshot(foes: Array[Enemy]) -> Dictionary:
	var data: Dictionary = {"kind":"bomb" if bomb else ("trinity" if trinity else "lamp"),"start":Snapshot.pack(global_position),
		"vector":Snapshot.pack(velocity),"age":_age,"bounces":bounces,"target":foes.find(target)}
	if trinity and synergy_spawned:
		data["syn_wisp"] = true
	return data


func resume(data: Dictionary, user: Node2D, foes: Array[Enemy]) -> void:
	var id: int = int(data.target)
	var motion: Vector2 = Snapshot.unpack(data.vector)
	synergy_spawned = data.kind == "trinity" and data.get("syn_wisp", false) is bool and bool(data.get("syn_wisp", false))
	launch(user,Snapshot.unpack(data.start),signf(motion.x),foes[id] if id >= 0 else null,data.kind == "trinity")
	velocity = motion
	bounces = int(data.bounces)
	_age = float(data.age)


static func nearest(tree: SceneTree, from: Vector2, radius: float) -> Enemy:
	var closest: Enemy
	var best: float = radius * radius
	for node: Node in tree.get_nodes_in_group(&"training_enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		var distance: float = from.distance_squared_to(enemy.combat_center())
		if distance < best:
			closest = enemy
			best = distance
	return closest


func _physics_process(delta: float) -> void:
	if HitstopManager.frozen():
		return
	_age += delta
	if not is_instance_valid(caster) or _age > 3.5:
		queue_free()
		return
	_tail.append(global_position)
	if _tail.size() > 8:
		_tail.remove_at(0)
	queue_redraw()
	if bomb:
		_bounce(delta)
	else:
		_seek(delta)


func _bounce(delta: float) -> void:
	velocity.y += 690.0 * delta
	var next: Vector2 = global_position + velocity * delta
	var mask: int = Layers.WORLD
	if velocity.y > 0.0:
		mask |= Layers.ONEWAY
	var ray := PhysicsRayQueryParameters2D.create(global_position, next, mask)
	var collision: Dictionary = get_world_2d().direct_space_state.intersect_ray(ray)
	if not collision.is_empty():
		var surface: Vector2 = collision.normal
		next = collision.position + surface * 0.7
		if surface.y < -0.5:
			bounces += 1
			if bounces >= 2:
				global_position = next
				_explode()
				return
			SfxSynth.play(&"needle")
		if not surface.is_zero_approx():
			velocity = velocity.bounce(surface) * 0.67
	global_position = next
	_sprite.rotation = clampf(velocity.y * 0.0016, -0.45, 0.45) * signf(velocity.x)
	if nearest(get_tree(), next, 17.0) != null:
		_explode()


func _explode() -> void:
	var center: Vector2 = global_position
	Effect.new().play(get_parent(), center, &"dive", 1, Color("#ff9548"), Gadgets.BLAST_RADIUS)
	GameEvents.shockwave_requested.emit(center, 0.52)
	var hit: bool = false
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive() or center.distance_to(enemy.combat_center()) > Gadgets.BLAST_RADIUS:
			continue
		enemy.apply_blossom(caster)
		var push_dir: float = signf(enemy.position.x - center.x)
		var push := Vector2(push_dir * 101, -102)
		var base_bomb: float = float(caster.call(&"blossom_damage", 26.0))
		var t_node: Node = caster.get("tactics") as Node
		if t_node != null and t_node.has_method(&"gadget_synergy_damage"):
			var c_scale: float = float(caster.call(&"crimson_scroll_scale")) if caster.has_method(&"crimson_scroll_scale") else 1.0
			base_bomb = float(t_node.call(&"gadget_synergy_damage", Gadgets.BOMB, enemy, base_bomb / maxf(0.01, c_scale), false, false))
		var dealt: float = enemy.receive_player_hit(base_bomb, push, false, caster, &"blossom", 22.0)
		if dealt > 0.0 and t_node != null and t_node.has_method(&"trigger_gadget_synergy"):
			t_node.call(&"trigger_gadget_synergy", Gadgets.BOMB, enemy, push_dir if push_dir != 0.0 else 1.0, false)
		hit = true
	if hit:
		HitstopManager.impact(&"heavy", Vector2.DOWN, center)
	SfxSynth.play(&"bomb")
	queue_free()


func _seek(delta: float) -> void:
	if not is_instance_valid(target) or not target.is_alive():
		target = nearest(get_tree(), global_position, 250)
		if target == null:
			if trinity and _age < 0.85:
				velocity = velocity.rotated(delta*4.7)
				global_position += velocity * delta
				return
			queue_free()
			return
	var desired: Vector2 = target.combat_center() - global_position
	if trinity and _age < 0.12:
		global_position += velocity * delta
		return
	velocity = Vector2.from_angle(rotate_toward(velocity.angle(), desired.angle(), (17.0 if trinity else 10.0) * delta)) * 275
	var end := global_position + velocity * delta
	if not get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, end, Layers.WORLD)).is_empty():
		queue_free()
		return
	global_position = end
	_sprite.rotation = velocity.angle()
	if end.distance_to(target.combat_center()) < 14.0:
		var wisp_dmg: float = 14.0 if trinity else 9.0
		var hit_dir: float = signf(velocity.x)
		var hit_behind: bool = hit_dir != 0.0 and hit_dir * target.facing > 0.0
		var t_node: Node = caster.get("tactics") as Node
		if not trinity and not synergy_spawned and t_node != null and t_node.has_method(&"gadget_synergy_damage"):
			wisp_dmg = float(t_node.call(&"gadget_synergy_damage", Gadgets.LANTERN, target, wisp_dmg, hit_behind, false))
		elif trinity and caster.has_method(&"gadget_scroll_scale"):
			wisp_dmg *= float(caster.call(&"gadget_scroll_scale", Gadgets.LANTERN))
		var dealt: float = target.receive_player_hit(wisp_dmg, Vector2.ZERO, false, caster, &"normal", 6.0, &"spell")
		if dealt > 0.0 and not trinity and not synergy_spawned and t_node != null and t_node.has_method(&"trigger_gadget_synergy"):
			t_node.call(&"trigger_gadget_synergy", Gadgets.LANTERN, target, hit_dir if hit_dir != 0.0 else 1.0, false)
		Effect.new().play(get_parent(), end, &"spark", hit_dir, Color("#76ffea"))
		queue_free()


func _draw() -> void:
	for index: int in range(1, _tail.size()):
		var tint: Color = Color("#ffad63") if bomb else Color("#87ffed")
		var at: Vector2 = to_local(_tail[index]).round()
		draw_rect(Rect2(at, Vector2.ONE * (1 + index / 3)), Color(tint, index * 0.10))
