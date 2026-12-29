extends "res://src/art/pixel_brush.gd"
## Local pixel grid for articulated sprite parts. Moving origin never scales
## the pixels. Both sprite sheets and stage props use this same brush.


func px(x: int, y: int, color: Color, w: int = 1, h: int = 1) -> void:
	dot(Vector2(x, y), color, w, h)


func disc(x: int, y: int, rx: int, ry: int, color: Color) -> void:
	oval(Vector2(x,y), Vector2(rx,ry), color)


func stroke(path: Array[int], color: Color, width: int = 1) -> void:
	var a := Vector2(path[0],path[1])
	for i: int in range(2, path.size(), 2):
		var b := Vector2(path[i],path[i+1])
		var steps: int = maxi(1, ceili(maxf(absf(b.x-a.x), absf(b.y-a.y))))
		for j: int in steps + 1:
			dot(a.lerp(b,float(j) / steps) - Vector2.ONE * floorf(width * 0.5), color, width, width)
		a = b


func shape(path: Array[int], color: Color) -> void:
	var points := PackedVector2Array()
	for i: int in range(0, path.size(), 2):
		points.append(Vector2(path[i],path[i+1]))
	fill(points, color)


func stamp(x: int, y: int, rows: Array[String], palette: Dictionary) -> void:
	for v: int in rows.size():
		for u: int in rows[v].length():
			var code: String = rows[v][u]
			if palette.has(code):
				px(x+u,y+v,palette[code])
