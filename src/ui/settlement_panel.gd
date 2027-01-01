extends "res://src/ui/settlement_ornament.gd"
## The owning FieldMenu continues to arbitrate input and own the result signal.
const Gen = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const Meta = preload("res://src/core/meta_upgrades.gd")
const Decor = preload("res://src/art/dungeon_art.gd")
const Bestiary = preload("res://src/art/night_bestiary.gd")
const Tribe = preload("res://src/art/tribe_slime_art.gd")
const Golem = preload("res://src/art/golem_art.gd")
const BREAKDOWN := ["基础","精英","宝库","煞影","劫数加成","遗财折算"]
const KEYS := ["base","elite","vaults","boss","heat_bonus","retained"]
const PRESS_TIME := .085
signal confirmed(index: int)
var run: Run
var info: Dictionary
var bill: Dictionary
var outfit: Outfits.Outfit
var portrait: Texture2D
var lore := ""
var saying := ""
var badges: Array[String] = []
var dual := true
var pressed := -1
var _hold := 0.0
var _safe := Rect2()
var _layout: Layout
var _labels: Array[Dictionary] = []
var _record := false
var _digits := SystemFont.new()


func _init() -> void:
	_digits.font_names = PackedStringArray(["Consolas","Droid Sans Mono","Noto Sans Mono","monospace"])
	_digits.font_weight = 700
	_digits.fallbacks = [Type.numeric_font()]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	close()


func open(data: Run, won: bool, note: String, text: String, result: Dictionary, two: bool) -> void:
	run = data
	dual = two
	info = result
	bill = result.get("bill",{"total":run.state.crystals,"base":run.state.crystals})
	outfit = Outfits.get_outfit(run.state.outfit_id)
	portrait = painting(Pixel.SPRITE_DIRECTORY+String(outfit.portrait_id)+".png")
	if not portrait: portrait = Pixel.portrait(outfit.portrait_id)
	saying = note
	lore = text
	badges.clear()
	var heat := int(info.get("unlocked_heat",-1))
	if heat>0:
		badges.append("新劫  ·  "+Meta.HEAT_NAMES[clampi(heat,0,Meta.MAX_HEAT)])
	for id: Variant in info.get("new_outfits",[]):
		badges.append("新装束  ·  "+Outfits.get_outfit(StringName(id)).display_name)
	for id: Variant in info.get("new_achievements",[]):
		var medal := Achievements.get_entry(StringName(id))
		if medal: badges.append("新成就  ·  "+medal.title)
	if not text.is_empty() and text != "未拾碑文": badges.append("碑文  ·  "+text)
	if badges.is_empty(): badges.append("夜行手札  ·  "+("此行未拾碑文" if text=="未拾碑文" else "本局战绩已记入名册"))
	pressed = -1
	_hold = 0.0
	clock = 0.0
	_layout = null
	set_theme_colors(won)
	show()
	set_process(true)
	queue_redraw()


func close() -> void:
	hide()
	set_process(false)
	pressed = -1
	_hold = 0.0
	run = null
	_layout = null


func layout() -> Layout:
	var safe := Type.safe_rect(get_viewport())
	if _layout == null or safe != _safe:
		_safe = safe
		_layout = Layout.new(safe,run.defeated,dual)
	return _layout


func press(index: int) -> void:
	if pressed < 0:
		pressed = index
		_hold = PRESS_TIME
		queue_redraw()


func _process(delta: float) -> void:
	clock += delta
	queue_redraw()
	if pressed < 0: return
	_hold -= delta
	if _hold <= 0:
		var index := pressed
		pressed = -1
		confirmed.emit(index)


func _draw() -> void:
	if not run: return
	var m := layout()
	_backdrop()
	draw_set_transform(m.frame.position,0,Vector2.ONE*m.unit)
	_scroll(m)
	_hero(m)
	_facts(m)
	_kills(m)
	_bill(m)
	_ribbon(m)
	_actions(m)
	draw_set_transform(Vector2.ZERO,0.0)


func _text(value: String, box: Rect2, px: int, ink: Color, face: Font = null, shade := false) -> void:
	if value.is_empty(): return
	if face==null: face = Type.font()
	var size_px := px
	var width := face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
	while size_px>9 and (width>box.size.x-1 or face.get_height(size_px)>box.size.y+2):
		size_px-=1
		width = face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
	var center := box.get_center()
	var pos := (center+Vector2(-width*.5,(face.get_ascent(size_px)-face.get_descent(size_px))*.5)).round()
	if _record:
		var actual := Rect2(pos-Vector2(0,face.get_ascent(size_px)),Vector2(width,face.get_height(size_px)))
		_labels.append({"value":value,"rect":actual,"box":box,"px":size_px,"ink":ink})
		return
	if shade: draw_string(face,pos+Vector2(1,2),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,Color("#080710cc"))
	draw_string(face,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,ink)


func _hero(m: Layout) -> void:
	var cx := m.spine*.5+3
	var painting_box := m.portrait
	var honor := String(info.get("title",""))
	if honor.is_empty(): honor = "幽冥引路人" if warm else "烬火未熄"
	var plaque := m.hero_title.grow_individual(0,8,0,1) if honor=="零伤赤蝶" else m.hero_title
	var center := painting_box.get_center()
	var r := painting_box.size.x*.5
	if not _record:
		_halo(center,Vector2.ONE*(r*2.1),Color(ember,.69))
		if warm:
			_branch(Vector2(29,14),1,.84)
			_branch(Vector2(m.spine-5,34),-1,.87)
		else:
			for side: int in [-1,1]:
				_lamp(Vector2(cx+side*(m.spine*.5-27),115+side*11),.68)
		for grow: int in [16,11,5]:
			_tile(painting_box.grow(grow),Color("#210f1b") if warm else Color("#0b202d"),
				Color(GOLD,.55 if grow==16 else 1.0),r*.55+grow*.55,2.1 if grow==11 else 1.0)
		var frame := _octagon(painting_box,r*.55)
		var uv := PackedVector2Array()
		for v: Vector2 in frame:
			uv.append((v-painting_box.position)/painting_box.size)
		draw_polygon(frame,PackedColorArray([Color.WHITE]),uv,portrait)
		_outline(frame,HONEY,1.7)
		for p: Vector2 in frame:
			var socket := center+(p-center)*((r+9)/r)
			_kite(socket,5.3,GOLD)
			_kite(socket,3.2,RED if warm else JADE)
		_rule(Vector2(cx,388),m.spine*.34,Color(GOLD,.54))
		_tile(plaque,Color("#591c22") if warm else Color("#123244"),GOLD,15,1.2)
		for side: int in [-1,1]:
			var p := plaque.get_center()+Vector2((plaque.size.x*.5-19)*side,0)
			_kite(p,5.6,GOLD)
			_star(p,3.8,CREAM)
		_tile(m.quote,Color("#130c16b5"),Color(accent,.58),12)
		var at := m.quote.position + Vector2(27,0)
		draw_colored_polygon(PackedVector2Array([at,at+Vector2(6,-8),at+Vector2(13,0)]),accent)
		for i: int in 13:
			var p := Vector2(28+fposmod(i*79.1+sin(i+clock)*6,m.spine-50),102+fposmod(i*37.2+clock*(12+i%3),268))
			if p.distance_to(center)<r-6: continue
			if warm and i%3==0: _butterfly(p,7.2,.88)
			else: _star(p,3+i%4,Color(accent,.56+.39*sin(i+clock*2)))
	_text("无 妄 坡   ·   夜 行 录",Rect2(cx-90,17,180,25),15,accent)
	_text("无妄凯旋" if warm else "灯火暂歇",Rect2(cx-m.spine*.41,44,m.spine*.82,49),44,HONEY if warm else Color("#e2fff9"),Type.display_font(),true)
	_seal(m)
	if honor=="零伤赤蝶":
		var title := plaque.grow_individual(-32,-1,-32,-23)
		var scope := plaque.grow_individual(-12,-34,-12,-2)
		_text(honor,title,20,HONEY,Type.display_font(),true)
		_text("Boss 战零受击",scope,14,Color("#ffdda8"))
	else:
		_text(honor,m.hero_title.grow_individual(-32,-3,-32,-3),25,HONEY,Type.display_font(),true)
	_text("胡桃  ·  "+outfit.display_name,Rect2(21,453,m.spine-36,29),16,quiet)
	var q := m.quote
	_text("大功告成，" if warm else "哎呀，灯火暂歇。",Rect2(q.position+Vector2(6,11),Vector2(q.size.x-12,32)),21,accent,Type.display_font())
	_text("往生堂今天提前打烊！" if warm else "歇口气再去会会它们！",Rect2(q.position+Vector2(6,43),Vector2(q.size.x-12,34)),20,CREAM,Type.display_font())
	_coda(m,cx)


func _coda(m: Layout, cx: float) -> void:
	# The clouds in both lower corners use up to 42 design pixels.
	var w := m.spine-90
	if Type.font().get_string_size(saying,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<=w:
		if not _record: _rule(Vector2(cx,596),m.spine*.28,Color(GOLD,.40))
		_text(saying,Rect2(cx-w*.5,604,w,29),15,quiet)
		return
	var split := saying.find(" · ")
	var left := saying.left(split)
	var right := saying.substr(maxi(0,split+3))
	if split<0:
		var best := saying.length()
		for i: int in saying.length()-1:
			var score := absi((i+1)*2-saying.length())+(0 if saying[i] in "，。！" else 8)
			if score<best:
				best=score
				split=i+1
		if split<=0: split=saying.length()/2
		left=saying.left(split)
		right=saying.substr(split)
	_text(left,Rect2(cx-w*.5,586,w,24),15,quiet)
	_text(right,Rect2(cx-w*.5,611,w,24),15,quiet)


func _seal(m: Layout) -> void:
	var center := m.seal.get_center()
	var r := m.seal.size.x*.5
	var star := bool(info.get("no_hit_boss",false))
	if not _record:
		_halo(center,Vector2.ONE*r*1.8,Color("#ff9a31",.70 if star else .37))
		draw_circle(center,r,Color("#1e1016"),true,-1,true)
		draw_circle(center,r-3,Color("#a92019" if warm else "#7f1e23"),true,-1,true)
		draw_circle(center,r-9,Color("#70121b"),true,-1,true)
		for inset: float in [2.0,6.0,10.0]:
			draw_arc(center,r-inset,0,TAU,72,GOLD if inset!=6 else HONEY,1.6 if inset==2 else 1,true)
		for i: int in 140:
			var p := center+Vector2.from_angle(i*2.4)*fmod(i*6.324,r-3)
			draw_rect(Rect2(p,Vector2(1+i%3,1)),Color("#f9954d",.31))
		for i: int in 4:
			var angle := clock*.48+i*PI*.5
			draw_arc(center,r+1.8,angle,angle+.77,19,Color(HONEY,.74),2.0,true)
			_star(center+Vector2.from_angle(angle)*r,4.5 if not star else 8.5,HONEY)
		if star:
			for i: int in 7:
				var p := center+Vector2.from_angle(i*TAU/7-clock*.32)*(r+7)
				_star(p,5.5+2*sin(clock*3+i),HONEY)
	var rating := String(info.get("rating",run.rating() if warm else "B"))
	_text(rating,m.seal.grow(-10),roundi(r*1.21),HONEY,Type.numeric_font(),true)


func _glyph(i: int, p: Vector2) -> void:
	match i:
		0:
			draw_arc(p,7,0,TAU,32,accent,1.6,true)
			draw_polyline(PackedVector2Array([p+Vector2(0,-5),p,p+Vector2(4,2)]),accent,1.5,true)
		1:
			for side: int in [-1,1]:
				draw_polyline(PackedVector2Array([p+Vector2(0,6),p+Vector2(7*side,4),p+Vector2(7*side,-7),p+Vector2(0,-4),p+Vector2(0,6)]),accent,1.4,true)
		2:
			_star(p,9,accent)
			_star(p+Vector2(6,-6),3,HONEY)
		3:
			for side: int in [-1,1]:
				var v := Vector2(side,-1)
				draw_line(p+v*7,p-v*7,accent,2.0,true)
				var h := Vector2(side,1)
				draw_line(p-v*4+h*3,p-v*4-h*3,accent,1.4,true)
		4:
			_kite(p,9,accent)
			_kite(p,6,dark)
			_kite(p,3,accent)


func _facts(m: Layout) -> void:
	var captions := ["用时","探索区域","最高无伤连杀","总击败","煞影破防" if run.boss_defeated else "当前劫数"]
	var numbers := ["%02d:%02d"%[int(run.elapsed)/60,int(run.elapsed)%60],
		"%d / %d"%[run.visits.size(),run.map.rooms.size()],str(run.state.best_streak),str(run.kills),
		str(int(info.get("parry_breaks",0)) if run.boss_defeated else run.heat)]
	for i: int in m.stats.size():
		var b := m.stats[i]
		var p := b.position
		var w := b.size.x
		if not _record:
			_tile(b,Color("#160e17") if warm else Color("#0a1927"),edge,8,1.4)
			_gradient(b.grow(-7),Color(accent,.085),Color(accent,0))
			_glyph(i,p+Vector2(15,23))
			_kite(Vector2(b.get_center().x,b.end.y),3.2,accent)
		_text(captions[i],Rect2(p+Vector2(24,8),Vector2(w-29,24)),17,accent)
		_text(numbers[i],Rect2(p+Vector2(5,34),Vector2(w-10,42)),32,CREAM,_digits,true)


static func _monster(id: int) -> Texture2D:
	match id:
		Gen.GUARD: return Decor.asset(&"guard")
		Gen.WISP: return Decor.asset(&"lantern_wisp")
		Gen.GOLEM: return Golem.frame(0)
		Gen.TORCH_BRUTE,Gen.STONE_SLINGER,Gen.PYRO_SLIME,Gen.CRYO_SLIME: return Tribe.frame(id,0)
	return Bestiary.frame(id,0)


func _kills(m: Layout) -> void:
	var center := m.x+m.w*.5
	_text("斩 敌 录",Rect2(center-65,129,130,37),22,HONEY,Type.display_font(),true)
	if not _record:
		for side: int in [-1,1]:
			_rule(Vector2(center+side*(m.w*.25+26),148),m.w*.25-31,Color(GOLD,.55))
	if m.roster.is_empty():
		if not _record:
			var p := Vector2(center,232)
			_halo(p,Vector2(255,82),Color(ember,.29))
			for i: int in 4:
				draw_arc(p,38+i*3,1.03*PI+i*.16,2*PI-i*.13,48,Color(accent,.45-i*.08),1.8,true)
			_butterfly(p-Vector2(2,15),18,.72)
			_rule(Vector2(center,287),128,edge)
		_text("此行轻装探路 · 尚未斩敌",Rect2(m.x,234,m.w,42),23,quiet,Type.display_font())
		return
	var short := m.rows==2
	for i: int in m.roster:
		var b: Rect2 = m.roster[i]
		var p := b.position
		var w := b.size.x
		var icon_w := minf(w*.49,53) if short else w-12
		if not _record:
			_tile(b,Color("#170f19") if warm else Color("#0b1826"),edge,8)
			var canvas := Rect2(p+Vector2(4,3),Vector2(icon_w,43)) if short else Rect2(p+Vector2(6,8),Vector2(icon_w,70))
			var art := _monster(i+1)
			var extent := art.get_size()
			extent *= minf(canvas.size.x/extent.x,canvas.size.y/extent.y)
			_halo(canvas.get_center(),canvas.size*.84,Color(ember,.27))
			draw_texture_rect(art,Rect2((canvas.get_center()-extent*.5).round(),extent.round()),false)
			if not short:
				_rule(Vector2(b.get_center().x,p.y+83),w*.37,edge)
		var name_box := Rect2(p+Vector2(2,45 if short else 84),Vector2(w-4,26))
		var number_box := Rect2(p+Vector2(icon_w+4,6),Vector2(w-icon_w-8,37)) if short else Rect2(p+Vector2(5,112),Vector2(w-10,36))
		_text(Gen.MONSTERS[i],name_box,16 if short else 18,quiet)
		_text("×%d"%run.defeated[i],number_box,23 if short else 27,JADE,Type.numeric_font(),true)


func _bill(m: Layout) -> void:
	var b := m.bill
	var p := b.position
	var offset := 0 if m.w<670 else 8
	if not _record:
		_tile(b,Color("#102124"),Color("#61998b"),13,1.4)
		_gradient(b.grow(-11),Color("#5aaf961f"),Color("#193a4011"))
		var jewel := p+Vector2(38,30+offset)
		_halo(jewel,Vector2(50,45),Color(JADE,.5))
		draw_texture_rect(Decor.prop(&"crystal"),Rect2(jewel-Vector2(24,24),Vector2(48,48)),false)
		_star(jewel+Vector2(16,-9),4+sin(clock*3),HONEY)
		for side: int in [-1,1]:
			_kite(Vector2(b.get_center().x+side*(m.w*.5-13),b.position.y),3,GOLD)
	_text("幽冥魂晶",Rect2(p+Vector2(66,11+offset),Vector2(101,39)),23,CREAM,Type.display_font())
	_text("+%d"%bill.get("total",0),Rect2(p+Vector2(171,4+offset),Vector2(124,51)),41,JADE,Type.numeric_font(),true)
	if bill.has("after"):
		var balance := "余额    %d  →  %d"%[int(bill.get("before",0)),int(bill.after)]
		_text(balance,Rect2(p+Vector2(m.w*.58,10+offset),Vector2(m.w*.42-18,40)),23,JADE)
	for i: int in m.chips.size():
		var chip := m.chips[i]
		var amount := int(bill.get(KEYS[i],0))
		var ink := Color("#c8eade") if amount else Color("#829a99")
		if not _record:
			_capsule(chip,Color("#0a191f") if amount else Color("#121c24"),Color("#42716a") if amount else Color("#293e43"))
		_text("%s  %d"%[BREAKDOWN[i],amount],chip.grow_individual(-6,0,-6,0),16,ink)


func _ribbon(m: Layout) -> void:
	var b := m.honors
	var pages := ceili(badges.size()*.5)
	var page := int(clock/3.2)%pages
	var n := mini(2,badges.size()-2*page)
	if not _record:
		_tile(b,Color("#32191d") if warm else Color("#172330"),Color(GOLD,.54),10)
		for side: int in [-1,1]:
			var p := b.get_center()+Vector2(side*(m.w*.5-21),0)
			_kite(p,10,GOLD)
			_kite(p,8,dark)
			_star(p,6,HONEY)
		if pages>1:
			for i: int in pages:
				_kite(Vector2(b.get_center().x+(i-(pages-1)*.5)*13,b.end.y),4,HONEY if i==page else COPPER)
	for i: int in n:
		var top := 4+i*27 if n==2 else 11
		_text(badges[page*2+i],Rect2(b.position+Vector2(38,top),Vector2(b.size.x-76,27 if n==2 else 39)),18 if n==2 else 19,HONEY if i==0 else quiet)


func _actions(m: Layout) -> void:
	for i: int in m.buttons.size():
		var selected := int(get_parent().get("choice"))==i
		var b := m.buttons[i]
		var main := dual and i==0
		if pressed==i:
			b = b.grow_individual(-b.size.x*.025,-4,-b.size.x*.025,-1)
		if not _record:
			var mid := b.get_center()
			var rim := Color("#ffd67b") if main else Color("#d6ad73")
			if selected:
				_halo(mid,b.size*Vector2(.69,1.2),Color("#fc731d" if main else "#55e9dc",.42))
				_tile(b.grow(4),INK,Color(HONEY,.8+.2*sin(clock*4)),16,1.7)
			_tile(Rect2(b.position+Vector2(0,5),b.size),Color("#510a0c") if main else Color("#09161b"),COPPER,12,1.4)
			_tile(b,Color("#921824") if main else Color("#123339"),rim,13,2.5)
			_tile(b.grow(-5),Color("#b42720") if main else Color("#13413e"),Color(rim,.82),10)
			_gradient(b.grow_individual(-14,-6,-14,-6),Color("#ff9c4e66") if main else Color("#ace5c81d"),Color("#5b08180f"))
			if main:
				var pos := Vector2(b.position.x+12+fposmod(clock*.28,1)*(b.size.x-24),b.position.y+3)
				_halo(pos,Vector2(81,16),Color("#ffcf56",.88))
				_star(pos,6.3,HONEY)
			for side: int in [-1,1]:
				var p := mid+Vector2(side*(b.size.x*.5-25),0)
				_kite(p,9,rim)
				_kite(p,5,RED if main else dark)
				_star(p,3,CREAM)
				for t: int in [-1,1]:
					draw_line(p+Vector2(0,9*t),p+Vector2(-side*9,17*t),rim,1.0,true)
					draw_line(p+Vector2(-side*9,17*t),p+Vector2(-side*20,17*t),rim,1.0,true)
		var inset := b.grow_individual(-42,-5,-42,-5)
		_text("回到往生堂前厅" if main else "返回标题",inset,30 if main else 26,CREAM,Type.display_font(),true)


## Reuse the actual font metrics and placement path in headless layout checks.
func measured_labels() -> Array[Dictionary]:
	_record = true
	_labels.clear()
	var m := layout()
	_hero(m)
	_facts(m)
	_kills(m)
	_bill(m)
	_ribbon(m)
	_actions(m)
	_record = false
	return _labels.duplicate()
