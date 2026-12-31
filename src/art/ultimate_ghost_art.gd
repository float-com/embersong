extends "res://src/art/pixel_brush.gd"
## Native Q animation. The head, reaching hands, tail, bow folds and both flame
## currents are drawn anew at this resolution. No companion texture is sampled.

const SIZE := Vector2i(112, 84)
const FRAMES: int = 10
const O = preload("res://src/core/outfit_catalog.gd")
const Accessories = preload("res://src/art/outfit_accessories.gd")
const INK := Color("#30233d")
const RIM := Color("#334265")
const DEEP := Color("#668abf")
const SHADE := Color("#9bcfea")
const PEARL := Color("#d6f5f5")
const SILK := Color("#fff9ec")
const GLASS := Color("#ffffff")
const RUBY := Color("#841737")
const LACQUER := Color("#be1633")
const BOW := Color8(174, 159, 253)
const BOW_LIGHT := Color8(54, 222, 253)
const AMBER := Color("#ffac31")
const GOLD := Color("#ffdc70")
const CREAM := Color("#fff6c3")
const SKY := Color("#3276ef")
const CYAN := Color("#45d2ff")
const ICE := Color("#a3fffa")

var _phase: float
var _bob: float
var _id: StringName
var _ink: PackedColorArray


func draw_frame(index: int, outfit_id: StringName = O.DEFAULT_ID) -> Image:
	_id = outfit_id
	_ink = Accessories.colors(_id)
	_phase = TAU * index / FRAMES
	_bob = roundf(1.2 * sin(_phase))
	_backfire()
	_body()
	_hand(-1)
	_hand(1)
	_expression()
	_bow()
	_front_fire()
	if _id != O.DEFAULT_ID:
		var brush := Accessories.new(SIZE)
		brush.image = image
		var k: float = 1.60 if _id in [O.PAJAMAS_ID, O.REINDEER_ID] else 1.96
		brush.crown(_id, Vector2(69, 18 + _bob), k, roundi(cos(_phase)))
		if _id == O.PAJAMAS_ID:
			brush._pillow(Vector2(49, 51 + _bob), 1.88)
	return image


func _flame(root: Vector2, a: Vector2, b: Vector2, tip: Vector2, width: float, cool: bool) -> void:
	var tint: Color = Color("#2646a2") if cool else Color("#ce132d")
	var mid: Color = SKY if cool else Color("#fe491c")
	var edge: Color = CYAN if cool else AMBER
	var core: Color = ICE if cool else CREAM
	if _id != O.DEFAULT_ID:
		tint = _ink[0]
		mid = _ink[1] if not cool else _ink[1].lerp(_ink[2], 0.56)
		edge = _ink[2] if not cool else _ink[2].lerp(_ink[3], 0.55)
		core = _ink[3]
	ribbon(root, a, b, tip, width, tint, 0.43)
	ribbon(root + Vector2(0, 1), a, b, tip, width * 0.79, mid, 0.46)
	ribbon(root + Vector2(0, 1), a - Vector2(0, 2), b, tip, width * 0.53, edge, 0.5)
	ribbon(root, a - Vector2(0, 1), b, tip.lerp(b, 0.37), width * 0.24, core, 0.50)


func _backfire() -> void:
	var roll: float = 4.0 * sin(_phase)
	var wind: float = 3.0 * cos(_phase)
	# Crown and long split flame, with a few separated tongues at the tail.
	_flame(Vector2(96, 34), Vector2(84, -2), Vector2(50, 15 + wind), Vector2(46 + roll, 1), 19, false)
	_flame(Vector2(70, 28), Vector2(56, 3), Vector2(21, 27 + roll), Vector2(17, 6 + wind), 19, false)
	_flame(Vector2(70, 27), Vector2(45, 25), Vector2(31, 35 + wind), Vector2(4 + roll, 18 + wind), 16, true)
	_flame(Vector2(64, 59), Vector2(33, 39 + roll), Vector2(30 + wind, 58), Vector2(1, 34 + roll), 28, false)
	_flame(Vector2(71, 42), Vector2(29, 78), Vector2(29, 54 + wind), Vector2(5, 53 + roll), 22, true)
	_flame(Vector2(90, 42), Vector2(102, 76), Vector2(44 + roll, 81), Vector2(15, 71 + wind), 15, false)
	_flame(Vector2(70, 63), Vector2(58, 84), Vector2(35, 74 + wind), Vector2(23, 80 - roll), 9, true)
	_flame(Vector2(59, 20), Vector2(32, 13 + wind), Vector2(46, 5), Vector2(35 + roll, 3), 7, false)
	_flame(Vector2(32, 26), Vector2(10, 31 + wind), Vector2(16, 15), Vector2(1, 24 + roll), 6, true)
	_flame(Vector2(44, 50), Vector2(19, 59), Vector2(11, 42 + roll), Vector2(3, 49), 8, false)
	ribbon(Vector2(28, 50), Vector2(17, 44 + wind), Vector2(26, 31), Vector2(16, 35 + roll), 4.5, Color("#ff7825"))
	ribbon(Vector2(44, 22), Vector2(32, 11 + wind), Vector2(27, 20), Vector2(20, 11 + roll), 2.8, GOLD)
	ribbon(Vector2(48, 45), Vector2(23, 46), Vector2(21, 34 + wind), Vector2(7, 38 + roll), 4.0, CREAM)
	ribbon(Vector2(47, 60), Vector2(33, 52), Vector2(19, 68), Vector2(5, 61 + roll), 3.4, ICE)
	glint(Vector2(13, 29 + wind), 2, GOLD)
	glint(Vector2(32, 7 + roll), 2, ICE)
	glint(Vector2(8 + wind, 70), 2, AMBER)


func _body() -> void:
	# The lower half peels off into a single white comet tail.
	var tip := Vector2(14, 58 + 3 * cos(_phase))
	var center := Vector2(70, 35 + _bob)
	var outer: PackedVector2Array = curve(Vector2(45, 30), Vector2(40, 54), Vector2(33, 66), tip)
	outer.append_array(curve(tip, Vector2(17, 79), Vector2(84, 86), Vector2(96, 41)))
	outer.append(Vector2(87, 24))
	fill(outer, RIM)
	oval(center, Vector2(29, 28), RIM)
	oval(center - Vector2(0, 1), Vector2(28, 26), DEEP)
	var tail: PackedVector2Array = curve(Vector2(46, 32), Vector2(44, 54), Vector2(32, 67), tip + Vector2(3, 2))
	tail.append_array(curve(tip + Vector2(3, 2), Vector2(28, 77), Vector2(81, 83), Vector2(96, 40)))
	tail.append(Vector2(75, 22))
	fill(tail, DEEP)
	var inner: PackedVector2Array = curve(Vector2(46, 34), Vector2(43, 53), Vector2(35, 67), tip + Vector2(4, 3))
	inner.append_array(curve(tip + Vector2(4, 3), Vector2(34, 75), Vector2(75, 74), Vector2(95, 42)))
	inner.append(Vector2(74, 23))
	fill(inner, SHADE)
	oval(center - Vector2(0, 1), Vector2(27, 26), SHADE)
	oval(center - Vector2(0, 2), Vector2(26, 24), PEARL)
	ribbon(Vector2(59, 39), Vector2(47, 60), Vector2(45, 63), Vector2(22, 63 + 2 * cos(_phase)), 20, PEARL, 0.84)
	oval(center + Vector2(1, -4), Vector2(25, 22), SILK)
	ribbon(center + Vector2(-24, -9), center + Vector2(-18, -28), center + Vector2(1, -31), center + Vector2(19, -19), 3.2, GLASS)
	oval(center + Vector2(-11, -18), Vector2(4, 1.5), GLASS, -0.6)
	dot(center + Vector2(-18, -15), GLASS, 2, 2)
	# Cool and warm glints describe the silhouette against both flame colors.
	ribbon(Vector2(30, 70), Vector2(40, 78 + _bob), Vector2(70, 74), Vector2(82, 62), 2.0, CYAN)
	ribbon(Vector2(74, 8 + _bob), Vector2(91, 7 + _bob), Vector2(102, 27), Vector2(98, 35), 2.1, GOLD)

func _hand(side: int) -> void:
	var high: float = roundf(4.0 * sin(_phase + side * 0.94))
	var palm := Vector2(70 + 34 * side, 36 + high - 4 * side)
	var arm := Vector2(70 + 20 * side, 44 + _bob)
	var a: Vector2 = arm + Vector2(7 * side, 6)
	var b: Vector2 = palm + Vector2(-2 * side, 6)
	ribbon(arm, a, b, palm - Vector2(1 * side, 6), 14, RIM, 0.15)
	oval(palm, Vector2(6, 7), RIM, -0.13 * side)
	oval(palm, Vector2(5, 6), SHADE, -0.13 * side)
	ribbon(arm - Vector2(0, 1), a, b, palm - Vector2(1 * side, 5), 11, SHADE, 0.15)
	oval(palm - Vector2(0, 1), Vector2(4, 5), SILK, -0.15 * side)
	ribbon(arm - Vector2(0, 3), a - Vector2(0, 3), b - Vector2(0, 2), palm - Vector2(0, 5), 9.0, SILK, 0.41)
	dot(palm - Vector2(side * 2, 4), GLASS, 2, 2)


func _expression() -> void:
	var face := Vector2(73, 29 + _bob)
	for side: int in [-1, 1]:
		var eye: Vector2 = face + Vector2(side * 12, 0)
		# Rounded, upturned crescents, tapering into a single outer eyelash.
		for x: int in range(-5, 6):
			var v: float = x * 0.2
			var y: int = roundi(3.0 - v * v * 2.0) if _id == O.PAJAMAS_ID else roundi(v * v * 4.5) - 3
			var h: int = 3 + int(absi(x) <= 3) - int(absi(x) == 5)
			dot(eye + Vector2(x, y), INK, 1, h)
		dot(eye + Vector2(6 * side, 1), INK, 1, 2)
		dot(eye + Vector2(7 * side, 0), INK)
		if _id != O.PAJAMAS_ID:
			dot(eye + Vector2(-2, -3), Color("#755068"), 3)
		var cheek: Vector2 = eye + Vector2(side * 3, 8)
		oval(cheek, Vector2(5, 2), Color("#ffcfb5"))
		oval(cheek, Vector2(4, 1), Color("#ff918d"))
		dot(cheek + Vector2(-3, 0), Color("#ff737c"))
		dot(cheek - Vector2(0, 1), CREAM, 2)
		dot(cheek + Vector2(2, 0), CREAM)
	var mouth := Vector2(73, 36 + _bob)
	if _id == O.PAJAMAS_ID:
		var yawn: float = 4 + roundf(3.5 * (1.0 - cos(_phase)))
		oval(mouth + Vector2(0, 5), Vector2(5, yawn), INK)
		oval(mouth + Vector2(0, 5), Vector2(4, yawn - 1), Color("#86213d"))
		oval(mouth + Vector2(0, 3 + yawn), Vector2(2, 1), Color("#ff7a80"))
		for i: int in 2:
			var start := Vector2(92 + 9 * i, 12 - i * 6 + _bob)
			dot(start, GOLD, 7, 2)
			dot(start + Vector2(0, 7), GOLD, 7, 2)
			for j: int in 6:
				dot(start + Vector2(j, 6 - j), GOLD, 2, 2)
		return
	var deep: int = 10 + roundi(sin(_phase + 0.7))
	for y: int in deep:
		var half: int = roundi(7.0 * sqrt(1.0 - pow(float(y) / deep, 2.0)) - y * 0.08)
		dot(mouth + Vector2(-half, y), INK, half * 2 + 1)
		if y > 0 and y < deep - 1:
			dot(mouth + Vector2(-half + 1, y), Color("#86213d"), half * 2 - 1)
		if y > deep - 6 and y < deep - 1:
			var tongue: int = mini(half - 1, y - deep + 8)
			dot(mouth + Vector2(-tongue, y), Color("#ff5463"), tongue * 2 + 1)
	dot(mouth + Vector2(-3, deep - 4), Color("#ffac98"), 4)
	dot(mouth + Vector2(3, 1), SILK, 3)
	dot(mouth + Vector2(4, 2), SILK)
	dot(mouth + Vector2(-8, -1), INK, 2)
	dot(mouth + Vector2(7, -1), INK, 2)


func _bow() -> void:
	var knot := Vector2(68, 55 + _bob)
	var down: float = 2.0 * cos(_phase)
	for side: int in [-1, 1]:
		var wing := Vector2(side, 0.0)
		var fold: Vector2 = knot + wing * 14 + Vector2(0, side)
		var tip: Vector2 = knot + Vector2(12 * side - 6, 16 + down * side)
		var a: Vector2 = knot + Vector2(-4 + 7 * side, 11)
		var b: Vector2 = tip - Vector2(side * 3, 3)
		ribbon(knot, a, b, tip, 10, RUBY, 0.67)
		ribbon(knot, a, b, tip, 7, BOW, 0.83)
		ribbon(knot + wing * 2, a + wing * 2, b, tip, 2.5, BOW_LIGHT, 0.80)
		# Loops curve around a small gilt plum-shaped clasp.
		var outline: PackedVector2Array = curve(knot, fold + Vector2(0, -10), fold + wing * 4 + Vector2(0, -12), fold + wing * 4)
		outline.append_array(curve(fold + wing * 4, fold + wing * 4 + Vector2(0, 10), fold + Vector2(-side * 3, 10), knot))
		fill(outline, RUBY)
		var silk: PackedVector2Array = curve(knot, fold + Vector2(0, -9), fold + wing * 3 + Vector2(0, -9), fold + wing * 2)
		silk.append_array(curve(fold + wing * 2, fold + wing * 3 + Vector2(0, 8), fold + Vector2(-side * 2, 8), knot))
		fill(silk, BOW)
		ribbon(knot, fold + Vector2(0, -7), fold + Vector2(0, -6), fold + wing * 2, 2.1, BOW_LIGHT)
		ribbon(knot, knot + wing * 9, fold + Vector2(0, 3), fold + Vector2(0, 3), 3.5, LACQUER)
		ribbon(knot, knot + wing * 9 + Vector2(0, -2), fold - wing * 3, fold, 1.4, RUBY)
		dot(fold + Vector2(0, -5), GOLD, 2)
	oval(knot, Vector2(5, 5), RUBY)
	oval(knot, Vector2(4, 4), AMBER)
	for i: int in 5:
		oval(knot + Vector2.from_angle(i * TAU / 5.0 - PI * 0.5) * 2.4, Vector2(1.0, 1.0), BOW)
	glint(knot, 2, CREAM)


func _front_fire() -> void:
	var roll: float = 3.5 * sin(_phase)
	_flame(Vector2(65, 73), Vector2(96, 71 + roll), Vector2(91, 56), Vector2(109, 47 + roll), 10, false)
	_flame(Vector2(76, 72), Vector2(96, 73 + roll), Vector2(98, 60), Vector2(108, 58 + roll), 7, true)
	_flame(Vector2(61, 73), Vector2(48, 87), Vector2(33, 65 - roll), Vector2(23, 69), 8, false)
	_flame(Vector2(36, 65), Vector2(16, 66), Vector2(18, 45 - roll), Vector2(7, 46 - roll), 7, true)
	glint(Vector2(100, 17 + roll), 3, GOLD)
	glint(Vector2(104, 65 + roll), 2, CREAM)
	glint(Vector2(41, 59 + roll), 2, ICE)
