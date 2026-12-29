extends RefCounted
## Render the same children and shared shader material as the playable actor.
## Sample both complete costumes, then re-render the same nodes during a flash.

const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Manifest = preload("res://src/art/player_manifest.gd")
const CELL := Vector2i(128, 96)
const COLS := 8


static func capture(root: Window, path: String, actions: Array[StringName]) -> Image:
	var stage := SubViewport.new()
	stage.world_2d = World2D.new()
	stage.size = CELL * Vector2i(COLS * 2, actions.size())
	stage.transparent_bg = true
	stage.use_hdr_2d = true
	root.add_child(stage)
	var shaders: Array[ShaderMaterial] = [
		Pixel.palette_material(Outfits.DIRECTOR_COLORS),
		Pixel.palette_material(Outfits.SNOW_COLORS)
	]
	for row: int in actions.size():
		var clip := Pixel.player_clip(actions[row])
		if clip == null or clip.frame_size != CELL or clip.weapon_layers.is_empty():
			printerr("Missing authored clip ", actions[row])
			stage.queue_free()
			return null
		for outfit: int in 2:
			for frame: int in clip.textures.size():
				var sprite := Sprite2D.new()
				sprite.position = Vector2(CELL * Vector2i(frame + outfit * COLS, row)) + Vector2(CELL) * 0.5
				sprite.texture = clip.textures[frame]
				sprite.material = shaders[outfit]
				stage.add_child(sprite)
				var gear: Array[Sprite2D] = []
				Pixel.apply_weapon_layers(sprite, clip, frame, gear)
	var atlas: Image = await _read(stage)
	for shader: ShaderMaterial in shaders:
		shader.set_shader_parameter(&"flash_color", Color.WHITE)
		shader.set_shader_parameter(&"hit_flash", 0.68)
	var flash: Image = await _read(stage)
	stage.queue_free()
	if not _verify(atlas, flash, actions) or atlas.save_png(path.path_join("courtyard-frames.png")) != OK:
		return null
	return atlas


static func _read(stage: SubViewport) -> Image:
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := stage.get_texture().get_image()
	image.linear_to_srgb()
	image.convert(Image.FORMAT_RGBA8)
	return image


static func _merged(clip: Manifest.Clip, frame: int) -> Image:
	var result: Image = clip.textures[frame].diffuse_texture.get_image()
	for layer: Manifest.WeaponLayer in clip.weapon_layers:
		var plane: Image = layer.textures[frame].diffuse_texture.get_image()
		result.blend_rect(plane, Rect2i(Vector2i.ZERO, CELL), Vector2i.ZERO)
	return result


static func _verify(atlas: Image, flash: Image, actions: Array[StringName]) -> bool:
	var pairs: int = 0
	var encoded: int = 0
	var fixed: int = 0
	var slots: Dictionary[int, bool] = {}
	for row: int in actions.size():
		var clip := Pixel.player_clip(actions[row])
		for frame: int in clip.textures.size():
			var source := _merged(clip, frame)
			var dyed: int = 0
			for y: int in CELL.y:
				for x: int in CELL.x:
					var pixel := source.get_pixel(x, y)
					var a := Vector2i(frame * CELL.x + x, row * CELL.y + y)
					var b := a + Vector2i(COLS * CELL.x, 0)
					var left := atlas.get_pixelv(a)
					var right := atlas.get_pixelv(b)
					if pixel.a8 != left.a8 or pixel.a8 != right.a8:
						printerr("Layer silhouette changed: ", actions[row], " ", frame, " ", Vector2i(x, y))
						return false
					if pixel.a8 == 0:
						continue
					if not _white(flash.get_pixelv(a)) or not _white(flash.get_pixelv(b)):
						printerr("Layer flash failed: ", actions[row], " ", frame, " ", Vector2i(x, y))
						return false
					if pixel.b8 == 253:
						var slot: int = (pixel.r8 - 24) / 30
						if slot < 0 or slot >= 8 or _same(left, right):
							printerr("Missing dye: ", actions[row], " ", frame, " ", pixel)
							return false
						if pixel.g8 == 159:
							if not _same(left, Outfits.DIRECTOR_COLORS[slot]) or not _same(right, Outfits.SNOW_COLORS[slot]):
								printerr("Layer colour mismatch: ", pixel, " ", left, " ", right)
								return false
							slots[slot] = true
						dyed += 1
					else:
						if not _same(pixel, left) or not _same(pixel, right):
							printerr("Fixed colour mismatch: ", pixel, " ", left, " ", right)
							return false
						fixed += 1
			if dyed == 0:
				return false
			encoded += dyed
			pairs += 1
	print("128x96 layered GPU: ", pairs, "/88 pose pairs and flashes, ", slots.size(), "/8 palette midtones, ", encoded, " dyed, ", fixed, " fixed texels")
	return pairs == 88 and slots.size() == 8


static func _white(c: Color) -> bool:
	return c.a8 == 255 and mini(c.r8, mini(c.g8, c.b8)) >= 218


static func _same(a: Color, b: Color) -> bool:
	return absi(a.r8 - b.r8) <= 3 and absi(a.g8 - b.g8) <= 3 and absi(a.b8 - b.b8) <= 3
