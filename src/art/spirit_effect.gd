extends Node2D
## Short-lived pixel accents. World positions are snapped after animation so
## near-horizontal glints and very thin trails do not swim with the camera.
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const ICE := Color(0.44,1.47,1.98)
const WHITE := Color(2.0,2.25,2.36)
const AZURE := Color(0.13,0.57,1.54)
const JADE := Color(0.15,1.26,1.04)
const PEACH := Color(1.64,0.18,0.32)
const RED := Color(1.34,0.039,0.095)
const GOLD := Color(1.8,1.16,0.36)
const INDIGO := Color(0.37,0.36,1.28)
var kind: StringName
var age: float = 0.0
var lifetime: float = 0.33
var side: float
var span: float
var _lamp: PointLight2D


func play(stage: Node, at: Vector2, style: StringName, facing: float = 1, radius: float = 36) -> void:
	kind = style
	span = radius
	side = facing
	z_index = 8
	add_to_group(&"training_transients")
	stage.add_child(self)
	global_position = at
	var tint: Color = ICE
	match kind:
		&"shatter":
			lifetime = 0.62
			tint = PEACH
		&"ice_chip":
			lifetime = 0.50
			tint = ICE
		&"cinders":
			lifetime = 0.53
			tint = Color(1.72,0.42,0.06)
		&"block": lifetime = 0.23
		&"pillar":
			lifetime = 0.40
			tint = RED
		&"rescue":
			lifetime = 0.68
			tint = JADE
		&"plague", &"mark":
			lifetime = 0.46
			tint = PEACH
		&"coin", &"crystal":
			lifetime = 0.24
			return
		&"paper", &"frenzy", &"seal":
			lifetime = 0.5
			tint = GOLD
		_: lifetime = 0.42
	_lamp = PointLight2D.new()
	_lamp.texture = Pixel.light_texture()
	_lamp.texture_scale = 0.83 if style != &"rescue" else 2.3
	_lamp.height = 32
	_lamp.color = tint
	_lamp.energy = 1.34
	add_child(_lamp)
	queue_redraw()


func _process(delta: float) -> void:
	if HitstopManager.frozen():
		return
	age += delta
	if age >= lifetime:
		queue_free()
		return
	if _lamp:
		_lamp.energy = 1.34 * pow(1.0-age/lifetime,2.0)
	queue_redraw()


static func dot(on: CanvasItem, at: Vector2, tint: Color, w: int = 1, h: int = 1) -> void:
	on.draw_rect(Rect2(at.round(),Vector2(w,h)),tint)


static func glint(on: CanvasItem, at: Vector2, tint: Color, size: int) -> void:
	dot(on,at-Vector2(size,0),tint,2*size+1)
	dot(on,at-Vector2(0,size+1),tint,1,2*size+3)
	if size > 2:
		dot(on,at-Vector2.ONE,tint,3,3)
	dot(on,at,WHITE)


static func petal(on: CanvasItem, at: Vector2, tilt: float, tint: Color) -> void:
	var dx: int = roundi(cos(tilt)*2.0)
	dot(on,at,tint,2,2)
	dot(on,at+Vector2(signi(dx),-1),tint,2,2)
	dot(on,at+Vector2(dx,-2),Color(1.7,0.64,0.52,tint.a),1,2)
	dot(on,at+Vector2(1,2),Color(0.78,0.06,0.29,tint.a))


static func rim(on: CanvasItem, at: Vector2, rx: float, ry: float, color: Color, spin: float, steps: int = 56, solid: bool = false) -> void:
	var last := at + Vector2.from_angle(spin)*Vector2(rx,ry)
	for i: int in range(1,steps+1):
		var p := at + Vector2.from_angle(spin + TAU * i / steps) * Vector2(rx,ry)
		if solid or (i % 7 < 5 and i%7 != 0):
			on.draw_line(last.round(),p.round(),color,1.0)
		elif i%7 == 0:
			dot(on,p,color,2,2)
		last = p


static func flame(on: CanvasItem, at: Vector2, height: float, phase: float, cold: bool = false) -> void:
	var outside: Color = INDIGO if cold else RED
	var inside: Color = JADE if cold else Color(1.7,0.47,0.09)
	var core: Color = ICE if cold else GOLD
	var h: int = maxi(2,ceili(height))
	for i: int in range(0,h,2):
		var t: float = float(i)/h
		var width: int = ceili(minf(h*0.25,7.0)*pow(1.0-t,0.72))
		var p: Vector2 = at + Vector2(sin(phase+t*5.5)*t*minf(h*0.28,6),-i-1)
		dot(on,p-Vector2(width,0),outside,2*width+1,2)
		if t < 0.73:
			dot(on,p-Vector2(width/2,0),inside,width+1,2)
		if t < 0.4:
			dot(on,p-Vector2(width/3,0),core,1+width/2,2)


static func warning(on: CanvasItem, at: Vector2, radius: float, t: float) -> void:
	var color := Color(1.7,0.1+0.22*sin(t*28),0.13)
	for i: int in range(-6,7):
		var w: float = radius*sqrt(1.0-pow(i/6.0,2.0))
		dot(on,at+Vector2(-w,i),Color(0.91,0.02,0.10,0.33),1+int(w*2))
	rim(on, at, radius,7,color,t*3.0,56,true)
	rim(on, at, radius*(1.35-0.35*t),10-3*t,GOLD,t*2.0)
	for i: int in 5:
		var angle: float = i*TAU/5.0 + t*PI
		petal(on,at+Vector2.from_angle(angle)*Vector2(9,5),angle,color)
	for dir: int in [-1,1]:
		var p := at+Vector2(dir*radius,-3-t*8)
		dot(on,p,color,1,4+int(t*9))
		glint(on,p,GOLD,2)


func _draw() -> void:
	var t: float = clampf(age/lifetime,0,1)
	var u: float = 1.0-pow(1.0-t,3.0)
	match kind:
		&"ice_chip": _ice_chips(t,u)
		&"cinders": _cinders(t,u)
		&"block": _block(t,u)
		&"shatter",&"plague",&"mark": _shatter(t,u)
		&"pillar":
			for i: int in 9:
				var x: float = (i-4) * span * 0.22
				var rise: float = (1.0-absf(x/span)*0.55)*(1.0-t)*(0.48+0.52*sin(t*3.4))
				flame(self,Vector2(x,0),rise*(85+24*sin(31*t+i*3.8)),i+t*11)
			rim(self,Vector2.ZERO,span*1.15,6,GOLD,t,56,true)
		&"coin", &"crystal":
			var hue: Color = GOLD if kind == &"coin" else ICE
			for i: int in 6:
				glint(self,Vector2.from_angle(i*TAU/6.0+side)*(4+u*11),Color(hue,1-t),roundi(2*(1-t)))
		&"rescue":
			rim(self,Vector2.ZERO,span*u,span*0.4*u,Color(JADE,1-t),t*4.0)
			for i: int in 32:
				var p := Vector2.from_angle(i*TAU/32+t*0.8)*Vector2(1,0.47)*(span*u+sin(i*4)*17)
				flame(self,p,32*(1-t),i+t*5,true)
		&"paper", &"seal":
			for i: int in 9:
				var p := Vector2.from_angle(TAU*i/9)*Vector2(36,29)*u+Vector2(0,26*t*t)
				var w: int = 1+roundi(absf(sin(t*11+i))*4)
				dot(self,p,Color(GOLD,1-t),w,7)
				dot(self,p+Vector2(0,1),Color(WHITE,1-t),w,5)
				dot(self,p+Vector2(w/2,2),Color(RED,1-t),1,3)
		_:
			var hue: Color = GOLD if kind in [&"frenzy",&"poise"] else ICE
			rim(self,Vector2.ZERO,span*u,span*u,Color(hue,1-t),t*4)
			for i: int in 7:
				glint(self,Vector2.from_angle(i*TAU/7+t)*span*0.82*u,Color(hue,1-t),2)


func _ice_chips(t: float, u: float) -> void:
	for i: int in 24:
		var ray := Vector2.from_angle(2.399*i+0.48)
		var p := ray*(span*(0.42+0.55*fposmod(i*0.62,1.0))*u)
		p.y += t*t*49-t*35
		if i%3==1:
			dot(self,p,Color(WHITE,1.0-t),2,2)
			continue
		# Each crystal has a dark facet, a blue plane and a short glint.
		var axis := Vector2.from_angle(t*5+i*3.76)
		var length := maxf(1.0,(6+i%5)*(1-t))
		var width := minf(2.0,0.32*length)
		for j: int in ceili(length):
			var q := p+axis*(j-length*0.5)
			var edge := axis.orthogonal()*width*(1-absf(2*j/length-1))
			draw_line((q-edge).round(),(q+edge).round(),Color(AZURE,1-t*t))
			draw_line(q.round(),(q+edge).round(),Color(ICE,1-t*t))
			if j<length*0.6: dot(self,q+edge,Color(WHITE,1-t*t))


func _cinders(t: float, u: float) -> void:
	for i: int in 29:
		var ray := Vector2.from_angle(2.399*i)
		var p := ray*(span*u*(0.44+0.56*fposmod(0.71*i,1.0)))
		p.y -= t*34.0
		if i%4==0 and t<0.65:
			flame(self,p,13*(1-t),i+t*12)
		else:
			var trail := (p-ray*(12-i%6)*(1-t)+Vector2(0,t*4)).round()
			draw_line(trail,p.round(),Color(RED,1-t),2.0)
			dot(self,p,Color(GOLD,1-t*t),2,2)
			if i%3==0: dot(self,p+Vector2(1,0),Color(WHITE,1-t))


func _block(t: float, u: float) -> void:
	var dir := Vector2(side,1)
	var fade := Color(ICE,1-t)
	for i: int in 24:
		var a: float = -1.64 + i*0.14 + 0.06*cos(i*6.3)
		var ray: Vector2 = Vector2.from_angle(a)*dir
		var end: Vector2 = ray * (8+(i*31)%41)*(0.3+u*0.85)
		var head: Vector2 = end - ray*(13+(i%3)*4)*(1-t)
		draw_line(head.round(),end.round(),Color(AZURE,1-t),2.0)
		draw_line(head.round(),end.round(),WHITE if i%3==0 else fade,1.0)
		if i%5==1:
			glint(self,end,ICE,2)
	var p := Vector2(-side*8,0)
	for i: int in range(-13,14):
		var ray := Vector2.from_angle(i*0.11)*dir
		dot(self,p+ray*(13+u*17),ICE,2,2)
		if i%2 == 0:
			dot(self,p+ray*(17+u*17),WHITE)
	glint(self,Vector2.ZERO,WHITE,roundi(11*(1-t)))


func _shatter(t: float, u: float) -> void:
	var count: int = 11 if kind == &"mark" else 27
	if kind == &"plague":
		rim(self, Vector2.ZERO,span*u,span*u,Color(PEACH,1-t),t*2)
	for i: int in count:
		var dir := Vector2.from_angle(i*2.399+0.31)
		var point := dir * (0.35 + fposmod(i*0.381,0.65)) * span * u
		point.y += t*t*35.0 - t*22
		if i%3 == 0 and kind == &"shatter":
			flame(self,point,12*(1-t),i+t*11,true)
		elif i%2 == 0:
			petal(self,point,t*8+i,Color(PEACH,1-t*t))
		else:
			dot(self,point,Color(GOLD,1-t),2,2)
			draw_line(point,point-dir*6*(1-t),Color(RED,1-t))
