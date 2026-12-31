extends Control
## The title uses the live idle clip and the same independent equipment
## planes as combat, at an integer number of screen pixels per source texel.

const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Art = preload("res://src/art/courtyard_art.gd")
const Props = preload("res://src/art/courtyard_props.gd")
const Decor = preload("res://src/art/dungeon_art.gd")
const Type = preload("res://src/ui/ui_type.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")

const CREAM := Color("#fff1ce")
const GOLD := Color("#f5be7e")
const JADE := Color("#a8e8df")
const DUSK := Color("#101021")
const MIST := Color("#b4bbc9")
const NAMES: Array[String] = ["继续闯关", "新开一局", "练功庭院", "切换存档槽"]
const UTILITY_NAMES: Array[String] = ["往生堂前厅", "存档管理", "系统设置"]
const TOTAL_ITEMS: int = 7

signal selected(index: int)
var slot: int = 1
var meta: Dictionary
var data: Dictionary
var slot_status: StringName = &"empty"
var choice: int = 1
var _clock: float = 0.0
var _stick: bool = false
var _pad: bool = false
var _grove := Art.new()
var _hero := Node2D.new()
var _body := Sprite2D.new()
var _layers: Array[Sprite2D] = []
var _ghost := Sprite2D.new()
var _palette: ShaderMaterial
var _aura := Sprite2D.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_pad = InputRouter.active_device == &"gamepad"
	add_child(_hero)
	_hero.add_child(_body)
	_hero.add_child(_ghost)
	_hero.add_child(_aura)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_aura.material = mat
	_aura.texture = Pixel.light_texture()
	reload_slot(slot)
	_process(0)


func reload_slot(value: int) -> void:
	_pad = InputRouter.active_device == &"gamepad"
	slot = value
	AchievementService.set_active_slot(slot)
	slot_status = SaveManager.slot_state(slot)
	meta = SaveManager.peek_meta(slot)
	data = SaveManager.peek_run(slot) if slot_status == &"playable" else {}
	choice = 0 if can_continue() else 1
	var outfit := Outfits.get_outfit(MetaUpgrades.formal_outfit_for_meta(meta))
	_palette = Pixel.palette_material(outfit.palette)
	_ghost.material = _palette
	_aura.self_modulate = Color(outfit.palette[6], 0.60)
	queue_redraw()


func can_continue() -> bool:
	if slot_status in [&"future", &"corrupted"]:
		return false
	return data.get("mode") == Run.MODE or (data.get("room_id") == "training_courtyard" and float(data.get("hp",0)) > 0)


func _origin() -> Vector2:
	var safe := Type.safe_rect(get_viewport())
	return (safe.get_center() - Vector2(640,360)).round()


func _process(delta: float) -> void:
	_clock += delta
	var clip := Pixel.player_clip(&"idle")
	var frame: int = clip.index_at(_clock) if clip != null else floori(_clock*5.0)
	var encoded: bool = Pixel.apply_player_frame(_body,&"idle",frame,-1)
	Pixel.apply_weapon_layers(_body,clip,frame,_layers)
	_body.material = _palette if encoded else null
	_hero.scale = Vector2.ONE * (5.0 / _body.scale.x if clip != null else 8.0)
	_hero.position = _origin() + Vector2(878,608)
	_aura.position = Pixel.weapon_position(&"idle",frame) * Vector2(-1,1)
	_aura.scale = Vector2.ONE * (0.164+sin(_clock*4)*0.022)
	_ghost.position = Vector2(26+sin(_clock*1.5)*1.6, -39+cos(_clock*2)*1.8)
	_ghost.flip_h = true
	_ghost.scale = Vector2.ONE * 0.65
	_ghost.texture = Pixel.ghost_frame(floori(_clock*7))
	queue_redraw()


func item_rect(index: int) -> Rect2:
	if index < 4:
		return Rect2(_origin()+Vector2(104,293+index*67),Vector2(402,58))
	var col: int = index - 4
	return Rect2(_origin() + Vector2(104.0 + float(col) * 138.0, 560.0), Vector2(128.0, 36.0))


func _point(at: Vector2, click: bool) -> void:
	for i: int in TOTAL_ITEMS:
		if item_rect(i).has_point(at) and (i > 0 or can_continue()):
			choice = i
			if click:
				if i == 3:
					var number: int = roundi((at.x - item_rect(3).position.x - 226) / 53.0)
					if number >= 0 and number < 3:
						reload_slot(number + 1)
						return
				selected.emit(i)
			return


func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	InputRouter.observe_device(event)
	_pad = InputRouter.active_device == &"gamepad"
	get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		_point((event as InputEventMouseMotion).position, false)
		return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_point(event.position,true)
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_point(event.position,true)
		return
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if motion.axis != JOY_AXIS_LEFT_Y:
			return
		if absf(motion.axis_value) < 0.24:
			_stick = false
		if _stick or absf(motion.axis_value) < 0.58:
			return
		_stick = true
	elif not event.is_pressed():
		return
	if event.is_action_pressed(&"move_up") or event.is_action_pressed(&"move_down"):
		var delta: int = 1 if event.is_action_pressed(&"move_down") else -1
		choice = posmod(choice + delta, TOTAL_ITEMS)
		if choice == 0 and not can_continue():
			choice = posmod(choice + delta, TOTAL_ITEMS)
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"attack"):
		selected.emit(choice)
	elif event.is_action_pressed(&"move_left") or event.is_action_pressed(&"move_right"):
		if choice >= 4:
			var step_u: int = 1 if event.is_action_pressed(&"move_right") else -1
			choice = 4 + posmod(choice - 4 + step_u, 3)
		else:
			reload_slot(1 + posmod(slot - 1 + (1 if event.is_action_pressed(&"move_right") else -1),3))


func _draw() -> void:
	var corner := _origin()
	var world := Rect2(Vector2.ZERO,size)
	draw_rect(world, DUSK)
	var sky := Art.panorama()
	if sky != null:
		var scale_factor: float = maxf(size.y / 302.0,size.x / 722.0)
		var span := sky.get_size() * scale_factor
		var left: float = clampf(corner.x+797-span.x*0.59,size.x-span.x,0.0)
		draw_texture_rect(sky,Rect2(Vector2(left,-12),Vector2(-span.x,span.y)),false,Color("#bfd5ee"))
	var y: float = corner.y+608
	var tint := Color("#aca6b9")
	for i: int in 3:
		var texture: Texture2D = _grove.canopy(i)
		var pos := Vector2(corner.x - [510,648,877][i] + roundf(sin(_clock*0.42)*i), y-953)
		draw_texture_rect(texture,Rect2(pos,texture.get_size()*3.0),false,tint)
	for i: int in range(-1, ceili(size.x/153.0)):
		draw_texture_rect(Props.railing(),Rect2(i*153,y-86,154,86),false,Color("#867689"))
	for i: int in range(-1, ceili(size.x/48.0)):
		draw_texture_rect(Props.bushes(), Rect2(i*48,y-40,136,41),false, Color("#808691") if i%2 else Color("#5c6279"))
		draw_texture_rect(Pixel.asset(&"stone_edge" if i%3 else &"stone_edge_moss"),Rect2(i*48,y,48,48),false,Color("#767289"))
		for j: int in range(0, ceili((size.y-y)/48.0)):
			draw_texture_rect(Pixel.asset(&"stone"),Rect2(i*48,y+48+j*48,48,48),false,Color("#38334b"))
	# Hanging oil lamps at opposite depths frame the idle figure.
	for i: int in 3:
		var zoom: int = 4 if i == 0 else 3
		var at := corner+Vector2([1176,1250,634][i]+roundf(sin(_clock+i*1.8)*4),[138,231,104][i])
		draw_line(Vector2(at.x,0),at,GOLD,2)
		_glow(at, Color("#ff5226",0.62),zoom*57)
		draw_texture_rect(Pixel.asset(&"lantern"),Rect2(at-Vector2.ONE*8*zoom,Vector2.ONE*16*zoom),false)
		draw_texture_rect(Props.tassel(),Rect2(at+Vector2(-2*zoom,7*zoom),Vector2(5,15)*zoom),false)
	_glow(_hero.position-Vector2(0,2),Color("#0b081d",0.95),255,38)
	_gradient(world,Color("#080916ec"),Color("#06091a00"),0.24,0.64)
	_gradient(world,Color("#070a1800"),Color("#080716e3"),0.70,1.0,true)
	for i: int in 85:
		var u: float = i * 19.736 + _clock * (1.2+i%3*0.56)
		var at := Vector2(fposmod(i*619+_clock*(12+i%13)+sin(u)*8,size.x),fposmod(i*201+_clock*(16+i%16),size.y))
		var tint_petal := Color("#ff7769", 0.33 + (i%4)*0.15)
		draw_rect(Rect2(at.round(),Vector2(3+i%3,2)),tint_petal)
		draw_rect(Rect2(at.round()+Vector2(2,signf(sin(u))*2),Vector2(3,2)),tint_petal)
	_logo(corner)
	_options(corner)
	_footer(corner)


func _logo(base: Vector2) -> void:
	var face: Font = Type.display_font()
	var name_at := base + Vector2(94,185)
	for i: int in 4:
		var at: Vector2 = name_at + Vector2(i*107,[-3,5,-4,3][i])
		var ch: String = "烬火长歌"[i]
		draw_string_outline(face,at+Vector2(0,6),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,109,9,Color("#200f1ed4"))
		draw_string(face,at+Vector2(0,3),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,109,Color("#a24233"))
		draw_string(face,at,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,109,CREAM)
	var seal := base + Vector2(532,92)
	draw_rect(Rect2(seal,Vector2(28,62)), Color("#bf353b"))
	draw_rect(Rect2(seal+Vector2(2,2),Vector2(24,58)),Color("#ef9068"),false,1)
	_text("往",seal+Vector2(3,26),22,CREAM,face)
	_text("生",seal+Vector2(3,51),22,CREAM,face)
	_text("E  M  B  E  R  S  O  N  G",base+Vector2(191,232),19,GOLD,Type.numeric_font())
	for i: int in [0,1]:
		var x: float = base.x + (109 if i == 0 else 444)
		draw_line(Vector2(x,base.y+225),Vector2(x+62,base.y+225),Color(GOLD,0.78),1.0)
		_diamond(Vector2(x+62*i,base.y+225),4,GOLD)


func _options(base: Vector2) -> void:
	for i: int in 4:
		var box := item_rect(i)
		var active: bool = i == choice
		var available: bool = i != 0 or can_continue()
		var hue: Color = GOLD if active else (CREAM if available else Color("#8d90a4"))
		if i == 0 and available and not active:
			hue = JADE
		var edge: Vector2 = box.position + Vector2(0,29)
		if active:
			_gradient(box,Color("#a12c31e6"),Color("#93203600"),0.0,1.0)
			for offset: int in [1,56]:
				var origin := box.position+Vector2(0,offset)
				draw_line(origin,origin+Vector2(276,0),Color(GOLD,0.65))
			_diamond(edge,11,GOLD)
			_diamond(edge,7,Color("#a12831"))
			_diamond(edge,3,CREAM)
			draw_texture_rect(Pixel.asset(&"fx_butterfly"),Rect2(edge+Vector2(-47,-9+sin(_clock*3)*3),Vector2(28,21)),false,Color("#ffa372"))
		else:
			_diamond(edge,4,Color(hue,0.75))
		_text(NAMES[i],edge+Vector2(29,10),28,hue,Type.display_font())
		var hint: String = ["暂无断点","无妄坡","自由试招",""][i]
		if i == 0:
			if slot_status == &"future":
				hint = "新版存档（只读）"
			elif slot_status == &"corrupted":
				hint = "存档损坏（已保护）"
			elif available:
				if data.get("mode") == Run.MODE:
					var ex: Variant = data.get("extras")
					if ex is Dictionary and String((ex as Dictionary).get("pending_settlement", "")) == "victory":
						hint = "待结算 · 无妄煞影已斩"
					elif ex is Dictionary and String((ex as Dictionary).get("pending_settlement", "")) == "defeat":
						hint = "待结算 · 血月终战"
					elif ex is Dictionary and String((ex as Dictionary).get("stage", "dungeon")) == "boss_arena":
						hint = "血月竞技场 · 无妄煞影"
					else:
						hint = "无妄坡 · " + Gen.NAMES[String(data.room_map[data.room_id].kind)]
				else:
					hint = "练功庭院"
		if i == 3:
			for j: int in 3:
				var x := edge+Vector2(226+j*53, 0)
				if j+1 == slot:
					_diamond(x,19,Color("#7f392e"))
					_diamond(x,16,Color("#422032"))
				_text(str(j+1),x+Vector2(-5,7),20,GOLD if slot == j+1 else MIST,Type.numeric_font())
		else:
			_text(hint,edge+Vector2(206,6),17,JADE if i == 0 and available else Color(hue,0.83))
	# Utility strip: Hub / Save Slots / Settings (indices 4, 5, 6)
	for ui_idx: int in 3:
		var idx: int = 4 + ui_idx
		var ub: Rect2 = item_rect(idx)
		var sel: bool = idx == choice
		draw_rect(ub, Color("#3e202c", 0.92) if sel else Color("#151a2cd4"))
		draw_rect(ub, GOLD if sel else Color("#7d6456", 0.65), false, 1.5 if sel else 1.0)
		var lbl: String = UTILITY_NAMES[ui_idx]
		var lw: float = Type.font().get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_text(lbl, Vector2(ub.get_center().x - lw * 0.5, ub.get_center().y + 5.0), 15, GOLD if sel else CREAM)
	var stats: Dictionary = meta.lifetime_stats
	var footer := base + Vector2(116, 628)
	draw_texture_rect(Decor.prop(&"crystal"),Rect2(footer-Vector2(4,22),Vector2(27,27)),false)
	var ach_n: int = Achievements.unlocked_count(meta)
	var out_n: int = (meta.get("unlocked_outfits", []) as Array).size()
	var heat_n: int = int(meta.get("highest_heat", 0))
	_text("%d 魂晶  ·  通关 %d  ·  最高 %d 劫  ·  装束 %d/8  ·  成就 %d/18  ·  碑文 %d/3" % [
		int(meta.soul_crystals), int(stats.clears), heat_n, out_n, ach_n, meta.discovered_lore.size()
	], footer + Vector2(32, 0), 14, MIST)


func _footer(base: Vector2) -> void:
	var hint: String = "↑ ↓  选择       Enter  确认       ← →  切换槽位"
	if _pad:
		hint = "方向键选择     %s 确认     左右切换槽位" % InputRouter.confirm_button()
	elif OS.has_feature("mobile"):
		hint = "轻触菜单进入"
	_text(hint, base+Vector2(110,679),15,MIST)
	_text("无 妄 坡     ·     夜 行",base+Vector2(1041,676),17,GOLD,Type.display_font())


func _text(value: String, at: Vector2, font_size: int, tint: Color, font: Font = null) -> void:
	var face: Font = Type.font() if font == null else font
	draw_string_outline(face,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,4,Color("#120f20cf"))
	draw_string(face,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,tint)


func _gradient(rect: Rect2, a: Color, b: Color, start: float, end: float, down: bool = false) -> void:
	var axis: Vector2 = Vector2(0,rect.size.y) if down else Vector2(rect.size.x,0)
	var cross: Vector2 = rect.size-axis
	var p: Vector2 = rect.position
	if start > 0:
		draw_rect(Rect2(p,cross+axis*start),a)
	if end < 1:
		draw_rect(Rect2(p+axis*end,cross+axis*(1-end)),b)
	var p1: Vector2 = p+axis*start
	var p2: Vector2 = p+axis*end
	draw_polygon(PackedVector2Array([p1,p2,p2+cross,p1+cross]),PackedColorArray([a,b,b,a]))


func _diamond(at: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r,at+Vector2.DOWN*r,at+Vector2.LEFT*r]),color)


func _glow(at: Vector2, color: Color, w: float, h: float = 0.0) -> void:
	var extent := Vector2(w, w if h == 0.0 else h)
	draw_texture_rect(Pixel.light_texture(),Rect2(at-extent*0.5,extent),false,color)
