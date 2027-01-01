extends "res://src/art/pixel_brush.gd"
## Hand-keyed sockets on the authored hat band, in the same top-left pixel
## coordinates as the rig. Layers inherit body scale, material and opacity.
const O = preload("res://src/core/outfit_catalog.gd")
const Rig = preload("res://src/art/player_manifest.gd")
const INK := Color("#331e33")
const RED := Color("#dd2140")
const GOLD := Color("#ffbf49")
const SILK := Color("#fff6dd")
const MINT := Color("#94fff7")
const PALE := Color("#ffe2ac")
const SIDES := [-1, 1]
const LABELS := {
	O.DEFAULT_ID: ["赤梅帽徽 · 蝶尾金缕", "朱砂赤炎", "赤炎引魂"],
	O.TRIAL_ID: ["寒梅霜枝 · 飞雪绡", "冰绯雪刃", "霜梅银辉"],
	O.NETHER_ID: ["双焰冥印 · 幽魂环", "冥蓝青焰", "苍蓝冥王"],
	O.LANTERN_ID: ["霄灯流苏 · 金轮", "鎏金星屑", "鎏金霄灯"],
	O.ECLIPSE_ID: ["血月残环 · 赤蝶翼", "血月裂焰", "血月魔焰"],
	O.SHRINE_ID: ["绯白大结 · 御币", "绯樱落瓣", "绯樱神乐"],
	O.PAJAMAS_ID: ["绒球睡帽 · 小幽灵眼罩", "暖茶星梦", "好梦哈欠"],
	O.REINDEER_ID: ["双角金铃 · 雪绒披肩", "金铃星刃", "鹿角金铃"],
}
# Shadow, body, highlight and incandescent edge. Shared by cut, spirits and wardrobe.
const INKS := {
	O.DEFAULT_ID: [Color("#801636"), Color("#ef232f"), Color("#ff8723"), Color("#fff5ae")],
	O.TRIAL_ID: [Color("#784989"), Color("#ff85ba"), Color("#95e4ff"), Color("#fffaff")],
	O.NETHER_ID: [Color("#102a7d"), Color("#1271ef"), Color("#27e8ed"), Color("#d5fffc")],
	O.LANTERN_ID: [Color("#904019"), Color("#f78018"), Color("#ffda43"), Color("#fffedf")],
	O.ECLIPSE_ID: [Color("#200e29"), Color("#9b0129"), Color("#ff1936"), Color("#ffb584")],
	O.SHRINE_ID: [Color("#a41249"), Color("#f9477d"), Color("#ffabb6"), Color("#fff3ed")],
	O.PAJAMAS_ID: [Color("#70334a"), Color("#cd7956"), Color("#ffb479"), Color("#fff0bc")],
	O.REINDEER_ID: [Color("#670b30"), Color("#de1e47"), Color("#ffbd36"), Color("#ecffff")],
}
# Each pair is x, y. The back-facing Q turn, airborne locks and dive have
# different centers from the top of the nontransparent region of the frame.
const BAND := {
	&"idle": [62,15, 62,15, 62,15, 62,15, 62,16, 62,16],
	&"run": [70,20, 71,22, 70,20, 70,19, 71,20, 71,21, 71,19, 70,17],
	&"jump": [69,22, 66,18, 65,19, 65,18],
	&"fall": [67,19, 67,19, 67,18, 67,18],
	&"wall_slide": [58,25, 58,24, 58,25, 58,25],
	&"glide": [64,23, 64,22, 64,23, 64,24],
	&"dash": [72,26, 76,32, 78,36, 76,33, 73,25],
	&"attack_1": [65,17, 66,21, 71,24, 77,26, 77,27, 71,21, 67,18],
	&"attack_2": [69,17, 71,27, 77,31, 74,26, 63,20, 61,16, 62,17, 66,18],
	&"attack_3": [65,19, 73,26, 75,31, 81,34, 82,36, 80,33, 74,25, 68,18],
	&"dive_slam": [65,24, 72,27, 72,22, 77,36, 76,34, 72,23],
	&"parry": [65,19, 64,22, 63,23, 64,22, 65,22, 65,19],
	&"skill_e": [72,21, 71,22, 62,18, 58,15, 61,15, 64,14],
	&"ult_q": [67,19, 72,23, 71,24, 67,20, 59,20, 66,22, 69,22, 67,17],
	&"hurt": [50,27, 52,26, 57,22, 62,18],
}
const BOB := [0, -1, -1, 0, 1, 1]
static var _cache: Dictionary[String, ImageTexture] = {}


static func colors(id: StringName) -> PackedColorArray:
	return PackedColorArray(INKS.get(id, INKS[O.DEFAULT_ID]))


static func details(id: StringName) -> PackedStringArray:
	return PackedStringArray(LABELS.get(id, LABELS[O.DEFAULT_ID]))


static func attach(body: Sprite2D, layers: Array[Sprite2D], clip: Rig.Clip, pose: StringName,
		frame: int, id: StringName, seconds: float, enhanced: bool) -> void:
	if layers.is_empty():
		for i: int in 3:
			var layer := Sprite2D.new()
			layer.name = ["Mantle","Headdress","Cuff"][i]
			layer.show_behind_parent = i == 0
			layer.use_parent_material = true
			layer.light_mask = body.light_mask
			# The public children of a strike/dash sprite represent its authored
			# weapon rig. Costume decals live inside that sprite's renderer.
			body.add_child(layer, false, Node.INTERNAL_MODE_BACK)
			layers.append(layer)
	var coords: Array = BAND.get(pose, [])
	var keyed: bool = clip != null and clip.frame_size == Vector2i(128, 96) and coords.size() == clip.textures.size() * 2
	# Loose sprites and rig-editor overrides can use unrelated scales and
	# head positions. Never paste authored sockets onto a different rig.
	for layer: Sprite2D in layers:
		layer.visible = keyed
	if not keyed:
		return
	var at: int = clip.index_for(frame) * 2
	var socket := Vector2(coords[at], coords[at + 1])
	var moving: bool = pose != &"idle"
	var phase: int = floori(seconds * (10.0 if moving else 5.0)) % 6
	for i: int in 2:
		var layer: Sprite2D = layers[i]
		layer.texture = _layer(id, i, phase, enhanced)
		layer.flip_h = body.flip_h
		layer.position = (socket - Vector2(clip.frame_size) * 0.5) * Vector2(-1 if body.flip_h else 1, 1)
		layer.self_modulate = body.self_modulate
	var cuff := layers[2]
	cuff.visible = clip.wrist_anchors.size() == clip.textures.size() and clip.grip_anchors.size() == clip.textures.size()
	if cuff.visible:
		var wrist := clip.wrist_anchors[clip.index_for(frame)]
		var axis := wrist.direction_to(clip.grip_anchors[clip.index_for(frame)])
		var mirror := Vector2(-1 if body.flip_h else 1, 1)
		cuff.texture = _cuff(id)
		cuff.position = (wrist-axis*2.2-Vector2(clip.frame_size)*.5).round()*mirror
		cuff.rotation = (axis*mirror).angle()
		cuff.self_modulate = body.self_modulate


static func _cuff(id: StringName) -> ImageTexture:
	var key := "%s/cuff"%id
	if not _cache.has(key):
		var b := new(Vector2i(10,12),Vector2(5,6))
		var ink := colors(id)
		b.dot(Vector2(-2,-4),ink[0],4,8)
		b.dot(Vector2(-1,-4),ink[2],2,8)
		b.dot(Vector2(0,-3),ink[3],1,3)
		if id in [O.REINDEER_ID,O.PAJAMAS_ID]:
			for y: int in [-3,0,3]: b.oval(Vector2(-2,y),Vector2(2,2),SILK)
		elif id in [O.SHRINE_ID,O.DEFAULT_ID]:
			b._flower(Vector2(-1,3),2,ink[1],ink[3])
		else:
			b.glint(Vector2(-1,2),3,ink[3])
		_cache[key] = ImageTexture.create_from_image(b.image)
	return _cache[key]


static func _layer(id: StringName, index: int, phase: int, enhanced: bool) -> ImageTexture:
	var key := "%s/%d/%d/%d" % [id, index, phase, int(enhanced)]
	if not _cache.has(key):
		var brush := new(Vector2i(108, 100), Vector2(54, 50))
		var sway: int = BOB[phase] * 2
		var wave: int = BOB[(phase + 1) % 6]
		if index == 0:
			brush._mantle(id, sway, wave, enhanced)
		else:
			brush._hat(id, sway, wave)
		_cache[key] = ImageTexture.create_from_image(brush.image)
	return _cache[key]


static func companion(id: StringName, frame: int) -> ImageTexture:
	var bob: int = BOB[posmod(frame, 6)]
	var key := "%s/companion/%d" % [id, bob]
	if not _cache.has(key):
		var brush := new(Vector2i(40, 40), Vector2(21, 12 + bob))
		brush.crown(id, Vector2.ZERO, 1.0, bob)
		if id == O.PAJAMAS_ID:
			brush._pillow(Vector2(-4, 13), 1.0)
		_cache[key] = ImageTexture.create_from_image(brush.image)
	return _cache[key]


static func mote(id: StringName, blossom: bool = false) -> ImageTexture:
	var key := "%s/mote/%d" % [id, int(blossom)]
	if not _cache.has(key):
		var brush := new(Vector2i(14, 14), Vector2(7, 7))
		var ink := colors(id)
		var at := Vector2.ZERO
		if blossom:
			brush._flower(at, 5, ink[1], ink[2], ink[0])
		else:
			match id:
				O.TRIAL_ID: brush._snow(at, 5, ink[2], ink[3])
				O.LANTERN_ID: brush._lamp(at, 0.65, 0)
				O.REINDEER_ID: brush._bell(at, 1.2, true)
				O.PAJAMAS_ID:
					brush.glint(at, 6, GOLD)
					brush.glint(at, 4, SILK)
					brush.oval(Vector2(-4, -3), Vector2(1.5, 1.5), SILK)
				O.SHRINE_ID: brush._flower(at, 4, ink[2], SILK, ink[1])
				O.NETHER_ID: brush._flame(at + Vector2(0, 2), 0.8, 1, ink)
				O.ECLIPSE_ID:
					for side: int in SIDES:
						var tip := Vector2(6 * side, -6)
						var fold := Vector2(3 * side, 1)
						var tail := Vector2(5 * side, 6)
						brush.fill(PackedVector2Array([at, tip, fold + Vector2(2 * side, -1), fold, tail]), ink[1])
						brush._line(at, tip, 2, ink[2])
						brush._line(at, tail, 1, ink[2])
						brush.dot(Vector2(side * 4, -3), ink[3])
					brush.glint(at, 2, ink[3])
				_:
					for s: int in SIDES:
						brush.oval(Vector2(s * 3, -2), Vector2(2, 3), ink[1], -0.4 * s)
						brush.oval(Vector2(s * 2, 2), Vector2(1, 2), ink[2], 0.4 * s)
						brush.dot(Vector2(s * 4, -4), ink[3], 1, 2)
						brush.dot(Vector2(s * 2, -2), ink[2], 1, 3)
					brush.dot(Vector2(0, -2), ink[3], 1, 5)
		_cache[key] = ImageTexture.create_from_image(brush.image)
	return _cache[key]


func _line(a: Vector2, b: Vector2, width: int, ink: Color) -> void:
	var n: int = maxi(1, ceili(a.distance_to(b)))
	for i: int in n + 1:
		dot(a.lerp(b, float(i) / n) - Vector2.ONE * floorf(width * 0.5), ink, width, width)


func _arc(at: Vector2, radius: Vector2, start: float, end: float, ink: Color, w: int = 1) -> void:
	var n: int = maxi(1, ceili((end - start) * maxf(radius.x, radius.y) * 1.4))
	for i: int in n + 1:
		dot(at + Vector2.from_angle(lerpf(start, end, float(i) / n)) * radius, ink, w, w)


func _flower(at: Vector2, r: float, ink: Color, light: Color, edge: Color = INK) -> void:
	for pass_no: int in 2:
		for i: int in 5:
			var tip := at + Vector2.from_angle(i * TAU / 5 - PI * 0.5) * r * 0.60
			oval(tip, Vector2.ONE * (r * 0.42 + 1 - pass_no), edge if pass_no == 0 else ink)
			if pass_no:
				dot(tip + Vector2.UP, light)
	oval(at, Vector2.ONE * r * 0.35, GOLD)
	dot(at, SILK)


func _snow(at: Vector2, r: float, mid: Color, light: Color) -> void:
	for i: int in 6:
		var ray := Vector2.from_angle(PI * 0.5 + i * TAU / 6)
		_line(at, at + ray * r, 1, mid)
		dot(at + ray * (r - 1), light, 2, 2)
	glint(at, 2, light)


func _bell(at: Vector2, k: float, lit: bool) -> void:
	oval(at, Vector2(4, 4) * k, INK)
	oval(at, Vector2(3, 3) * k, Color("#db7522"))
	oval(at - Vector2(0, k), Vector2(3, 2) * k, GOLD)
	_line(at + Vector2(-3, 1) * k, at + Vector2(3, 1) * k, 1, Color("#762e20"))
	dot(at, INK, 1, 3)
	if lit:
		glint(at - Vector2(2, 2) * k, 2, SILK)
	else:
		dot(at - Vector2(2, 2) * k, SILK, 2)


func _antlers(at: Vector2, k: float) -> void:
	for side: int in SIDES:
		var v := Vector2(k * side, k)
		for pass_no: int in 3:
			var tone: Color = [INK, Color("#e7903d"), PALE][pass_no]
			var w := maxi(1, roundi([5.0, 3.4, 1.45][pass_no] * k))
			var fork := at + Vector2(12, -6) * v
			_line(at + Vector2(5, 0) * v, fork, w, tone)
			_line(fork, at + Vector2(10, -15) * v, w, tone)
			_line(fork, at + Vector2(17, -10) * v, w, tone)
			_line(at + Vector2(17, -10) * v, at + Vector2(17, -14) * v, w, tone)
			_line(at + Vector2(7, -3) * v, at + Vector2(5, -9) * v, w, tone)
		oval(at + Vector2(6, 0) * v, Vector2(5, 2) * k, Color("#257356"), 0.6 * side)
		oval(at + Vector2(7, 0) * v, Vector2(2, 2) * k, RED)
		dot(at + Vector2(7, -1) * v, SILK)


func _flame(at: Vector2, k: float, wave: int, ink: PackedColorArray) -> void:
	for i: int in 4:
		var r: float = (5.0 - i * 1.22) * k
		oval(at + Vector2(0, i * k * 0.6), Vector2(r, r), ink[i])
		ribbon(at + Vector2(-1, 1), at + Vector2(4, -6) * k, at + Vector2(-6 + wave, -5) * k,
			at + Vector2(1 + wave * 2, -11 + 2 * i) * k, r * 1.70, ink[i], 0.77)
	glint(at + Vector2(0, 1), 2, ink[3])


func _lamp(at: Vector2, k: float, sway: int) -> void:
	oval(at, Vector2(6, 7) * k, INK)
	oval(at, Vector2(5, 6) * k, Color("#ef5920"))
	oval(at, Vector2(3, 6) * k, GOLD)
	oval(at, Vector2(1.2, 4) * k, SILK)
	for side: int in SIDES:
		_line(at + Vector2(-4, side * 6) * k, at + Vector2(4, side * 6) * k, 3, INK)
		_line(at + Vector2(-4, side * 6) * k, at + Vector2(4, side * 6) * k, 1, GOLD)
	var tip := at + Vector2(sway, 10) * k
	_line(at + Vector2(0, 7) * k, tip, 2, RED)
	_line(tip, tip + Vector2(sway, 3) * k, 2, GOLD)
	glint(at, 2, SILK)


func _bow(at: Vector2, k: float) -> void:
	for s: int in SIDES:
		var v := Vector2(s * k, k)
		for i: int in 3:
			var edge: float = 14 - i
			var h: float = 10 - i * 1.7
			var outer := at + Vector2(edge, -2) * v
			var points := curve(at, at + Vector2(edge, -h) * v, outer - Vector2(0, h * k), outer)
			points.append_array(curve(outer, outer + Vector2(0, h * k), at + Vector2(edge, h * 0.5) * v, at))
			fill(points, [INK, SILK, RED][i])
		ribbon(at, at + Vector2(5, -3) * v, at + Vector2(9, 0) * v, at + Vector2(11, 1) * v, 3 * k, Color("#9e133f"))
		_line(at + Vector2(8, -5) * v, at + Vector2(9, 2) * v, 1, SILK)
	oval(at, Vector2.ONE * 3 * k, GOLD)
	glint(at, 2, SILK)


func _cap(at: Vector2, k: float, wave: int) -> void:
	var tip := at + Vector2(-19 + wave, 5 + wave) * k
	var outer := curve(at + Vector2(11, 0) * k, at + Vector2(11, -17) * k, at + Vector2(-17, -20) * k, tip)
	outer.append_array(curve(tip, at + Vector2(-15, -5) * k, at + Vector2(-12, 0) * k, at + Vector2(-8, 1) * k))
	fill(outer, INK)
	var inner := curve(at + Vector2(10, 0) * k, at + Vector2(10, -16) * k, at + Vector2(-16, -18) * k, tip)
	inner.append_array(curve(tip, at + Vector2(-15, -8) * k, at + Vector2(-12, -2) * k, at + Vector2(-8, 0) * k))
	fill(inner, Color("#a55643"))
	oval(at - Vector2(0, 5) * k, Vector2(8, 5) * k, Color("#df8962"))
	ribbon(at + Vector2(-12, -5) * k, at + Vector2(-8, -13) * k, at + Vector2(2, -12) * k, at + Vector2(9, -6) * k, 2 * k, PALE)
	glint(at + Vector2(1, -6) * k, maxi(2, roundi(3 * k)), SILK)
	for i: int in range(-3, 4):
		oval(at + Vector2(i * 3, 0) * k, Vector2(3, 3) * k, Color("#ac5c47"))
		oval(at + Vector2(i * 3, -1) * k, Vector2(3, 2) * k, SILK)
	oval(tip, Vector2.ONE * 5 * k, INK)
	oval(tip, Vector2.ONE * 4 * k, PALE)
	oval(tip - Vector2(1, 1) * k, Vector2.ONE * 3 * k, SILK)


func _pillow(at: Vector2, k: float) -> void:
	oval(at, Vector2(7, 4) * k, Color("#9b4c41"), -0.6)
	oval(at, Vector2(6, 3) * k, Color("#f6a875"), -0.6)
	glint(at, 2, SILK)


# A separate miniature silhouette for each tiny companion. The large spirit
# draws these ornaments again at native Q resolution, including their motion.
func crown(id: StringName, at: Vector2, k: float, wave: int) -> void:
	match id:
		O.TRIAL_ID:
			_snow(at + Vector2(3, -2) * k, 5 * k, Color("#66b5ef"), SILK)
			_flower(at + Vector2(-5, 0) * k, 3 * k, RED, PALE)
		O.NETHER_ID:
			for side: int in SIDES:
				_arc(at + Vector2(0, -4 + side * 2) * k, Vector2(8, 2) * k, 0, TAU, MINT, maxi(1, roundi(k)))
				_flame(at + Vector2(8 * side, 0) * k, 0.54 * k, wave * side, colors(id))
			glint(at + Vector2(0, 1) * k, roundi(3 * k), GOLD)
		O.LANTERN_ID:
			for s: int in SIDES:
				_line(at + Vector2(0, 1) * k, at + Vector2(8 * s, -3) * k, roundi(3 * k), Color("#bd3b1e"))
				_line(at + Vector2(0, 1) * k, at + Vector2(8 * s, -3) * k, roundi(k), GOLD)
				glint(at + Vector2(8 * s, -3) * k, 2, SILK)
			_lamp(at + Vector2(0, -3) * k, k * 0.65, wave)
		O.ECLIPSE_ID:
			for s: int in SIDES:
				ribbon(at, at + Vector2(8 * s, 2) * k, at + Vector2(6 * s, -6) * k, at + Vector2(10 * s, -7) * k, 6 * k, Color("#760023"), 0.65)
				ribbon(at, at + Vector2(8 * s, 1) * k, at + Vector2(6 * s, -7) * k, at + Vector2(10 * s, -7) * k, 3 * k, RED, 0.65)
			oval(at + Vector2(0, -2) * k, Vector2(4, 4) * k, RED)
			oval(at + Vector2(1, -3) * k, Vector2(3, 3) * k, INK)
			glint(at + Vector2(0, 1) * k, 2, GOLD)
		O.SHRINE_ID:
			_bow(at, 0.7 * k)
		O.PAJAMAS_ID:
			_cap(at + Vector2(0, 1) * k, 0.7 * k, wave)
		O.REINDEER_ID:
			_antlers(at, k * 0.65)
			_bell(at + Vector2(-7 + wave, 3) * k, k * 0.65, wave > 0)
		_:
			_bow(at + Vector2(-5, 1) * k, k * 0.45)


func _hat(id: StringName, sway: int, wave: int) -> void:
	match id:
		O.TRIAL_ID:
			_line(Vector2(-11, 1), Vector2(10, 2), 2, Color("#aadfff"))
			for i: int in 7:
				oval(Vector2(-9 + i * 3, 1), Vector2(2, 1), Color.WHITE)
			_line(Vector2(-6, 0), Vector2(-14, -10), 2, INK)
			_line(Vector2(-11, -6), Vector2(-21, -6), 2, INK)
			_line(Vector2(-16, -6), Vector2(-22, -15), 2, INK)
			_snow(Vector2(-22, -15), 4, Color("#86daff"),SILK)
			_flower(Vector2(-14, -10), 3, RED, PALE)
			_flower(Vector2(-20, -6), 2, RED, SILK)
			_flower(Vector2(-9, -2), 5, Color("#ed4779"), SILK)
			_snow(Vector2(7, -3), 6, Color("#71b9ff"), Color.WHITE)
		O.NETHER_ID:
			for s: int in SIDES:
				_flame(Vector2(17 * s, -3 + sway * s), 1.25, wave * s, colors(id))
			oval(Vector2(5, -2), Vector2(3, 5), INK)
			_line(Vector2(2, -6), Vector2(8, -6), 2, GOLD)
			_line(Vector2(5, -5), Vector2(5, 3), 2, GOLD)
			glint(Vector2(5, -1), 3, MINT)
		O.LANTERN_ID:
			_lamp(Vector2(0, -13), 1.2, wave)
			for s: int in SIDES:
				_line(Vector2(0, -3), Vector2(13 * s, -6), 3, INK)
				_line(Vector2(0, -3), Vector2(13 * s, -6), 1, GOLD)
				var tip := Vector2(14 * s + sway, 7 + s * wave)
				_line(Vector2(13 * s, -6), tip, 1, GOLD)
				oval(tip - Vector2(0, 2), Vector2(2, 3), RED)
				_line(tip, tip + Vector2(wave, 5), 2, GOLD)
				glint(Vector2(13 * s, -6), 2, SILK)
		O.ECLIPSE_ID:
			crown(id, Vector2(-2, -4), 1.4, wave)
		O.SHRINE_ID:
			_bow(Vector2(-9, -7), 1.43)
			ribbon(Vector2(-14,-7),Vector2(-31,0),Vector2(-23,8),Vector2(-34,8+sway),4,SILK)
			_flower(Vector2(-7, -4), 4, Color("#ef3656"), SILK)
		O.PAJAMAS_ID:
			_cap(Vector2(0, -1), 1.24, wave)
			# The ghost mask hangs on the band, leaving both eyes free.
			oval(Vector2(-3, -2), Vector2(7, 4), INK)
			oval(Vector2(-3, -2), Vector2(6, 3), Color("#fff0df"))
			dot(Vector2(-6, -3), INK, 2, 3)
			dot(Vector2(-1, -3), INK, 2, 3)
		O.REINDEER_ID:
			_antlers(Vector2(0, -4), 1.26)
			_line(Vector2(-11, -2), Vector2(9, 0), 2, RED)
			for s: int in SIDES:
				var tip := Vector2(s * 14 + sway, 6 + s * wave)
				_line(Vector2(s * 8, -4), tip, 2, RED)
				_bell(tip, 1.1, s == wave)
		_:
			_line(Vector2(-8,-3),Vector2(-18,-9),2,INK)
			_flower(Vector2(-17,-9),3,RED,PALE)
			_flower(Vector2(-11, -3), 6, RED, Color("#ff9484"))
			_flower(Vector2(-6, -7), 3, Color("#fc5347"), PALE)
			_line(Vector2(-10, 3), Vector2(-13 + wave, 11), 1, GOLD)
			oval(Vector2(-13 + wave, 11), Vector2(1, 2), RED)
			glint(Vector2(5, -2), 2, GOLD)


func _mantle(id: StringName, sway: int, wave: int, enhanced: bool) -> void:
	var ink := colors(id)
	var neck := Vector2(-3, 14)
	match id:
		O.DEFAULT_ID, O.TRIAL_ID:
			var snow: bool = id == O.TRIAL_ID
			for s: int in SIDES:
				var tip := Vector2(-45 + s * 4, (13 + s*20 if snow else 21+s*12) + sway*2)
				var a := Vector2(-23, 18 - s * 19)
				var b := Vector2(-31 + sway, 31 + s * 11)
				var width: float = 10 if snow else 7
				ribbon(neck, a, b, tip, width + 2, Color(ink[0], 0.86), 0.29)
				ribbon(neck, a, b, tip, width, Color(ink[1], 0.68 if snow else 1.0), 0.27)
				ribbon(neck + Vector2.UP, a + Vector2.UP, b - Vector2(0, 3), tip, 2, SILK if snow else GOLD, 0.3)
				if snow:
					_snow(tip, 4, ink[2], ink[3])
				else:
					glint(tip, 2, GOLD)
		O.NETHER_ID:
			_arc(neck, Vector2(26, 26), 0, TAU, Color("#1a73d3b0"), 3)
			_arc(neck, Vector2(24, 24), 0, TAU, Color("#52fff1d9"))
			for i: int in 6:
				var point := neck + Vector2.from_angle(i * TAU / 6 + 0.14 * wave) * 26
				_flame(point, 0.7, wave, ink)
		O.LANTERN_ID:
			_arc(neck, Vector2(24, 24), 0, TAU, Color("#ffc64fc9"), 2)
			_arc(neck, Vector2(21, 21), 0, TAU, Color("#ff7935b0"))
			for i: int in 12:
				var ray := Vector2.from_angle(i * TAU / 12)
				_line(neck + ray * 24, neck + ray * (30 + i % 2 * 3), 1, GOLD)
				glint(neck + ray * (30 + i % 2 * 3), 2 if i % 2 else 3, SILK)
		O.ECLIPSE_ID:
			_arc(neck, Vector2(28, 28), -2.9, 2.1, Color("#790d36bd"), 5)
			_arc(neck, Vector2(29, 29), -2.9, 2.1, Color("#ff173ecf"), 2)
			_arc(neck, Vector2(32, 32), -2.6, -0.18, Color("#ff4a55d0"))
			for s: int in SIDES:
				var v := Vector2(s * (1.0 if enhanced else 0.78), 1)
				var tip := neck + Vector2(46 + sway, -29 if enhanced else -19) * v
				var fold := neck + Vector2(24, 5 + wave) * v
				var low := neck + Vector2(35 + sway, 26) * v
				var outline := curve(neck, neck + Vector2(6, -23) * v, tip + Vector2(-9, 12) * v, tip)
				outline.append_array(curve(tip, tip + Vector2(-4, 21) * v, fold + Vector2(18, -7) * v, fold))
				outline.append_array(curve(fold, fold + Vector2(19, 2) * v, low + Vector2(-7, -11) * v, low))
				outline.append_array(curve(low, low + Vector2(-11, -7) * v, fold + Vector2(-11, 24) * v, neck))
				fill(outline, Color("#5d0b32da"))
				for point: Vector2 in [tip, tip + Vector2(-7, 19) * v, fold, low]:
					ribbon(neck, neck + Vector2(11, -2) * v, point.lerp(neck, 0.3), point, 6, ink[2], 0.2)
					ribbon(neck, neck + Vector2(11, -2) * v, point.lerp(neck, 0.3), point, 2, ink[3], 0.2)
					glint(point, 2, RED)
		O.SHRINE_ID:
			for s: int in SIDES:
				var tip := neck + Vector2(s * 35 + sway, 8 + s * wave)
				var a := neck + Vector2(s * 14, -2)
				var b := tip + Vector2(-6 * s, 9)
				ribbon(neck, a, b, tip, 6, RED)
				ribbon(neck, a, b, tip, 3, GOLD)
				for i: int in 2:
					var start := tip + Vector2(-i * 8 * s, i * 2 - 2)
					_flower(start, 3, RED, SILK)
					for j: int in 3:
						var end := start + Vector2((4 if j % 2 == 0 else -5) * s + wave, 5)
						_line(start, end, 4, SILK)
						dot(end, RED, 2)
						start = end
		O.PAJAMAS_ID:
			for i: int in 3:
				var start := Vector2(15 + i * 8, -6 - i * 7 + sway)
				var width: int = 3 + i
				oval(start + Vector2.ONE * 2, Vector2.ONE * (5 + i), Color("#73384db0"))
				dot(start, SILK, width + 1)
				_line(start + Vector2(width, 0), start + Vector2(0, width), 1, PALE)
				dot(start + Vector2(0, width), SILK, width + 1)
			ribbon(neck,Vector2(-20,8),Vector2(-17,31),Vector2(-33+sway,25),8,Color("#da8f6c"))
			oval(Vector2(-34+sway,25),Vector2(6,5),SILK)
			glint(Vector2(-27 + sway, -4), 4, GOLD)
			glint(Vector2(-22, 12 + sway), 3, SILK)
		O.REINDEER_ID:
			var tip := Vector2(-42 + wave, 38 + sway)
			var hem := curve(tip, Vector2(-28, 39 + sway), Vector2(-13, 49), Vector2(18, 32))
			var cloth := curve(neck, Vector2(-27, 4), Vector2(-24, 26), tip)
			cloth.append_array(hem)
			fill(cloth, Color("#ae1830"))
			ribbon(neck, Vector2(-23, 13), Vector2(-29, 33), tip, 6, RED)
			ribbon(neck, Vector2(-18, 24), Vector2(-13, 32), Vector2(-29, 39), 4, Color("#700e2c"))
			for i: int in range(0, hem.size(), 2):
				oval(hem[i], Vector2(5, 4), Color("#e3b7a1"))
				oval(hem[i] - Vector2(0, 1), Vector2(4, 3), SILK)
			_bell(tip, 0.9, wave != 0)
	if enhanced:
		for i: int in 9:
			var point := neck + Vector2.from_angle(i * TAU / 9 + wave * 0.15) * Vector2(36, 26)
			glint(point, 3 if i % 2 else 2, ink[2])
			dot(point, ink[3])
