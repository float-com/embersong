extends RefCounted
## Grip at (0,0), weapon axis points right. Silhouettes are redrawn at 32 px
## for the paper-doll rack and HUD so a string never collapses into the bow.
const Brush = preload("res://src/art/sprite_canvas.gd")
const W = preload("res://src/core/weapon_catalog.gd")
const INK := Color("#100f20")
const LACQUER := Color("#551a32")
const BLOOD := Color("#b32737")
const VERMILION := Color("#ff5541")
const BRONZE := Color("#a85b2b")
const OCHRE := Color("#f3a13d")
const SILK := Color("#ffe7a7")
const WHITE := Color("#fffdeb")
const JADE := Color("#52f5cd")
const AZURE := Color("#1b737b")
const IRON := Color("#30324c")
const STEEL := Color("#767993")


static func arm(id: StringName, drawn := false) -> Image:
	var b := Brush.new(Vector2i(80,80), Vector2(40,40))
	match id:
		W.CROSSBOW: _arbalest(b)
		W.LONGBOW: _longbow(b, drawn)
		W.KUNAI: _wings(b)
		W.WARDEN: _warden(b)
		W.MIRROR: _mirror(b)
	return b.image


static func _arbalest(b: Brush) -> void:
	b.shape([-14,-4, 18,-5, 24,-1, 17,4, 5,5, 1,11, -4,10, -4,5, -15,2], INK)
	b.stroke([-11,-2, 14,-3, 21,0, 12,3, -3,2, -3,8], BRONZE, 3)
	b.stroke([-12,-2, 13,-3, 19,0, 12,2, -3,2], OCHRE)
	for s: int in [-1,1]:
		b.stroke([-5,s*16, -9,s*19, -7,s*13, 5,s*14, 13,s*9, 13,s*2], INK, 4)
		b.stroke([-5,s*16, -9,s*19, -6,s*13, 5,s*14, 13,s*9, 13,s*2], OCHRE, 2)
		b.stroke([-7,s*13, 5,s*13, 12,s*8, 12,s*2], SILK)
		b.shape([11,s*4, 5,s*10, -3,s*9, 3,s*6, 2,s*4], LACQUER)
		b.stroke([-2,s*9, 5,s*8, 8,s*6], VERMILION)
		b.stroke([-8,s*16,-11,0], JADE)
	b.px(-13,0,INK,36,2)
	b.px(-12,-1,JADE,37)
	b.shape([21,-4, 31,0, 21,4, 23,0], VERMILION)
	b.stroke([22,-3,30,0,20,0], SILK)
	_jewel(b,12,0,JADE)
	b.stroke([-11,2,-15,6,-13,9,-17,14], BLOOD, 3)
	b.stroke([-11,2,-15,6,-13,9,-18,13], VERMILION)


static func _longbow(b: Brush, drawn: bool) -> void:
	var nock := -24 if drawn else -12
	for s: int in [-1,1]:
		b.stroke([nock,0, -12,31*s], SILK)
		b.stroke([1,0, 2,s*11, -2,s*17, -12,s*24, -13,s*30, -7,s*36], INK, 6)
		b.stroke([1,0, 2,s*11, -2,s*17, -12,s*24, -13,s*30, -7,s*36], LACQUER, 4)
		b.stroke([4,s*5, 4,s*12, -1,s*18, -10,s*24, -11,s*30, -6,s*36], OCHRE, 2)
		b.stroke([5,s*6, 5,s*12, -1,s*18, -8,s*22], SILK)
		b.stroke([0,s*7, 0,s*12, -4,s*17, -12,s*22], VERMILION)
		b.shape([-4,s*18, 8,s*14, 11,s*7, 13,s*20, 9,s*18, -7,s*24], BRONZE)
		b.shape([3,s*18, 10,s*13, 11,s*9, 11,s*17], BLOOD)
		b.stroke([-8,s*23,6,s*18,11,s*11], OCHRE)
		b.glint(Vector2(-9,s*33),2,SILK)
		_flower(b,1,11*s)
	b.px(-2,-5,INK,6,11)
	for y: int in range(-5,6,3):
		b.px(-2,y,OCHRE,6)
	if drawn:
		b.px(nock,-1,VERMILION,50,3)
		b.px(nock,0,SILK,54)
		b.shape([24,-5,35,0,24,5,26,0], OCHRE)
		b.stroke([27,-2,34,0,nock,0], WHITE)
		b.glint(Vector2(26,0),4,WHITE)
		for i: int in 3:
			for s: int in [-1,1]:
				b.stroke([nock+i*3,4*s,nock+5+i*3,0],VERMILION,2)


static func _wings(b: Brush) -> void:
	b.stroke([-9,0,16,0], INK, 5)
	b.stroke([-8,0,15,0], OCHRE, 2)
	for s: int in [-1,1]:
		b.shape([-5,s*15, 7,s*12, 12,s*4, 9,0, 1,0, -8,s*4, -6,s*9, -1,s*6], INK)
		b.shape([-3,s*14, 6,s*11, 9,s*4, 5,s, -6,s*4, -5,s*7, 3,s*5], VERMILION)
		b.shape([1,s*11, 5,s*10, 7,s*5, 4,s*6], LACQUER)
		b.stroke([-3,s*14, 6,s*11, 10,s*3, 19,0], SILK)
		b.px(5,8*s,OCHRE,2,2)
	b.shape([6,0,13,-5,25,0,13,5], BRONZE)
	b.shape([10,0,14,-3,24,0], SILK)
	b.px(8,0,VERMILION,13)
	_jewel(b,6,0,WHITE)


static func _warden(b: Brush) -> void:
	var path: Array[int] = [-15,-18, -8,-18, 1,-24, 10,-18, 17,-18, 19,-1, 14,14, 1,24, -12,14, -17,-1]
	b.shape(path, INK)
	b.shape([-14,-17,-7,-17,1,-22,9,-17,16,-17,17,0,13,13,1,22,-11,13,-15,0], BRONZE)
	b.shape([-12,-15,14,-15,15,1,11,12,1,19,-9,12,-13,1], IRON)
	b.shape([1,-18, 14,-15, 15,1, 11,12, 1,19], INK)
	b.stroke([-14,-8,-14,-17,-7,-17,1,-22,9,-17,16,-17,17,-6], SILK)
	for s: int in [-1,1]:
		b.stroke([1+14*s,-15,1+14*s,0,1+10*s,12,1,20], OCHRE)
		b.stroke([1+12*s,-15,1+8*s,-14,1+13*s,-10], STEEL)
		b.stroke([1+12*s,7,1+8*s,10,1+7*s,8], BRONZE, 2)
		b.px(1+12*s,-14,SILK,2,2)
	b.disc(1,-1,13,13,INK)
	b.disc(1,-1,12,12,BRONZE)
	b.disc(1,-1,11,11,IRON)
	for i: int in 8:
		var normal := Vector2.from_angle(i * PI / 4)
		for r: int in [8,10]:
			for j: int in range(-2,3):
				if r == 10 and j == 0 and i % 2: continue
				b.dot(Vector2(1,-1)+normal*r+normal.orthogonal()*j, SILK if r==10 else OCHRE)
	b.shape([1,-8,8,-1,1,6,-6,-1],BRONZE)
	b.shape([1,-6,6,-1,1,4,-4,-1],INK)
	_jewel(b,1,-1,OCHRE)
	b.glint(Vector2(-10,-16),3,WHITE)


static func _mirror(b: Brush) -> void:
	for i: int in 5:
		var d := Vector2.from_angle(i * TAU / 5 - PI / 2)
		var at := Vector2(3,-3) + d * 14
		b.oval(at,Vector2(7,7),INK)
		b.oval(at,Vector2(6,6),OCHRE)
		b.oval(at,Vector2(5,5),BLOOD)
		b.oval(at+d*2,Vector2(3,2),VERMILION)
		b.glint(at+d*3,1,SILK)
	b.disc(3,-3,15,15,INK)
	b.disc(3,-3,14,14,OCHRE)
	b.disc(3,-3,12,12,BRONZE)
	b.disc(3,-3,11,11,INK)
	b.disc(3,-3,10,10,AZURE)
	b.disc(1,-4,8,9,IRON)
	b.stroke([-6,-5,-5,-8,0,-12,6,-12],WHITE)
	b.stroke([-6,-3,-1,2,7,5,11,2,12,-4,8,-6,5,-5], JADE,2)
	b.stroke([11,-6,6,-9,0,-8,-4,-4,-2,1,3,3],VERMILION,2)
	b.stroke([3,12,2,17,5,23,0,27], BLOOD, 4)
	b.stroke([3,12,2,17,5,23,0,27], OCHRE)
	_flower(b,3,-3)
	_jewel(b,2,17,SILK)
	b.glint(Vector2(-5,-12),4,WHITE)


static func _jewel(b: Brush, x: int, y: int, tint: Color) -> void:
	b.shape([x-5,y, x,y-5, x+5,y, x,y+5],BRONZE)
	b.shape([x-3,y, x,y-3, x+3,y, x,y+3],tint)
	b.px(x,y-1,WHITE,1,2)


static func _flower(b: Brush, x: int, y: int) -> void:
	for i: int in 5:
		var d := Vector2.from_angle(i * TAU / 5 - PI / 2)
		b.oval(Vector2(x,y)+d*3, Vector2(2,2), BLOOD)
		b.dot(Vector2(x,y)+d*4, VERMILION,2,1)
	b.glint(Vector2(x,y),2,SILK)


static func icon(id: StringName) -> Image:
	var b := Brush.new(Vector2i(32,32),Vector2(16,16))
	match id:
		W.CROSSBOW:
			b.stroke([-11,-11, -2,-9, 8,-8, 9,1, 11,10], INK, 5)
			b.stroke([-10,-12, -2,-9, 8,-8, 9,1, 11,10], OCHRE, 3)
			b.stroke([-10,-13, -2,-10, 8,-9, 10,1, 12,10], SILK)
			b.stroke([-10,-11,-7,6,10,10],JADE)
			b.stroke([-12,10, 11,-11], INK, 6)
			b.stroke([-12,10, 11,-11], BRONZE, 4)
			b.stroke([-12,9, 11,-12], OCHRE)
			b.stroke([-9,9, 11,-11], JADE)
			b.shape([6,-12,14,-14,11,-6,10,-10], VERMILION)
			b.stroke([-9,9,-6,14,-2,10],BLOOD,2)
			_jewel(b,2,-2,JADE)
		W.LONGBOW:
			b.stroke([-15,-10,-10,-3,-4,-4,-2,5,10,10], INK, 4)
			b.stroke([-13,-9,-9,-4,0,-3,3,5,8,9,13,8], OCHRE, 3)
			b.stroke([-14,-10,-9,-5,1,-4,4,4,9,8,14,7], SILK)
			b.stroke([-13,-10,-11,9,13,8], OCHRE)
			b.stroke([-13,12,11,-11], BLOOD, 3)
			b.stroke([-13,12,11,-11], SILK)
			b.shape([4,-11,14,-14,10,-5,9,-9], VERMILION)
			_flower(b,0,-2)
			b.glint(Vector2(10,-10),3,WHITE)
		W.KUNAI:
			for p: Vector2 in [Vector2(-6,-2),Vector2(5,2)]:
				b.origin = Vector2(16,16) + p
				b.stroke([-6,11,6,-10],INK,4)
				b.shape([-5,11,-2,1,-6,-5,1,-4,6,-11,5,-1,10,2,2,4], OCHRE)
				b.shape([-4,9,-1,1,-4,-4,1,-3,5,-8,3,-1,8,2,1,2], BLOOD)
				b.stroke([-5,10,5,-9],SILK)
				b.px(-2,-1,WHITE,2,2)
		W.WARDEN, W.MIRROR:
			# The shield keeps its vertical brass rim, the mirror its hanging cord.
			var src := arm(id)
			var side := 52 if id == W.MIRROR else 50
			var crop := src.get_region(Rect2i(40-side/2, 40-side/2+(2 if id==W.MIRROR else 0), side, side))
			crop.resize(30,30,Image.INTERPOLATE_NEAREST)
			b.image.blit_rect(crop,Rect2i(0,0,30,30),Vector2i.ONE)
	return b.image
