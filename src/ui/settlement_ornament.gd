extends Control
## Vector and pixel ornament layer shared by the two painted scrolls.
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Layout = preload("res://src/ui/settlement_layout.gd")
const Type = preload("res://src/ui/ui_type.gd")
const GOLD := Color("#edb569")
const HONEY := Color("#ffedb3")
const CREAM := Color("#fff2d4")
const JADE := Color("#90f6dd")
const NIGHT := Color("#100d19")
const COPPER := Color("#845334")
const RED := Color("#a31f27")
const INK := Color("#090a12")
static var _paintings := {}
var warm := true
var clock := 0.0
var accent := GOLD
var quiet := Color("#beac99")
var dark := Color("#24151c")
var edge := Color("#845334")
var ember := Color("#ff7026")


static func painting(path: String) -> Texture2D:
	if not _paintings.has(path):
		var source := Pixel.load_image(path)
		if not source: return null
		source.generate_mipmaps()
		_paintings[path] = ImageTexture.create_from_image(source)
	return _paintings[path]


func set_theme_colors(victory: bool) -> void:
	warm = victory
	accent = GOLD if warm else Color("#94dfdc")
	quiet = Color("#d9bfaa") if warm else Color("#b1cdd2")
	dark = Color("#291820") if warm else Color("#102531")
	edge = Color("#925337") if warm else Color("#39636b")
	ember = Color("#ff5b15") if warm else Color("#43cfde")


func _halo(at: Vector2, radius: Vector2, color: Color) -> void:
	draw_texture_rect(Pixel.light_texture(),Rect2(at-radius,radius*2.0),false,color)


func _gradient(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]),
		PackedColorArray([top,top,bottom,bottom]))


func _outline(points: PackedVector2Array, line: Color, px := 1.0) -> void:
	var loop := points.duplicate()
	loop.append(points[0])
	draw_polyline(loop,line,px,true)


func _octagon(r: Rect2, cut: float) -> PackedVector2Array:
	var dx := Vector2(cut,0)
	var dy := Vector2(0,cut)
	var tr := Vector2(r.end.x,r.position.y)
	var bl := Vector2(r.position.x,r.end.y)
	return PackedVector2Array([r.position+dx,tr-dx,tr+dy,r.end-dy,r.end-dx,bl+dx,bl-dy,r.position+dy])


func _tile(box: Rect2, ink: Color, border: Color, cut := 7.0, weight := 1.0) -> void:
	var path := _octagon(box,cut)
	draw_colored_polygon(path,ink)
	_outline(path,border,weight)


func _kite(c: Vector2, r: float, ink: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c+Vector2.UP*r,c+Vector2.RIGHT*r,c+Vector2.DOWN*r,c+Vector2.LEFT*r]),ink)


func _star(c: Vector2, r: float, ink: Color) -> void:
	var points := PackedVector2Array()
	for i: int in 8:
		points.append(c+Vector2.from_angle(i*PI/4)*r*(1.0 if i%2==0 else .24))
	draw_colored_polygon(points,ink)


func _capsule(box: Rect2, fill: Color, rim: Color) -> void:
	var radius := box.size.y*.5
	var points := PackedVector2Array()
	for s: int in [1,-1]:
		var center := box.get_center()+Vector2(s*(box.size.x*.5-radius),0)
		for i: int in 11:
			points.append(center+Vector2.from_angle(PI*(i*.1-.5))*radius*s)
	draw_colored_polygon(points,fill)
	_outline(points,rim)


func _rule(mid: Vector2, w: float, color: Color) -> void:
	for side: int in [-1,1]:
		draw_line(mid+Vector2(9*side,0),mid+Vector2(w*side,0),color,1)
		_kite(mid+Vector2(side*(w-4),0),2.5,color)
	_kite(mid,5,color)
	_kite(mid,2,NIGHT)


func _corner(p: Vector2, dx: int, dy: int) -> void:
	# Stepped fret and two coiled ruyi clouds.
	var s := Vector2(dx,dy)
	var path := PackedVector2Array()
	for v: Vector2 in [Vector2(0,49),Vector2(0,0),Vector2(83,0),Vector2(72,4),Vector2(34,4),
		Vector2(34,11),Vector2(12,11),Vector2(12,23),Vector2(6,23),Vector2(6,43),Vector2(0,49)]:
		path.append(p+s*v)
	draw_colored_polygon(path,Color("#67311f"))
	_outline(path,GOLD,1.3)
	_kite(p+s*Vector2(6,6),4.4,HONEY)
	_kite(p+s*Vector2(6,6),2.6,RED)
	for j: int in 2:
		var coil := PackedVector2Array()
		for k: int in 25:
			var a := k*.31
			var r := 8.0-k*.29
			var v := Vector2(23,18)+Vector2.from_angle(a)*r
			coil.append(p+s*(v if j==0 else Vector2(v.y,v.x+8)))
		draw_polyline(coil,Color(GOLD,.82),1.6,true)


func _backdrop() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#080810"))
	var landscape := painting("res://assets/scenery/moon_pass.png")
	if landscape:
		var extent := landscape.get_size()
		extent *= maxf(size.x/extent.x,size.y/extent.y)
		draw_texture_rect(landscape,Rect2((size-extent)*.5,extent),false,Color("#a36151") if warm else Color("#618aa1"))
	_gradient(Rect2(Vector2.ZERO,size),Color("#21070b90") if warm else Color("#08172b8c"),Color("#06060bda"))
	for i: int in 6:
		var p := Vector2((i+.5)*size.x/6.0,size.y*(.82+.065*cos(clock*.6+i)))
		_halo(p,Vector2(470,63+23*sin(i)),Color(ember,.06 if warm else .13))
	for side: int in [-1,1]:
		var x := size.x*.5+(size.x*.5-66)*side
		if warm:
			_branch(Vector2(x,1),-side,1.27)
		else:
			_lamp(Vector2(x,112+22*side),1.16)
	for i: int in 52:
		var p := Vector2(fposmod(83.37*i+sin(clock*.64+i)*23,size.x),fposmod(i*107.03+clock*(19+i%13),size.y))
		var a := .34+.29*sin(i*1.1+clock*1.5)
		if warm and i%4==0:
			_butterfly(p,5+float(i%5),a)
		else:
			_star(p,1.4+i%4,Color(accent,a))


func _branch(at: Vector2, side: int, scale_factor: float) -> void:
	var d := Vector2(side,1)*scale_factor
	var wood := Color("#160d18")
	for path: Array in [[-11,-2, -2,26, 16,41, 20,59, 44,72, 61,71],
		[4,32, 24,33, 35,24, 57,21], [25,61, 47,53, 54,39], [19,60, 16,81, 6,99]]:
		for i: int in range(2,path.size(),2):
			var p := at+d*Vector2(path[i-2],path[i-1])
			var q := at+d*Vector2(path[i],path[i+1])
			draw_line(p,q,wood,maxf(1,7-.6*i),true)
			draw_line(p+Vector2.UP,q+Vector2.UP,Color("#ad573992"),1.1,true)
	for i: int in 9:
		var v: Vector2 = [Vector2(37,24),Vector2(49,21),Vector2(43,55),Vector2(54,41),Vector2(7,96),
			Vector2(18,74),Vector2(20,42),Vector2(47,72),Vector2(61,70)][i]
		var p := at+v*d
		var r := (3.0+i%3)*scale_factor
		for j: int in 5:
			var petal := p+Vector2.from_angle(i+j*TAU/5)*r*.85
			draw_circle(petal,r*.72,Color("#9d172b") if j%2 else Color("#e03c39"),true,-1,true)
			draw_circle(petal+Vector2.UP,r*.42,Color("#fb6450"),true,-1,true)
		_star(p,r,HONEY)


func _lamp(at: Vector2, factor: float) -> void:
	var c := at+Vector2(sin(clock*1.4+at.y)*5,0)
	var p := 17.0*factor
	var blink := .6 + .17*sin(clock*3.4)+.05*cos(clock*5.2)
	draw_line(Vector2(at.x,0),c,Color("#976c45"),1.3)
	_halo(c,Vector2.ONE*(64+30*blink)*factor,Color(ember,blink))
	draw_line(c,c+Vector2(c.x-at.x,52*factor),GOLD,1.7,true)
	_tile(Rect2(c-Vector2(p,p*1.45),Vector2(2*p,p*2.9)),Color("#14505b"),GOLD,p*.55)
	for i: int in [-1,0,1]:
		draw_line(c+Vector2(p*.59*i,-p*1.23),c+Vector2(p*.59*i,p*1.23),Color(CREAM,.46),1.3)
	_kite(c,p*.86,Color("#a6f8e6"))
	_star(c,p*.7,CREAM)
	for s: int in [-1,1]:
		draw_line(c+Vector2(-p,s*p*1.33),c+Vector2(p,s*p*1.33),GOLD,2.0)
	_kite(c+Vector2(c.x-at.x,52*factor),3*factor,GOLD)


func _butterfly(p: Vector2, r: float, a: float) -> void:
	var swing := .6+.38*sin(7*clock+p.x)
	for side: int in [-1,1]:
		var x := Vector2(side*swing,0)*r
		var y := Vector2(0,r)
		draw_colored_polygon(PackedVector2Array([p,p+x-y*.84,p+x*.75,p+x*.44+y*.53]),Color("#ff5032",a))
		draw_line(p,p+x-y*.84,Color(HONEY,a),1.2,true)


func _scroll(m: Layout) -> void:
	var panel := Rect2(0,0,m.width,660)
	_tile(panel.grow(7),Color("#080811da"),Color("#5f3a27"),23)
	_tile(panel,Color("#230e16") if warm else Color("#0b1523"),GOLD,17,1.7)
	_tile(panel.grow(-7),NIGHT,Color(COPPER,.94),12)
	var hero := Rect2(12,12,m.spine-12,636)
	_gradient(hero,Color("#6a1b1d") if warm else Color("#124050"),Color("#1a0e18") if warm else Color("#0c1525"))
	_gradient(Rect2(m.spine+1,12,m.width-m.spine-13,636),Color("#2b141a") if warm else Color("#122737"),Color("#140e16"))
	for y: int in range(33,649,34):
		for xx: int in range(34,m.width-25,43):
			var p := Vector2(xx+(9 if y%4==1 else 0),y)
			var color := Color(accent,.047 if p.x>m.spine else .069)
			draw_arc(p,17,PI,TAU,14,color,.8)
			draw_arc(p,12,PI,TAU,12,color,.7)
			_kite(p-Vector2(0,6),2.3,color)
	var column := Vector2(m.spine,0)
	draw_line(column+Vector2(0,15),column+Vector2(0,645),COPPER,1.6)
	for y: int in [36,330,624]:
		_kite(column+Vector2(0,y),9,GOLD)
		_kite(column+Vector2(0,y),6,RED if warm else dark)
	for dx: int in [-1,1]:
		for dy: int in [-1,1]:
			_corner(Vector2(11 if dx==1 else m.width-11,11 if dy==1 else 649),dx,dy)
