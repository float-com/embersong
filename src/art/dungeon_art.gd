extends "res://src/art/procedural_pixel_factory.gd"
## All coordinates are in source pixels. None of the gameplay props are
## resized in the world. The same height map lights stone, silk and wood.

const EBONY := Color("#180f22")
const WOOD := Color("#512239")
const CINNABAR := Color("#a0373b")
const PLUM := Color("#ff5771")
const COPPER := Color("#a86849")
const GOLD := Color("#edaf64")
const IVORY := Color("#ffebae")
const JADE := Color("#77ebce")
const BLUE := Color("#4c6785")
const SLATE := Color("#2c3650")
const CAP := Color("#99b8b5")
const GLOW := Color("#e6ffeb")


static func prop(type: StringName) -> CanvasTexture:
	return generated_asset(StringName("wuwang_" + String(type)), _render.bind(type))


static func _render(type: StringName) -> Image:
	match type:
		&"arch", &"finish", &"blocked": return _gate(type)
		&"weapon", &"gadget", &"curse", &"empty", &"spoils": return _chest(type)
		&"poem": return _tablet()
		&"altar", &"spent": return _altar(type == &"altar")
		&"shop": return _stall()
		&"votive": return _offering()
		&"watch": return _watchtower()
		&"festival": return _festival_light()
		&"prayer", &"ward": return _standard(type == &"ward")
		&"heal": return _plum_light()
		&"sealed", &"cracked": return _secret(type == &"cracked")
		_: return _coin(type == &"crystal")


static func _ellipse(image: Image, at: Vector2i, radius: Vector2i, tint: Color) -> void:
	for row: int in range(-radius.y, radius.y + 1):
		var span: int = roundi(radius.x * sqrt(1.0 - pow(float(row) / radius.y, 2.0)))
		_rect(image, at.x - span, at.y + row, span * 2 + 1, 1, tint)


static func _plum(image: Image, at: Vector2i, tint: Color) -> void:
	for i: int in 5:
		var petal := at + Vector2i((Vector2.from_angle(i * TAU / 5 - 1.57) * 3).round())
		_rect(image, petal.x-1, petal.y-1, 3, 3, tint)
		_pixel(image, petal - Vector2i.ONE, IVORY)
	_rect(image, at.x-1, at.y-1, 3, 3, GOLD)
	_pixel(image, at, GLOW)


static func _steps(image: Image, width: int, y: int, levels: int) -> void:
	for i: int in levels:
		var x: int = (image.get_width() - width) / 2
		_rect(image,x,y,width,4,EBONY)
		_rect(image,x+1,y+1,width-2,2,SLATE)
		_rect(image,x+1,y,width-3,1,BLUE)
		_rect(image,x+3,y,width/4,1,CAP)
		y += 4
		width += 4


static func _roof(image: Image, x: int, y: int, width: int, lacquer: bool) -> void:
	for col: int in width:
		var d: float = absf(col * 2.0 / width - 1.0)
		var lip: int = y - roundi(pow(d, 4.0) * 8.0)
		var high: int = lip - roundi((1.0 - d) * 8.0)
		_rect(image,x+col,high,1,lip-high+5,EBONY)
		_rect(image,x+col,high+1,1,lip-high+1,CINNABAR if lacquer else SLATE)
		if col % 4 <= 1:
			_rect(image,x+col,high+1,1,lip-high,WOOD if lacquer else BLUE)
		_pixel(image,Vector2i(x+col,high),COPPER if lacquer else CAP)
		_pixel(image,Vector2i(x+col,lip),COPPER)
		_pixel(image,Vector2i(x+col,lip+1),GOLD if col%3 == 0 else WOOD)
	for tip: int in [x+1, x+width-2]:
		_rect(image,tip-1,y-11,3,5,EBONY)
		_rect(image,tip,y-12,1,4,GOLD)


static func _gate(type: StringName) -> Image:
	var final: bool = type == &"finish"
	var locked: bool = type == &"blocked"
	var w: int = 100 if final else 66
	var h: int = 106 if final else 72
	var mid: int = w/2
	var img: Image = _new_image(Vector2i(w,h))
	var tint: Color = PLUM if locked else (IVORY if final else JADE)
	var span: int = 29 if final else 18
	_rect(img,mid-span,24,span*2, h-30, Color("#101428"))
	for x: int in range(-span+1,span):
		var u: float = 1.0 - absf(float(x)/span)
		_rect(img,mid+x,29,1,h-37,Color("#151329").lerp(tint,0.21*u))
		_rect(img,mid+x,h-11,1,2,tint.lerp(SLATE,0.45))
	for side: int in [-1,1]:
		var x: int = mid+side*span
		_rect(img,x-5,20,10,h-24,EBONY)
		_rect(img,x-4,20,7,h-25,WOOD)
		_rect(img,x-3,24,3,h-32,CINNABAR)
		_rect(img,x+3,27,1,h-34,COPPER)
		for y: int in [24,30,h-19,h-12]:
			_rect(img,x-5,y,11,3,EBONY)
			_rect(img,x-5,y,10,1,GOLD)
			_rect(img,x-4,y+1,8,1,COPPER)
		_line(img,Vector2i(x,40),Vector2i(x-13*side,26),EBONY,4)
		_line(img,Vector2i(x,39),Vector2i(x-13*side,25),COPPER)
		_rect(img,x-6,h-10,13,7,SLATE)
		_rect(img,x-6,h-10,13,1,CAP)
		_rect(img,x+side*9,23,1,17,COPPER)
		_rect(img,x+side*9-1,32,3,5,CINNABAR)
		_rect(img,x+side*9-1,32,3,1,GOLD)
	_rect(img,5,18,w-10,9,EBONY)
	_rect(img,6,19,w-12,5,WOOD)
	_rect(img,5,26,w-10,1,COPPER)
	_roof(img,2,17,w-4,final)
	_rect(img,mid-10,16,21,12,EBONY)
	_rect(img,mid-9,17,19,10,GOLD)
	_rect(img,mid-8,18,17,8,WOOD)
	_plum(img,Vector2i(mid,22),tint)
	if locked:
		for side: int in [-1,1]:
			_line(img,Vector2i(mid-side*span,32),Vector2i(mid+side*span,h-12),GOLD,3)
			_line(img,Vector2i(mid-side*span,32),Vector2i(mid+side*span,h-12),CINNABAR)
		_plum(img,Vector2i(mid,46),PLUM)
	elif final:
		for x: int in range(mid-span+6,mid+span-3,6):
			_rect(img,x,32,3,h-43,WOOD)
			_rect(img,x,32,1,h-43,COPPER)
		for y: int in [38,62,84]:
			_rect(img,mid-span+4,y,2*span-8,3,WOOD)
			_rect(img,mid-span+4,y,2*span-8,1,COPPER)
		_ellipse(img,Vector2i(mid,59),Vector2i(13,13),GOLD)
		_ellipse(img,Vector2i(mid,59),Vector2i(11,11),EBONY)
		_plum(img, Vector2i(mid,59),PLUM)
	_steps(img,2*span+10,h-6,2)
	return img


static func _chest(type: StringName) -> Image:
	var img: Image = _new_image(Vector2i(42,34))
	var cursed: bool = type == &"curse"
	var trim: Color = PLUM if cursed else (JADE if type == &"gadget" else GOLD)
	var shadow := Color("#401637") if cursed else Color("#472439")
	var inlay := Color("#99204a") if cursed else (Color("#246074") if type == &"gadget" else CINNABAR)
	var top: int = 3 if type == &"empty" else 9
	_rect(img,6,top,30,12,EBONY)
	_rect(img,4,top+3,34,10,EBONY)
	_rect(img,6,top+3,30,8,shadow)
	_rect(img,7,top+1,28,4,inlay)
	_rect(img,8,top+1,26,1,trim)
	for col: int in [8,14,25,31]:
		_rect(img,col-1,top+2,4,10,EBONY)
		_rect(img,col,top+2,2,10,COPPER)
		_rect(img,col,top+2,1,6,trim)
	_rect(img,4,18,34,14,EBONY)
	_rect(img,6,19,30,11,shadow)
	_rect(img,6,20,30,6,inlay)
	_rect(img,5,19,32,2,trim)
	_rect(img,5,21,32,1,IVORY)
	_rect(img,6,29,30,1,COPPER)
	for x: int in [6,31]:
		_rect(img,x,21,4,12,EBONY)
		_rect(img,x,22,3,8,COPPER)
		_rect(img,x,22,1,6,trim)
		_pixel(img,Vector2i(x+1,24),IVORY)
	if type == &"empty":
		_rect(img,7,top+3,28,9,EBONY)
		_rect(img,6,18,30,4,EBONY)
	else:
		_poly(img,[Vector2i(21,13),Vector2i(28,20),Vector2i(21,28),Vector2i(14,20)], EBONY)
		_plum(img,Vector2i(21,20),trim)
		_rect(img,20,20,2,4,EBONY)
	if cursed:
		for x: int in [6,36]:
			_line(img,Vector2i(x,12),Vector2i(x,4),EBONY,4)
			_line(img,Vector2i(x,12),Vector2i(x,5),PLUM,2)
		_line(img,Vector2i(7,10),Vector2i(31,28),EBONY,2)
		_line(img,Vector2i(34,11),Vector2i(12,27),EBONY,2)
		_rect(img,17,15,9,8,IVORY)
		_rect(img,18,18,2,3,EBONY)
		_rect(img,23,18,2,3,EBONY)
	return img


static func _tablet() -> Image:
	var img: Image = _new_image(Vector2i(38,49))
	_poly(img,[Vector2i(7,41),Vector2i(7,11),Vector2i(14,3),Vector2i(23,3),Vector2i(30,10),Vector2i(30,41)], EBONY)
	_rect(img,9,10,19,32,SLATE)
	_rect(img,12,7,13,4,BLUE)
	_rect(img,10,10,2,30,BLUE)
	_rect(img,12,7,12,1,CAP)
	_rect(img,13,10,12,27,Color("#19283a"))
	for col: int in 2:
		for row: int in 5:
			var p := Vector2i(15+5*col,13+row*4)
			_rect(img,p.x,p.y,3,1,GOLD if row != 2 else IVORY)
			_rect(img,p.x+(row+col)%3,p.y+1,1,2,COPPER)
	_steps(img,27,41,2)
	_plum(img,Vector2i(10,9),PLUM)
	return img


static func _altar(active: bool) -> Image:
	var img: Image = _new_image(Vector2i(78,65))
	_steps(img,58,53,3)
	_rect(img,17,43,44,10,EBONY)
	_rect(img,20,44,38,7,WOOD)
	_rect(img,24,45,30,4,COPPER)
	_rect(img,25,46,28,3,WOOD)
	_rect(img,10,38,58,6,EBONY)
	_rect(img,11,38,56,1,GOLD)
	_rect(img,12,39,54,2,CINNABAR)
	for x: int in [21,39,57]:
		var glow: Color = PLUM if x == 21 else (JADE if x == 39 else IVORY)
		var y: int = 14 if x == 39 else 22
		_rect(img,x-4,33,9,5,EBONY)
		_rect(img,x-4,33,9,1,COPPER)
		if active:
			_poly(img,[Vector2i(x,y-10),Vector2i(x+6,y),Vector2i(x,y+10),Vector2i(x-6,y)], glow)
			_poly(img,[Vector2i(x,y-8),Vector2i(x+4,y),Vector2i(x,y+7),Vector2i(x-4,y)], SLATE)
			_plum(img,Vector2i(x,y),glow)
			_rect(img,x,y+6,1,7,GOLD)
	return img


static func _plum_light() -> Image:
	var img: Image = _new_image(Vector2i(38,57))
	_steps(img,18,49,2)
	_rect(img,16,20,6,30,EBONY)
	_rect(img,17,20,2,29,COPPER)
	_rect(img,11,38,16,3,EBONY)
	_rect(img,11,38,16,1,GOLD)
	_ellipse(img,Vector2i(19,25),Vector2i(11,13),EBONY)
	_ellipse(img,Vector2i(19,25),Vector2i(10,12),Color("#23857f"))
	_ellipse(img,Vector2i(19,25),Vector2i(8,11),JADE)
	_ellipse(img,Vector2i(19,25),Vector2i(5,9),GLOW)
	_roof(img,4,14,30,false)
	_plum(img,Vector2i(19,25),PLUM)
	return img


static func _stall() -> Image:
	var img: Image = _new_image(Vector2i(100,81))
	for x: int in [12,84]:
		_rect(img,x,16,5,64,EBONY)
		_rect(img,x+1,18,2,58,CINNABAR)
		_rect(img,x+1,26,4,2,COPPER)
	_rect(img,10,19,80,16,WOOD)
	for i: int in 5:
		_rect(img,11+i*16,22,14,12,CINNABAR)
		var stripe: int = 10+i*16
		var hem: int = 34+(i+1)%2
		_rect(img,stripe+1,23,14,hem-22,CINNABAR)
		_rect(img,stripe+1,23,2,hem-22,WOOD)
		_rect(img,stripe+13,24,1,hem-23,COPPER)
		_rect(img,stripe+2,hem-2,13,1,GOLD)
		for edge: int in [-1,1]:
			_line(img,Vector2i(stripe+8,24),Vector2i(stripe+8+3*edge,27),GOLD)
			_line(img,Vector2i(stripe+8+3*edge,27),Vector2i(stripe+8,30),COPPER)
		_rect(img,stripe+7,26,2,2,IVORY)
	_roof(img,3,18,94,true)
	for x: int in [7,93]:
		_rect(img,x,17,1,20,COPPER)
		_ellipse(img,Vector2i(x,34),Vector2i(5,7),EBONY)
		_ellipse(img,Vector2i(x,34),Vector2i(4,6),CINNABAR)
		_ellipse(img,Vector2i(x,34),Vector2i(3,5),PLUM)
		_ellipse(img,Vector2i(x,34),Vector2i(2,4),GOLD)
		_rect(img,x-1,32,2,4,IVORY)
		_rect(img,x-2,28,5,1,COPPER)
		_rect(img,x-2,40,5,1,COPPER)
		_rect(img,x-1,41,3,7,CINNABAR)
		_rect(img,x-1,42,1,5,PLUM)
		_rect(img,x-1,43,3,1,GOLD)
		_line(img,Vector2i(x,48),Vector2i(x-2,51),COPPER)
		_line(img,Vector2i(x+1,48),Vector2i(x+1,52),PLUM)
	# Tiny ghost vendor with bamboo hat, moustache and red scarf.
	_ellipse(img,Vector2i(47,53),Vector2i(14,15),SLATE)
	_ellipse(img,Vector2i(47,51),Vector2i(12,13),JADE)
	_ellipse(img,Vector2i(47,50),Vector2i(11,11),GLOW)
	_poly(img,[Vector2i(27,43),Vector2i(47,30),Vector2i(68,43)], EBONY)
	_poly(img,[Vector2i(31,41),Vector2i(47,32),Vector2i(64,41)], COPPER)
	for x: int in range(32,65,4):
		_line(img,Vector2i(47,32),Vector2i(x,41),GOLD if x < 48 else WOOD)
	_rect(img,29,41,37,2,GOLD)
	_rect(img,35,43,24,1,COPPER)
	_plum(img,Vector2i(57,39),PLUM)
	for side: int in [-1,1]:
		var eye := Vector2i(47+side*5,49)
		_rect(img,eye.x-2,eye.y-1,5,1,EBONY)
		_pixel(img,eye+Vector2i(-2,0),SLATE)
		_pixel(img,eye+Vector2i(2,0),SLATE)
		_rect(img,eye.x+side*3-1,eye.y+2,3,1,PLUM)
		_line(img,Vector2i(47+side,52),Vector2i(47+side*5,53),SLATE,2)
		_line(img,Vector2i(47+side*5,53),Vector2i(47+side*7,52),SLATE)
		_ellipse(img,Vector2i(47+side*11,58),Vector2i(4,3),JADE)
		_rect(img,47+side*11-2,56,5,3,GLOW)
	_rect(img,42,55,11,4,CINNABAR)
	_rect(img,40,56,15,2,PLUM)
	_pixel(img,Vector2i(47,53),PLUM)
	_rect(img,16,59,68,20,EBONY)
	_rect(img,16,63,68,14,WOOD)
	_rect(img,13,60,74,2,COPPER)
	_rect(img,13,60,74,1,GOLD)
	_rect(img,14,77,72,1,COPPER)
	for x: int in range(20,82,12):
		_rect(img,x-2,64,10,12,EBONY)
		_rect(img,x-1,65,8,10,CINNABAR)
		_rect(img,x,66,6,9,WOOD)
		_rect(img,x+1,69,4,1,GOLD)
		_rect(img,x+2,70,2,2,COPPER)
	_ellipse(img,Vector2i(47,69),Vector2i(7,8),EBONY)
	_ellipse(img,Vector2i(47,69),Vector2i(6,7),GOLD)
	_ellipse(img,Vector2i(47,69),Vector2i(5,6),WOOD)
	_plum(img,Vector2i(47,69),IVORY)
	for x: int in [22,29,66,77]:
		var tall: int = 10 if x == 29 or x == 77 else 6
		_ellipse(img,Vector2i(x,55),Vector2i(4,5),EBONY)
		_ellipse(img,Vector2i(x,55),Vector2i(3,4),SLATE)
		_rect(img,x-2,55-tall,5,tall,BLUE)
		_rect(img,x-3,55-tall,7,2,COPPER)
		_rect(img,x-3,55-tall,7,1,GOLD)
		_rect(img,x-2,54,5,3,JADE if x != 66 else PLUM)
		_pixel(img,Vector2i(x-1,53),IVORY)
	return img


static func _festival_light() -> Image:
	# Gold paper around a hot white core, tapered towards the wick.
	var img: Image = _new_image(Vector2i(18,26))
	for y: int in 17:
		var span: int = 7 - int(y/6.0)
		var heat: float = float(y)/17
		_rect(img,9-span,2+y,2*span,1,WOOD)
		_rect(img,10-span,2+y,2*span-2,1,CINNABAR.lerp(GOLD,heat))
		_rect(img,11-span,2+y,span-2,1,PLUM.lerp(IVORY,heat))
		_rect(img,10,2+y,span-4,1,GOLD.lerp(IVORY,heat))
		_pixel(img,Vector2i(9,2+y),COPPER)
	_rect(img,3,1,12,2,COPPER)
	_rect(img,5,1,8,1,IVORY)
	_rect(img,4,17,10,2,CINNABAR)
	_rect(img,5,18,8,1,GOLD)
	_ellipse(img,Vector2i(9,16),Vector2i(2,3),IVORY)
	_rect(img,8,16,2,3,GLOW)
	_pixel(img,Vector2i(8,20),IVORY)
	_pixel(img,Vector2i(10,23),GOLD)
	return img


static func _watchtower() -> Image:
	var img := _new_image(Vector2i(54,130))
	_steps(img,37,118,3)
	_rect(img,13,31,28,87,EBONY)
	_rect(img,15,32,24,84,SLATE)
	for i: int in 5:
		var y: int = 37+i*16
		_rect(img,16,y,22,15,BLUE)
		_rect(img,17,y,17,14,SLATE)
		_rect(img,17,y+2,2,6,BLUE)
		_rect(img,15,y+14,24,1,EBONY)
		_rect(img,15,y+13,8,1,CAP)
		_line(img,Vector2i(19,y+3),Vector2i(23,y+6),EBONY)
		_pixel(img,Vector2i(24,y+6),BLUE)
	_rect(img,20,35,14,66,EBONY)
	_rect(img,21,35,12,64,WOOD)
	for i: int in 4:
		var center := Vector2i(27,43+i*14)
		for d: int in [-1,1]:
			_line(img,center+Vector2i(0,-5),center+Vector2i(d*4,0),GOLD)
			_line(img,center+Vector2i(0,5),center+Vector2i(d*4,0),COPPER)
		_rect(img,center.x-1,center.y-1,3,3,CINNABAR)
		_pixel(img,center,GOLD)
	_rect(img,9,17,36,19,EBONY)
	_rect(img,12,21,30,10,WOOD)
	for x: int in range(14,43,5):
		_rect(img,x,22,3,8,CINNABAR)
		_rect(img,x,24,2,4,GOLD)
		_pixel(img,Vector2i(x,26),IVORY)
	_rect(img,9,31,36,2,COPPER)
	_rect(img,9,31,36,1,GOLD)
	_roof(img,1,16,52,false)
	_rect(img,24,4,6,5,COPPER)
	_rect(img,26,0,2,5,GOLD)
	return img


static func _standard(danger: bool) -> Image:
	var img := _new_image(Vector2i(34,103))
	var shade: Color = WOOD if danger else Color("#17355b")
	var silk: Color = CINNABAR if danger else Color("#26767f")
	var line: Color = GOLD if danger else JADE
	for x: int in range(6,29):
		var h: int = 95 - absi(x-17)
		_rect(img,x,4,1,h,shade)
		_rect(img,x,7,1,h-9,silk if x%7 < 5 else shade)
		_rect(img,x,h,1,2,COPPER)
		_pixel(img,Vector2i(x,h-2),line)
	for x: int in [8,26]:
		_rect(img,x,5,1,82,COPPER)
		_rect(img,x,6,1,77,line)
	_rect(img,0,2,34,4,EBONY)
	_rect(img,1,3,32,2,COPPER)
	_rect(img,3,3,28,1,GOLD)
	for side: int in [-1,1]:
		var x: int = 17+side*14
		_rect(img,x,1,2,6,GOLD)
		_rect(img,x,7,1,29,COPPER)
		_rect(img,x-1,25,3,13,CINNABAR)
		_rect(img,x-1,27,3,1,GOLD)
		_line(img,Vector2i(17,11),Vector2i(17+side*8,30),line)
		_line(img,Vector2i(17,48),Vector2i(17+side*8,30),line)
		_line(img,Vector2i(17,65),Vector2i(17+side*5,60),line)
		_line(img,Vector2i(17,66),Vector2i(17+side*5,72),COPPER)
	_ellipse(img,Vector2i(17,29),Vector2i(7,9),shade)
	_plum(img,Vector2i(17,29),line)
	_line(img,Vector2i(17,36),Vector2i(17,81),line)
	_rect(img,16,79,3,3,GOLD)
	return img


static func _offering() -> Image:
	var img := _new_image(Vector2i(68,69))
	_steps(img,40,56,3)
	_rect(img,17,44,34,14,EBONY)
	for i: int in 4:
		_rect(img,18,46+3*i,32,2,BLUE)
		_rect(img,20,46+3*i,26,1,SLATE)
	_ellipse(img,Vector2i(34,40),Vector2i(22,11),EBONY)
	_ellipse(img,Vector2i(34,41),Vector2i(19,8),COPPER)
	_ellipse(img,Vector2i(34,40),Vector2i(17,7),WOOD)
	_rect(img,11,32,46,5,EBONY)
	_rect(img,12,32,44,1,GOLD)
	_rect(img,14,33,40,2,COPPER)
	for side: int in [-1,1]:
		var x: int = 34 + side*23
		_line(img,Vector2i(x,35),Vector2i(x+side*6,27),WOOD,4)
		_line(img,Vector2i(x-1,35),Vector2i(x+side*5,27),GOLD)
		_rect(img,x-3,24,7,4,COPPER)
		_rect(img,x-3,24,7,1,GOLD)
	for i: int in 3:
		var end := Vector2i(22+12*i,7+absi(i-1)*7)
		_line(img,Vector2i(30+i*4,32),end,EBONY,2)
		_line(img,Vector2i(30+i*4,32),end,COPPER)
		_rect(img,end.x,end.y,2,3,PLUM)
		_pixel(img,end,IVORY)
	_plum(img,Vector2i(34,40),GOLD)
	return img


static func _secret(damaged: bool) -> Image:
	var img: Image = _new_image(Vector2i(16,96))
	for i: int in 6:
		var y: int = i*16
		_rect(img,0,y,16,16,EBONY)
		_rect(img,1,y+1,14,14,SLATE)
		_rect(img,2,y+1,11,2,BLUE)
		_rect(img,2,y+5,2,9,BLUE)
	for y: int in 92:
		var x: int = 7 + roundi(3.0*sin(y*0.23)+1.6*cos(y*0.45))
		_rect(img,x-1,y,3,1,EBONY)
		if damaged or (y > 44 and y < 56):
			_pixel(img,Vector2i(x,y),IVORY if damaged else JADE)
		if y%19 == 5:
			_line(img,Vector2i(x,y),Vector2i(1,y-5),COPPER if damaged else EBONY)
	return img


static func _coin(crystal: bool) -> Image:
	var img: Image = _new_image(Vector2i(14,14))
	if crystal:
		_poly(img,[Vector2i(7,0),Vector2i(12,6),Vector2i(7,14),Vector2i(1,6)],JADE)
		_poly(img,[Vector2i(7,3),Vector2i(11,6),Vector2i(7,12)],BLUE)
		_rect(img,5,3,2,5,GLOW)
	else:
		_ellipse(img,Vector2i(7,7),Vector2i(6,6),COPPER)
		_ellipse(img,Vector2i(7,6),Vector2i(5,5),GOLD)
		_rect(img,5,4,4,4,WOOD)
		_rect(img,5,8,4,1,IVORY)
	return img
