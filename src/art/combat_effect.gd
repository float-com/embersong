extends Node2D
## A short, pixel-snapped strike or impact. The opening pose is already bright
## on the exact physics tick the weapon connects, including during hitstop.

const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const FlameArt = preload("res://src/art/flame_strike_art.gd")
const Accessories = preload("res://src/art/outfit_accessories.gd")
const O = preload("res://src/core/outfit_catalog.gd")
const SWEEP_DURATION: float = preload("res://src/core/combat_constants.gd").ULTIMATE_SWEEP_DURATION
const STRIKE_FRAMES: int = 12
const ARMORY: Array[StringName] = [&"dragon", &"butterfly", &"petal", &"harvest", &"execution"]
const HOT: Color = Color(1.48, 1.14, 0.74)
const HONEY: Color = Color(1.41, 0.78, 0.31)
const PALE: Color = Color(1.15, 1.23, 1.34)

var _style: StringName
var _outfit_id: StringName
var _ink: PackedColorArray
var _tint: Color
var _reach: float
var _age: float = 0.0
var _lifetime: float
var _halo: Sprite2D
var _light: PointLight2D
var _enhanced: bool
var _gilded: bool
var _plums: int
var _anchored: bool = false
var _socket: Vector2
var _opening_offset: Vector2
var _last_contact: float = 0.0
static var _painted: Dictionary[String, ImageTexture] = {}


static func blossom_theme(caster: Node2D) -> StringName:
	if is_instance_valid(caster) and caster.has_method(&"blossom_outfit"):
		return caster.call(&"blossom_outfit")
	return O.DEFAULT_ID


static func dress_blossom(mark: Sprite2D, caster: Node2D) -> void:
	var id := blossom_theme(caster)
	if id == O.DEFAULT_ID:
		mark.texture = Pixel.asset(&"blood_blossom")
		mark.modulate = Color(1.54, 1.07, 0.92, 0.98)
	else:
		mark.texture = Accessories.mote(id, true)
		mark.modulate = Color(1.18, 1.18, 1.18)


func play(parent: Node, at: Vector2, style: StringName, direction: float, tint: Color, reach: float = 1.0,
		enhanced: bool = false, low_hp: bool = false, outfit_id: StringName = O.DEFAULT_ID) -> void:
	_outfit_id = outfit_id
	_ink = Accessories.colors(outfit_id)
	_style = style
	_reach = reach
	_enhanced = enhanced
	_gilded = low_hp and style == &"finisher"
	_plums = (7 if enhanced else 2) + (5 if style == &"finisher" else 0)
	_tint = tint if outfit_id == O.DEFAULT_ID else O.get_outfit(outfit_id).particle_color
	_tint.a = 1.0
	_lifetime = 0.25
	var radius: float = 0.34
	var offset_x: float = 0.0
	z_index = 8
	match style:
		&"dragon", &"butterfly", &"petal", &"harvest", &"execution":
			_lifetime = 0.17 if style in [&"dragon", &"butterfly"] else (0.36 if style == &"execution" else 0.24)
			radius = reach / 90.0
			offset_x = reach * 0.55
			z_index = 7
		&"thrust", &"finisher", &"sweep":
			_lifetime = 0.24 if style == &"thrust" else 0.32
			radius = reach / 74.0
			offset_x = reach * 0.63
			z_index = 7
		&"dive":
			_lifetime = 0.38
			radius = 1.12
			z_index = 4
		&"meteor":
			_lifetime = 0.25
			radius = 0.86
			z_index = -1
		&"skill", &"change":
			_lifetime = 0.57
			radius = 0.82
			z_index = 4
		&"spirit":
			_lifetime = SWEEP_DURATION
			radius = 1.03
			z_index = -1
		&"parry", &"critical", &"wall", &"death":
			_lifetime = 0.37
			radius = 0.63
		&"blossom":
			_lifetime = 0.48
			radius = 0.42
	scale.x = -1.0 if direction < 0.0 else 1.0
	var ink := CanvasItemMaterial.new()
	ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = ink if outfit_id == O.DEFAULT_ID else FlameArt.theme_material(outfit_id)
	_halo = Sprite2D.new()
	var glow := CanvasItemMaterial.new()
	glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo.material = glow
	_halo.texture = Pixel.light_texture()
	_halo.show_behind_parent = true
	_halo.position.x = offset_x
	_halo.scale = Vector2.ONE * radius
	_halo.modulate = Color(_tint, 0.22 if style in [&"parry",&"spirit"] else 0.34)
	add_child(_halo)
	if FlameArt.BOUNDS.has(style) and style != &"spirit":
		# Light the target and masonry behind Hu Tao. Her own spear light
		# already lights her face, a second close flare washes out her eyes.
		_halo.z_as_relative = false
		_halo.z_index = 3
		_light = PointLight2D.new()
		_light.range_z_max = 4
		_light.texture = Pixel.light_texture()
		_light.height = 36.0
		_light.color = Color("#ffb540") if _gilded else Color("#ff6224")
		if style in ARMORY or outfit_id != O.DEFAULT_ID:
			_light.color = _tint
		_light.texture_scale = (1.21 if enhanced else 0.90) * (1.35 if style == &"dive" else 1.0)
		add_child(_light)
		_move_flame_light(0.0)
	add_to_group(&"training_transients")
	parent.add_child(self)
	global_position = at


func bind_tip(tip: Vector2, feet: Vector2) -> void:
	# The fire texture has a contact point inside the white core. Plant the
	# arc there on contact, then slide the socket along the arc as the hand
	# rises. Moving the whole moon by the second key's height would pop it.
	if not _anchored:
		_anchored = true
		_opening_offset = tip - feet
	var pivot: Vector2 = Vector2.ZERO
	match _style:
		&"dragon", &"butterfly", &"petal", &"harvest", &"execution":
			pivot = (tip - feet + Vector2(0, 15)) * Vector2(scale.x, 1.0)
		&"thrust", &"finisher": pivot = Vector2(32, -3)
		&"sweep": pivot = Vector2(34, 4)
		&"meteor": pivot = Vector2(7, 1)
	if _style == &"sweep":
		pivot += (tip - feet - _opening_offset) * Vector2(scale.x, 1.0)
	_socket = pivot
	_last_contact = _age
	global_position = tip
	_move_flame_light(_age / _lifetime)
	queue_redraw()


func _process(delta: float) -> void:
	if HitstopManager.frozen() and _style != &"spirit":
		return
	_age += delta
	if _style == &"meteor":
		_age = fmod(_age, _lifetime)
	if _age >= _lifetime:
		queue_free()
		return
	var p: float = _age / _lifetime
	if _style != &"meteor":
		modulate.a = 1.0 - smoothstep(0.65 if _style == &"spirit" else 0.28, 1.0, p)
	if _light != null:
		_move_flame_light(p)
	queue_redraw()


func _draw() -> void:
	var p: float = clampf(_age / _lifetime, 0.0, 1.0)
	if FlameArt.BOUNDS.has(_style):
		_draw_fire(p)
		return
	match _style:
		&"blossom": _plum(p)
		&"skill", &"change": _spiral(p)
		_: _contact(p)


func _dot(at: Vector2, color: Color, width: int = 1, height: int = 1) -> void:
	draw_rect(Rect2(at.round(), Vector2(width, height)), color)


func _move_flame_light(p: float) -> void:
	var center := Vector2(_reach * (0.75 + p * 0.23), -4.0)
	match _style:
		&"sweep":
			center = Vector2(5, -21) + Vector2.from_angle(-0.1 - p * 1.9) * _reach * 0.80
		&"meteor":
			center = Vector2(6, -33)
		&"dive":
			center = Vector2(0, -6)
	_halo.position = center - _socket
	_light.position = center - _socket
	var pulse: float = 1.0 + 0.14 * sin(p * TAU)
	_light.energy = (2.33 if _enhanced else 1.21) * pulse * modulate.a


static func prepare(style: StringName, reach: float, enhanced: bool = false) -> void:
	# Front-load rasterization. Even a first-ever hit can then display a bright
	# opening pose without spending part of the short hitstop painting curves.
	var steps: int = 18 if style == &"spirit" else STRIKE_FRAMES
	for frame: int in steps:
		_texture(style, reach, enhanced, false, frame, steps)
		if style == &"finisher":
			_texture(style, reach, enhanced, true, frame, steps)


static func prepare_arc_frame(style: StringName, reach: float, enhanced: bool, frame: int) -> void:
	_texture(style,reach,enhanced,false,frame,STRIKE_FRAMES)


static func _bounds(style: StringName, reach: float) -> Rect2i:
	var rect: Rect2i = FlameArt.BOUNDS[style]
	if style == &"dive" and reach > 70:
		var half: int = ceili(reach * 1.44) + 20
		return Rect2i(-half,rect.position.y,half*2,rect.size.y)
	if style == &"spirit" and reach > 126:
		var extra: int = ceili(reach - 126)
		return Rect2i(rect.position.x-extra,rect.position.y,rect.size.x+extra,rect.size.y)
	return rect


static func _texture(style: StringName, reach: float, enhanced: bool, gilded: bool, frame: int, steps: int) -> ImageTexture:
	var key: String = "%s_%.3f_%d_%d_%d" % [style, reach, int(enhanced), int(gilded), frame]
	if not _painted.has(key):
		var bounds: Rect2i = _bounds(style,reach)
		var painter := FlameArt.new(bounds.size, -Vector2(bounds.position))
		painter.paint(style, float(frame) / steps, reach, enhanced, gilded)
		_painted[key] = ImageTexture.create_from_image(painter.image)
	return _painted[key]


func _painted_frame(p: float) -> ImageTexture:
	# Outfits and facings share rasters. Particles, light and fade keep moving
	# between key poses. The headless tests can request single frames lazily.
	var steps: int = 18 if _style == &"spirit" else STRIKE_FRAMES
	return _texture(_style, _reach, _enhanced, _gilded, clampi(floori(p * steps), 0, steps - 1), steps)


func _draw_fire(p: float) -> void:
	if _anchored:
		draw_set_transform(-_socket)
	var bounds: Rect2i = _bounds(_style,_reach)
	var brilliance: Color = Color(1.46, 1.15, 1.02) if _enhanced or _gilded else Color(1.20, 1.04, 1.0)
	if _outfit_id != O.DEFAULT_ID:
		var power: float = 1.28 if _enhanced or _gilded else 1.08
		brilliance = Color(power, power, power)
	draw_texture(_painted_frame(p), Vector2(bounds.position), brilliance)
	if _style == &"sweep" and _anchored and _age - _last_contact < 0.075:
		_draw_sweep_root(p)
	var sparks: int = 32 if _enhanced or _style == &"spirit" else 17
	if _style in ARMORY:
		_weapon_sparks(p, sparks)
		return
	var motion: float = 1.0 - (1.0 - p) * (1.0 - p)
	for i: int in sparks + _plums:
		var u: float = fposmod(i * 0.618034 + 0.13, 1.0)
		var side: float = 1.0 if i % 2 else -1.0
		var length: float = 0.52 + float((i * 7) % 13) * 0.052
		var at: Vector2
		var axis: Vector2 = Vector2.RIGHT
		match _style:
			&"meteor":
				at = Vector2(side * (14.0 + 16.0 * u), -fposmod(u + p, 1.0) * (132.0 if _enhanced else 98.0))
				axis = Vector2.UP
			&"dive":
				at = Vector2(side * _reach * (u + 0.52 * motion), -length * (12.0 + 42.0 * motion) + 24.0 * p * p)
				axis = Vector2(side, -2.0).normalized()
			&"sweep":
				var angle: float = 1.12 - u * 3.04 - motion * 0.84
				var radius: float = _reach - 9.0 + 24.0 * length * motion + (i * 19) % 24
				at = Vector2(6, -24) + Vector2.from_angle(angle) * Vector2(radius, radius * 0.69)
				at.y -= p * 12.0
				axis = Vector2.from_angle(angle - PI * 0.5)
			&"spirit":
				at = Vector2(-u * minf(168.0, 38.0 + p * 207.0), side * (14.0 + 25.0 * length) + sin(p * 8.0 + i) * 9.0)
			_:
				var spread: float = 24.0 if _style == &"finisher" else 14.0
				at = Vector2(_reach * (0.22 + 0.91 * u) + motion * length * 31.0, -4.0 + side * (6.0 + spread * length * (u + motion * 0.6)) - p * 7.0)
				axis = Vector2(1.0, side * u * 0.44).normalized()
		if i < _plums and _style != &"spirit":
			if _style == &"finisher":
				var angle: float = 2.40 * i + 0.6
				at = Vector2(_reach * 0.87, -6) + Vector2.from_angle(angle) * (12.0 + length * motion * 36.0)
				at.y += 9.0 * p * p - motion * 8.0
			_petal(at, i, p)
		else:
			var ink: Color = _tint if i % 3 == 0 else (HOT if i % 3 == 1 else HONEY)
			if _style == &"spirit" and i % 3 == 0:
				ink = Color("#77edff")
			if _outfit_id != O.DEFAULT_ID:
				ink = _ink[1 + i % 3]
			var size: int = 1 + roundi((1.0 - p) * (i % 6)) if _style not in [&"sweep", &"dive"] else 1 + i % 3
			for k: int in size:
				_dot(at - axis * k, ink)
	if _anchored and _age < 0.04:
		# One short diamond of white heat travels with the point. Let the
		# arc burn out independently when the hand starts its recovery.
		var radius: int = 1 + roundi(2.0 * (1.0 - _age / 0.04))
		for row: int in range(-radius, radius + 1):
			var width: int = radius - absi(row)
			_dot(_socket + Vector2(-width, row), HOT, width * 2 + 1)


func _weapon_sparks(p: float, count: int) -> void:
	for i: int in count:
		var spin: float = i * 2.40 + p * 1.5
		var offset: Vector2 = Vector2.from_angle(spin) * (7 + i % 6 * 3 + 19 * p)
		var at: Vector2 = Vector2(_reach * (0.48 + p * 0.37), -7 - 8 * p) + offset
		var color: Color = PALE if i % 4 == 0 else _tint
		if _outfit_id != O.DEFAULT_ID and i % 6 == 1:
			_petal(at, i, p)
		elif _style == &"butterfly" and i % 4 == 1:
			draw_texture(Pixel.asset(&"fx_butterfly"), at.round(), color * 1.28)
		elif _style == &"petal" and i % 3 == 1:
			_petal(at, i, p)
		else:
			_dot(at, color, 1 + i % 3, 1 + i % 2)


func _draw_sweep_root(p: float) -> void:
	# The real spear sweeps up *inside* the crescent. Join the socket to
	# the current ellipse, retracting the ribbon as the blade recovers.
	var phase: float = floorf(p * STRIKE_FRAMES) / STRIKE_FRAMES
	var radii: Vector2 = FlameArt.crescent_radius(_reach, sin(PI * minf(1.0, phase * 1.6)))
	var tip := _socket.round()
	var rise: float = 10.0 if tip.y < 0.0 else 6.0
	var sine: float = clampf((tip.y - rise - 12.0 + radii.y) / radii.y, -1.0, 1.0)
	var span: int = roundi(5.0 + radii.x * sqrt(1.0 - sine * sine) - tip.x)
	if span <= 0:
		return
	var tail: float = smoothstep(0.035, 0.075, _age - _last_contact)
	for x: int in range(roundi(tail * span), span + 1):
		var u: float = float(x) / span
		var curve: float = sin(PI * u)
		var at: Vector2 = tip + Vector2(x, -rise * u + curve * (2.0 if tip.y > 0 else -2.0))
		var r: int = roundi((1.0 + curve * (3.0 if _enhanced else 2.0) + u) * (1.0 - tail))
		_dot(at - Vector2(0, r), FlameArt.RED if _outfit_id == O.DEFAULT_ID else _ink[1], 1, 2 * r + 1)
		_dot(at - Vector2(0, r / 2), FlameArt.GOLD if _outfit_id == O.DEFAULT_ID else _ink[2], 1, r + 1)
		_dot(at, HOT if _outfit_id == O.DEFAULT_ID else _ink[3])


func _petal(at: Vector2, i: int, p: float) -> void:
	at.y -= 12.0 * p
	if _outfit_id != O.DEFAULT_ID:
		var r: int = 3 + i % 3
		draw_texture_rect(Accessories.mote(_outfit_id), Rect2(at.round() - Vector2.ONE * r, Vector2.ONE * r * 2), false)
		return
	if i % 4 == 2 and _style != &"meteor":
		draw_texture(Pixel.asset(&"blood_blossom"), at.round() - Vector2(5, 5), Color(1.38, 1.06, 1.0, 0.91))
		return
	var shift: int = 1 if sin(i * 2.08 + p * TAU) > 0.0 else -1
	_dot(at + Vector2(-shift, 1), Color("#ad0e35"), 2, 1)
	_dot(at, Color("#e01a33"), 3, 2)
	_dot(at + Vector2(shift, -1), Color("#ff4243"), 3, 2)
	_dot(at + Vector2(shift * 2, -2), Color("#fc6262"), 2, 1)
	_dot(at + Vector2(shift + 1, -1), Color("#ffb265"))


func _spiral(p: float) -> void:
	for i: int in 48:
		var u: float = float(i) / 48.0
		var theta: float = u * TAU * 1.6 + p * 4.8
		var radius: float = 20.0 + sin(u * PI) * 9.0 + p * 6.0
		var at := Vector2(cos(theta) * radius, 14.0 + sin(theta) * 6.0 - u * 25.0 - p * 24.0)
		_dot(at, _ink[2] if i % 3 == 0 else _tint, 2, 1 + (i % 2))
		if i % 8 == 0:
			if _outfit_id == O.DEFAULT_ID:
				draw_texture(Pixel.asset(&"fx_butterfly"), at.round() - Vector2(4, 3), _tint * 1.3)
			else:
				draw_texture(Accessories.mote(_outfit_id), at.round() - Vector2(7, 7))





func _plum(p: float) -> void:
	for i: int in 5:
		var axis := Vector2.from_angle(i * TAU / 5.0 - PI / 2.0 + p * 0.4)
		var at: Vector2 = axis * (4.0 + 11.0 * p)
		_dot(at - Vector2(2, 1), _tint, 5, 3)
		_dot(at - Vector2(1, 2), _tint, 3, 5)
		_dot(at - axis * 2, HONEY if _outfit_id == O.DEFAULT_ID else _ink[2], 2, 2)
		_dot(at + axis * 4, _tint)
	_dot(Vector2(-1, -1), HOT if _outfit_id == O.DEFAULT_ID else _ink[3], 3, 3)


func _contact(p: float) -> void:
	var big: bool = _style in [&"critical", &"parry", &"death", &"wall"]
	var core: Color = PALE if _style == &"parry" else HOT
	var count: int = 18 if big else 11
	var kick: float = 1.0 - (1.0 - p) * (1.0 - p)
	var point: float = (11.0 if big else 8.0) * (1 - smoothstep(0.0, 0.42, p))
	if point > 0.4:
		for i: int in 4:
			var ray := Vector2.from_angle(i * PI * 0.5 - 0.23)
			var wing: Vector2 = ray.orthogonal() * (point * 0.21)
			draw_colored_polygon(PackedVector2Array([-wing, ray * point, wing]), core)
		_dot(Vector2(-2, -2), core, 5, 5)
	for i: int in count:
		var ray := Vector2.from_angle(2.4 * i + 0.37)
		var length: float = (9 + (i * 11) % 25) * (1.2 if big else 0.78)
		var tip: Vector2 = ray * (3.0 + (0.18 + kick * 0.82) * length)
		tip.y += 19.0 * p * p
		tip.x += (12.0 if _style == &"wall" else 6.0) * kick
		var spark: Color = _tint if i % 3 == 1 else (core if i % 2 else HONEY)
		var width: int = 2 if big and i % 4 == 1 else 1
		for k: int in roundi((1.0 - p) * (7 if big else 4)) + 1:
			_dot(tip - ray * k, spark, width, width)
	if _style == &"parry":
		for i: int in 84:
			var ray: Vector2 = Vector2.from_angle(i * TAU / 84)
			var pos: Vector2 = ray * (10.0 + kick * 28.0)
			_dot(pos, HONEY if i % 3 else PALE, 2, 2)
			if i % 4 == 0:
				_dot(pos * 0.76, HOT)
