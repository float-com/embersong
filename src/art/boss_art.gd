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

static var _frames: Dictionary[int, CanvasTexture] = {}
static var _gate_tex: CanvasTexture
static var _banner_tex: CanvasTexture


static func frame(pose: int, phase: int = 1) -> CanvasTexture:
	var index := clampi(pose, POSE_IDLE_0, POSE_DISSOLVE)
	var key := index + (9 if phase >= 2 else 0)
	if not _frames.has(key):
		_frames[key] = Pixel.generated_asset(StringName("m4c_boss_pose_%d" % key), _draw_pose.bind(index, phase >= 2))
	return _frames[key]


static func ruined_gate() -> CanvasTexture:
	if _gate_tex != null:
		return _gate_tex
	_gate_tex = Pixel.generated_asset(&"m4c_boss_gate", _draw_ruined_gate)
	return _gate_tex


static func _draw_ruined_gate() -> Image:
	var i := Image.create_empty(144, 128, false, Image.FORMAT_RGBA8)
	var stone := Color("#665e7b")
	var rim := Color("#9589a6")
	var deep := Color("#2c273f")
	var red := Color("#982b3b")
	# Weathered plinths and interrupted stone fluting, open in the center.
	for d: int in [-1, 1]:
		var x := 72 + 46 * d
		_rect(i, x - 9, 21, 18, 102, INK)
		for u: int in range(-8, 8):
			var shade := 1.0 - absf(float(u) / 8.0 + 0.52)
			_rect(i, x + u, 24, 1, 95, deep.lerp(stone, clampf(shade, 0.0, 1.0)))
		_rect(i, x - 6, 34, 1, 84, rim)
		_rect(i, x - 1, 34, 2, 84, deep)
		for y: int in [46, 92, 109, 116, 122]:
			var w := 10 if y < 109 else 14 + (y - 109) / 4
			_rect(i, x - w, y, 2 * w, 7, INK)
			_rect(i, x - w + 1, y + 1, 2 * w - 2, 4, stone)
			_rect(i, x - w + 1, y + 1, 2 * w - 2, 1, rim)
			if y < 109:
				_gem(i, Vector2i(x, y + 3), 4, RUST, GOLD)
		_line(i, Vector2i(x + 7, 67), Vector2i(x, 74), INK, 2)
		_line(i, Vector2i(x, 74), Vector2i(x + 2, 78), INK)
		_line(i, Vector2i(x + 2, 78), Vector2i(x - 8, 82), INK)
		for j: int in 4:
			var w := 22 - j * 4
			_rect(i, x - w, 23 + j * 4, w * 2, 4, INK)
			_rect(i, x - w + 1, 23 + j * 4, w * 2 - 2, 2, red)
			_rect(i, x - w + 3, 23 + j * 4, 4, 2, RUST)
		# Funeral ribbons torn away from the beam.
		for y: int in 32:
			var dx := roundi(sin(y * 0.18) * 2.0)
			_rect(i, x - d * 17 + dx, 43 + y, 3 if y > 25 else 6, 1, red)
			_rect(i, x - d * 17 + dx, 43 + y, 1, 1, RUST)
			if y % 3 == 0 and y < 22:
				_rect(i, x - d * 17 + dx + 2, 43 + y, 3, 1, GOLD)
	# Curved clay tiles. A breach splinters the east eave.
	for x: int in range(2, 142):
		var y := 13 - roundi(9.0 * pow(absf(x - 72) / 70.0, 4.0))
		if x > 100 and x < 119:
			y += mini(12, 2 * mini(x - 100, 119 - x)) + x % 3
		var h := 29 - y
		_rect(i, x, y, 1, h, INK)
		_rect(i, x, y + 1, 1, 2, rim)
		_rect(i, x, y + 4, 1, maxi(1, h - 7), stone if x % 4 == 1 else deep)
		if x % 5 == 2:
			_rect(i, x - 1, 25, 3, 2, RUST)
		_rect(i, x, 28, 1, 1, RUST)
	_rect(i, 10, 34, 124, 11, INK)
	_rect(i, 11, 35, 122, 8, red)
	_rect(i, 12, 36, 120, 1, RUST)
	for x: int in range(17, 134, 10):
		_gem(i, Vector2i(x, 39), 2, RUST, GOLD)
	_rect(i, 54, 27, 36, 21, INK)
	_rect(i, 55, 28, 34, 19, RUST)
	_rect(i, 56, 29, 32, 17, Color("#391723"))
	_gem(i, Vector2i(72, 37), 9, GOLD, RUST)
	_gem(i, Vector2i(72, 37), 7, red, GOLD)
	for d: int in [-1, 1]:
		_line(i, Vector2i(72, 44), Vector2i(72 + d * 5, 36), GOLD)
		_line(i, Vector2i(72 + d * 5, 36), Vector2i(72 + d * 3, 33), GOLD)
	return i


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


# Coordinate pairs are head, hip, rear boot, front boot, grip and blade tip.
# All frames share the same root and collision capsule. The lunge leans into
# the blade, the leap tucks one knee, and the stagger plants the sword.
const JOINTS := [
	[Vector2i(44, 21), Vector2i(38, 47), Vector2i(24, 75), Vector2i(54, 75), Vector2i(50, 47), Vector2i(76, 14)],
	[Vector2i(44, 22), Vector2i(38, 48), Vector2i(24, 75), Vector2i(54, 75), Vector2i(50, 48), Vector2i(77, 18)],
	[Vector2i(48, 29), Vector2i(34, 52), Vector2i(18, 75), Vector2i(56, 75), Vector2i(48, 48), Vector2i(2, 64)],
	[Vector2i(50, 26), Vector2i(35, 51), Vector2i(10, 75), Vector2i(56, 75), Vector2i(56, 44), Vector2i(78, 28)],
	[Vector2i(43, 21), Vector2i(39, 46), Vector2i(20, 65), Vector2i(56, 61), Vector2i(59, 33), Vector2i(76, 1)],
	[Vector2i(52, 30), Vector2i(31, 50), Vector2i(8, 75), Vector2i(53, 75), Vector2i(53, 50), Vector2i(5, 64)],
	[Vector2i(46, 40), Vector2i(32, 60), Vector2i(20, 75), Vector2i(51, 75), Vector2i(58, 49), Vector2i(64, 76)],
	[Vector2i(42, 19), Vector2i(39, 46), Vector2i(21, 75), Vector2i(56, 75), Vector2i(60, 37), Vector2i(69, 1)],
	[Vector2i(44, 28), Vector2i(37, 54), Vector2i(21, 75), Vector2i(52, 75), Vector2i(52, 56), Vector2i(77, 72)]
]
const INK := Color("#100d20")
const BLACK_IRON := Color("#25223a")
const STEEL := Color("#484d72")
const LUSTER := Color("#909dbc")
const GOLD := Color("#f3c474")
const RUST := Color("#a05a40")
const BONE := Color("#eadcb7")


static func _draw_pose(pose: int, blood: bool) -> Image:
	var i := Image.create_empty(80, 80, false, Image.FORMAT_RGBA8)
	var points: Array = JOINTS[pose]
	var head: Vector2i = points[0]
	var hip: Vector2i = points[1]
	var hand: Vector2i = points[4]
	var shoulder := Vector2i(head.x - 10, head.y + 10)
	var eye := Color("#ff1b32") if blood else Color("#63f9ff")
	var flame := Color("#fa223d") if blood else Color("#30bfe3")
	var halo := Color("#bc152e") if blood else Color("#27789b")
	var bright := Color("#ffbd62") if blood else Color("#baffff")
	# War mantle, throwing off five strips of burning silk. The two idle
	# frames displace the ends independently of the rigid armor.
	var lift := 18 if pose in [POSE_IAI_SLASH, POSE_LEAP, POSE_CHARGE] else (11 if pose == POSE_ENRAGE else 0)
	for x: int in range(1, shoulder.x + 7):
		var f := clampf(1.0 - float(x) / (shoulder.x + 6), 0.0, 1.0)
		var wave := roundi(4.0 * sin(f * 6.4 + pose * 0.76))
		var y := shoulder.y - 5 + wave + roundi((9.0 - lift) * f)
		var height := maxi(4, roundi(39 - 9 * f - (pose % 2) * 3 * f - 6.0 * sin(f * 18)))
		for j: int in height:
			var drop := float(j) / height
			var fold := sin(drop * 16.0 + f * 4.0)
			if f > 0.70 and cos(drop * 25 + f) > 1.0 - (f - 0.70) * 2.9:
				continue
			var c := Color("#51152d").lerp(Color("#d93345"), (fold * 0.5 + 0.5) * (1.0 - drop * 0.54))
			if j == 0 or j == height - 1:
				c = INK
			elif j == 1 or j == height - 4:
				c = Color("#ff5535") if blood else RUST
			_px(i, x, y + j, c)
	# Braided silk cord over the otherwise ragged flame silhouette.
	var scarf := head + Vector2i(-7, 9)
	for k: int in 2:
		var tip := Vector2i(2, scarf.y - lift / 2 + 7 * k - 5 + pose % 3)
		var fold := Vector2i(15, tip.y - 5 + pose % 5)
		_line(i, scarf, fold, INK, 5)
		_line(i, scarf, fold, Color("#b82842"), 3)
		_line(i, fold, tip, Color("#ea494d"), 2)
		_line(i, scarf - Vector2i(0, 1), fold - Vector2i(0, 1), Color("#f48556"))
	for j: int in 11:
		var p := Vector2i(3 + (j * 7) % 28, shoulder.y + (j * 11) % 25 - lift)
		_fire_tip(i, p, 4 + j % 6, halo, flame, pose + j)
	for d: int in [-1, 1]:
		var boot: Vector2i = points[2 if d == -1 else 3]
		var knee := hip + Vector2i(10 * d + 3, 13)
		if pose == POSE_KNEEL:
			knee = hip + Vector2i(-2, 14) if d < 0 else hip + Vector2i(17, -1)
		if pose == POSE_LEAP:
			knee = hip + Vector2i(3, 12) if d < 0 else hip + Vector2i(14, 0)
		_leg(i, hip, knee, boot, d)
	# Waist lames fan out between the legs.
	for d: int in [1, -1, 0]:
		var x := hip.x + d * 7
		for k: int in 4:
			var a := Vector2i(x + d * k * 2, hip.y + 13 - k * 3)
			var b := a + Vector2i(8, -2 * d)
			_line(i, a - Vector2i(5, 0), b - Vector2i(5, 0), INK, 5)
			_line(i, a - Vector2i(5, 0), b - Vector2i(5, 0), BLACK_IRON if d > 0 else STEEL, 3)
			_line(i, a - Vector2i(5, 1), b - Vector2i(5, 1), LUSTER if d == -1 else STEEL)
			_px(i, a.x, a.y, GOLD)
	# Torso follows the actual body lean. Overlapping scale plates reference
	# the curve of a rib cage, with lapel gold and a broken central seal.
	var neck := head + Vector2i(-3, 7)
	_line(i, neck, hip, INK, 19)
	for y: int in range(hip.y, neck.y - 2, -1):
		var f := clampf(float(hip.y - y) / maxi(1, hip.y - neck.y), 0.0, 1.0)
		var x := roundi(lerpf(hip.x, neck.x, f))
		var w := 9 + roundi(f * 5)
		_rect(i, x - w, y, w * 2, 1, BLACK_IRON)
		_rect(i, x - w + 3, y, w, 1, STEEL)
		if (hip.y - y) % 4 == 0:
			_line(i, Vector2i(x - w, y - 2), Vector2i(x + 5, y), INK, 2)
			_line(i, Vector2i(x + 5, y), Vector2i(x + w, y - 3), INK, 2)
			_rect(i, x - 3, y - 2, 5, 1, LUSTER)
			_px(i, x + 5, y - 1, GOLD)
			_px(i, x + w - 1, y - 4, flame)
	_line(i, hip - Vector2i(10, 1), hip + Vector2i(11, -3), INK, 5)
	_line(i, hip - Vector2i(10, 1), hip + Vector2i(11, -3), Color("#9a2541"), 3)
	_gem(i, hip + Vector2i(4, -2), 3, GOLD, bright)
	_arm(i, neck + Vector2i(9, 3), hand + Vector2i(3, 1), true)
	if pose in [POSE_IAI_WINDUP, POSE_CHARGE]:
		_blade(i, hand, points[5], flame, bright, pose)
	_arm(i, shoulder, hand - Vector2i(4, -1), false)
	# Paired gold studs, rim-light and punched leather lacing on the sode.
	for d: int in [1, -1]:
		var a := neck + Vector2i(14 * d, 3 + (1 if d < 0 else 0))
		for k: int in range(3, -1, -1):
			var b := a + Vector2i(d * k, k * 3)
			var w := 5 + k
			_line(i, b - Vector2i(w, -d * 2), b + Vector2i(w, -d * 2), INK, 6)
			_line(i, b - Vector2i(w, -d * 2), b + Vector2i(w, -d * 2), BLACK_IRON, 4)
			_line(i, b - Vector2i(w, 1 - d * 2), b + Vector2i(w, -1 - d * 2), LUSTER)
			_line(i, b - Vector2i(w, -d * 2), b + Vector2i(0, 0), STEEL)
			_rect(i, b.x - 3, b.y + d, 2, 1, GOLD)
			_rect(i, b.x + 3, b.y - d, 2, 1, GOLD)
			_px(i, b.x + d * w, b.y - 2, bright)
		_fire_tip(i, a + Vector2i(d * 5, -1), 9 if pose == POSE_ENRAGE else 5, halo, flame, d + pose)
	_mask(i, head, eye, bright, blood)
	if pose not in [POSE_IAI_WINDUP, POSE_CHARGE]:
		_blade(i, hand, points[5], flame, bright, pose)
	_gem(i, hand, 4, BLACK_IRON, GOLD)
	if pose in [POSE_ENRAGE, POSE_DISSOLVE]:
		for j: int in 19:
			var x := 3 + j * 23 % 73
			var y := 4 + j * 17 % 67
			_fire_tip(i, Vector2i(x, y), 3 + j % 6, halo, bright, j)
	if pose == POSE_DISSOLVE:
		for y: int in 80:
			for x: int in 80:
				if (x * 11 + y * 13 + x * y * 7 + x * x * 3) % 41 < y / 3:
					_px(i, x, y, Color.TRANSPARENT)
	return i


static func _gem(i: Image, p: Vector2i, r: int, c: Color, center: Color) -> void:
	for y: int in range(-r, r + 1):
		var w := r - absi(y)
		_rect(i, p.x - w, p.y + y, w * 2 + 1, 1, c.darkened(0.40 if y > 0 else 0.0))
	_rect(i, p.x - 1, p.y - 1, 2, 2, center)


static func _leg(i: Image, hip: Vector2i, knee: Vector2i, boot: Vector2i, d: int) -> void:
	_line(i, hip, knee, INK, 13)
	_line(i, hip, knee, BLACK_IRON, 10)
	_line(i, knee, boot, INK, 9)
	_line(i, knee, boot, STEEL, 7)
	for j: int in 4:
		var p := Vector2i(Vector2(knee).lerp(Vector2(boot), 0.25 * j))
		_rect(i, p.x - 4, p.y, 8, 2, BLACK_IRON)
		_rect(i, p.x + d, p.y, 2, 1, RUST)
	_gem(i, knee, 5, STEEL, GOLD)
	_rect(i, boot.x - 5, boot.y - 3, 13, 7, INK)
	_rect(i, boot.x - 4, boot.y - 2, 9, 4, BLACK_IRON)
	_rect(i, boot.x + 4, boot.y, 5, 3, STEEL)
	_rect(i, boot.x - 4, boot.y + 2, 13, 1, RUST)


static func _arm(i: Image, start: Vector2i, hand: Vector2i, far: bool) -> void:
	var elbow := Vector2i((start.x + hand.x) / 2 - (0 if far else 4), hand.y + (0 if far else 2))
	_line(i, start, elbow, INK, 10)
	_line(i, start, elbow, BLACK_IRON, 8)
	_line(i, elbow, hand, INK, 9)
	_line(i, elbow, hand, STEEL, 6)
	for j: int in 4:
		var p := Vector2i(Vector2(elbow).lerp(Vector2(hand), 0.24 * j))
		_line(i, p - Vector2i(2, 3), p + Vector2i(1, 2), BLACK_IRON, 2)
		_rect(i, p.x - 2, p.y - 3, 3, 1, GOLD if j == 3 else LUSTER)


static func _mask(i: Image, c: Vector2i, eye: Color, shine: Color, blood: bool) -> void:
	var x := c.x
	var y := c.y
	# Kabuto dome and swept neck guard.
	for dy: int in range(-13, 5):
		var r := mini(13, 19 + dy)
		_rect(i, x - r - 2, y + dy, r * 2 + 2, 1, INK)
		_rect(i, x - r, y + dy, r * 2 - 2, 1, BLACK_IRON)
		_rect(i, x - r + 2, y + dy, 4, 1, STEEL)
		_px(i, x - r + 3, y + dy, LUSTER)
	for k: int in 4:
		var p := c + Vector2i(-8, k * 3 - 3)
		_line(i, p, p + Vector2i(-7 - k, 1), INK, 4)
		_line(i, p, p + Vector2i(-7 - k, 1), STEEL, 2)
		_px(i, p.x - 4, p.y - 1, GOLD)
	# Carved ivory mask, with a narrow jaw and angular sockets.
	for dy: int in range(-6, 14):
		var r := mini(10, 16 - dy)
		_rect(i, x + 2 - r, y + dy, r * 2 + 1, 1, INK)
		_rect(i, x + 3 - r, y + dy, r * 2 - 2, 1, Color("#af735d") if blood else Color("#aca794"))
		_rect(i, x + 4 - r / 2, y + dy, maxi(1, r - 2), 1, BONE)
	for d: int in [-1, 1]:
		# Gold and dark horn facets.
		var root := c + Vector2i(d * 7, -6)
		var end := c + Vector2i(d * 14 - 1, -18)
		var bend := c + Vector2i(d * 13, -10)
		_line(i, root, bend, INK, 6)
		_line(i, root, bend, RUST, 4)
		_line(i, bend, end, RUST, 2)
		_line(i, root - Vector2i(0, 1), bend - Vector2i(0, 1), GOLD, 2)
		_line(i, bend, end, BONE)
		_line(i, c + Vector2i(0, -5), root + Vector2i(4 * d, -2), INK, 4)
		_line(i, c + Vector2i(0, -6), root + Vector2i(4 * d, -2), GOLD)
		var inner := c + Vector2i(3 + d * 2, 1)
		var outer := c + Vector2i(3 + d * 7, -2)
		_line(i, inner, outer, INK, 4)
		_line(i, inner, outer, eye, 2)
		_px(i, inner.x + d, inner.y - 1, shine)
		if blood:
			_line(i, outer, outer + Vector2i(d * 5, -2), eye)
		_line(i, c + Vector2i(3 + d * 6, 3), c + Vector2i(3 + d * 2, 5), RUST, 2)
		_line(i, c + Vector2i(3 + d * 6, 3), c + Vector2i(3 + d * 7, 1), INK)
	_rect(i, x + 2, y + 1, 2, 4, BONE)
	_rect(i, x + 1, y + 4, 4, 1, INK)
	_rect(i, x - 2, y + 7, 10, 4, INK)
	_rect(i, x, y + 9, 6, 1, Color("#c02a36"))
	for u: int in [0, 2, 4, 6]:
		_rect(i, x + u, y + 7, 1, 2, BONE)
	for d: int in [-1, 1]:
		_line(i, c + Vector2i(3 + d * 4, 9), c + Vector2i(3 + d * 6, 5), BONE, 2)
	# Asymmetric fracture across the forehead and through one cheek.
	_line(i, c + Vector2i(-4, -6), c + Vector2i(-2, -4), INK)
	_line(i, c + Vector2i(-2, -4), c + Vector2i(-5, -2), INK)
	_line(i, c + Vector2i(-5, 2), c + Vector2i(-3, 4), INK)
	_line(i, c + Vector2i(-3, 4), c + Vector2i(-5, 7), INK)
	_gem(i, c + Vector2i(1, -8), 3, RUST, shine)


static func _fire_tip(i: Image, at: Vector2i, h: int, rim: Color, core: Color, seed_value: int) -> void:
	for k: int in h:
		var x := at.x + roundi(sin(k * 0.81 + seed_value) * (k * 0.36))
		_rect(i, x - 1, at.y - k, 2 if k > h / 2 else 3, 1, rim)
		if k < h - 1:
			_px(i, x, at.y - k, core)
	_px(i, at.x + 1, at.y - h - 2, core)


static func _blade(i: Image, a: Vector2i, b: Vector2i, flame: Color, bright: Color, pose: int) -> void:
	var direction := Vector2(b - a).normalized()
	var side := direction.orthogonal()
	var pommel := a - Vector2i(direction * 10)
	var guard := a + Vector2i(direction * 6)
	_line(i, pommel, guard, INK, 5)
	_line(i, pommel, guard, RUST, 3)
	_line(i, pommel, guard, GOLD)
	_gem(i, pommel, 2, RUST, GOLD)
	for layer: int in 3:
		for k: int in 48:
			var f := float(k) / 47.0
			var path := Vector2(guard).lerp(Vector2(b), f) + side * (sin(f * PI) * 3.6)
			var p := Vector2i(path.round())
			if layer == 0:
				if k % 9 == 2:
					_fire_tip(i, p, 6 + k % 4, flame.darkened(0.24), flame, pose + k)
				var w := 2 if f < 0.88 else 1
				_rect(i, p.x - w, p.y - w, w * 2 + 1, w * 2 + 1, INK)
			elif layer == 1:
				if f < 0.92:
					_rect(i, p.x - 1, p.y - 1, 3, 3, flame)
			else:
				_px(i, p.x, p.y, bright)
	var span := Vector2i(side * 5)
	_line(i, guard - span, guard + span, INK, 4)
	_line(i, guard - span, guard + span, GOLD, 2)
	_gem(i, guard, 2, RUST, bright)
