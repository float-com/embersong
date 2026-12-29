extends "res://src/art/dungeon_art.gd"
## The vaults share an architectural silhouette, but not a lock. The two
## crests are also drawn at the same pixel pitch on the map and the receipt.
const Spirit = preload("res://src/art/spirit_effect.gd")
const Grid = preload("res://src/art/sprite_canvas.gd")
const DARK := Color("#150f24")
const RED := Color("#b22942")
const TILE := Color("#334361")
const BRONZE := Color("#93533b")
const LIGHT_EDGE := Color("#fff7ce")
const CELESTE := Color("#80f7ed")
const TEAL_VAULT := Color("#315a6b")
const RIM := Color("#fdc561")


static func gate(chain: bool, opened: bool, spent: bool) -> CanvasTexture:
	var id := StringName("reward_gate_%d_%d_%d" % [int(chain),int(opened),int(spent)])
	return generated_asset(id,_paint_gate.bind(chain,opened,spent))


static func icon(chain: bool) -> CanvasTexture:
	return generated_asset(&"vault_butterfly" if chain else &"vault_hourglass",_paint_icon.bind(chain))


static func _paint_icon(chain: bool) -> Image:
	var b := Grid.new(Vector2i(32,32),Vector2(15,15))
	_crest(b,chain,true)
	return b.image


static func _crest(b: Grid, chain: bool, active: bool) -> void:
	b.disc(0,0,15,15,DARK)
	b.disc(0,0,14,14,RIM if active else COPPER)
	b.disc(0,0,13,13,BRONZE)
	b.disc(0,0,12,12,WOOD if chain else SLATE)
	var edge: Color = LIGHT_EDGE if active else GOLD
	var heart: Color = (PLUM if chain else CELESTE) if active else COPPER
	if chain:
		for s: int in [-1,1]:
			b.shape([s,-3,6*s,-7,11*s,-8,10*s,-1,6*s,2,s,1],edge)
			b.shape([s*2,-2,6*s,-6,10*s,-7,8*s,-2,6*s,1,2*s,0],heart)
			b.shape([s,2,7*s,1,9*s,6,5*s,10,2*s,6],heart)
			b.stroke([s,2,6*s,3,7*s,7,5*s,8],edge)
			b.stroke([0,-3,3*s,-7,4*s,-7],edge)
			b.px(s*7,-4,edge,2,2)
		b.px(0,-4,edge,1,12)
		b.px(-1,-3,LIGHT_EDGE,3,3)
	else:
		for side: int in [-1,1]:
			var y: int = side*9
			b.px(-7,y-1,DARK,15,3)
			b.px(-7,y,edge,15)
			b.px(-6,y-side,RIM,13)
			b.stroke([-5,side*7,-5,side*5,-1,0,-5,-side*5,-5,-side*7],edge)
			b.stroke([5,side*7,5,side*5,1,0,5,-side*5,5,-side*7],edge)
		b.shape([-4,-5,5,-5,0,0],heart)
		b.shape([-5,8,0,4,5,8],heart)
		b.px(0,0,LIGHT_EDGE,1,4)
	for i: int in 4:
		b.glint(Vector2.from_angle(i*PI/2)*14,1,edge)


static func portal(layer: CanvasItem, at: Vector2, chain: bool, t: float) -> void:
	# Subtle moving strands behind the crest; motes escape the frame in
	# front of the gilding. The door remains legible when the hero enters.
	var phase := t*2.3 + (PI if chain else 0.0)
	var tint := Color(1.6,0.31,0.38) if chain else Color(0.53,1.34,1.23)
	var gold := Color(1.56,1.07,0.51)
	for i: int in 8:
		var a: float = phase*0.43+i*2.7
		var x: float = 11*sin(a)
		var length: float = 25+17*cos(a*1.4)
		Spirit.dot(layer,at+Vector2(x,-24-length),Color(gold,0.18),1,roundi(length))
	var jewel: Vector2 = at+Vector2(0,-41+sin(phase)*3)
	for side: int in [-1,1]:
		var offset := int(6+2*cos(phase))
		var upper := jewel+Vector2(0,-10)
		var edge := jewel+Vector2(side*offset,0)
		var lower := jewel+Vector2(0,10)
		layer.draw_line(upper.round(),edge.round(),gold,1)
		layer.draw_line(edge.round(),lower.round(),gold,1)
		Spirit.dot(layer,edge,tint,1,2)
	Spirit.glint(layer,jewel,tint,3)
	for i: int in 34:
		var age: float = fposmod(t*(0.45+i%3*0.08)+i*0.829,1)
		var x: float = sin(i*23.851+age*2.3)*(13 if i%2 else 54)
		var p := at+Vector2(x,-9-age*(76 if i%2 else 120))
		var alpha: float = sin(age*PI)
		if i%9==0 and alpha>0.64:
			Spirit.glint(layer,p,tint if i%2 else gold,1)
		else:
			Spirit.dot(layer,p,Color(tint if i%3==1 else gold,alpha),1,1+i%3)
	for side: int in [-1,1]:
		var spark := at+Vector2(side*(36+3*sin(phase*0.5)),-98+cos(phase*0.5)*3)
		if chain:
			for wing: int in [-1,1]:
				var flap: int = roundi(1.5+1.5*sin(t*14+side))
				Spirit.dot(layer,spark+Vector2(wing*flap,-1),tint,2,3)
				Spirit.dot(layer,spark+Vector2(wing*flap,2),gold,2)
			Spirit.dot(layer,spark,LIGHT_EDGE,1,3)
		else:
			Spirit.glint(layer,spark,tint,2)


static func _paint_gate(chain: bool, opened: bool, spent: bool) -> Image:
	var b := Grid.new(Vector2i(122,126),Vector2(61,125))
	var lit: bool = opened and not spent
	var accent: Color = PLUM if chain else CELESTE
	# Recessed gilded doors, split down the centre when open.
	b.px(-38,-92,DARK,77,89)
	for y: int in range(-86,-6):
		var u: float = (86.0+y)/80
		var interior := Color("#342040").lerp(Color("#e95232") if chain else Color("#f5a643"),u*u)
		b.px(-28,y,interior if lit else Color("#261b30"),57)
	if lit:
		# Shallow illuminated stairs disappear into two different sanctums.
		for i: int in 13:
			var x: int = -15+2*i
			var w: int = absi(x)
			var strip: Color = Color("#c7495d",0.66) if chain else Color("#996756",0.66)
			b.px(x,-72+w/2,strip.darkened(0.14),1,36)
		for i: int in 5:
			var w: int = 5+i*3
			var step: int = -28+i*4
			b.px(-w,step,Color("#a55348") if chain else Color("#aa6741"),w*2,4)
			b.px(-w,step,RIM,w*2)
			b.px(-w+2,step,LIGHT_EDGE,w)
	for side: int in [-1,1]:
		var gap: int = 16 if opened else 1
		var x: int = gap if side>0 else -28
		var width: int = 29-gap
		b.px(x,-86,WOOD,width,79)
		b.px(x+1,-85,COPPER,width-2,77)
		b.px(x+2,-84,Color("#ad3d38") if lit else Color("#582743"),width-4,75)
		for j: int in 4:
			var y: int = -78+j*20
			b.px(x+3,y,WOOD,width-6,13)
			b.px(x+4,y+1,RED if lit else SLATE,width-8,11)
			b.px(x+3,y+15,GOLD,width-6)
			for dx: int in range(4,width-3,5):
				b.px(x+dx,y+14,IVORY,2)
		b.px(side*gap,-86,LIGHT_EDGE if lit else GOLD,1,79)
		# Carved posts with amber collars, hanging knots and cloud capitals.
		var post: int = 35*side
		b.px(post-7,-92,DARK,15,88)
		b.px(post-5,-92,BRONZE,11,84)
		b.px(post-4,-89,GOLD,9,78)
		b.px(post-2,-89,WOOD,6,78)
		b.px(post,-89,RED if lit else TILE,3,78)
		b.px(post-4,-87,LIGHT_EDGE,1,74)
		for band: int in [-86,-74,-33,-18,-12]:
			b.px(post-7,band-3,DARK,15,7)
			b.px(post-6,band-2,BRONZE,13,5)
			b.px(post-6,band-2,RIM,13,2)
			b.px(post-6,band+1,GOLD,13)
			b.px(post-5,band-2,LIGHT_EDGE,4)
			b.px(post-1,band-1,accent,3,2)
		b.disc(post,-54,6,8,BRONZE)
		b.disc(post,-54,5,7,RIM)
		b.disc(post,-54,4,6,DARK)
		b.shape([post,-60,post+3,-54,post,-48,post-3,-54],accent if lit else COPPER)
		b.px(post,-56,LIGHT_EDGE,1,4)
		b.stroke([post,-85,side*48,-91,side*49,-62],GOLD)
		var corner: int = side*49
		b.disc(corner,-68,4,5,BRONZE)
		b.disc(corner,-69,3,4,accent)
		b.px(corner-2,-72,LIGHT_EDGE,2,5)
		for j: int in 3:
			b.px(corner-2+j*2,-63,RED if j!=1 else PLUM,2,12+4*(j%2))
			b.px(corner-2+j*2,-51+4*(j%2),GOLD,2)
	# Tiered hip roof and upturned wings.
	for s: int in [-1,1]:
		b.shape([0,-121,s*28,-107,s*48,-102,s*60,-108,s*55,-94,s*41,-87,0,-87],DARK)
		b.shape([0,-118,s*28,-105,s*49,-100,s*57,-104,s*51,-96,s*30,-90,0,-90],TILE)
		for i: int in 10:
			var xx: int = s*(5+i*5)
			var yy: int = -115+mini(14,i*2)
			b.stroke([s*i*4,yy,xx,-94-i/3],SLATE,3)
			b.stroke([s*i*4,yy,xx,-94-i/3],BLUE)
			b.px(xx,-94-i/3,GOLD,2,3)
		b.stroke([0,-119,s*19,-110,s*38,-104,s*49,-102,s*58,-106,s*59,-110],BRONZE,3)
		b.stroke([0,-120,s*19,-111,s*38,-105,s*49,-103,s*58,-107,s*59,-111],RIM,2)
		b.stroke([0,-92,s*32,-93,s*51,-96,s*56,-101],RIM,2)
		b.stroke([0,-91,s*32,-92,s*51,-95],IVORY)
		for k: int in 8:
			b.px(s*(6+k*5),-90-k/4,GOLD,3,3)
		b.px(s*47,-90,BRONZE,2,4)
		b.glint(Vector2(s*49,-102),2,LIGHT_EDGE)
	b.px(-36,-87,BRONZE,73,6)
	b.px(-38,-83,RIM,77,2)
	b.px(-35,-84,LIGHT_EDGE,71)
	for i: int in 3:
		var width: int = 42+4*i
		var y: int = -8+3*i
		b.px(-width,y,DARK,2*width+1,4)
		b.px(-width+1,y+1,BRONZE,2*width-1,2)
		b.px(-width+1,y+1,RIM,2*width-1)
		b.px(-25,y+1,RED if chain else TEAL_VAULT,51,2)
		b.px(-24,y+1,accent if lit else GOLD,49)
	b.origin += Vector2(0,-92)
	_crest(b,chain,lit)
	b.origin += Vector2(0,-24)
	b.shape([-6,5,0,-9,6,5,0,9],GOLD)
	b.shape([-3,4,0,-4,3,4,0,7],accent)
	b.glint(Vector2.ZERO,2,LIGHT_EDGE)
	if not opened:
		b.origin += Vector2(0,69)
		b.stroke([-28,-12,0,1,28,-12],DARK,5)
		b.stroke([-28,-12,0,1,28,-12],GOLD,2)
		b.disc(0,-4,6,7,GOLD)
		b.disc(0,-4,4,5,DARK)
		b.px(-8,-2,WOOD,17,12)
		b.px(-6,-1,GOLD,13,9)
		b.px(-1,1,DARK,3,4)
	return b.image
