extends Node2D
## The authored head, coat and hair stay on the indexed sprite. Forearms,
## thighs, calves, brass grips and scabbards are posed in world pixels.
const Chain = preload("res://src/world/climb_chain.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Armory = preload("res://src/art/armory_art.gd")
const W = preload("res://src/core/weapon_catalog.gd")
const Brush = preload("res://src/art/sprite_canvas.gd")
const STRIDE := 17.0
const VAULT := .14
const INK := Color("#180f20")
const GOLD := Color("#ffca68")
const SKIN := Color("#ffceb0")
static var _torsos: Dictionary = {}
var backs: Array[Sprite2D] = []
var sparks: Array[Vector4] = []
var spark_count := 0
var grips := 0
var slipping := false
var vault_left := 0.0
var vault_lane := false
var rock := 0.0
var reach := 0.0
var _t := 0.0
var _rattle := 0.0
var _slip_step := 0.0
var _facing := 1.0
var _arms: Array[Vector2] = []
var _toes: Array[Vector2] = []
var _shoulder: Vector2
var _waist: Vector2
var _dye: PackedColorArray
var _grip := 0.0


func _ready() -> void:
	for i: int in 2:
		var gear := Sprite2D.new()
		gear.z_index = -1
		add_child(gear)
		backs.append(gear)
	hide()


func start(slots: Array[StringName]) -> void:
	show()
	grips = 0
	spark_count = 0
	_rattle = 0.0
	_slip_step = 0.0
	_grip = 0.0
	sparks.clear()
	for i: int in 2:
		var id := slots[i]
		if id in [W.MAIN_ID,W.OFF_ID]:
			backs[i].texture = Pixel.generated_asset(StringName("travel_"+String(id)),_folded.bind(id))
		else:
			backs[i].texture = Armory.weapon(id)
		backs[i].scale = Vector2.ONE * (.44 if id in [W.WARDEN,W.MIRROR,W.LONGBOW] else .55)


func release() -> void:
	hide()
	slipping = false
	vault_left = 0.0


func vault(crypt: bool) -> void:
	vault_left = VAULT
	vault_lane = not crypt


func vault_step(delta: float) -> float:
	# Integrate the short arc exactly, even at 100 Hz or the partial last tick.
	var u := 1.0 - vault_left / VAULT
	vault_left = maxf(0.0,vault_left-delta)
	var v := 1.0 - vault_left / VAULT
	return 8.0 * (sin(PI*u)-sin(PI*v)) / delta


func travel(chain: Chain, step: float, phase: float, delta: float) -> float:
	var next := phase + absf(step)*PI/STRIDE
	slipping = step > 148.0*delta
	_t += delta
	_grip = maxf(0,_grip-delta)
	_rattle = maxf(0,_rattle-delta)
	if floori(next / PI) > floori(phase / PI):
		grips += 1
		chain.impulse(-31.0 if grips%2 else 31.0)
		_grip = .10
		if not slipping: SfxSynth.play(&"chain")
	if slipping and _rattle<=0:
		_rattle = .13
		SfxSynth.play(&"chain_slide")
	_slip_step += absf(step) if slipping else 0.0
	if _slip_step >= 6.0:
		_slip_step = fmod(_slip_step,6.0)
		for i: int in 3:
			var h := spark_count*2.4
			sparks.append(Vector4(0,-24.0+i*5.0,cos(h)*38.0,.08+.09*absf(sin(h))))
			spark_count += 1
	for i: int in range(sparks.size()-1,-1,-1):
		sparks[i].x += sparks[i].z*delta
		sparks[i].y -= 108.0*delta
		sparks[i].w -= delta
		if sparks[i].w <= 0: sparks.remove_at(i)
	return next


func pose(body: Sprite2D, chain: Chain, phase: float, frame: int, facing: float, palette: PackedColorArray) -> void:
	_facing = facing
	_dye = palette
	var feet := global_position.y
	var x := chain.global_position.x - global_position.x
	var lean := sin(phase)
	var rhythm := cos(phase)
	reach = rhythm
	rock = chain.swing_angle*.50
	body.rotation = rock + deg_to_rad(-9.0*facing if slipping else 5.5*lean)
	body.position.x = x + chain.local_bend(feet-23.0) - 4.8*facing + (0.45 if slipping else 1.5)*lean
	body.position.y += sin(_t*3.4)*.48 + (1.0 if slipping else sin(phase*2)*.78)
	body.scale.y *= .95 if slipping else 1.0 + .05 * sin(phase*2)
	if Pixel.player_clip(&"wall_slide") != null:
		body.texture = _torso(body.texture,frame)
	_shoulder = body.transform * Vector2(-7*facing,-7)
	_waist = body.transform * Vector2(-5*facing,7)
	for i: int in 2:
		var side := -1.0 if i==0 else 1.0
		var gear := backs[i]
		gear.position = body.position + Vector2((-9 - i * 3) * facing, 3 + i * 2)
		gear.flip_h = facing < 0
		gear.rotation = body.rotation + (-2.21 if i==0 else -1.91)*facing
		var grip_y := -27.0 + (side*3 if slipping else side*rhythm*7.1)
		var shoe_y := -8.0 + (-side*2 if slipping else -side*rhythm*5.7)
		var hand := Vector2(x+chain.local_bend(feet + grip_y), grip_y)
		var shoe := Vector2(x+chain.local_bend(feet + shoe_y), shoe_y)
		if i == 0:
			_arms.clear()
			_toes.clear()
		_arms.append(hand.round())
		_toes.append(shoe.round())
	queue_redraw()


static func _torso(original: CanvasTexture, frame: int) -> CanvasTexture:
	# A private runtime layer. Neither the source texture nor its normal map is mutated.
	if not _torsos.has(frame):
		var ink := original.diffuse_texture.get_image()
		if ink.get_size()!=Vector2i(128,96): return original
		ink.fill_rect(Rect2i(63,38,27,13), Color.TRANSPARENT)
		ink.fill_rect(Rect2i(59,52,24,36), Color.TRANSPARENT)
		ink.fill_rect(Rect2i(56,61,8,24), Color.TRANSPARENT)
		ink.fill_rect(Rect2i(51,73,19,7), Color.TRANSPARENT)
		var variant := CanvasTexture.new()
		variant.diffuse_texture = ImageTexture.create_from_image(ink)
		variant.normal_texture = original.normal_texture
		variant.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_torsos[frame] = variant
	return _torsos[frame]


static func _folded(id: StringName) -> Image:
	var b := Brush.new(Vector2i(104,30),Vector2(52,15))
	b.stroke([-43,0,35,0],INK,5)
	b.stroke([-44,0,35,0],Color("#9a4432"),3)
	b.px(-45,-1,GOLD,77)
	for j: int in range(-39,24,10):
		b.px(j,-2,Color("#d44426"),2,5)
	if id==W.MAIN_ID:
		b.shape([16,0,22,-8,22,-4,34,-8,32,-4,49,0,32,4,34,8,22,4,22,8],INK)
		b.shape([20,0,30,-6,29,-3,47,0,29,3,30,6],GOLD)
		b.shape([20,0,29,-3,41,0,29,3],Color("#f53220"))
		b.glint(Vector2(29,0),2,Color("#fff1ca"))
	else:
		b.shape([-25,-7,35,-2,42,0,35,3,-25,8],INK)
		b.shape([-24,-5,36,-1,36,2,-24,6],Color("#b92138"))
		b.stroke([-25,-4,36,0,-25,4],GOLD)
		b.px(-3,-4,GOLD,3,9)
	return b.image


func _draw() -> void:
	if _arms.size() != 2: return
	for i: int in 2:
		var foot := _toes[i]
		var hand := _arms[i]
		var far := i == 0
		var boot := foot - Vector2(3*_facing,0)
		var knee := _waist.lerp(boot,.53) + Vector2((1.5+2.6*absf(reach))*_facing, -1)
		var leg := Color("#cc877c") if far else SKIN
		_bone(_waist,knee,leg,3.2)
		_bone(knee,boot,leg,2.6)
		_bone(knee.lerp(boot,.47),boot,_dye[3],2.8)
		draw_line(boot-Vector2(_facing,0),foot,INK,3.0)
		draw_line(boot-Vector2(0,1),foot-Vector2(0,1),GOLD,1)
		var elbow := _shoulder.lerp(hand,.54) + Vector2(-1.3*_facing,-1.0 if far else 3.0)
		var sleeve := _dye[3].darkened(.25) if far else _dye[0]
		_bone(_shoulder,elbow,sleeve,4.5)
		_bone(elbow,hand,sleeve,3.6)
		draw_line(elbow,hand,_dye[2],1)
		draw_rect(Rect2(hand - Vector2(2,1),Vector2(4,3)),SKIN)
		draw_rect(Rect2(hand - Vector2(2,2),Vector2(4,1)),GOLD)
	if _grip>0:
		var pos := _arms[grips%2]
		draw_line(pos-Vector2(4,0),pos+Vector2(4,0),Color(GOLD,_grip*9),1.2)
		draw_line(pos-Vector2(0,4),pos+Vector2(0,4),Color.WHITE,1.0)
		draw_rect(Rect2(_toes[1-grips%2],Vector2(2,2)),GOLD)
	for mote: Vector4 in sparks:
		var v := Vector2(mote.x,mote.y)
		draw_line(v,v+Vector2(-mote.z*.028,3),Color("#ff9626",minf(1,mote.w*10)),1.5)
		draw_rect(Rect2(v,Vector2.ONE),GOLD)


func _bone(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	draw_line(a,b,INK,width+1.5)
	draw_line(a,b,color,width)
