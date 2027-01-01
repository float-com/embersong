extends "res://src/art/dungeon_art.gd"
## Dark Oriental pixel architecture, weathered crypt masonry, foreground
## silhouettes, interactive terrain and scroll/reforge craft assets.
## Every surface shares the normal-map generation pipeline via generated_asset().

const CRYPT_DARK := Color("#0a0d1a")
const CRYPT_DEEP := Color("#13182a")
const CRYPT_MID := Color("#1d263e")
const CRYPT_LIGHT := Color("#2c3a57")
const CRYPT_RIM := Color("#465d7c")
const MOSS_DARK := Color("#153035")
const MOSS_MID := Color("#265252")
const MOSS_TIP := Color("#4c7e74")
const TIMBER_DARK := Color("#120b1b")
const TIMBER_MID := Color("#2d1727")
const TIMBER_WARM := Color("#552635")
const BRONZE := Color("#a86d48")
const BRONZE_HI := Color("#e5ae69")
const CRIMSON_HI := Color("#ff5b57")
const NETHER_HI := Color("#b86cff")
const WANGSHENG_HI := Color("#4ef2cf")


static func crypt_wall() -> CanvasTexture:
	return generated_asset(&"m35_crypt_wall", _crypt_wall)


static func stone_pillar() -> CanvasTexture:
	return generated_asset(&"m35_stone_pillar", _stone_pillar)


static func timber_beam() -> CanvasTexture:
	return generated_asset(&"m35_timber_beam", _timber_beam)


static func lattice_window() -> CanvasTexture:
	return generated_asset(&"m35_lattice_window", _lattice_window)


static func wall_sconce() -> CanvasTexture:
	return generated_asset(&"m35_wall_sconce", _wall_sconce)


static func fg_bamboo() -> CanvasTexture:
	return generated_asset(&"m35_fg_bamboo", _fg_bamboo)


static func fg_eaves() -> CanvasTexture:
	return generated_asset(&"m35_fg_eaves", _fg_eaves)


static func terrace_cap() -> CanvasTexture:
	return generated_asset(&"m35_terrace_cap", _terrace_cap)


static func terrace_body() -> CanvasTexture:
	return generated_asset(&"m35_terrace_body", _terrace_body)


static func terrace_arch() -> CanvasTexture:
	return generated_asset(&"m35_terrace_arch", _terrace_arch)


static func slab(cracked: bool = true) -> CanvasTexture:
	return generated_asset(&"m35_slab_cracked" if cracked else &"m35_slab_intact", _slab.bind(cracked))


static func chain_link() -> CanvasTexture:
	return generated_asset(&"m35_chain_link", _chain_link)


static func chain_anchor() -> CanvasTexture:
	return generated_asset(&"m35_chain_anchor", _chain_anchor)


static func weathered_stele() -> CanvasTexture:
	return generated_asset(&"m35_weathered_stele", _weathered_stele)


static func moss_clump() -> CanvasTexture:
	return generated_asset(&"m35_moss_clump", _moss_clump)


static func scroll_pedestal(dual: bool = false) -> CanvasTexture:
	return generated_asset(&"m35_scroll_dual" if dual else &"m35_scroll_tri", _scroll_pedestal.bind(dual))


static func reforge_furnace() -> CanvasTexture:
	return generated_asset(&"m35_reforge_furnace", _reforge_furnace)


static func school_icon(school: int) -> CanvasTexture:
	return generated_asset(StringName("m35_school_%d" % school), _school_icon.bind(school))


static func _crypt_wall() -> Image:
	var img := _new_image(Vector2i(64, 64))
	img.fill(CRYPT_DARK)
	var rows: Array[int] = [0, 16, 32, 48]
	for r_idx: int in rows.size():
		var y: int = rows[r_idx]
		var offset: int = (r_idx % 2) * 16
		var widths: Array[int] = [24, 18, 22]
		if r_idx % 2 != 0:
			widths = [20, 26, 18]
		var cycle: Array[int] = []
		cycle.append_array(widths)
		cycle.append_array(widths)
		var x: int = -offset
		for w: int in cycle:
			if x >= 64:
				break
			var sx: int = maxi(0, x + 1)
			var ex: int = mini(64, x + w - 1)
			if ex > sx + 2:
				var bw: int = ex - sx
				var base: Color = CRYPT_DEEP if (r_idx + x) % 3 == 0 else CRYPT_MID
				_rect(img, sx, y + 1, bw, 14, base)
				_rect(img, sx + 1, y + 1, bw - 2, 2, CRYPT_LIGHT)
				_rect(img, sx + 1, y + 1, maxi(1, bw / 3), 1, CRYPT_RIM)
				_rect(img, sx, y + 13, bw, 2, CRYPT_DARK)
				# Chiseled weather pitting & subtle hairline crack
				var pit_x: int = sx + (bw * 3) / 5
				_pixel(img, Vector2i(pit_x, y + 6), CRYPT_DARK)
				_pixel(img, Vector2i(pit_x + 1, y + 7), CRYPT_DARK)
				if (r_idx == 1 and w == 26) or (r_idx == 3 and w == 18):
					_line(img, Vector2i(sx + 4, y + 2), Vector2i(sx + 8, y + 9), CRYPT_DARK)
					_pixel(img, Vector2i(sx + 5, y + 2), MOSS_MID)
			x += w
	# Carved horizontal stone molding belt with damp moss crevices
	_rect(img, 0, 31, 64, 3, CRYPT_DARK)
	_rect(img, 0, 32, 64, 1, CRYPT_LIGHT)
	for mx: int in [7, 29, 51]:
		_rect(img, mx, 15, 6, 2, MOSS_DARK)
		_rect(img, mx + 1, 16, 4, 2, MOSS_MID)
		_pixel(img, Vector2i(mx + 2, 16), MOSS_TIP)
	for mx: int in [18, 43]:
		_rect(img, mx, 47, 5, 2, MOSS_DARK)
		_rect(img, mx + 1, 48, 3, 1, MOSS_MID)
	return img


static func _stone_pillar() -> Image:
	var img := _new_image(Vector2i(36, 192))
	# Column shaft with recessed flutes
	_rect(img, 6, 18, 24, 158, CRYPT_DARK)
	_rect(img, 8, 18, 20, 158, CRYPT_MID)
	_rect(img, 9, 18, 6, 158, CRYPT_LIGHT)
	_rect(img, 10, 18, 2, 158, CRYPT_RIM)
	_rect(img, 24, 18, 4, 158, CRYPT_DEEP)
	for flute_x: int in [13, 18, 23]:
		_rect(img, flute_x, 22, 1, 150, CRYPT_DARK)
		_rect(img, flute_x + 1, 22, 1, 150, CRYPT_RIM if flute_x < 19 else CRYPT_DEEP)
	# Carved stone block joints & weathering cracks
	for jy: int in [48, 86, 124, 156]:
		_rect(img, 7, jy, 22, 2, CRYPT_DARK)
		_rect(img, 8, jy + 2, 19, 1, CRYPT_RIM)
	# Ornate lacquer & bronze capital at top
	_rect(img, 1, 0, 34, 20, TIMBER_DARK)
	_rect(img, 2, 2, 32, 6, TIMBER_MID)
	_rect(img, 3, 2, 30, 2, TIMBER_WARM)
	_rect(img, 4, 8, 28, 6, BRONZE)
	_rect(img, 4, 8, 28, 2, BRONZE_HI)
	_rect(img, 5, 14, 26, 4, TIMBER_MID)
	for sx: int in [5, 13, 21, 29]:
		_rect(img, sx, 10, 2, 2, TIMBER_DARK)
	# Tattered crimson paper talisman strip nailed near upper shaft
	_rect(img, 15, 38, 6, 26, EBONY)
	_rect(img, 16, 39, 4, 23, CINNABAR)
	_rect(img, 17, 40, 2, 19, GOLD)
	_rect(img, 17, 43, 2, 2, CINNABAR)
	_rect(img, 17, 48, 2, 3, CINNABAR)
	_rect(img, 17, 54, 2, 2, CINNABAR)
	_pixel(img, Vector2i(16, 63), CINNABAR)
	_pixel(img, Vector2i(19, 62), CINNABAR)
	# Stepped stone plinth base
	_rect(img, 3, 174, 30, 7, CRYPT_DARK)
	_rect(img, 4, 175, 28, 4, CRYPT_LIGHT)
	_rect(img, 4, 175, 14, 1, CRYPT_RIM)
	_rect(img, 0, 181, 36, 11, CRYPT_DARK)
	_rect(img, 1, 182, 34, 8, CRYPT_MID)
	_rect(img, 2, 182, 18, 2, CRYPT_LIGHT)
	_rect(img, 3, 189, 8, 2, MOSS_MID)
	_rect(img, 24, 188, 7, 3, MOSS_DARK)
	return img


static func _timber_beam() -> Image:
	var img := _new_image(Vector2i(128, 26))
	_rect(img, 0, 0, 128, 16, TIMBER_DARK)
	_rect(img, 0, 2, 128, 10, TIMBER_MID)
	_rect(img, 0, 3, 128, 3, TIMBER_WARM)
	_rect(img, 0, 12, 128, 2, BRONZE)
	_rect(img, 0, 12, 128, 1, BRONZE_HI)
	# Dougong bracket corbels hanging below beam
	for i: int in 4:
		var bx: int = 12 + i * 32
		_rect(img, bx - 6, 14, 16, 6, TIMBER_DARK)
		_rect(img, bx - 5, 15, 14, 3, TIMBER_WARM)
		_rect(img, bx - 3, 20, 10, 5, TIMBER_DARK)
		_rect(img, bx - 2, 20, 8, 3, BRONZE)
		_rect(img, bx - 1, 20, 6, 1, BRONZE_HI)
		_rect(img, bx + 1, 6, 2, 2, BRONZE_HI)
	return img


static func _lattice_window() -> Image:
	var img := _new_image(Vector2i(56, 84))
	var cx: int = 28
	var cy: int = 34
	# Outer stone arched embrasure
	_ellipse(img, Vector2i(cx, cy), Vector2i(26, 26), CRYPT_DARK)
	_rect(img, 2, cy, 52, 48, CRYPT_DARK)
	_ellipse(img, Vector2i(cx, cy), Vector2i(24, 24), CRYPT_LIGHT)
	_rect(img, 4, cy, 48, 45, CRYPT_MID)
	_rect(img, 3, 77, 50, 5, CRYPT_LIGHT)
	_rect(img, 4, 77, 48, 2, CRYPT_RIM)
	# Moonlit glowing window aperture
	for y: int in range(12, 74):
		var half_w: int = 19
		if y < cy:
			var dy: float = float(cy - y)
			if dy > 19.0:
				continue
			half_w = roundi(sqrt(maxf(0.0, 19.0 * 19.0 - dy * dy)))
		var grad: float = float(y - 12) / 62.0
		var sky: Color = Color("#d8f0ff").lerp(Color("#477199"), grad)
		_rect(img, cx - half_w, y, half_w * 2, 1, sky)
	# Crisp Oriental plum-grid wooden latticework
	for lx: int in [16, 28, 40]:
		_rect(img, lx - 1, 14, 2, 60, TIMBER_DARK)
	for ly: int in [26, 40, 54, 66]:
		_rect(img, 9, ly, 38, 2, TIMBER_DARK)
	_line(img, Vector2i(16, 26), Vector2i(28, 14), TIMBER_DARK, 2)
	_line(img, Vector2i(40, 26), Vector2i(28, 14), TIMBER_DARK, 2)
	_line(img, Vector2i(16, 40), Vector2i(28, 54), TIMBER_DARK, 2)
	_line(img, Vector2i(40, 40), Vector2i(28, 54), TIMBER_DARK, 2)
	_ellipse(img, Vector2i(cx, 34), Vector2i(6, 6), TIMBER_DARK)
	_ellipse(img, Vector2i(cx, 34), Vector2i(4, 4), Color("#b4e3ff"))
	_rect(img, 6, 74, 44, 3, TIMBER_WARM)
	return img


static func _wall_sconce() -> Image:
	var img := _new_image(Vector2i(20, 34))
	# Iron wall plate & curved dragon arm
	_rect(img, 7, 16, 6, 17, TIMBER_DARK)
	_rect(img, 8, 17, 4, 14, BRONZE)
	_rect(img, 9, 18, 2, 11, BRONZE_HI)
	_rect(img, 3, 14, 14, 5, TIMBER_DARK)
	_rect(img, 4, 15, 12, 3, BRONZE)
	_rect(img, 5, 14, 10, 1, BRONZE_HI)
	# Warm flickering brazier flame
	_ellipse(img, Vector2i(10, 10), Vector2i(5, 6), Color("#d63b2f"))
	_ellipse(img, Vector2i(10, 10), Vector2i(3, 5), Color("#ff8a3d"))
	_ellipse(img, Vector2i(10, 11), Vector2i(2, 3), Color("#ffe48c"))
	_rect(img, 9, 4, 2, 3, Color("#ff8a3d"))
	_pixel(img, Vector2i(10, 2), Color("#ffdf82"))
	return img


static func _fg_bamboo() -> Image:
	var img := _new_image(Vector2i(160, 300))
	var ink := Color("#050812")
	var mid := Color("#0b1224")
	var rim := Color("#1c2f4a")
	var stalks: Array[Array] = [
		[18, 8, 11, 298], [40, -10, 7, 260], [134, -14, 10, 298]
	]
	for s: Array in stalks:
		var sx: int = s[0]
		var lean: int = s[1]
		var thick: int = s[2]
		var h: int = s[3]
		for row: int in h:
			var cx: int = sx + roundi(float(row * lean) / h)
			var y: int = 299 - row
			_rect(img, cx, y, thick, 1, ink)
			_rect(img, cx + 1, y, maxi(1, thick - 3), 1, mid)
			_pixel(img, Vector2i(cx + thick - 1, y), rim)
			if row % 44 == 18:
				_rect(img, cx - 1, y, thick + 2, 2, ink)
				_rect(img, cx, y, thick, 1, rim)
				# Sweeping silhouette bamboo leaf sprays near top & bottom only (keep middle lane clear!)
				if y < 96 or y > 248:
					var dir: int = 1 if sx < 80 else -1
					for k: int in 5:
						var bx: int = cx + dir * (10 + k * 9)
						var by: int = y + (k * 4 - 8)
						_line(img, Vector2i(cx, y), Vector2i(bx, by), ink, 3)
						_line(img, Vector2i(cx, y), Vector2i(bx, by - 1), mid, 1)
	# Subtle corner undergrowth tufts at the very bottom foreground edge
	for x: int in range(0, 160, 5):
		var h: int = 10 + (x * 7) % 14
		if x > 56 and x < 116:
			h = 4 + (x % 5)
		_line(img, Vector2i(x, 299), Vector2i(x + ((x % 3) - 1) * 5, 299 - h), ink, 3)
	return img


static func _fg_eaves() -> Image:
	var img := _new_image(Vector2i(144, 88))
	var ink := Color("#050812")
	var mid := Color("#0c1428")
	var rim := Color("#233a57")
	for x: int in 136:
		var u: float = float(x) / 136.0
		var bottom: int = roundi(54.0 * (1.0 - u * 0.72) - pow(u, 3.0) * 14.0)
		if bottom > 0:
			_rect(img, x, 0, 1, bottom, ink)
			if x % 6 < 3 and bottom > 6:
				_rect(img, x, 4, 2, bottom - 7, mid)
			_pixel(img, Vector2i(x, bottom), rim)
			_pixel(img, Vector2i(x, bottom - 1), mid)
	# Upturned decorative eaves tip & hanging dark chime silhouette
	_line(img, Vector2i(124, 6), Vector2i(142, 0), ink, 4)
	_line(img, Vector2i(124, 6), Vector2i(141, 1), rim, 1)
	_rect(img, 126, 8, 1, 22, ink)
	_rect(img, 123, 28, 7, 10, ink)
	_rect(img, 124, 29, 2, 7, mid)
	_rect(img, 125, 39, 3, 18, ink)
	return img


static func _terrace_cap() -> Image:
	var img := _new_image(Vector2i(16, 16))
	_rect(img, 0, 0, 16, 16, CRYPT_DARK)
	_rect(img, 0, 1, 16, 13, CRYPT_MID)
	_rect(img, 0, 1, 16, 3, CRYPT_LIGHT)
	_rect(img, 1, 1, 13, 1, CAP)
	_rect(img, 0, 5, 16, 1, CRYPT_DARK)
	_rect(img, 7, 5, 1, 10, CRYPT_DARK)
	_rect(img, 8, 6, 7, 2, CRYPT_LIGHT)
	_rect(img, 1, 13, 14, 2, CRYPT_DEEP)
	_rect(img, 2, 3, 3, 2, MOSS_MID)
	_pixel(img, Vector2i(3, 3), MOSS_TIP)
	return img


static func _terrace_body() -> Image:
	var img := _new_image(Vector2i(16, 16))
	img.fill(CRYPT_DARK)
	_rect(img, 1, 1, 6, 6, CRYPT_MID)
	_rect(img, 1, 1, 5, 1, CRYPT_RIM)
	_rect(img, 8, 1, 7, 6, CRYPT_LIGHT)
	_rect(img, 8, 1, 6, 1, CAP)
	_rect(img, 1, 8, 10, 7, CRYPT_MID)
	_rect(img, 1, 8, 9, 1, CRYPT_RIM)
	_rect(img, 12, 8, 3, 7, CRYPT_DEEP)
	_rect(img, 1, 1, 1, 14, CRYPT_RIM)
	_pixel(img, Vector2i(5, 11), CRYPT_DARK)
	return img


static func _terrace_arch() -> Image:
	var img := _new_image(Vector2i(48, 48))
	img.fill(CRYPT_DARK)
	# Outer stone masonry frame
	_rect(img, 1, 1, 46, 46, CRYPT_MID)
	_rect(img, 1, 1, 46, 2, CRYPT_LIGHT)
	for row: int in 3:
		_rect(img, 1, 16 * row, 46, 1, CRYPT_DARK)
	# Deep shadowed recessed archway opening
	_ellipse(img, Vector2i(24, 20), Vector2i(14, 14), CRYPT_DARK)
	_rect(img, 10, 20, 28, 28, CRYPT_DARK)
	_ellipse(img, Vector2i(24, 20), Vector2i(12, 12), Color("#070914"))
	_rect(img, 12, 20, 24, 28, Color("#070914"))
	# Highlighted keystone arch voussoirs
	for angle_step: int in 7:
		var a: float = PI + float(angle_step) * (PI / 6.0)
		var p := Vector2i(roundi(24 + cos(a) * 15.0), roundi(20 + sin(a) * 15.0))
		_rect(img, p.x - 1, p.y - 1, 3, 3, CRYPT_RIM)
	return img


static func _slab(cracked: bool) -> Image:
	var img := _new_image(Vector2i(64, 16))
	_rect(img, 0, 0, 64, 16, CRYPT_DARK)
	_rect(img, 1, 1, 62, 14, Color("#2c344d"))
	_rect(img, 1, 1, 62, 3, Color("#4a5d7c"))
	_rect(img, 2, 1, 60, 1, CAP)
	_rect(img, 1, 12, 62, 3, CRYPT_DEEP)
	# Recessed masonry joints framing the slab
	for jx: int in [16, 32, 48]:
		_rect(img, jx, 1, 1, 14, CRYPT_DARK)
	if cracked:
		# Leave real notches in the lip. Deep stepped faults stay legible in grayscale.
		_rect(img, 0, 0, 64, 2, Color("#b8c7c2"))
		for x: int in [10,26,45,55]:
			_rect(img,x-1,0,3,2,Color.TRANSPARENT)
			_line(img,Vector2i(x,2),Vector2i(x+3,6),CRYPT_DARK,3)
			_line(img,Vector2i(x+3,6),Vector2i(x+1,11),CRYPT_DARK,2)
			_line(img,Vector2i(x+1,11),Vector2i(x+4,15),CRYPT_DARK,3)
			_line(img,Vector2i(x-2,2),Vector2i(x+1,6),Color("#afa796"),1)
			_rect(img,x+3,14,3,2,Color.TRANSPARENT)
		# Jagged spiritual stress fissures + pulsing golden-jade ruin rune
		var pts: Array[Vector2i] = [
			Vector2i(10, 2), Vector2i(18, 7), Vector2i(26, 4), Vector2i(32, 11),
			Vector2i(40, 5), Vector2i(49, 10), Vector2i(55, 3)
		]
		for i: int in pts.size() - 1:
			_line(img, pts[i], pts[i + 1], CRYPT_DARK, 3)
			_line(img, pts[i], pts[i + 1], JADE if i % 2 == 0 else GOLD, 1)
		_line(img, Vector2i(32, 11), Vector2i(30, 15), CRYPT_DARK, 2)
		_line(img, Vector2i(32, 11), Vector2i(30, 15), IVORY, 1)
		# Downward chevron slam cue carved cleanly at center
		_line(img, Vector2i(28, 3), Vector2i(32, 7), GOLD, 1)
		_line(img, Vector2i(36, 3), Vector2i(32, 7), GOLD, 1)
		_pixel(img, Vector2i(32, 8), GLOW)
	return img


static func _chain_link() -> Image:
	var img := _new_image(Vector2i(12, 16))
	# Upper front link (oval iron loop)
	_rect(img, 3, 0, 6, 9, EBONY)
	_rect(img, 4, 1, 4, 7, SLATE)
	_rect(img, 5, 2, 2, 5, Color(0, 0, 0, 0))
	_rect(img, 4, 1, 1, 6, BLUE)
	_pixel(img, Vector2i(4, 2), CAP)
	# Lower side-on link interlocking
	_rect(img, 4, 7, 4, 9, EBONY)
	_rect(img, 5, 8, 2, 7, BLUE)
	_pixel(img, Vector2i(5, 9), CAP)
	_pixel(img, Vector2i(6, 13), COPPER)
	return img


static func _chain_anchor() -> Image:
	var img := _new_image(Vector2i(20, 14))
	_rect(img, 2, 0, 16, 6, EBONY)
	_rect(img, 3, 1, 14, 4, BRONZE)
	_rect(img, 4, 1, 12, 1, BRONZE_HI)
	_ellipse(img, Vector2i(10, 9), Vector2i(5, 4), EBONY)
	_ellipse(img, Vector2i(10, 9), Vector2i(4, 3), BRONZE)
	_ellipse(img, Vector2i(10, 9), Vector2i(2, 1), Color(0, 0, 0, 0))
	_pixel(img, Vector2i(8, 7), BRONZE_HI)
	return img


static func _weathered_stele() -> Image:
	var img := _new_image(Vector2i(26, 38))
	_poly(img, [Vector2i(5, 36), Vector2i(3, 10), Vector2i(9, 3), Vector2i(18, 4), Vector2i(22, 12), Vector2i(21, 36)], CRYPT_DARK)
	_poly(img, [Vector2i(6, 35), Vector2i(5, 11), Vector2i(10, 5), Vector2i(17, 6), Vector2i(20, 13), Vector2i(19, 35)], CRYPT_MID)
	_rect(img, 6, 10, 3, 24, CRYPT_LIGHT)
	_rect(img, 10, 6, 7, 2, CRYPT_RIM)
	_line(img, Vector2i(14, 12), Vector2i(19, 19), CRYPT_DARK, 2)
	_rect(img, 10, 14, 4, 1, CRYPT_DARK)
	_rect(img, 10, 18, 5, 1, CRYPT_DARK)
	_rect(img, 11, 22, 3, 1, CRYPT_DARK)
	_rect(img, 4, 32, 9, 4, MOSS_MID)
	_rect(img, 5, 32, 5, 2, MOSS_TIP)
	return img


static func _moss_clump() -> Image:
	var img := _new_image(Vector2i(32, 12))
	_ellipse(img, Vector2i(8, 9), Vector2i(6, 3), CRYPT_DARK)
	_ellipse(img, Vector2i(8, 8), Vector2i(5, 2), CRYPT_MID)
	_ellipse(img, Vector2i(19, 9), Vector2i(8, 3), MOSS_DARK)
	_ellipse(img, Vector2i(18, 8), Vector2i(6, 2), MOSS_MID)
	_rect(img, 15, 6, 5, 1, MOSS_TIP)
	_ellipse(img, Vector2i(27, 10), Vector2i(4, 2), CRYPT_LIGHT)
	return img


static func _scroll_pedestal(dual: bool) -> Image:
	var img := _new_image(Vector2i(34, 46))
	# Carved weathered stone & dark lacquer shrine stand
	_steps(img, 24, 38, 2)
	_rect(img, 12, 29, 10, 10, EBONY)
	_rect(img, 13, 30, 8, 8, WOOD)
	_rect(img, 14, 31, 3, 6, CINNABAR)
	_rect(img, 9, 26, 16, 4, EBONY)
	_rect(img, 10, 26, 14, 2, BRONZE)
	_rect(img, 11, 26, 12, 1, GOLD)
	# Floating antique rolled parchment scroll with crimson-lacquer end caps
	var parchment_dark := Color("#997248")
	var parchment := Color("#d8b67b")
	var parchment_hi := Color("#f2dcb0")
	_rect(img, 8, 9, 18, 14, EBONY)
	_rect(img, 9, 10, 16, 12, parchment_dark)
	_rect(img, 10, 10, 14, 10, parchment)
	_rect(img, 10, 10, 14, 3, parchment_hi)
	# Ornate crimson & gold scroll spindles on left and right
	for rx: int in [5, 25]:
		_rect(img, rx, 7, 4, 18, EBONY)
		_rect(img, rx + 1, 8, 2, 16, CINNABAR)
		_rect(img, rx + 1, 8, 2, 2, GOLD)
		_rect(img, rx + 1, 22, 2, 2, GOLD)
		_pixel(img, Vector2i(rx + 1, 10), PLUM)
	# Luminous calligraphic school bands etched into the antique parchment
	if dual:
		_rect(img, 12, 12, 4, 7, CRIMSON_HI)
		_rect(img, 18, 12, 4, 7, WANGSHENG_HI)
	else:
		_rect(img, 11, 12, 3, 7, CRIMSON_HI)
		_rect(img, 15, 12, 4, 7, NETHER_HI)
		_rect(img, 20, 12, 3, 7, WANGSHENG_HI)
	# Wax plum seal + subtle spirit sparks hovering above scroll
	_rect(img, 15, 14, 4, 4, EBONY)
	_rect(img, 16, 15, 2, 2, GOLD if not dual else JADE)
	_pixel(img, Vector2i(17, 4), GLOW)
	_pixel(img, Vector2i(12, 5), GOLD)
	_pixel(img, Vector2i(22, 5), JADE if dual else NETHER_HI)
	return img


static func _reforge_furnace() -> Image:
	var img := _new_image(Vector2i(56, 54))
	# Stone hearth plinth
	_steps(img, 44, 46, 2)
	# Tripod bronze legs
	for lx: int in [14, 26, 38]:
		_rect(img, lx, 34, 4, 13, EBONY)
		_rect(img, lx + 1, 35, 2, 11, BRONZE)
	# Heavy ancient bronze tripod cauldron body
	_ellipse(img, Vector2i(28, 30), Vector2i(18, 12), EBONY)
	_ellipse(img, Vector2i(28, 30), Vector2i(16, 10), Color("#3b232a"))
	_ellipse(img, Vector2i(28, 29), Vector2i(15, 9), BRONZE)
	_ellipse(img, Vector2i(28, 31), Vector2i(11, 5), Color("#592b2c"))
	# Decorative rim & side ear handles
	_rect(img, 10, 18, 36, 5, EBONY)
	_rect(img, 11, 19, 34, 3, BRONZE)
	_rect(img, 12, 19, 32, 1, BRONZE_HI)
	for side: int in [-1, 1]:
		var hx: int = 28 + side * 20
		_rect(img, hx - 2, 12, 5, 10, EBONY)
		_rect(img, hx - 1, 13, 3, 8, BRONZE_HI)
		_rect(img, hx, 15, 1, 4, EBONY)
	# Molten golden-crimson forge fire roaring from mouth
	_ellipse(img, Vector2i(28, 16), Vector2i(12, 5), Color("#c7302e"))
	_ellipse(img, Vector2i(28, 14), Vector2i(9, 6), Color("#ff6f33"))
	_ellipse(img, Vector2i(28, 13), Vector2i(5, 5), Color("#ffd262"))
	_rect(img, 26, 6, 4, 6, Color("#ff8a3d"))
	_rect(img, 27, 4, 2, 5, Color("#fff5c2"))
	_pixel(img, Vector2i(22, 7), Color("#ffd262"))
	_pixel(img, Vector2i(35, 6), Color("#ff7940"))
	# Carved plum crest on front of cauldron
	_plum(img, Vector2i(28, 31), BRONZE_HI)
	return img


static func _school_icon(school: int) -> Image:
	var img := _new_image(Vector2i(24, 24))
	var tint: Color = CRIMSON_HI if school == 0 else (NETHER_HI if school == 1 else WANGSHENG_HI)
	var deep: Color = Color("#631826") if school == 0 else (Color("#3b1c63") if school == 1 else Color("#165955"))
	# Diamond emblem plate
	_poly(img, [Vector2i(12, 1), Vector2i(23, 12), Vector2i(12, 23), Vector2i(1, 12)], EBONY)
	_poly(img, [Vector2i(12, 3), Vector2i(21, 12), Vector2i(12, 21), Vector2i(3, 12)], deep)
	if school == 0:
		# Crimson Flame-Plum
		_ellipse(img, Vector2i(12, 13), Vector2i(5, 6), tint)
		_ellipse(img, Vector2i(12, 14), Vector2i(3, 4), GOLD)
		_rect(img, 11, 6, 2, 5, tint)
		_rect(img, 11, 12, 2, 4, IVORY)
	elif school == 1:
		# Nether Spectral Butterfly
		_poly(img, [Vector2i(12, 12), Vector2i(5, 7), Vector2i(6, 15)], tint)
		_poly(img, [Vector2i(12, 12), Vector2i(19, 7), Vector2i(18, 15)], tint)
		_rect(img, 11, 8, 2, 9, IVORY)
		_pixel(img, Vector2i(8, 10), Color("#f2d6ff"))
		_pixel(img, Vector2i(15, 10), Color("#f2d6ff"))
	else:
		# Wangsheng Lotus-Shield
		_poly(img, [Vector2i(12, 5), Vector2i(18, 9), Vector2i(16, 16), Vector2i(12, 19), Vector2i(8, 16), Vector2i(6, 9)], tint)
		_poly(img, [Vector2i(12, 7), Vector2i(16, 10), Vector2i(12, 17), Vector2i(8, 10)], deep)
		_rect(img, 11, 9, 2, 6, GLOW)
		_rect(img, 9, 11, 6, 2, GLOW)
	return img
