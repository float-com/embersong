extends RefCounted
## Validate the authored release as well as the optional layered clip protocol.

const Room = preload("res://src/world/training_courtyard.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Manifest = preload("res://src/art/player_manifest.gd")
const Fixtures = preload("res://tests/manifest_checks.gd")
const Trail = preload("res://src/entities/player/pixel_trail.gd")
const SIZE := Vector2i(128, 96)
const FOOT := Vector2(64, 88)
const ROOT := "res://assets/sprites/hutao/"


static func run(room: Room, folder: String, check: Callable) -> bool:
	room.set_process(false)
	room.reset_training()
	var hot: bool = _hot_reload(folder, check)
	Pixel.refresh_external_sprites()
	if not _release(check):
		return false
	await _gameplay(room, check)
	return hot


static func _release(check: Callable) -> bool:
	var tones: Dictionary[Vector2i, bool] = {}
	var total := Vector3i.ZERO
	for action: StringName in Pixel.FRAME_COUNTS:
		var clip: Manifest.Clip = Pixel.player_clip(action)
		var count: int = Pixel.FRAME_COUNTS[action]
		var umbrella: bool = action in [&"glide", &"parry"]
		if clip == null or clip.textures.size() != count or clip.weapon_layers.size() != 1 + int(umbrella):
			printerr("Missing layered clip or frame count mismatch in ", action)
			return false
		check.call(clip.frame_size == SIZE and clip.foot_anchor == FOOT and clip.palette_encoded
			and is_equal_approx(clip.world_scale, 0.60), "%s uses the agreed 128 × 96 foot transform" % action)
		var anchors: bool = clip.parasol_anchors.size() == (count if umbrella else 0)
		for points: PackedVector2Array in [clip.weapon_anchors, clip.grip_anchors, clip.wrist_anchors,
				clip.offhand_anchors, clip.offhand_wrist_anchors]:
			anchors = anchors and points.size() == count
			for point: Vector2 in points:
				anchors = anchors and Rect2(Vector2.ZERO, Vector2(SIZE)).has_point(point)
		check.call(anchors, "%s has a tip and both projected hand/wrist pairs on every pose" % action)
		if not anchors:
			return false
		var grounded: bool = true
		var aligned: bool = true
		var conforms: bool = true
		for i: int in count:
			var name: String = "%s_%d" % [action, i]
			var body: CanvasTexture = clip.textures[i]
			grounded = grounded and body.diffuse_texture.get_image().get_used_rect().end.y == 88
			conforms = conforms and _pair(body, "player_" + name, tones)
			total.x += 1
			for layer: Manifest.WeaponLayer in clip.weapon_layers:
				var pair: CanvasTexture = layer.textures[i]
				conforms = conforms and _pair(pair, "weapon_%s_%s" % [layer.id, name], tones)
				if layer.id == &"homa":
					total.y += 1
					aligned = aligned and _touches(pair, clip.weapon_anchors[i])
				elif layer.id == &"parasol" and umbrella:
					total.z += 1
					aligned = aligned and _touches(pair, clip.parasol_anchors[i])
				else:
					return false
			for facing: float in [1.0, -1.0]:
				var tip: Vector2 = (clip.weapon_anchors[i] - FOOT) * 0.60 * Vector2(facing, 1)
				aligned = aligned and tip.is_equal_approx(Pixel.weapon_position(action, i) * Vector2(facing, 1))
		check.call(grounded, "%s has no vertical foot drift" % action)
		check.call(aligned, "%s projected tips touch visible equipment and mirror about the foot" % action)
		check.call(conforms, "%s all pairs have binary alpha, clean edges, colour IDs and authored normals" % action)
	check.call(total == Vector3i(88, 88, 10), "88 bodies, 88 spears and 10 open parasols")
	check.call(tones.size() == 24, "Every one of the eight channels has all three toon levels")
	var plunge := Pixel.player_clip(&"dive_slam")
	for index: int in [3, 4]:
		check.call(absf(plunge.weapon_anchors[index].y - FOOT.y) <= 0.1, "Ground strike key %d contacts the sole plane" % index)
	print("Layered frames (body, Homa, parasol): ", total, ", semantic colours: ", tones.size(), "/24")
	return true


static func _touches(pair: CanvasTexture, point: Vector2) -> bool:
	var image := pair.diffuse_texture.get_image()
	var centre := Vector2i(point.floor())
	for y: int in range(maxi(centre.y - 1, 0), mini(centre.y + 2, SIZE.y)):
		for x: int in range(maxi(centre.x - 1, 0), mini(centre.x + 2, SIZE.x)):
			if image.get_pixel(x, y).a8 == 255 and point.distance_to(Vector2(x + 0.5, y + 0.5)) <= 1.0:
				return true
	return false


static func _pair(pair: CanvasTexture, name: String, tones: Dictionary[Vector2i, bool]) -> bool:
	if pair.resource_name != name or pair.normal_texture == null:
		return false
	var source: Image = Pixel.load_image(ROOT + name + "_n.png")
	var normal := pair.normal_texture.get_image()
	var image := pair.diffuse_texture.get_image()
	if source == null or source.get_size() != SIZE or image.get_size() != SIZE or source.get_data() != normal.get_data():
		return false
	var bounds := image.get_used_rect()
	if not Rect2i(Vector2i.ONE, SIZE - Vector2i(2, 2)).encloses(bounds):
		return false
	var ink: int = 0
	var oblique: int = 0
	var pixels: PackedByteArray = image.get_data()
	var vectors: PackedByteArray = normal.get_data()
	for i: int in range(0, pixels.size(), 4):
		var alpha: int = pixels[i + 3]
		if alpha != vectors[i + 3] or (alpha != 0 and alpha != 255):
			return false
		if alpha == 0:
			continue
		if absi(vectors[i] - 128) + absi(vectors[i + 1] - 128) > 32:
			oblique += 1
		var red: int = pixels[i]
		var green: int = pixels[i + 1]
		var blue: int = pixels[i + 2]
		if blue == 253:
			if red < 24 or red > 234 or (red - 24) % 30 != 0 or green not in [97, 159, 222]:
				return false
			tones[Vector2i(red, green)] = true
		elif red == 26 and green == 16 and blue == 25:
			ink += 1
	return ink > 0 and oblique > 30


static func _hot_reload(folder: String, check: Callable) -> bool:
	# Deliberately asymmetric and an unusual size. Optional gear must not
	# introduce a new canvas-size restriction into the M1.5 manifest loader.
	var spec: Dictionary = Fixtures._spec(Vector2i(117, 91), Vector2(53, 82), 0.7)
	var item: Dictionary = spec.actions.idle
	item.weapon_layers = {"blade": "blade_{i}.png"}
	item.grip_anchors = [[34, 41], [37, 40]]
	var path := folder.path_join(Manifest.FILE_NAME)
	if not Fixtures._write(path, JSON.stringify(spec)):
		return false
	for i: int in 2:
		if not Fixtures._png(folder, "idle_%d.png" % i, Vector2i(117, 91), Color.TEAL):
			return false
	if not Fixtures._png(folder, "blade_0.png", Vector2i(117, 91), Color.RED):
		return false
	Pixel.refresh_external_sprites(folder)
	check.call(Pixel.player_clip(&"idle") == null, "Partial weapon rejects the whole authored action")
	Fixtures._png(folder, "blade_1.png", Vector2i(117, 91), Color.BLUE)
	Pixel.refresh_external_sprites(folder)
	var clip := Pixel.player_clip(&"idle")
	if clip == null or clip.weapon_layers.size() != 1:
		return false
	var body: CanvasTexture = clip.textures[1]
	var blade: CanvasTexture = clip.weapon_layers[0].textures[1]
	check.call(blade.normal_texture != null and clip.weapon_layers[0].id == &"blade", "Missing normal gets an automatic relief texture")
	var probe := Sprite2D.new()
	var pool: Array[Sprite2D] = []
	Pixel.apply_player_frame(probe, &"idle", 3, -1.0)
	Pixel.apply_weapon_layers(probe, clip, 3, pool)
	check.call(probe.texture == body and pool[0].texture == blade and pool[0].flip_h
		and pool[0].use_parent_material and pool[0].transform == Transform2D.IDENTITY, "Mirrored equipment shares body loop, centre, scale and material")
	Fixtures._png(folder, "blade_1_n.png", Vector2i(117, 91), Color.GREEN)
	Pixel.refresh_external_sprites(folder)
	clip = Pixel.player_clip(&"idle")
	if clip == null:
		probe.free()
		return false
	var refreshed: CanvasTexture = clip.weapon_layers[0].textures[1]
	check.call(body == clip.textures[1] and blade != refreshed and refreshed.normal_texture.get_image().get_pixel(6, 6) == Color.GREEN,
		"Adding a weapon normal replaces just that pair")
	DirAccess.remove_absolute(folder.path_join("blade_1.png"))
	Pixel.refresh_external_sprites(folder)
	Pixel.apply_player_frame(probe, &"idle", 3, 1.0)
	Pixel.apply_weapon_layers(probe, Pixel.player_clip(&"idle"), 3, pool)
	check.call(probe.texture.get_width() == 48 and not pool[0].visible and pool[0].texture == null, "Fallback clears a retained weapon sprite")
	probe.free()
	for invalid: Variant in ["blade.png", {"blade": "../blade_{i}.png"}, {"": "idle_{i}.png"}, {"blade": 4}]:
		item.weapon_layers = invalid
		Fixtures._write(path, JSON.stringify(spec))
		Pixel.refresh_external_sprites(folder)
		check.call(Pixel.player_clip(&"idle") == null, "Invalid weapon layer falls back safely: " + str(invalid))
	item.erase("weapon_layers")
	item.grip_anchors = [[6, 8]]
	Fixtures._write(path, JSON.stringify(spec))
	Pixel.refresh_external_sprites(folder)
	check.call(Pixel.player_clip(&"idle") == null, "Reject truncated grip coordinates")
	DirAccess.remove_absolute(path)
	Pixel.refresh_external_sprites(folder)
	return true


static func _gameplay(room: Room, check: Callable) -> void:
	var player := room.player
	var tree := room.get_tree()
	const Effects = preload("res://tests/effect_checks.gd")
	for facing: float in [-1.0, 1.0]:
		room.reset_training()
		await Effects._ticks(tree, 3)
		player.facing = facing
		check.call(player.begin_parry(), "Start layered paper guard")
		await Effects._ticks(tree, 8)
		var sprites: Array[Sprite2D] = player._weapon_sprites
		check.call(sprites.size() == 2 and sprites[0].visible and sprites[1].visible
			and sprites[1].flip_h == (facing < 0) and sprites[0].flip_h == sprites[1].flip_h
			and sprites[1].texture == Pixel.player_clip(&"parry").weapon_layers[1].textures[player._visual_frame],
			"Paper and Homa share the guard key and facing %d" % facing)
		for stage: int in range(1, 4):
			room.reset_training()
			await Effects._ticks(tree, 3)
			player.facing = facing
			if facing < 0:
				player.set_health_fraction(0.45)
			player._queued_stage = stage
			check.call(player.begin_primary_attack(), "Strike %d starts facing %d" % [stage, facing])
			for tick: int in 12:
				await tree.physics_frame
				if is_instance_valid(player._strike):
					break
			var action := StringName("attack_%d" % stage)
			var clip := Pixel.player_clip(action)
			var tip: Vector2 = player.global_position + clip.offset_at(clip.weapon_anchors, 3, facing)
			check.call(is_instance_valid(player._strike) and player._visual_frame == 3 and player._strike._anchored
				and player._strike.global_position.is_equal_approx(tip) and player._glint.global_position.is_equal_approx(tip),
				"Strike %d starts at projected tip in first active tick facing %d" % [stage, facing])
			check.call(sprites[0].texture == clip.weapon_layers[0].textures[3] and not sprites[1].visible
				and player._sprite.texture == clip.textures[3], "Active body and spear share key 3, guard hidden")
		room.reset_training()
		player.position = Vector2(210, 118)
		await Effects._ticks(tree, 3)
		player.facing = facing
		check.call(player.begin_primary_attack(true), "Layered plunge begins")
		await Effects._ticks(tree, 7)
		check.call(player._visual_frame == 2 and is_instance_valid(player._meteor)
			and player._meteor.global_position.is_equal_approx(player._glint.global_position), "Air column follows the descending point")
		for tick: int in 30:
			if player.is_on_floor():
				break
			await tree.physics_frame
		check.call(player._visual_frame == 3 and is_instance_valid(player._strike)
			and player._strike.global_position.is_equal_approx(player._glint.global_position), "Landing key emits at the grounded spear")
	room.reset_training()
	await Effects._ticks(tree, 3)
	player.facing = -1.0
	check.call(player.begin_dash(), "Layered dash starts")
	await Effects._ticks(tree, 1)
	var found: bool = false
	for node: Node in tree.get_nodes_in_group(&"training_transients"):
		var trail := node as Trail
		if trail == null or not trail.fades_as_silhouette or trail.get_child_count() != 1:
			continue
		var shadow := trail.get_child(0) as Sprite2D
		found = trail.flip_h and shadow.flip_h and shadow.use_parent_material and trail.texture == player._sprite.texture and shadow.texture == player._weapon_sprites[0].texture
	check.call(found, "Leftward afterimage includes the same spear and dye as the active key")
	room.reset_training()
