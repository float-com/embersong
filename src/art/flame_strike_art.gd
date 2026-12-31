extends "res://src/art/pixel_brush.gd"
## Each bounding rect is in world units relative to the hit origin. No relation
## to the player's source canvas, zoom, collision shape, or playback fps.

const BOUNDS: Dictionary[StringName, Rect2i] = {
	&"dragon": Rect2i(-20, -47, 119, 80),
	&"butterfly": Rect2i(-32, -64, 112, 104),
	&"petal": Rect2i(-28, -70, 125, 111),
	&"harvest": Rect2i(-44, -84, 162, 125),
	&"execution": Rect2i(-64, -117, 206, 155),
	&"thrust": Rect2i(-8, -39, 104, 70),
	&"sweep": Rect2i(-53, -108, 150, 132),
	&"finisher": Rect2i(-8, -52, 132, 96),
	&"meteor": Rect2i(-52, -154, 110, 166),
	&"dive": Rect2i(-106, -84, 212, 106),
	&"spirit": Rect2i(-176, -51, 185, 106)
}
const WINE := Color("#a9103c")
const RED := Color("#ef1826")
const SCARLET := Color("#ff421a")
const FIRE := Color("#ff7b21")
const GOLD := Color("#ffc347")
const LIGHT := Color("#ffe883")
const WHITE := Color("#fffad5")
const BLUE := Color("#2b69db")
const AQUA := Color("#3acbeb")
const ICE := Color("#b9fff8")
const Accessories = preload("res://src/art/outfit_accessories.gd")

# Share all the geometric strike keyframes across outfits. A four-stop ramp
# restores shadow, body, edge and core in the active canvas color space.
# Tiny texture motifs and solid rects are already authored in theme colors.
static var _shader: Shader
static var _ramps: Dictionary[StringName, ShaderMaterial] = {}


static func theme_material(id: StringName) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform vec4 shadow_ink : source_color;
uniform vec4 body_ink : source_color;
uniform vec4 edge_ink : source_color;
uniform vec4 core_ink : source_color;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 src = texture(TEXTURE, UV);
	if (TEXTURE_PIXEL_SIZE.x < 0.03125) {
		float v = dot(src.rgb, vec3(0.265, 0.595, 0.14));
		vec3 c = mix(shadow_ink.rgb, body_ink.rgb, smoothstep(0.15, 0.37, v));
		c = mix(c, edge_ink.rgb, smoothstep(0.37, 0.67, v));
		src.rgb = mix(c, core_ink.rgb, smoothstep(0.67, 0.94, v));
	}
	COLOR = tint * src;
}
"""
	if not _ramps.has(id):
		var ramp := ShaderMaterial.new()
		ramp.shader = _shader
		var ink := Accessories.colors(id)
		ramp.set_shader_parameter(&"shadow_ink", ink[0])
		ramp.set_shader_parameter(&"body_ink", ink[1])
		ramp.set_shader_parameter(&"edge_ink", ink[2])
		ramp.set_shader_parameter(&"core_ink", ink[3])
		_ramps[id] = ramp
	return _ramps[id]

var p: float
var reach: float
var power: float
var gilded: bool
var _arc_center: Vector2
var _arc_radius: Vector2
var _arc_from: float
var _arc_to: float
var _arc_width: float


func paint(style: StringName, progress: float, length: float, enhanced: bool, low_hp: bool) -> void:
	p = progress
	reach = length
	power = 1.34 if enhanced else 1.0
	gilded = low_hp and style == &"finisher"
	match style:
		&"dragon": _dragon()
		&"butterfly": _wings()
		&"petal": _petals()
		&"harvest", &"execution": _hook(style == &"execution")
		&"thrust", &"finisher": _pierce(style == &"finisher")
		&"sweep": _crescent()
		&"meteor": _meteor()
		&"dive": _fissure()
		&"spirit": _wake()


func _dragon() -> void:
	var stride: float = reach + 17.0
	for side: int in [-1, 1]:
		var tip := Vector2(stride, -4 + side * (4 + p * 5))
		var tail := Vector2(-4 + 37 * p, -6 + side * 12 * power)
		var a := Vector2(stride * 0.42, -4 - side * 9 * power)
		var b := Vector2(stride * 0.76, -4 + side * 16 * power)
		ribbon(tail, a, b, tip, 9 * power, RED, 0.17)
		ribbon(tail, a, b, tip, 5 * power, GOLD)
		ribbon(tail - Vector2(0,1), a, b, tip + Vector2(6,0), 2 * power, WHITE)
		for i: int in 4:
			var at := Vector2((0.24 + i * 0.17 + p * 0.14) * stride, -3 + side * (15 - 2 * i))
			fill(PackedVector2Array([at, at + Vector2(-6,side*5), at + Vector2(-4,0), at + Vector2(-9,-side*4)]), FIRE)
	var spark := Vector2(stride + 6, -4)
	ribbon(Vector2(4,0), Vector2(9,3), Vector2(stride, -7), spark, 6 * power, GOLD)
	ribbon(Vector2(5,0), Vector2(9,2), Vector2(stride, -7), spark + Vector2(6,0), 2 * power, WHITE)
	glint(spark, 5, WHITE)


func _wings() -> void:
	# Mirror the two swipes around their crossing, like butterfly wings.
	for side: int in [-1, 1]:
		var mint: bool = side > 0
		var tint: Color = Color("#4cf2ca") if mint else Color("#d7a1ff")
		var center := Vector2(reach * 0.63, -9)
		var tail: Vector2 = center + Vector2(-37 + p * 28, side * 29 * power)
		var tip: Vector2 = center + Vector2(24 + 8 * p, -side * 31 * power)
		var a: Vector2 = center + Vector2(4, side * 24)
		var b: Vector2 = center + Vector2(18 + p * 14, -side * 9)
		var width: float = power * (1.0 - 0.6 * p)
		ribbon(tail, a, b, tip, 13 * width, Color("#247882") if mint else Color("#7944b7"))
		ribbon(tail, a + Vector2(2, 0), b, tip, 8 * width, tint)
		ribbon(tail, a + Vector2(6, 0), b + Vector2(4, 0), tip, 3 * width, ICE if mint else WHITE)
		ribbon(tail + Vector2(4,0), a - Vector2(14,0), b - Vector2(6,0), tip, 1.6 * width, tint)
		for i: int in 3:
			var wing := center + Vector2(i*10 + p*16, (12 + 4*i)*side)
			oval(wing, Vector2(1.5,3), tint, -side * 0.7)
	glint(Vector2(reach * 0.85, -9), 5, WHITE)


func _petals() -> void:
	var rose := Color("#ff65a0")
	for i: int in 3:
		var y: float = (i - 1) * 25 * power
		var root := Vector2(4, 2)
		var tip := Vector2(54 + p * 22 - absf(y * 0.32), y - 6)
		var a := Vector2(21, 3 + y * 0.6)
		var b := Vector2(37, y - 18)
		ribbon(root, a, b, tip, 10 * power, WINE)
		ribbon(root, a, b, tip, 6 * power, rose)
		ribbon(root, a, b - Vector2(0,2), tip, 2.4 * power, WHITE)
		for petal: int in 5:
			var at := tip + Vector2.from_angle(petal * TAU / 5.0 + p * 4) * 4
			oval(at, Vector2(2, 2), rose)
		glint(tip, 3, LIGHT)


func _hook(chop: bool) -> void:
	var violet := Color("#aa64ff")
	var edge := Color("#ffe3ff")
	_arc_center = Vector2(4, -22) if chop else Vector2(6, -9)
	_arc_radius = Vector2(reach + 8, 69 * power if chop else 32 * power)
	_arc_from = -2.20 + p * 1.72 if chop else -1.74 + p * 0.8
	_arc_to = 0.51 + p * 0.15 if chop else 1.48 + p * 0.44
	_arc_width = (26.0 if chop else 16.0) * power * (1.0 - p * 0.65)
	_arc_band(0.0, 1.0, -0.14, 1.0, Color("#462360"))
	_arc_band(0.0, 1.0, -0.09, 0.73, Color("#953e95"))
	_arc_band(0.0, 1.0, -0.04, 0.57, violet)
	_arc_band(0.15, 1.0, -0.03, 0.19, edge)
	_arc_band(0.08, 0.92, -0.36, -0.28, RED)
	_arc_band(0.24, 0.84, 0.81, 0.99, FIRE)
	_arc_band(0.41, 0.91, 0.84, 0.90, GOLD)
	for i: int in 7:
		var u: float = 0.22 + 0.102 * i
		ribbon(_arc(u,0.10), _arc(u,1.11), _arc(u-0.06,1.20), _arc(u-0.11,1.28), 8*power, violet)
		ribbon(_arc(u,0.13), _arc(u,0.74), _arc(u-0.05,0.82), _arc(u-0.11,1.28), 2*power, edge)
		glint(_arc(u, -0.42), i % 4 + 1, edge)
	if chop:
		var root := Vector2(reach * 0.82, 13)
		for i: int in 6:
			var at := root + Vector2((i - 3) * 12, -18 - sin(i * 4.3) * 16.0 - p * 17.0)
			ribbon(root, root + Vector2.UP * 6, at, at + Vector2.UP * 6, 7, RED, 0.42)
			ribbon(root, root + Vector2.UP * 6, at, at + Vector2.UP * 6, 3, GOLD, 0.47)
		glint(root, 9, WHITE)


func _pierce(heavy: bool) -> void:
	var flare: float = sin(minf(1.0, p * 1.9) * PI)
	var tail: float = 10.0 + reach * smoothstep(0.25, 1.0, p) * 0.68
	var length: float = reach + (12.0 if heavy else 7.0) + (5.0 + flare * 7.0) * power
	var radius: float = (11.0 if heavy else 7.0) * power * (1.0 + 0.2 * flare) * (1.0 - p * 0.75)
	var shaft := Vector2(tail, -0.5)
	var tip := Vector2(length, -4 if heavy else -7)
	var mid: Vector2 = shaft.lerp(tip, 0.50)
	if heavy:
		_helix(shaft, tip, radius, false)
	# Forks stream back toward the grip, with a gap above the spear shaft.
	for side: int in [-1, 1]:
		# The underside folds back above the ground line at full extension.
		var up := Vector2(0, side * radius * (0.76 if heavy and side > 0 else 1.0))
		var spread: float = 1.24 + 0.28 * sin(p * TAU + side * 1.2)
		var end: Vector2 = shaft + Vector2(2 + side * 3.0, 0) + up * spread
		var root: Vector2 = shaft.lerp(tip, 0.78)
		var crest: Vector2 = mid + up * (1.65 - side * 0.19)
		ribbon(root, crest, end + Vector2(6, 0) - up * 0.9, end, radius * 0.8, RED, 0.27)
		ribbon(root, crest - up * 0.20, end + Vector2(9, 0) - up * 0.8, end, radius * 0.37, FIRE)
		ribbon(shaft.lerp(tip, 0.92), mid + up * 1.4, mid + up * 2.0, end + Vector2(5, 0) + up * 0.42, (2.6 if gilded else 1.55) * power, GOLD if gilded else SCARLET)
		var wisp: Vector2 = mid - Vector2(side * 4.0, 0) + up * (1.9 + sin(p * 7 + side) * 0.27)
		ribbon(root, mid + up * 1.5, wisp + Vector2(4, 0) - up * 0.68, wisp - Vector2(11, 0), 3.8 * power, RED)
		ribbon(root, mid + up * 1.6, wisp + Vector2(4, 0) - up * 0.68, wisp - Vector2(9, 0), 1.5 * power, GOLD)
		# Cut facets give the shock front a barbed, spear-like silhouette.
		fill(PackedVector2Array([shaft, mid + up * 0.68, mid + up * 1.12 - Vector2(3, 0),
			tip, mid - up * 0.10]), RED)
		fill(PackedVector2Array([shaft, mid + up * 0.46, mid + up * 0.93, tip, mid]), FIRE)
		fill(PackedVector2Array([shaft, mid + up * 0.31, mid + up * 0.69, tip, mid]), GOLD)
		ribbon(shaft - Vector2(2, 0), mid + up * 0.31, mid + up * 0.81, tip, radius * 0.25, LIGHT)
		ribbon(mid + up * 0.30, mid + up * 0.96, mid + Vector2(8, 0) + up * 0.52,
			tip + Vector2(6, 0), 1.5, WHITE if gilded else LIGHT)
	ribbon(shaft, mid + Vector2(1, -2), mid + Vector2(1, 3), tip, radius * 0.50, LIGHT, 0.45)
	ribbon(shaft - Vector2(2, 0), mid, mid, tip + Vector2(5, 0), radius * 0.25, WHITE, 0.47)
	if heavy:
		_helix(shaft, tip, radius, true)
	if p < 0.55:
		glint(tip - Vector2(4, 0), 6 if heavy else 4, WHITE)
		glint(mid - Vector2(3, radius * 0.52), 3, WHITE)


func _helix(start: Vector2, tip: Vector2, radius: float, front: bool) -> void:
	# A moving double helix. Occlude the far half with the piercing core.
	for strand: int in 2:
		var a := PackedVector2Array()
		var b := PackedVector2Array()
		var c := PackedVector2Array()
		var d := PackedVector2Array()
		for i: int in 65:
			var u: float = float(i) / 64.0
			var phase: float = u * TAU * 1.48 - p * TAU * 1.6 + PI * strand
			var near: bool = cos(phase) > 0.0
			var width: float = sin(u * PI) * radius * (0.31 + 0.05 * cos(phase)) if near == front else 0.0
			var point: Vector2 = start.lerp(tip, u)
			point.y += sin(phase) * radius * (1.64 - u * 0.92)
			a.append(point - Vector2(0, width))
			b.append(point + Vector2(0, width))
			c.append(point - Vector2(0, width * 0.33))
			d.append(point - Vector2(0, width * 0.68))
		_band(a, b, RED if front else WINE)
		_band(a, c, GOLD if gilded else FIRE)
		_band(a, d, WHITE if gilded else LIGHT)


func _band(outside: PackedVector2Array, inside: PackedVector2Array, color: Color) -> void:
	var polygon: PackedVector2Array = outside.duplicate()
	var back: PackedVector2Array = inside.duplicate()
	back.reverse()
	polygon.append_array(back)
	fill(polygon, color)

static func crescent_radius(length: float, peak: float) -> Vector2:
	return Vector2(length + 4.0 + peak * 5.0, length * 0.70 + 4.0 + peak * 3.0)


func _crescent() -> void:
	var peak: float = sin(PI * minf(1.0, p * 1.6))
	_arc_radius = crescent_radius(reach, peak)
	_arc_center = Vector2(5, 12.0 - _arc_radius.y)
	_arc_from = 1.42 - 2.06 * smoothstep(0.12, 0.97, p)
	_arc_to = -1.38 - 0.67 * smoothstep(0.0, 0.28, p) - 0.58 * p
	_arc_width = (16.0 + peak * 3.0) * power * (1.0 - 0.74 * smoothstep(0.24, 1.0, p))
	# A detached outer rim, ragged burning center, and a narrow white-hot edge.
	_arc_band(0.10, 0.87, -0.43, -0.31, RED)
	_arc_band(0.28, 0.70, -0.38, -0.34, GOLD)
	_arc_band(0.02, 0.36, -0.28, -0.18, FIRE)
	_arc_band(0.0, 1.0, -0.10, 1.0, WINE)
	_arc_band(0.01, 1.0, -0.07, 0.88, RED)
	for i: int in 7:
		var u: float = 0.16 + i * 0.118 + 0.025 * sin(p * 9.0 + i * 3.1)
		var h: float = 1.16 + 0.16 * sin(i * 2.31 + p * 12.4)
		ribbon(_arc(u + 0.08, 0.28), _arc(u, 1.6), _arc(u - 0.14, 0.62),
			_arc(u - 0.12, h), _arc_width * 0.52, RED)
		ribbon(_arc(u + 0.08, 0.34), _arc(u, 1.12), _arc(u - 0.05, 0.64),
			_arc(u - 0.09, h * 0.86), _arc_width * 0.23, SCARLET)
	_arc_band(0.0, 1.0, 0.02, 0.70, SCARLET)
	_arc_band(0.07, 0.98, 0.04, 0.48, FIRE)
	_arc_band(0.0, 1.0, -0.015, 0.31, GOLD)
	_arc_band(0.10, 1.0, 0.01, 0.22, LIGHT)
	_arc_band(0.20, 0.99, 0.03, 0.14, WHITE)
	_arc_band(0.16, 0.52, 0.60, 0.68, GOLD)
	_arc_band(0.53, 0.87, 0.50, 0.59, LIGHT)
	_arc_band(0.04, 0.46, 1.21, 1.36, SCARLET)
	_arc_band(0.36, 0.80, 1.18, 1.27, FIRE)
	# The inner flame tears open into curls as the edge accelerates upward.
	# Transparent slivers keep the target visible through the hottest pose.
	for i: int in 4:
		var u: float = 0.28 + i * 0.17 + 0.022 * sin(i * 1.43 + p * 14.0)
		var dst := _arc(u - 0.14, 1.51)
		ribbon(_arc(u + 0.074, 0.63), _arc(u - 0.025, 1.25), _arc(u - 0.07, 0.63), dst,
			(5.1 + i % 3) * power, Color.TRANSPARENT)
		ribbon(_arc(u + 0.09, 0.34), _arc(u - 0.025, 1.06), _arc(u - 0.074, 0.63), dst,
			3.3 * power, FIRE)
		ribbon(_arc(u + 0.09, 0.38), _arc(u - 0.025, 1.04), _arc(u - 0.06, 0.62), dst,
			1.4 * power, LIGHT)
	for i: int in 6:
		var u: float = 0.11 + i * 0.14
		var dst: Vector2 = _arc(u - 0.092, -0.62 - 0.19 * sin(9 * p + i * 3))
		ribbon(_arc(u + 0.046, 0.12), _arc(u, -0.61), _arc(u - 0.07, -0.16), dst, 5.3 * power, RED)
		ribbon(_arc(u + 0.027, 0.11), _arc(u, -0.5), _arc(u - 0.07, -0.18), dst, 2.0 * power, FIRE)
		var light: Vector2 = _arc(u, 0.09)
		if i % 2 == 0:
			glint(light, 4, WHITE)


func _arc(u: float, inset: float) -> Vector2:
	var angle: float = lerpf(_arc_from, _arc_to, u)
	var taper: float = pow(maxf(0.0, sin(PI * u)), 0.76)
	var depth: float = _arc_width * inset * taper
	return _arc_center + Vector2.from_angle(angle) * (_arc_radius - Vector2(depth, depth * 0.86))


func _arc_band(start: float, end: float, outer: float, inner: float, color: Color) -> void:
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for i: int in 49:
		var f: float = i / 48.0
		var u: float = lerpf(start, end, f)
		var width: float = inner - outer
		if end < 0.98:
			width *= sin(PI * f)
		a.append(_arc(u, outer))
		b.append(_arc(u, outer + width))
	_band(a, b, color)


func _meteor() -> void:
	var height: float = 87.0 * power
	var width: float = 15.0 * power
	for side: int in [-1, 1]:
		var x: float = width * side
		var root := Vector2(7, 1)
		# A hollow cone leaves the actor and pole clear in the foreground.
		var tip := Vector2(x * (0.92 + 0.31 * sin(p * TAU + side)), -height)
		var knee := Vector2(x * 1.8, -height * 0.50)
		var bend := Vector2(x * 0.32, -height * 0.70)
		ribbon(root, knee, bend, tip, width, RED, 0.22)
		ribbon(root, knee * 0.88, bend, tip, width * 0.66, FIRE, 0.26)
		ribbon(root, knee * 0.92, bend, tip, width * 0.35, GOLD, 0.24)
		ribbon(root, knee * 0.89, bend, tip.lerp(bend, 0.59), width * 0.21, WHITE)
		for i: int in 5:
			var u: float = fposmod(p + i * 0.236 + side * 0.078, 1.0)
			var point := Vector2(x * (1.05 + sin(i * 4.0 + p * TAU) * 0.41), -height * u)
			var end: Vector2 = point + Vector2(x * 0.91, -height * 0.32)
			var c: Vector2 = point.lerp(end, 0.74) - Vector2(x * 0.69, 0)
			ribbon(point, point + Vector2(x, -7), c, end, (1 - u) * 8.0 * power, SCARLET)
			ribbon(point, point + Vector2(x, -12), c, end, (1 - u) * 3.0 * power, GOLD)
			glint(point + Vector2(x, -9), 1 + i % 3, GOLD if i % 2 else RED)
		dot(Vector2(x * 1.54, -height * (0.72 + 0.07 * side)), LIGHT, 1, roundi(height * 0.40))
		var stream := Vector2(7.0 + x * 0.51, -height * (0.91 + 0.16 * cos(TAU * p + side)))
		var ember := Vector2(7, -3)
		ribbon(ember, ember + Vector2(x * 1.1, -32), stream + Vector2(-x * 0.9, 12), stream, 11 * power, SCARLET)
		ribbon(ember, ember + Vector2(x * 0.8, -32), stream + Vector2(-x * 0.8, 16), stream, 7 * power, GOLD)
		dot(Vector2(7 + x * 1.1, -height * 0.53), WHITE, 1, roundi(height * 0.34))
	ribbon(Vector2(9, 4), Vector2(9, -30), Vector2(12, -58), Vector2(9, -height * 1.12), 8.0 * power, LIGHT)
	dot(Vector2(9, -height * 0.78), WHITE, 2, roundi(height * 0.78))


func _fissure() -> void:
	var crest: float = sin(PI * minf(1.0, p * 1.3))
	var span: float = reach * (0.82 + 0.52 * (1.0 - (1.0 - p) * (1.0 - p)))
	var rise: float = power * (0.88 + 0.54 * crest) * (1.0 - p * 0.75)
	for side: int in [-1, 1]:
		var end: float = span * side
		# Stagger the two sets of fire plumes, like stone breaking in succession.
		for i: int in 5:
			var u: float = (i + 0.22) / 5.0
			var x: float = u * end
			var base := Vector2(x * 0.88, 1)
			var peak: float = [24.0, 36.0, 17.0, 27.0, 13.0][i] * rise * (1.0 + 0.16 * sin(i * 2.4 + p * TAU + side * 1.7))
			var tip := Vector2(x + side * (11.0 + p * 8.0), -peak + side * 2 + sin(u * 15.0 + p * TAU) * 3.0)
			var a := Vector2(x + side * 17, -peak * 0.52)
			var b := Vector2(x + side * 3, -peak * 0.60)
			ribbon(base, a, b, tip, 17.0 * rise, RED, 0.81)
			ribbon(base, a - Vector2(side * 5, 0), b, tip, 12.0 * rise, SCARLET, 0.82)
			ribbon(base, a, b + Vector2(0, 5), tip.lerp(b, 0.24), 9.0 * rise, FIRE, 0.94)
			ribbon(base, base.lerp(a, 0.85), b, tip.lerp(b, 0.82), 6.0 * rise, LIGHT, 0.68)
			ribbon(base, a, a + Vector2(side * 4, 0), tip + Vector2(side * 10, 4), 2.0 * rise, GOLD)
			glint(tip - Vector2(-side * 5, 5 + i % 2 * 5), 1 + i % 3, FIRE if i % 2 else LIGHT)
		ribbon(Vector2(0, -1), Vector2(end * 0.64, -2), Vector2(end, -3),
			Vector2(end * 1.12, -23 * rise), 9.0 * rise, FIRE, 0.92)
		ribbon(Vector2(0, -1), Vector2(end * 0.72, -1), Vector2(end, -3),
			Vector2(end * 1.12, -23 * rise), 5.0 * rise, WHITE, 0.83)
		for i: int in roundi(span):
			var depth: int = roundi((1.0 - i / span) * (3.0 + 2.0 * sin(i * 0.34 + side) + sin(i * 1.92)))
			dot(Vector2(i * side, 0), WINE, 1, depth + 2)
			dot(Vector2(i * side, depth), SCARLET, 1, 2)
			dot(Vector2(i * side, 0), GOLD, 1, 2)
			if i % 9 != 4:
				dot(Vector2(i * side, 0), WHITE)
		for i: int in 3:
			var crack := Vector2(end * (0.12 + 0.32 * i), 1)
			var corner: Vector2 = crack + Vector2(9 * side, 4 + i % 2)
			var fork: Vector2 = corner + Vector2(-3 * side, 2)
			var tip: Vector2 = fork + Vector2(14 * side, 3 + side)
			fill(PackedVector2Array([crack, corner + Vector2(3 * side, 0), fork + Vector2(4 * side, 0),
				tip, fork - Vector2(3 * side, 0), corner - Vector2(4 * side, 1)]), Color("#581c39"))
			fill(PackedVector2Array([crack, corner + Vector2(2 * side, 0), fork + Vector2(2 * side, 0),
				tip, fork, corner - Vector2(side, 0)]), SCARLET)
			ribbon(crack, corner, crack, corner, 2.4, GOLD, 0.9)
			var shard := Vector2(end * (0.37 + i * 0.33), -6 - rise * (7 + 4 * i) - 8 * p)
			fill(PackedVector2Array([shard, shard + Vector2(2, -5), shard + Vector2(4, -2), shard + Vector2(3, 2)]), Color("#432540"))
			dot(shard, GOLD, 2)
		glint(Vector2(end * 0.87, -5), 6, WHITE)


func _wake() -> void:
	# Red and blue currents braid around the native spirit tail at the same scale.
	var span: float = 45.0 + 110.0 * smoothstep(0.0, 0.85, p)
	for i: int in 6:
		var phase: float = p * TAU * 1.53 + i * 2.08
		var cool: bool = i == 1 or i == 4
		var offset: float = 21.0 - 6.0 * i
		var base := Vector2(-15, offset)
		var a := Vector2(-46, offset + sin(phase) * 28.0)
		var b := Vector2(-span * 0.66, offset - cos(phase) * 24.0)
		var tip := Vector2(-span + (i * 23) % 49, offset + sin(phase) * 11.0)
		ribbon(base, a, b, tip, 13.0, BLUE if cool else RED, 0.65)
		ribbon(base, a - Vector2(0, 3), b, tip, 8.0, AQUA if cool else FIRE, 0.78)
		ribbon(base, a - Vector2(0, 3), b + Vector2(0, 3), tip, 3.7, ICE if cool else LIGHT, 0.70)
		glint(tip - Vector2(6, 1), i % 3 + 1, ICE if cool else GOLD)
