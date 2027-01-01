extends "res://src/art/procedural_pixel_factory.gd"
## Low-contrast silhouettes for world-space depth. Any near-field part that
## can cross a playable lane is registered for the same local fade as bamboo.
const Brush = preload("res://src/art/sprite_canvas.gd")
const INKWASH := Color("#10162b")
const DARK := Color("#080d1d")
const FIR := Color("#192a3a")
const RIDGE := Color("#284158")
const FOG := Color("#38647a")
const DUSK := Color("#512334")
const OCHRE := Color("#a86545")
const GOLDEN := Color("#e59752")
const PAPER := Color("#ffcf83")


static func gate_roof() -> CanvasTexture:
	return generated_asset(&"slope_portico",_portico)


static func high_bamboo(bloom: bool) -> CanvasTexture:
	return generated_asset(&"slope_plums" if bloom else &"slope_reed",_bamboo.bind(bloom))


static func rigging(alt: bool) -> CanvasTexture:
	return generated_asset(&"slope_bells" if alt else &"slope_tassel",_rig.bind(alt))


static func lattice() -> CanvasTexture:
	return generated_asset(&"slope_lattice",_screen)


static func banner() -> CanvasTexture:
	return generated_asset(&"slope_banners",_flags)


static func _portico() -> Image:
	var b := Brush.new(Vector2i(300,156),Vector2(150,0))
	# A receding arcade. Roof drops toward the middle, while the paired ridge
	# tips angle away from lead-in platforms. Only the lamps catch warm light.
	for s: int in [-1,1]:
		b.shape([0,10,s*47,20,s*89,27,s*124,28,s*137,21,s*142,12,s*140,32,s*128,41,0,50],INKWASH)
		b.shape([0,14,s*54,27,s*104,31,s*134,27,s*114,37,0,44],FIR)
		for i: int in 21:
			var x := 2+i*6
			var j := roundi(sin(i*.084)*12)
			b.stroke([x*s,43-j,(x-7)*s,14+j],RIDGE)
		b.stroke([0,11,s*54,23,s*105,29,s*127,28,s*140,18,s*142,13],RIDGE,2)
		for x: int in [22,87]:
			var post := x*s
			b.px(post-5,43,INKWASH,10,113)
			b.px(post-3,44,RIDGE,4,110)
			b.px(post-2,43,FIR,5,110)
			for j: int in 3:
				b.px(post-18+j*5,44+j*5,INKWASH,36-j*10,5)
				b.px(post-17+j*5,44+j*5,RIDGE,34-j*10,1)
			b.stroke([post-3,76,post-7,63,post-22,51],INKWASH,3)
			b.stroke([post+3,76,post+7,63,post+22,51],INKWASH,3)
		var lamp := s*59
		b.px(lamp,44,INKWASH,1,19)
		b.disc(lamp,67,4,6,DUSK)
		b.px(lamp-2,63,OCHRE,5,8)
		b.px(lamp-1,64,GOLDEN,2,6)
		b.px(lamp,74,DUSK,1,9)
		b.stroke([s*12,45,s*35,60,s*59,63,s*84,52],INKWASH)
	b.px(-115,45,INKWASH,231,4)
	return b.image


static func _bamboo(bloom: bool) -> Image:
	var b := Brush.new(Vector2i(94,334))
	for i: int in (1 if bloom else 2):
		var foot := 32+i*23
		var start := foot-19+i*28
		b.stroke([start,0,foot,334],DARK,6-i*2)
		b.stroke([start+2-i,0,foot+2-i,334],FIR)
		for y: int in range(19+i*17,334,45):
			var x := roundi(lerpf(start,foot,y/334.0))
			b.px(x-4,y,DARK,9,3)
			b.px(x-3,y,FIR,7)
			if y>92 and y<259: continue
			var dx := -1 if i else 1
			b.stroke([x,y,x+dx*13,y-11,x+dx*28,y-16,x+dx*40,y-15],DARK,2)
			for j: int in 6:
				var u := x+dx*(10+j*6)
				var v := y-9-mini(j*2,7)
				var sign_y := 1 if j%2 else -1
				b.shape([u,v,u+dx*10,v+sign_y*3,u+dx*16,v+sign_y*(8+j),u+dx*6,v+sign_y*6],DARK)
				b.stroke([u,v,u+dx*6,v+sign_y*3],FIR)
	if bloom:
		b.stroke([27,-1,32,23,50,44,72,48,91,40],DARK,4)
		b.stroke([42,36,58,27,66,13],DARK,2)
		for p: Vector2i in [Vector2i(46,40),Vector2i(57,28),Vector2i(68,47),Vector2i(81,42),Vector2i(64,16)]:
			for n: int in 5:
				var a := p+Vector2i((Vector2.from_angle(n*TAU/5)*3).round())
				b.disc(a.x,a.y,2,2,Color("#711e3a"))
				b.px(a.x-1,a.y-1,Color("#ab4256"),2)
			b.px(p.x-1,p.y,OCHRE,2,2)
	return b.image


static func _rig(alt: bool) -> Image:
	var b := Brush.new(Vector2i(68,384))
	for i: int in 3:
		var x := [10,23,55][i] as int
		b.px(x,0,DARK,2 if i==0 else 1,384)
		b.px(x+1,0,RIDGE,1,384)
		for y: int in range(6+i*7,384,27):
			b.px(x-1,y,DARK,4,4)
			b.px(x-1,y+1,OCHRE,4)
		if i==0: continue
		var count := 2 if i==2 else (4 if alt else 3)
		for j: int in count:
			var y := 32+(23 if alt else 5)*i+j*(384/count)
			b.px(x-4,y,DARK,9,4)
			b.px(x-3,y+2,OCHRE,7)
			b.px(x,y+15,DUSK,1,18)
			if i==2:
				b.disc(x,y+10,6,8,DUSK)
				b.disc(x,y+10,5,7,Color("#bc3a32"))
				b.disc(x,y+10,3,6,Color("#ed7339"))
				b.px(x-1,y+5,PAPER,2,9)
				b.px(x-4,y+18,DARK,9,2)
				b.px(x-2,y+19,GOLDEN,5)
			else:
				b.shape([x-2,y+3,x+3,y+3,x+5,y+11,x+8,y+15,x-7,y+15,x-4,y+10],DARK)
				b.px(x-3,y+6,OCHRE,6,7)
				b.px(x-3,y+5,GOLDEN,2,7)
				b.px(x-5,y+13,GOLDEN,11)
				b.px(x-1,y+16,OCHRE,3,3)
				b.px(x-2,y+24,Color("#813449"),5,11)
				b.px(x-1,y+25,Color("#df7661"),1,9)
	return b.image


static func _screen() -> Image:
	var b := Brush.new(Vector2i(114,108))
	b.px(0,0,INKWASH,114,108)
	for i: int in 3:
		var x := 8+i*34
		b.px(x,18,RIDGE,29,72)
		b.px(x+2,20,FOG,25,67)
		for j: int in range(3,66,8):
			b.px(x,20+j,FIR,29,2)
		for j: int in [5,14,23]: b.px(x+j,19,FIR,2,71)
		b.stroke([x+14,24,x+26,42,x+14,64,x+3,42,x+14,24],INKWASH,2)
		b.px(x-4,18,DUSK,3,70)
		b.px(x-3,19,OCHRE,1,15)
	for x: int in [14,99]:
		for n: int in 4:
			b.px(x-14+n*3,4+n*3,RIDGE,29-n*6,3)
			b.px(x-14+n*3,6+n*3,DARK,29-n*6)
			b.px(x-7+n,4+n*3,DUSK,15-n*2,2)
	return b.image


static func _flags() -> Image:
	var b := Brush.new(Vector2i(177,195))
	# Fractured outcrop with cold, offset upper facets. A tilted standard
	# stays readable even behind the warm fire attacks.
	b.stroke([82,171,62,80,41,8],DARK,5)
	b.stroke([80,171,60,80,39,8],FOG)
	b.shape([35,13,39,0,45,10,40,21],RIDGE)
	b.shape([43,17,84,31,104,27,126,32,159,17,133,38,160,40,128,48,152,53,107,67,114,73,68,64,53,77],DARK)
	b.shape([44,20,84,34,102,29,124,35,149,24,121,41,148,42,115,49,143,53,101,63,107,69,67,61,54,70],DUSK)
	b.stroke([54,66,67,58,94,63,92,58,113,54],Color("#914044"))
	b.stroke([47,25,82,37,102,33],OCHRE,2)
	b.stroke([79,39,91,46,83,55,70,48,79,39],OCHRE,2)
	b.px(79,45,GOLDEN,3,4)
	for i: int in 6:
		var x := i*26
		var h := [28,58,91,73,44,21][i] as int
		b.shape([x-7,194,x+4,199-h,x+17,190-h,x+41,194],DARK)
		b.shape([x,194,x+4,199-h,x+17,190-h,x+8,216-h],RIDGE)
		b.stroke([x+5,199-h,x+16,190-h,x+21,208-h],FOG,2)
		b.stroke([x+18,202-h,x+12,216-h,x+17,224-h],FIR)
	return b.image
