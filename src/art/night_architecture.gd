extends "res://src/art/dungeon_art.gd"
## Tile the pagoda by storey. The roof, lit paper screens and pillars share
## the same integer grid as the platforms, but sit behind the climbing lanes.
const Grid = preload("res://src/art/sprite_canvas.gd")
const LINTEL := Color("#101324")
const PINE := Color("#182639")
const AZURE := Color("#30475b")
const EDGE := Color("#738698")
const LACQUER := Color("#481f32")
const OXBLOOD := Color("#77313c")
const BRASS := Color("#cb945e")
const PAPER := Color("#fbba68")
const WARM := Color("#b45036")


static func wing(crown: bool) -> CanvasTexture:
	return generated_asset(&"pagoda_crown" if crown else &"pagoda_storey",_paint.bind(crown))


static func _paint(crown: bool) -> Image:
	var b := Grid.new(Vector2i(144,154),Vector2(72,44))
	b.px(-43,0,LINTEL,87,110)
	b.px(-39,9,PINE,79,96)
	for x: int in [-25,0,25]:
		_screen(b,x,33,x==0 or crown)
	for side: int in [-1,1]:
		var x: int = side*38
		b.px(x-6,0,LINTEL,13,108)
		b.px(x-4,0,LACQUER,9,108)
		b.px(x-3,0,OXBLOOD,4,108)
		b.px(x-3,11,WARM,1,63)
		b.stroke([x,34,53*side,13,55*side,5],LINTEL,6)
		b.stroke([x,34,53*side,13],LACQUER,4)
		b.stroke([x,34,53*side,13],OXBLOOD)
		for y: int in [18,26,70,73,88]:
			b.px(x-6,y,LINTEL,13,4)
			b.px(x-5,y,WARM,11,2)
			b.px(x-4,y,BRASS,5)
	# Recessed balcony, crossed lattice and doubled rim.
	b.px(-48,75,LINTEL,97,27)
	for x: int in range(-44,45,8):
		b.px(x,74,OXBLOOD,2,16)
		b.px(x,74,BRASS,2)
	for y: int in [76,88,94]:
		b.px(-50,y,LINTEL,101,6)
		b.px(-49,y,OXBLOOD,99,3)
		b.px(-49,y,BRASS,99)
		b.px(-49,y+3,LACQUER,99,2)
	for i: int in range(-5,6):
		var x := i*9
		b.px(x-5,10,LACQUER,11,6)
		b.px(x-3,16,OXBLOOD,7,4)
		b.px(x-3,16,BRASS,3)
		b.px(x-2,20,LACQUER,5,3)
		b.px(x-1,19,WARM,3,2)
	_tiled_roof(b,crown)
	return b.image


static func _screen(b: Grid, x: int, y: int, bright: bool) -> void:
	b.px(x-12,y-3,LINTEL,25,46)
	b.px(x-11,y-2,LACQUER,23,42)
	b.px(x-9,y,LINTEL,19,38)
	for i: int in 32:
		var v: float = 1.0-absf(16-i)/16.0
		var hue: Color = WARM.lerp(PAPER,v) if bright else LACQUER.lerp(WARM,v*0.71)
		b.px(x-7,y+i+2,hue,15)
	for dy: int in [5,12,22,29]:
		b.px(x-8,y+dy,LACQUER,17)
	for u: int in [-5,0,5]:
		b.px(x+u,y+1,LACQUER,1,34)
	b.stroke([x-7,y+17,x,y+10,x+7,y+17,x,y+24,x-7,y+17],LACQUER,2)
	b.disc(x,y+17,3,3,LACQUER)
	b.px(x-1,y+16,BRASS,2,2)


static func _tiled_roof(b: Grid, crown: bool) -> void:
	var h: int = 30 if crown else 14
	for s: int in [-1,1]:
		var peak: int = -h
		b.shape([0,peak,47*s,-3,61*s,-6,70*s,-15,68*s,0,56*s,11,0,13],LINTEL)
		b.shape([0,peak+2,48*s,0,65*s,-4,53*s,6,0,10],PINE)
		b.px(-51,9,LINTEL,103,5)
		b.px(-51,11,OXBLOOD,103,2)
		for i: int in 12:
			var u := i/12.0
			var x := (i*5+1)*s
			var y := roundi(peak+3+(h-3)*sin(u*1.53))
			var ey := 8-roundi(u*u*u*5)
			b.stroke([roundi(x*0.78),y,x,ey],AZURE,3)
			b.stroke([roundi(x*0.78)+s,y+1,x+s,ey],LINTEL)
			b.px(x-1,ey,Color("#614048"),3,2)
			b.px(x-1,ey,Color("#94594d"))
		var eaves: Array[int] = [0,peak,17*s,peak+h/3,34*s,-5,50*s,-2,61*s,-5,67*s,-11,69*s,-18]
		b.stroke(eaves,LINTEL,5)
		b.stroke(eaves,AZURE,3)
		b.stroke(eaves,EDGE)
		b.stroke([0,9,s*40,8,s*56,5,s*63,2,s*68,-5],LINTEL,3)
		b.stroke([0,9,s*40,8,s*56,5,s*63,2,s*68,-5],BRASS)
		b.px(s*60,6,BRASS,1,14)
		b.px(s*60-2,17,WARM,5,3)
		b.px(s*60-3,20,BRASS,7)
		b.px(s*60,21,OXBLOOD,1,10)
		b.px(s*60-1,26,WARM,2,5)
		if crown:
			b.stroke([0,peak,s*12,peak-1,s*16,peak-5],LINTEL,4)
			b.stroke([0,peak-1,s*12,peak-2,s*16,peak-6],BRASS)
	if crown:
		b.disc(0,1-h,5,5,LINTEL)
		b.disc(0,1-h,3,3,BRASS)
		b.stroke([0,-h,0,-h-11],BRASS,2)
		b.px(0,-h-12,IVORY)


static func chime() -> CanvasTexture:
	return generated_asset(&"night_chime",_bell)


static func _bell() -> Image:
	var b := Grid.new(Vector2i(50,81),Vector2(25,0))
	b.px(-1,0,BRASS,3,21)
	b.disc(0,11,7,8,LINTEL)
	b.disc(0,11,6,7,BRASS)
	b.disc(0,11,4,5,LACQUER)
	b.px(-7,16,LINTEL,15,6)
	for side: int in [-1,1]:
		b.shape([0,18,side*12,20,side*14,26,side*18,45,side*23,50,side*20,54,0,56],LINTEL)
		b.shape([0,19,side*11,22,side*13,29,side*16,48,0,50],AZURE)
		b.shape([0,22,side*6,24,side*10,46,0,46],PINE)
		b.stroke([side*9,22,side*13,43],EDGE)
		b.stroke([0,38,side*5,33,0,27],BRASS)
		for y: int in [25,42,46,52]:
			b.stroke([0,y+1,side*(7+y/5),y],BRASS)
	b.disc(0,33,2,2,BRASS)
	b.px(-1,55,COPPER,3,13)
	b.disc(0,61,4,4,WARM)
	b.px(-3,66,CINNABAR,7,9)
	b.px(-1,68,PLUM,2,10)
	b.px(-3,68,BRASS,7)
	return b.image
