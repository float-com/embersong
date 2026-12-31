extends Control
## The title shares the save selection contract with the expedition menu.
## Its painted planes are independent of the combat sprite and its palette.

const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Art = preload("res://src/art/courtyard_art.gd")
const Type = preload("res://src/ui/ui_type.gd")
const Feedback = preload("res://src/ui/ui_feedback.gd")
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
const KEY_PATH := "res://assets/scenery/ember_key_art.png"
const LOGO_PATH := "res://assets/scenery/embersong_logo.png"
static var _paintings: Dictionary[String, Texture2D] = {}
var outfit_id: StringName
var accent: Color
var _key := TextureRect.new()
var _light := ShaderMaterial.new()
var _drift := Vector2.ZERO
var _pressed := -1
var _pressed_at := -1.0


static func painting(path: String) -> Texture2D:
	if not _paintings.has(path):
		var source := Pixel.load_image(path)
		if source == null:
			return null
		source.generate_mipmaps()
		_paintings[path] = ImageTexture.create_from_image(source)
	return _paintings[path]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_key.name = "KeyArt"
	_key.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_key.mouse_filter = MOUSE_FILTER_IGNORE
	_key.texture = painting(KEY_PATH)
	_light.shader = preload("res://src/art/cover_light.gdshader")
	_key.material = _light
	add_child(_key)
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
	outfit_id = outfit.id
	accent = outfit.palette[6]
	if outfit_id == Outfits.TRIAL_ID:
		accent = Color("#9ad9ff")
	elif outfit_id == Outfits.REINDEER_ID:
		accent = Color("#fcce68")
	_light.set_shader_parameter(&"accent", accent)
	_light.set_shader_parameter(&"strength", 0.0 if outfit_id == Outfits.DEFAULT_ID else 0.87)
	queue_redraw()


func can_continue() -> bool:
	if slot_status in [&"future", &"corrupted"]:
		return false
	return data.get("mode") == Run.MODE or (data.get("room_id") == "training_courtyard" and float(data.get("hp",0)) > 0)


func _origin() -> Vector2:
	var safe := Type.safe_rect(get_viewport())
	return (safe.position + (safe.size - Vector2(1280,720)) * Vector2(0.30,0.49)).round()


func logo_rect() -> Rect2:
	return Rect2(_origin() + Vector2(61,33), Vector2(455,153))


func art_rect() -> Rect2:
	var safe := Type.safe_rect(get_viewport())
	var room: float = safe.end.x - logo_rect().end.x - 64
	var side: float = minf(room, safe.size.y * 0.97)
	return Rect2(safe.end.x - side - 22 - (room - side) * 0.19,
		safe.position.y + (safe.size.y - side) * 0.70, side, side)


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	var target := (get_local_mouse_position() / size.max(Vector2.ONE) - Vector2.ONE * 0.5).clamp(Vector2.ONE * -0.5, Vector2.ONE * 0.5)
	_drift = _drift.lerp(target, 1.0 - exp(-delta * 3.0))
	var art := art_rect()
	_key.position = art.position + _drift * 8 + Vector2(0, sin(_clock * 1.25) * 2.4)
	_key.size = art.size
	_light.set_shader_parameter(&"pulse", sin(_clock * 1.65))
	queue_redraw()


func item_rect(index: int) -> Rect2:
	var base := _origin()+Vector2(79,0)
	if index == primary_index():
		return Rect2(base+Vector2(0,218),Vector2(442,80))
	if index < 2:
		return Rect2(base+Vector2(0,309),Vector2(442,49))
	if index == 2:
		return Rect2(base+Vector2(0,365),Vector2(442,49))
	if index == 3:
		return Rect2(base+Vector2(0,421),Vector2(442,60))
	return Rect2(base+Vector2((index-4)*150,490),Vector2(142,50))


func primary_index() -> int:
	return 0 if can_continue() else 1


func _badge_rect(i: int) -> Rect2:
	return Rect2(item_rect(3).position+Vector2(188+i*68,6),Vector2(60,48))


func _activate(i: int) -> void:
	_pressed = i
	_pressed_at = _clock
	Feedback.play(self,item_rect(i),&"ui_slot" if i == 3 else &"ui_confirm")
	selected.emit(i)


func _switch_slot(number: int) -> void:
	Feedback.play(self,_badge_rect(number-1),&"ui_slot")
	reload_slot(number)


func _point(at: Vector2, click: bool) -> void:
	for i: int in TOTAL_ITEMS:
		if item_rect(i).has_point(at) and (i > 0 or can_continue()):
			if not click and choice != i:
				Feedback.play(self,item_rect(i),&"ui_hover")
			choice = i
			if click:
				if i == 3:
					for j: int in 3:
						if _badge_rect(j).grow(4).has_point(at):
							_switch_slot(j+1)
							return
				_activate(i)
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
		Feedback.play(self,item_rect(choice),&"ui_hover")
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"attack"):
		_activate(choice)
	elif event.is_action_pressed(&"move_left") or event.is_action_pressed(&"move_right"):
		if choice >= 4:
			var step_u: int = 1 if event.is_action_pressed(&"move_right") else -1
			choice = 4 + posmod(choice - 4 + step_u, 3)
			Feedback.play(self,item_rect(choice),&"ui_hover")
		else:
			_switch_slot(1 + posmod(slot - 1 + (1 if event.is_action_pressed(&"move_right") else -1),3))


func _draw() -> void:
	var world := Rect2(Vector2.ZERO, size)
	var base := _origin()
	var art := art_rect()
	draw_rect(world, DUSK)
	var sky := painting(Art.PANORAMA_PATH)
	if sky != null:
		var span := sky.get_size() * maxf(size.y / sky.get_height(), size.x / sky.get_width()) * 1.04
		var left := clampf(art.position.x + art.size.x * 0.16 - span.x * 0.42, size.x - span.x + 9, -9)
		draw_texture_rect(sky, Rect2(Vector2(left, -9) - _drift * 9,span), false,Color("#bfc6e0"))
	var moon := art.position + art.size * Vector2(0.17,0.15)
	_glow(moon, Color(accent,0.48), 720)
	for i: int in 5:
		var ray := moon + Vector2(i * 39 + sin(_clock * 0.4 + i) * 12,-153)
		draw_polygon(PackedVector2Array([ray,ray+Vector2(19,0),ray+Vector2(-129,790),ray+Vector2(-341,790)]),
			PackedColorArray([Color(CREAM,0.022),Color(CREAM,0.0),Color(CREAM,0.0),Color(CREAM,0.0)]))
	_gradient(world,Color("#090912f5"),Color("#0b081500"),(base.x+194)/size.x,(base.x+642)/size.x)
	_gradient(world,Color("#080e1c00"),Color("#080c16fa"),0.54,1.0,true)
	_gradient(world,Color("#0a0b17aa"),Color("#0b0c1900"),0,0.25,true)
	for i: int in 5:
		var at := Vector2(size.x * 0.44 + sin(_clock * 0.17 + i * 1.63) * 260, size.y - 74 - i * 32)
		_glow(at, Color("#6b81a226"), 970, 128)
	_branches()
	_lantern(Vector2(size.x-54,94), 0.94)
	_lantern(Vector2(size.x-130,52), 0.60)
	_lantern(Vector2(32,203), 0.60)
	_embers(art)
	_logo(base)
	_options()
	_footer(base)


func _lantern(at: Vector2, zoom: float) -> void:
	var swing := sin(_clock*1.48+at.x)
	var pos := at + Vector2(swing * 4,0) + _drift * 14
	draw_line(Vector2(at.x,0),pos,Color("#a36149"),1.5,true)
	_glow(pos, Color("#ff542380"),210*zoom)
	draw_set_transform(pos, swing*0.07, Vector2.ONE*zoom)
	draw_line(Vector2(0,31),Vector2(0,48),GOLD,2)
	for i: int in 7:
		draw_line(Vector2(i-3,48),Vector2((i-3)*1.45+swing*5,82-abs(i-3)*3), Color("#c13a27"),1.8,true)
	draw_circle(Vector2(0,47),4,GOLD)
	draw_set_transform(pos,swing*0.07,Vector2(0.76,1)*zoom)
	draw_circle(Vector2.ZERO,33,Color("#58111e"),true,-1,true)
	draw_circle(Vector2.ZERO,30,Color("#c13321"),true,-1,true)
	_glow(Vector2.ZERO,Color("#ffba45",0.8 + swing*0.13), 100)
	for i: int in range(-2,3):
		var arc := PackedVector2Array()
		for j: int in 13:
			arc.append(Vector2(i*11*cos((j-6)*0.17),j*4.6-27.6))
		draw_polyline(arc,Color("#79271b99"),1.4,true)
	for sign_y: int in [-1,1]:
		draw_rect(Rect2(-17,sign_y*30-4,34,8),Color("#391726"))
		draw_line(Vector2(-18,sign_y*27),Vector2(18,sign_y*27),GOLD,1.5)
	draw_set_transform(Vector2.ZERO)


func _branches() -> void:
	var wind: float = sin(_clock*0.86)
	for side: int in [-1,1]:
		var col := Color("#100e19")
		var root := Vector2(0 if side == 1 else size.x, -4) + _drift * 23
		for i: int in 4:
			var twig := root + Vector2(side*i*43, i*10)
			draw_line(root,twig,col,14-i*2,true)
			for j: int in 6:
				var end := twig + Vector2(side*(18.0+7*cos(i*1.7+j)),(6+sin(i*5+j*2)*13+wind)*(-1 if i%2 else 1))
				draw_line(twig,end,col,5.6-j*0.7,true)
				twig = end
				if side == 1:
					if j > 0 and (i+j)%2 == 0:
						_plum(end,3+(i*j)%4)
				else:
					var tip := end+Vector2(-32+cos(j)*22,26+i*7+wind*4)
					var normal := (tip - end).normalized().orthogonal() * 4.0
					var mid := end.lerp(tip, 0.42)
					draw_colored_polygon(PackedVector2Array([end, mid + normal, tip, mid - normal]),col)


func _plum(at: Vector2, radius: float) -> void:
	for k: int in 5:
		var pos := at + Vector2.from_angle(k*TAU/5.0 + at.x) * radius
		draw_circle(pos, radius*0.79,Color("#ac2933") if k%2 else Color("#da493c"),true,-1,true)
	draw_circle(at,radius*0.45,GOLD,true,-1,true)


func _embers(art: Rect2) -> void:
	var winter := outfit_id in [Outfits.TRIAL_ID,Outfits.REINDEER_ID]
	for i: int in 102:
		var beat: float = _clock*(0.72+i%5*0.13)+i*2.67
		var x := fposmod(i*313 + 45*sin(beat*0.4) + _clock*(i%9+4),size.x)
		var y := fposmod(i*491 + _clock*(15+i%23)*(1 if winter else -1),size.y)
		var at := Vector2(x,y) + _drift * (10+i%4*14)
		if at.x < art.position.x-90 and (i%17 == 0 or i%10 == 0):
			continue
		var spark := accent.lerp(CREAM,(i%5)*0.19)
		spark.a = (0.6+cos(beat)*0.3)*(0.3 if x < art.position.x-95 else 1.0)
		if i%10 == 0:
			_glow(at, Color(accent,spark.a*0.52), 48)
		if i%17 == 0 and not winter:
			_butterfly(at,accent,0.36+i%4*0.13)
		elif outfit_id == Outfits.SHRINE_ID and i%3 == 1:
			_plum(at,2.3)
		elif winter and i%6 == 0:
			for j: int in 3:
				var stem := Vector2.from_angle(j*PI/3.0+beat*0.2)*5
				draw_line(at-stem, at+stem, spark, 1.4,true)
		else:
			draw_line(at,at+Vector2(sin(beat)*2,2+i%4),spark,1+i%3,true)


func _butterfly(at: Vector2, color: Color, zoom: float) -> void:
	var opening := 0.67+0.31*sin(_clock*7.1+at.x)
	draw_set_transform(at,-0.24,Vector2(opening,1)*zoom)
	for side: int in [-1,1]:
		var tip := Vector2(19*side,-13)
		var mid := Vector2(15*side,2)
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(7*side,-11),tip,mid,Vector2(5*side,5)]),color)
		draw_circle(Vector2(7*side,6),5,color,true,-1,true)
		draw_line(Vector2.ZERO,tip,GOLD,1.35,true)
		draw_line(Vector2.ZERO,Vector2(6*side,-16),GOLD,0.9,true)
	draw_set_transform(Vector2.ZERO)


func _logo(base: Vector2) -> void:
	var box := logo_rect()
	_glow(box.get_center(), Color("#120711dc"), 595, 231)
	_glow(box.get_center()+Vector2(163*sin(_clock*0.62),5), Color("#b85d223d"), 329, 144)
	var logo := painting(LOGO_PATH)
	if logo != null:
		draw_texture_rect(logo,box,false)
	else:
		_text("烬火长歌",box.position+Vector2(15,110),101,CREAM,Type.display_font())
	var seal := base + Vector2(514,78)
	draw_rect(Rect2(seal,Vector2(26,51)), Color("#a32224"))
	draw_rect(Rect2(seal+Vector2(2,2),Vector2(22,47)),Color("#ff9877"),false,1)
	_text("往",seal+Vector2(3,21),19,CREAM,Type.display_font())
	_text("生",seal+Vector2(3,42),19,CREAM,Type.display_font())
	var title := "E  M  B  E  R  S  O  N  G"
	var width := Type.numeric_font().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	_text(title,base+Vector2(299-width/2,197),17,GOLD,Type.numeric_font())
	for side: int in [-1,1]:
		var start := base+Vector2(299+side*(width/2+18),191)
		draw_line(start,start+Vector2(side*70,0),Color(GOLD,0.62))
		_diamond(start,3.6,GOLD)


func _checkpoint() -> String:
	if slot_status == &"future":
		return "新版存档 · 只读"
	if slot_status == &"corrupted":
		return "存档损坏 · 已保护"
	if not can_continue():
		return "暂无断点"
	if data.get("mode") != Run.MODE:
		return "练功庭院"
	var info: Dictionary = data.get("extras",{})
	if info.get("pending_settlement","") == "victory":
		return "待结算 · 无妄煞影已斩"
	if info.get("pending_settlement","") == "defeat":
		return "待结算 · 血月终战"
	if info.get("stage","") == "boss_arena":
		return "血月终战 · 无妄煞影"
	return "无妄坡 · " + Gen.NAMES[String(data.room_map[data.room_id].kind)]


func _bevel(r: Rect2, cut: float, top: Color, bottom: Color, line: Color, thickness := 1.0) -> void:
	var a := r.position
	var b := r.end
	var pts := PackedVector2Array([a+Vector2(cut,0),Vector2(b.x-cut,a.y),Vector2(b.x,a.y+cut),
		b-Vector2(0,cut),b-Vector2(cut,0),Vector2(a.x+cut,b.y),Vector2(a.x,b.y-cut),a+Vector2(0,cut)])
	draw_polygon(pts,PackedColorArray([top,top,top,bottom,bottom,bottom,bottom,top]))
	pts.append(pts[0])
	draw_polyline(pts,line,thickness,true)


func _start_button(r: Rect2, active: bool) -> void:
	var pulse := 0.5+0.5*sin(_clock*2.05)
	var center := r.get_center()
	var gold := Color("#f9c678").lerp(CREAM,0.28*pulse)
	_glow(center,Color("#ff4624",0.38+0.16*pulse),610,160)
	_bevel(Rect2(r.position+Vector2(0,5),r.size),13,Color("#8c431f"),Color("#35101a"),Color("#8d5530"),1.6)
	_bevel(r,13,Color("#cb4025"),Color("#6c0e1a"),gold,2.4)
	_bevel(r.grow(-5),10,Color("#fc944d42"),Color("#a1161911"),Color("#ffc46c",0.74),1.1)
	var shine := r.position+Vector2(20,5)
	draw_line(shine,shine+Vector2(r.size.x-40,0),Color("#fff0a48b"),1.6,true)
	_glow(shine+Vector2((r.size.x-40)*(0.5+0.46*sin(_clock*1.05)),0),Color("#fff3b2bd"),95,14)
	_glow(center+Vector2(-123,-15),Color("#ff9e3d56"),224,84)
	var crest := Vector2(r.position.x+46,center.y)
	_diamond(crest,24,Color("#ffce82"))
	_diamond(crest,22,Color("#7f1d1e"))
	_butterfly(crest,Color("#ffe5a1"),0.82)
	_text("继续闯关" if can_continue() else "开始游戏",r.position+Vector2(87,38),33,CREAM,Type.display_font())
	_text(_checkpoint() if can_continue() else "前往往生堂整备并出发",r.position+Vector2(89,62),16,Color("#ffe3b6"))
	var arrow := Vector2(r.end.x-47,center.y)
	draw_circle(arrow,23,Color("#570f18a0"),true,-1,true)
	draw_arc(arrow,23,0,TAU,48,Color(gold,0.86),1.5,true)
	arrow.x += 2.0+pulse*2.0
	draw_colored_polygon(PackedVector2Array([arrow+Vector2(-8,-12),arrow+Vector2(10,0),arrow+Vector2(-8,12)]),gold)
	if active:
		_diamond(Vector2(r.position.x-12,center.y),4+pulse,GOLD)


func _options() -> void:
	for i: int in TOTAL_ITEMS:
		var r := item_rect(i)
		var selected_now := choice == i
		var disabled := i == 0 and not can_continue()
		if i == _pressed:
			r = r.grow(-2.8*maxf(0,1-(_clock-_pressed_at)/0.12))
		if i == primary_index():
			_start_button(r,selected_now)
			continue
		var rim := Color("#93774e") if not selected_now else GOLD
		var upper := Color("#223941db") if not selected_now else Color("#355055fa")
		var low := Color("#0e1621ec")
		if disabled:
			rim = Color("#41404b")
			upper = Color("#10101c77")
			low = Color("#15182088")
		_bevel(r,7,upper,low,rim,1.75 if selected_now else 1.0)
		var mid := r.get_center()
		var color := Color("#8a8890") if disabled else (GOLD if selected_now else CREAM)
		if selected_now:
			_diamond(Vector2(r.position.x-11,mid.y),5,GOLD)
		if i >= 4:
			var label := UTILITY_NAMES[i-4]
			var w := Type.font().get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
			_text(label,mid+Vector2(-w*0.5,6),18,color)
			continue
		var edge := Vector2(r.position.x,mid.y)
		_diamond(edge + Vector2(23,0),4.0,rim)
		_text(NAMES[i],edge+Vector2(42,8),21 if disabled else 23,color,Type.display_font())
		if i == 3:
			for j: int in 3:
				var badge := _badge_rect(j)
				var current := j+1 == slot
				var bg := Color("#854127") if current else Color("#12202c")
				_bevel(badge,7,bg,Color("#341b24") if current else low,GOLD if current else rim,1.6)
				if current:
					_diamond(badge.get_center()+Vector2(0,16),3,GOLD)
				_text(str(j+1),badge.get_center()+Vector2(-6,6),23,CREAM if current else MIST,Type.numeric_font())
		else:
			var hint: String = [_checkpoint(),"前往往生堂","自由试招"][i]
			_text(hint,edge+Vector2(218,6),16,color if disabled else JADE)
			if not disabled:
				var tip := edge+Vector2(406,0)
				draw_polyline(PackedVector2Array([tip-Vector2(7,7),tip,tip-Vector2(7,-7)]),GOLD,2,true)


func _footer(base: Vector2) -> void:
	var stats: Dictionary = meta.lifetime_stats
	var counters: Array[String] = [str(int(meta.soul_crystals)), str(int(stats.clears)), str(int(meta.get("highest_heat", 0))),
		"%d / 8" % meta.unlocked_outfits.size(), "%d / 18" % Achievements.unlocked_count(meta), "%d / 3" % meta.discovered_lore.size()]
	var inset := base+Vector2(88,563)
	var outfit := Outfits.get_outfit(outfit_id)
	_gradient(Rect2(inset+Vector2(0,5),Vector2(420,80)),Color("#141928be"),Color("#10122000"),0.2,1.0)
	draw_line(inset+Vector2(3,0),inset+Vector2(416,0),Color(GOLD,0.45))
	_diamond(inset,4,GOLD)
	_diamond(inset+Vector2(419,0),4,GOLD)
	var label := "  存档 %02d   ·   %s  " % [slot,outfit.display_name]
	var w := Type.font().get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	var p := inset + Vector2(210-w/2,5)
	draw_rect(Rect2(p-Vector2(0,14),Vector2(w,21)),Color("#0d101d"))
	_text(label,p,16,accent.lerp(CREAM,0.64))
	for i: int in 6:
		var stat_at := inset + Vector2(10+i%3*145,40+floori(i/3.0)*29)
		_text(["魂晶","通关","劫数","装束","成就","碑文"][i],stat_at,15,MIST)
		_text(counters[i],stat_at+Vector2(47,0),17,CREAM,Type.numeric_font())
	var hint: String = "↑ ↓  选择       Enter  确认       ← →  切换槽位"
	if _pad:
		hint = "方向键选择     %s 确认     左右切换槽位" % InputRouter.confirm_button()
	elif InputRouter.touch_prompts():
		hint = "轻触「继续闯关」回到断点" if can_continue() else "轻触「开始游戏」进入往生堂，向右走到石门出发"
	_text(hint, base+Vector2(87,678),16,CREAM if InputRouter.touch_prompts() else MIST)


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
