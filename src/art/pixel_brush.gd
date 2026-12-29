extends RefCounted
## Scan-convert at world-pixel resolution. Curves only describe the outline.
## Paint horizontal spans to keep even thin curls on a single pixel grid.

var image: Image
var origin: Vector2


func _init(size: Vector2i, pivot: Vector2 = Vector2.ZERO) -> void:
	image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	origin = pivot


func dot(at: Vector2, ink: Color, width: int = 1, height: int = 1) -> void:
	var area := Rect2i(Vector2i((at + origin).round()), Vector2i(width, height))
	area = area.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if area.has_area():
		image.fill_rect(area, ink)


func oval(center: Vector2, radii: Vector2, ink: Color, slant: float = 0.0) -> void:
	for row: int in range(ceili(-radii.y), floori(radii.y) + 1):
		var u: float = row / radii.y
		var span: int = roundi(radii.x * sqrt(maxf(0.0, 1.0 - u * u)))
		dot(center + Vector2(slant * row - span, row), ink, span * 2 + 1)


func fill(points: PackedVector2Array, ink: Color) -> void:
	var lo: int = image.get_height()
	var hi: int = 0
	var rows: Array[PackedFloat32Array] = []
	rows.resize(image.get_height())
	var a: Vector2 = points[-1] + origin
	for point: Vector2 in points:
		var b: Vector2 = point + origin
		if not is_equal_approx(a.y, b.y):
			var first: int = maxi(0, ceili(minf(a.y, b.y) - 0.5))
			var last: int = mini(image.get_height(), ceili(maxf(a.y, b.y) - 0.5))
			var step: float = (b.x - a.x) / (b.y - a.y)
			var x: float = a.x + (first + 0.5 - a.y) * step
			for y: int in range(first, last):
				rows[y].append(x)
				x += step
			lo = mini(lo, first)
			hi = maxi(hi, last)
		a = b
	for y: int in range(lo, hi):
		var cuts: PackedFloat32Array = rows[y]
		cuts.sort()
		for i: int in range(1, cuts.size(), 2):
			var start: int = maxi(0, ceili(cuts[i - 1] - 0.5))
			var end: int = mini(image.get_width(), ceili(cuts[i] - 0.5))
			if end > start:
				image.fill_rect(Rect2i(start, y, end - start, 1), ink)


func curve(a: Vector2, b: Vector2, c: Vector2, d: Vector2, steps: int = 16) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i: int in steps + 1:
		path.append(a.bezier_interpolate(b, c, d, float(i) / steps))
	return path


func ribbon(a: Vector2, b: Vector2, c: Vector2, d: Vector2, width: float, ink: Color, root: float = 0.0) -> void:
	# Two pointed ends, or a broad root narrowing to a curved flame tip.
	var steps: int = clampi(ceili((a.distance_to(d) + b.distance_to(c)) / 4.0), 7, 28)
	var path: PackedVector2Array = curve(a, b, c, d, steps)
	var other := PackedVector2Array()
	var edge := PackedVector2Array()
	for i: int in steps + 1:
		var t: float = float(i) / steps
		var normal: Vector2 = path[maxi(0, i - 1)].direction_to(path[mini(steps, i + 1)]).orthogonal()
		var half: Vector2 = normal * (0.5 * width * lerpf(sin(t * PI), 1.0 - t, root))
		edge.append(path[i] + half)
		other.append(path[i] - half)
	other.reverse()
	edge.append_array(other)
	fill(edge, ink)


func glint(at: Vector2, radius: int, ink: Color) -> void:
	var length: int = maxi(1, radius * 2 / 3)
	dot(at - Vector2(length, 0), ink, 2 * length + 1)
	dot(at - Vector2(0, radius), ink, 1, 2 * radius + 1)
	if radius >= 4:
		dot(at - Vector2.ONE, ink, 3, 3)
