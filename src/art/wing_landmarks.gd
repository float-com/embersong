extends RefCounted
## One distant landmark per uninterrupted encounter. The silhouettes are
## unlit and use no physics, collision layers, particles or random numbers.
const Brush = preload("res://src/art/sprite_canvas.gd")
enum Motif { BRIDGE, GROVE, PAVILION, SHRINE, CHIMES, KILNS, TWIN, MARKET, DRUM, STAKES, SEAL }
const DIM := Color("#0e182a")
const INK := Color("#152239")
const DUSK := Color("#20364b")
const STONE := Color("#325166")
const FOG := Color("#53788a")
const JADE := Color("#71a5a6")
const VELVET := Color("#351e33")
const WINE := Color("#66273c")
const SILK := Color("#973646")
const BRASS := Color("#865043")
const RUST := Color("#b86745")
const LAMP := Color("#e59a62")
const EXTENT := Vector2i(448,230)
static var _images: Dictionary[int,CanvasTexture] = {}


static func picture(index: int) -> CanvasTexture:
	if _images.has(index):
		return _images[index]
	var b := Brush.new(EXTENT,Vector2(EXTENT.x/2,0))
	match index:
		Motif.BRIDGE: _crossing(b)
		Motif.GROVE: _grove(b)
		Motif.PAVILION: _pavilion(b,0,46,126)
		Motif.SHRINE: _shrine(b)
		Motif.CHIMES: _wind(b)
		Motif.KILNS: _yard(b)
		Motif.TWIN:
			_pavilion(b,74,26,103)
			_pavilion(b,-70,72,92)
		Motif.MARKET: _market(b)
		Motif.DRUM: _drum(b)
		Motif.STAKES: _stakes(b)
		Motif.SEAL: _seal(b)
	# A diffuse plate suffices at this distance. No per-pixel normal pass.
	var tex := CanvasTexture.new()
	tex.diffuse_texture = ImageTexture.create_from_image(b.image)
	_images[index] = tex
	return tex


static func _lantern(b: Brush, x: int, y: int, k: int = 6) -> void:
	b.disc(x,y,k+1,k+3,VELVET)
	b.disc(x,y,k,k+2,SILK)
	b.disc(x,y,k-2,k+2,RUST)
	b.px(x-1,y-k,LAMP,2,2*k)
	b.px(x-k+2,y-k-3,INK,k*2-3,2)
	b.px(x-k+2,y+k+2,DIM,2*k-3,2)
	b.px(x,y+k+4,WINE,1,k+3)
	b.px(x-1,y+2*k+3,SILK,3,k)


static func _garland(b: Brush, x: int, y: int, span: int, sag: int, number: int) -> void:
	for i: int in span:
		var v := float(i)/span*2-1
		b.px(i+x,y+roundi((1-v*v)*sag),INK,1,2)
	for k: int in range(1,number+1):
		var dx := k*span/(number+1)
		var p := y+roundi((1-pow(float(dx)/span*2-1,2))*sag)
		b.px(x+dx,p,DIM,1,9)
		_lantern(b,x+dx,p+13,4 if k%2==0 else 5)


static func _crossing(b: Brush) -> void:
	# A bowed bridge with an open centre. The banks disappear into mist.
	for x: int in range(-219,220):
		var y := 153+int((x*x)/920.0)
		b.px(x,y,INK,1,230-y)
		b.px(x,y,STONE,1,4)
		b.px(x,y+4,DIM,1,2)
		b.px(x,y-18,DUSK,1,3)
		if (x+210)%30==0:
			b.px(x-2,y-25,INK,5,26)
			b.disc(x,y-26,3,3,DUSK)
			b.px(x-1,y-28,FOG,3)
	for x: int in [-157,-104,0,104,157]:
		var r := 65 if x==0 else 19
		b.disc(x,229,r+10,r+2,STONE)
		b.disc(x,229,r+6,r-1,DIM)
		b.disc(x,229,r,r-4,Color.TRANSPARENT)
	for x: int in [-119,115]:
		b.px(x-3,87,DIM,6,82)
		b.px(x-2,88,STONE,2,76)
		b.px(x-17,95,INK,35,4)
		b.stroke([x-19,94,x,85,x+19,94],DUSK,3)
		b.px(x+12,99,INK,1,10)
		_lantern(b,x+12,116)


static func _grove(b: Brush) -> void:
	for layer: int in 2:
		var bark := INK if layer else DUSK
		var edge := STONE if layer else FOG
		for i: int in 12:
			var x := -211+36*i+int(sin(52*i)*12)+19*layer
			var top := x+int(38*cos(i*1.1+layer))
			b.stroke([x,230,top,-3],bark,3+layer)
			b.stroke([x+1,230,top+1,-3],edge)
			for y: int in range(22+posmod(i*17,45),228,51):
				var u := roundi(lerpf(top,x,y/230.0))
				b.px(u-3,y,bark,6,3)
				b.px(u-2,y+2,edge,3)
				if y>192: continue
				var d := -1 if (i+y)%2 else 1
				b.stroke([u,y,u+12*d,y-18,u+36*d,y-26],bark)
				for j: int in 5:
					var v := u+(9+5*j)*d
					var h := y-16-2*j
					var a := 1 if (j+i)%2 else -1
					b.shape([v,h,v+11*d,h+4*a,v+17*d,h+14*a,v+8*d,h+10*a],bark)


static func _roof(b: Brush, x: int, y: int, w: int) -> void:
	for d: int in [-1,1]:
		var e := w*d
		b.shape([x,y,x+e/3,y+26,x+e*3/4,y+39,x+e,y+27,x+e*9/10,y+47,x,y+55],DIM)
		b.shape([x,y+5,x+e/3,y+28,x+e*3/4,y+41,x+e,y+29,x+e*3/4,y+45,x,y+49],DUSK)
		for i: int in range(5,w*3/4,7):
			var v := roundi(42*pow(float(i)/w,.62))
			b.stroke([x+i*d,y+v,x+(i+7)*d,y+49-i/16],INK,2)
		b.stroke([x,y,x+e/3,y+26,x+e*3/4,y+39,x+e*7/8,y+36,x+e,y+25,x+e,y+21],STONE,2)
		b.px(x+e-1,y+18,FOG,3,4)
		var hang := x+e*7/8
		b.px(hang,y+46,INK,1,13)
		_lantern(b,hang,y+64,5)


static func _pavilion(b: Brush, x: int, y: int, w: int) -> void:
	b.px(x-1,y-19,DIM,3,22)
	b.disc(x,y-8,4,5,STONE)
	b.disc(x,y-16,2,3,BRASS)
	for s: int in [-1,1]:
		for a: int in [1,3]:
			var u := x+s*w*a/5
			b.px(u-5,y+45,DIM,10,210-y)
			b.px(u-4,y+59,WINE,4,156)
			b.px(u-4,y+64,BRASS,1,57)
			for j: int in 4:
				b.px(u-18+4*j,y+48+j*5,DUSK,37-j*8,4)
				b.px(u-16+4*j,y+52+j*5,INK,33-j*8,2)
	var extent := w*3/5
	_garland(b,x-extent,y+63,2*extent,19,5)
	_roof(b,x,y,w)
	for d: int in [-1,1]:
		b.px(x+d*extent-2,185,DIM,4,44)
		for k: int in 4:
			b.px(x+d*(extent+4+2*k),186+k*9,STONE,2,32)


static func _shrine(b: Brush) -> void:
	b.disc(0,119,82,82,INK)
	b.disc(0,119,78,78,STONE)
	b.disc(0,119,73,73,DIM)
	b.disc(0,119,65,65,Color.TRANSPARENT)
	for i: int in 48:
		var p := Vector2.from_angle(i*TAU/48.0)*76
		b.px(roundi(p.x),roundi(p.y)+119,BRASS if i%6==0 else DUSK,2,3)
	for s: int in [-1,1]:
		var u := 105*s
		b.px(u-9,58,INK,18,175)
		b.px(u-7,58,WINE,10,168)
		b.px(u-6,61,BRASS,2,152)
		b.px(u-19,65,DIM,38,9)
		b.px(u-17,71,BRASS,36,1)
		b.stroke([u,31,u+38*s,42,u+51*s,32,u+59*s,17],INK,4)
		b.px(u-4,71,SILK,6,51)
		b.px(u+32*s,42,INK,1,44)
		_lantern(b,u+32*s,95,9)
	b.px(-148,42,DIM,296,13)
	b.px(-139,45,WINE,278,5)
	b.px(-136,60,DIM,272,5)
	b.px(-16,34,BRASS,32,38)
	b.px(-14,36,VELVET,28,34)
	b.stroke([0,40,10,52,0,65,-10,52,0,40],RUST,2)
	b.px(-1,47,LAMP,3,11)


static func _wind(b: Brush) -> void:
	for i: int in 9:
		var x := -173+45*i
		var y := 37+int(52*(1+sin(i*2.0)))
		b.px(x,0,INK,2,y)
		b.disc(x,y,4,6,BRASS)
		b.shape([x-5,y,x+6,y,x+9,y+17,x+16,y+22,x-16,y+22,x-10,y+16],DIM)
		b.shape([x-4,y+2,x+2,y+2,x+4,y+16,x-8,y+16],STONE)
		b.px(x-6,y+7,FOG,2,10)
		b.px(x-14,y+20,BRASS,29,2)
		b.px(x,y+21,DIM,1,12)
		b.disc(x,y+27,3,3,RUST)
		var d := (i%3-1)*5
		b.shape([x-3,y+32,x+4,y+32,x+4+d,y+62,x-4+d,y+67],WINE if i%3 else DUSK)
		b.px(x-1,y+35,RUST if i%3 else JADE,2,4)
		b.stroke([x,y+43,x+d,y+58],BRASS if i%3 else FOG)


static func _yard(b: Brush) -> void:
	# Bronze oil cauldrons, each tied to a high angled tripod.
	for i: int in 3:
		var x := -132+i*133
		var y := 135+(i%2)*29
		for s: int in [-1,1]:
			b.stroke([x+7*s,y-105,x-66*s,231],DIM,7)
			b.stroke([x+10*s,y-101,x-63*s,231],STONE,2)
			b.stroke([x,y-73,x+38*s,y+1],INK,2)
			for j: int in 6:
				b.disc(x+s*(j*6+4),y-67+j*12,2,3,BRASS)
			b.px(x-11,y-86,BRASS,23,5)
			b.px(x-14,y-82,DUSK,28,2)
		b.disc(x,y+4,39,27,DIM)
		b.disc(x,y+4,34,23,DUSK)
		b.disc(x,y+2,30,21,INK)
		for s: int in [-1,1]:
			b.stroke([x+s*22,y+19,x+s*18,y+29,x+s*28,y+37,x+s*32,y+37],DIM,5)
			b.disc(x+40*s,y+6,6,9,INK)
			b.disc(x+40*s,y+6,3,6,STONE)
			b.stroke([x+s*25,y+11,x+s*21,y+15,x+s*15,y+14,x+s*17,y+10],STONE,2)
			b.stroke([x+s*5,y+12,x+s*10,y+15,x+s*4,y+22],BRASS,2)
			b.stroke([x+s*26,y+19,x+s*18,y+22,x+s*10,y+23],STONE)
		b.disc(x,y,40,9,DIM)
		b.disc(x,y,38,7,BRASS)
		b.disc(x,y-1,36,6,VELVET)
		b.disc(x,y,29,4,WINE)
		# Broken embers, never a continuous, platform-like bright lip.
		for j: int in 7:
			var ember := x-20+7*j
			var tip := y-8-posmod(j*53+i*41,14)
			b.shape([ember-5,y,ember-3,tip+5,ember+3,tip,ember+1,tip+5,ember+4,y-2],WINE)
			b.stroke([ember,y,ember+2,y-4,ember+1,tip+6],RUST,2)
			if j%2: b.px(ember,y-3,LAMP,2,3)
		for j: int in 11:
			var u := x-26+posmod(j*29,52)
			var v := y-9-posmod(j*157,48)
			b.px(u,v,LAMP if j%4==1 else RUST,1,2)


static func _market(b: Brush) -> void:
	for x: int in [-197,-53,128,191]:
		b.px(x-3,54,DIM,6,176)
		b.px(x-1,54,BRASS,1,160)
		b.px(x-6,65,INK,12,3)
	_garland(b,-196,67,142,26,4)
	_garland(b,-52,67,180,35,5)
	for i: int in 5:
		var x := -146+i*78
		var y := 128+(i%2)*21
		b.px(x-2,y-8,INK,4,110)
		b.shape([x-49,y+37,x-38,y+17,x,y,x+37,y+17,x+49,y+37,x,y+32],VELVET)
		for s: int in [-1,1]:
			b.shape([x,y,x+33*s,y+17,x+42*s,y+30,x,y+26],WINE if i%2 else DUSK)
			for k: int in [11,28,41]:
				b.stroke([x,y,x+k*s*2/3,y+15,x+k*s,y+28],BRASS if i%2 else STONE)
			b.px(x+39*s,y+33,DIM,1,10)
			_lantern(b,x+39*s,y+48,4)
		b.px(x-3,y-5,RUST,7,6)


static func _drum(b: Brush) -> void:
	for i: int in [-1,1]:
		b.stroke([0,126,62*i,234],DIM,10)
		b.stroke([i*3,128,66*i,231],BRASS,2)
		b.stroke([i*86,94,i*54,183],INK,5)
		b.disc(i*86,94,5,7,WINE)
		b.stroke([i*88,92,i*89,99,i*87,106,i*92,124],SILK,3)
	for r: int in [60,55,51,48,41,39,26,21]:
		var hue: Color = {60:DIM,55:BRASS,51:VELVET,48:WINE,41:BRASS,39:VELVET,26:WINE,21:VELVET}[r]
		b.disc(0,122,r,r,hue)
	for i: int in 32:
		var p := Vector2.from_angle(i*TAU/32.0)*46
		b.disc(roundi(p.x),roundi(p.y)+122,1,1,LAMP if i%4==0 else RUST)
	b.stroke([0,99,16,120,0,145,-16,120,0,99],BRASS,3)
	b.px(-1,112,RUST,3,17)


static func _stakes(b: Brush) -> void:
	for i: int in 10:
		var foot := -158+i*36
		var head := foot+int(68*sin(i*1.92))
		var y := 32+posmod(i*137,92)
		b.stroke([foot,235,head,y+29],DIM,5)
		b.stroke([foot+2,235,head+2,y+29],STONE)
		b.shape([head,y,head+8,y+24,head+5,y+31,head-4,y+31,head-8,y+25],DUSK)
		b.shape([head,y,head-1,y+24,head-8,y+25],FOG)
		b.px(head-7,y+28,BRASS,15,5)
		b.stroke([head+1,y+33,head-9,y+45,head-21,y+46,head-29,y+52],WINE,5)
		b.stroke([head-3,y+31,head-12,y+52,head-24,y+56],SILK,2)


static func _seal(b: Brush) -> void:
	# Suspended bronze mirror with six petals and chains. The cool recessed
	# centre separates it from the red ground glyphs that can hurt the player.
	for d: int in [-1,1]:
		for i: int in 11:
			var x := (54+i*9)*d
			var y := 86-i*8
			b.disc(x,y,6,6,INK)
			b.disc(x,y,4,4,STONE)
			b.disc(x,y,2,2,DIM)
	b.disc(0,120,83,83,DIM)
	b.disc(0,120,78,78,BRASS)
	b.disc(0,120,74,74,VELVET)
	b.disc(0,120,63,63,DUSK)
	b.disc(0,120,58,58,INK)
	for i: int in 24:
		var v := Vector2.from_angle(i*TAU/24.0)
		var p := v*68
		b.px(roundi(p.x)-2,roundi(p.y)+118,RUST,5,5)
		if i%4: continue
		for s: int in [-1,1]:
			var q := (v*29+v.orthogonal()*s*13).round()
			b.stroke([0,120,int(q.x),120+int(q.y),roundi(v.x*52),120+roundi(v.y*52)],STONE,4)
			b.stroke([0,120,roundi(v.x*36),120+roundi(v.y*36)],FOG,1)
	b.disc(0,120,14,14,DIM)
	b.disc(0,120,10,10,BRASS)
	b.disc(0,120,7,7,DUSK)
	b.disc(0,120,4,4,JADE)
