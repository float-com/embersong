extends RefCounted
## Draw the small parallax planes once on a one-world-pixel grid. The branches
## and lights leave a gap above the middle of the arena for the distant pagoda.

const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const PANORAMA_PATH: String = "res://assets/scenery/moon_pass.png"
const CANOPY_SIZE: Vector2i = Vector2i(1040, 346)
const OFFSET: Vector2i = Vector2i(96, 80)

static var _panorama: Texture2D
static var _plants: Dictionary[int, ImageTexture] = {}
var _image: Image
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func panorama() -> Texture2D:
	if _panorama == null:
		var sky: Image = Pixel.load_image(PANORAMA_PATH)
		if sky == null:
			return null
		# Match the 16px masonry grid at normal camera zoom on all screen sizes.
		sky.resize(744, 310, Image.INTERPOLATE_LANCZOS)
		_panorama = ImageTexture.create_from_image(sky)
	return _panorama


func canopy(plane: int) -> Texture2D:
	if _plants.has(plane):
		return _plants[plane]
	_rng.seed = 14791 + plane * 941
	_image = Image.create_empty(CANOPY_SIZE.x, CANOPY_SIZE.y, false, Image.FORMAT_RGBA8)
	match plane:
		0:
			_bamboo_grove(false)
		1:
			_bamboo_grove(true)
		2:
			_plum_tree(-18, 1)
			_plum_tree(692, -1)
			_plum_tree(887, -1)
	_plants[plane] = ImageTexture.create_from_image(_image)
	return _plants[plane]


func _bamboo_grove(near: bool) -> void:
	var dark: Color = Color("#071628") if near else Color("#133854")
	var base: Color = Color("#102e3d") if near else Color("#17506a")
	var rim: Color = Color("#235051") if near else Color("#287489")
	var roots: Array[int] = [-63, -35, -19, 2, 9, 26, 36, 49, 78, 83, 395, 432, 462, 490, 520, 559, 583, 660, 718, 811, 842, 881]
	if near:
		roots = [-8, 3, 16, 32, 50, 59, 480, 495, 508, 527, 549, 571, 655, 750, 778, 792, 805, 826, 857]
	for x: int in roots:
		var height: int = _rng.randi_range(239, 340)
		if x > 65 and x < 457:
			height = _rng.randi_range(59, 116)
		var lean: int = _rng.randi_range(-48, 55)
		var thick: int = _rng.randi_range(3, 5) if near else _rng.randi_range(1, 3)
		var stalk: Color = dark.lerp(base, _rng.randf_range(0.0, 0.5))
		var joint_spacing: int = _rng.randi_range(25, 37) if near else _rng.randi_range(18, 32)
		for rise: int in height:
			var cx: int = x + roundi(float(rise * lean) / height)
			var y: int = 248 - rise
			_rect(cx, y, thick, 1, stalk)
			_rect(cx, y, 1, 1, base)
			if rise % joint_spacing == 0:
				_rect(cx - 1, y, thick + 2, 2, dark)
				_rect(cx, y, thick, 1, rim)
				if rise > 10 and _rng.randf() < 0.70:
					var direction: int = -1 if _rng.randf() < 0.5 else 1
					_spray(Vector2i(cx, y), direction, _rng.randi_range(16, 39), dark, base, rim)
	# Undergrowth builds a quiet dark band directly behind the actors.
	for x: int in range(-95, 938, 2):
		var ridge: float = cos(x * 0.031) * 3.0 + cos(x * 0.058) * 2.0
		var rise: int = _rng.randi_range(5, 14) + int(ridge)
		if not near:
			rise += 10
		_rect(x, 241 - rise, 2, rise + 1, dark)
		for blade: int in _rng.randi_range(2, 4):
			var tip: Vector2i = Vector2i(x + _rng.randi_range(-12, 12), 241 - rise - _rng.randi_range(0, 12))
			_stroke(Vector2i(x, 246 - rise), tip, 2, 1, dark.lerp(base, _rng.randf() * 0.60))


func _spray(stem: Vector2i, facing: int, length: int, ink: Color, mid: Color, rim: Color) -> void:
	var branch: Vector2i = stem + Vector2i(facing * length, -_rng.randi_range(7, 27))
	var joint: Vector2i = (stem + branch) / 2 + Vector2i(0, -4)
	_stroke(stem, joint, 2, 1, ink)
	_stroke(joint, branch, 1, 1, ink)
	for leaf: int in _rng.randi_range(8, 15):
		var at: Vector2i = Vector2i(Vector2(joint).lerp(Vector2(branch), _rng.randf_range(0.0, 1.25)))
		var tilt: int = _rng.randi_range(-8, 20)
		var tip: Vector2i = at + Vector2i(_rng.randi_range(2, 17) * facing, tilt)
		var center: Vector2i = (at + tip) / 2 - Vector2i(0, _rng.randi_range(0, 4))
		var leaf_color: Color = ink.lerp(mid, _rng.randf())
		_stroke(at, center, 1, 3, leaf_color)
		_stroke(center, tip, 3, 1, leaf_color)
		if _rng.randf() < 0.45:
			_stroke(at, center, 1, 1, mid.lerp(rim, 0.28))


func _plum_tree(x: int, direction: int) -> void:
	var trunk: Array[Vector2i] = [
		Vector2i(x, 244), Vector2i(x - 6 * direction, 181),
		Vector2i(x + 14 * direction, 124), Vector2i(x + 9 * direction, 87),
		Vector2i(x + 39 * direction, 42), Vector2i(x + 56 * direction, -3),
		Vector2i(x + 57 * direction, -65)
	]
	for section: int in range(1, trunk.size()):
		var width: int = 26 - section * 3
		_bark(trunk[section - 1], trunk[section], width, width - 3)
	var fork: Vector2i = trunk[3]
	_bough(fork, Vector2i(64 * direction, -16), 4)
	_bough(trunk[4], Vector2i(59 * direction, -13), 4)
	_bough(trunk[2], Vector2i(41 * direction, -17), 3)
	_bough(trunk[5], Vector2i(-39 * direction, -17), 3)
	_bough(trunk[3], Vector2i(-37 * direction, -19), 3)


func _bark(start: Vector2i, end: Vector2i, size: int, end_size: int) -> void:
	_stroke(start, end, size, end_size, Color("#130f23"))
	if size < 3:
		return
	var edge: Vector2i = Vector2i(0, -size / 3)
	_stroke(start + edge, end + edge / 2, maxi(1, size / 4), 1, Color("#35203a"))
	if size > 6:
		_stroke(start + Vector2i(1, -1), (start + end) / 2, 2, 1, Color("#27192a"))


func _bough(root: Vector2i, step: Vector2i, depth: int) -> void:
	var mid: Vector2i = root + step / 2 + Vector2i(_rng.randi_range(-5, 4), _rng.randi_range(-8, 6))
	var tip: Vector2i = root + step
	_bark(root, mid, maxi(1, depth * 2 - 1), depth)
	_bark(mid, tip, depth, maxi(1, depth - 1))
	if depth > 1:
		var forward: int = signi(step.x)
		var reach: int = maxi(13, absi(step.x) * 2 / 3)
		_bough(tip, Vector2i(forward * reach, _rng.randi_range(-19, 10)), depth - 1)
		_bough(mid, Vector2i(forward * (reach - 6), _rng.randi_range(-26, -10)), depth - 1)
		_bough(tip, Vector2i(forward * (reach - 4), _rng.randi_range(4, 19)), depth - 1)
	else:
		_flowers(tip)
		if _rng.randf() < 0.72:
			_flowers(mid)


func _flowers(center: Vector2i) -> void:
	var palette: Array[Color] = [
		Color("#471e3c"), Color("#752340"), Color("#a02d4f"),
		Color("#cd4260"), Color("#f47279"), Color("#ffb088")
	]
	var hue: int = _rng.randi_range(0, 2)
	for blossom: int in _rng.randi_range(5, 12):
		var x: int = center.x + _rng.randi_range(-9, 10)
		var y: int = center.y + _rng.randi_range(-6, 6)
		var base: int = mini(hue + _rng.randi_range(0, 1), 3)
		_rect(x - 1, y, 4, 2, palette[base])
		_rect(x, y - 1, 2, 4, palette[base])
		_rect(x, y - 1, 1, 2, palette[base + 1])
		_rect(x + 2, y, 1, 1, palette[base + 1])
		if _rng.randf() < 0.47:
			_rect(x + 1, y, 1, 1, palette[base + 2])


func _stroke(a: Vector2i, b: Vector2i, start_width: int, end_width: int, color: Color) -> void:
	var span: Vector2i = (b - a).abs()
	var steps: int = maxi(1, maxi(span.x, span.y))
	for index: int in steps + 1:
		var p: float = float(index) / steps
		var point: Vector2i = Vector2i(Vector2(a).lerp(Vector2(b), p).round())
		var width: int = maxi(1, roundi(lerpf(start_width, end_width, p)))
		_rect(point.x - width / 2, point.y - width / 2, width, width, color)


func _rect(x: int, y: int, w: int, h: int, tint: Color) -> void:
	var area: Rect2i = Rect2i(Vector2i(x, y) + OFFSET, Vector2i(w, h)).intersection(Rect2i(Vector2i.ZERO, CANOPY_SIZE))
	if area.has_area():
		_image.fill_rect(area, tint)
