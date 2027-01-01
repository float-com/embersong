extends "res://src/art/procedural_pixel_factory.gd"
## Equipment is authored along +X with its grip at the origin. Each hand gets
## its own projected transform. The original Homa/parasol layers stay intact.

const Weapons = preload("res://src/core/weapon_catalog.gd")
const Extra = preload("res://src/art/arsenal_extra_art.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Brush = preload("res://src/art/pixel_brush.gd")
const Combat = preload("res://src/core/combat_constants.gd")
const HOMA_ARCS: Array[StringName] = [&"thrust", &"sweep", &"finisher", &"dive"]

const BRASS := Color("#efaf54")
const GOLD := Color("#ffe2a1")
const DARK := Color("#180f22")
const RED := Color("#e13846")
const GARNET := Color("#761e3a")
const MINT := Color("#65f7d4")
const LILAC := Color("#ba8aff")
const ROSE := Color("#ff82ae")
const BLADE := Color("#fff8db")
const REACH: Dictionary[StringName, int] = {
	Weapons.BANE: 38, Weapons.BLADES: 24, Weapons.FAN: 27, Weapons.SCYTHE: 53,
	Weapons.CROSSBOW: 31, Weapons.LONGBOW: 33, Weapons.KUNAI: 25, Weapons.WARDEN: 17, Weapons.MIRROR: 19
}
const COLORS: Dictionary[StringName, Color] = {
	Weapons.MAIN_ID: Color("#ff8034"), Weapons.OFF_ID: GOLD, Weapons.BANE: Color("#ffc342"),
	Weapons.BLADES: MINT, Weapons.FAN: ROSE, Weapons.SCYTHE: LILAC,
	Weapons.CROSSBOW: MINT, Weapons.LONGBOW: Color("#ff7962"), Weapons.KUNAI: ROSE,
	Weapons.WARDEN: Color("#ffc364"), Weapons.MIRROR: Color("#ff906d"),
	Gadgets.BOMB: Color("#ff8346"), Gadgets.LANTERN: MINT, Gadgets.SEAL: ROSE
}


static func arc_style(weapon: Weapons.Weapon, stage: int) -> StringName:
	if weapon.id == Weapons.MAIN_ID:
		return HOMA_ARCS[stage - 1]
	if weapon.id == Weapons.SCYTHE and stage == 2:
		return &"execution"
	return weapon.effect


static func arc_reach(weapon: Weapons.Weapon, reach: float, enhanced: bool) -> float:
	# For fans the hand sweep and the ranged petal volley are separate.
	if weapon.id == Weapons.FAN:
		return 58.0
	return reach * (Combat.SKILL_REACH_MULTIPLIER if enhanced else 1.0)


static func attach(body: Sprite2D, action: StringName, frame: int, pool: Array[Sprite2D],
		gear: Array[Sprite2D], id: StringName) -> Vector2:
	var clip := player_clip(action)
	apply_weapon_layers(body, clip, frame, pool)
	var side := Vector2(-1.0 if body.flip_h else 1.0, 1)
	for part: Sprite2D in gear:
		part.hide()
	if not REACH.has(id):
		return weapon_position(action, frame) * side
	# Retain open paper while hiding only the old main hand. A dash shadow
	# uses this identical path, including the left hand and the inherited dye.
	if clip != null:
		for index: int in clip.weapon_layers.size():
			if clip.weapon_layers[index].id == &"homa" or id in Weapons.GUARDS:
				pool[index].hide()
	else:
		body.texture = unarmed_frame(action, frame)
	var off: bool = id == Weapons.BLADES and action not in [&"glide", &"parry"]
	var count: int = 2 if off else 1
	while gear.size() < count:
		var layer := Sprite2D.new()
		layer.use_parent_material = true
		body.add_child(layer)
		gear.append(layer)
	var tip: Vector2
	for hand: int in count:
		var sprite: Sprite2D = gear[hand]
		var origin: Vector2
		var axis: Vector2
		var forearm: Vector2
		if clip != null and not clip.grip_anchors.is_empty() and not clip.weapon_anchors.is_empty():
			var i: int = clip.index_for(frame)
			var use_left: bool = hand == 1 and not clip.offhand_anchors.is_empty()
			var grip: Vector2 = clip.offhand_anchors[i] if use_left else clip.grip_anchors[i]
			var wrists: PackedVector2Array = clip.offhand_wrist_anchors if use_left else clip.wrist_anchors
			origin = grip - Vector2(clip.frame_size) * 0.5
			forearm = wrists[i].direction_to(grip) if not wrists.is_empty() else Vector2.RIGHT
			axis = grip.direction_to(clip.weapon_anchors[i])
		else:
			var fallback: Pose = _pose(action, posmod(frame, FRAME_COUNTS[action]))
			var grip: Vector2 = Vector2(fallback.hand if hand == 0 else fallback.body + Vector2i(14, 28))
			origin = (grip - Vector2(PLAYER_FOOT)) / body.scale - body.position * side / body.scale
			forearm = Vector2(1 - hand * 2, 0.25)
			axis = grip.direction_to(Vector2(fallback.weapon_tip))
		var angle: float = axis.angle()
		if id in Weapons.GUARDS:
			# The shield guards the open hand, not the polearm anchor.
			origin = (Vector2(14,-22) - body.position * side) / body.scale
			if clip != null and not clip.offhand_anchors.is_empty():
				origin = clip.offhand_anchors[clip.index_for(frame)] - Vector2(clip.frame_size)*.5
				origin += Vector2(10,-2) if id == Weapons.WARDEN else Vector2(17,-4)
			angle = -.08
		elif id in Weapons.LAUNCHERS:
			if clip != null and not clip.offhand_anchors.is_empty() and String(action).begins_with("attack_"):
				var lead := clip.offhand_anchors[clip.index_for(frame)] - Vector2(clip.frame_size)*.5
				if lead.x>origin.x: origin = lead
				origin += Vector2(4.0,2.0)
			if id == Weapons.CROSSBOW:
				origin.x = maxf(origin.x,(7.0-body.position.x*side.x)/body.scale.x)
			angle = 0.0 if String(action).begins_with("attack_") else -.24 + .12 * axis.y
			if id == Weapons.KUNAI:
				angle = forearm.angle() * .45
		elif id == Weapons.BLADES:
			angle = lerp_angle(axis.angle(), forearm.angle(), 0.64) - 0.48
			if hand == 1:
				angle = forearm.angle() + (0.95 if forearm.x > 0.0 else -0.60)
		elif id == Weapons.FAN:
			angle = lerp_angle(axis.angle(), forearm.angle(), 0.52) - 0.45
			if action == &"idle":
				angle = -0.45
		elif id == Weapons.SCYTHE:
			# The hook turns edge-down through the chop, then recoils.
			if action == &"attack_3":
				angle += [-0.15, 0.36, -1.26, -0.47, 0.10, 0.12, -0.21, -0.37][mini(frame, 7)]
			elif axis.x < 0.0:
				angle += 0.12
		var zoom: float = 0.60
		var end := Vector2(REACH[id], -2.0 if id == Weapons.BLADES else 0.0)
		if id == Weapons.SCYTHE:
			end = Vector2(52, 0)
		if id in Weapons.GUARDS:
			zoom = .70 if id == Weapons.WARDEN else .63
		elif id == Weapons.CROSSBOW:
			zoom = .51
		elif id == Weapons.KUNAI:
			zoom = .48
		elif id == Weapons.LONGBOW and not String(action).begins_with("attack_"):
			end = Vector2(-8, -34)
		sprite.texture = weapon(id, 1 if id == Weapons.LONGBOW and String(action).begins_with("attack_") else hand)
		sprite.flip_h = body.flip_h
		sprite.scale = Vector2.ONE * zoom / body.scale
		sprite.position = origin * side
		sprite.rotation = angle * side.x
		sprite.show_behind_parent = hand == 1 or (axis.x < -0.15 and id != Weapons.FAN and id not in Weapons.NEW_GEAR)
		sprite.show()
		if hand == 0:
			tip = body.position + (origin * body.scale + end.rotated(angle) * zoom) * side
	return tip


static func weapon(id: StringName, hand: int = 0) -> CanvasTexture:
	return generated_asset(StringName("arm_%s_%d" % [id, hand]), _draw_arm.bind(id, hand))


static func _draw_arm(id: StringName, hand: int) -> Image:
	if id in Weapons.NEW_GEAR:
		return Extra.arm(id, hand != 0)
	var size := Vector2i(116, 84) if id == Weapons.SCYTHE else Vector2i(84, 64)
	var b := Brush.new(size, Vector2(size) * 0.5)
	match id:
		Weapons.BANE:
			_handle(b, -22, 28)
			_poly_at(b, [15,0, 22,-7, 21,-3, 32,-6, 38,0, 24,7, 24,4, 17,5], DARK)
			_poly_at(b, [17,0, 21,-5, 21,-1, 32,-4, 38,0, 25,5, 26,2, 18,4], BRASS)
			_poly_at(b, [23,0, 32,-3, 38,0, 29,1, 24,4], RED)
			_poly_at(b, [24,0, 32,-2, 38,0, 29,0], BLADE)
			b.ribbon(Vector2(22,-2),Vector2(13,-8),Vector2(13,-1),Vector2(6,-8),4.2,GARNET,0.7)
			b.ribbon(Vector2(22,-3),Vector2(12,-8),Vector2(12,-2),Vector2(6,-8),2.5,RED,0.7)
			b.glint(Vector2(24,0), 2, GOLD)
		Weapons.BLADES:
			var cold: Color = MINT if hand == 0 else LILAC
			_handle(b, -8, 7)
			_poly_at(b, [3,0, 11,-4, 24,-7, 21,-1, 14,4, 9,4, 2,2], DARK)
			_poly_at(b, [5,0, 22,-6, 19,-1, 13,3, 8,3], cold)
			_poly_at(b, [7,0, 21,-5, 13,1], Color("#316488"))
			b.ribbon(Vector2(7,2),Vector2(12,5),Vector2(22,-2),Vector2(24,-7),1.7,BLADE)
			for side: int in [-1, 1]:
				_poly_at(b, [3,0, 1,7*side, 5,5*side, 7,0], BRASS)
				b.dot(Vector2(3,4*side),cold,2)
			b.glint(Vector2(5,0), 2, BLADE)
		Weapons.FAN:
			for segment: int in 11:
				var a := Vector2.from_angle(-1.06 + segment * 0.19)
				var d := a.rotated(0.20)
				b.fill(PackedVector2Array([Vector2.ZERO, a * 28, d * 28]), DARK)
				b.fill(PackedVector2Array([a * 8, a * 26, d * 26, d * 8]), RED if segment % 2 else GARNET)
				b.fill(PackedVector2Array([a * 22, a * 24, d * 24, d * 22]), GOLD)
				_rod(b, Vector2.ZERO, a * 27, BRASS, 1)
			_rod(b, Vector2.ZERO, Vector2.from_angle(1.04) * 27, GOLD, 2)
			for p: Vector2 in [Vector2(18,-6),Vector2(13,6),Vector2(17,1)]:
				_bloom(b, p, ROSE)
			b.oval(Vector2(3,0),Vector2(3,3),BRASS)
			b.glint(Vector2(3,0),2,BLADE)
			b.ribbon(Vector2.ZERO,Vector2(-7,3),Vector2(-2,10),Vector2(-10,11),3.6,RED,0.65)
		Weapons.SCYTHE:
			_handle(b, -30, 49)
			_poly_at(b, [31,2, 38,-4, 35,-9, 46,-6, 52,-11, 51,-5, 56,-2, 49,5, 44,4], DARK)
			_poly_at(b, [34,1, 44,-2, 39,-7, 49,-4, 51,-7, 50,1, 42,5], BRASS)
			var edge: PackedVector2Array = b.curve(Vector2(50,-6),Vector2(63,15),Vector2(42,33),Vector2(9,36))
			edge.append_array(b.curve(Vector2(9,36),Vector2(29,29),Vector2(48,13),Vector2(36,1)))
			b.fill(edge, DARK)
			b.ribbon(Vector2(46,-2),Vector2(57,18),Vector2(33,31),Vector2(10,36),15,Color("#563576"),0.36)
			b.ribbon(Vector2(50,-2),Vector2(58,17),Vector2(38,32),Vector2(10,36),6,LILAC,0.33)
			b.ribbon(Vector2(49,-1),Vector2(56,19),Vector2(32,32),Vector2(10,36),2.1,BLADE,0.36)
			b.ribbon(Vector2(42,1),Vector2(47,15),Vector2(37,19),Vector2(34,25),3.4,BRASS)
			b.ribbon(Vector2(40,5),Vector2(29,11),Vector2(35,19),Vector2(20,21),4,RED,0.7)
			b.oval(Vector2(46,0), Vector2(5,5), DARK)
			b.oval(Vector2(46,0), Vector2(4,4), BRASS)
			b.oval(Vector2(46,0), Vector2(3,3), GARNET)
			b.glint(Vector2(46,0), 2, LILAC)
	# The fist on the body plane remains visible through the wrap.
	b.dot(Vector2(-2,-2),Color.TRANSPARENT,4,4)
	return b.image


static func _handle(b: Brush, start: int, end: int) -> void:
	b.dot(Vector2(start,-2),DARK,end-start,5)
	b.dot(Vector2(start,-1),Color("#703034"),end-start,3)
	b.dot(Vector2(start,-1),Color("#bd7551"),end-start)
	for i: int in range(start, end, 9):
		b.dot(Vector2(i,-2),BRASS,2,5)
		b.dot(Vector2(i,-2),GOLD,1)
	b.oval(Vector2(start,0), Vector2(4,3), DARK)
	b.oval(Vector2(start,0), Vector2(3,2), BRASS)
	b.dot(Vector2(start-1,-1),RED,2,2)


static func _poly_at(b: Brush, points: Array[int], color: Color) -> void:
	var path := PackedVector2Array()
	for i: int in range(0, points.size(), 2):
		path.append(Vector2(points[i], points[i+1]))
	b.fill(path, color)


static func _rod(b: Brush, a: Vector2, d: Vector2, tint: Color, size: int) -> void:
	_line(b.image, Vector2i((b.origin + a).round()), Vector2i((b.origin + d).round()), tint, size)


static func _bloom(b: Brush, at: Vector2, tint: Color) -> void:
	for i: int in 5:
		b.dot(at + Vector2.from_angle(i * TAU / 5) * 2.0, tint, 2, 2)
	b.dot(at, GOLD, 2, 2)


static func icon(id: StringName) -> CanvasTexture:
	match id:
		Weapons.MAIN_ID: return asset(&"spear_icon")
		Weapons.OFF_ID: return asset(&"umbrella_icon")
	return generated_asset(StringName("icon_" + String(id)), _draw_icon.bind(id))


static func _draw_icon(id: StringName) -> Image:
	if id in Weapons.NEW_GEAR:
		return Extra.icon(id)
	var b := Brush.new(Vector2i(32,32), Vector2(16,16))
	match id:
		Weapons.BANE:
			_rod(b, Vector2(-11,12),Vector2(6,-6),DARK,5)
			_rod(b, Vector2(-11,12),Vector2(7,-7),BRASS,3)
			_poly_at(b, [-3,1,-1,-9,1,-6,13,-14,10,-2,3,3,3,7], BRASS)
			_poly_at(b, [0,-1,12,-13,6,-1,2,2], RED)
			b.ribbon(Vector2(2,-3),Vector2(-8,-11),Vector2(-5,0),Vector2(-15,-3),5,RED)
			b.glint(Vector2(3,-4),3,GOLD)
		Weapons.BLADES:
			for side: int in [-1,1]:
				_rod(b, Vector2(-10*side,12),Vector2(3*side,-3),BRASS,3)
				_poly_at(b, [0,1, 13*side,-14, 11*side,-4, 5*side,1, 1*side,3], MINT if side == 1 else LILAC)
				_rod(b, Vector2(-2*side,-2),Vector2(5*side,4),GOLD,2)
			b.glint(Vector2(6,-5),3,BLADE)
		Weapons.FAN:
			for i: int in 9:
				var a: Vector2 = Vector2.from_angle(-2.53 + i * 0.21)
				var d: Vector2 = a.rotated(0.23)
				var root := Vector2(0,10)
				b.fill(PackedVector2Array([root, root+a*19, root+d*19]), RED if i%2 else GARNET)
				_rod(b, root+a*19, root+d*19, GOLD, 2)
				_rod(b, root, root+a*16, BRASS, 1)
			_bloom(b, Vector2(-3,-3),ROSE)
		Weapons.SCYTHE:
			_rod(b, Vector2(-10,13), Vector2(8,-12), BRASS,3)
			b.ribbon(Vector2(5,-9),Vector2(14,0),Vector2(7,7),Vector2(-4,11),10,LILAC,0.6)
			b.ribbon(Vector2(7,-10),Vector2(17,0),Vector2(7,7),Vector2(-4,11),2,BLADE)
			b.glint(Vector2(6,-9),4,GOLD)
		Gadgets.BOMB:
			b.oval(Vector2(0,3),Vector2(11,10),GARNET)
			b.oval(Vector2(0,1),Vector2(10,9),GOLD)
			b.oval(Vector2(-1,0),Vector2(9,8),BLADE)
			for x: int in [-5,3]:
				b.dot(Vector2(x,-1),DARK,2,4)
			b.dot(Vector2(-2,4),RED,4,2)
			b.glint(Vector2(6,-10),4,BRASS)
			_bloom(b, Vector2(-5,9),RED)
		Gadgets.LANTERN:
			b.oval(Vector2.ZERO,Vector2(9,10),Color("#287e86"))
			b.oval(Vector2.ZERO,Vector2(7,9),MINT)
			b.oval(Vector2.ZERO,Vector2(3,8),BLADE)
			for y: int in [-10,8]:
				b.dot(Vector2(-6,y),BRASS,13,3)
				b.dot(Vector2(-4,y),GOLD,9,1)
			b.dot(Vector2(-1,11),RED,3,4)
		Gadgets.SEAL:
			_poly_at(b, [-12,-10,3,-14,11,10,-4,14],BRASS)
			_poly_at(b, [-10,-9,2,-12,9,9,-3,12],GOLD)
			_bloom(b, Vector2(-2,-4),RED)
			_rod(b,Vector2(-1,0),Vector2(3,8),GARNET,2)
			_rod(b,Vector2(-3,5),Vector2(5,2),RED,2)
	return b.image
