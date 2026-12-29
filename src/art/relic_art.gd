extends "res://src/art/dungeon_art.gd"
## Hand-sized charms for the altar and the small status strip.

const Items = preload("res://src/core/relic_catalog.gd")
const Brush = preload("res://src/art/pixel_brush.gd")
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
	return img
