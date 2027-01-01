extends RefCounted
## The warning and damage interval come directly from the live pillar.
## Cache a short loop of one-pixel veined flames. Only sparks and the seal
## need world-space drawing while a wave is active.
const P = preload("res://src/core/boss_patterns.gd")
const Brush = preload("res://src/art/sprite_canvas.gd")
const Sparks = preload("res://src/art/spirit_effect.gd")
const H := int(P.PILLAR_HEIGHT)
const W := 72
const COUNT := 12
const HOT := Color("#fff6be")
const JADE := Color("#a9f6d9")
const DARK := Color("#260d21")
static var _frames: Dictionary[int,Texture2D] = {}
static var _sigil: Texture2D


static func frame(index: int) -> Texture2D:
	var n := posmod(index,COUNT)
	if not _frames.has(n):
		_frames[n] = ImageTexture.create_from_image(_plume(float(n)*TAU/COUNT))
	return _frames[n]


static func _plume(phase: float) -> Image:
	var b := Brush.new(Vector2i(W,H))
	# Three separate streams, displaced at different rates. A flickering
	# red fringe remains transparent beyond the marked 48-pixel footprint.
	for row: int in H:
		var y := H-1-row
		var z := row/float(H)
		var rise := z*13-phase
		var taper := pow(1.0-z,0.48)
		var width := (18.0 + 2.5*sin(1.7+z*18-phase)+2.2*sin(34*z-2*phase))*taper
		var axis := (sin(rise)*4.8+cos(7*z-phase)*4+sin(rise*2)*1.1)*smoothstep(.0,.54,z)
		var part := sin(18*z-2*phase)*width*.53
		var heat := sin(33*z-2*phase)*2.4+sin(51*z+phase)*1.2
		for u: int in range(-W/2,W/2):
			var x := float(u)-axis
			var rough := sin(.46*x+rise*3)*1.2+cos(x*.24-12*z+phase)*1.7
			var fringe := absf(x)+rough-width
			var core := absf(x+part*.35+heat*.55)
			var thread := absf(x-part*.94-heat-.9)
			var tone: Color
			if fringe > 0:
				if fringe>11: continue
				var warmth := 1.0-fringe/11
				tone = Color(.99,.22,.075,.27*warmth*warmth)
				if fringe < 1.8:
					tone = Color("#ef223fb0")
			elif core < width*(.08+.12*(1-z)) and z<.92:
				tone = Color("#fffde1")
			elif core < width*.29+heat*.38 or thread<1.1*taper:
				tone = Color("#ffed87")
			elif core < width*.44-rough or thread<width*.23:
				tone = Color("#ffb033")
			elif fringe < -4.0:
				tone = Color("#ff5b1ef9") if sin(rough+rise*.68)>.18 else Color("#fc331bf2")
			elif fringe < -1.0:
				tone = Color("#db1936e6")
			else:
				tone = Color("#ff3945cf")
			b.px(u+W/2,y,tone)
	# Detached tongues flare sideways and curl back above a dark pocket.
	for i: int in 10:
		var side := 1 if i%2==0 else -1
		var u := fposmod(i*.218+phase/TAU,1.0)
		var base := roundi(H*(1.0-u*.88))
		var height := roundi(14+19*sin(u*PI))
		for j: int in height:
			var v := j/float(height)
			var x := W/2+side*roundi((12+12*sin(v*PI*.83+u*2.25))*(1-.36*u)+cos(phase+v*5)*2.4)
			var span := ceili((1-v)*(3.1+2.8*sin(u*PI)))
			b.px(x-span,base-j,Color("#e72c40ba"),span*2)
			b.px(x-span/2,base-j,Color("#ff681ef2"),span)
			if span>=3: b.px(x-side,base-j,Color("#ffe069"),1)
	for i: int in 44:
		var u := fposmod(phase/TAU+i*.363,1.0)
		var x := W/2+roundi((18+12*sin(i*7+phase))*(1 if i%2 else -1))
		b.px(x,H-roundi(H*u),HOT if i%3 else Color("#ff5541"),1,2+i%3)
	return b.image


static func _flower() -> Texture2D:
	if _sigil: return _sigil
	var b := Brush.new(Vector2i(36,36),Vector2(18,18))
	for i: int in 5:
		var axis := Vector2.from_angle(i*TAU/5-PI/2)
		var n := axis.orthogonal()
		var p := axis*8
		for side: int in [-1,1]:
			b.oval(p+n*side*2,Vector2(5,5),DARK)
		for side: int in [-1,1]:
			b.oval(p+n*side*2,Vector2(4,4),Color("#ff664c"))
			b.oval(p+n*side,Vector2(4,4),Color("#c21738"))
		b.dot(axis*10+n*3,HOT,2)
		b.dot(axis*13,Color("#ffab4e"))
	for i: int in 5:
		var axis := Vector2.from_angle(i*TAU/5-PI/2)
		b.dot(axis*5,Color("#ffc433"),2,2)
	b.disc(0,0,3,3,DARK)
	b.disc(0,0,2,2,HOT)
	_sigil = ImageTexture.create_from_image(b.image)
	return _sigil


static func refuges(pillars: Array[Dictionary]) -> Array[Rect2]:
	var zones: Array[Rect2] = []
	if pillars.is_empty(): return zones
	for x: float in [60.0,660.0]:
		var clear := true
		for p: Dictionary in pillars:
			var distance := absf(float(p.x)-clampf(p.x,x,x+160.0))
			if distance <= P.PILLAR_WIDTH*.5+5:
				clear = false
				break
		if clear: zones.append(Rect2(x,P.FLOOR_Y-2,160,2))
	return zones


static func eruption_tint(active: float) -> Color:
	# From the first damaging tick to the last, show the *whole* 172 px
	# flame. Light pulses at ignition and cools without hiding the hitbox.
	var flash := 1.0-smoothstep(.0,.12,active)
	return Color(1,1+.16*flash,1+.32*flash,1.0-.42*smoothstep(.76,1.0,active))


static func paint(on: Node2D, pillars: Array[Dictionary], clock: float) -> void:
	for zone: Rect2 in refuges(pillars):
		# An open, inward-pointing pair brackets the guaranteed refuge.
		var mid := zone.get_center()
		on.draw_rect(zone.grow(1),Color("#0a1620b0"))
		on.draw_rect(zone,Color(JADE,.54+.15*sin(clock*6)))
		for sign_x: int in [-1,1]:
			var edge := mid + Vector2(sign_x*79,0)
			for n: int in 2:
				var p := edge+Vector2(-sign_x*(7+n*7),-25)
				var v := Vector2(4*sign_x,4)
				var arrow := PackedVector2Array([p+v,p,p+Vector2(v.x,-4)])
				on.draw_polyline(arrow,Color("#051724"),4.0)
				on.draw_polyline(arrow,JADE,1.7)
			on.draw_rect(Rect2(edge+Vector2(0,-6),Vector2(2,8)),HOT)
	for p: Dictionary in pillars:
		var time := float(p.age)-float(p.delay)
		if time<0 or time>=float(p.warn)+float(p.life): continue
		var feet := Vector2(p.x,P.FLOOR_Y)
		var warn := clampf(time/float(p.warn),0,1)
		var active := clampf((time-float(p.warn))/float(p.life),0,1)
		var tone := eruption_tint(active)
		var alpha := tone.a
		_seal(on,feet,warn,alpha,clock)
		if time < float(p.warn): continue
		var f := frame(floori(clock*24.0)+int(p.x/13.0))
		on.draw_texture(f,feet-Vector2(W/2,H),tone)
		for i: int in 14:
			var travel := fposmod(clock*(.9+.03*i)+i*.716,1)
			var sx := cos(i*4+travel*3)*27
			var tip := feet+Vector2(sx,-travel*H)
			if i%5==0:
				Sparks.petal(on,tip,clock*3+i,Color(1,.24,.33,alpha))
			else:
				Sparks.dot(on,tip,Color(HOT,alpha),1+i%2,2+i%3)


static func _seal(on: Node2D, at: Vector2, warn: float, alpha: float, clock: float) -> void:
	var gold := Color(HOT,alpha)
	var red := Color(1,.24,.17,alpha)
	var half := P.PILLAR_WIDTH*.5
	on.draw_rect(Rect2(at-Vector2(half,4),Vector2(half*2,5)),Color(.42,.025,.09,.91*alpha))
	on.draw_rect(Rect2(at-Vector2(half*warn,2),Vector2(half*2*warn,2)),gold)
	Sparks.rim(on,at-Vector2(0,4),half,6,red,clock*3,54,true)
	Sparks.rim(on,at-Vector2(0,4),half-4,4,gold,-clock*3,36)
	for s: int in [-1,1]:
		var edge := at+Vector2(half*s,0)
		var extent := 13+floori(warn*24)
		on.draw_line(edge,edge-Vector2(0,extent),red,1.5)
		on.draw_line(edge-Vector2(0,extent),edge-Vector2(3*s,extent-6),gold,1.5)
		for n: int in 3:
			var x := at.x + s*(5+n*6)
			var y := at.y-fposmod(clock*31+n*15,38)
			Sparks.dot(on,Vector2(x,y),gold,1,2)
	on.draw_texture(_flower(),at-Vector2(18,29+floorf(6*warn)),Color(1,1,1,alpha))
