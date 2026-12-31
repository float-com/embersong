extends RefCounted
## Pixel canvases are drawn at their native size. A CanvasTexture keeps diffuse
## and height-derived normals attached when a sprite frame changes.

const PALETTE_SHADER: Shader = preload("res://assets/shaders/palette_swap.gdshader")
const PlayerManifest = preload("res://src/art/player_manifest.gd")
const UltimateGhost = preload("res://src/art/ultimate_ghost_art.gd")
const SPRITE_DIRECTORY: String = "res://assets/sprites/"
# Only the built-in pixel artist and M1 loose PNG overrides use these dimensions.
const PLAYER_DRAW_SIZE: Vector2i = Vector2i(48, 48)
const PLAYER_FOOT: Vector2i = Vector2i(23, 44)
const FRAME_COUNTS: Dictionary[StringName, int] = {
	&"idle": 6, &"run": 8, &"jump": 4, &"fall": 4, &"wall_slide": 4, &"glide": 4,
	&"dash": 5, &"attack_1": 7, &"attack_2": 8, &"attack_3": 8,
	&"dive_slam": 6, &"parry": 6, &"skill_e": 6, &"ult_q": 8, &"hurt": 4,
}

const INK: Color = Color("#151827")
const WARM_INK: Color = Color("#2c2035")
const STEEL_EDGE: Color = Color("#a0b9b0")
const SKIN_LIGHT: Color = Color("#ffdbac")
const EMBER_CORE: Color = Color("#fff2b7")
const GHOST_EDGE: Color = Color("#405b72")
const GHOST_MID: Color = Color("#a2bdce")
const GHOST_BRIGHT: Color = Color("#f1eee7")
const GHOST_LIGHT: Color = Color("#fff4d9")

const HAT: int = 0
const EMBLEM: int = 1
const HAIR: int = 2
const COAT: int = 3
const TRIM: int = 4
const LINING: int = 5
const HEAT: int = 6
const ECHO: int = 7
const SHADE: int = 97
const BASE: int = 159
const LIGHT: int = 222

# A one-character cell is one actual 48px-canvas pixel. Dot = transparent.
# Hat, talisman, hair, brocade, gem, lining and sparks are palette markers.
# Each pupil has a white center, vermilion edge and four brighter petals.
const FACE: Array[String] = [
	".............k.............m",
	"............gYg...........mM",
	"......xxxxkgYYGgkxxxx..M..m.",
	"....x^^AAakYYkYGkAaaaxxmmM*m",
	"...x^AAAAakYkGxGkaaam*MmmM..",
	"...xAAAaaakYGxxGkaaM*Y*Mk...",
	"....xAAaaakYGkxGkaaM*GMm*Mm.",
	"....xkxxxxkGGxGGkxxxmMmMY*m.",
	"..xAA^^AAAAaaaAaaaaaaammmx..",
	".xaaaaaaaxxxkkxxxxxxxaaaaax.",
	"xxkhhhHhHHHHhHHhhHHHhhhkkxxx",
	"..xhHHHHhHHHHhHHHhHHHHHhxx..",
	"..xhH+HhhH++HHHhHHhH++Hhax..",
	"..xHH+HhphHH+HHhhHhp+HHhaGx.",
	"..xHHHhpkxxhHHHHhpkxxkhhaxx.",
	"..xHHHhkwOvOpsHHhpOvOkhhaxx.",
	"..xhHHhpwowoPPshhpowohHhaax.",
	".xxHHHhPpvovPPPPpPvovHHhaax.",
	"xHHhhHHsCCppPPPPPpCChHHhhxx.",
	".xxhHHHhppPPCrOrPPphHHHhxx..",
	"...xhhHHhpPPPCCPPphHHhhx....",
	"...xxhhHHhxssppppshHHhxx....",
	"......xxxx........xxxx......",
]
const JACKET: Array[String] = [
	"....xxkLLLkxx....",
	"...xQqMLMLMqQx...",
	"..xRQqMLMLMqQRx..",
	"..xQq*MMYMM*qQx..",
	"...xQMxGYGxMQx...",
	"...xqQLxGxLQqx...",
	"...xqLMqxqMLqx...",
	"...xgRQkxkQqgx...",
	"...xqQgQGQqRgx...",
	"..xqQQGxyxGQQqx..",
	"..xQQGqGxGqGQQx..",
	"..xkgQQGxGQQgkx..",
	"..xgxxgGxGgxxgx..",
	"..xxgxxxLxxxgxx..",
	"........M........",
]
static var _inks: Dictionary[String, Color] = {
	"x": Color("#20121c"), "k": Color("#36171d"),
	"a": _slot(HAT, SHADE), "A": _slot(HAT), "^": _slot(HAT, LIGHT),
	"m": _slot(EMBLEM, SHADE), "M": _slot(EMBLEM), "*": _slot(EMBLEM, LIGHT),
	"h": _slot(HAIR, SHADE), "H": _slot(HAIR), "+": _slot(HAIR, LIGHT),
	"q": _slot(COAT, SHADE), "Q": _slot(COAT), "R": _slot(COAT, LIGHT),
	"g": _slot(TRIM, SHADE), "G": _slot(TRIM), "Y": _slot(TRIM, LIGHT),
	"r": _slot(LINING, SHADE), "L": _slot(LINING), "y": _slot(ECHO, LIGHT),
	"s": Color("#c77970"), "p": Color("#ffc6a4"), "P": Color("#ffe6c6"),
	"C": Color("#ef9183"), "O": Color("#821b21"), "o": Color("#ff7537"),
	"v": Color("#dd3730"), "i": Color("#ffbf56"), "w": Color("#fffaf7")
}

static var _textures: Dictionary[StringName, CanvasTexture] = {}
static var _draw_fallbacks: Dictionary[StringName, Callable] = {}
static var _source_times: Dictionary[String, Vector2i] = {}
static var _weapon_offsets: Dictionary[StringName, Vector2] = {}
static var _light_texture: ImageTexture
static var _manifest := PlayerManifest.new()


class Pose:
	var action: StringName
	var frame: int
	var body: Vector2i = Vector2i.ZERO
	var head: Vector2i = Vector2i.ZERO
	var front_foot: Vector2i = Vector2i(28, 43)
	var rear_foot: Vector2i = Vector2i(18, 43)
	var hair_end: Vector2i = Vector2i(7, 36)
	var hand: Vector2i = Vector2i(35, 28)
	var weapon_tip: Vector2i = Vector2i(43, 1)
	var weapon_tail: Vector2i = Vector2i(29, 44)
	var umbrella: bool = false
	var blink: bool = false
	var tilt: int = 0


static func _refresh_manifest(directory: String, force: bool = false) -> bool:
	if not _manifest.refresh(directory, FRAME_COUNTS.keys(), _manifest_pair, force):
		return false
	if directory == SPRITE_DIRECTORY and OS.has_feature("editor"):
		for issue: String in _manifest.issues:
			print("Player sprite fallback: ", issue)
	return true


static func player_clip(action: StringName) -> PlayerManifest.Clip:
	if _manifest.directory.is_empty():
		_refresh_manifest(SPRITE_DIRECTORY)
	return _manifest.clips.get(action)


static func frame_count(action: StringName) -> int:
	var clip: PlayerManifest.Clip = player_clip(action)
	return clip.textures.size() if clip != null else FRAME_COUNTS.get(action, 1)


static func _manifest_pair(path: String, size: Vector2i) -> CanvasTexture:
	var diffuse: Image = load_image(path)
	if diffuse == null or diffuse.get_size() != size:
		return null
	var texture := CanvasTexture.new()
	texture.resource_name = path.get_file().get_basename()
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_set_texture_pair(texture, diffuse, load_image(path.get_basename() + "_n.png"))
	return texture


static func apply_player_frame(sprite: Sprite2D, action: StringName, frame: int, facing: float) -> bool:
	# A Sprite2D mirrors the UVs around its center. Mirror the center-to-foot
	# displacement too, without touching the CharacterBody or its collision box.
	var clip: PlayerManifest.Clip = player_clip(action)
	var size: Vector2i = clip.frame_size if clip != null else PLAYER_DRAW_SIZE
	var foot: Vector2 = clip.foot_anchor if clip != null else Vector2(PLAYER_FOOT)
	var scale: float = clip.world_scale if clip != null else 1.0
	sprite.texture = player_frame(action, frame)
	sprite.flip_h = facing < 0.0
	sprite.scale = Vector2.ONE * scale
	sprite.position = (Vector2(size) * 0.5 - foot) * scale * Vector2(-1.0 if sprite.flip_h else 1.0, 1.0)
	return clip == null or clip.palette_encoded


static func apply_weapon_layers(body: Sprite2D, clip: PlayerManifest.Clip, frame: int, pool: Array[Sprite2D]) -> void:
	# Equipment is rendered through the same camera and body holdout. Children
	# inherit the foot transform and material. UV flips are local to a Sprite2D.
	var count: int = clip.weapon_layers.size() if clip != null else 0
	while pool.size() < count:
		var layer := Sprite2D.new()
		layer.use_parent_material = true
		body.add_child(layer)
		pool.append(layer)
	for i: int in pool.size():
		var sprite: Sprite2D = pool[i]
		sprite.visible = i < count
		sprite.texture = clip.weapon_layers[i].textures[clip.index_for(frame)] if sprite.visible else null
		sprite.flip_h = body.flip_h


static func procedural_frame(action: StringName, frame: int) -> CanvasTexture:
	# Keep the fallback atlas independent of both the manifest and loose PNGs.
	var index: int = posmod(frame, FRAME_COUNTS.get(action, 1))
	var id := StringName("builtin_%s_%d" % [action, index])
	if not _textures.has(id):
		_cache_texture(id, _player_image(action, index))
	return _textures[id]


static func player_frame(action: StringName, frame: int) -> CanvasTexture:
	var clip: PlayerManifest.Clip = player_clip(action)
	if clip != null:
		return clip.textures[clip.index_for(frame)]
	if _manifest.present:
		return procedural_frame(action, frame)
	# Compatibility with M1 single-frame overrides only. A declared manifest
	# never passes through this branch, even with an incomplete action.
	var index: int = posmod(frame, FRAME_COUNTS.get(action, 1))
	var id := StringName("player_%s_%d" % [action, index])
	if _textures.has(id):
		return _textures[id]
	_draw_fallbacks[id] = _player_image.bind(action, index)
	var external: Image = load_image(_manifest.directory.path_join(String(id) + ".png"))
	var diffuse: Image = external
	if diffuse == null or diffuse.get_size() != PLAYER_DRAW_SIZE:
		diffuse = _player_image(action, index)
		external = null
	return _cache_texture(id, diffuse, external != null, _manifest.directory)


static func _player_image(action: StringName, frame: int) -> Image:
	return _draw_player(_pose(action, frame))


static func unarmed_frame(action: StringName, frame: int) -> CanvasTexture:
	var index := posmod(frame, FRAME_COUNTS.get(action, 1))
	var id := StringName("unarmed_%s_%d" % [action, index])
	if not _textures.has(id):
		_cache_texture(id, _draw_player(_pose(action, index), false))
	return _textures[id]


static func player_source(action: StringName, frame: int) -> Image:
	return player_frame(action, frame).diffuse_texture.get_image()


static func portrait(id: StringName = &"hu_tao_portrait") -> CanvasTexture:
	if _textures.has(id):
		return _textures[id]
	var art: Image = load_image(SPRITE_DIRECTORY + String(id) + ".png")
	if art == null:
		return procedural_frame(&"idle", 0)
	art.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	if String(id).begins_with("portrait_"):
		# Feather the full-bleed illustrations once inside the HUD's brass bezel.
		art.convert(Image.FORMAT_RGBA8)
		for y: int in 256:
			for x: int in 256:
				var distance := Vector2(x - 127.5, y - 127.5).length()
				if distance > 112.0:
					var tint := art.get_pixel(x, y)
					tint.a *= 1.0 - smoothstep(112.0, 115.0, distance)
					art.set_pixel(x, y, tint)
	var texture: CanvasTexture = _cache_texture(id, art, true)
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return texture


static func weapon_position(action: StringName, frame: int) -> Vector2:
	var count: int = FRAME_COUNTS.get(action, 1)
	var index: int = posmod(frame, count)
	var clip: PlayerManifest.Clip = player_clip(action)
	if clip != null:
		var source: int = clip.index_for(frame)
		if not clip.weapon_anchors.is_empty():
			return clip.offset_at(clip.weapon_anchors, source)
		# If the export lacks tip markers, sample the built-in hand path by phase.
		index = roundi(float(source * (count - 1)) / maxi(1, clip.textures.size() - 1))
	var id := StringName("player_%s_%d" % [action, index])
	if _weapon_offsets.has(id):
		return _weapon_offsets[id]
	var pose: Pose = _pose(action, index)
	var tip: Vector2 = Vector2(pose.weapon_tip)
	var shaft: Vector2 = tip.direction_to(Vector2(pose.hand))
	_weapon_offsets[id] = tip + 6.0 * shaft - Vector2(PLAYER_FOOT)
	return _weapon_offsets[id]


static func ghost_frame(frame: int, mood: StringName = &"idle") -> CanvasTexture:
	var index: int = posmod(frame, 6)
	var id := StringName("ghost_%s_%d" % [mood, index])
	if _textures.has(id):
		return _textures[id]
	_draw_fallbacks[id] = _draw_ghost.bind(index, mood)
	var external: Image = load_image(SPRITE_DIRECTORY + String(id) + ".png")
	var diffuse: Image = external if external != null else _draw_ghost(index, mood)
	return _cache_texture(id, diffuse, external != null)


static func ultimate_ghost_frame(frame: int, outfit_id: StringName = UltimateGhost.O.DEFAULT_ID) -> CanvasTexture:
	var index: int = posmod(frame, UltimateGhost.FRAMES)
	var id := StringName("builtin_spirit_%s_%d" % [outfit_id, index])
	if not _textures.has(id):
		var art := UltimateGhost.new(UltimateGhost.SIZE)
		_cache_texture(id, art.draw_frame(index, outfit_id))
	return _textures[id]


static func asset(id: StringName) -> CanvasTexture:
	if _textures.has(id):
		return _textures[id]
	return generated_asset(id, _draw_asset.bind(id))


static func _draw_asset(id: StringName) -> Image:
	var diffuse: Image
	match id:
		&"stone", &"stone_edge", &"stone_edge_moss", &"stone_edge_crack", &"wall":
			diffuse = _draw_stone(id)
		&"platform":
			diffuse = _draw_platform()
		&"lantern":
			diffuse = _draw_lantern()
		&"paper_sign":
			diffuse = _draw_sign()
		&"dummy":
			diffuse = _draw_dummy()
		&"sentinel", &"guard", &"guard_idle_1", &"guard_telegraph", &"guard_hurt":
			diffuse = _draw_guard(id)
		&"wisp", &"lantern_wisp", &"lantern_wisp_idle_1", &"lantern_wisp_telegraph", &"lantern_wisp_hurt":
			diffuse = _draw_wisp(id)
		&"projectile", &"wisp_projectile":
			diffuse = _draw_projectile()
		&"fx_arc":
			diffuse = _draw_arc()
		&"fx_butterfly":
			diffuse = _draw_butterfly()
		&"blood_blossom":
			diffuse = _draw_blossom()
		&"spear_icon", &"umbrella_icon", &"dash_icon", &"flame_icon":
			diffuse = _draw_icon(id)
		_:
			push_warning("Unknown pixel asset: %s" % id)
			diffuse = _new_image(Vector2i.ONE)
	return diffuse


static func palette_material(colors: PackedColorArray) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PALETTE_SHADER
	set_palette(material, colors)
	return material


static func set_palette(material: ShaderMaterial, colors: PackedColorArray) -> void:
	assert(colors.size() == 8, "An outfit palette must have eight colors.")
	for slot: int in range(8):
		material.set_shader_parameter("slot_%d" % slot, colors[slot])


static func light_texture() -> Texture2D:
	if _light_texture == null:
		var image: Image = _new_image(Vector2i(128, 128))
		for y: int in range(image.get_height()):
			for x: int in range(image.get_width()):
				var radius: float = Vector2(float(x) - 63.5, float(y) - 63.5).length() / 63.5
				var falloff: float = pow(1.0 - smoothstep(0.10, 1.0, radius), 2.30)
				image.set_pixel(x, y, Color(1.0, 0.95, 0.90, falloff))
		_light_texture = ImageTexture.create_from_image(image)
	return _light_texture


static func generated_asset(id: StringName, draw: Callable) -> CanvasTexture:
	if _textures.has(id):
		return _textures[id]
	_draw_fallbacks[id] = draw
	var external: Image = load_image(SPRITE_DIRECTORY + String(id) + ".png")
	if external != null:
		return _cache_texture(id, external, true)
	return _cache_texture(id, draw.call())


static func _cache_texture(id: StringName, diffuse: Image, has_external: bool = false, directory: String = SPRITE_DIRECTORY) -> CanvasTexture:
	var texture := CanvasTexture.new()
	texture.resource_name = String(id)
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var normal: Image
	if has_external:
		var stem: String = directory.path_join(String(id))
		normal = load_image(stem + "_n.png")
		_source_times[stem] = _modified_times(stem)
	_set_texture_pair(texture, diffuse, normal)
	_textures[id] = texture
	return texture


static func _set_texture_pair(texture: CanvasTexture, diffuse: Image, normal: Image) -> void:
	if normal == null or normal.get_size() != diffuse.get_size():
		normal = normal_map(diffuse)
	texture.diffuse_texture = ImageTexture.create_from_image(diffuse)
	texture.normal_texture = ImageTexture.create_from_image(normal)


static func _modified_times(stem: String) -> Vector2i:
	return Vector2i(FileAccess.get_modified_time(stem + ".png"), FileAccess.get_modified_time(stem + "_n.png"))


static func refresh_external_sprites(directory: String = SPRITE_DIRECTORY, force: bool = false) -> int:
	# Reuse CanvasTexture instances so live actors, including the ground tiles,
	# see the replacement simultaneously. Only poll authored PNGs in the editor.
	var changed: int = int(_refresh_manifest(directory, force))
	if not DirAccess.dir_exists_absolute(directory):
		return changed
	var seen: Dictionary[String, bool] = {}
	for filename: String in DirAccess.get_files_at(directory):
		if not filename.ends_with(".png") or filename.ends_with("_n.png"):
			continue
		var id := StringName(filename.get_basename())
		if filename.begins_with("builtin_") or (_manifest.present and filename.begins_with("player_")):
			continue
		if not _textures.has(id):
			continue
		var stem: String = directory.path_join(String(id))
		seen[stem] = true
		var times: Vector2i = _modified_times(stem)
		if not force and _source_times.get(stem, Vector2i(-1, -1)) == times:
			continue
		var fresh: Image = _png_on_disk(stem + ".png")
		if fresh == null or (String(id).begins_with("player_") and fresh.get_size() != PLAYER_DRAW_SIZE):
			continue
		if _textures[id].texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR:
			fresh.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		var normal: Image = _png_on_disk(stem + "_n.png")
		_set_texture_pair(_textures[id], fresh, normal)
		_source_times[stem] = times
		changed += 1
	for stem: String in _source_times.keys():
		if stem.get_base_dir() != directory.trim_suffix("/") or seen.has(stem):
			continue
		var id := StringName(stem.get_file())
		if _draw_fallbacks.has(id):
			_set_texture_pair(_textures[id], _draw_fallbacks[id].call(), null)
			_source_times.erase(stem)
			changed += 1
	return changed


static func _png_on_disk(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var image := Image.new()
	return image if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK else null


static func load_image(path: String) -> Image:
	# Editor imports may lag behind a newly saved source, particularly for masks.
	if OS.has_feature("editor") and FileAccess.file_exists(path):
		return _png_on_disk(path)
	if ResourceLoader.exists(path, "Texture2D"):
		var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
		if texture != null:
			var imported: Image = texture.get_image()
			if imported != null and (not imported.is_compressed() or imported.decompress() == OK):
				return imported
	if FileAccess.file_exists(path):
		var packed_png: Image = _png_on_disk(path)
		if packed_png != null and not packed_png.is_empty():
			return packed_png
		var image: Image = Image.load_from_file(path)
		if image != null and not image.is_empty():
			return image
	return null


static func normal_map(diffuse: Image) -> Image:
	var size: Vector2i = diffuse.get_size()
	var relief := PackedFloat32Array()
	relief.resize(size.x * size.y)
	for y: int in range(size.y):
		for x: int in range(size.x):
			var pixel: Color = diffuse.get_pixel(x, y)
			if pixel.a == 0.0:
				continue
			var luma: float = pixel.get_luminance()
			if absf(pixel.b - 253.0 / 255.0) < 0.004:
				luma = pixel.g
			relief[y * size.x + x] = pixel.a * (0.53 + luma * 0.27)
	var result: Image = _new_image(size)
	for y: int in range(size.y):
		for x: int in range(size.x):
			var left: float = relief[y * size.x + maxi(x - 1, 0)]
			var right: float = relief[y * size.x + mini(x + 1, size.x - 1)]
			var up: float = relief[maxi(y - 1, 0) * size.x + x]
			var down: float = relief[mini(y + 1, size.y - 1) * size.x + x]
			var direction: Vector3 = Vector3((left - right) * 0.93, (down - up) * 0.93, 1.0).normalized()
			result.set_pixel(x, y, Color(direction.x * 0.5 + 0.5, direction.y * 0.5 + 0.5, direction.z * 0.5 + 0.5))
	return result


static func _slot(index: int, tone: int = BASE) -> Color:
	return Color8(24 + index * 30, tone, 253)


static func _new_image(size: Vector2i) -> Image:
	return Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)


static func _pixel(image: Image, point: Vector2i, color: Color) -> void:
	if Rect2i(Vector2i.ZERO, image.get_size()).has_point(point):
		image.set_pixelv(point, color)


static func _rect(image: Image, x: int, y: int, width: int, height: int, color: Color) -> void:
	var clipped: Rect2i = Rect2i(x, y, width, height).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if clipped.has_area():
		image.fill_rect(clipped, color)


static func _poly(image: Image, coordinates: Array[Vector2i], color: Color, offset: Vector2i = Vector2i.ZERO) -> void:
	var polygon := PackedVector2Array()
	var low: Vector2i = coordinates[0] + offset
	var high: Vector2i = low
	for point: Vector2i in coordinates:
		var shifted: Vector2i = point + offset
		polygon.append(Vector2(shifted))
		low = low.min(shifted)
		high = high.max(shifted)
	var bounds: Rect2i = Rect2i(low, high - low + Vector2i.ONE).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y: int in range(bounds.position.y, bounds.end.y):
		for x: int in range(bounds.position.x, bounds.end.x):
			if Geometry2D.is_point_in_polygon(Vector2(float(x) + 0.49, float(y) + 0.49), polygon):
				image.set_pixel(x, y, color)


static func _line(image: Image, start: Vector2i, end: Vector2i, color: Color, width: int = 1) -> void:
	var distance: Vector2i = (end - start).abs()
	var steps: int = maxi(distance.x, distance.y)
	for step: int in range(steps + 1):
		var cursor := Vector2i(Vector2(start).lerp(Vector2(end), float(step) / float(maxi(steps, 1))).round())
		_rect(image, cursor.x - (width - 1) / 2, cursor.y - (width - 1) / 2, width, width, color)


static func _pose(action: StringName, frame: int) -> Pose:
	var pose := Pose.new()
	pose.action = action
	pose.frame = frame
	match action:
		&"idle":
			pose.body.y = [0, 0, -1, -1, -1, 0][frame]
			pose.hair_end += Vector2i([1, 0, -1, -2, -1, 0][frame], [1, 0, 0, -1, 0, 1][frame])
			pose.weapon_tip += Vector2i(1, pose.body.y)
			pose.hand.x += 1
			pose.blink = frame == 5
		&"run":
			pose.body = Vector2i(1, [0, 1, 0, -2, 0, 1, 0, -2][frame])
			pose.head = Vector2i(1, 0)
			pose.tilt = 2
			pose.front_foot = [Vector2i(34, 43), Vector2i(31, 43), Vector2i(23, 43), Vector2i(16, 41), Vector2i(12, 38), Vector2i(17, 37), Vector2i(25, 38), Vector2i(33, 39)][frame]
			pose.rear_foot = [Vector2i(12, 38), Vector2i(17, 37), Vector2i(25, 38), Vector2i(33, 39), Vector2i(34, 43), Vector2i(31, 43), Vector2i(23, 43), Vector2i(16, 41)][frame]
			pose.hair_end = Vector2i(2 + frame % 3, [26, 24, 21, 19, 18, 20, 23, 25][frame])
			pose.hand = Vector2i(30, 31 + pose.body.y)
			pose.weapon_tip = Vector2i(46, 20 + pose.body.y)
			pose.weapon_tail = Vector2i(9, 41 + pose.body.y)
		&"jump":
			# Lead with the knee, then lift the spear as the rear foot catches up.
			pose.body.y = [1, -1, -2, -1][frame]
			pose.tilt = [2, 1, 1, 0][frame]
			pose.front_foot = [Vector2i(31, 37), Vector2i(32, 36), Vector2i(31, 39), Vector2i(28, 41)][frame]
			pose.rear_foot = [Vector2i(14, 43), Vector2i(13, 41), Vector2i(12, 38), Vector2i(13, 37)][frame]
			pose.hair_end = Vector2i(4 - frame, [39, 38, 35, 30][frame])
			pose.hand = Vector2i(31 + frame, 28 - frame)
			pose.weapon_tip = Vector2i(45, [18, 12, 7, 3][frame])
			pose.weapon_tail = Vector2i(15 + frame * 3, 43)
		&"fall":
			pose.tilt = -1
			pose.body.y = [-1, -1, 0, 0][frame]
			pose.front_foot = Vector2i(31 - frame, 37 + 2 * frame)
			pose.rear_foot = Vector2i(13 + frame * 2, 39 + mini(frame * 2, 4))
			pose.hair_end = Vector2i(4, [25, 14, 7, 3][frame])
			pose.hand = Vector2i(33, 25 + frame)
			pose.weapon_tip = Vector2i(45, [9, 14, 19, 23][frame])
			pose.weapon_tail = Vector2i(18 - frame * 4, 42 - frame)
		&"glide":
			pose.body = Vector2i([0, 1, 0, -1][frame], 4)
			pose.head.y = 2
			pose.hand = Vector2i(35, 24)
			pose.rear_foot = Vector2i([17, 15, 14, 16][frame], 43)
			pose.front_foot = Vector2i(30, [40, 41, 42, 41][frame])
			pose.hair_end = Vector2i(4, [25, 27, 29, 26][frame])
			pose.umbrella = true
		&"wall_slide":
			pose.body = Vector2i(2, [0, 1, 0, -1][frame])
			pose.head.x = 1
			pose.front_foot = Vector2i(35, [36, 37, 36, 35][frame])
			pose.rear_foot = Vector2i(28, 43)
			pose.hair_end = Vector2i(4, [18, 15, 19, 22][frame])
			pose.hand = Vector2i(37, 24 + pose.body.y)
			pose.weapon_tip = Vector2i(7, 6 + pose.body.y)
			pose.weapon_tail = Vector2i(24, 42)
		&"dash":
			pose.body = Vector2i(3, [3, 5, 6, 5, 3][frame])
			pose.head = Vector2i(2, 1)
			pose.tilt = [2, 3, 4, 3, 2][frame]
			pose.front_foot = Vector2i(20 + frame, 40)
			pose.rear_foot = Vector2i(8 + frame, 42)
			pose.hair_end = Vector2i(1, [26, 21, 17, 16, 20][frame])
			pose.hand = Vector2i(33, 32)
			pose.weapon_tip = Vector2i(47, 31 - frame % 2)
			pose.weapon_tail = Vector2i(6, 35)
		&"attack_1", &"attack_2", &"attack_3":
			_attack_pose(pose, action, frame)
		&"dive_slam":
			pose.body = Vector2i(-1, [-1, -1, 0, 4, 3, 1][frame])
			pose.tilt = 1
			pose.front_foot = Vector2i([29, 28, 27, 33, 32, 30][frame], mini(38 + 2 * frame, 43))
			pose.rear_foot = Vector2i([16, 18, 18, 12, 13, 15][frame], mini(39 + 2 * frame, 43))
			pose.hair_end = Vector2i(3 + frame, [14, 7, 2, 5, 17, 29][frame])
			pose.hand = Vector2i(34, [25, 26, 25, 29, 28, 27][frame])
			pose.weapon_tip = [Vector2i(45, 16), Vector2i(45, 37), Vector2i(37, 46), Vector2i(36, 44), Vector2i(37, 43), Vector2i(44, 36)][frame]
			pose.weapon_tail = Vector2i(31, 5)
		&"parry":
			pose.body = Vector2i(-2 + frame / 2, [2, 1, 0, 0, 1, 1][frame])
			pose.tilt = -1
			pose.front_foot = Vector2i(30, 43)
			pose.rear_foot = Vector2i(14, 43)
			pose.hair_end = Vector2i(3, 28 - frame % 3)
			pose.hand = Vector2i(30 + frame / 2, 27)
			pose.umbrella = true
		&"skill_e":
			pose.body.y = [1, 0, -1, -1, -1, 0][frame]
			pose.front_foot = Vector2i(28, 43)
			pose.rear_foot = Vector2i(17, 43)
			pose.hair_end = Vector2i(3, 21 - frame)
			pose.hand = Vector2i(31, 23 + frame)
			pose.weapon_tip = Vector2i(40 + frame, 2 + frame)
			pose.weapon_tail = Vector2i(27, 45)
		&"ult_q":
			pose.body = Vector2i([0, -1, -2, 0, 3, 2, 1, 0][frame], [1, -1, -2, -2, -1, 0, 0, 0][frame])
			pose.front_foot = Vector2i(31 + pose.body.x, 42)
			pose.rear_foot = Vector2i(14 + pose.body.x, 43)
			pose.hair_end = Vector2i(3, 11 + frame)
			pose.hand = Vector2i(28 + frame, 22 + frame / 2)
			pose.weapon_tip = Vector2i(41 + frame / 2, 43 - frame * 4)
			pose.weapon_tail = Vector2i(10, 17 + frame)
		&"hurt":
			pose.body = Vector2i(-3 + frame, 2)
			pose.head.x = -2
			pose.tilt = -2
			pose.front_foot = Vector2i(30, 42)
			pose.rear_foot = Vector2i(15, 43)
			pose.hair_end = Vector2i(4, 17 + frame)
			pose.hand = Vector2i(29, 34)
			pose.weapon_tip = Vector2i(46, 39)
			pose.weapon_tail = Vector2i(12, 28)
			pose.blink = true
	return pose


static func _attack_pose(pose: Pose, action: StringName, frame: int) -> void:
	var push: int = [0, -2, 1, 4, 3, 1, 0, 0][frame]
	pose.body = Vector2i(push, 1)
	pose.tilt = clampi(push, -1, 2)
	pose.front_foot = Vector2i(30 + push, 43)
	pose.rear_foot = Vector2i(14 + push / 2, 43)
	pose.hair_end = Vector2i(3 + frame % 3, [31, 29, 26, 20, 19, 22, 25, 29][frame])
	pose.hand = Vector2i(28 + push, 27)
	pose.weapon_tip = [Vector2i(43, 8), Vector2i(42, 19), Vector2i(46, 25), Vector2i(47, 26), Vector2i(46, 26), Vector2i(43, 20), Vector2i(43, 9), Vector2i(43, 6)][frame]
	pose.weapon_tail = Vector2i(8 + push, 36 - push)
	if action == &"attack_2":
		pose.weapon_tip = [Vector2i(44, 32), Vector2i(39, 43), Vector2i(45, 35), Vector2i(47, 20), Vector2i(45, 10), Vector2i(43, 1), Vector2i(44, 7), Vector2i(44, 6)][frame]
		pose.hand = Vector2i(28 + push + (2 if frame >= 4 else 0), 26)
		pose.weapon_tail = Vector2i(13 + push, [19, 12, 13, 34, 42, 44, 39, 39][frame])
	elif action == &"attack_3":
		pose.weapon_tip = [Vector2i(43, 8), Vector2i(42, 10), Vector2i(45, 23), Vector2i(47, 28), Vector2i(47, 27), Vector2i(46, 27), Vector2i(44, 22), Vector2i(43, 8)][frame]
		pose.body.y = (4 if frame >= 2 and frame <= 5 else 1)
		pose.hair_end.y -= 5
		pose.rear_foot.x -= 4
		pose.front_foot.x += 4
		pose.hand = Vector2i(28 if frame == 2 else 29 + push, 29)
		pose.weapon_tail = Vector2i(7 + push, 40 if frame < 2 else 28)


static func _draw_player(pose: Pose, with_spear: bool = true) -> Image:
	var image: Image = _new_image(PLAYER_DRAW_SIZE)
	var body: Vector2i = pose.body
	var hip := Vector2i(23, 32) + body
	var head := Vector2i(9, 1) + body + pose.head
	head.y = maxi(0, head.y)
	_draw_hair(image, head, pose)
	_draw_coat_tails(image, hip, pose)
	_draw_leg(image, hip - Vector2i(3, 0), pose.rear_foot, false)
	_draw_leg(image, hip + Vector2i(2, 0), pose.front_foot, true)
	var free_hand: Vector2i = body + Vector2i(14, 32)
	if pose.action in [&"attack_1", &"attack_2", &"attack_3", &"dash"]:
		free_hand = body + Vector2i(14, 28)
	elif pose.action == &"fall":
		free_hand = body + Vector2i(11, 27 - pose.frame * 2)
	elif pose.action == &"dive_slam":
		free_hand = body + Vector2i(12, 23 if pose.frame < 3 else 28)
	elif pose.action == &"skill_e" or pose.action == &"ult_q":
		free_hand = body + Vector2i(10, 22 - pose.frame / 2)
	elif pose.action == &"run":
		free_hand = body + Vector2i(10, 27 + pose.frame % 3)
	_draw_sleeve(image, body + Vector2i(19, 24), free_hand, false)
	_stamp(image, JACKET, body + Vector2i(15, 21))
	var weapon_over_hair: bool = (
		pose.action in [&"idle", &"skill_e"]
		or (pose.action == &"attack_2" and pose.frame >= 4)
		or (pose.action == &"dive_slam" and pose.frame in [2, 3, 4])
	)
	if weapon_over_hair:
		_draw_face(image, head, pose)
	if with_spear and not pose.umbrella:
		var grip: Vector2i = pose.hand
		if pose.action == &"wall_slide":
			grip = body + Vector2i(15, 24)
		var through_grip: Vector2 = Vector2(grip - pose.weapon_tip).normalized()
		var rear_length: float = clampf(Vector2(pose.weapon_tail - grip).length(), 8.0, 26.0)
		if pose.action == &"idle":
			rear_length = (43.0 - grip.y) / through_grip.y
		elif through_grip.y > 0.0:
			rear_length = minf(rear_length, (43.0 - grip.y) / through_grip.y)
		var tail := Vector2i((Vector2(grip) + through_grip * rear_length).round())
		_draw_spear(image, tail, pose.weapon_tip, pose.frame)
	_draw_sleeve(image, Vector2i(28, 24) + body, pose.hand, true)
	if not weapon_over_hair:
		_draw_face(image, head, pose)
	if pose.umbrella:
		_draw_open_umbrella(image, pose)
	if pose.action == &"skill_e" or pose.action == &"ult_q":
		_draw_cast(image, pose)
	_moon_edge(image)
	return image


# Catch moonlight on the upward-facing edges of the dark silk and hair.
static func _moon_edge(image: Image) -> void:
	for y: int in image.get_height():
		for x: int in image.get_width():
			var ink: Color = image.get_pixel(x, y)
			if ink != _inks["x"] and ink != WARM_INK and ink != INK:
				continue
			var open_above: bool = y == 0 or image.get_pixel(x, y - 1).a8 == 0
			var open_left: bool = x == 0 or image.get_pixel(x - 1, y).a8 == 0
			if open_above and (open_left or x < 34):
				image.set_pixel(x, y, Color("#cda7ad") if open_left else Color("#896878"))
			elif x > 0 and x < 30 and open_left and y > 0 and image.get_pixel(x - 1, y - 1).a8 == 0:
				image.set_pixel(x, y, Color("#68495d"))


static func _stamp(image: Image, rows: Array[String], at: Vector2i, tilt: int = 0) -> void:
	for y: int in rows.size():
		var line: String = rows[y]
		var left: int = at.x + roundi(float(tilt) * (1.0 - float(y) / rows.size()))
		for x: int in line.length():
			var code: String = line[x]
			if code != ".":
				_pixel(image, Vector2i(left + x, at.y + y), _inks[code])


static func _draw_face(image: Image, head: Vector2i, pose: Pose) -> void:
	_stamp(image, FACE, head, pose.tilt)
	var face: Vector2i = head + Vector2i(roundi(pose.tilt * 0.29), 0)
	var wink: bool = pose.action == &"idle" and pose.frame == 3 or pose.action == &"ult_q"
	if pose.blink or wink:
		for x: int in [9, 19]:
			if wink and x == 9:
				continue
			_rect(image, face.x + x - 1, face.y + 14, 4, 4, _inks["P"])
			_pixel(image, face + Vector2i(x - 2, 14), _inks["s"])
			_pixel(image, face + Vector2i(x + 3, 14), _inks["p"])
			_line(image, face + Vector2i(x - 1, 16), face + Vector2i(x + 1, 16), WARM_INK)
			_pixel(image, face + Vector2i(x + 2, 15), WARM_INK)
			_pixel(image, face + Vector2i(x, 17), _inks["C"])
	if wink or pose.action == &"skill_e":
		_rect(image, face.x + 12, face.y + 19, 4, 1, _inks["O"])
		_pixel(image, face + Vector2i(12, 19), _inks["C"])
		_rect(image, face.x + 13, face.y + 20, 2, 1, _inks["C"])
	elif pose.action == &"hurt":
		_line(image, face + Vector2i(13, 19), face + Vector2i(15, 19), WARM_INK)
		_pixel(image, face + Vector2i(16, 20), _inks["r"])
	# A dark blue silk tassel hangs from the flowering branch.
	var cord: Vector2i = face + Vector2i(24, 9)
	var knot: Vector2i = cord + Vector2i((pose.frame % 3) - 1, 4)
	_line(image, cord, knot, Color("#302038"), 2)
	_pixel(image, knot, _slot(TRIM, LIGHT))
	_line(image, knot + Vector2i(0, 1), knot + Vector2i(0, 4), Color("#473652"), 2)
	_pixel(image, knot + Vector2i(1, 2), Color("#89728e"))
	# Two locks in front of the collar frame her face.
	for side: int in [-1, 1]:
		var lock: Vector2i = face + Vector2i(14 + 8 * side, 19)
		var end: Vector2i = lock + Vector2i(-side + pose.frame % 2, 6 - int(pose.tilt > 0))
		_line(image, lock, end, _slot(HAIR, SHADE), 2)
		_line(image, lock + Vector2i(side, 0), end + Vector2i(side, -2), _slot(HAIR))
		_line(image, end - Vector2i(0, 1), end + Vector2i(0, 1), _slot(LINING, SHADE))
		_pixel(image, end + Vector2i(side, 0), _slot(LINING))


static func _draw_hair(image: Image, head: Vector2i, pose: Pose) -> void:
	var right_origin: Vector2i = head + Vector2i(21, 15)
	var left_origin: Vector2i = head + Vector2i(6, 15)
	var wind: bool = pose.action in [&"run", &"dash", &"attack_1", &"attack_2", &"attack_3", &"ult_q"]
	var left_tip: Vector2i = pose.hair_end + Vector2i(4, -2)
	var right_tip: Vector2i = Vector2i(36 + pose.frame % 3, pose.hair_end.y)
	if wind:
		left_tip.y -= 3
		right_tip = Vector2i(pose.hair_end.x + 4, pose.hair_end.y + 12)
	var left_elbow: Vector2i = left_origin + Vector2i(-11, 11)
	var right_elbow: Vector2i = right_origin + Vector2i(11, 12)
	if wind:
		left_elbow = Vector2i(maxi(5, left_tip.x), left_origin.y + 1)
		right_elbow = Vector2i(10, left_origin.y + 11)
	elif pose.action == &"fall" or pose.action == &"dive_slam":
		var lift: float = 1.0 - smoothstep(3.0, 30.0, float(pose.hair_end.y))
		left_elbow = Vector2i(5, roundi(lerpf(27.0, 16.0, lift)))
		right_elbow = Vector2i(41, left_elbow.y + 1)
		left_tip = Vector2i(7 - pose.frame % 3, pose.hair_end.y)
		right_tip = Vector2i(40 + pose.frame % 2, pose.hair_end.y + 3)
	# Two separate tufts arc into curled red tips, with a lag between their ends.
	_draw_ponytail(image, right_origin, right_elbow, right_tip, 1)
	_draw_ponytail(image, left_origin, left_elbow, left_tip, -1)
	var ribbons: Array[Vector2i] = [left_origin, right_origin]
	for index: int in 2:
		var start: Vector2i = ribbons[index] + Vector2i(0, 1)
		var sign_x: int = -1 if index == 0 or wind else 1
		var end: Vector2i = start + Vector2i(sign_x * (13 + pose.frame % 3), (-2 if wind else 5) + pose.frame % 2)
		var bend: Vector2i = (start + end) / 2 + Vector2i(0, 2)
		_line(image, start, bend, WARM_INK, 2)
		_line(image, bend, end, WARM_INK, 2)
		_line(image, bend, end, _slot(HAT))
		_pixel(image, end - Vector2i(sign_x, 0), _slot(TRIM))
		_pixel(image, end, _slot(LINING, LIGHT))


static func _draw_ponytail(image: Image, root: Vector2i, elbow: Vector2i, tip: Vector2i, side: int) -> void:
	# The lower half bends back up. In motion the same strand trails horizontally.
	var falling: bool = tip.y > root.y + 13 and side * (tip.x - root.x) > 0
	var start: Vector2 = Vector2(root)
	var end: Vector2 = Vector2(tip)
	var control: Vector2 = Vector2(elbow) * 2.0 - (start + end) * 0.5
	var points: Array[Vector2i] = []
	for i: int in 25:
		var t: float = float(i) / 24.0
		var p: Vector2
		if falling:
			var bend: Vector2 = Vector2(elbow) + Vector2(side * 3, -6)
			var lower: Vector2 = Vector2(elbow) + Vector2(side * 2, 15)
			p = start.bezier_interpolate(bend, lower, end - Vector2(side * 2, 1), t)
		else:
			p = start.lerp(control, t).lerp(control.lerp(end, t), t)
			p.y += sin(PI * t * 1.6) * 1.7
		p.x = clampf(p.x, 3.0, 44.0)
		points.append(Vector2i(p.round()))
	for layer: int in 3:
		for i: int in range(1, points.size()):
			var width: int = 5 if i < 6 else (7 if i < 13 else 7 - roundi((i - 12) * 0.5))
			width -= layer * 2
			if width < 1:
				continue
			var color: Color = _inks["x"]
			if layer == 1:
				color = _slot(HAIR, SHADE) if i < 12 else _slot(LINING, SHADE)
			if layer == 2:
				color = _slot(HAIR) if i < 15 else _slot(LINING)
			_line(image, points[i - 1], points[i], color, width)
	for i: int in range(5, 17):
		var offset: Vector2i = Vector2i(side, 0) if falling else Vector2i(0, -1)
		if i in [7, 8, 10, 11, 12]:
			_pixel(image, points[i] + offset, _slot(HAIR, LIGHT))
		_pixel(image, points[i] - offset * 2, _slot(HAIR) if i < 11 else _slot(LINING, SHADE))
	for i: int in range(16, 23):
		_pixel(image, points[i], _slot(LINING))
	# One finer lock peels away from the curl.
	for i: int in range(8, 21):
		var t: float = float(i - 8) / 12.0
		var gap: int = roundi(2.0 + 3.0 * sin(t * PI))
		var offset: Vector2i = Vector2i(side * gap, -1) if falling else Vector2i(0, gap)
		_line(image, points[i - 1] + offset, points[i] + offset, _slot(HAIR, SHADE) if i < 13 else _slot(LINING, SHADE))
	_pixel(image, points[16], _slot(LINING, LIGHT))


static func _draw_coat_tails(image: Image, hip: Vector2i, pose: Pose) -> void:
	var wind: int = 1 if pose.action in [&"run", &"dash", &"dive_slam", &"attack_2", &"attack_3"] else 0
	for side: int in [-1, 1]:
		var anchor := hip + Vector2i(4 * side, -5)
		var end := hip + Vector2i(side * (12 + pose.frame % 2) - wind * 7, 7 - wind * 6)
		var corner: Vector2i = end + Vector2i(-side * 5, -2)
		var bend: Vector2i = (anchor + end) / 2 + Vector2i(3 * side, -1)
		_poly(image, [anchor, bend + Vector2i(side, 0), end + Vector2i(side, 1), corner, hip], INK)
		_poly(image, [anchor, bend, end, corner, hip], _slot(LINING, SHADE))
		_poly(image, [anchor, bend, end, corner + Vector2i(0, -2)], _slot(COAT))
		_line(image, anchor, end - Vector2i(0, 1), _slot(TRIM))
		_pixel(image, end, _slot(TRIM, LIGHT))
		_rect(image, end.x - 1, end.y + 1, 2, 2, _slot(LINING))


static func _draw_leg(image: Image, hip: Vector2i, foot: Vector2i, near: bool) -> void:
	var knee: Vector2i = (hip + foot) / 2
	var heel: Vector2i = foot - Vector2i(0, 2)
	var thigh: Color = _inks["P"] if near else _inks["p"]
	_line(image, hip, knee, WARM_INK, 6)
	_line(image, knee, heel, WARM_INK, 5)
	_line(image, hip, knee, thigh, 4)
	_line(image, knee, heel, Color("#e9d4c8") if near else Color("#b9a5a6"), 3)
	_rect(image, knee.x - 1, knee.y - 2, 3, 2, thigh)
	_pixel(image, knee + Vector2i(2, -1), _inks["s"])
	_pixel(image, knee + Vector2i(1, 1), Color("#b49e9c"))
	_rect(image, knee.x - 1, knee.y, 4, 1, _slot(LINING))
	_pixel(image, knee + Vector2i(2, 0), _slot(EMBLEM, LIGHT))
	_rect(image, foot.x - 2, foot.y - 2, 6, 3, INK)
	_rect(image, foot.x - 1, foot.y - 2, 4, 2, _slot(HAT))
	_rect(image, foot.x + 2, foot.y - 1, 3, 2, WARM_INK)
	_pixel(image, foot + Vector2i(1, -2), _slot(TRIM, LIGHT))
	_pixel(image, foot + Vector2i(3, -1), _slot(LINING))
	_rect(image, foot.x - 2, foot.y, 7, 1, Color("#22141b"))


static func _draw_sleeve(image: Image, shoulder: Vector2i, hand: Vector2i, front: bool) -> void:
	var cuff := Vector2i(Vector2(shoulder).lerp(Vector2(hand), 0.71).round())
	var elbow := Vector2i(Vector2(shoulder).lerp(Vector2(hand), 0.46).round()) + Vector2i(0, 1)
	var color: Color = _slot(COAT) if front else _slot(COAT, SHADE)
	_line(image, shoulder, elbow, WARM_INK, 5)
	_line(image, elbow, cuff, WARM_INK, 6)
	_line(image, shoulder, elbow, color, 3)
	_line(image, elbow, cuff, color, 4)
	_line(image, elbow - Vector2i(1, 0), cuff + Vector2i(-1, 1), _slot(COAT, LIGHT))
	_line(image, cuff + Vector2i(-1, 2), cuff + Vector2i(1, 2), _slot(TRIM, SHADE))
	_rect(image, hand.x - 1, hand.y - 1, 3, 3, _slot(LINING, SHADE))
	_rect(image, hand.x - 1, hand.y - 1, 2, 2, SKIN_LIGHT)
	_pixel(image, hand + Vector2i(1, 0), _inks["p"])
	_pixel(image, cuff, _slot(EMBLEM, LIGHT))


static func _draw_spear(image: Image, tail: Vector2i, tip: Vector2i, frame: int) -> void:
	var back := Vector2(tail - tip).normalized()
	var normal := Vector2(-back.y, back.x)
	var point := Vector2(tip)
	var socket := Vector2i((point + back * 12.0).round())
	var gem := Vector2i((point + back * 8.0).round())
	_line(image, tail, socket, Color("#1d101b"), 3)
	_line(image, tail, socket, Color("#ae6750"))
	for step: int in [3, 5, 9]:
		var wrap := Vector2i((Vector2(socket) + back * step).round())
		_pixel(image, wrap, _slot(TRIM) if step != 9 else _slot(EMBLEM))
		_pixel(image, wrap + Vector2i(normal.round()), _slot(TRIM, SHADE))
	_line(image, tail, tail - Vector2i(back * 3.0), _slot(TRIM), 2)
	_pixel(image, tail, _slot(HEAT, LIGHT))
	_line(image, socket, socket + Vector2i(back * 5.0), _slot(LINING, SHADE))
	_rect(image, socket.x - 1, socket.y - 1, 3, 3, _slot(TRIM, SHADE))
	# Hooked black wings flank the inset red diamond on the supplied spear.
	for side: int in [-1, 1]:
		var wing: Vector2 = normal * side
		var blade := Vector2i((point + back * 4.0 + wing * 2.0).round())
		var spur := Vector2i((point + back * 4.0 + wing * 4.0).round())
		var hook := Vector2i((point + back * 9.0 + wing * 5.0).round())
		var lower := Vector2i((point + back * 11.0 + wing * 3.0).round())
		_poly(image, [tip, blade, gem, socket], Color("#4c1f29"))
		_line(image, tip, blade, _slot(TRIM, LIGHT) if side == -1 else _slot(HEAT))
		_line(image, socket, lower, INK, 2)
		_line(image, lower, hook, INK, 2)
		_line(image, hook, spur, _slot(HAT), 2)
		_line(image, hook, spur, _slot(HEAT))
		_pixel(image, lower, _slot(TRIM, LIGHT))
		_pixel(image, spur, EMBER_CORE)
	_line(image, socket, tip, _slot(HEAT), 2)
	_line(image, tip, gem, _slot(HEAT, LIGHT))
	_pixel(image, tip, EMBER_CORE)
	_poly(image, [gem + Vector2i(-3, 0), gem + Vector2i(0, -3), gem + Vector2i(3, 0), gem + Vector2i(0, 3)], _slot(TRIM))
	_rect(image, gem.x - 1, gem.y - 1, 3, 3, _slot(EMBLEM, SHADE))
	_line(image, gem + Vector2i(0, -1), gem + Vector2i(1, 0), _slot(HEAT))
	_pixel(image, gem, EMBER_CORE)
	var tassel_end := socket + Vector2i(4 + frame % 2, 7 + frame % 2)
	var cord := socket + Vector2i(3, 1)
	_line(image, socket, cord, _slot(TRIM))
	_line(image, cord, tassel_end, _slot(LINING), 2)
	_line(image, tassel_end, tassel_end + Vector2i(-2, 3), _slot(LINING, LIGHT))
	_pixel(image, cord, _slot(TRIM, LIGHT))
	_pixel(image, tassel_end, _slot(ECHO))
	_pixel(image, gem - Vector2i(1, 0), _slot(ECHO))


static func _draw_open_umbrella(image: Image, pose: Pose) -> void:
	var glide: bool = pose.action == &"glide"
	var direction: Vector2i = Vector2i.UP if glide else Vector2i.RIGHT
	var across: Vector2i = Vector2i.RIGHT if glide else Vector2i.DOWN
	var radius: int = 19 if glide else [11, 15, 15, 14, 10, 6][pose.frame]
	var peak: Vector2i = Vector2i(26 + pose.body.x, 1) if glide else Vector2i([43, 45, 46, 45, 44, 42][pose.frame], 26)
	var hub: Vector2i = peak - direction * 7
	_line(image, pose.hand, peak, Color("#2c1222"), 3)
	_line(image, pose.hand, peak, _slot(TRIM, LIGHT))
	for i: int in range(-radius, radius + 1):
		var t: float = float(absi(i)) / radius
		var reach: int = roundi(1.0 + t * 4.0 + 3.0 * t * t)
		var edge: int = 9 + int(i % 6 == 0)
		var top: Vector2i = peak + across * i - direction * reach
		var rim: Vector2i = peak + across * i - direction * edge
		_line(image, top, rim, _slot(LINING, LIGHT) if i < -4 else _slot(LINING))
		_pixel(image, top, _slot(TRIM, LIGHT))
		_pixel(image, rim, _slot(TRIM, SHADE))
	for rib: int in [-12, -6, 0, 6, 12]:
		if absi(rib) > radius:
			continue
		var end: Vector2i = peak + across * rib - direction * 9
		_line(image, peak, end, _slot(LINING, SHADE))
		_pixel(image, end, _slot(TRIM, LIGHT))
	_pixel(image, peak, EMBER_CORE)
	_pixel(image, hub, _slot(EMBLEM, LIGHT))
	var ornament: Vector2i = peak + across * radius - direction * 8
	_line(image, ornament, ornament + Vector2i(0, 4), _slot(TRIM))
	_rect(image, ornament.x, ornament.y + 4, 2, 3, _slot(LINING))


static func _draw_cast(image: Image, pose: Pose) -> void:
	var frame: int = pose.frame
	var sparks := _slot(ECHO, LIGHT)
	var palm: Vector2i = Vector2i(10, 22 - frame / 2) + pose.body
	_pixel(image, palm + Vector2i(-2, -2 - frame / 2), sparks)
	_pixel(image, palm + Vector2i(1, -3 - frame / 2), _slot(HEAT))
	for i: int in 5:
		var t: float = frame * 0.48 + i * TAU / 5.0
		var dot := Vector2i(23 + roundi(21.0 * cos(t)), 27 + roundi(15.0 * sin(t)))
		_pixel(image, dot, sparks)
		_pixel(image, dot + Vector2i(1, 1), _slot(ECHO))
		_pixel(image, dot - Vector2i(1, 1), _slot(HEAT))


static func _draw_parasol_icon(image: Image) -> void:
	var gold := Color("#ffca77")
	var silk := Color("#ea4543")
	var shadow := Color("#922541")
	var finial := Vector2i(12, 3)
	_line(image, Vector2i(12, 4), Vector2i(12, 19), Color("#bc7954"), 2)
	_line(image, Vector2i(11, 6), Vector2i(11, 20), gold)
	_line(image, Vector2i(9, 20), Vector2i(11, 20), gold)
	_pixel(image, Vector2i(8, 19), EMBER_CORE)
	for i: int in range(-10, 11):
		var radius: float = absf(i / 10.0)
		var top: int = 3 + roundi(radius * 3.0 + radius * radius * 4.0)
		var bottom: int = 12 - (1 if abs(i) in [2, 3, 7, 8] else 0)
		_rect(image, 12 + i, top, 1, bottom - top + 1, silk if i <= 0 else Color("#ca293c"))
		_pixel(image, Vector2i(12 + i, top), gold)
		_pixel(image, Vector2i(12 + i, bottom), Color("#ff9b66"))
	for i: int in [-9, -5, 0, 5, 9]:
		_line(image, finial, Vector2i(12 + i, 11), shadow)
		_pixel(image, Vector2i(12 + i, 12), EMBER_CORE)
	_line(image, Vector2i(4, 10), Vector2i(10, 5), Color("#ffac66"))
	_rect(image, 11, 2, 3, 2, gold)
	_pixel(image, Vector2i(12, 1), EMBER_CORE)
	_line(image, Vector2i(21, 12), Vector2i(21, 16), gold)
	_rect(image, 20, 16, 2, 2, silk)
	_pixel(image, Vector2i(20, 15), EMBER_CORE)


static func _draw_ghost(index: int, mood: StringName) -> Image:
	var image: Image = _new_image(Vector2i(24, 24))
	var bob := Vector2i(0, [0, -1, -1, 0, 1, 1][index])
	var tail := Vector2i(1 + index % 3, 21 - index % 2)
	if mood == &"dash":
		tail = Vector2i(0, 15)
	var outline: Array[Vector2i] = [
		Vector2i(5, 12), Vector2i(6, 7), Vector2i(9, 4), Vector2i(13, 3), Vector2i(17, 4),
		Vector2i(20, 7), Vector2i(21, 11), Vector2i(20, 16), Vector2i(17, 19),
		Vector2i(13, 20), Vector2i(10, 19), Vector2i(7, 21), tail, Vector2i(4, 17),
	]
	_poly(image, outline, GHOST_EDGE, bob)
	_poly(image, [
		Vector2i(6, 12), Vector2i(7, 7), Vector2i(10, 5), Vector2i(13, 4), Vector2i(17, 5),
		Vector2i(19, 7), Vector2i(20, 11), Vector2i(19, 15), Vector2i(16, 18),
		Vector2i(12, 19), Vector2i(9, 18), Vector2i(7, 20), tail + Vector2i(2, -1), Vector2i(5, 17)
	], GHOST_MID, bob)
	_poly(image, [
		Vector2i(6, 12), Vector2i(7, 7), Vector2i(10, 5), Vector2i(13, 4), Vector2i(17, 5),
		Vector2i(19, 7), Vector2i(20, 11), Vector2i(18, 15), Vector2i(14, 17),
		Vector2i(10, 16), Vector2i(7, 18), Vector2i(5, 18)
	], GHOST_BRIGHT, bob)
	_line(image, Vector2i(10, 6) + bob, Vector2i(15, 5) + bob, GHOST_LIGHT)
	# His little outstretched hands lift in surprise when the umbrella catches a hit.
	var waving: bool = mood == &"parry" or mood == &"ult"
	var reach: int = 9 if waving else 13 + index % 2
	for side: int in [-1, 1]:
		var arm: Vector2i = Vector2i(13 + 6 * side, 13) + bob
		var tip: Vector2i = Vector2i(13 + 9 * side, reach - int(side > 0)) + bob
		_line(image, arm, tip, GHOST_EDGE, 4)
		_line(image, arm, tip, GHOST_MID, 3)
		_line(image, arm, tip - Vector2i(0, 1), GHOST_BRIGHT, 2)
	var sleeping: bool = index == 4 and mood == &"idle"
	for x: int in [10, 17]:
		var eye := Vector2i(x, 9) + bob
		if sleeping or mood == &"ult" or mood == &"dash":
			_line(image, eye - Vector2i(1, 0), eye + Vector2i(1, 0), WARM_INK)
			if not sleeping:
				_pixel(image, eye - Vector2i(0, 1), WARM_INK)
		else:
			_line(image, eye - Vector2i(0, 1), eye + Vector2i(0, 1), WARM_INK, 1)
			_pixel(image, eye + Vector2i(1, 0), WARM_INK)
		_rect(image, x - 1, 11 + bob.y, 2, 1, Color("#f6919a"))
	var mouth: Vector2i = Vector2i(13, 11) + bob
	_rect(image, mouth.x, mouth.y, 2, 1 + int(sleeping or waving), WARM_INK)
	if mood == &"ult":
		_rect(image, 12, mouth.y, 4, 2, WARM_INK)
	if index in [1, 2] or waving:
		_rect(image, mouth.x, mouth.y + 1, 2, 2, Color("#f37380"))
		_pixel(image, mouth + Vector2i(1, 2), Color("#ffb8ac"))
	_poly(image, [Vector2i(10, 14), Vector2i(13, 15), Vector2i(17, 14), Vector2i(17, 17), Vector2i(13, 16), Vector2i(10, 17)], _slot(LINING), bob)
	_pixel(image, Vector2i(13, 15) + bob, _slot(EMBLEM, LIGHT))
	if mood == &"parry":
		_line(image, Vector2i(19, 2), Vector2i(23, 2), EMBER_CORE)
		_line(image, Vector2i(21, 0), Vector2i(21, 4), EMBER_CORE)
	return image


static func _draw_stone(id: StringName) -> Image:
	var image: Image = _new_image(Vector2i(16, 16))
	var seam := Color("#0e1425")
	var face := Color("#394758")
	var lower := Color("#253041")
	var edge := Color("#66808b")
	image.fill(seam)
	if id == &"stone":
		_rect(image, 1, 0, 15, 7, lower)
		_rect(image, 1, 1, 15, 4, face)
		_rect(image, 2, 0, 12, 1, Color("#495c6b"))
		_rect(image, 2, 1, 5, 1, Color("#415467"))
		_rect(image, 11, 4, 5, 1, lower)
		_rect(image, 0, 8, 8, 7, lower)
		_rect(image, 9, 8, 7, 7, lower)
		_rect(image, 0, 8, 7, 3, face)
		_rect(image, 10, 8, 6, 4, face)
		_rect(image, 5, 13, 3, 2, seam)
		return image
	if id == &"wall":
		_rect(image, 0, 0, 16, 15, lower)
		_rect(image, 1, 1, 14, 12, face)
		_rect(image, 2, 1, 12, 1, edge)
		_rect(image, 2, 2, 2, 11, Color("#526575"))
		_rect(image, 5, 2, 1, 11, lower)
		_rect(image, 8, 2, 5, 10, lower)
		_rect(image, 12, 2, 1, 8, Color("#465664"))
		_rect(image, 0, 13, 16, 1, edge)
		_rect(image, 0, 14, 16, 1, face)
		_line(image, Vector2i(7, 8), Vector2i(10, 5), face)
		_line(image, Vector2i(7, 8), Vector2i(10, 11), face)
		_pixel(image, Vector2i(10, 8), Color("#ae8864"))
		return image
	# Slate coping, lit bevel, drip groove and the darker cut stone underneath.
	_rect(image, 0, 0, 16, 1, Color("#a4bca9"))
	_rect(image, 0, 1, 16, 2, edge)
	_rect(image, 0, 3, 16, 1, Color("#43566b"))
	_rect(image, 0, 4, 16, 1, lower)
	_rect(image, 0, 6, 16, 1, Color("#617481"))
	_rect(image, 0, 7, 16, 1, Color("#36485e"))
	_rect(image, 0, 8, 16, 1, lower)
	_rect(image, 0, 10, 16, 6, lower)
	_rect(image, 0, 11, 16, 2, face)
	_rect(image, 8, 10, 1, 6, seam)
	_rect(image, 9, 11, 5, 1, Color("#435267"))
	_rect(image, 0, 0, 1, 5, lower)
	_rect(image, 2, 0, 3, 1, Color("#ccceb1"))
	_rect(image, 9, 2, 5, 1, Color("#60717b"))
	if id == &"stone_edge_crack":
		_line(image, Vector2i(7, 0), Vector2i(4, 3), lower)
		_line(image, Vector2i(4, 3), Vector2i(6, 4), lower)
		_pixel(image, Vector2i(7, 1), Color("#82999a"))
		_rect(image, 12, 6, 3, 1, face)
	elif id == &"stone_edge_moss":
		_rect(image, 0, 0, 8, 1, Color("#789270"))
		_rect(image, 0, 1, 6, 2, Color("#435d55"))
		_rect(image, 1, 0, 3, 5, Color("#557968"))
		_rect(image, 2, 3, 1, 4, Color("#4d6861"))
		_rect(image, 4, 0, 2, 1, Color("#abc581"))
		_pixel(image, Vector2i(1, 2), Color("#99ac70"))
		_pixel(image, Vector2i(6, 3), Color("#69905e"))
		_rect(image, 14, 0, 2, 2, Color("#637e65"))
	return image


static func _draw_platform() -> Image:
	var image: Image = _new_image(Vector2i(16, 16))
	_rect(image, 0, 0, 16, 8, Color("#261527"))
	_rect(image, 0, 0, 16, 1, Color("#fbc184"))
	_rect(image, 0, 1, 16, 1, Color("#be714a"))
	_rect(image, 0, 2, 16, 1, Color("#773740"))
	_rect(image, 0, 4, 16, 2, Color("#893d37"))
	_rect(image, 0, 6, 16, 1, Color("#ba7049"))
	_rect(image, 2, 1, 5, 1, Color("#df8d54"))
	_rect(image, 6, 5, 7, 1, Color("#aa5131"))
	_rect(image, 1, 4, 2, 3, WARM_INK)
	_rect(image, 1, 4, 1, 3, Color("#d39456"))
	_pixel(image, Vector2i(1, 5), EMBER_CORE)
	_pixel(image, Vector2i(15, 0), Color("#955640"))
	return image


static func _draw_lantern() -> Image:
	var image: Image = _new_image(Vector2i(16, 16))
	var gold := Color("#f0ac55")
	_rect(image, 7, 0, 2, 16, Color("#b88145"))
	_rect(image, 4, 2, 8, 12, Color("#4b1b30"))
	_rect(image, 2, 3, 12, 10, Color("#9f1b30"))
	_rect(image, 1, 5, 14, 6, Color("#e03a30"))
	_rect(image, 3, 3, 10, 10, Color("#ea3c25"))
	_rect(image, 4, 4, 8, 8, Color("#ff7c2e"))
	_rect(image, 6, 3, 4, 10, Color("#ff9a3f"))
	_rect(image, 7, 4, 2, 8, Color("#ffcd5a"))
	_rect(image, 7, 6, 2, 4, EMBER_CORE)
	for x: int in [4, 11]:
		_rect(image, x, 4, 1, 8, Color("#d44428"))
		_pixel(image, Vector2i(x, 5), Color("#ff9750"))
		_pixel(image, Vector2i(x, 10), Color("#ff9750"))
	for y: int in [1, 13]:
		_rect(image, 4, y, 8, 2, WARM_INK)
		_rect(image, 5, y, 6, 1, gold)
		_pixel(image, Vector2i(6, y), EMBER_CORE)
		_pixel(image, Vector2i(8, y + 1), Color("#dd5533"))
	_pixel(image, Vector2i(1, 7), Color("#ff8541"))
	_pixel(image, Vector2i(14, 7), Color("#ff8541"))
	return image


static func _draw_sign() -> Image:
	var image: Image = _new_image(Vector2i(23, 25))
	_rect(image, 9, 4, 4, 21, INK)
	_rect(image, 10, 4, 2, 21, Color("#785750"))
	_poly(image, [Vector2i(2, 3), Vector2i(17, 2), Vector2i(22, 6), Vector2i(18, 12), Vector2i(1, 13), Vector2i(0, 7)], WARM_INK)
	_poly(image, [Vector2i(2, 4), Vector2i(17, 3), Vector2i(21, 6), Vector2i(17, 10), Vector2i(2, 12), Vector2i(1, 7)], Color("#906957"))
	_line(image, Vector2i(3, 5), Vector2i(16, 4), Color("#be9166"))
	_line(image, Vector2i(9, 7), Vector2i(17, 6), Color("#563f46"))
	_line(image, Vector2i(12, 8), Vector2i(16, 8), Color("#564046"))
	_line(image, Vector2i(5, 6), Vector2i(4, 10), Color("#e2a686"))
	_pixel(image, Vector2i(6, 8), Color("#efb48e"))
	return image


static func _draw_dummy() -> Image:
	var image: Image = _new_image(Vector2i(24, 30))
	var bark := Color("#715652")
	var gold := Color("#ba936c")
	var straw := Color("#d2af78")
	_poly(image, [Vector2i(6, 26), Vector2i(18, 26), Vector2i(22, 30), Vector2i(2, 30)], INK)
	_rect(image, 7, 27, 10, 1, gold)
	_rect(image, 10, 4, 4, 24, WARM_INK)
	_rect(image, 11, 5, 2, 22, bark)
	_poly(image, [Vector2i(2, 9), Vector2i(21, 8), Vector2i(23, 14), Vector2i(19, 17), Vector2i(4, 17), Vector2i(1, 13)], WARM_INK)
	_rect(image, 3, 11, 18, 3, bark)
	_rect(image, 4, 11, 16, 1, gold)
	_poly(image, [Vector2i(8, 2), Vector2i(14, 2), Vector2i(17, 5), Vector2i(17, 9), Vector2i(15, 11), Vector2i(17, 14), Vector2i(17, 21), Vector2i(13, 24), Vector2i(7, 23), Vector2i(6, 14), Vector2i(8, 11), Vector2i(6, 8), Vector2i(6, 5)], INK)
	_poly(image, [Vector2i(8, 4), Vector2i(13, 3), Vector2i(16, 6), Vector2i(16, 8), Vector2i(13, 10), Vector2i(8, 9), Vector2i(7, 7)], gold)
	_poly(image, [Vector2i(8, 12), Vector2i(14, 12), Vector2i(16, 15), Vector2i(16, 20), Vector2i(13, 22), Vector2i(8, 22), Vector2i(7, 17)], gold)
	_line(image, Vector2i(8, 5), Vector2i(13, 4), straw)
	_line(image, Vector2i(8, 13), Vector2i(14, 13), straw)
	_line(image, Vector2i(8, 21), Vector2i(15, 20), bark)
	_rect(image, 9, 8, 5, 1, Color("#846455"))
	_rect(image, 11, 6, 1, 1, bark)
	_rect(image, 14, 6, 1, 1, bark)
	_poly(image, [Vector2i(11, 14), Vector2i(15, 16), Vector2i(14, 20), Vector2i(10, 21), Vector2i(8, 17)], Color("#8e5055"))
	_rect(image, 10, 16, 3, 3, Color("#c56d61"))
	_pixel(image, Vector2i(11, 17), straw)
	_line(image, Vector2i(2, 12), Vector2i(4, 14), Color("#cfb577"))
	_line(image, Vector2i(20, 11), Vector2i(21, 13), Color("#cfb577"))
	return image


static func _draw_guard(id: StringName) -> Image:
	var image: Image = _new_image(Vector2i(36, 38))
	var armor := Color("#39415c")
	var rim := Color("#788da1")
	var gold := Color("#c88f4d")
	var bronze := Color("#8a5942")
	var cloak := Color("#582939")
	var red := Color("#c63b45")
	var glint := Color("#ffdb82")
	var alert: bool = id == &"guard_telegraph"
	var hit: bool = id == &"guard_hurt"
	var bob: int = -1 if id == &"guard_idle_1" else 0
	var pose := Vector2i(-2 if hit else 0, 1 if hit else bob)
	# Cloth behind the lamellar skirt. One trailing edge rises with the stride.
	_poly(image, [Vector2i(11, 17), Vector2i(19, 18), Vector2i(17, 28), Vector2i(3, 34), Vector2i(6, 26)], INK)
	_poly(image, [Vector2i(11, 19), Vector2i(16, 22), Vector2i(14, 28), Vector2i(5, 32), Vector2i(8, 26)], cloak)
	_line(image, Vector2i(6, 30), Vector2i(14, 25), red)
	for leg: int in [8, 18]:
		_rect(image, leg, 28, 6, 9, INK)
		_rect(image, leg, 35, 8, 3, INK)
		_rect(image, leg + 1, 31, 4, 3, armor)
		_rect(image, leg + 2, 31, 3, 1, bronze)
		_rect(image, leg + 3, 35, 4, 1, rim)
	_poly(image, [Vector2i(9, 17), Vector2i(21, 16), Vector2i(26, 29), Vector2i(17, 33), Vector2i(6, 30)], INK, pose)
	_poly(image, [Vector2i(10, 17), Vector2i(20, 17), Vector2i(24, 28), Vector2i(17, 31), Vector2i(8, 29)], armor, pose)
	for i: int in 4:
		var y: int = 20 + 2 * i + pose.y
		_rect(image, pose.x + 11, y, 10, 1, INK)
		_rect(image, pose.x + 14, y, 5, 1, bronze if i % 2 == 1 else rim)
	_rect(image, pose.x + 9, 24 + pose.y, 14, 2, cloak)
	_rect(image, pose.x + 15, 23 + pose.y, 3, 4, gold)
	_pixel(image, Vector2i(16, 24) + pose, glint)
	_line(image, Vector2i(10, 29) + pose, Vector2i(16, 31) + pose, gold)
	_line(image, Vector2i(17, 31) + pose, Vector2i(23, 28) + pose, gold)
	_line(image, Vector2i(10, 18) + pose, Vector2i(6, 24) + pose, INK, 5)
	_line(image, Vector2i(10, 18) + pose, Vector2i(6, 24) + pose, armor, 3)
	_line(image, Vector2i(7, 21) + pose, Vector2i(9, 22) + pose, gold)
	# Shadowed face beneath the flared helmet and a crimson plume.
	_poly(image, [Vector2i(7, 9), Vector2i(24, 8), Vector2i(23, 17), Vector2i(19, 20), Vector2i(9, 18)], INK, pose)
	_rect(image, pose.x + 8, 12 + pose.y, 4, 6, armor)
	_rect(image, pose.x + 10, 12 + pose.y, 1, 6, bronze)
	_line(image, Vector2i(14, 13) + pose, Vector2i(17, 14) + pose, glint, 2)
	_line(image, Vector2i(20, 14) + pose, Vector2i(22, 13) + pose, glint)
	_rect(image, pose.x + 14, 16 + pose.y, 7, 2, armor)
	_pixel(image, Vector2i(18, 16) + pose, gold)
	_poly(image, [Vector2i(4, 12), Vector2i(10, 5), Vector2i(17, 3), Vector2i(23, 7), Vector2i(28, 11), Vector2i(24, 13), Vector2i(6, 13)], INK, pose)
	_poly(image, [Vector2i(7, 10), Vector2i(11, 6), Vector2i(17, 4), Vector2i(22, 7), Vector2i(25, 10)], armor, pose)
	_line(image, Vector2i(10, 8) + pose, Vector2i(16, 5) + pose, rim)
	_line(image, Vector2i(5, 11) + pose, Vector2i(26, 11) + pose, gold)
	_rect(image, pose.x + 16, 6 + pose.y, 3, 5, bronze)
	_rect(image, pose.x + 17, 7 + pose.y, 1, 4, glint)
	_line(image, Vector2i(16, 4) + pose, Vector2i(9, 1) + pose, cloak, 3)
	_line(image, Vector2i(14, 2) + pose, Vector2i(6, 1) + pose, red, 2)
	_line(image, Vector2i(6, 2) + pose, Vector2i(2, 5 - bob) + pose, red)
	_rect(image, pose.x + 14, 3 + pose.y, 4, 2, gold)
	var hilt: Vector2i = Vector2i(22, 24) + pose
	var tip: Vector2i = Vector2i(34, 34)
	if alert:
		hilt = Vector2i(24, 20)
		tip = Vector2i(33, 3)
	_line(image, Vector2i(20, 19) + pose, hilt, INK, 5)
	_line(image, Vector2i(20, 19) + pose, hilt, armor, 3)
	var axis := Vector2(tip - hilt).normalized()
	var handle: Vector2i = hilt - Vector2i((axis * 3).round())
	var cross: Vector2i = Vector2i((axis.orthogonal() * 3.0).round())
	_line(image, handle, tip, INK, 4)
	_line(image, hilt, tip, STEEL_EDGE, 2)
	_line(image, hilt, tip - Vector2i(1, 1), glint if alert else Color("#dee0cb"))
	_line(image, hilt + cross, hilt - cross, bronze, 2)
	_line(image, hilt + cross, hilt - cross, gold)
	_pixel(image, hilt, glint)
	return image


static func _draw_wisp(id: StringName) -> Image:
	var image: Image = _new_image(Vector2i(28, 32))
	var alert: bool = id == &"lantern_wisp_telegraph"
	var edge := Color("#285064")
	var bronze := Color("#9a7051")
	var brass := Color("#e5b978")
	var jade := Color("#5cc2ac") if not alert else Color("#f0b462")
	var light := Color("#b2f9ce") if not alert else Color("#ffe7a3")
	var bob := Vector2i(-1 if id == &"lantern_wisp_hurt" else 0, -1 if id == &"lantern_wisp_idle_1" else 0)
	# A spirit flame curls out of the brass vent above the paper body.
	_poly(image, [Vector2i(11, 9), Vector2i(10, 5), Vector2i(13, 1), Vector2i(14, 5),
		Vector2i(18, 2), Vector2i(17, 7), Vector2i(15, 10)], jade, bob)
	_line(image, Vector2i(13, 8) + bob, Vector2i(15, 5) + bob, light)
	_poly(image, [Vector2i(4, 12), Vector2i(14, 8), Vector2i(24, 12), Vector2i(23, 21),
		Vector2i(19, 25), Vector2i(9, 25), Vector2i(5, 21)], INK, bob)
	_poly(image, [Vector2i(5, 13), Vector2i(13, 10), Vector2i(23, 13), Vector2i(22, 21),
		Vector2i(18, 24), Vector2i(10, 24), Vector2i(6, 21)], edge, bob)
	_rect(image, 7 + bob.x, 13 + bob.y, 14, 9, jade)
	_rect(image, 10 + bob.x, 13 + bob.y, 8, 8, light)
	for side: int in [-1, 1]:
		var x: int = 14 + 6 * side
		_line(image, Vector2i(x, 12) + bob, Vector2i(x, 21) + bob, edge)
		_line(image, Vector2i(x, 21) + bob, Vector2i(14 + 4 * side, 24) + bob, brass)
		var wick: Vector2i = Vector2i(14 + 11 * side, 14) + bob
		_line(image, wick, wick + Vector2i(0, 6 - bob.y), bronze)
		_rect(image, wick.x - 1, wick.y + 5, 2, 3, jade)
		_pixel(image, wick + Vector2i(-1, 4), brass)
		_line(image, Vector2i(14 + 4 * side, 15) + bob, Vector2i(14 + 2 * side, 17) + bob, INK, 2)
		_pixel(image, Vector2i(14 + 2 * side, 18) + bob, EMBER_CORE)
	_poly(image, [Vector2i(1, 13), Vector2i(6, 10), Vector2i(11, 8), Vector2i(17, 8),
		Vector2i(27, 13), Vector2i(14, 14)], INK, bob)
	_line(image, Vector2i(4, 12) + bob, Vector2i(12, 9) + bob, bronze)
	_line(image, Vector2i(16, 9) + bob, Vector2i(24, 12) + bob, bronze)
	_rect(image, bob.x + 10, 8 + bob.y, 8, 1, brass)
	_rect(image, bob.x + 4, 12 + bob.y, 20, 1, brass)
	_rect(image, bob.x + 9, 23 + bob.y, 10, 1, brass)
	_rect(image, bob.x + 11, 24 + bob.y, 6, 2, edge)
	_rect(image, bob.x + 13, 26 + bob.y, 2, 4, jade)
	_line(image, Vector2i(14, 28) + bob, Vector2i(11 - bob.y, 31) + bob, light)
	_pixel(image, Vector2i(13, 26) + bob, brass)
	return image


static func _draw_projectile() -> Image:
	var image: Image = _new_image(Vector2i(13, 13))
	_poly(image, [Vector2i(0, 9), Vector2i(4, 5), Vector2i(5, 2), Vector2i(9, 0), Vector2i(12, 3), Vector2i(13, 7), Vector2i(10, 10), Vector2i(6, 12), Vector2i(1, 12)], Color("#3b7484"))
	_poly(image, [Vector2i(2, 9), Vector2i(5, 6), Vector2i(6, 3), Vector2i(9, 2), Vector2i(12, 5), Vector2i(11, 7), Vector2i(8, 10), Vector2i(5, 10)], Color("#7ec5bb"))
	_poly(image, [Vector2i(6, 6), Vector2i(8, 3), Vector2i(10, 3), Vector2i(11, 6), Vector2i(8, 9), Vector2i(5, 9)], Color("#e2f3c2"))
	_pixel(image, Vector2i(9, 4), Color("#fff5d6"))
	return image


static func _draw_arc() -> Image:
	var image: Image = _new_image(Vector2i(48, 28))
	_poly(image, [Vector2i(0, 23), Vector2i(13, 22), Vector2i(25, 17), Vector2i(35, 11), Vector2i(47, 0), Vector2i(46, 8), Vector2i(41, 14), Vector2i(30, 22), Vector2i(17, 26), Vector2i(5, 26)], Color8(255, 107, 85, 118))
	_poly(image, [Vector2i(7, 23), Vector2i(18, 23), Vector2i(34, 16), Vector2i(44, 6), Vector2i(45, 7), Vector2i(40, 14), Vector2i(29, 21), Vector2i(16, 25)], Color8(255, 173, 105, 225))
	_line(image, Vector2i(25, 21), Vector2i(36, 15), Color("#fff098"))
	_line(image, Vector2i(36, 15), Vector2i(44, 7), Color("#fff4b7"))
	_pixel(image, Vector2i(28, 25), Color("#f9a47d"))
	_pixel(image, Vector2i(31, 23), Color("#f9a47d"))
	_pixel(image, Vector2i(39, 20), Color("#f9a47d"))
	_pixel(image, Vector2i(44, 16), Color("#f9a47d"))
	return image


static func _draw_blossom() -> Image:
	var image: Image = _new_image(Vector2i(11, 11))
	for i: int in 5:
		var v: Vector2 = Vector2.from_angle(i * TAU / 5.0 - PI / 2.0)
		var p := Vector2i(5, 5) + Vector2i((v * 3.0).round())
		_rect(image, p.x - 2, p.y - 1, 5, 3, Color("#a61936"))
		_rect(image, p.x - 1, p.y - 2, 3, 5, Color("#a61936"))
		_rect(image, p.x - 1, p.y - 1, 3, 3, Color("#ff3f48"))
		_pixel(image, p - Vector2i(v.round()), Color("#ff9866"))
	_rect(image, 4, 5, 3, 1, EMBER_CORE)
	_rect(image, 5, 4, 1, 3, EMBER_CORE)
	return image


static func _draw_butterfly() -> Image:
	var image: Image = _new_image(Vector2i(9, 7))
	_poly(image, [Vector2i(0, 0), Vector2i(4, 2), Vector2i(5, 2), Vector2i(8, 0), Vector2i(9, 2), Vector2i(7, 4), Vector2i(7, 6), Vector2i(5, 6), Vector2i(4, 5), Vector2i(2, 6), Vector2i(1, 5), Vector2i(2, 4), Vector2i(0, 2)], Color8(225, 200, 190, 205))
	_line(image, Vector2i(4, 2), Vector2i(4, 5), Color("#fff3bb"))
	_pixel(image, Vector2i(2, 2), Color("#f9d3a7"))
	_pixel(image, Vector2i(7, 1), Color("#f9d3a7"))
	return image


static func _draw_icon(id: StringName) -> Image:
	var image: Image = _new_image(Vector2i(24, 24))
	var red := Color("#ed3c36")
	var vermilion := Color("#ff753e")
	var gold := Color("#ffd381")
	var ivory := Color("#fff6cf")
	match id:
		&"umbrella_icon":
			_draw_parasol_icon(image)
		&"spear_icon":
			_line(image, Vector2i(3, 21), Vector2i(16, 8), Color("#9f553b"), 3)
			_line(image, Vector2i(3, 21), Vector2i(16, 8), Color("#23172b"), 2)
			_line(image, Vector2i(3, 20), Vector2i(15, 8), gold)
			_line(image, Vector2i(7, 17), Vector2i(9, 15), red, 2)
			_line(image, Vector2i(2, 22), Vector2i(4, 20), gold, 2)
			_pixel(image, Vector2i(3, 21), red)
			# Black hooked wings, a raised gold bezel and a silk tassel.
			for side: int in 2:
				var bent: Vector2i = Vector2i(9, 5) if side == 0 else Vector2i(18, 14)
				var base: Vector2i = Vector2i(11, 11) if side == 0 else Vector2i(13, 13)
				var end: Vector2i = Vector2i(14, 3) if side == 0 else Vector2i(20, 9)
				_line(image, base, bent, gold, 2)
				_line(image, bent, end, gold)
				_line(image, base, bent, red)
			_poly(image, [Vector2i(11, 9), Vector2i(15, 4), Vector2i(22, 1), Vector2i(19, 8), Vector2i(15, 12)], gold)
			_line(image, Vector2i(13, 10), Vector2i(20, 3), WARM_INK, 2)
			_line(image, Vector2i(15, 8), Vector2i(21, 2), red)
			_line(image, Vector2i(14, 6), Vector2i(21, 1), ivory)
			_rect(image, 12, 8, 4, 4, red)
			_pixel(image, Vector2i(13, 9), ivory)
			_line(image, Vector2i(11, 13), Vector2i(15, 17), vermilion)
			_line(image, Vector2i(15, 17), Vector2i(12, 21), red, 2)
			_pixel(image, Vector2i(15, 16), gold)
		&"dash_icon":
			for side: int in [-1, 1]:
				var wing: Array[Vector2i] = []
				for p: Vector2i in [Vector2i(1, 10), Vector2i(7, 5), Vector2i(10, 4), Vector2i(9, 10), Vector2i(5, 13), Vector2i(7, 16), Vector2i(5, 20), Vector2i(2, 17), Vector2i(1, 13)]:
					wing.append(Vector2i(12 + p.x * side, p.y))
				_poly(image, wing, red)
				_line(image, wing[0], wing[1], gold)
				_line(image, wing[1], wing[2], ivory)
				_line(image, wing[2], wing[3], vermilion)
				_line(image, wing[3], wing[4], gold)
				_line(image, wing[4], wing[6], vermilion)
				_line(image, wing[6], wing[7], gold)
				_line(image, Vector2i(12 + 2 * side, 12), Vector2i(12 + 7 * side, 8), ivory)
				_line(image, Vector2i(12 + 2 * side, 13), Vector2i(12 + 4 * side, 16), gold)
				_line(image, Vector2i(12, 10), Vector2i(12 + 3 * side, 6), gold)
				_pixel(image, Vector2i(12 + side * 9, 14), ivory)
			_line(image, Vector2i(12, 9), Vector2i(12, 16), ivory)
		&"flame_icon":
			_poly(image, [Vector2i(9, 22), Vector2i(4, 19), Vector2i(3, 14), Vector2i(7, 7), Vector2i(7, 12), Vector2i(11, 7), Vector2i(11, 1), Vector2i(17, 7), Vector2i(18, 13), Vector2i(20, 10), Vector2i(21, 16), Vector2i(18, 20), Vector2i(14, 22)], red)
			_poly(image, [Vector2i(10, 22), Vector2i(5, 17), Vector2i(8, 12), Vector2i(9, 14), Vector2i(13, 9), Vector2i(13, 4), Vector2i(16, 8), Vector2i(16, 15), Vector2i(19, 13), Vector2i(17, 19), Vector2i(14, 22)], vermilion)
			_poly(image, [Vector2i(11, 22), Vector2i(7, 17), Vector2i(10, 15), Vector2i(14, 10), Vector2i(14, 16), Vector2i(16, 15), Vector2i(16, 19), Vector2i(13, 22)], gold)
			_poly(image, [Vector2i(9, 19), Vector2i(12, 15), Vector2i(14, 19), Vector2i(12, 22)], ivory)
			_line(image, Vector2i(9, 5), Vector2i(10, 2), gold)
			_pixel(image, Vector2i(19, 6), ivory)
			_pixel(image, Vector2i(4, 9), gold)
	return image
