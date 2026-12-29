extends RefCounted
## Real PNGs, CanvasTextures and the live player. Nothing is written to res://.

const Room = preload("res://src/world/training_courtyard.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Manifest = preload("res://src/art/player_manifest.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Trail = preload("res://src/entities/player/pixel_trail.gd")
const NORMAL: Color = Color8(70, 149, 232)


static func run(room: Room, directory: String, check: Callable) -> bool:
	var path: String = directory.path_join("player-art")
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		return false
	var manifest: String = path.path_join(Manifest.FILE_NAME)
	Pixel.refresh_external_sprites(path)
	var player := room.player
	room.reset_training()
	var collider := player.get_child(0) as CollisionShape2D
	var feet: Vector2 = player.global_position
	var sprite: Sprite2D = player._sprite
	check.call(player.is_on_floor() and sprite.position == Vector2(1, -20), "M1 feet are on the courtyard floor before overrides")
	check.call(Pixel.player_clip(&"idle") == null and Pixel.frame_count(&"idle") == 6, "No manifest keeps the original animation")
	check.call(sprite.texture.get_size() == Vector2(48, 48) and sprite.scale == Vector2.ONE, "Missing manifest keeps 48px art")
	var cases: Array[Array] = [
		[Vector2i(48, 48), Vector2(23, 44), 1.0],
		[Vector2i(96, 80), Vector2(43, 73), 0.625],
		[Vector2i(128, 96), Vector2(64, 90), 0.5],
		[Vector2i(160, 120), Vector2(89, 111), 0.4],
		[Vector2i(107, 89), Vector2(50.5, 86.25), 0.52]
	]
	for sample: Array in cases:
		var size: Vector2i = sample[0]
		var foot: Vector2 = sample[1]
		var scale: float = sample[2]
		var spec: Dictionary = _spec(size, foot, scale)
		check.call(_png(path, "idle_0.png", size, Outfits.SOURCE_PALETTE[3]) and _png(path, "idle_1.png", size, Color.TOMATO), "Write both " + str(size) + " source frames")
		check.call(_png(path, "idle_0_n.png", size, NORMAL) and _write(manifest, JSON.stringify(spec)), "Write paired normal and manifest")
		check.call(Pixel.refresh_external_sprites(path) > 0, "New canvas activates live " + str(size))
		var clip := Pixel.player_clip(&"idle")
		if clip == null:
			return false
		check.call(Pixel.frame_count(&"idle") == 2 and clip.frame_size == size and clip.foot_anchor == foot, "Size and anchor parsed " + str(size))
		check.call(clip.index_at(0.124) == 0 and clip.index_at(0.125) == 1 and clip.index_at(0.25) == 0, "Loop honours 8 fps " + str(size))
		check.call(Pixel.player_frame(&"idle", 0).normal_texture.get_image().get_pixel(1, 1) == NORMAL, "Manifest uses supplied normal")
		var generated: Image = Pixel.player_frame(&"idle", 1).normal_texture.get_image()
		check.call(generated.get_data() == Pixel.normal_map(Pixel.player_source(&"idle", 1)).get_data(), "Missing normal uses height field " + str(size))
		for direction: float in [-1.0, 1.0]:
			player.facing = direction
			player._update_visuals()
			var bottom: Vector2 = sprite.position + (foot - Vector2(size) / 2.0) * sprite.scale * Vector2(direction, 1.0)
			check.call(sprite.flip_h == (direction < 0.0) and sprite.texture.get_size() == Vector2(size) and sprite.scale.is_equal_approx(Vector2.ONE * scale), "Facing and world scale " + str(size))
			check.call(bottom.is_zero_approx() and player.global_position == feet, "Exact foot contact on both facings " + str(size))
		check.call(collider.position == Vector2(0, -14) and (collider.shape as RectangleShape2D).size == Vector2(14, 28), "Collider stays at 14x28 " + str(size))
		check.call(Pixel.refresh_external_sprites(path) == 0 and clip == Pixel.player_clip(&"idle"), "Unchanged clip remains cached")
		check.call(Pixel.player_clip(&"run") == null and Pixel.player_frame(&"run", 0).get_size() == Vector2(48, 48), "Only complete actions replace procedural art")

	var spec: Dictionary = _spec(Vector2i(107, 89), Vector2(50.5, 86.25), 0.52)
	spec.palette_encoded = false
	spec.actions.idle.loop = false
	spec.actions.idle.weapon_anchors = [[60.5, 46.25], [100.5, 66.25]]
	spec.actions.run = {"frames": 2, "fps": 7, "loop": true, "pattern": "run_{i}.png"}
	spec.actions.dash = spec.actions.idle.duplicate(true)
	check.call(_png(path, "run_0.png", Vector2i(107, 89), Color.RED) and _write(manifest, JSON.stringify(spec)), "Partial run export")
	Pixel.refresh_external_sprites(path)
	check.call(Pixel.player_clip(&"run") == null and Pixel.player_clip(&"idle") != null, "A missing second PNG falls back for the entire run only")
	var raw := Pixel.player_clip(&"idle")
	if raw == null:
		return false
	check.call(not raw.loop and raw.index_at(14.0) == 1 and Pixel.player_frame(&"idle", 9) == raw.textures[1], "A non-looping clip holds the last frame")
	check.call(Pixel.weapon_position(&"idle", 1).is_equal_approx(Vector2(26, -10.4)), "Optional weapon markers follow the same anchor transform")
	player._visual_since = player._clock
	player._flash_left = 0.16
	player._update_visuals()
	check.call(sprite.texture == raw.textures[0] and sprite.material == player._raw_material, "Raw sprites bypass semantic remapping")
	check.call(player._raw_material.shader == player.HitFlash and player._raw_material.get_shader_parameter(&"hit_flash") > 0.0, "Raw sprite retains hit flash")
	player.set_outfit(Outfits.TRIAL_ID)
	player._visual_since -= 0.20
	player._update_visuals()
	check.call(sprite.texture == raw.textures[1] and sprite.material == player._raw_material, "Live controller uses manifest fps after changing outfit")
	player.velocity.x = 50.0
	player._update_visuals()
	check.call(sprite.material == player._pal_material and sprite.texture.get_width() == 48 and sprite.position == Vector2(1, -20) and sprite.scale == Vector2.ONE, "Procedural run restores palette and layout after a raw external idle")
	player._emit_afterimage()
	var shadow: Trail
	for node: Node in room.get_tree().get_nodes_in_group(&"training_transients"):
		var trail := node as Trail
		if trail != null and trail.fades_as_silhouette:
			shadow = trail
	var offset: Vector2 = (Vector2(raw.frame_size) * 0.5 - raw.foot_anchor) * raw.world_scale
	check.call(shadow != null and shadow.scale == Vector2.ONE * raw.world_scale and shadow.end_scale == shadow.scale and shadow.global_position.is_equal_approx(feet + offset), "Dash echoes use their own scale and anchor even when the previous action is procedural")
	player.velocity.x = 0.0
	player._update_visuals()
	check.call(_png(path, "run_1.png", Vector2i(107, 89), Color.BLUE), "Finish export without editing the JSON")
	check.call(Pixel.refresh_external_sprites(path) > 0 and Pixel.frame_count(&"run") == 2, "Completing a missing PNG hot-reloads the action")
	spec.palette_encoded = true
	check.call(_write(manifest, JSON.stringify(spec)) and Pixel.refresh_external_sprites(path) > 0, "Same-second JSON edits are detected")
	player._update_visuals()
	check.call(Pixel.player_frame(&"idle", 0) == raw.textures[0], "Metadata-only edits reuse decoded textures and normals")
	check.call(sprite.material == player._pal_material and player._pal_material.get_shader_parameter(&"slot_3").is_equal_approx(Outfits.SNOW_COLORS[3]), "Encoded sprites resume current outfit")
	check.call(_png(path, "idle_1.png", Vector2i(107, 89), Color.YELLOW) and Pixel.refresh_external_sprites(path) > 0, "Repaint just one manifest frame without editing the JSON")
	check.call(Pixel.player_frame(&"idle", 0) == raw.textures[0] and Pixel.player_source(&"idle", 1).get_pixel(1, 1) == Color.YELLOW, "A single PNG changes without rebuilding its siblings")
	check.call(_png(path, "idle_0_n.png", Vector2i(16, 16), NORMAL), "Bad normal dimensions fixture")
	check.call(Pixel.refresh_external_sprites(path) > 0, "Changes to just the normal are detected")
	check.call(Pixel.player_frame(&"idle", 0).normal_texture.get_image().get_data() == Pixel.normal_map(Pixel.player_source(&"idle", 0)).get_data(), "Wrong-size normal is regenerated")
	spec.actions.idle.frames = 0
	spec.actions.run.pattern = "../outside_{i}.png"
	_write(manifest, JSON.stringify(spec))
	Pixel.refresh_external_sprites(path)
	check.call(Pixel.player_clip(&"idle") == null and Pixel.player_clip(&"run") == null and Pixel.player_clip(&"dash") != null, "Invalid action and relative traversal cannot displace a valid sibling")
	spec.frame_size = [108, 89]
	_write(manifest, JSON.stringify(spec))
	Pixel.refresh_external_sprites(path)
	check.call(Pixel.player_clip(&"dash") == null, "Incorrect diffuse size rejects the action")
	# The built-in thrust has seven frames. An external eleventh frame must
	# never index pose arrays that only belong to the 48 px procedural artist.
	var long_clip: Dictionary = _spec(Vector2i(96, 80), Vector2(47, 72), 0.6)
	long_clip.actions = {"attack_1": {"frames": 11, "fps": 30, "loop": false, "pattern": "strike_{i}.png"}}
	for i: int in 11:
		if not _png(path, "strike_%d.png" % i, Vector2i(96, 80), Color8(i * 20, 100, 80)):
			return false
	_write(manifest, JSON.stringify(long_clip))
	Pixel.refresh_external_sprites(path)
	check.call(Pixel.frame_count(&"attack_1") == 11 and Pixel.player_source(&"attack_1", 10).get_pixel(1, 1).r8 == 200, "External action can exceed the M1 frame table")
	check.call(Pixel.weapon_position(&"attack_1", 10).is_finite() and Pixel.procedural_frame(&"attack_1", 6).get_width() == 48, "Long clip safely maps a missing weapon marker to the built-in end pose")
	var invalid: Array[String] = ["", "{bad json", "[]", "null", "{}", "{\"schema_version\": 999}"]
	for key: String in ["schema_version", "world_scale", "frame_size", "foot_anchor", "palette_encoded", "actions"]:
		var broken: Dictionary = _spec(Vector2i(107, 89), Vector2(50, 86), 0.52)
		broken[key] = {"schema_version": 2, "world_scale": 0, "frame_size": [2.5, 80], "foot_anchor": [-1, 90], "palette_encoded": 1, "actions": "idle"}[key]
		invalid.append(JSON.stringify(broken))
	for json: String in invalid:
		_write(manifest, json)
		Pixel.refresh_external_sprites(path)
		player._update_visuals()
		check.call(Pixel.player_clip(&"idle") == null and sprite.texture.get_size() == Vector2(48, 48) and sprite.material == player._pal_material, "Invalid manifest safely restores 48px art: " + json.left(30))
	_write(manifest, JSON.stringify(_spec(Vector2i(107, 89), Vector2(50, 86), 0.52)))
	Pixel.refresh_external_sprites(path)
	check.call(Pixel.player_clip(&"idle") != null, "A corrected manifest is picked up immediately")
	DirAccess.remove_absolute(manifest)
	check.call(Pixel.refresh_external_sprites(path) > 0 and Pixel.player_clip(&"idle") == null and Pixel.frame_count(&"idle") == 6, "Deleting the manifest restores the M1 sequence")
	var fixture := DirAccess.open(path)
	for file: String in fixture.get_files():
		fixture.remove(file)
	DirAccess.remove_absolute(path)
	Pixel.refresh_external_sprites(directory)
	player.set_outfit(Outfits.DEFAULT_ID)
	room.reset_training()
	return true


static func _spec(size: Vector2i, foot: Vector2, scale: float) -> Dictionary:
	return {
		"schema_version": 1, "frame_size": [size.x, size.y], "foot_anchor": [foot.x, foot.y],
		"world_scale": scale, "palette_encoded": true,
		"actions": {"idle": {"frames": 2, "fps": 8, "loop": true, "pattern": "idle_{i}.png"}}
	}


static func _png(path: String, name: String, size: Vector2i, color: Color) -> bool:
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(Vector2i.ONE, size - Vector2i(2, 2)), color)
	return image.save_png(path.path_join(name)) == OK


static func _write(path: String, value: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(value)
	file.close()
	return true
