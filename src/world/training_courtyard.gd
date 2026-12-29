extends Node2D

const Art = preload("res://src/art/procedural_pixel_factory.gd")
const Props = preload("res://src/art/courtyard_props.gd")
const CombatEffect = preload("res://src/art/combat_effect.gd")
const Layers = preload("res://src/core/collision_layers.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Player = preload("res://src/entities/player/player_controller.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Atmosphere = preload("res://src/world/courtyard_atmosphere.gd")
const Hud = preload("res://src/ui/hud.gd")
const Touch = preload("res://src/ui/touch_controls.gd")

const ROOM: String = "training_courtyard"
const COURT_WIDTH: float = 832.0
const START: Vector2 = Vector2(179, 239)
const PLATFORM_RECTS: Array[Rect2i] = [
	Rect2i(80, 176, 112, 16), Rect2i(272, 160, 112, 16),
	Rect2i(512, 160, 112, 16), Rect2i(672, 144, 96, 16)
]

@export_range(1, 3, 1) var save_slot: int = 1

var player: Player
var dummy: Enemy
var sentinel: Enemy
var wisp: Enemy
var camera: Camera2D
var hud: Hud
var touch: Touch
var _sky: Atmosphere
var _terrain: Node2D
var _checkpoint: Dictionary
var _meta: Dictionary
var _elapsed: float = 0.0
var _clock: float = 0.0
var _refresh_left: float = 1.0
var _shake_left: float = 0.0
var _shake_strength: float = 0.0
var _shake_direction: Vector2 = Vector2.RIGHT
var _lanterns: Array[Node2D] = []
var _shadows: Array[Sprite2D] = []
var _shadow_targets: Array[Node2D] = []


func _ready() -> void:
	if get_tree().current_scene == self:
		for argument: String in OS.get_cmdline_user_args():
			if argument.begins_with("--slot="):
				var number: String = argument.trim_prefix("--slot=")
				if number not in ["1", "2", "3"]:
					printerr("Embersong requires --slot=1, --slot=2 or --slot=3.")
					set_process(false)
					set_physics_process(false)
					get_tree().quit(2)
					return
				save_slot = number.to_int()
	_sky = Atmosphere.new()
	_sky.name = "BambooParallax"
	add_child(_sky)
	_terrain = Node2D.new()
	_terrain.name = "CourtyardMasonry"
	_terrain.z_index = -10
	add_child(_terrain)
	_build_courtyard()
	player = Player.new()
	player.name = "HuTao"
	player.position = START
	add_child(player)
	dummy = _spawn_enemy("PracticeDummy", Enemy.DUMMY, Vector2(232, 239))
	sentinel = _spawn_enemy("NightSentinel", Enemy.GUARD, Vector2(370, 239))
	wisp = _spawn_enemy("HollowLantern", Enemy.LANTERN, Vector2(452, 186))
	_setup_shadows()
	camera = Camera2D.new()
	camera.name = "CourtyardCamera"
	camera.zoom = Vector2(2.5, 2.5)
	camera.position = Vector2(260, 155)
	add_child(camera)
	camera.make_current()
	_meta = SaveManager.load_meta(save_slot)
	player.set_outfit(StringName(_meta.get("equipped_outfit", String(Outfits.DEFAULT_ID))))
	_checkpoint = SaveManager.load_run(save_slot)
	_restore_checkpoint()
	_update_camera(0.0, true)
	camera.force_update_scroll()
	var interface: CanvasLayer = CanvasLayer.new()
	interface.name = "PlayerInterface"
	interface.layer = 5
	add_child(interface)
	hud = Hud.new()
	hud.player = player
	hud.dummy = dummy
	interface.add_child(hud)
	touch = Touch.new()
	touch.player = player
	interface.add_child(touch)
	touch.set_overlay(OS.has_feature("mobile"))
	hud.set_touch_shown(touch.overlay_visible())
	if save_slot != 1:
		hud.notice("练功存档 · 槽位 %d" % save_slot)
	GameEvents.screen_shake.connect(_shake)
	GameEvents.perfect_parry.connect(_record_parry)
	GameEvents.enemy_defeated.connect(_record_kill)
	GameEvents.player_defeated.connect(_clear_training_run)


func _process(delta: float) -> void:
	_clock += delta
	_elapsed += delta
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
	var viewport_size: Vector2 = get_viewport_rect().size
	var zoom_factor: float = viewport_size.y / 288.0
	camera.zoom = Vector2(zoom_factor, zoom_factor)
	var half_view: float = viewport_size.x / (zoom_factor * 2.0)
	var target_x: float = clampf(player.position.x + player.facing * 45.0, half_view + 4.0, maxf(half_view + 4.0, COURT_WIDTH - half_view - 4.0))
	var target_y: float = clampf(155.0 + (player.position.y - 216.0) * 0.36, 98.0, 155.0)
	camera.position = camera.position.lerp(Vector2(target_x, target_y), 1.0 if instant else 1.0 - exp(-delta * 7.0))
	_sky.set_view(camera.position, half_view)
	if _shake_left > 0.0:
		# Use wall-clock velocity for screen feedback even during brief slow motion.
		_shake_left = maxf(0.0, _shake_left - delta / maxf(Engine.time_scale, 0.001))
		var decay: float = _shake_left / 0.20
		var slide: Vector2 = _shake_direction * sin(decay * TAU * 3.4)
		var cross: Vector2 = _shake_direction.orthogonal() * cos(decay * TAU * 4.3) * 0.26
		camera.offset = ((slide + cross) * _shake_strength * decay).round()
	else:
		camera.offset = Vector2.ZERO


func _physics_process(_delta: float) -> void:
	if InputRouter.consume(&"reset_training"):
		reset_training()
	if InputRouter.consume(&"low_hp_training"):
		player.set_health_fraction(0.45)
	if InputRouter.consume(&"charge_training"):
		player.fill_ultimate()
	if InputRouter.consume(&"cycle_outfit"):
		cycle_outfit()
	if InputRouter.consume(&"toggle_touch"):
		touch.set_overlay(not touch.overlay_visible())
		hud.set_touch_shown(touch.overlay_visible())
	if InputRouter.consume(&"toggle_bubbles"):
		hud.toggle_bubbles()
	if InputRouter.consume(&"interact"):
		save_checkpoint()
	_place_shadows()


func reset_training() -> void:
	InputRouter.discard_combat_inputs()
	for effect: Node in get_tree().get_nodes_in_group(&"training_transients"):
		effect.set_physics_process(false)
		effect.queue_free()
	HitstopManager.clear()
	_shake_left = 0.0
	player.reset_training_state()
	for target: Enemy in [dummy, sentinel, wisp]:
		target.reset_training_state()
	hud.reset_feedback()
	_update_camera(0, true)


func cycle_outfit() -> void:
	var next_outfit: StringName = Outfits.cycle(player.state.outfit_id)
	player.set_outfit(next_outfit)
	CombatEffect.new().play(self, player.combat_center(), &"change", player.facing, Outfits.get_outfit(next_outfit).particle_color)
	_meta["equipped_outfit"] = String(next_outfit)
	var result: Error = SaveManager.save_meta(save_slot, _meta)
	if result != OK:
		hud.notice("装束存档写入失败")
	SfxSynth.play(&"outfit")


func save_checkpoint() -> Error:
	if player.state.hp <= 0.0:
		return ERR_UNAVAILABLE
	if not _checkpoint.is_empty() and _checkpoint.get("room_id", "") != ROOM:
		hud.notice("保留其他房间的断点")
		return ERR_ALREADY_IN_USE
	var run: Dictionary = SaveManager.default_run() if _checkpoint.is_empty() else _checkpoint.duplicate(true)
	run["room_id"] = ROOM
	run["explored_rooms"] = [ROOM]
	run["hp"] = player.state.hp
	run["elapsed_seconds"] = _elapsed
	run["weapons"] = [String(player.state.weapon_slots[0]), String(player.state.weapon_slots[1])]
	run["room_map"] = {
		"x": player.position.x,
		"y": player.position.y,
		"energy": player.state.energy
	}
	var result: Error = SaveManager.save_run(save_slot, run)
	if result == OK:
		_checkpoint = run
	if hud != null:
		hud.notice("练功断点已记录" if result == OK else "断点写入失败")
	return result


func _clear_training_run() -> void:
	if _checkpoint.get("room_id", "") == ROOM:
		if SaveManager.clear_run(save_slot) == OK:
			_checkpoint.clear()
		else:
			hud.notice("无法清除本次练功断点")


func _restore_checkpoint() -> void:
	if _checkpoint.get("room_id", "") != ROOM or float(_checkpoint.get("hp", 0.0)) <= 0.0:
		return
	var room_map: Dictionary = _checkpoint.get("room_map", {})
	var saved_x: Variant = room_map.get("x", START.x)
	var saved_y: Variant = room_map.get("y", START.y)
	var saved_energy: Variant = room_map.get("energy", 0.0)
	if (saved_x is float or saved_x is int) and (saved_y is float or saved_y is int):
		player.position = Vector2(clampf(float(saved_x), 27.0, COURT_WIDTH - 27.0), clampf(float(saved_y), -5.0, 239.0))
	if saved_energy is float or saved_energy is int:
		player.state.gain_energy(float(saved_energy))
	player.state.weapon_slots = Weapons.restore_slots(_checkpoint["weapons"])
	player.set_health_fraction(float(_checkpoint["hp"]) / player.state.max_hp)
	player.snap_companion()
	_elapsed = float(_checkpoint.get("elapsed_seconds", 0.0))


func _record_parry() -> void:
	var counts: Dictionary = _meta["lifetime_stats"]
	counts["perfect_parries"] = int(counts.get("perfect_parries", 0)) + 1
	var achievements: Dictionary = _meta["achievements"]
	var first: bool = not achievements.has("first_parry")
	if first:
		achievements["first_parry"] = {"timestamp": Time.get_unix_time_from_system(), "progress": 1}
	if SaveManager.save_meta(save_slot, _meta) != OK:
		hud.notice("弹反记录写入失败")
	elif first:
		GameEvents.achievement_unlocked.emit(&"first_parry")


func _record_kill(_id: StringName) -> void:
	var counts: Dictionary = _meta["lifetime_stats"]
	counts["kills"] = int(counts.get("kills", 0)) + 1
	if SaveManager.save_meta(save_slot, _meta) != OK:
		hud.notice("击杀记录写入失败")


func _shake(direction: Vector2, strength: float) -> void:
	if strength >= _shake_strength or _shake_left <= 0.06:
		_shake_direction = direction if not direction.is_zero_approx() else Vector2.RIGHT
		_shake_strength = strength
	_shake_left = 0.20


func _spawn_enemy(enemy_name: String, kind: int, at: Vector2) -> Enemy:
	var enemy: Enemy = Enemy.new()
	enemy.name = enemy_name
	enemy.kind = kind
	enemy.position = at
	add_child(enemy)
	return enemy


func _build_courtyard() -> void:
	# The rail is broken in places so it reads as a backdrop and never as a ledge.
	for x: int in [26, 74, 266, 314, 362, 410, 479, 527, 576, 608, 684, 732, 780]:
		var y: int = 208 if x >= 732 else (224 if x >= 563 and x < 660 else 240)
		var rail: Sprite2D = _picture(_terrain, Props.railing(), Vector2(x, y - 27))
		rail.self_modulate = Color("#ac98b0")
	for at: Vector2 in [Vector2(28, 240), Vector2(428, 240), Vector2(667, 240), Vector2(799, 208)]:
		var inward: float = 1.0 if at.x < 400 else -1.0
		var corner: Vector2 = at - Vector2(9.0 if inward > 0 else 35.0, 96)
		_picture(_terrain, Props.lamp_post(), corner, inward < 0)
		_hang_lantern(at + Vector2(23 * inward, -78), 7)
	_solid(Rect2i(16, 240, 800, 16), &"stone_edge", Layers.WORLD)
	for row: int in 4:
		for column: int in 52:
			var tile: Sprite2D = _tile(_terrain, &"stone", Vector2(column * 16, 256 + row * 16), (column + row) % 4 == 0)
			var value: float = 0.68 - 0.16 * row
			tile.modulate = Color(value * 0.86, value * 0.96, value)
	_solid(Rect2i(0, 96, 16, 160), &"wall", Layers.WORLD)
	_solid(Rect2i(816, 96, 16, 160), &"wall", Layers.WORLD)
	# Extend the sides past the decorative caps so a wall jump cannot escape.
	_solid(Rect2i(0, -320, 16, 416), &"", Layers.WORLD)
	_solid(Rect2i(816, -320, 16, 416), &"", Layers.WORLD)
	_picture(_terrain, Props.coping(), Vector2(-4, 84))
	_picture(_terrain, Props.coping(), Vector2(812, 84))
	_solid(Rect2i(576, 224, 80, 16), &"stone_edge", Layers.WORLD)
	_solid(Rect2i(720, 208, 96, 16), &"stone_edge", Layers.WORLD)
	_solid(Rect2i(720, 224, 96, 16), &"stone", Layers.WORLD)
	for platform: Rect2i in PLATFORM_RECTS:
		_solid(platform, &"platform", Layers.ONEWAY, true)
		var left: Vector2 = Vector2(platform.position)
		var right: Vector2 = left + Vector2(platform.size.x, 0)
		_picture(_terrain, Props.bracket(), left)
		_picture(_terrain, Props.bracket(), right - Vector2(25, 0), true)
		_picture(_terrain, Props.tassel(), left + Vector2(6, 16))
		if platform.position.x != 80:
			_picture(_terrain, Props.tassel(), right + Vector2(-11, 16))
	for hanger: Vector2 in [Vector2(112, 184), Vector2(345, 168), Vector2(542, 168), Vector2(707, 152)]:
		_hang_lantern(hanger, 5)
	for patch: Vector2 in [Vector2(12, 240), Vector2(51, 240), Vector2(94, 240), Vector2(251, 240), Vector2(349, 240), Vector2(391, 240), Vector2(458, 240), Vector2(498, 240), Vector2(590, 224), Vector2(664, 240), Vector2(734, 208), Vector2(760, 208)]:
		_picture(_terrain, Props.bushes(), patch - Vector2(0, 19), int(patch.x) % 2 == 0)
	_tile(_terrain, &"paper_sign", Vector2(680, 215), true)
	_add_light(_terrain, Vector2(162, 200), Color("#c0cafe"), 0.58, 190)
	_add_light(_terrain, Vector2(535, 207), Color("#68cbbb"), 0.43, 165)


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


func _setup_shadows() -> void:
	_shadow_targets = [player, dummy, sentinel, wisp]
	for actor: Node2D in _shadow_targets:
		var shadow := Sprite2D.new()
		shadow.texture = Art.light_texture()
		shadow.self_modulate = Color("#0b0b1a")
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
