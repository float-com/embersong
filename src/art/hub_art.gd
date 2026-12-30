extends RefCounted
## Original pixel-art stations and architecture for Wangsheng Funeral Parlor Hub,
## each paired with a height-derived normal map for 2D lighting.

const Pixel = preload("res://src/art/procedural_pixel_factory.gd")

static var _cache: Dictionary[StringName, CanvasTexture] = {}


static func station(id: StringName) -> CanvasTexture:
	if _cache.has(id):
		return _cache[id]
	var tex: CanvasTexture = Pixel.generated_asset(StringName("m3b_hub_" + String(id)), _build_station.bind(id))
	_cache[id] = tex
	return tex


static func _build_station(id: StringName) -> Image:
	match id:
		&"weapon_rack": return _weapon_rack()
		&"wardrobe": return _wardrobe()
		&"soul_furnace": return _soul_furnace()
		&"archive_wall": return _archive_wall()
		&"wuwang_gate": return _wuwang_gate()
		&"courtyard_door": return _courtyard_door()
		&"plaque": return _plaque()
		&"pillar": return _pillar()
		_: return _weapon_rack()


static func _img(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)


static func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for py: int in range(maxi(0, y), mini(img.get_height(), y + h)):
		for px: int in range(maxi(0, x), mini(img.get_width(), x + w)):
			img.set_pixel(px, py, col)


static func _frame(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	_rect(img, x, y, w, 1, col)
	_rect(img, x, y + h - 1, w, 1, col)
	_rect(img, x, y, 1, h, col)
	_rect(img, x + w - 1, y, 1, h, col)


static func _weapon_rack() -> Image:
	var img := _img(44, 48)
	var wood := Color("#4b2626")
	var wood_hi := Color("#743e38")
	var wood_dk := Color("#2c1519")
	var gold := Color("#e8b66c")
	# Base & vertical posts
	_rect(img, 4, 43, 36, 5, wood_dk)
	_rect(img, 6, 42, 32, 2, wood_hi)
	_rect(img, 7, 10, 4, 33, wood)
	_rect(img, 33, 10, 4, 33, wood)
	_rect(img, 8, 10, 1, 32, wood_hi)
	_rect(img, 34, 10, 1, 32, wood_hi)
	# Crossbars + carved top lintel
	_rect(img, 3, 8, 38, 4, wood_dk)
	_rect(img, 5, 9, 34, 2, wood_hi)
	_rect(img, 11, 20, 22, 2, wood_dk)
	_rect(img, 11, 31, 22, 2, wood_dk)
	_rect(img, 20, 7, 4, 5, gold)
	# Mounted miniature Homa spear (diagonal crimson shaft + flame tip)
	for i: int in 24:
		_rect(img, 10 + i, 37 - i, 2, 2, Color("#b52d2f"))
	_rect(img, 33, 11, 4, 4, Color("#ff7940"))
	_rect(img, 34, 10, 2, 2, Color("#ffe388"))
	# Mounted umbrella silhouette on left hook
	_rect(img, 14, 24, 9, 2, Color("#d9404b"))
	_rect(img, 16, 22, 5, 2, Color("#f4c27c"))
	_rect(img, 18, 26, 1, 12, Color("#966c56"))
	return img


static func _wardrobe() -> Image:
	var img := _img(44, 52)
	var lacquer := Color("#5b1e28")
	var lac_hi := Color("#8c2d39")
	var lac_dk := Color("#301019")
	var gold := Color("#f0bd74")
	var mirror := Color("#9ec4da")
	var mir_hi := Color("#d8f0ff")
	# Cabinet body + pitched cornice
	_rect(img, 2, 5, 40, 4, lac_dk)
	_rect(img, 4, 6, 36, 2, lac_hi)
	_rect(img, 5, 9, 34, 39, lacquer)
	_frame(img, 5, 9, 34, 39, lac_dk)
	_rect(img, 3, 47, 38, 5, lac_dk)
	# Left folding screen lattice + right bronze mirror
	_rect(img, 8, 13, 12, 30, Color("#3e1520"))
	_frame(img, 8, 13, 12, 30, gold)
	for y: int in range(17, 41, 6):
		_rect(img, 9, y, 10, 1, Color("#b67b56"))
	_rect(img, 24, 13, 12, 22, mirror)
	_frame(img, 24, 13, 12, 22, gold)
	_rect(img, 26, 15, 2, 12, mir_hi)
	_rect(img, 29, 17, 1, 8, mir_hi)
	# Vanity drawer with gold handles
	_rect(img, 23, 37, 14, 7, lac_hi)
	_rect(img, 28, 40, 4, 2, gold)
	# Plum flower corner ornaments
	_rect(img, 10, 15, 3, 3, Color("#ff6f80"))
	_rect(img, 15, 27, 3, 3, Color("#ff6f80"))
	return img


static func _soul_furnace() -> Image:
	var img := _img(46, 54)
	var bronze := Color("#454859")
	var br_hi := Color("#747b92")
	var br_dk := Color("#232534")
	var gold := Color("#efb96c")
	var jade := Color("#6bf2d6")
	var fire := Color("#ff6f38")
	# Stone pedestal
	_rect(img, 5, 46, 36, 8, br_dk)
	_rect(img, 8, 44, 30, 3, br_hi)
	# Curved cauldron legs & tripod body
	_rect(img, 10, 36, 5, 10, bronze)
	_rect(img, 31, 36, 5, 10, bronze)
	_rect(img, 8, 22, 30, 17, bronze)
	_frame(img, 8, 22, 30, 17, br_dk)
	_rect(img, 10, 24, 26, 3, br_hi)
	_rect(img, 6, 20, 34, 4, gold)
	# Glowing soul core window
	_rect(img, 17, 27, 12, 9, Color("#1b172c"))
	_rect(img, 19, 29, 8, 5, jade)
	_rect(img, 21, 30, 4, 3, Color("#e4fff8"))
	# Rising spirit flame plume above bowl
	_rect(img, 15, 13, 16, 7, fire)
	_rect(img, 18, 8, 10, 9, Color("#ffad4c"))
	_rect(img, 20, 4, 6, 8, jade)
	_rect(img, 22, 2, 2, 5, Color("#e8fff9"))
	return img


static func _archive_wall() -> Image:
	var img := _img(56, 54)
	var slate := Color("#2d3247")
	var slate_hi := Color("#4b5370")
	var slate_dk := Color("#1a1d2c")
	var gold := Color("#f2c174")
	var paper := Color("#f7e3bd")
	# Roof cap & stele slab
	_rect(img, 2, 4, 52, 5, Color("#56212c"))
	_rect(img, 5, 6, 46, 2, Color("#8f3440"))
	_rect(img, 6, 9, 44, 40, slate)
	_frame(img, 6, 9, 44, 40, slate_dk)
	_rect(img, 8, 11, 40, 2, slate_hi)
	_rect(img, 4, 48, 48, 6, slate_dk)
	# 3 inscribed gold poem columns + achievement medallions
	for col: int in 3:
		var x: int = 11 + col * 13
		_rect(img, x, 15, 9, 18, Color("#202438"))
		_frame(img, x, 15, 9, 18, gold)
		for row: int in 5:
			_rect(img, x + 2, 18 + row * 3, 5, 1, paper)
	for i: int in 5:
		var mx: int = 12 + i * 7
		_rect(img, mx, 38, 4, 4, gold if i % 2 == 0 else Color("#8ee8d8"))
	return img


static func _wuwang_gate() -> Image:
	var img := _img(68, 78)
	var red := Color("#74202c")
	var red_hi := Color("#a8313d")
	var roof := Color("#25293e")
	var roof_hi := Color("#475170")
	var gold := Color("#f2bf72")
	var mist := Color("#3f597d")
	var mist_hi := Color("#79a9d6")
	# Cold moonlight portal backing
	_rect(img, 14, 24, 40, 52, Color("#151f36"))
	_rect(img, 18, 28, 32, 46, mist)
	_rect(img, 24, 34, 20, 34, Color(mist_hi, 0.55))
	# Twin vermilion columns
	_rect(img, 10, 20, 7, 58, red)
	_rect(img, 51, 20, 7, 58, red)
	_rect(img, 12, 22, 2, 54, red_hi)
	_rect(img, 53, 22, 2, 54, red_hi)
	# Swept upturned double eaves
	_rect(img, 2, 12, 64, 6, roof)
	_rect(img, 6, 8, 56, 5, roof_hi)
	_rect(img, 12, 4, 44, 5, roof)
	_rect(img, 0, 10, 6, 3, roof_hi)
	_rect(img, 62, 10, 6, 3, roof_hi)
	# Golden ridge & center plaque
	_rect(img, 14, 3, 40, 2, gold)
	_rect(img, 24, 15, 20, 9, Color("#24121b"))
	_frame(img, 24, 15, 20, 9, gold)
	_rect(img, 28, 18, 12, 3, gold)
	return img


static func _courtyard_door() -> Image:
	var img := _img(48, 60)
	var wall := Color("#3b354b")
	var wood := Color("#5c282b")
	var wood_hi := Color("#8d3c3b")
	var gold := Color("#efb970")
	var night := Color("#172038")
	_rect(img, 2, 4, 44, 56, wall)
	_frame(img, 2, 4, 44, 56, Color("#231e30"))
	# Moon-gate circular doorway
	var c := Vector2(24.0, 34.0)
	for py: int in range(10, 58):
		for px: int in range(6, 42):
			var d: float = Vector2(px, py).distance_to(c)
			if d <= 16.0:
				img.set_pixel(px, py, night)
			elif d <= 18.5:
				img.set_pixel(px, py, wood_hi if py < 34 else wood)
	_rect(img, 20, 13, 8, 3, gold)
	_rect(img, 23, 16, 2, 7, Color("#e8424b"))
	return img


static func _plaque() -> Image:
	var img := _img(88, 26)
	var bg := Color("#23111a")
	var rim := Color("#e8b66c")
	var inner := Color("#8c2835")
	_rect(img, 0, 0, 88, 26, bg)
	_frame(img, 0, 0, 88, 26, rim)
	_frame(img, 3, 3, 82, 20, inner)
	# Decorative calligraphic gold strokes for 往 · 生 · 堂
	for idx: int in 3:
		var cx: int = 18 + idx * 24
		_rect(img, cx, 7, 12, 2, rim)
		_rect(img, cx + 5, 7, 2, 12, rim)
		_rect(img, cx + 2, 12, 8, 2, rim)
		_rect(img, cx + 1, 17, 10, 2, rim)
	return img


static func _pillar() -> Image:
	var img := _img(14, 180)
	var red := Color("#541b25")
	var hi := Color("#7d2934")
	var dk := Color("#2d0f17")
	var gold := Color("#d8a35d")
	_rect(img, 0, 0, 14, 180, red)
	_rect(img, 0, 0, 2, 180, dk)
	_rect(img, 12, 0, 2, 180, dk)
	_rect(img, 3, 0, 2, 180, hi)
	_rect(img, 1, 10, 12, 4, gold)
	_rect(img, 1, 166, 12, 14, Color("#3a3748"))
	_rect(img, 2, 164, 10, 2, gold)
	return img
