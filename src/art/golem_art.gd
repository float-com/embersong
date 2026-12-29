extends "res://src/art/procedural_pixel_factory.gd"
## Red mask set into a split basalt shell. Separate silhouettes for the
## lifted fist, lateral wind-up and follow-through keep the tells readable.

const RIM := Color("#131124")
const ROCK := Color("#343451")
const BLUE := Color("#595879")
const LIT := Color("#9a91a0")
const RED := Color("#d23532")
const RUST := Color("#812336")
const EMBER := Color("#ff6333")
const BRASS := Color("#df9850")
const GOLD := Color("#ffe99f")
const SHALE := Color("#232136")
const INDIGO := Color("#414165")
const SKY := Color("#85a4ba")
const PEARL := Color("#fffaca")


static func frame(pose: int) -> CanvasTexture:
	return generated_asset(StringName("red_golem_%d" % pose), _paint.bind(pose))


static func _paint(pose: int) -> Image:
	var canvas: Image = _new_image(Vector2i(94, 80))
	var lift: int = [0, 1, -3, 3, 8, 9][pose]
	var lean: int = [0, 1, -4, -6, 9, 1][pose]
	var chest := Vector2i(45 + lean, 44 + lift)
	var glow: Color = EMBER if pose in [2,4] else GOLD
	for side: int in [-1,1]:
		var foot := Vector2i(44 + 12 * side, 73)
		_chunk(canvas, foot + Vector2i(-side*2,-7), 9, 10, ROCK)
		_chunk(canvas, foot, 11, 6, ROCK)
		_line(canvas, foot+Vector2i(-7,-6),foot+Vector2i(7,-4),RIM,3)
		_line(canvas, foot+Vector2i(-6,-7),foot+Vector2i(7,-5),BRASS)
		for i: int in 3:
			var toe := foot+Vector2i(i*5-5,1)
			_rect(canvas,toe.x-1,toe.y-1,5,5,RIM)
			_rect(canvas,toe.x-1,toe.y-1,4,4,INDIGO)
			_rect(canvas,toe.x-1,toe.y-1,3,1,SKY)
			_pixel(canvas,toe,BLUE)
	_chunk(canvas, chest + Vector2i(0,9), 17, 11, ROCK)
	_chunk(canvas, chest, 22, 15, ROCK)
	for i: int in 3:
		_line(canvas, chest + Vector2i(-13,7+i*3), chest + Vector2i(1,10+i*3), BRASS, 2)
		_line(canvas, chest + Vector2i(1,10+i*3), chest + Vector2i(15,5+i*3), RUST, 2)
	for side: int in [-1,1]:
		var shoulder := chest + Vector2i(side*19,-4)
		var fist := chest + Vector2i(side*24,10)
		if pose == 2:
			fist = chest + Vector2i(side*20,-26)
		elif pose == 3:
			fist = chest + Vector2i(side*22-3,-1+side*6)
		elif pose == 4:
			fist = Vector2i(67,67) if side > 0 else Vector2i(27,59)
		elif pose == 5:
			fist = Vector2i(70,64) if side > 0 else Vector2i(19,64)
		_line(canvas, shoulder, fist, RIM, 15)
		_line(canvas, shoulder, fist, ROCK, 11)
		_chunk(canvas, shoulder, 14, 12, BLUE)
		# Gilt stone pauldrons, with a split seam and a projecting brow.
		for plate: int in 3:
			var lip := shoulder + Vector2i(side * (plate+1),-6+plate*5)
			_poly(canvas,[Vector2i(-7,-2),Vector2i(5*side,-3),Vector2i(10*side,2),Vector2i(1,1),Vector2i(-6,3)],INDIGO,lip)
			_line(canvas,lip+Vector2i(-7*side,0),lip+Vector2i(4*side,-2),RIM,2)
			_line(canvas,lip+Vector2i(-7*side,-1),lip+Vector2i(4*side,-3),BRASS)
			_line(canvas,lip+Vector2i(4*side,-3),lip+Vector2i(9*side,0),GOLD)
			_pixel(canvas,lip+Vector2i(side*5,0),BRASS)
		var spur := shoulder+Vector2i(side*7,-6)
		_poly(canvas,[Vector2i(-side*6,1),Vector2i(side*7,-12),Vector2i(side*5,4)],SHALE,spur)
		_poly(canvas,[Vector2i(-side*4,0),Vector2i(side*6,-10),Vector2i(side*3,1)],SKY,spur)
		_line(canvas,spur+Vector2i(-side*3,0), spur+Vector2i(side*4,-6),LIT)
		var knuckle: Color = RUST if pose == 2 else ROCK
		_chunk(canvas, fist, 12, 12, knuckle)
		# Split knuckles remain visible even when both fists are overhead.
		for band: int in [-7,-4]:
			_line(canvas,fist+Vector2i(-9,band+2),fist+Vector2i(7,band-2),RIM,2)
			_line(canvas,fist+Vector2i(-9,band+1),fist+Vector2i(7,band-3),BRASS)
			_line(canvas,fist+Vector2i(-5,band),fist+Vector2i(1,band-2),GOLD)
		for i: int in 3:
			var point := fist + Vector2i(i*6-6,4)
			_chunk(canvas, point, 4, 6, BLUE)
			_line(canvas, point-Vector2i(1,4),point+Vector2i(1,-2),glow,1)
		_poly(canvas,[Vector2i(-5,0),Vector2i(0,-5),Vector2i(5,0),Vector2i(0,5)],RIM,fist)
		_poly(canvas,[Vector2i(-4,0),Vector2i(0,-4),Vector2i(4,0),Vector2i(0,4)],glow,fist)
		_rect(canvas,fist.x-1,fist.y-1,3,3,RED if pose == 2 else RUST)
		_pixel(canvas,fist,PEARL)
	var face := chest + Vector2i(3,-12)
	_chunk(canvas, face, 16, 15, RIM)
	for side: int in [-1,1]:
		var root := face + Vector2i(side*10,-5)
		var point := face + Vector2i(side*19,-22)
		_poly(canvas,[root+Vector2i(-side*4,-2),point,root+Vector2i(side*6,1),root+Vector2i(side*3,5)],RIM)
		_poly(canvas,[root+Vector2i(-side*2,-1),point+Vector2i(0,3),root+Vector2i(side*4,2)],BRASS)
		_line(canvas, root+Vector2i(-side*2,-1),point+Vector2i(0,3),GOLD)
		_line(canvas,root+Vector2i(side,1),point+Vector2i(-side*2,8),RUST,2)
		_line(canvas,root+Vector2i(-side*2,1),point+Vector2i(-side*4,10),EMBER)
		_line(canvas,root+Vector2i(side*2,-7),root+Vector2i(side*6,-5),RIM,2)
		_line(canvas,root+Vector2i(side*2,-8),root+Vector2i(side*6,-6),GOLD)
	_poly(canvas,[face+Vector2i(-13,-7),face+Vector2i(-5,-12),face+Vector2i(7,-11),face+Vector2i(13,-6),face+Vector2i(11,6),face+Vector2i(5,14),face+Vector2i(-6,13),face+Vector2i(-11,6)],RUST)
	for side: int in [-1,1]:
		var eye := face + Vector2i(side*6,-1)
		_poly(canvas,[face+Vector2i(0,-9),face+Vector2i(10*side,-8),face+Vector2i(12*side,3),face+Vector2i(4*side,7),face+Vector2i(0,5)],RED)
		_line(canvas, eye+Vector2i(-5*side,1),eye+Vector2i(6*side,-3),RIM,4)
		_poly(canvas,[Vector2i(2*side,4),Vector2i(13*side,-3),Vector2i(11*side,4),Vector2i(4*side,8)],RUST,face)
		_line(canvas,eye+Vector2i(-2*side,1),eye+Vector2i(4*side,-1),glow,2)
		_pixel(canvas,eye,PEARL)
		_line(canvas,eye+Vector2i(-2*side,-2),eye+Vector2i(5*side,-6),EMBER,2)
		_line(canvas,eye+Vector2i(2*side,-5),eye+Vector2i(5*side,-7),GOLD)
		_line(canvas,eye+Vector2i(5*side,2),eye+Vector2i(side,5),RED,2)
		_pixel(canvas,eye+Vector2i(4*side,2),BRASS)
		_poly(canvas,[face+Vector2i(8*side,5),face+Vector2i(5*side,13),face+Vector2i(4*side,6)],GOLD)
	_line(canvas, face+Vector2i(-4,8),face+Vector2i(5,8),RIM,3)
	_rect(canvas,face.x-2,face.y+9,5,3,SHALE)
	for i: int in 3:
		_pixel(canvas,face+Vector2i(i*2-2,8),GOLD)
	_line(canvas, face+Vector2i(0,-8),face+Vector2i(0,4),EMBER,2)
	_poly(canvas,[Vector2i(-3,2),Vector2i(0,-2),Vector2i(3,2),Vector2i(2,5),Vector2i(-2,5)],RUST,face)
	_line(canvas,face+Vector2i(-2,2),face+Vector2i(0,-1),GOLD)
	_line(canvas,face+Vector2i(2,2),face+Vector2i(0,-1),EMBER)
	_rect(canvas, face.x-2,face.y-10,5,3,BRASS)
	_rect(canvas, face.x-1,face.y-11,3,5,GOLD)
	for i: int in 7:
		var knot := chest+Vector2i((i-3)*4,6-absi(3-i))
		_rect(canvas, knot.x-2,knot.y-2,5,5,RIM)
		_rect(canvas, knot.x-1,knot.y-1,3,3,BRASS)
		_pixel(canvas,knot+Vector2i(-1,-1),GOLD)
	_rect(canvas,chest.x-2,chest.y+8,6,10,RUST)
	_rect(canvas,chest.x-1,chest.y+8,4,8,RED)
	_rect(canvas,chest.x,chest.y+8,2,5,GOLD)
	for side: int in [-1,1]:
		var knot := chest+Vector2i(side*11,7)
		_line(canvas,knot,knot+Vector2i(side*6,10),RIM,5)
		_line(canvas,knot,knot+Vector2i(side*6,11),RUST,3)
		_line(canvas,knot,knot+Vector2i(side*6,10),RED)
		_rect(canvas,knot.x+side*5-1,knot.y+8,4,2,BRASS)
		_rect(canvas,knot.x+side*5-1,knot.y+8,2,1,GOLD)
	return canvas


static func _chunk(canvas: Image, p: Vector2i, w: int, h: int, tone: Color) -> void:
	for edge: int in [0,2]:
		var x: int = w-edge
		var y: int = h-edge
		_poly(canvas, [p+Vector2i(-x,-y/2),p+Vector2i(-x/2,-y),p+Vector2i(x/2,-y),
			p+Vector2i(x,-y/2),p+Vector2i(x,y/2),p+Vector2i(x/2,y),p+Vector2i(-x/2,y),
			p+Vector2i(-x,y/2)], RIM if edge == 0 else tone)
	if w > 6:
		_poly(canvas,[Vector2i(-w+2,0),Vector2i(-w/2,h/2),Vector2i(2,h/2+1),Vector2i(w-2,-2),
			Vector2i(w-2,h/2),Vector2i(w/2,h-1),Vector2i(-w/2,h-1),Vector2i(-w+2,h/2)],SHALE,p)
		_poly(canvas,[Vector2i(-w/2,-h+2),Vector2i(w/2,-h+2),Vector2i(0,-h/3),Vector2i(-w+2,2)],tone.lightened(0.11),p)
		_line(canvas,p+Vector2i(-w+2,0),p+Vector2i(-w/2,h/2),BLUE)
		_line(canvas,p+Vector2i(0,-h+3),p+Vector2i(3,-h+5),SHALE)
		_line(canvas,p+Vector2i(3,-h+5),p+Vector2i(2,-h+7),SHALE)
		_pixel(canvas,p+Vector2i(1,-h+6),LIT)
	_line(canvas,p+Vector2i(-w+2,-h/2),p+Vector2i(-w/2,-h+2),SKY)
	_line(canvas,p+Vector2i(-w/2,-h+2),p+Vector2i(w/2,-h+2),LIT)
	_line(canvas,p+Vector2i(w-2,0),p+Vector2i(w/2,h-3),RIM)
