extends Control
## One focus model for keyboard, controller, mouse and real multitouch.
## The overlay alone continues to receive input while the world is paused.

const Type = preload("res://src/ui/ui_type.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Decor = preload("res://src/art/dungeon_art.gd")
const Bestiary = preload("res://src/art/night_bestiary.gd")
const Golem = preload("res://src/art/golem_art.gd")
const Atlas = preload("res://src/ui/dungeon_map.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const PAPER := Color("#fff0d1")
const GOLD := Color("#f0bb78")
const JADE := Color("#99e3ce")
const SMOKE := Color("#bdc2ce")
const RED := Color("#ff8879")

signal chosen(index: int)

class Option extends RefCounted:
	var label: String
	var detail: String
	var icon: Texture2D
	var color: Color
	var enabled: bool

	func _init(name: String, info: String = "", symbol: Texture2D = null, hue: Color = GOLD, available: bool = true) -> void:
		label = name
		detail = info
		icon = symbol
		color = hue
		enabled = available


var options: Array[Option] = []
var title: String
var eyebrow: String
var description: String
var cards: bool = false
var choice: int = 0
var run_map: Run
var report: Run
var victory: bool
var lore_line: String
var allow_back: bool
var emblem: Texture2D
var _stick: bool = false
var _pad: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	hide()


func present(heading: String, section: String, message: String, actions: Array[Option],
		horizontal: bool = false, back: bool = true, icon: Texture2D = null) -> void:
	title = heading
	eyebrow = section
	description = message
	options = actions
	cards = horizontal
	allow_back = back
	emblem = icon
	run_map = null
	report = null
	_pad = InputRouter.active_device == &"gamepad"
	choice = 0
	for i: int in options.size():
		if options[i].enabled:
			choice = i
			break
	InputRouter.clear()
	show()
	get_tree().paused = true
	queue_redraw()


func show_report(run: Run, won: bool, note: String, lore: String) -> void:
	present("无妄关已至" if won else "灯火暂歇","无妄坡    /    夜行结算",note,[
		Option.new("返回标题","已入账   +%d 幽冥魂晶" % run.state.crystals,Decor.prop(&"crystal"),JADE)
	],false,false)
	report = run
	lore_line = lore
	victory = won


func _score(plate: Rect2) -> void:
	var x: float = plate.get_center().x
	var y: float = plate.position.y
	var left: float = plate.position.x+64
	var right: float = plate.end.x-64
	var tint: Color = GOLD if victory else RED
	var badge := Vector2(left+64,y+166)
	_gem(badge,61,Color(tint,0.12))
	_gem(badge,56,tint)
	_gem(badge,54,Color("#392636"))
	_gem(badge,47,Color("#201c2a"))
	_center(report.rating() if victory else "B",badge+Vector2(0,18),54,tint,true)
	for s: int in [-1,1]:
		_gem(badge+Vector2(s*45,0),5,tint)
	var values: Array[String] = [
		"%02d:%02d" % [int(report.elapsed)/60,int(report.elapsed)%60],
		"%d / %d" % [report.visits.size(),report.map.rooms.size()],
		str(report.state.best_streak),str(report.kills)]
	var captions: Array[String] = ["用时","探索房间","最高连杀无伤","击败敌人"]
	for i: int in values.size():
		var pos := Vector2(lerpf(left+150,right,(i+0.5)/4),y+162)
		_center(values[i],pos,30,PAPER,true)
		_center(captions[i],pos+Vector2(0,28),16,SMOKE)
	draw_line(Vector2(left,y+231),Vector2(right,y+231),Color("#654448"))
	for i: int in report.defeated.size():
		var p := Vector2(lerpf(left,right,(i+0.5)/7),y+300)
		var texture: Texture2D
		match i+1:
			Gen.GUARD: texture = Decor.asset(&"guard")
			Gen.WISP: texture = Decor.asset(&"lantern_wisp")
			Gen.GOLEM: texture = Golem.frame(0)
			_: texture = Bestiary.frame(i+1,0)
		var extent := texture.get_size()
		if i+1 == Gen.GOLEM:
			extent *= 0.76
		draw_texture_rect(texture,Rect2((p-Vector2(extent.x*0.5,extent.y*0.55)-Vector2(0,18)).round(),extent.round()),false)
		_center(Gen.MONSTERS[i],p+Vector2(0,32),15,SMOKE)
		_center("× %d" % report.defeated[i],p+Vector2(0,60),20,JADE if report.defeated[i] else SMOKE)
	draw_line(Vector2(left,y+382),Vector2(right,y+382),Color("#654448"))
	_center("碑文    " + lore_line,Vector2(x,y+416),17,PAPER)
	var shards: String = "幽冥魂晶   %d       基础  %d    +    精英  %d    +    宝库  %d" % [
		report.state.crystals,report.base_crystals(),report.elite_crystals,report.bonus_crystals]
	_center(shards,Vector2(x,y+452),20,JADE)
	_center(description,Vector2(x,y+489),16,tint)


func atlas(expedition: Run) -> void:
	present("无妄坡", "舆  图     /     已探 %d 间" % expedition.visits.size(), "", [])
	run_map = expedition


func dismiss() -> void:
	hide()
	get_tree().paused = false
	InputRouter.clear()
	run_map = null
	report = null


func _panel() -> Rect2:
	var safe: Rect2 = Type.safe_rect(get_viewport())
	var width: float = 1104 if run_map != null else (1040 if cards else 634)
	var height: float = 576 if run_map != null else (493 if cards else 240 + options.size() * 58)
	if not cards and description.count("\n") > 1:
		height += 25 * (description.count("\n") - 1)
	if report != null:
		width = 966
		height = 624
	var extent := Vector2(minf(width, safe.size.x-58), minf(height, safe.size.y-38))
	return Rect2((safe.get_center() - extent * 0.5).round(), extent)


func _item_rect(i: int) -> Rect2:
	var panel := _panel()
	if cards:
		var w: float = (panel.size.x - 80) / options.size()
		return Rect2(panel.position + Vector2(46 + i * w, 191), Vector2(w-12,panel.size.y-245))
	return Rect2(panel.position.x + 56, panel.end.y - 50 - 58*(options.size()-i), panel.size.x - 112, 50)


func _back_rect() -> Rect2:
	var panel := _panel()
	return Rect2(panel.end.x-86,panel.position.y+13,72,44)


func _point(at: Vector2, pressed: bool) -> void:
	if allow_back and (_back_rect().has_point(at) or not _panel().has_point(at) or run_map != null):
		if pressed:
			chosen.emit(-1)
		return
	for i: int in options.size():
		if options[i].enabled and _item_rect(i).has_point(at):
			choice = i
			queue_redraw()
			if pressed:
				chosen.emit(i)
			return


func _input(event: InputEvent) -> void:
	if not visible:
		return
	InputRouter.observe_device(event)
	var using_pad: bool = InputRouter.active_device == &"gamepad"
	if _pad != using_pad:
		_pad = using_pad
		queue_redraw()
	get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		_point((event as InputEventMouseMotion).position, false)
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			_point(mouse.position, true)
		elif mouse.pressed and mouse.button_index == MOUSE_BUTTON_RIGHT and allow_back:
			chosen.emit(-1)
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_point(touch.position, true)
		return
	if event.is_echo() or event is InputEventScreenDrag:
		return
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if motion.axis != (JOY_AXIS_LEFT_X if cards else JOY_AXIS_LEFT_Y):
			return
		if absf(motion.axis_value) < 0.28:
			_stick = false
		if _stick or absf(motion.axis_value) < 0.58:
			return
		_stick = true
	elif not event.is_pressed():
		return
	var pad_back: bool = event is InputEventJoypadButton and event.is_action_pressed(&"dash")
	if allow_back and (pad_back or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or (run_map != null and event.is_action_pressed(&"map"))):
		chosen.emit(-1)
		return
	if run_map != null:
		if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump") or event.is_action_pressed(&"interact"):
			chosen.emit(-1)
		return
	if event is InputEventKey:
		var key: int = (event as InputEventKey).physical_keycode - KEY_1
		if key >= 0 and key < options.size() and options[key].enabled:
			chosen.emit(key)
			return
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"attack"):
		if choice < options.size() and options[choice].enabled:
			chosen.emit(choice)
		return
	var step: int = 0
	if event.is_action_pressed(&"move_down") or event.is_action_pressed(&"move_right"):
		step = 1
	elif event.is_action_pressed(&"move_up") or event.is_action_pressed(&"move_left"):
		step = -1
	for i: int in options.size():
		choice = posmod(choice + step, options.size())
		if options[choice].enabled:
			break
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#060a19b4"))
	var plate: Rect2 = _panel()
	var mid: Vector2 = Vector2(plate.get_center().x, plate.position.y)
	draw_rect(plate.grow(6), Color("#090d1aa3"))
	draw_rect(plate, Color("#111727fa"))
	draw_rect(plate, Color("#926e55"), false, 2)
	draw_rect(plate.grow(-7), Color("#624842"), false, 1)
	for x: float in [plate.position.x+7, plate.end.x-7]:
		for y: float in [plate.position.y+7, plate.end.y-7]:
			_gem(Vector2(x,y),6,GOLD)
			_gem(Vector2(x,y),3,Color("#802b39"))
	_center(eyebrow, mid + Vector2(0,40), 15, GOLD)
	var shift: float = -14 if emblem != null else 0
	var text_width := Type.display_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT,-1,37).x
	if emblem != null:
		draw_texture_rect(emblem, Rect2(mid + Vector2(-text_width*0.5-40, 47),Vector2(50,50)), false)
	_center(title, mid+Vector2(-shift,84),37,PAPER,true)
	_rule(mid+Vector2(0,105),minf(plate.size.x*0.36,295),GOLD)
	if allow_back:
		_center("返回",_back_rect().get_center()+Vector2(0,5),16,SMOKE)
	if run_map != null:
		var view := Rect2(plate.position+Vector2(48,129),Vector2(plate.size.x-96,plate.size.y-217))
		Atlas.paint(self, run_map, view, true)
		_center("金框  所在地      碧勾  已清      红点  余敌      ？  未探索      ·      轻触或按地图键收起",Vector2(mid.x,plate.end.y-48),16,SMOKE)
		return
	if report:
		_score(plate)
	else:
		var lines: PackedStringArray = description.split("\n")
		for i: int in lines.size():
			_center(lines[i],mid+Vector2(0,137+i*25),18,SMOKE)
	for i: int in options.size():
		_option(i)
	var hint: String = "方向键选择     1 – %d  或  F 确认" % options.size()
	if options.size() == 1:
		hint = "Enter  或  F 确认"
	if _pad:
		hint = ("方向键选择     " if options.size() > 1 else "") + InputRouter.confirm_button() + " 确认"
	elif OS.has_feature("mobile"):
		hint = "轻触选择"
	if not options.is_empty() and not options[choice].enabled and allow_back:
		hint = "暂无可选项目，请返回"
	_center(hint,Vector2(mid.x,plate.end.y-23),14,SMOKE)


func _option(index: int) -> void:
	var option: Option = options[index]
	var selected: bool = index == choice and option.enabled
	var box := _item_rect(index)
	var tint: Color = option.color if option.enabled else Color("#777b89")
	var center: Vector2 = box.get_center()
	draw_rect(box, Color("#202639") if not selected else Color("#382532"))
	draw_rect(box, Color(tint,1.0 if selected else 0.25),false,2 if selected else 1)
	draw_rect(Rect2(box.position,Vector2(4,box.size.y)),tint)
	if cards:
		var top := Vector2(center.x,box.position.y)
		_center("0%d" % (index+1),top+Vector2(0,28),15,tint)
		if option.icon != null:
			draw_texture_rect(option.icon, Rect2(top+Vector2(-28,38),Vector2(56,56)), false)
		else:
			_gem(top+Vector2(0,65),22,tint)
			_gem(top+Vector2(0,65),16,Color("#202337"))
			_gem(top+Vector2(0,65),8,tint)
		_center(option.label,top+Vector2(0,123),24,tint,true)
		_rule(top+Vector2(0,139),box.size.x*0.33,tint)
		var detail: PackedStringArray = option.detail.split("\n")
		for i: int in detail.size():
			var ideal: float = Type.font().get_string_size(detail[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
			var pixels: int = clampi(floori(16*(box.size.x-20)/maxf(ideal,1)),12,16)
			_center(detail[i],top+Vector2(0,169+25*i),pixels,PAPER if option.enabled else SMOKE)
		if selected:
			_gem(Vector2(center.x,box.end.y),6,tint)
		return
	var pos: Vector2 = Vector2(box.position.x+37,center.y)
	if option.icon != null:
		draw_texture_rect(option.icon,Rect2(pos-Vector2(18,18),Vector2(36,36)), false)
	else:
		_center("0%d" % (index+1),pos+Vector2(0,5),14,tint)
	draw_string(Type.display_font(),pos+Vector2(38,8),option.label,HORIZONTAL_ALIGNMENT_LEFT,-1,22,PAPER if option.enabled else tint)
	var font := Type.font()
	var length := font.get_string_size(option.detail,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	draw_string(font,Vector2(box.end.x-26-length,center.y+6),option.detail,HORIZONTAL_ALIGNMENT_LEFT,-1,16,tint)
	if selected:
		_gem(Vector2(box.position.x,center.y),6,tint)


func _center(value: String, at: Vector2, pixels: int, color: Color, writing: bool = false) -> void:
	var font: Font = Type.display_font() if writing else Type.font()
	var width: float = font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	draw_string(font, (at - Vector2(width*0.5,0)).round(),value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)


func _rule(mid: Vector2, w: float, color: Color) -> void:
	draw_line(mid - Vector2(w,0),mid + Vector2(w,0),Color(color,0.5))
	_gem(mid,4,color)


func _gem(at: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r,at+Vector2.DOWN*r,at+Vector2.LEFT*r]),color)
