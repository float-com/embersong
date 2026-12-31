extends RefCounted
## High-detail Liyue ancestral parlor pixel-art stations & architecture for
## Wangsheng Funeral Parlor Hub, each paired with a height-derived normal map.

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


static func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)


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
	var img := _img(52, 54)
	var ink := Color("#1c0e14")
	var wood_dk := Color("#3a1b20")
	var wood := Color("#693132")
	var wood_hi := Color("#9a4d46")
	var gold := Color("#f2be72")
	var gold_hi := Color("#ffe8a6")
	# Carved stepped rosewood base + gold brackets
	_rect(img, 4, 48, 44, 6, ink)
	_rect(img, 5, 49, 42, 4, wood_dk)
	_rect(img, 7, 47, 38, 3, wood_hi)
	_rect(img, 8, 48, 6, 3, gold)
	_rect(img, 38, 48, 6, 3, gold)
	# Twin carved vertical uprights
	for px: int in [8, 40]:
		_rect(img, px - 1, 10, 6, 39, ink)
		_rect(img, px, 11, 4, 37, wood)
		_rect(img, px + 1, 11, 1, 36, wood_hi)
		_rect(img, px, 18, 4, 2, gold)
		_rect(img, px, 35, 4, 2, gold)
	# Swept upturned top lintel + plum medallion finial
	_rect(img, 2, 7, 48, 6, ink)
	_rect(img, 4, 8, 44, 4, wood)
	_rect(img, 6, 8, 40, 2, wood_hi)
	_rect(img, 1, 6, 5, 3, gold)
	_rect(img, 46, 6, 5, 3, gold)
	_rect(img, 22, 5, 8, 7, gold)
	_rect(img, 24, 6, 4, 4, Color("#c92c3e"))
	_px(img, 25, 7, gold_hi)
	# Crossbars
	_rect(img, 12, 22, 28, 3, wood_dk)
	_rect(img, 12, 22, 28, 1, wood_hi)
	_rect(img, 12, 34, 28, 3, wood_dk)
	_rect(img, 12, 34, 28, 1, wood_hi)
	# Mounted Staff of Homa (diagonal crimson pole + fiery spearhead & golden tassel)
	for i: int in 27:
		_rect(img, 11 + i, 42 - i, 2, 2, Color("#c62c34"))
		if i % 5 == 0:
			_px(img, 11 + i, 42 - i, gold)
	_rect(img, 36, 13, 6, 6, Color("#ff6234"))
	_rect(img, 38, 12, 4, 4, Color("#ffc85e"))
	_rect(img, 39, 11, 2, 2, Color("#fff8cc"))
	# Mounted Wangsheng Umbrella on left hook + Crimson Plum Fan on lower right
	_rect(img, 14, 25, 11, 3, Color("#d93848"))
	_rect(img, 16, 23, 7, 2, Color("#f5c47c"))
	_rect(img, 19, 28, 2, 14, Color("#a87b5e"))
	_rect(img, 30, 36, 9, 6, Color("#e44864"))
	_rect(img, 32, 38, 5, 4, gold_hi)
	return img


static func _wardrobe() -> Image:
	var img := _img(54, 58)
	var ink := Color("#1c0d14")
	var lac_dk := Color("#3d1420")
	var lacquer := Color("#742434")
	var lac_hi := Color("#a8384a")
	var screen_bg := Color("#f0ddc0")
	var screen_sh := Color("#d4bc9c")
	var gold := Color("#f2be72")
	var gold_hi := Color("#ffe9aa")
	var mirror := Color("#9ec8e2")
	var mir_hi := Color("#e4f6ff")
	# Ornate pitched cabinet roof & plinth
	_rect(img, 2, 4, 50, 6, ink)
	_rect(img, 4, 5, 46, 4, lacquer)
	_rect(img, 6, 5, 42, 2, lac_hi)
	_rect(img, 2, 4, 4, 3, gold)
	_rect(img, 48, 4, 4, 3, gold)
	_rect(img, 5, 10, 44, 43, ink)
	_rect(img, 6, 11, 42, 41, lacquer)
	_rect(img, 3, 52, 48, 6, ink)
	_rect(img, 4, 53, 46, 4, lac_dk)
	_rect(img, 6, 52, 42, 2, gold)
	# Left painted plum-blossom folding screen (梅花屏风)
	_rect(img, 9, 14, 17, 34, screen_bg)
	_rect(img, 9, 42, 17, 6, screen_sh)
	_frame(img, 9, 14, 17, 34, gold)
	# Ink plum branch + pink-red blossoms painted on screen
	for i: int in 12:
		_px(img, 11 + i, 36 - i, Color("#4a2c2e"))
	for bpos: Vector2i in [Vector2i(13, 30), Vector2i(18, 25), Vector2i(21, 20), Vector2i(15, 22)]:
		_rect(img, bpos.x, bpos.y, 3, 3, Color("#ea4662"))
		_px(img, bpos.x + 1, bpos.y + 1, Color("#ffd4dc"))
	# Right arched bronze mirror with clear specular highlight + vanity drawers
	_rect(img, 29, 14, 16, 23, mirror)
	_frame(img, 29, 14, 16, 23, gold)
	_rect(img, 31, 16, 3, 14, mir_hi)
	_rect(img, 35, 18, 1, 9, mir_hi)
	_rect(img, 29, 39, 16, 9, lac_hi)
	_frame(img, 29, 39, 16, 9, lac_dk)
	_rect(img, 34, 42, 6, 3, gold_hi)
	return img


static func _soul_furnace() -> Image:
	var img := _img(54, 60)
	var ink := Color("#161522")
	var stone_dk := Color("#2a2c3d")
	var stone := Color("#4c5168")
	var stone_hi := Color("#7b829c")
	var bronze := Color("#52586e")
	var br_hi := Color("#8891ab")
	var gold := Color("#f2be72")
	var jade := Color("#6ef7dc")
	var fire := Color("#ff6234")
	# Stepped octagonal altar pedestal
	_rect(img, 4, 52, 46, 8, ink)
	_rect(img, 5, 53, 44, 6, stone_dk)
	_rect(img, 8, 49, 38, 4, stone)
	_rect(img, 10, 48, 34, 2, stone_hi)
	# Ornate bronze tripod legs & carved censer handles
	_rect(img, 11, 39, 6, 11, bronze)
	_rect(img, 37, 39, 6, 11, bronze)
	_rect(img, 12, 40, 2, 9, br_hi)
	_rect(img, 38, 40, 2, 9, br_hi)
	_rect(img, 5, 24, 5, 10, gold)
	_rect(img, 44, 24, 5, 10, gold)
	# Bronze cauldron body with embossed gold rim & taotie band
	_rect(img, 9, 22, 36, 20, ink)
	_rect(img, 10, 23, 34, 18, bronze)
	_rect(img, 12, 24, 30, 3, br_hi)
	_rect(img, 8, 21, 38, 4, gold)
	_rect(img, 11, 37, 32, 2, gold)
	# Blazing spirit-jade soul core grate
	_rect(img, 19, 28, 16, 8, Color("#1b172c"))
	_rect(img, 21, 29, 12, 6, jade)
	_rect(img, 23, 30, 8, 4, Color("#e8fffa"))
	# Layered swirling crimson-gold-jade soul flame plume + floating sparks
	_rect(img, 15, 14, 24, 7, fire)
	_rect(img, 18, 9, 18, 8, Color("#ffa848"))
	_rect(img, 21, 5, 12, 8, jade)
	_rect(img, 24, 2, 6, 6, Color("#eafffb"))
	_rect(img, 12, 8, 2, 2, jade)
	_rect(img, 40, 6, 2, 2, Color("#ffd878"))
	_rect(img, 34, 2, 2, 2, jade)
	return img


static func _archive_wall() -> Image:
	var img := _img(64, 60)
	var ink := Color("#161724")
	var roof := Color("#742836")
	var roof_hi := Color("#a83b4a")
	var slate_dk := Color("#23273a")
	var slate := Color("#3a415b")
	var slate_hi := Color("#626d90")
	var gold := Color("#f4c478")
	var paper := Color("#fff0cc")
	# Grand tiled pavilion eave roof
	_rect(img, 1, 5, 62, 6, ink)
	_rect(img, 3, 6, 58, 4, roof)
	_rect(img, 6, 4, 52, 3, roof_hi)
	_rect(img, 10, 2, 44, 2, gold)
	# Twin red side posts + carved stone stele backdrop
	_rect(img, 5, 11, 54, 43, ink)
	_rect(img, 6, 12, 52, 41, slate)
	_rect(img, 8, 13, 48, 3, slate_hi)
	_rect(img, 4, 53, 56, 7, ink)
	_rect(img, 5, 54, 54, 5, slate_dk)
	_rect(img, 7, 53, 50, 2, slate_hi)
	# 3 inscribed gold-framed Wuwang steles
	for col: int in 3:
		var x: int = 10 + col * 16
		_rect(img, x, 17, 12, 22, Color("#1f2336"))
		_frame(img, x, 17, 12, 22, gold)
		for row: int in 6:
			_rect(img, x + 3, 20 + row * 3, 6, 1, paper)
	# Glowing row of bronze & jade achievement medallions
	for i: int in 6:
		var mx: int = 11 + i * 7
		_rect(img, mx, 43, 5, 5, gold if i % 2 == 0 else Color("#7cf2dc"))
		_px(img, mx + 2, 45, Color("#ffffff"))
	return img


static func _wuwang_gate() -> Image:
	var img := _img(78, 88)
	var ink := Color("#161220")
	var red_dk := Color("#541724")
	var red := Color("#8a2535")
	var red_hi := Color("#c43a49")
	var roof_dk := Color("#1f2438")
	var roof := Color("#36405e")
	var roof_hi := Color("#627298")
	var gold := Color("#f5c274")
	var mist := Color("#3c5e8a")
	var mist_hi := Color("#8ac4f4")
	# Glowing moonlit bamboo portal interior
	_rect(img, 16, 26, 46, 60, Color("#131e36"))
	_rect(img, 20, 30, 38, 54, mist)
	_rect(img, 27, 36, 24, 42, Color(mist_hi, 0.55))
	_rect(img, 33, 42, 12, 30, Color("#c8ecff", 0.40))
	# Twin massive vermilion paifang columns on carved stone plinths
	for cx: int in [11, 59]:
		_rect(img, cx - 2, 80, 12, 8, ink)
		_rect(img, cx - 1, 81, 10, 6, roof_hi)
		_rect(img, cx, 22, 8, 60, ink)
		_rect(img, cx + 1, 23, 6, 58, red)
		_rect(img, cx + 2, 23, 2, 56, red_hi)
		_rect(img, cx + 5, 23, 2, 56, red_dk)
	# Grand double-eaved upturned roof ridges
	_rect(img, 2, 14, 74, 8, ink)
	_rect(img, 4, 15, 70, 6, roof)
	_rect(img, 8, 10, 62, 6, roof_hi)
	_rect(img, 14, 5, 50, 6, roof)
	_rect(img, 0, 11, 8, 4, roof_hi)
	_rect(img, 70, 11, 8, 4, roof_hi)
	_rect(img, 16, 4, 46, 2, gold)
	# Crimson-gold center lintel plaque + twin hanging red talisman strips
	_rect(img, 26, 18, 26, 11, Color("#24121b"))
	_frame(img, 26, 18, 26, 11, gold)
	_rect(img, 30, 22, 18, 3, gold)
	_rect(img, 21, 29, 3, 12, red_hi)
	_rect(img, 54, 29, 3, 12, red_hi)
	return img


static func _courtyard_door() -> Image:
	var img := _img(54, 66)
	var ink := Color("#1a1726")
	var wall := Color("#4c4560")
	var wall_hi := Color("#746b8c")
	var wood := Color("#723134")
	var wood_hi := Color("#a84846")
	var gold := Color("#f2be72")
	var night := Color("#1a2948")
	var bam := Color("#3a6476")
	_rect(img, 2, 4, 50, 62, ink)
	_rect(img, 3, 5, 48, 60, wall)
	_rect(img, 5, 6, 44, 3, wall_hi)
	# Circular moon-gate doorway revealing moonlit courtyard bamboo silhouette!
	var c := Vector2(27.0, 38.0)
	for py: int in range(12, 64):
		for px: int in range(6, 48):
			var d: float = Vector2(px, py).distance_to(c)
			if d <= 18.0:
				var is_bam: bool = (px in [19, 20, 33, 34])
				img.set_pixel(px, py, bam if is_bam else night)
			elif d <= 21.0:
				img.set_pixel(px, py, wood_hi if py < 38 else wood)
	# Hanging red courtyard lantern + plum blossom spray
	_rect(img, 23, 14, 8, 3, gold)
	_rect(img, 25, 17, 4, 8, Color("#f24450"))
	_rect(img, 26, 19, 2, 4, Color("#ffe388"))
	_rect(img, 10, 12, 4, 3, Color("#ff6f84"))
	_rect(img, 14, 15, 3, 3, Color("#ff8a9c"))
	return img


static func _plaque() -> Image:
	var img := _img(88, 26)
	var bg := Color("#2a131c")
	var rim := Color("#f2be72")
	var inner := Color("#9c2d3c")
	_rect(img, 0, 0, 88, 26, bg)
	_frame(img, 0, 0, 88, 26, rim)
	_frame(img, 3, 3, 82, 20, inner)
	return img


static func _pillar() -> Image:
	var img := _img(16, 180)
	var ink := Color("#240d14")
	var red := Color("#6e222f")
	var hi := Color("#a23442")
	var dk := Color("#42141e")
	var gold := Color("#eab66a")
	_rect(img, 0, 0, 16, 180, ink)
	_rect(img, 1, 0, 14, 180, red)
	_rect(img, 3, 0, 3, 180, hi)
	_rect(img, 12, 0, 3, 180, dk)
	_rect(img, 1, 8, 14, 5, gold)
	_rect(img, 1, 162, 14, 18, Color("#4c495e"))
	_rect(img, 2, 160, 12, 3, gold)
	return img
