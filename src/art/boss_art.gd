extends RefCounted
## Original 80x80 pixel-art sprites + height-derived normal maps for the 2-phase
## Boss "Wuwang Shadow" (无妄煞影): broken oni-masked heavy armor, katana, and
## tattered dark crimson cape across 9 distinct combat silhouettes, plus arena landmarks.

const Pixel = preload("res://src/art/procedural_pixel_factory.gd")

const POSE_IDLE_0: int = 0
const POSE_IDLE_1: int = 1
const POSE_IAI_WINDUP: int = 2
const POSE_IAI_SLASH: int = 3
const POSE_LEAP: int = 4
const POSE_CHARGE: int = 5
const POSE_KNEEL: int = 6
const POSE_ENRAGE: int = 7
const POSE_DISSOLVE: int = 8

static var _frames: Array[CanvasTexture] = []
static var _gate_tex: CanvasTexture
static var _banner_tex: CanvasTexture


static func frame(pose: int) -> CanvasTexture:
	if _frames.is_empty():
		for i: int in 9:
			_frames.append(Pixel.generated_asset(StringName("m3b_boss_pose_%d" % i), _draw_pose.bind(i)))
	return _frames[clampi(pose, 0, _frames.size() - 1)]


static func ruined_gate() -> CanvasTexture:
	if _gate_tex != null:
		return _gate_tex
	_gate_tex = Pixel.generated_asset(&"m3b_boss_gate", _draw_ruined_gate)
	return _gate_tex


static func _draw_ruined_gate() -> Image:
	var img := Image.create_empty(144, 128, false, Image.FORMAT_RGBA8)
	var stone := Color("#463f5a")
	var stone_hi := Color("#766c8e")
	var stone_dk := Color("#231e32")
	var red := Color("#a82c3e")
	var gold := Color("#efb96e")
	# Twin weathered gate pillars (right one partially cracked)
	_rect(img, 18, 28, 16, 100, stone)
	_rect(img, 20, 30, 3, 96, stone_hi)
	_rect(img, 110, 34, 16, 94, stone)
	_rect(img, 112, 36, 3, 90, stone_hi)
	# Swept broken lintel roof
	_rect(img, 4, 18, 136, 12, stone_dk)
	_rect(img, 10, 12, 124, 8, stone)
	_rect(img, 18, 8, 96, 6, stone_hi)
	_rect(img, 104, 10, 14, 12, Color(0, 0, 0, 0)) # Cracked notch
	# Crimson crossbeam + weathered gold brackets
	_rect(img, 16, 34, 112, 8, red)
	_rect(img, 58, 28, 28, 16, stone_dk)
	_rect(img, 60, 30, 24, 12, Color("#3a1622"))
	_rect(img, 63, 33, 18, 2, gold)
	_rect(img, 66, 37, 12, 2, gold)
	return img


static func tattered_banner() -> CanvasTexture:
	if _banner_tex != null:
		return _banner_tex
	_banner_tex = Pixel.generated_asset(&"m3b_boss_banner", _draw_tattered_banner)
	return _banner_tex


static func _draw_tattered_banner() -> Image:
	var img := Image.create_empty(28, 72, false, Image.FORMAT_RGBA8)
	var pole := Color("#463844")
	var cloth := Color("#6b1b29")
	var cloth_hi := Color("#9c2738")
	var gold := Color("#d49b5d")
	_rect(img, 12, 2, 3, 70, pole)
	_rect(img, 4, 8, 20, 3, gold)
	_rect(img, 6, 11, 16, 38, cloth)
	_rect(img, 8, 13, 3, 32, cloth_hi)
	_rect(img, 11, 18, 6, 2, gold)
	_rect(img, 13, 22, 2, 10, gold)
	# Tattered jagged bottom strips
	_rect(img, 6, 49, 4, 10, cloth)
	_rect(img, 12, 49, 5, 14, cloth)
	_rect(img, 19, 49, 3, 7, cloth)
	return img


static func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for py: int in range(maxi(0, y), mini(img.get_height(), y + h)):
		for px: int in range(maxi(0, x), mini(img.get_width(), x + w)):
			img.set_pixel(px, py, col)


static func _line(img: Image, a: Vector2i, b: Vector2i, col: Color, thickness: int = 1) -> void:
	var steps: int = maxi(1, maxi(absi(b.x - a.x), absi(b.y - a.y)))
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var p := Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)))
		_rect(img, p.x - thickness / 2, p.y - thickness / 2, thickness, thickness, col)


static func _draw_pose(pose: int) -> Image:
	# 80x80 facing RIGHT (+X); feet anchored at y = 78.
	var img := Image.create_empty(80, 80, false, Image.FORMAT_RGBA8)
	var armor_dk := Color("#1c1928")
	var armor := Color("#332f46")
	var armor_hi := Color("#5d5878")
	var gold := Color("#d9a45c")
	var cape_dk := Color("#46121e")
	var cape := Color("#781b2c")
	var cape_hi := Color("#aa293e")
	var mask_bone := Color("#dfd6c8")
	var mask_sh := Color("#9d9490")
	var eye_glow := Color("#ff3d4d")
	var blade := Color("#d2e8f8")
	var blade_edge := Color("#ffffff")
	var blade_aura := Color("#5ef0ff")
	if pose == POSE_ENRAGE or pose == POSE_CHARGE:
		blade_aura = Color("#ff4759")

	var body_y: int = 0
	var lean: int = 0
	match pose:
		POSE_IDLE_1:
			body_y = 1
		POSE_IAI_WINDUP:
			body_y = 8
			lean = 4
		POSE_IAI_SLASH:
			body_y = 5
			lean = 10
		POSE_LEAP:
			body_y = -6
			lean = -2
		POSE_CHARGE:
			body_y = 9
			lean = 12
		POSE_KNEEL:
			body_y = 16
			lean = 5
		POSE_ENRAGE:
			body_y = -2
			lean = -3
		POSE_DISSOLVE:
			body_y = 2

	# 1. Flowing tattered dark crimson cape behind armor
	var cape_sway: int = 0 if pose in [POSE_IDLE_0, POSE_KNEEL] else (-5 if pose in [POSE_IAI_SLASH, POSE_CHARGE] else 3)
	if pose != POSE_DISSOLVE:
		for row: int in range(28 + body_y, 75):
			var frac: float = float(row - (28 + body_y)) / 48.0
			var cx0: int = 24 + lean / 2 - roundi(frac * (14.0 - float(cape_sway)))
			var cw: int = 16 + roundi(frac * 10.0)
			if row > 66 and (row + cx0) % 3 == 0:
				cw -= 5
			_rect(img, cx0, row, cw, 1, cape_dk if row % 4 == 0 else cape)
			_rect(img, cx0 + cw - 3, row, 2, 1, cape_hi)

	# 2. Legs / greaves (grounded at y=78, or kneeling on one knee for POSE_KNEEL)
	if pose == POSE_KNEEL:
		_rect(img, 28, 66, 10, 12, armor_dk)
		_rect(img, 26, 73, 14, 5, armor)
		_rect(img, 42, 62, 9, 16, armor)
		_rect(img, 44, 64, 3, 10, armor_hi)
		_rect(img, 42, 74, 12, 4, armor_dk)
	elif pose == POSE_LEAP:
		_rect(img, 30, 52, 8, 15, armor)
		_rect(img, 42, 48, 8, 14, armor_hi)
		_rect(img, 28, 64, 9, 5, armor_dk)
		_rect(img, 43, 60, 9, 5, armor_dk)
	elif pose != POSE_DISSOLVE:
		var stride: int = 8 if pose in [POSE_IAI_SLASH, POSE_CHARGE] else (4 if pose == POSE_IAI_WINDUP else 2)
		_rect(img, 31 - stride, 54 + body_y / 2, 8, 24 - body_y / 2, armor_dk)
		_rect(img, 33 - stride, 56 + body_y / 2, 3, 16, armor)
		_rect(img, 42 + stride, 54 + body_y / 2, 8, 24 - body_y / 2, armor)
		_rect(img, 44 + stride, 56 + body_y / 2, 3, 16, armor_hi)
		_rect(img, 29 - stride, 74, 11, 4, armor_dk)
		_rect(img, 42 + stride, 74, 12, 4, armor_dk)

	# 3. Heavy samurai cuirass, waist tassets & broad spiked pauldrons
	var tx: int = 29 + lean
	var ty: int = 28 + body_y
	if pose == POSE_DISSOLVE:
		# Shattering silhouette with floating embers & crimson butterflies
		for sy: int in range(18, 74, 3):
			for sx: int in range(22, 58, 4):
				if ((sx * 7 + sy * 13) % 5) < 2:
					_rect(img, sx + (sy % 5) - 2, sy, 3, 2, armor if sy > 36 else cape_hi)
		for bi: int in 6:
			_rect(img, 18 + bi * 9, 14 + (bi * 17) % 44, 4, 2, Color("#ff5b5c"))
			_rect(img, 20 + bi * 9, 12 + (bi * 17) % 44, 2, 2, gold)
		return img

	_rect(img, tx, ty, 22, 26, armor_dk)
	_rect(img, tx + 2, ty + 2, 18, 22, armor)
	_rect(img, tx + 5, ty + 4, 6, 16, armor_hi)
	# Layered gold-rimmed lamellar plates + crimson waist sash
	for py: int in [ty + 8, ty + 14, ty + 20]:
		_rect(img, tx + 2, py, 18, 1, gold)
	_rect(img, tx - 1, ty + 22, 24, 5, cape_hi)
	_rect(img, tx + 8, ty + 22, 6, 5, gold)
	# Broad shoulder pauldrons
	_rect(img, tx - 6, ty - 2, 10, 12, armor)
	_rect(img, tx - 5, ty - 1, 8, 3, gold)
	_rect(img, tx + 17, ty - 2, 10, 12, armor_hi)
	_rect(img, tx + 18, ty - 1, 8, 3, gold)

	# 4. Broken Oni-Masked Helmet + Asymmetric Cracked Horn + Glowing Crimson Eye
	var hx: int = tx + 4
	var hy: int = ty - 16 + (4 if pose == POSE_KNEEL else 0)
	_rect(img, hx - 2, hy, 18, 15, armor_dk)
	_rect(img, hx, hy + 1, 14, 12, armor)
	_rect(img, hx + 2, hy + 2, 5, 5, armor_hi)
	# Tall left oni horn + broken right horn stub
	_line(img, Vector2i(hx + 2, hy), Vector2i(hx - 4, hy - 9), gold, 2)
	_line(img, Vector2i(hx + 12, hy), Vector2i(hx + 15, hy - 4), gold, 2)
	# Cracked bone oni mask faceplate
	_rect(img, hx + 4, hy + 5, 11, 10, mask_bone)
	_rect(img, hx + 4, hy + 11, 11, 4, mask_sh)
	# Diagonal crack across mask
	_line(img, Vector2i(hx + 9, hy + 5), Vector2i(hx + 6, hy + 13), armor_dk, 1)
	# Blazing crimson eye slit
	_rect(img, hx + 10, hy + 8, 4, 2, eye_glow)
	_rect(img, hx + 12, hy + 8, 2, 1, Color("#fff2b2"))

	# 5. Katana / Odachi in distinct pose silhouettes!
	match pose:
		POSE_IDLE_0, POSE_IDLE_1:
			# Long katana held low-angled forward, faint spectral glint
			_line(img, Vector2i(tx + 14, ty + 18), Vector2i(tx + 40, ty + 30), blade_aura, 3)
			_line(img, Vector2i(tx + 14, ty + 18), Vector2i(tx + 40, ty + 30), blade, 2)
			_rect(img, tx + 11, ty + 15, 4, 5, gold)
		POSE_IAI_WINDUP:
			# Sheathed iai stance at left hip, gleaming hilt spark ready to burst!
			_line(img, Vector2i(tx - 16, ty + 20), Vector2i(tx + 12, ty + 16), armor_dk, 3)
			_rect(img, tx + 10, ty + 13, 5, 5, gold)
			_rect(img, tx + 14, ty + 14, 3, 3, Color("#fff5b0"))
		POSE_IAI_SLASH:
			# Extended horizontal sweeping katana across front!
			_line(img, Vector2i(tx + 16, ty + 10), Vector2i(78, ty + 6), blade_aura, 4)
			_line(img, Vector2i(tx + 16, ty + 10), Vector2i(78, ty + 6), blade_edge, 2)
			_rect(img, tx + 13, ty + 8, 4, 5, gold)
		POSE_LEAP:
			# Katana raised diagonally overhead channeling fan of spectral wisps
			_line(img, Vector2i(tx + 18, ty + 4), Vector2i(tx + 36, ty - 16), blade_aura, 3)
			_line(img, Vector2i(tx + 18, ty + 4), Vector2i(tx + 36, ty - 16), blade_edge, 2)
			_rect(img, tx + 15, ty + 2, 4, 4, gold)
		POSE_CHARGE:
			# Katana couched backward trailing crimson flame for wall-breaker charge!
			_line(img, Vector2i(tx + 6, ty + 14), Vector2i(tx - 24, ty + 6), Color("#ff3b30"), 5)
			_line(img, Vector2i(tx + 6, ty + 14), Vector2i(tx - 22, ty + 7), blade_edge, 2)
			_rect(img, tx + 6, ty + 12, 4, 5, gold)
		POSE_KNEEL:
			# Katana planted vertically into ground supporting staggered Boss!
			_line(img, Vector2i(tx + 20, ty + 4), Vector2i(tx + 20, 77), blade, 2)
			_rect(img, tx + 17, ty + 2, 6, 3, gold)
		POSE_ENRAGE:
			# Katana thrust skyward wreathed in blazing blood-moon aura!
			_line(img, Vector2i(tx + 14, ty - 2), Vector2i(tx + 14, 2), Color("#ff2e4c"), 5)
			_line(img, Vector2i(tx + 14, ty - 2), Vector2i(tx + 14, 3), blade_edge, 2)
			_rect(img, tx + 11, ty - 4, 6, 4, gold)
	return img
