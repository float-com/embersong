extends RefCounted
## Validate native art in the dummy renderer, then exercise its lifetime in
## the real courtyard. No timers or hitboxes are replaced by test doubles.

const Room = preload("res://src/world/training_courtyard.gd")
const Frames = preload("res://src/core/frame_data.gd")
const C = preload("res://src/core/combat_constants.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const FX = preload("res://src/art/combat_effect.gd")
const Fire = preload("res://src/art/flame_strike_art.gd")
const Spirit = preload("res://src/art/ultimate_ghost_art.gd")


static func run(room: Room, check: Callable) -> bool:
	var tree: SceneTree = room.get_tree()
	room.sentinel.set_physics_process(false)
	room.wisp.set_physics_process(false)
	_check_strikes(room, check)
	_check_ghost(check)
	room.reset_training()
	await _ticks(tree, 3)
	var player := room.player
	check.call(player.begin_primary_attack(), "Start a live spear thrust")
	await _ticks(tree, 4)
	check.call(player._strike == null and room.dummy.combo_hits == 0, "No impact art or damage before startup frame five")
	await _ticks(tree, 1)
	check.call(is_instance_valid(player._strike) and player._strike._style == &"thrust" and room.dummy.combo_hits == 1, "Native impact and real damage start together")
	HitstopManager.impact(&"heavy", Vector2.RIGHT, player.combat_center())
	var held: float = player._strike._age
	player._strike._process(0.016)
	check.call(player._strike._age == held, "Hitstop holds the spear's active pose")
	for interrupted: bool in [true, false]:
		room.reset_training()
		player.position = Vector2(210, 118)
		await _ticks(tree, 3)
		check.call(player.begin_primary_attack(true), "Begin airborne drop command")
		await _ticks(tree, 7)
		check.call(player._dive_travel and is_instance_valid(player._meteor) and player._meteor.global_position.is_equal_approx(player.global_position), "Meteor follows falling body")
		check.call(room.dummy.combo_hits == 0 and player._strike == null, "Fire column has no early landing hit")
		if interrupted:
			player.receive_enemy_attack(3.0, room.dummy, room.dummy.combat_center())
			check.call(player._meteor == null and not player._dive_travel, "Hurt cancels the column")
			continue
		for tick: int in 28:
			if player.is_on_floor():
				break
			await tree.physics_frame
		check.call(player.is_on_floor() and player._meteor == null and is_instance_valid(player._strike) and player._strike._style == &"dive", "Landing exchanges the trail for a ground fissure")
		check.call(room.dummy.combo_hits == 1 and room.hud._wave_age < 0.46, "Fissure hits once with the landing shockwave")

	room.reset_training()
	player.position.x = 273.0
	player.facing = -1.0
	await _ticks(tree, 3)
	player.set_health_fraction(0.45)
	player.fill_ultimate()
	check.call(player.begin_ultimate(), "Cast Q to the left")
	var ghost := player._ghost
	var start: Vector2 = ghost.global_position
	check.call(ghost._sprite.texture.get_size() == Vector2(112, 84) and ghost._sprite.global_scale == Vector2.ONE and ghost._sprite.flip_h, "Q starts on the native pixel grid facing left")
	check.call(ghost._wake != null and ghost._wake.get_parent() == ghost and ghost._wake.scale.x < 0.0, "Fire trail follows the spirit and mirrors its direction")
	await _ticks(tree, 16)
	check.call(ghost.global_position.x < start.x - 22 and ghost._light.energy > 2.0 and ghost._sprite.global_scale == Vector2.ONE, "Q moves its light without scaling the texture")
	check.call(is_equal_approx(player.state.hp, 61.0) and is_equal_approx(room.dummy.last_damage, 81.2), "Q art preserves low-HP damage and recovery")
	await _ticks(tree, 24)
	check.call(ghost._sprite.texture.get_size() == Vector2(24, 24) and ghost._wake == null and ghost._light.energy < 0.4, "End of Q restores companion and light")
	room.reset_training()
	player.fill_ultimate()
	player.begin_ultimate()
	room.reset_training()
	await _ticks(tree, 2)
	check.call(ghost._sprite.texture.get_size() == Vector2(24, 24) and ghost._sprite.modulate.a == 1.0 and ghost._wake == null, "Reset during Q restores the visible companion")
	check.call(tree.get_nodes_in_group(&"training_transients").is_empty(), "Reset removes all lights and transient effects")
	return true


static func _ticks(tree: SceneTree, count: int) -> void:
	for tick: int in count:
		await tree.physics_frame


static func _check_strikes(room: Room, check: Callable) -> void:
	var styles: Array[StringName] = [&"thrust", &"sweep", &"finisher", &"meteor", &"dive"]
	for i: int in styles.size():
		var attack := Frames.get_attack(i + 1) if i < 3 else Frames.get_dive()
		var style: StringName = styles[i]
		var base := FX.new()
		var skill := FX.new()
		base.play(room, Vector2.ZERO, style, 1.0, Color.RED, attack.reach)
		skill.play(room, Vector2.ZERO, style, -1.0, Color.RED, attack.reach * C.SKILL_REACH_MULTIPLIER, true)
		var initial: Image = base._painted_frame(0.25).get_image()
		var stronger: Image = skill._painted_frame(0.25).get_image()
		var a: Vector2i = initial.get_used_rect().size
		var b: Vector2i = stronger.get_used_rect().size
		check.call(a.x > 48 or a.y > 48, "Flame extends past the player frame: " + style)
		check.call(b.x > a.x and b.y > a.y, "E expands both dimensions: " + style)
		check.call(skill._light.energy > base._light.energy * 1.5 and skill._plums > base._plums, "E adds dynamic light and plum fragments: " + style)
		check.call(skill.scale == Vector2(-1, 1) and skill._painted_frame(0.25) == skill._painted_frame(0.25), "Mirrored art retains unit scale and cached texture: " + style)
		check.call(initial.get_data() != base._painted_frame(0.58).get_image().get_data(), "Distinct key poses: " + style)
		if style == &"finisher":
			var low := FX.new()
			low.play(room, Vector2.ZERO, style, 1.0, Color.RED, attack.reach, false, true)
			check.call(low._gilded and not base._gilded and _gold_pixels(low._painted_frame(0.25).get_image()) > _gold_pixels(initial), "Half-HP finisher adds a real gold rim")
		if style == &"dive":
			var origin: Vector2i = -Fire.BOUNDS[style].position
			var rect: Rect2i = initial.get_used_rect()
			check.call(rect.position.x < origin.x - 48 and rect.end.x > origin.x + 48 and rect.end.y > origin.y, "Flame breaks the ground on both sides of the feet")


static func _gold_pixels(image: Image) -> int:
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			count += int(pixel == Fire.WHITE or pixel == Fire.GOLD or pixel == Fire.LIGHT)
	return count


static func _check_ghost(check: Callable) -> void:
	var seen: Dictionary[int, bool] = {}
	for frame: int in Spirit.FRAMES:
		var texture: CanvasTexture = Pixel.ultimate_ghost_frame(frame)
		var art: Image = texture.diffuse_texture.get_image()
		var normal: Image = texture.normal_texture.get_image()
		seen[hash(art.get_data())] = true
		check.call(art.get_size() == Vector2i(112, 84) and normal.get_size() == art.get_size(), "Full-size spirit normal pair %d" % frame)
		var colors: Dictionary[Color, bool] = {}
		for y: int in art.get_height():
			for x: int in art.get_width():
				colors[art.get_pixel(x, y)] = true
		check.call(colors.has(Spirit.BOW) and colors.has(Spirit.CYAN) and colors.has(Spirit.AMBER) and colors.has(Spirit.INK), "Native ribbon, flames and expression %d" % frame)
	check.call(seen.size() == Spirit.FRAMES and Pixel.ultimate_ghost_frame(0) != Pixel.ghost_frame(0), "All Q frames differ and are independent of the companion")
