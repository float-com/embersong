extends Node2D
## Shared physical masonry, live lighting, camera and shadows for the two modes.

const Art = preload("res://src/art/procedural_pixel_factory.gd")
const Surface = preload("res://src/art/surface_art.gd")
const Props = preload("res://src/art/courtyard_props.gd")
const Layers = preload("res://src/core/collision_layers.gd")
const Player = preload("res://src/entities/player/player_controller.gd")
const Atmosphere = preload("res://src/world/courtyard_atmosphere.gd")
const Hud = preload("res://src/ui/hud.gd")
const Touch = preload("res://src/ui/touch_controls.gd")

var stage_width: float = 832.0
var stage_bounds := Rect2()
var _look_ahead := Vector2.ZERO
var ceiling: float = 98.0
var player: Player
var camera: Camera2D
var hud: Hud
var touch: Touch
var _sky: Atmosphere
var _terrain: Node2D
var _clock: float = 0.0
var _refresh_left: float = 1.0
var _shake_left: float = 0.0
var _shake_strength: float = 0.0
var _shake_direction: Vector2 = Vector2.RIGHT
var _lanterns: Array[Node2D] = []
var _shadows: Array[Sprite2D] = []
var _shadow_targets: Array[Node2D] = []


func _build_stage() -> void:
	_sky = Atmosphere.new()
	_sky.name = "BambooParallax"
	add_child(_sky)
	_terrain = Node2D.new()
	_terrain.name = "CourtyardMasonry"
	_terrain.z_index = -10
	add_child(_terrain)


func _process(delta: float) -> void:
	_clock += delta
	if OS.has_feature("editor") and DisplayServer.get_name() != "headless":
		_refresh_left -= delta
		if _refresh_left <= 0.0:
			Art.refresh_external_sprites()
			_refresh_left = 1.0
	_update_camera(delta)
	for index: int in _lanterns.size():
		var lantern: Node2D = _lanterns[index]
		lantern.rotation = sin(_clock * 1.26 + index * 1.4) * 0.095
		var lamp: PointLight2D = lantern.get_node("Flame") as PointLight2D
		lamp.energy = 1.58 + sin(_clock * 4.0 + index * 1.7) * 0.15 + sin(_clock * 7.7 - index) * 0.08


func _update_camera(delta: float, instant: bool = false) -> void:
	if stage_bounds.has_area():
		_follow_room(delta,instant)
	else:
		_follow_garden(delta,instant)
	_apply_shake(delta)
	if stage_bounds.has_area():
		# Camera2D normally applies offsets after limits. Bound that final
		# offset as well, including the first frame after changing aspect.
		var margin := get_viewport_rect().size/(2*camera.zoom.x)
		var shown := camera.position+camera.offset
		var bounds := _camera_bounds()
		camera.offset = shown.clamp(bounds.position+margin,bounds.end-margin)-camera.position
		_sky.set_view(camera.position+camera.offset,margin.x,margin.y)


func mobile_framing() -> bool:
	match SettingsManager.camera_framing:
		"standard": return false
		"mobile_close": return true
	var size := get_viewport_rect().size
	var enabled := touch._wanted if is_instance_valid(touch) else SettingsManager.default_touch_visible()
	return enabled or size.x >= size.y*1.85


func _camera_bounds() -> Rect2:
	return stage_bounds


func _framing_height(_size: Vector2, _instant: bool, _delta: float) -> float:
	return 240.0


func _frame_targets(center: Vector2, _half_view: Vector2) -> Vector2:
	return center


func _follow_room(delta: float, instant: bool) -> void:
	var size := get_viewport_rect().size
	var close := mobile_framing()
	var height := _framing_height(size,instant,delta) if close else 288.0
	var bounds := _camera_bounds()
	var zoom: float = maxf(size.y / minf(height,bounds.size.y-4),size.x/(bounds.size.x-8))
	camera.zoom = Vector2.ONE*zoom
	var half_view := size/(zoom*2)
	var min_center := bounds.position+half_view+Vector2.ONE
	var max_center := bounds.end-half_view-Vector2.ONE
	var aim := Vector2(player.facing*31.0+clampf(player.velocity.x*0.18,-46,46),
		-66+clampf(player.velocity.y*0.053,-24,19))
	if close:
		aim.y = -minf(half_view.y*.60,74) + clampf(player.velocity.y*.045,-12,22)
	var long_room := stage_bounds.size.x >= 1920
	if long_room:
		aim.x = player.facing * (36.0 + minf(18.0,absf(player.velocity.x)*0.1))
	_look_ahead = _look_ahead.lerp(aim,1.0 if instant else 1.0-exp(-delta*5.5))
	var wanted := (player.position+_look_ahead).clamp(min_center,max_center)
	var center := camera.position.lerp(wanted,1.0 if instant else 1.0-exp(-delta*8.8))
	if long_room and not instant:
		center.x = lerpf(camera.position.x, wanted.x, 1.0-exp(-delta*18.0))
	if close:
		center = _frame_targets(center,half_view)
	# Keep the hat on screen even during a sudden jump or long plunge.
	center.y = clampf(center.y,player.position.y-half_view.y*0.75,player.position.y+half_view.y-62)
	camera.position = center.clamp(min_center,max_center)


func _follow_garden(delta: float, instant: bool) -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	# Fill very wide displays without exposing the edge of the floor.
	# Leave four world pixels on each side for camera shake.
	var zoom_factor: float = maxf(viewport_size.y / (240.0 if mobile_framing() else 288.0), viewport_size.x / (stage_width - 8.0))
	camera.zoom = Vector2(zoom_factor, zoom_factor)
	var half_view: float = viewport_size.x / (zoom_factor * 2.0)
	var left: float = half_view + 4.0
	var right: float = maxf(left, stage_width - left)
	var target_x: float = clampf(player.position.x + player.facing * 45.0, left, right)
	var target_y: float = clampf(155.0 + (player.position.y - 216.0) * 0.36, ceiling, 155.0)
	if ceiling < 98.0:
		target_y = clampf(player.position.y - 58.0, ceiling, 155.0)
	target_y = maxf(target_y, player.position.y - viewport_size.y * 0.30 / zoom_factor)
	camera.position = camera.position.lerp(Vector2(target_x, target_y), 1.0 if instant else 1.0 - exp(-delta * 7.0))
	camera.position.x = clampf(camera.position.x,left,right)
	camera.position.y = clampf(camera.position.y,player.position.y - viewport_size.y*.37/zoom_factor,player.position.y+viewport_size.y*.5/zoom_factor-62)
	_sky.set_view(camera.position, half_view)


func _apply_shake(delta: float) -> void:
	if _shake_left > 0.0:
		# Use wall-clock velocity for screen feedback even during brief slow motion.
		_shake_left = maxf(0.0, _shake_left - delta / maxf(Engine.time_scale, 0.001))
		var decay: float = _shake_left / 0.20
		var slide: Vector2 = _shake_direction * sin(decay * TAU * 3.4)
		var cross: Vector2 = _shake_direction.orthogonal() * cos(decay * TAU * 4.3) * 0.26
		camera.offset = ((slide + cross) * _shake_strength * decay).round()
	else:
		camera.offset = Vector2.ZERO


func _shake(direction: Vector2, strength: float) -> void:
	var scaled: float = strength * SettingsManager.shake_scale
	if scaled <= 0.01:
		return
	if scaled >= _shake_strength or _shake_left <= 0.06:
		_shake_direction = direction if not direction.is_zero_approx() else Vector2.RIGHT
		_shake_strength = scaled
	_shake_left = 0.20


func _solid(rect: Rect2i, tile_id: StringName, layer: int, one_way: bool = false) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.position = Vector2(rect.position)
	body.collision_layer = layer
	body.collision_mask = 0
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(rect.size.x, 8 if one_way else rect.size.y)
	var collider: CollisionShape2D = CollisionShape2D.new()
	collider.position = shape.size * 0.5
	collider.shape = shape
	collider.one_way_collision = one_way
	collider.one_way_collision_margin = 2.0
	body.add_child(collider)
	_terrain.add_child(body)
	if tile_id.is_empty():
		return
	if one_way and tile_id == &"platform":
		var deck := _picture(body,Surface.board(rect.size.x),Vector2.ZERO)
		deck.name = "Deck"
		deck.self_modulate = Color(1.34,1.23,1.06)
		return
	for row: int in rect.size.y / 16:
		for column: int in rect.size.x / 16:
			var art_id: StringName = tile_id
			if tile_id == &"stone_edge":
				if column % 7 in [1, 5] or column % 13 == 3:
					art_id = &"stone_edge_moss"
				elif column % 5 == 2:
					art_id = &"stone_edge_crack"
			var flip: bool = rect.position.x == 0 if tile_id == &"wall" else (row + column) % 3 == 1
			_tile(body, art_id, Vector2(column * 16, row * 16), flip)


func _tile(parent: Node2D, id: StringName, at: Vector2, flip: bool = false) -> Sprite2D:
	return _picture(parent, Art.asset(id), at, flip)


func _picture(parent: Node2D, texture: CanvasTexture, at: Vector2, flip: bool = false) -> Sprite2D:
	var picture := Sprite2D.new()
	picture.texture = texture
	picture.centered = false
	picture.position = at
	picture.flip_h = flip
	parent.add_child(picture)
	return picture


func _hang_lantern(at: Vector2, length: int) -> void:
	var pivot := Node2D.new()
	pivot.position = at
	_terrain.add_child(pivot)
	var cord := Line2D.new()
	cord.width = 1.0
	cord.default_color = Color("#b47046")
	cord.points = PackedVector2Array([Vector2.ZERO, Vector2(0, length + 2)])
	pivot.add_child(cord)
	var aura := Sprite2D.new()
	var glow := CanvasItemMaterial.new()
	glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	aura.material = glow
	aura.texture = Art.light_texture()
	aura.scale = Vector2.ONE * 0.52
	aura.position = Vector2(0, length + 8)
	aura.modulate = Color("#ff5527", 0.51)
	pivot.add_child(aura)
	_picture(pivot, Props.tassel(), Vector2(-2, length + 15))
	_tile(pivot, &"lantern", Vector2(-8, length))
	var flame: PointLight2D = _add_light(pivot, aura.position, Color("#ff8b54"), 1.6, 152)
	flame.name = "Flame"
	_lanterns.append(pivot)


func _setup_shadows(actors: Array[Node2D]) -> void:
	_shadow_targets = actors
	for actor: Node2D in _shadow_targets:
		var shadow := Sprite2D.new()
		shadow.texture = Art.light_texture()
		shadow.self_modulate = Color("#0b0b1a")
		if actor==player:
			var matte := CanvasItemMaterial.new()
			matte.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			shadow.material = matte
			shadow.z_as_relative = false
			shadow.z_index = 14
		_terrain.add_child(shadow)
		_shadows.append(shadow)


func _place_shadows() -> void:
	var world: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	for i: int in _shadow_targets.size():
		var actor: Node2D = _shadow_targets[i]
		var from: Vector2 = actor.global_position - Vector2(0, 2)
		var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 125), Layers.WORLD | Layers.ONEWAY)
		var intersection: Dictionary = world.intersect_ray(query)
		var shadow: Sprite2D = _shadows[i]
		shadow.visible = actor.visible and not intersection.is_empty()
		if shadow.visible:
			var contact: Vector2 = intersection["position"]
			var lift: float = smoothstep(1.0, 120.0, contact.y - from.y)
			shadow.global_position = contact + Vector2(0, 1)
			shadow.scale = Vector2((0.43 if i == 0 else 0.34) - lift * 0.16, 0.061)
			shadow.self_modulate.a = 0.98 - lift * 0.75
			if actor==player:
				shadow.scale = Vector2(.37-lift*.1,.052)
				shadow.global_position.y += 1


func _add_light(parent: Node2D, at: Vector2, tint: Color, energy: float, diameter: float) -> PointLight2D:
	var light: PointLight2D = PointLight2D.new()
	light.position = at
	light.color = tint
	light.energy = energy
	light.texture = Art.light_texture()
	light.texture_scale = diameter / light.texture.get_width()
	light.height = diameter * 0.35
	parent.add_child(light)
	return light
