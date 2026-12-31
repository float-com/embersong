extends Node2D
## Render the same pose rig, blade shader and Q frames as the game.
const Preview = preload("res://src/art/outfit_preview.gd")
const O = preload("res://src/core/outfit_catalog.gd")
const A = preload("res://src/art/outfit_accessories.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Ui = preload("res://src/ui/ui_type.gd")
const FX = preload("res://src/art/combat_effect.gd")
const Strike = preload("res://src/art/flame_strike_art.gd")
const SIZE := Vector2i(2048,1140)
const GOLD := Color("#f1c18a")


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	for i: int in 8:
		var origin := _cell(i)
		var id := O.ALL_IDS[i]
		var model := Preview.new()
		add_child(model)
		model.position = origin + Vector2(339,301)
		model.scale = Vector2.ONE * 4.0
		model.show_frame(id, &"idle",0.56,true)
		model.ghost.position = Vector2(-29,-19)
		model.ghost.scale = Vector2.ONE * 0.70
		var q := Sprite2D.new()
		add_child(q)
		q.texture = Pixel.ultimate_ghost_frame(4,id)
		q.material = Pixel.palette_material(O.get_outfit(id).palette)
		q.position = origin + Vector2(360,392)
		q.scale = Vector2.ONE * 1.52
		var blade := Sprite2D.new()
		add_child(blade)
		blade.texture = FX._texture(&"sweep",61,true,false,6,FX.STRIKE_FRAMES)
		blade.material = Strike.theme_material(id)
		blade.position = origin + Vector2(108,401)
		blade.scale = Vector2.ONE * 1.30


func _cell(i: int) -> Vector2:
	return Vector2(31+i%4*500,91+floori(i/4.0)*518)


func _label(s: String, x: float, y: float, px: int, color: Color, display: bool = false) -> void:
	var font := Ui.display_font() if display else Ui.font()
	var half := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*0.5
	draw_string(font,Vector2(x-half,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE),Color("#0b0c18"))
	_label("烬 火 长 歌    ·    往 生 衣 录",1024,56,39,GOLD,true)
	for s: int in [-1,1]:
		draw_line(Vector2(1024+270*s,43),Vector2(1024+984*s,43),Color("#855943"),1)
	for i: int in 8:
		var id := O.ALL_IDS[i]
		var o := O.get_outfit(id)
		var tone := A.colors(id)[2]
		var labels := A.details(id)
		draw_set_transform(_cell(i))
		var rect := Rect2(0,0,486,503)
		draw_rect(rect,Color("#141321").lerp(A.colors(id)[0],0.17))
		draw_rect(rect,Color(tone,0.4),false,1.3)
		_label("%02d    %s" % [i+1, o.display_name],243,43,32,tone.lerp(Color.WHITE,0.48),true)
		draw_texture_rect(Pixel.light_texture(),Rect2(125,18,410,310),false,Color(tone,0.20))
		draw_circle(Vector2(103,147),82,Color(tone,0.52),false,2,true)
		draw_texture_rect(Pixel.portrait(o.portrait_id),Rect2(12,56,182,182),false)
		_label(labels[0],116,287,17,Color("#f5dec3"))
		draw_line(Vector2(24,320),Vector2(462,320),Color(tone,0.30))
		draw_line(Vector2(243,343),Vector2(243,481),Color(tone,0.23))
		_label("刀光   " + labels[1],122,478,19,tone)
		_label("安神   " + labels[2],364,478,19,tone)
	draw_set_transform(Vector2.ZERO)
