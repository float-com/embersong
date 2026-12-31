extends RefCounted
## Original 80x80 high-detail pixel-art sprites + height-derived normal maps
## for the 2-phase Boss "Wuwang Shadow" (无妄煞影): sculpted cracked Hannya/Oni
## kabuto mask, gold-riveted O-Yoroi lamellar armor, billowing tattered crimson
## war cloak, and curved spectral Odachi across 9 distinct combat silhouettes.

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
	var stone := Color("#4f4766")
	var stone_hi := Color("#83789e")
	var stone_dk := Color("#231e33")
	var red := Color("#a82c3e")
	var red_hi := Color("#d44656")
	var gold := Color("#f2be72")
	# Twin weathered gate pillars with stone plinths & carved horizontal bands
	_rect(img, 14, 118, 24, 10, stone_dk)
	_rect(img, 16, 116, 20, 4, stone_hi)
	_rect(img, 106, 118, 24, 10, stone_dk)
	_rect(img, 108, 116, 20, 4, stone_hi)
	_rect(img, 18, 28, 16, 90, stone)
	_rect(img, 20, 30, 3, 86, stone_hi)
	_rect(img, 31, 30, 3, 86, stone_dk)
	_rect(img, 110, 34, 16, 84, stone)
	_rect(img, 112, 36, 3, 80, stone_hi)
	_rect(img, 123, 36, 3, 80, stone_dk)
	for by: int in [52, 82]:
		_rect(img, 18, by, 16, 2, stone_dk)
		_rect(img, 110, by, 16, 2, stone_dk)
	# Swept broken tiled lintel roof with upturned left eave
	_rect(img, 2, 16, 138, 12, stone_dk)
	_rect(img, 6, 12, 128, 7, stone)
	_rect(img, 14, 8, 98, 5, stone_hi)
	_rect(img, 0, 12, 8, 4, stone_hi)
	_rect(img, 102, 8, 16, 14, Color(0, 0, 0, 0)) # Cracked battle notch
	# Crimson crossbeam + weathered gold plaque & hanging talisman
	_rect(img, 16, 34, 112, 9, red)
	_rect(img, 16, 34, 112, 2, red_hi)
	_rect(img, 56, 27, 32, 18, stone_dk)
	_rect(img, 58, 29, 28, 14, Color("#3a1522"))
	_rect(img, 58, 29, 28, 1, gold)
	_rect(img, 58, 42, 28, 1, gold)
	_rect(img, 62, 33, 20, 2, gold)
	_rect(img, 65, 37, 14, 2, gold)
	return img


static func tattered_banner() -> CanvasTexture:
	if _banner_tex != null:
		return _banner_tex
	_banner_tex = Pixel.generated_asset(&"m3b_boss_banner", _draw_tattered_banner)
	return _banner_tex


static func _draw_tattered_banner() -> Image:
	var img := Image.create_empty(28, 72, false, Image.FORMAT_RGBA8)
	var pole := Color("#544352")
	var pole_hi := Color("#836c7c")
	var cloth := Color("#6f1b2b")
	var cloth_hi := Color("#aa2b40")
	var cloth_dk := Color("#3d0f1a")
	var gold := Color("#eab36a")
	_rect(img, 12, 2, 3, 70, pole)
	_rect(img, 12, 2, 1, 68, pole_hi)
	_rect(img, 11, 0, 5, 4, gold)
	_rect(img, 4, 8, 20, 3, gold)
	_rect(img, 6, 11, 16, 38, cloth)
	_rect(img, 6, 11, 1, 38, cloth_dk)
	_rect(img, 8, 13, 3, 32, cloth_hi)
	_rect(img, 20, 11, 2, 38, cloth_dk)
	# Plum-crest sigil embroidered in gold
	_rect(img, 11, 17, 6, 2, gold)
	_rect(img, 13, 15, 2, 6, gold)
	_rect(img, 13, 24, 2, 12, gold)
	_rect(img, 10, 29, 8, 2, gold)
	# Tattered jagged bottom strips
	_rect(img, 6, 49, 4, 11, cloth)
	_rect(img, 11, 49, 5, 16, cloth_hi)
	_rect(img, 18, 49, 4, 8, cloth_dk)
	return img


static func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)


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
	# 80x80 facing RIGHT (+X); feet anchored cleanly at y = 78.
	var img := Image.create_empty(80, 80, false, Image.FORMAT_RGBA8)
	var ink := Color("#120e1b")
	var armor_dk := Color("#211c30")
	var armor := Color("#3b3552")
	var armor_hi := Color("#6e6890")
	var armor_spec := Color("#9ea0c6")
	var lace := Color("#a82436")
	var gold_dk := Color("#9e6b32")
	var gold := Color("#e4ae62")
	var gold_hi := Color("#ffe59e")
	var cape_dk := Color("#3c0e1b")
	var cape := Color("#741a2d")
	var cape_hi := Color("#b62c42")
	var mask_bone := Color("#ece4d6")
	var mask_mid := Color("#c6bbb2")
	var mask_sh := Color("#83787d")
	var eye_glow := Color("#ff2e44")
	var eye_core := Color("#fff5bc")
	var blade_dk := Color("#7ba0be")
	var blade := Color("#d8ecfc")
	var blade_edge := Color("#ffffff")
	var blade_aura := Color("#5cf2ff")
	if pose in [POSE_ENRAGE, POSE_CHARGE]:
		blade_aura = Color("#ff3e56")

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
			lean = 11
		POSE_KNEEL:
			body_y = 15
			lean = 5
		POSE_ENRAGE:
			body_y = -2
			lean = -2
		POSE_DISSOLVE:
			body_y = 2

	# 1. Multi-layered billowing tattered war cloak behind armor
	var cape_sway: int = 0 if pose in [POSE_IDLE_0, POSE_KNEEL] else (-7 if pose in [POSE_IAI_SLASH, POSE_CHARGE] else 4)
	if pose != POSE_DISSOLVE:
		for row: int in range(26 + body_y, 76):
			var frac: float = float(row - (26 + body_y)) / 50.0
			var cx0: int = 23 + lean / 2 - roundi(frac * (16.0 - float(cape_sway)))
			var cw: int = 18 + roundi(frac * 12.0)
			if row > 64:
				var tooth: int = (row * 3 + cx0) % 5
				if tooth == 0:
					cw -= 6
				elif tooth == 2:
					cw -= 3
			_rect(img, cx0 - 1, row, 1, 1, ink)
			_rect(img, cx0, row, cw, 1, cape_dk if (row % 5 == 0 or frac > 0.72) else cape)
			if row < 68:
				_rect(img, cx0 + 2, row, 3, 1, cape_hi)
				_rect(img, cx0 + cw - 4, row, 2, 1, cape_hi)
			if row == 63 or row == 64:
				_rect(img, cx0 + 1, row, maxi(2, cw - 3), 1, gold_dk)

	if pose == POSE_DISSOLVE:
		# Shattering armored silhouette disintegrating into crimson embers & butterflies
		for sy: int in range(16, 74, 3):
			for sx: int in range(22, 58, 4):
				if ((sx * 7 + sy * 13) % 5) < 2:
					_rect(img, sx + (sy % 5) - 2, sy, 3, 2, armor_hi if sy > 36 else cape_hi)
		for bi: int in 7:
			var bx: int = 16 + bi * 8
			var by: int = 14 + (bi * 17) % 44
			_rect(img, bx, by, 4, 2, Color("#ff4757"))
			_rect(img, bx + 2, by - 2, 2, 2, gold_hi)
		return img

	# 2. Sculpted samurai greaves (suneate) & armored boots grounded at y=78
	if pose == POSE_KNEEL:
		_rect(img, 26, 65, 13, 13, ink)
		_rect(img, 27, 66, 11, 11, armor_dk)
		_rect(img, 27, 72, 13, 5, armor)
		_rect(img, 29, 73, 4, 2, armor_hi)
		_rect(img, 41, 61, 11, 17, ink)
		_rect(img, 42, 62, 9, 15, armor)
		_rect(img, 44, 63, 3, 10, armor_hi)
		_rect(img, 42, 66, 9, 2, gold) # Knee guard trim
		_rect(img, 42, 74, 12, 4, armor_dk)
	elif pose == POSE_LEAP:
		_rect(img, 29, 51, 10, 17, ink)
		_rect(img, 30, 52, 8, 15, armor)
		_rect(img, 32, 54, 3, 9, armor_hi)
		_rect(img, 41, 47, 10, 16, ink)
		_rect(img, 42, 48, 8, 14, armor_hi)
		_rect(img, 44, 50, 2, 8, armor_spec)
		_rect(img, 28, 65, 10, 4, armor_dk)
		_rect(img, 42, 60, 10, 4, armor_dk)
	else:
		var stride: int = 8 if pose in [POSE_IAI_SLASH, POSE_CHARGE] else (4 if pose == POSE_IAI_WINDUP else 2)
		var leg_y: int = 53 + body_y / 2
		var leg_h: int = 25 - body_y / 2
		_rect(img, 30 - stride, leg_y, 10, leg_h, ink)
		_rect(img, 31 - stride, leg_y + 1, 8, leg_h - 2, armor_dk)
		_rect(img, 33 - stride, leg_y + 2, 3, mini(14, leg_h - 4), armor)
		_rect(img, 31 - stride, leg_y + 6, 8, 2, gold_dk)
		_rect(img, 41 + stride, leg_y, 10, leg_h, ink)
		_rect(img, 42 + stride, leg_y + 1, 8, leg_h - 2, armor)
		_rect(img, 44 + stride, leg_y + 2, 3, mini(14, leg_h - 4), armor_hi)
		_rect(img, 42 + stride, leg_y + 6, 8, 2, gold)
		_rect(img, 29 - stride, 74, 12, 4, ink)
		_rect(img, 30 - stride, 75, 9, 2, armor)
		_rect(img, 41 + stride, 74, 13, 4, ink)
		_rect(img, 42 + stride, 75, 10, 2, armor_hi)

	# 3. Sculpted O-Yoroi Cuirass, Crimson Odoshi Lacing, Tassets (Kusazuri) & Sode Pauldrons
	var tx: int = 28 + lean
	var ty: int = 27 + body_y
	# Hanging kusazuri waist armor flaps (3 distinct plates with gold trim)
	for flap: int in 3:
		var fx: int = tx - 2 + flap * 9
		_rect(img, fx, ty + 24, 8, 9, ink)
		_rect(img, fx + 1, ty + 25, 6, 7, armor_dk if flap == 0 else armor)
		_rect(img, fx + 1, ty + 27, 6, 1, lace)
		_rect(img, fx + 1, ty + 30, 6, 1, gold_dk if flap == 0 else gold)
	# Main torso cuirass with crisp ink outline & sculpted lamellar plates
	_rect(img, tx - 1, ty - 1, 25, 27, ink)
	_rect(img, tx, ty, 23, 25, armor_dk)
	_rect(img, tx + 2, ty + 2, 19, 21, armor)
	_rect(img, tx + 5, ty + 3, 7, 17, armor_hi)
	_rect(img, tx + 7, ty + 4, 2, 12, armor_spec)
	# Layered gold-riveted odoshi lacing bands + central demon-plum breastplate crest
	for py: int in [ty + 7, ty + 12, ty + 17]:
		_rect(img, tx + 2, py, 19, 1, lace)
		_rect(img, tx + 2, py + 1, 19, 1, gold_dk)
		for rx: int in range(tx + 4, tx + 19, 5):
			_px(img, rx, py + 1, gold_hi)
	_rect(img, tx + 9, ty + 5, 5, 5, gold)
	_rect(img, tx + 10, ty + 6, 3, 3, cape_hi)
	_px(img, tx + 11, ty + 7, gold_hi)
	# Broad crimson waist obi sash + golden buckle knot
	_rect(img, tx - 1, ty + 20, 25, 5, ink)
	_rect(img, tx, ty + 21, 23, 3, cape_hi)
	_rect(img, tx + 8, ty + 20, 7, 5, gold)
	_rect(img, tx + 10, ty + 21, 3, 3, gold_hi)
	# Multi-tiered curved Sode shoulder pauldrons with horned spikes
	for side: int in 2:
		var sx: int = tx - 8 if side == 0 else tx + 18
		var col_main: Color = armor if side == 0 else armor_hi
		_rect(img, sx, ty - 3, 12, 14, ink)
		_rect(img, sx + 1, ty - 2, 10, 12, col_main)
		_rect(img, sx + 1, ty - 2, 10, 2, gold)
		_rect(img, sx + 1, ty + 2, 10, 1, lace)
		_rect(img, sx + 1, ty + 5, 10, 1, armor_dk)
		_rect(img, sx + 1, ty + 8, 10, 2, gold_dk)
		if side == 1:
			_rect(img, sx + 3, ty - 1, 4, 1, gold_hi)
		# Upward shoulder horn tips
		var spike_x: int = sx + 1 if side == 0 else sx + 9
		_rect(img, spike_x, ty - 6, 2, 3, gold)
		_px(img, spike_x, ty - 7, gold_hi)

	# 4. Detailed Kabuto Helmet, Shikoro Neck Guard, Crescent Horns & Cracked Oni Mask
	var hx: int = tx + 3
	var hy: int = ty - 17 + (4 if pose == POSE_KNEEL else 0)
	# Flared armored shikoro neck-guard behind helmet
	_rect(img, hx - 5, hy + 8, 9, 8, ink)
	_rect(img, hx - 4, hy + 9, 7, 6, armor_dk)
	_rect(img, hx - 4, hy + 11, 7, 1, lace)
	_rect(img, hx - 4, hy + 13, 7, 1, gold_dk)
	# Domed kabuto bowl with ridges & crimson crest cord
	_rect(img, hx - 2, hy - 1, 20, 16, ink)
	_rect(img, hx - 1, hy, 18, 14, armor_dk)
	_rect(img, hx + 1, hy + 1, 14, 10, armor)
	_rect(img, hx + 3, hy + 1, 6, 4, armor_hi)
	_rect(img, hx + 4, hy + 2, 3, 2, armor_spec)
	_rect(img, hx, hy + 5, 16, 2, gold) # Brow visor brim
	# Dramatic asymmetric curved horns (tall intact left crescent horn + jagged broken right stub)
	_line(img, Vector2i(hx + 2, hy), Vector2i(hx - 2, hy - 6), gold, 2)
	_line(img, Vector2i(hx - 2, hy - 6), Vector2i(hx - 6, hy - 12), gold_hi, 2)
	_px(img, hx - 7, hy - 13, Color("#ffffff"))
	_line(img, Vector2i(hx + 13, hy), Vector2i(hx + 16, hy - 4), gold, 2)
	_px(img, hx + 17, hy - 5, gold_dk)
	# Golden crescent maedate emblem centered on brow
	_rect(img, hx + 7, hy - 2, 3, 5, gold_hi)
	# Sculpted bone Hannya/Oni mask faceplate (brow ridge, cheekbone, fangs, glowing crack!)
	_rect(img, hx + 4, hy + 6, 13, 11, ink)
	_rect(img, hx + 5, hy + 7, 11, 9, mask_bone)
	_rect(img, hx + 5, hy + 12, 11, 4, mask_mid)
	_rect(img, hx + 5, hy + 14, 11, 2, mask_sh)
	# Fierce sculpted dark brow + fang jawline
	_rect(img, hx + 6, hy + 7, 9, 1, mask_sh)
	_rect(img, hx + 8, hy + 13, 6, 2, ink) # Grimacing mouth slit
	_px(img, hx + 9, hy + 13, mask_bone) # Left fang
	_px(img, hx + 13, hy + 13, mask_bone) # Right fang
	# Glowing diagonal crimson crack across mask
	_line(img, Vector2i(hx + 9, hy + 7), Vector2i(hx + 6, hy + 14), ink, 1)
	_px(img, hx + 8, hy + 9, eye_glow)
	_px(img, hx + 7, hy + 11, eye_glow)
	# Blazing demonic crimson eye + trailing spectral spark
	_rect(img, hx + 10, hy + 9, 5, 2, eye_glow)
	_rect(img, hx + 12, hy + 9, 2, 1, eye_core)
	_px(img, hx + 15, hy + 8, Color(eye_glow, 0.85))
	_px(img, hx + 17, hy + 7, Color(eye_glow, 0.50))

	# 5. Curved Odachi Blade with Sculpted Guard (Tsuba) & Layered Spectral Aura
	match pose:
		POSE_IDLE_0, POSE_IDLE_1:
			_line(img, Vector2i(tx + 14, ty + 18), Vector2i(tx + 43, ty + 29), Color(blade_aura, 0.65), 4)
			_line(img, Vector2i(tx + 14, ty + 18), Vector2i(tx + 42, ty + 28), blade_dk, 2)
			_line(img, Vector2i(tx + 15, ty + 17), Vector2i(tx + 43, ty + 28), blade, 1)
			_line(img, Vector2i(tx + 7, ty + 14), Vector2i(tx + 13, ty + 17), cape_dk, 2) # Hilt
			_rect(img, tx + 12, ty + 14, 3, 6, gold)
			_px(img, tx + 13, ty + 15, gold_hi)
		POSE_IAI_WINDUP:
			# Sheathed crimson-lacquered scabbard at hip, blazing gold draw spark!
			_line(img, Vector2i(tx - 17, ty + 21), Vector2i(tx + 12, ty + 16), ink, 4)
			_line(img, Vector2i(tx - 16, ty + 21), Vector2i(tx + 11, ty + 16), cape, 2)
			_rect(img, tx + 10, ty + 13, 4, 6, gold)
			_rect(img, tx + 14, ty + 13, 4, 4, eye_core)
			_px(img, tx + 18, ty + 15, gold_hi)
		POSE_IAI_SLASH:
			# Wide blazing horizontal cleave with multi-layer edge gleam
			_line(img, Vector2i(tx + 15, ty + 10), Vector2i(78, ty + 5), Color(blade_aura, 0.78), 5)
			_line(img, Vector2i(tx + 15, ty + 10), Vector2i(78, ty + 6), blade, 3)
			_line(img, Vector2i(tx + 16, ty + 9), Vector2i(78, ty + 5), blade_edge, 1)
			_rect(img, tx + 12, ty + 7, 4, 6, gold)
			_px(img, tx + 14, ty + 8, gold_hi)
		POSE_LEAP:
			_line(img, Vector2i(tx + 18, ty + 4), Vector2i(tx + 39, ty - 17), Color(blade_aura, 0.75), 4)
			_line(img, Vector2i(tx + 18, ty + 4), Vector2i(tx + 38, ty - 16), blade, 2)
			_line(img, Vector2i(tx + 19, ty + 3), Vector2i(tx + 39, ty - 17), blade_edge, 1)
			_rect(img, tx + 15, ty + 2, 4, 5, gold)
		POSE_CHARGE:
			# Odachi dragged back wreathed in blazing crimson-gold wall-breaker fire
			_line(img, Vector2i(tx + 6, ty + 14), Vector2i(tx - 26, ty + 5), Color("#c91d34"), 6)
			_line(img, Vector2i(tx + 6, ty + 14), Vector2i(tx - 24, ty + 6), Color("#ff6238"), 4)
			_line(img, Vector2i(tx + 6, ty + 14), Vector2i(tx - 22, ty + 7), blade_edge, 2)
			_rect(img, tx + 6, ty + 11, 4, 6, gold_hi)
		POSE_KNEEL:
			# Odachi thrust straight into arena stone floor propping kneeling Boss!
			_line(img, Vector2i(tx + 20, ty + 3), Vector2i(tx + 20, 77), ink, 4)
			_line(img, Vector2i(tx + 20, ty + 4), Vector2i(tx + 20, 76), blade, 2)
			_line(img, Vector2i(tx + 21, ty + 4), Vector2i(tx + 21, 75), blade_edge, 1)
			_rect(img, tx + 16, ty + 2, 8, 3, gold)
			_rect(img, tx + 19, ty - 3, 3, 5, cape_hi)
		POSE_ENRAGE:
			# Odachi thrust skyward erupting with Blood Moon crimson pillar flare!
			_line(img, Vector2i(tx + 14, ty - 2), Vector2i(tx + 14, 1), Color("#a8142b"), 7)
			_line(img, Vector2i(tx + 14, ty - 2), Vector2i(tx + 14, 2), Color("#ff4658"), 5)
			_line(img, Vector2i(tx + 14, ty - 2), Vector2i(tx + 14, 2), blade_edge, 2)
			_rect(img, tx + 10, ty - 4, 8, 4, gold_hi)
	return img
