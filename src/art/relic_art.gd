extends "res://src/art/dungeon_art.gd"
## Hand-sized charms for the altar and the small status strip.

const Items = preload("res://src/core/relic_catalog.gd")
const Brush = preload("res://src/art/sprite_canvas.gd")
const CRIMSON := Color("#d62841")
const BRINE := Color("#246873")
const LEMON := Color("#fff3bf")


static func icon(id: StringName) -> CanvasTexture:
	return generated_asset(StringName("relic_" + String(id)),_draw_icon.bind(id))


static func _draw_icon(id: StringName) -> Image:
	var pen := Brush.new(Vector2i(32,32),Vector2(16,16))
	var img: Image = pen.image
	match id:
		Items.RAGE:
			pen.ribbon(Vector2(-4,9),Vector2(-21,-8),Vector2(4,-5),Vector2(-4,-16),12,CRIMSON,0.24)
			pen.ribbon(Vector2(3,8),Vector2(15,3),Vector2(7,-4),Vector2(9,-10),8,PLUM)
			for side: int in [-1,1]:
				pen.oval(Vector2(side*4,0),Vector2(5,6),GOLD)
			_poly(img,[Vector2i(7,16),Vector2i(25,16),Vector2i(16,28)],GOLD)
			_poly(img,[Vector2i(9,14),Vector2i(16,16),Vector2i(21,12),Vector2i(22,17),Vector2i(16,25)],CRIMSON)
			pen.glint(Vector2(-3,-2),3,LEMON)
		Items.DANCE:
			for side: int in [-1,1]:
				var wing := Vector2(side,1)
				pen.ribbon(Vector2(0,4),Vector2(9,-2)*wing,Vector2(1,-7)*wing,Vector2(14,-13)*wing,11,PLUM)
				pen.ribbon(Vector2.ZERO,Vector2(6,-8)*wing,Vector2(4,-5)*wing,Vector2(12,-11)*wing,4,GOLD)
				pen.oval(Vector2(6,6)*wing,Vector2(4,5),CRIMSON,0.45*side)
				pen.oval(Vector2(6,6)*wing,Vector2(2,3),GOLD,0.45*side)
				_line(img,Vector2i(16,13),Vector2i(16+3*side,7),IVORY)
			pen.glint(Vector2.ZERO,5,LEMON)
		Items.IMPACT:
			_poly(img,[Vector2i(3,28),Vector2i(15,7),Vector2i(24,15)],GOLD)
			_line(img,Vector2i(19,11),Vector2i(4,27),IVORY,2)
			_line(img,Vector2i(13,5),Vector2i(25,17),CINNABAR,6)
			_line(img,Vector2i(12,3),Vector2i(28,19),GOLD,3)
			_line(img,Vector2i(18,10),Vector2i(24,4),PLUM,6)
			pen.glint(Vector2(6,-9),3,LEMON)
			pen.glint(Vector2(-6,6),3,LEMON)
		Items.BLOOM:
			for j: int in 5:
				var angle: float = j*TAU/5.0-PI*0.5
				var petal := Vector2.from_angle(angle)
				pen.oval(petal*8,Vector2(5,5),BRINE)
				pen.oval(petal*8,Vector2(4,4),JADE)
				pen.oval(petal*6,Vector2(2,2),GLOW)
				pen.dot(petal*12,BRINE)
			pen.oval(Vector2.ZERO,Vector2(5,5),CINNABAR)
			pen.glint(Vector2.ZERO,4,LEMON)
		Items.HASTE:
			_ellipse(img,Vector2i(16,10),Vector2i(4,8),GOLD)
			_ellipse(img,Vector2i(16,10),Vector2i(3,7),EBONY)
			_rect(img,7,10,19,11,BRINE)
			for i: int in 3:
				_rect(img,9+i*5,10,4,10,JADE if i != 1 else GLOW)
			_roof(img,3,9,26,false)
			_rect(img,7,21,19,2,GOLD)
			_rect(img,15,23,3,7,PLUM)
			pen.glint(Vector2(0,0),4,GLOW)
		Items.MIRROR:
			_line(img,Vector2i(5,27),Vector2i(17,14),COPPER,5)
			_line(img,Vector2i(5,26),Vector2i(17,13),GOLD,2)
			for i: int in 4:
				var colors: Array[Color] = [GOLD,SLATE,JADE,BRINE]
				_ellipse(img,Vector2i(18,13),Vector2i(11-i,11-i),colors[i])
			_line(img,Vector2i(12,15),Vector2i(20,7),JADE,2)
			pen.glint(Vector2(6,-1),4,GLOW)
			pen.glint(Vector2(-4,-7),2,GLOW)
		Items.LIFE:
			for i: int in 4:
				var delta := Vector2i(Vector2.from_angle(i*PI*0.5)*7)
				_ellipse(img,Vector2i(16,13)+delta,Vector2i(5,5),GOLD)
				_ellipse(img,Vector2i(16,13)+delta,Vector2i(3,3),WOOD)
			_rect(img,14,23,5,7,CRIMSON)
			_rect(img,16,23,1,8,PLUM)
			_plum(img,Vector2i(16,13),PLUM)
			pen.glint(Vector2(-6,-9),3,LEMON)
		Items.RALLY:
			_poly(img,[Vector2i(12,1),Vector2i(26,6),Vector2i(18,29),Vector2i(4,24)],COPPER)
			_poly(img,[Vector2i(13,3),Vector2i(24,7),Vector2i(17,27),Vector2i(6,23)],LEMON)
			_line(img,Vector2i(14,7),Vector2i(20,9),CRIMSON,2)
			_line(img,Vector2i(19,9),Vector2i(11,14),CRIMSON,2)
			_line(img,Vector2i(11,14),Vector2i(17,17),CRIMSON,2)
			_line(img,Vector2i(17,17),Vector2i(11,21),CRIMSON,2)
			pen.glint(Vector2(7,-8),3,GLOW)
		Items.GUARD:
			_ellipse(img,Vector2i(16,7),Vector2i(4,5),COPPER)
			_ellipse(img,Vector2i(16,7),Vector2i(2,3),GOLD)
			_ellipse(img,Vector2i(16,14),Vector2i(9,8),GOLD)
			_ellipse(img,Vector2i(16,21),Vector2i(11,4),LEMON)
			_ellipse(img,Vector2i(16,22),Vector2i(9,3),WOOD)
			_rect(img,14,20,5,6,PLUM)
			_line(img,Vector2i(9,12),Vector2i(24,12),CINNABAR,2)
			pen.glint(Vector2(-5,-5),4,GLOW)
		Items.TRAIL:
			for i: int in 3:
				var a := Vector2(-13,5+i*4)
				var d := Vector2(14,-9+9*i)
				pen.ribbon(a,a+Vector2(8,-12),d+Vector2(-6,8),d,6,CRIMSON)
				pen.ribbon(a,a+Vector2(9,-12),d+Vector2(-8,10),d,2,GOLD)
			pen.shape([-7,-1,-14,-9,-6,-8,-2,-5,4,-14,8,-14,6,-3,-1,2],PLUM)
			pen.stroke([-13,-9,-4,-4,5,-13],IVORY)
			pen.glint(Vector2(-2,-4),4,LEMON)
		Items.FRENZY:
			for side: int in [-1,1]:
				pen.ribbon(Vector2(0,11),Vector2(13*side,8),Vector2(6*side,-4),Vector2(14*side,-11),7,CRIMSON)
				pen.ribbon(Vector2(0,10),Vector2(15*side,6),Vector2(6*side,-4),Vector2(14*side,-11),2,IVORY)
			pen.shape([0,-15,7,-1,6,6,0,13,-7,5,-7,-1],GOLD)
			pen.shape([0,-10,5,2,0,9,-5,2],CRIMSON)
			pen.glint(Vector2(-1,2),4,LEMON)
		Items.RIFT:
			pen.px(-2,-15,COPPER,5,14)
			pen.px(0,-15,LEMON,2,15)
			pen.shape([-8,-9,0,-3,9,-9,1,9],GOLD)
			pen.shape([-5,-6,0,-2,5,-6,0,6],CRIMSON)
			for side: int in [-1,1]:
				pen.stroke([0,8,7*side,2,9*side,5,15*side,0],PLUM,2)
				pen.stroke([0,8,5*side,6,14*side,9],GOLD)
				pen.stroke([0,9,4*side,11,10*side,10],CRIMSON,2)
			pen.glint(Vector2(0,8),5,LEMON)
		Items.PLAGUE:
			for j: int in 5:
				var ray := Vector2.from_angle(j*TAU/5-PI/2)
				pen.oval(ray*9,Vector2(5,5),JADE)
				pen.oval(ray*8,Vector2(4,4),CRIMSON)
				pen.dot(ray*11,PLUM,2,2)
			pen.disc(0,0,7,7,SLATE)
			pen.disc(0,-1,5,5,IVORY)
			pen.px(-3,1,IVORY,7,4)
			for side: int in [-1,1]:
				pen.disc(2*side,-1,1,1,WOOD)
				pen.px(side,3,BRINE,1,2)
		Items.TRINITY:
			for i: int in [-1,1,0]:
				var p := Vector2(i*9,1+6*abs(i))
				pen.oval(p,Vector2(6,6),BRINE)
				pen.ribbon(p,p-Vector2(10,9),p+Vector2(6,-8),p-Vector2(1,17),10,JADE)
				pen.oval(p,Vector2(4,4),JADE)
				pen.glint(p,3,LEMON)
				pen.dot(p+Vector2(2,-6),GLOW)
		Items.EROSION:
			pen.shape([-5,-11,6,-11,11,-6,11,6,6,12,-5,12,-11,6,-11,-6],GOLD)
			pen.disc(0,0,10,10,BRINE)
			pen.disc(0,0,9,9,JADE)
			pen.disc(0,0,7,7,SLATE)
			for i: int in 2:
				pen.stroke([-5,-5+i*5,0,-1+i*5,5,-5+i*5],GLOW,2)
			pen.glint(Vector2(9,-8),3,LEMON)
			pen.glint(Vector2(-9,8),3,JADE)
		Items.COUPON:
			pen.px(-14,-10,COPPER,29,21)
			pen.px(-13,-9,IVORY,27,18)
			pen.px(-11,-7,CRIMSON,23,14)
			pen.px(-10,-6,LEMON,21,12)
			for i: int in 5:
				pen.px(5,-9+i*4,COPPER,1,2)
			pen.px(7,-4,CRIMSON,3,8)
			pen.stroke([-8,-1,2,-4],CRIMSON,2)
			pen.stroke([-4,-5,-4,3,1,3,1,1],CRIMSON,2)
			pen.glint(Vector2(-11,-8),4,GLOW)
		Items.PAPER:
			pen.stroke([-4,-1,-7,12],GOLD,6)
			pen.stroke([4,-1,7,12],GOLD,6)
			pen.px(-6,-3,IVORY,13,10)
			pen.px(-4,-13,LEMON,9,9)
			pen.stroke([-13,-5,0,1,13,-5],IVORY,5)
			pen.px(-2,-10,CRIMSON,1,2)
			pen.px(2,-10,CRIMSON,1,2)
			pen.px(-7,0,CRIMSON,15,2)
			pen.glint(Vector2(0,2),2,GLOW)
		Items.FEAST:
			pen.ribbon(Vector2(-6,2),Vector2(-16,12),Vector2(-5,8),Vector2(-13,13),10,JADE,1)
			pen.disc(1,-2,12,11,JADE)
			pen.disc(1,-3,10,9,LEMON)
			for side: int in [-1,1]:
				pen.stroke([1+side*7,-3,1+side*5,-5,1+side*3,-3],SLATE,2)
				pen.shape([1,7,1+side*10,3,1+side*9,13],CRIMSON)
			pen.stroke([-1,-1,1,1,3,-1],CRIMSON)
			pen.glint(Vector2(0,7),3,GOLD)
	return img
