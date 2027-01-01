extends "res://src/art/procedural_pixel_factory.gd"
## Draw an entire span at collider width. No repeating bright vertical seams.
const Brush = preload("res://src/art/sprite_canvas.gd")
const DARK := Color("#100f22")
const BRONZE := Color("#ac6031")
const BRASS := Color("#f9b459")
const HONEY := Color("#ffe5a2")


static func board(width: int) -> CanvasTexture:
	return generated_asset(StringName("ash_walk_%d"%width),_walk.bind(width))


static func stone(width: int) -> CanvasTexture:
	return generated_asset(StringName("ash_step_%d"%width),_step.bind(width))


static func seal() -> CanvasTexture:
	return generated_asset(&"ash_seal",_seal)


static func foundation(width: int, warm := false) -> CanvasTexture:
	return generated_asset(StringName("plinth_%d_%d" % [width, int(warm)]), _plinth.bind(width, warm))


static func _plinth(width: int, warm: bool) -> Image:
	# Long staggered ashlar under the walkable lip, falling off into shadow.
	var b := Brush.new(Vector2i(width, 32))
	var base := Color("4b2b34") if warm else Color("2c3247")
	var light := Color("966040") if warm else Color("555067")
	b.px(0, 0, Color("0d0c19"), width, 32)
	for row: int in 3:
		var y := 4 + row * 10
		for x: int in range(-17 * (row % 2), width, 34):
			var vein := posmod(x * 3 + 17 * row, 13)
			var face := base.darkened(row * .19 + vein * .011)
			b.px(x + 1, y, face, 33, 9)
			b.px(x + 2, y, light.darkened(.20 * row + .12), 30)
			b.px(x + 2, y + 1, face.lightened(.05), 1, 6)
			b.px(x + 2, y + 7, face.darkened(.23), 31, 2)
			b.px(x + 6 + vein, y + 5, face.darkened(.14), 9)
			b.px(x + 12 + vein, y + 4, face.darkened(.14), 4)
			b.px(x + 29 - vein, y + 2, face.lightened(.06), 3)
			if vein < 3:
				b.px(x + 12, y, DARK, 1, 2)
				b.px(x + 11, y + 2, DARK, 1, 2)
	for x: int in range(0, width, 68):
		b.px(x, 0, light, 67)
		b.px(x, 1, base, 67, 2)
		b.px(x + 8, 0, BRONZE.darkened(.24), 14)
		b.px(x + 12, 0, BRASS.darkened(.20), 4)
		# Old copper tying plate with a tiny lamp inset.
		b.px(x + 46, 1, DARK, 9, 6)
		b.px(x + 48, 7, DARK, 5, 2)
		b.px(x + 47, 2, BRONZE.darkened(.4), 7)
		b.px(x + 49, 4, BRONZE, 3)
		b.px(x + 50, 3, BRASS, 1, 3)
		b.px(x + 50, 4, HONEY)
	return b.image


static func _walk(w: int) -> Image:
	var b := Brush.new(Vector2i(w,12))
	b.px(0,0,DARK,w,9)
	b.px(1,2,Color("#723733"),w-2,4)
	b.px(0,1,Color("#c0733f"),w)
	b.px(0,0,HONEY,w)
	b.px(1,6,Color("#402038"),w-2)
	b.px(2,7,Color("#874935"),w-4)
	for i: int in range(9,w-9,16):
		var length := mini(12,w-i-5)
		b.px(i,0,BRASS,2)
		b.px(i,1,Color("#612934"),1,5)
		b.px(i+2,2,Color("#b35a34"),length)
		b.px(i+4,4,Color("#452033"),length-3)
		b.px(i+1,5,Color("#884039"),length/2)
		b.px(i+3,3,Color("#d48448"),3)
	for i: int in range(31,w-13,48):
		b.px(i-1,1,DARK,5,8)
		b.px(i,1,BRONZE,3,7)
		b.px(i,1,HONEY,1,5)
		b.px(i+1,3,DARK)
		b.px(i+1,4,BRASS)
	for s: int in [-1,1]:
		for i: int in 9:
			var x := i if s<0 else w-i-1
			var length := 9 if i<3 else maxi(2,11-i)
			b.px(x,1,DARK,1,length)
			b.px(x,1,BRONZE,1,length-1)
			b.px(x,1,BRASS,1,2)
			if i<2: b.px(x,1,HONEY,1,7-i*3)
			if i in [3,4]: b.px(x,4,BRASS)
			if i==3: b.px(x,3,DARK)
			if i==2: b.px(x,8,BRASS)
	return b.image


static func _step(w: int) -> Image:
	var b := Brush.new(Vector2i(w,19))
	b.px(0,14,Color("#070915af"),w,5)
	b.px(0,0,DARK,w,16)
	b.px(1,2,Color("#3c4962"),w-2,10)
	b.px(1,1,Color("#728798"),w-2,3)
	b.px(0,0,Color("#a9bfbd"),w)
	b.px(1,4,Color("#262335"),w-2)
	b.px(1,10,Color("#273044"),w-2,3)
	b.px(2,13,Color("#42495a"),w-4)
	for i: int in range(4,w-4,14):
		b.px(i,2,Color("#53687b"),4)
		b.px(i+1,6,Color("#59677d"),7)
		b.px(i+4,8,Color("#475572"),2)
		b.px(i+9,5,Color("#1b1b2e"),1,8)
		b.px(i+10,5,Color("#566074"),1,6)
	b.px(2,0,Color("#e3eddb"),6)
	b.px(w-5,0,Color("#d0ded4"),3)
	return b.image


static func _seal() -> Image:
	var b := Brush.new(Vector2i(16,12))
	b.shape([0,5,8,0,16,5,8,12],DARK)
	b.stroke([1,5,8,1,14,5,8,10,1,5],BRONZE,2)
	b.stroke([2,5,8,1,14,5,8,9,2,5],BRASS)
	b.shape([5,5,8,3,11,5,8,8],HONEY)
	b.px(7,4,DARK,2,3)
	b.px(0,5,HONEY,2)
	b.px(14,5,HONEY,2)
	return b.image
