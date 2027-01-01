extends "res://src/art/procedural_pixel_factory.gd"
## World-pixel poses. Boots / gel base are anchored on the last row, including
## the flattened and airborne frames. generated_asset supplies paired normals.
const Grid = preload("res://src/art/sprite_canvas.gd")
const G = preload("res://src/core/dungeon_generator.gd")
const BLACK := Color("#140f24")
const PLUM := Color("#3b1b36")
const CINNABAR := Color("#aa2732")
const RED := Color("#ff5035")
const GOLD := Color("#ffc569")
const COAL := Color("#4d3340")
const RUST := Color("#94604c")
const BONE := Color("#c2987c")
const IVORY := Color("#ffe6ad")
const SNOW := Color("#fffde5")
const LAKE := Color("#2c4e70")
const MOON := Color("#65cde2")
const ICE := Color("#d6feff")
const DARK_ICE := Color("#244c9d")


static func frame(kind: int, pose: int, shell: bool = true) -> CanvasTexture:
	var crown := kind==G.CRYO_SLIME and shell
	var id := StringName("slope_%d_%d_%d"%[kind,pose,int(crown)])
	return generated_asset(id,_paint.bind(kind,pose,crown))


static func rock() -> CanvasTexture:
	return generated_asset(&"slope_basalt",_basalt)


static func _basalt() -> Image:
	var b := Grid.new(Vector2i(18,18),Vector2(9,9))
	_stone(b,0,1)
	return b.image


static func _paint(kind: int, pose: int, crown: bool) -> Image:
	if kind<=G.STONE_SLINGER:
		return _mountain(kind==G.TORCH_BRUTE,pose)
	return _gel(kind==G.CRYO_SLIME,pose,crown)


static func _stone(b: Grid, x: int, y: int) -> void:
	var old := b.origin
	b.origin += Vector2(x,y)
	b.shape([-7,0,-4,-6,2,-7,7,-3,6,4,1,7,-5,5],BLACK)
	b.shape([-6,-1,-3,-6,2,-6,6,-3,5,3,0,6,-4,4],Color("#9f3136"))
	b.shape([-6,-1,-3,-5,1,-6,5,-3,2,1,-1,3,-5,2],Color("#604054"))
	b.shape([-4,-3,0,-5,-1,-1,-4,0],Color("#a47569"))
	b.stroke([-6,-1,-2,0,-1,2,1,-1,4,-2,5,-4],RED,2)
	b.stroke([-5,-1,-2,0,-1,2,1,-1,3,-1],GOLD)
	b.px(2,2,BLACK,3,2)
	b.px(-3,-5,IVORY,3)
	b.px(0,4,RED,2)
	b.origin = old


static func _fire(b: Grid, x: int, y: int, flick: int) -> void:
	var old := b.origin
	b.origin += Vector2(x,y)
	b.shape([-4,1,-7,-4,-5,-10,-4,-6,-1,-9,flick,-16,3,-11,2,-6,5,-9,6,-4,4,1,1,3],CINNABAR)
	b.shape([-3,1,-5,-4,-3,-7,-2,-4,0,-9,flick,-13,2,-9,1,-4,4,-7,4,-2,2,2],Color("#ff5717"))
	b.shape([-2,1,-3,-4,-1,-2,1,-9,2,-4,3,-3,2,1],Color("#ffb228"))
	b.px(-1,-2,SNOW,3,3)
	b.px(0,-4,IVORY,1,2)
	b.px(-5+flick,-12,GOLD,1,2)
	b.px(5-flick,-10,RED)
	b.origin = old


static func _bone_mask(b: Grid, hot: bool, hurt: bool) -> void:
	# Broken ivory roundel, raised nasal ridge and an asymmetric red seal.
	b.disc(2,0,10,10,BLACK)
	b.disc(2,0,9,9,COAL)
	b.disc(2,-1,9,8,BONE)
	b.disc(3,-2,8,7,IVORY)
	b.shape([-4,-7,1,-9,7,-7,10,-4,5,-5,3,-3,-3,-4],SNOW)
	b.shape([-6,-3,-2,3,3,6,8,5,6,9,1,9,-5,5],BONE)
	b.stroke([-7,-3,-6,3,-1,8,4,9,8,7],RUST)
	b.px(0,6,IVORY,6,2)
	b.stroke([-5,-3,-4,-4,1,-1,2,2,-2,3,-5,0],COAL,2)
	b.shape([-5,-3,1,0,1,3,-3,2],BLACK)
	b.shape([6,0,11,-4,10,1,7,3],BLACK)
	var eye := RED if hot else MOON
	if hurt:
		b.px(-3,0,eye,4)
		b.px(7,0,eye,3)
	else:
		b.px(-2,0,eye,2,2)
		b.px(8,-1,eye,2,2)
		b.px(-1,0,SNOW)
		b.px(9,-1,SNOW)
	b.stroke([-3,-8,-2,-6,-3,-5,0,-3,-1,-1],COAL)
	b.stroke([3,-7,4,-3,6,-6],CINNABAR,2)
	b.px(4,-6,RED,1,3)
	b.px(3,-2,SNOW,2,4)
	b.px(3,3,RUST,2)
	b.stroke([0,5,2,6,6,5],PLUM)
	for i: int in [1,4,6]: b.px(i,6,COAL,1,2)
	b.px(-5,2,CINNABAR,3)
	b.px(-4,4,CINNABAR,2)
	if not hot:
		b.stroke([-4,-6,0,-4,2,-4],LAKE)
		b.px(-2,-5,MOON,3)


static func _mountain(hot: bool, pose: int) -> Image:
	var b := Grid.new(Vector2i(84,66),Vector2(42,65))
	var floor_pt := b.origin
	var lean: int = [0,1,-2,5,-4,-5,-7,4,1][pose]
	var drop: int = [0,1,-2,2,6,1,8,0,-1][pose]
	if not hot and pose==2: drop = 6
	var rush := pose in [3,7]
	var stride := 5 if rush else 0
	var fur := Color("#71323e") if hot else LAKE
	var tips := Color("#ce7252") if hot else Color("#779ac1")
	var tuft := Color("#ffb875") if hot else MOON
	for s: int in [-1,1]:
		var toe := s*(6+stride)
		var leg := s*5
		var up := -4 if (rush and s==(1 if pose==3 else -1)) else 0
		b.stroke([s*4,-12,leg,-8,toe,-2+up,toe+3,-2+up],BLACK,6)
		b.stroke([s*4,-12,leg,-8,toe,-3+up],fur,4)
		b.px(toe-2,-5+up,RUST,5,2)
		b.px(toe-2,-5+up,GOLD,3)
		b.px(toe+1,-2+up,BONE,4)
	b.origin = floor_pt + Vector2(lean,drop)
	var tail := -10 if not rush else -21
	b.ribbon(Vector2(-4,-16),Vector2(-22,-21),Vector2(-13,-5),Vector2(-27,tail),5,PLUM)
	b.ribbon(Vector2(-4,-16),Vector2(-22,-21),Vector2(-13,-5),Vector2(-27,tail),3,CINNABAR)
	b.stroke([-11,-17,-19,-15,-21,-12],RED)
	# Staggered back tufts and a pair of pierced ears.
	for side: int in [-1,1]:
		var tip := 17*side
		b.shape([side*6,-29,tip,-40,tip,-33,tip+2*side,-34,side*14,-25,side*9,-19],BLACK)
		b.shape([side*8,-28,tip-side,-38,side*15,-30,tip,-31,side*12,-24],tips)
		b.shape([side*9,-29,side*15,-35,side*13,-28,side*10,-24],CINNABAR if hot else PLUM)
		b.px(tip-side,-38,tuft,1,3)
		b.px(side*14,-27,GOLD,2,3)
		b.px(side*14,-23,CINNABAR,2,4)
	if not hot:
		b.disc(-10,-18,9,10,BLACK)
		b.disc(-11,-18,7,9,RUST)
		b.stroke([-17,-23,-14,-15,-10,-11],BONE)
		_stone(b,-12,-24)
	b.disc(-1,-17,10,10,BLACK)
	b.disc(-2,-18,8,9,fur)
	b.shape([-8,-19,-4,-12,0,-15,4,-10,7,-21],COAL)
	b.stroke([-7,-21,1,-14,7,-21],BONE,2)
	b.stroke([-7,-20,1,-13,7,-20],RUST)
	b.px(-9,-14,BLACK,18,6)
	b.px(-8,-14,RUST,16,4)
	for i: int in range(-8,7,3):
		b.stroke([i,-14,i+2,-11],IVORY)
	b.px(0,-14,GOLD,4,4)
	b.px(1,-13,PLUM,2,2)
	b.stroke([4,-11,5,-6,8,-4],CINNABAR,3)
	b.px(4,-9,GOLD,3)
	b.px(6,-6,RED,1,4)
	b.disc(-3,-27,13,11,BLACK)
	for n: int in 6:
		var xx := -15+n*4
		var tip_y := -40-(3 if n%2 else 0)
		b.shape([xx,-28,xx-3,tip_y,xx+4,tip_y+4,xx+7,-30],BLACK)
		b.shape([xx+1,-30,xx-2,tip_y+2,xx+4,tip_y+6,xx+5,-30],fur)
		b.stroke([xx-1,tip_y+3,xx+3,tip_y+6],tips)
	b.shape([-12,-36,-20,-29,-15,-30,-20,-23,-16,-24,-18,-17,-10,-21,-7,-32],BLACK)
	b.shape([-12,-35,-18,-30,-13,-31,-18,-25,-13,-27,-16,-20,-9,-23,-6,-31],fur)
	b.stroke([-13,-34,-15,-32,-13,-33,-12,-30,-17,-26],tips)
	var pivot := b.origin
	b.origin += Vector2(2,-27)
	_bone_mask(b,hot,pose in [4,5,6])
	b.origin = pivot
	# Raised arm and separate, foreshortened club poses.
	var hand_x := 13
	var hand_y := -16
	var end_x := 21
	var end_y := -34
	if hot:
		if pose in [2,8]:
			hand_x=17
			hand_y=-27
			end_x=20
			end_y=-45
		elif rush:
			hand_y=-19
			end_x=29
			end_y=-14 if pose==3 else -24
		elif pose in [4,5,6]:
			hand_y=-12
			end_x=25
			end_y=-9
	else:
		end_y = -21
		end_x = 22
		if pose==2:
			hand_y=-11
			end_y=-8
		if pose==7:
			hand_x=16
			hand_y=-30
		if pose==3:
			end_x=29
			end_y=-14
	b.stroke([-7,-21,-13,-16,-14,-10],BLACK,6)
	b.stroke([-7,-20,-12,-16,-14,-11],fur,4)
	b.px(-16,-13,BONE,5,2)
	b.stroke([6,-20,10,-16,hand_x,hand_y],BLACK,7)
	b.stroke([6,-20,10,-16,hand_x,hand_y],fur,4)
	b.px(9,-18,GOLD,3)
	if not hot and pose in [2,7]:
		_stone(b,hand_x+2,hand_y-4)
	else:
		b.stroke([hand_x-2,hand_y+3,end_x,end_y],BLACK,5)
		b.stroke([hand_x-2,hand_y+3,end_x,end_y],RUST,3)
		b.stroke([hand_x-1,hand_y+2,end_x,end_y],GOLD)
		b.disc(end_x,end_y,4,5,BLACK)
		b.disc(end_x,end_y,3,4,COAL)
		b.px(end_x-3,end_y+1,BONE,7,2)
		if hot: _fire(b,end_x,end_y-2,pose%3-1)
	b.disc(hand_x,hand_y,3,3,BLACK)
	b.disc(hand_x,hand_y,2,2,RUST)
	b.px(hand_x-2,hand_y-1,IVORY,4)
	if pose==6:
		b.px(-16,-32,GOLD,2,3)
		b.px(12,-37,tuft,3,2)
	return b.image

static func _crystal(b: Grid, x: int, y: int, lean: int, h: int, width: int) -> void:
	b.shape([x-width-1,y-2,x+lean,y-h-2,x+width+1,y-3,x,y+2],DARK_ICE)
	b.shape([x-width,y-2,x+lean,y-h,x,y+1],ICE)
	b.shape([x,y+1,x+lean,y-h,x+width,y-3],MOON)
	b.stroke([x+lean,y-h,x+width,y-3,x,y+1],Color("#5d97e1"))
	b.px(x+lean,y-h,SNOW,1,2)


static func _gel(cold: bool, pose: int, crown: bool) -> Image:
	var b := Grid.new(Vector2i(52,44),Vector2(26,43))
	var w: int = [14,15,19,10,16,15,18,13][pose]
	var h: int = [10,9,6,14,8,9,12,12][pose]
	var inks := [Color("#18224e"),Color("#385cb4"),Color("#357fe0ed"),Color("#4bc9edde"),Color("#adfffcde"),ICE] if cold else [
		Color("#511235"),Color("#af2441"),Color("#e73830ee"),Color("#ff7221eb"),Color("#ffb735df"),Color("#ffe593")]
	var top := -h*2
	# Curved bands follow the refracted rim. Preserve a translucent amber or
	# blue centre and a brighter meniscus on the side facing the moon.
	for row: int in range(top,1):
		var ny := (row+h)/float(h)
		var breadth := roundi(w * sqrt(maxf(0.0,1.0-ny*ny))*(1+ny*.13))
		if row==0: breadth = roundi(w*.58)
		for col: int in range(-breadth,breadth+1):
			var nx := float(col)/w
			var rim := breadth-absi(col)
			var light := sqrt((nx+.22)*(nx+.22)+(ny+.55)*(ny+.55))
			var k := 1 if light>1.21 else (2 if light>.87 else (3 if light>.52 else 4))
			if rim < 3 or row==-1: k = 4 if ny>.28 else 2
			if rim==0 or row==top or row==0: k = 0
			if row==top+1: k = 4
			b.px(col,row,inks[k])
	b.px(-w/2,0,inks[0],w)
	b.px(-w/2,-1,inks[2],w)
	b.px(-w/3,-2,inks[4],w*2/3)
	var eye_y := -h+1
	var bright := ICE if cold else SNOW
	if pose==5 or pose==4:
		b.stroke([-6,eye_y-1,-4,eye_y,-6,eye_y+1],BLACK)
		b.stroke([7,eye_y-1,5,eye_y,7,eye_y+1],BLACK)
	elif pose==2:
		b.px(-5,eye_y,BLACK,4)
		b.px(5,eye_y,BLACK,4)
	else:
		for x: int in [-4,6]:
			b.px(x-1,eye_y-2,inks[5],4,5)
			b.px(x,eye_y-2,BLACK,2,4)
			b.px(x,eye_y-2,SNOW)
	if pose==6:
		b.disc(1,eye_y+3,2,3,BLACK)
	else:
		b.px(0,eye_y+2,inks[0],2)
	for n: int in 3:
		b.px(-w+3+n,eye_y+2-n%2,inks[5],1)
		b.px(w-4-n,eye_y+2-n%2,inks[4])
	b.stroke([-w+3,-h-2,-w+5,top+4,-w+8,top+3],bright,2)
	b.px(w-5,top+4,bright,2)
	b.px(-w+2,-h,inks[5],1,2)
	b.px(w/2,-3,bright,2)
	if cold and crown:
		_crystal(b,-7,top+6,-5,10,4)
		_crystal(b,7,top+6,4,9,4)
		_crystal(b,0,top+4,0,12,5)
		b.stroke([-11,top+5,-5,top+7,1,top+6,7,top+7,11,top+5],DARK_ICE,2)
		b.stroke([-11,top+4,-5,top+6,1,top+5,7,top+6,11,top+4],ICE)
		b.px(-2,top+4,Color("#78bbff"),4,2)
		b.px(-1,top+4,SNOW,2)
		b.glint(Vector2(-7,top-2),2,SNOW)
	elif not cold:
		_fire(b,0,top+2,-2 if pose%2==0 else 2)
	if pose==6:
		for n: int in 7:
			var t := Vector2.from_angle(-PI*n/6.0)
			var spot := Vector2(0,-h)+t*Vector2(23,19)
			if cold:
				_crystal(b,roundi(spot.x),roundi(spot.y),roundi(t.x*3),5,1)
			else:
				b.glint(spot,2,GOLD)
	return b.image
