extends "res://src/art/procedural_pixel_factory.gd"
## Fixed-size ornaments share the same cached diffuse/normal and override pipeline
## as the solid tiles. Local pixel coordinates keep both ends mirrorable.

const WOOD_DARK: Color = Color("#241729")
const WOOD: Color = Color("#5c2a32")
const LACQUER: Color = Color("#953d32")
const COPPER: Color = Color("#b07949")
const BRASS: Color = Color("#e5ae69")
const JADE: Color = Color("#63918d")
const SLATE: Color = Color("#263348")


static func lamp_post() -> CanvasTexture:
	return generated_asset(&"lamp_post", _post)


static func bracket() -> CanvasTexture:
	return generated_asset(&"platform_bracket", _bracket)


static func railing() -> CanvasTexture:
	return generated_asset(&"garden_railing", _rail)


static func tassel() -> CanvasTexture:
	return generated_asset(&"silk_tassel", _tassel)


static func bushes() -> CanvasTexture:
	return generated_asset(&"garden_bushes", _bushes)


static func coping() -> CanvasTexture:
	return generated_asset(&"wall_coping", _coping)


static func _post() -> Image:
	var image: Image = _new_image(Vector2i(44, 96))
	_rect(image, 5, 10, 8, 86, WOOD_DARK)
	_rect(image, 6, 12, 5, 76, WOOD)
	_rect(image, 6, 20, 1, 63, LACQUER)
	_rect(image, 10, 25, 1, 61, Color("#75302d"))
	for y: int in [18, 23, 69, 76]:
		_rect(image, 4, y, 10, 4, WOOD_DARK)
		_rect(image, 5, y, 8, 1, COPPER)
		_rect(image, 5, y + 1, 8, 1, WOOD)
		_pixel(image, Vector2i(6, y), BRASS)
	_line(image, Vector2i(12, 31), Vector2i(27, 16), WOOD_DARK, 4)
	_line(image, Vector2i(12, 31), Vector2i(27, 16), WOOD, 2)
	_line(image, Vector2i(13, 29), Vector2i(24, 18), COPPER)
	_rect(image, 13, 17, 3, 6, LACQUER)
	_rect(image, 13, 17, 8, 3, LACQUER)
	_rect(image, 16, 20, 2, 2, BRASS)
	_rect(image, 2, 11, 39, 6, WOOD_DARK)
	_rect(image, 3, 12, 37, 2, LACQUER)
	_rect(image, 3, 13, 37, 1, WOOD)
	_rect(image, 4, 15, 34, 1, COPPER)
	for x: int in [4, 8, 30, 34, 37]:
		_rect(image, x, 11, 2, 6, WOOD_DARK)
		_rect(image, x, 11, 1, 4, BRASS)
	# Swept eaves and a tiny brass ridge finial.
	for x: int in range(1, 43):
		var u: float = absf(x - 21.0) / 21.0
		var rise: int = roundi(pow(u, 4) * 5.0)
		_rect(image, x, 7 - rise, 1, 5, WOOD_DARK)
		_rect(image, x, 8 - rise, 1, 3, SLATE)
		_pixel(image, Vector2i(x, 7 - rise), JADE)
		if x % 4 == 0:
			_rect(image, x, 8 - rise, 1, 3, Color("#43546b"))
			_pixel(image, Vector2i(x, 10 - rise), COPPER)
	_rect(image, 6, 3, 6, 4, WOOD_DARK)
	_rect(image, 5, 4, 8, 1, COPPER)
	_rect(image, 7, 1, 4, 2, BRASS)
	_pixel(image, Vector2i(8, 0), EMBER_CORE)
	_rect(image, 28, 16, 8, 2, WOOD_DARK)
	_rect(image, 30, 17, 4, 2, BRASS)
	# Three stepped courses of stone anchor the post to the ground.
	for level: int in 3:
		var width: int = 12 + level * 3
		var left: int = 9 - width / 2
		var y: int = 81 + level * 5
		_rect(image, left, y, width, 5, INK)
		_rect(image, left + 1, y + 1, width - 2, 3, SLATE)
		_rect(image, left + 1, y, width - 2, 1, Color("#627077"))
		_rect(image, left + 2, y + 1, 2, 3, Color("#435165"))
	return image


static func _bracket() -> Image:
	var image: Image = _new_image(Vector2i(25, 21))
	_poly(image, [Vector2i(1, 6), Vector2i(25, 6), Vector2i(23, 9), Vector2i(16, 10),
		Vector2i(12, 14), Vector2i(7, 16), Vector2i(4, 13), Vector2i(4, 10)], WOOD_DARK)
	_rect(image, 0, 0, 5, 9, WOOD_DARK)
	_rect(image, 1, 0, 3, 8, COPPER)
	_rect(image, 1, 0, 2, 1, EMBER_CORE)
	_line(image, Vector2i(4, 8), Vector2i(21, 8), LACQUER)
	_line(image, Vector2i(5, 9), Vector2i(12, 9), WOOD)
	_line(image, Vector2i(9, 12), Vector2i(13, 9), BRASS)
	_rect(image, 7, 4, 3, 10, WOOD_DARK)
	_rect(image, 8, 5, 1, 8, LACQUER)
	_rect(image, 6, 12, 5, 2, COPPER)
	_rect(image, 7, 14, 3, 2, BRASS)
	_rect(image, 8, 16, 1, 3, WOOD)
	_pixel(image, Vector2i(8, 18), EMBER_CORE)
	_pixel(image, Vector2i(2, 4), EMBER_CORE)
	return image


static func _rail() -> Image:
	var image: Image = _new_image(Vector2i(48, 27))
	for x: int in range(7, 48, 8):
		_rect(image, x, 11, 2, 16, WOOD_DARK)
		_rect(image, x, 12, 1, 11, WOOD)
	for y: int in [9, 21]:
		_rect(image, 0, y, 48, 5, WOOD_DARK)
		_rect(image, 0, y + 1, 48, 2, WOOD)
		_rect(image, 0, y + 1, 48, 1, Color("#7e4a43"))
	for x: int in [2, 25]:
		_rect(image, x - 2, 4, 6, 23, WOOD_DARK)
		_rect(image, x - 1, 6, 3, 21, WOOD)
		_rect(image, x - 1, 8, 1, 19, LACQUER)
		_rect(image, x - 2, 5, 6, 1, COPPER)
		_rect(image, x - 1, 2, 4, 2, SLATE)
		_rect(image, x, 1, 2, 1, JADE)
		_pixel(image, Vector2i(x, 11), BRASS)
		_rect(image, x - 2, 23, 6, 1, COPPER)
	return image


static func _tassel() -> Image:
	var image: Image = _new_image(Vector2i(5, 15))
	_rect(image, 2, 0, 1, 12, BRASS)
	_rect(image, 1, 3, 3, 3, LACQUER)
	_rect(image, 2, 3, 1, 2, Color("#ff4739"))
	_rect(image, 1, 7, 3, 6, Color("#902036"))
	_rect(image, 1, 7, 1, 7, Color("#da3436"))
	_rect(image, 2, 7, 1, 8, Color("#ee603a"))
	_pixel(image, Vector2i(2, 6), EMBER_CORE)
	return image


static func _coping() -> Image:
	var image: Image = _new_image(Vector2i(24, 12))
	_rect(image, 2, 6, 20, 6, INK)
	_rect(image, 3, 7, 18, 4, SLATE)
	_rect(image, 3, 7, 18, 1, COPPER)
	_rect(image, 0, 3, 24, 4, INK)
	_rect(image, 1, 3, 22, 2, Color("#435568"))
	_rect(image, 1, 3, 22, 1, JADE)
	_rect(image, 4, 1, 16, 2, SLATE)
	_rect(image, 5, 0, 14, 1, Color("#9bad99"))
	return image


static func _bushes() -> Image:
	var image: Image = _new_image(Vector2i(63, 19))
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i: int in 68:
		var root := Vector2i(rng.randi_range(6, 56), 18)
		var height: int = rng.randi_range(2, 15) * (68 - i) / 64 + 2
		var bend: int = rng.randi_range(-10, 10)
		var leaf: Vector2i = root + Vector2i(bend, -height)
		var leaf_color: Color = Color("#142436").lerp(Color("#47715e"), rng.randf() * 0.92)
		_line(image, root, (root + leaf) / 2, leaf_color, 2)
		_line(image, (root + leaf) / 2, leaf, leaf_color)
		if i % 4 == 0:
			_pixel(image, leaf, Color("#80935e"))
		if i % 8 == 2:
			_rect(image, leaf.x - 1, leaf.y, 3, 2, Color("#c5354e"))
			_pixel(image, leaf, Color("#ff9c6a"))
	return image
