extends RefCounted
## The hall uses a parallax sky, a gently moving bamboo layer, carved window
## bays and a separate foreground. Only objects in reach take real-time lights.

const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const INK := Color("#1e1321")
const ROSE := Color("#702333")
const RUSSET := Color("#b54c39")
const BRASS := Color("#b66c3e")
const GOLD := Color("#f3bc69")
const SILK := Color("#ffebac")
const JADE := Color("#82fde8")

static var _cache: Dictionary[StringName, CanvasTexture] = {}
static var _decor: Dictionary[StringName, ImageTexture] = {}


static func station(id: StringName) -> CanvasTexture:
	if not _cache.has(id):
		_cache[id] = Pixel.generated_asset(StringName("m4c_hub_" + String(id)), _build_station.bind(id))
	return _cache[id]


static func _build_station(id: StringName) -> Image:
	match id:
		&"weapon_rack": return _weapon_rack()
		&"wardrobe": return _wardrobe()
		&"soul_furnace": return _soul_furnace()
		&"archive_wall": return _archive_wall()
		&"wuwang_gate": return _wuwang_gate()
		&"courtyard_door": return _courtyard_door()
		&"pillar": return _pillar()
		&"plaque": return _plaque()
		_: return _weapon(id)


static func decor(id: StringName) -> ImageTexture:
	if not _decor.has(id):
		var image: Image
		match id:
			&"bamboo": image = _bamboo()
			&"bay": image = _bay()
			&"lamp": image = _lantern()
			&"loft": image = _gallery()
			&"floor": image = _floor()
			&"plum": image = _plum()
		_decor[id] = ImageTexture.create_from_image(image)
	return _decor[id]


static func _img(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)


static func _rect(i: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var box := Rect2i(x, y, w, h).intersection(Rect2i(Vector2i.ZERO, i.get_size()))
	if box.has_area():
		i.fill_rect(box, c)


static func _line(i: Image, x: int, y: int, u: int, v: int, c: Color, w: int = 1) -> void:
	var steps := maxi(1, maxi(absi(u - x), absi(v - y)))
	for s: int in steps + 1:
		var t := float(s) / steps
		_rect(i, roundi(lerpf(x, u, t)), roundi(lerpf(y, v, t)), w, w, c)


static func _oval(i: Image, x: int, y: int, rx: int, ry: int, c: Color) -> void:
	for dy: int in range(-ry, ry + 1):
		var r := roundi(rx * sqrt(1.0 - pow(float(dy) / (ry + 0.35), 2)))
		_rect(i, x - r, y + dy, r * 2 + 1, 1, c)


static func _band(i: Image, x: int, y: int, w: int, colors: Array) -> void:
	for j: int in colors.size():
		_rect(i, x, y + j, w, 1, colors[j])


static func _stud(i: Image, x: int, y: int, r: int, c: Color = GOLD) -> void:
	for dy: int in range(-r, r + 1):
		var a := r - absi(dy)
		_rect(i, x - a, y + dy, 2 * a + 1, 1, c.darkened(0.3 if dy > 0 else 0.0))
	_rect(i, x - 1, y - 1, 2, 1, SILK)


static func _panel(i: Image, x: int, y: int, w: int, h: int, face: Color, rim: Color) -> void:
	_rect(i, x, y, w, h, INK)
	_rect(i, x + 1, y + 1, w - 2, h - 2, rim)
	_rect(i, x + 2, y + 2, w - 4, h - 4, face)
	for dx: int in [3, w - 4]:
		for dy: int in [3, h - 4]:
			_rect(i, x + dx - 1, y + dy - 1, 3, 3, rim)
			_rect(i, x + dx, y + dy, 1, 1, face)


static func _bay() -> Image:
	var i := _img(144, 288)
	# Y origin -48. Cut the moon gate through the lacquered back wall.
	for y: int in 288:
		var t := clampf(1.0 - absf(y - 154.0) / 118.0, 0.0, 1.0)
		_rect(i, 0, y, 144, 1, INK.lerp(Color("#682638"), t))
	for x: int in range(2, 144, 10):
		_rect(i, x, 42, 1, 229, Color("#3e1a2a"))
		_rect(i, x + 1, 42, 1, 229, Color("#522331"))
	for x: int in range(0, 144, 18):
		_rect(i, x, 0, 3, 84, Color("#281623"))
		_rect(i, x, 3, 1, 75, Color("#562334"))
		_panel(i, x, 201, 17, 76, Color("#471b2b"), Color("#794038"))
		_rect(i, x + 7, 210, 2, 56, Color("#56232c"))
	# Octagonal opening with gilded fretwork across corners.
	for y: int in range(-56, 57):
		var w := mini(58, 80 - absi(y))
		for k: int in 5:
			var c: Color = [INK, BRASS, ROSE, INK, Color.TRANSPARENT][k]
			_rect(i, 72 - w + k, 147 + y, 2 * (w - k) + 1, 1, c)
	for d: int in [-1, 1]:
		for m: int in [-1, 1]:
			for k: int in [0, 5, 13]:
				var a := 72 + (51 - k) * d
				var b := 147 + (22 + k) * m
				_line(i, a, 147, a, b, Color("#391e2b"), 2)
				_line(i, a, b, 72 + d * (22 + k), 147 + m * (51 - k), Color("#391e2b"), 2)
				_line(i, 72 + d * (22 + k), 147 + m * (51 - k), 72, 147 + m * (51 - k), Color("#391e2b"), 2)
			_line(i, 72 + d * 57, 147 + m * 40, 72 + d * 41, 147 + m * 56, BRASS)
			_stud(i, 72 + d * 51, 147 + m * 49, 2, BRASS)
			_rect(i, 72 + d * 19, 147 + m * 44, 2, 7, ROSE)
	for y: int in [80, 202, 270]:
		_band(i, 0, y, 144, [INK, BRASS, ROSE, Color("#592134"), INK, Color("#3d1c27")])
	for x: int in range(0, 144, 24):
		_panel(i, x, 57, 24, 21, Color("#431727"), Color("#894034"))
		_line(i, x + 5, 67, x + 12, 61, RUSSET)
		_line(i, x + 12, 61, x + 19, 67, RUSSET)
		_line(i, x + 5, 67, x + 12, 73, RUSSET)
		_line(i, x + 12, 73, x + 19, 67, RUSSET)
		_stud(i, x + 12, 67, 2, BRASS)
	# Window bounce on the lower lip, lanterns at the ends rake the bevel.
	for x: int in 144:
		var light := pow(absf(x-72)/72.0,1.5)
		var copper := Color("#62303b").lerp(Color("#ffab60"),light)
		_rect(i,x,52,1,3,copper.darkened(.4))
		_rect(i,x,52,1,1,copper)
		_rect(i,x,55,1,2,Color("#200f22"))
		_rect(i,x,76,1,2,copper)
		_rect(i,x,78,1,1,copper.lightened(.16))
		_rect(i,x,79,1,5,Color("#251426"))
		_rect(i,x,84,1,1,Color("#607389").lerp(copper,light))
		_rect(i,x,85,1,4,Color("#30172b"))
		if x%24 in [2,21]:
			_rect(i,x,58,1,17,copper)
	_band(i, 0, 50, 144, [INK, BRASS])
	return i


static func _bamboo() -> Image:
	var i := _img(128, 128)
	# The open center keeps the moonlit mountain panorama visible.
	for j: int in 5:
		var c := Color("#173040a6") if j < 3 else Color("#112033dd")
		var x: int = [8, 30, 110, 23, 95][j]
		var tilt: int = [2, -3, 3, 2, 4][j]
		for k: int in 8:
			var y := 128 - 16 * k
			_line(i, x, y, x + tilt, y - 14, c, 2)
			if (j + k) % 3 == 1:
				var d := 1 if x < 55 else -1
				_line(i, x, y, x + 24 * d, y - 8, c)
				for l: int in 5:
					var a := x + d * (6 + l * 4)
					var b := y - 2 - l
					var dy := 11 - l if l % 2 == 0 else -10
					_line(i, a, b, a + d * 9, b + dy, c)
					_line(i, a + d, b, a + d * 6, b + roundi(dy * 0.5), c, 2)
			x += tilt
	return i


static func _pillar() -> Image:
	var i := _img(84, 240)
	_rect(i, 29, 0, 26, 240, INK)
	for x: int in range(31, 53):
		var f := 1.0 - absf(x - 37.0) / 16.0
		_rect(i, x, 0, 1, 234, Color("#431d2b").lerp(Color("#a23732"), f))
	for x: int in [33, 38, 49]:
		_rect(i, x, 42, 1, 132, Color("#c3593a" if x == 33 else "#792330"))
	for y: int in [49, 161, 191, 217]:
		_band(i, 28, y, 28, [INK, BRASS, Color("#632432"), GOLD.darkened(0.32), INK])
	for j: int in 5:
		var w := 39 - j * 5
		_band(i, 42 - w, 10 + j * 7, w * 2, [INK, BRASS, RUSSET, ROSE, Color("#4b1b2a"), Color("#211325"), INK])
		_rect(i,42-w+5,11+j*7,w*2-10,1,Color("#ffb16d").darkened(.30-j*.062))
		for d: int in [-1, 1]:
			_panel(i, 38 + (w - 5) * d, 9 + j * 7, 8, 8, ROSE, BRASS)
			_line(i, 42 + d * (w - 2), 15 + j * 7, 42 + d * 10, 50, Color("#8d3532"), 3)
	for y: int in [60, 127, 169]:
		for d: int in [-1, 1]:
			_line(i, 42, y, 42 + d * 7, y + 10, BRASS)
			_line(i, 42 + d * 7, y + 10, 42, y + 21, BRASS)
		_stud(i, 42, y + 10, 3, BRASS)
	_panel(i, 27, 196, 30, 37, Color("#3f2330"), BRASS)
	_stud(i, 42, 211, 6, BRASS)
	_band(i, 23, 232, 38, [INK, Color("#977060"), Color("#524251"), INK, Color("#796069"), Color("#51404c"), INK, INK])
	return i


static func _lantern() -> Image:
	var i := _img(36, 70)
	_rect(i, 17, 0, 2, 20, INK)
	_stud(i, 18, 7, 2)
	_band(i, 9, 12, 18, [INK, BRASS, GOLD, ROSE])
	for y: int in range(-15, 16):
		var r := mini(15, 22 - absi(y))
		_rect(i, 18 - r, 31 + y, r * 2 + 1, 1, ROSE)
		for x: int in range(-r + 1, r):
			var t := clampf(1.0 - (x * x + y * y) / 322.0, 0.0, 1.0)
			var c := Color("#d03923").lerp(Color("#ffb13c"), minf(t * 1.6, 1.0)).lerp(SILK, pow(t, 3))
			if absi(x) == roundi(r * 0.56) or y % 5 == 0:
				c = c.darkened(0.17)
			_rect(i, 18 + x, 31 + y, 1, 1, c)
	_band(i, 9, 47, 18, [INK, GOLD, BRASS, INK])
	for x: int in [13, 18, 23]:
		var end := 69 if x == 18 else 62
		_rect(i, x - 1, 51, 3, end - 51, ROSE)
		_rect(i, x, 51, 1, end - 50, Color("#ff5431"))
		_stud(i, x, 54, 1)
	_stud(i, 18, 31, 4, Color("#d9692c"))
	_stud(i, 18, 31, 2)
	return i


static func _plaque() -> Image:
	var i := _img(124, 44)
	_panel(i, 0, 4, 124, 36, ROSE, BRASS)
	_panel(i, 6, 1, 112, 42, Color("#321b27"), GOLD)
	_panel(i, 10, 4, 104, 36, Color("#241624"), BRASS)
	for x: int in [6, 118]:
		_stud(i, x, 22, 5, BRASS)
		_stud(i, x, 22, 2)
	for d: int in [-1, 1]:
		for x: int in [19, 105]:
			_line(i, x, 22, x - 4, 22 + 8 * d, BRASS)
			_line(i, x, 22, x + 4, 22 + 8 * d, BRASS)
	_stud(i, 62, 3, 3)
	_stud(i, 62, 40, 3)
	return i


static func _gallery() -> Image:
	var i := _img(248, 29)
	_rect(i, 5, 2, 238, 10, INK)
	for x: int in range(9, 240, 12):
		_panel(i, x, 3, 12, 9, Color("#5d2330"), BRASS)
	_band(i, 0, 0, 248, [GOLD, RUSSET, ROSE, INK])
	_band(i, 2, 11, 244, [INK, ROSE, BRASS, INK, Color("#241323"), INK, Color("#130e1caa")])
	for x: int in 248:
		var beam := clampf(1.0-absf(x-124)*.011,0,1)
		_rect(i,x,0,1,1,GOLD.lerp(SILK,beam))
		if x%12==3 and x>10 and x<237:
			_rect(i,x,4,1,5,Color("#db8150"))
			_rect(i,x+7,4,2,6,Color("#361527"))
	for d: int in [-1, 1]:
		for k: int in 3:
			var x := 124 + d * 107
			_band(i, x - 15 + 4 * k, 14 + 4 * k, 30 - 8 * k, [INK, BRASS, ROSE, INK])
	return i


static func _floor() -> Image:
	var i := _img(960, 64)
	var rng := RandomNumberGenerator.new()
	rng.seed = 74
	for y: int in 64:
		var t := clampf(y / 42.0, 0.0, 1.0)
		_rect(i, 0, y, 960, 1, Color("#775054").lerp(Color("#211929"), t))
		for x: int in range(48, 810, 144):
			var r := rng.randi_range(6, 48) + y
			var a := (1.0 - t) * rng.randf_range(0.12, 0.48)
			var col := i.get_pixel(x, y).lerp(Color("#ffad59"), a)
			_rect(i, x - r, y, r * 2, 1, col)
		for j: int in 48:
			var x := rng.randi_range(0, 955)
			var tint := GOLD if j % 3 == 0 else INK
			_rect(i, x, y, rng.randi_range(3, 18), 1, i.get_pixel(x, y).lerp(tint, rng.randf_range(0.04, 0.20)))
	var top := 1
	for bottom: int in [8, 18, 32, 50]:
		for x: int in range((bottom % 3) * 22, 960, 68):
			_line(i, x, top, x + roundi((x - 480) * 0.016), bottom, Color("#372334"))
		_band(i, 0, bottom, 960, [Color("#211824"), Color("#664144").darkened(bottom * 0.01)])
		top = bottom + 2
	_band(i, 0, 0, 960, [Color("#efb678"), Color("#976044")])
	return i

static func _plum() -> Image:
	var i := _img(96, 68)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	_line(i, 12, 67, 22, 30, INK, 4)
	_line(i, 22, 30, 56, 21, INK, 3)
	_line(i, 56, 21, 79, 5, INK, 2)
	for j: int in 12:
		var a := Vector2i(17 + j * 5, 38 - j * 2)
		var b := a + Vector2i(rng.randi_range(-16, 28), rng.randi_range(-20, -7))
		_line(i, a.x, a.y, b.x, b.y, Color("#461e2a"))
		for k: int in 5:
			var p := b + Vector2i(rng.randi_range(-6, 6), rng.randi_range(-5, 5))
			_oval(i, p.x, p.y, 2, 2, Color("#ca3643") if k < 3 else Color("#ed7866"))
			_rect(i, p.x, p.y, 1, 1, GOLD)
	return i


static func _wardrobe() -> Image:
	var i := _img(120, 78)
	# Silk folding screen and ink-painted plum bough.
	for j: int in 3:
		var y := 19 + absi(j - 1) * 4
		_panel(i, j * 15, y, 16, 77 - y, Color("#9a543e"), BRASS)
		_rect(i, j * 15 + 3, y + 4, 10, 64 - y, Color("#eab579") if j == 1 else Color("#c18c68"))
	var plum := _plum()
	plum.resize(44, 36, Image.INTERPOLATE_NEAREST)
	i.blend_rect(plum, Rect2i(0, 0, 44, 36), Vector2i(0, 26))
	_panel(i, 39, 7, 54, 67, Color("#401626"), RUSSET)
	_panel(i, 43, 12, 46, 53, INK, BRASS)
	_band(i, 35, 3, 62, [INK, GOLD, ROSE, RUSSET, BRASS, INK])
	_band(i, 41, 0, 50, [INK, RUSSET, BRASS])
	_band(i, 35, 69, 62, [INK, RUSSET, BRASS, ROSE, INK])
	for d: int in [-1, 1]:
		# Open doors, pierced brass fittings and an embroidered hanging robe.
		var x := 59 + d * 28
		_panel(i, x, 10, 14, 59, ROSE, GOLD)
		_panel(i, x + 2, 13, 10, 47, Color("#952e2b"), BRASS)
		_stud(i, x + 7, 35, 3)
		_rect(i, x + 3, 73, 7, 5, INK)
		_rect(i, x + 4, 74, 5, 3, ROSE)
		_rect(i, 65 + d * 12, 14, 2, 7, BRASS)
		_line(i, 65, 19, 65 + d * 10, 22, GOLD)
		_line(i, 65 + d * 7, 24, 65 + d * 12, 47, RUSSET, 4)
		_line(i, 65 + d * 7, 24, 65 + d * 13, 45, Color("#ef5950"), 2)
		_line(i, 64 + d * 11, 46, 69 + d * 11, 46, GOLD)
	for y: int in range(22, 60):
		var r := mini(11, 6 + absi(y - 36) / 4)
		_rect(i, 66 - r, y, r * 2, 1, Color("#c42439"))
		_rect(i, 63, y, 4, 1, Color("#ee4446"))
		_rect(i, 68, y, 2, 1, Color("#7a1834"))
	_line(i, 60, 22, 70, 32, SILK, 2)
	_line(i, 72, 22, 60, 34, GOLD, 2)
	_band(i, 59, 34, 14, [INK, BRASS, GOLD, INK])
	_stud(i, 66, 36, 2)
	_band(i, 55, 58, 22, [GOLD, RUSSET])
	for x: int in [59, 66, 73]:
		_stud(i, x, 54, 1)
	# Bronze mirror on a lacquered dressing chest.
	_panel(i, 88, 59, 29, 18, ROSE, BRASS)
	_band(i, 86, 57, 33, [INK, GOLD, ROSE, INK])
	_stud(i, 103, 66, 2)
	_rect(i, 101, 48, 4, 9, BRASS)
	for r: int in [13, 12, 10, 9]:
		var c: Color = {13:INK, 12:GOLD, 10:BRASS, 9:Color("#7fa8ae")}[r]
		_oval(i, 103, 42, r, r + 1, c)
	_line(i, 96, 44, 105, 34, Color("#daeee0"), 2)
	_line(i, 98, 47, 108, 36, Color("#b8d7cc"))
	return i


static func _weapon_rack() -> Image:
	var i := _img(116, 66)
	for x: int in [8, 100]:
		_rect(i, x, 4, 8, 57, INK)
		_rect(i, x + 1, 4, 5, 56, ROSE)
		_rect(i, x + 1, 5, 1, 55, RUSSET)
		_stud(i, x + 4, 5, 4, BRASS)
		_panel(i, x - 5, 57, 18, 9, ROSE, BRASS)
	for y: int in [14, 32, 49]:
		_band(i, 3, y, 110, [INK, RUSSET, ROSE, Color("#552232"), BRASS, INK])
		for x: int in [12, 104]:
			_stud(i, x, y + 2, 2)
		for x: int in range(23, 102, 14):
			_rect(i, x - 3, y - 3, 6, 4, INK)
			_rect(i, x - 2, y - 3, 4, 2, BRASS)
	_panel(i, 14, 55, 88, 8, Color("#571a29"), BRASS)
	_stud(i, 58, 58, 4)
	return i


static func _weapon(id: StringName) -> Image:
	var i := _img(18, 56)
	var hi := Color("#bcd9e2")
	_rect(i, 7, 10, 4, 46, INK)
	_rect(i, 8, 10, 2, 44, RUSSET)
	_rect(i, 8, 16, 1, 37, BRASS)
	for y: int in [17, 20, 49, 53]:
		_rect(i, 7, y, 4, 1, GOLD)
	match id:
		Weapons.MAIN_ID, Weapons.BANE:
			var c := Color("#ff532b") if id == Weapons.MAIN_ID else Color("#80e1d7")
			for d: int in [-1, 1]:
				_line(i, 8, 1, 8 + 3 * d, 10, c, 2)
				_line(i, 8, 17, 8 + 6 * d, 10, c, 2)
				_line(i, 8 + 6 * d, 10, 8 + d * 5, 6, c)
			_line(i, 8, 3, 8, 14, SILK, 2)
			_stud(i, 9, 13, 2, GOLD)
		Weapons.SCYTHE:
			_line(i, 16, 11, 7, 4, hi, 3)
			_line(i, 7, 4, 2, 7, hi, 2)
			_line(i, 2, 7, 0, 18, hi)
			_stud(i, 9, 6, 3, BRASS)
		Weapons.BLADES:
			for d: int in [-1, 1]:
				_line(i, 8 - d * 5, 16, 8 + d * 6, 45, hi, 2)
				_line(i, 8 - d * 6, 15, 8 - d * 5, 21, GOLD, 2)
				_line(i, 6 - d * 5, 21, 10 - d * 5, 21, GOLD)
		Weapons.FAN:
			for x: int in range(-8, 9):
				_line(i, 9, 29, 9 + x, 10 + absi(x) / 3, GOLD if x % 4 == 0 else RUSSET)
		Weapons.OFF_ID:
			_rect(i, 8, 2, 2, 13, GOLD)
			for y: int in range(8, 40):
				var r := 2 + (y - 8) / 6
				_rect(i, 9 - r, y, r * 2, 1, ROSE)
				_rect(i, 10 - r, y, r, 1, Color("#e14343"))
				_rect(i, 10, y, 2, 1, RUSSET)
			_band(i, 2, 39, 14, [GOLD, ROSE])
			_band(i, 5, 16, 8, [BRASS, GOLD])
	return i


static func _soul_furnace() -> Image:
	var i := _img(94, 72)
	var bronze := Color("#326460")
	var oxidized := Color("#6eb2a0")
	for d: int in [-1, 0, 1]:
		var x := 46 + 17 * d
		_line(i, x - 3, 52, x + 5 * d - 3, 65, INK, 7)
		_line(i, x - 2, 52, x + 5 * d - 2, 65, bronze, 5)
		_line(i, x - 1, 52, x + 5 * d - 1, 65, GOLD)
		_band(i, x + 5 * d - 5, 68, 11, [INK, BRASS, GOLD, INK])
		if d != 0:
			x = 46 + d * 30
			_oval(i, x, 36, 12, 14, INK)
			_oval(i, x, 36, 11, 13, BRASS)
			_oval(i, x, 36, 10, 11, bronze)
			_oval(i, x, 36, 7, 9, Color.TRANSPARENT)
			_stud(i, x + d * 7, 26, 3)
			_line(i, x + d * 7, 26, x + d * 10, 14, GOLD)
	for r: int in [29, 28, 26]:
		var c: Color = {29:INK, 28:BRASS, 26:bronze}[r]
		_oval(i, 46, 43, r, r - 11, c)
	_oval(i, 40, 41, 19, 12, oxidized)
	_oval(i, 50, 45, 22, 12, bronze)
	_band(i, 22, 49, 49, [INK, BRASS, GOLD, bronze])
	_band(i, 16, 34, 61, [INK, GOLD, BRASS, INK, oxidized])
	_oval(i, 46, 32, 29, 5, GOLD)
	_oval(i, 46, 32, 27, 4, bronze)
	_oval(i, 46, 32, 24, 3, JADE)
	for d: int in [-1, 1]:
		for j: int in 3:
			var x := 46 + d * (10 + j * 6)
			_oval(i, x, 43, 4, 5, INK)
			_line(i, x + d, 40, x - 2 * d, 45, GOLD)
	_stud(i, 46, 44, 10, INK)
	_stud(i, 46, 44, 8, BRASS)
	_stud(i, 46, 44, 6, bronze.darkened(0.5))
	_stud(i, 46, 44, 4, JADE)
	return i


static func _archive_wall() -> Image:
	var i := _img(124, 77)
	for d: int in [-1, 1]:
		var x := 62 + d * 47
		_rect(i, x - 9, 11, 19, 50, ROSE)
		_rect(i, x - 7, 13, 15, 45, Color("#e3b171"))
		_band(i, x - 13, 8, 27, [INK, BRASS, GOLD, INK])
		_band(i, x - 12, 60, 25, [INK, GOLD, BRASS, INK])
		for k: int in 8:
			_rect(i, x - 2, 20 + 4 * k, 5, 1, ROSE)
			_rect(i, x - (k % 3), 19 + 4 * k, 1, 4, ROSE)
	for d: int in [-1, 0, 1]:
		var x := 62 + d * 24
		var y := 8 + absi(d) * 13
		_panel(i, x - 12, y, 25, 71 - y, Color("#63747c"), Color("#adc2bd"))
		_panel(i, x - 9, y + 6, 19, 60 - y, Color("#243644"), Color("#9a8867"))
		_band(i, x - 13, y, 27, [INK, Color("#aec8c5"), Color("#586a72"), INK])
		_stud(i, x, y, 5, BRASS)
		for k: int in 6:
			var cy := y + 12 + k * 5
			_rect(i, x - 5, cy, 11, 1, Color("#6b6d63"))
			_rect(i, x - 3 + k % 3, cy - 1, 1, 3, Color("#6b6d63"))
	_panel(i, 20, 67, 84, 7, Color("#405164"), BRASS)
	_band(i, 15, 73, 94, [INK, Color("#92a1a4"), Color("#4a4c5c"), INK])
	return i


static func _courtyard_door() -> Image:
	var i := _img(106, 76)
	_oval(i, 54, 72, 45, 3, INK)
	for d: int in [-1, 1]:
		_line(i, 51, 48, 46 + d * 21, 66, INK, 9)
		_line(i, 53, 48, 48 + d * 21, 66, BRASS, 5)
		_line(i, 52, 24, 51 + d * 28, 17, INK, 8)
		_line(i, 53, 25, 52 + d * 28, 18, BRASS, 5)
		_line(i, 53, 25, 52 + d * 28, 18, GOLD)
		_panel(i, 51 + d * 24, 17, 6, 10, Color("#353541"), Color("#748087"))
	_panel(i, 43, 3, 22, 70, BRASS, ROSE)
	_rect(i, 47, 4, 4, 65, Color("#da8550"))
	_rect(i, 57, 4, 4, 64, Color("#824432"))
	_oval(i, 54, 4, 10, 3, GOLD)
	for y: int in [6, 48, 61]:
		_band(i, 42, y, 24, [INK, Color("#89939c"), Color("#44455a"), Color("#3a3848"), INK])
		for x: int in [46, 55, 62]:
			_rect(i, x, y + 2, 1, 1, SILK)
	for y: int in range(21, 46, 3):
		_band(i, 41, y, 26, [GOLD, BRASS, Color("#6a3125")])
		for x: int in range(43 + y % 2, 65, 5):
			_line(i, x, y + 2, x + 2, y, Color("#975033"))
	_oval(i, 58, 32, 9, 9, ROSE)
	_oval(i, 58, 32, 7, 7, SILK)
	_oval(i, 58, 32, 5, 5, Color("#b42e28"))
	_oval(i, 58, 32, 2, 2, SILK)
	_line(i, 23, 36, 53, 42, INK, 6)
	_line(i, 24, 37, 53, 43, BRASS, 3)
	for j: int in 18:
		var x := (j * 17) % 104
		var y := 70 + j % 5
		_line(i, x, y, x + 5, y - 2, RUSSET if j % 3 == 0 else GOLD, 2)
	return i


static func _wuwang_gate() -> Image:
	var i := _img(148, 128)
	var stone := Color("#4c5367")
	var rim := Color("#a8b6bc")
	for d: int in [-1, 1]:
		var x := 74 + d * 39
		_panel(i, x - 8, 28, 17, 95, stone, rim)
		_rect(i, x - 4, 32, 3, 84, Color("#728294"))
		for y: int in [53, 98, 109]:
			_panel(i, x - 11, y, 23, 8, stone, rim)
			_stud(i, x, y + 4, 3, BRASS)
		_panel(i, x - 15, 114, 31, 12, stone, rim)
		_band(i, x - 18, 123, 37, [INK, rim, stone, stone, INK])
		x += d * 20
		_rect(i, x - 2, 37, 4, 91, INK)
		_rect(i, x - 1, 37, 1, 88, BRASS)
		for y: int in 51:
			var dx := roundi(sin(float(y) * 0.13) * 2.0)
			var w := mini(9, 51 - y)
			_rect(i, x - w + dx, 49 + y, w * 2, 1, ROSE)
			_rect(i, x - w + dx + 2, 49 + y, w, 1, Color("#d83232"))
			_rect(i, x - w + dx, 49 + y, 1, 1, GOLD)
		_line(i, x, 56, x, 89, GOLD)
		_stud(i, x, 68, 6, GOLD)
		_stud(i, x, 68, 4, ROSE)
		_band(i, x - 12, 45, 25, [INK, GOLD, BRASS, INK])
	_panel(i, 23, 33, 102, 19, ROSE, BRASS)
	for x: int in range(30, 127, 9):
		_stud(i, x, 42, 2)
	for d: int in [-1, 0, 1]:
		var x := 74 + 47 * d
		var y := 18 + 15 * absi(d)
		var width := 43 if d == 0 else 26
		for u: int in range(-width, width + 1):
			var bend := roundi(12 * pow(absf(float(u)) / width, 4.0))
			var h := y - bend
			_rect(i, x + u, h - 10, 1, 21, INK)
			_rect(i, x + u, h - 9, 1, 14, stone if u % 4 != 0 else rim)
			_rect(i, x + u, h - 10, 1, 2, BRASS)
			_rect(i, x + u, h + 5, 1, 2, rim)
			_rect(i, x + u, h + 9, 1, 1, GOLD)
	_panel(i, 55, 27, 38, 29, INK, BRASS)
	_stud(i, 74, 41, 11, BRASS)
	_stud(i, 74, 41, 8, ROSE)
	return i
