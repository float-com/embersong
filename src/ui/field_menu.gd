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


func _panel_width(safe: Rect2) -> float:
	var width: float = 1104.0 if run_map != null else (1040.0 if cards else (966.0 if report != null else 634.0))
	return minf(width, safe.size.x - 58.0)


static func _wrapped_lines(text: String, max_width: float, font_size: int = 18) -> PackedStringArray:
	var out := PackedStringArray()
	if text.is_empty():
		return out
	var font: Font = Type.font()
	for para: String in text.split("\n"):
		if para.is_empty() or font.get_string_size(para, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
			out.append(para)
			continue
		var current: String = ""
		for idx: int in para.length():
			var ch: String = para[idx]
			var candidate: String = current + ch
			if not current.is_empty() and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
				out.append(current.strip_edges(false, true))
				current = ch.strip_edges(true, false)
			else:
				current = candidate
		if not current.is_empty():
			out.append(current)
	return out


func description_lines() -> PackedStringArray:
	if description.is_empty():
		return PackedStringArray()
	var safe: Rect2 = Type.safe_rect(get_viewport())
	var inner_width: float = maxf(160.0, _panel_width(safe) - 72.0)
	return _wrapped_lines(description, inner_width, 18)


func _side_pad(panel_width: float) -> float:
	return 56.0 if panel_width >= 560.0 else 28.0


static func _split_detail(detail: String) -> PackedStringArray:
	var sep: int = detail.rfind("   ")
	if sep > 0:
		var left: String = detail.substr(0, sep).strip_edges()
		var right: String = detail.substr(sep + 3).strip_edges()
		if not left.is_empty() and not right.is_empty():
			return PackedStringArray([left, right])
	return PackedStringArray([detail, ""])


func _row_metrics(index: int, box_width: float) -> Dictionary:
	var option: Option = options[index]
	var display: Font = Type.display_font()
	var body: Font = Type.font()
	var label_px: int = 22
	var label_w: float = display.get_string_size(option.label, HORIZONTAL_ALIGNMENT_LEFT, -1, label_px).x
	var right_pad: float = 20.0
	var single_avail: float = box_width - (75.0 + label_w + 16.0) - right_pad
	var min_single_w: float = body.get_string_size(option.detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x if not option.detail.is_empty() else 0.0
	if option.detail.is_empty() or (single_avail >= 48.0 and min_single_w <= single_avail):
		var ideal_w: float = body.get_string_size(option.detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var detail_px: int = clampi(floori(16.0 * single_avail / maxf(ideal_w, 1.0)), 13, 16)
		var detail_w: float = body.get_string_size(option.detail, HORIZONTAL_ALIGNMENT_LEFT, -1, detail_px).x
		while detail_px > 12 and detail_w > single_avail:
			detail_px -= 1
			detail_w = body.get_string_size(option.detail, HORIZONTAL_ALIGNMENT_LEFT, -1, detail_px).x
		return {
			"stacked": false,
			"height": 50.0,
			"pitch": 58.0,
			"label_px": label_px,
			"label_w": label_w,
			"detail_text": option.detail,
			"detail_px": detail_px,
			"detail_w": detail_w,
			"price_text": "",
			"price_px": 0,
			"price_w": 0.0,
			"right_pad": right_pad,
		}
	# Two-line stacked layout for narrow viewports: Line 1 = Label + Price, Line 2 = Synergy/Detail
	var parts: PackedStringArray = _split_detail(option.detail)
	var detail_text: String = parts[0]
	var price_text: String = parts[1]
	var text_left: float = 58.0
	var stack_right: float = 18.0
	var line_budget: float = maxf(80.0, box_width - text_left - stack_right)
	var price_px: int = 15
	var price_w: float = body.get_string_size(price_text, HORIZONTAL_ALIGNMENT_LEFT, -1, price_px).x if not price_text.is_empty() else 0.0
	var stack_label_px: int = 20
	var stack_label_w: float = display.get_string_size(option.label, HORIZONTAL_ALIGNMENT_LEFT, -1, stack_label_px).x
	var line1_budget: float = line_budget - (price_w + 12.0 if not price_text.is_empty() else 0.0)
	while stack_label_px > 14 and stack_label_w > line1_budget:
		stack_label_px -= 1
		stack_label_w = display.get_string_size(option.label, HORIZONTAL_ALIGNMENT_LEFT, -1, stack_label_px).x
	var detail_ideal: float = body.get_string_size(detail_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var stack_detail_px: int = clampi(floori(15.0 * line_budget / maxf(detail_ideal, 1.0)), 11, 15)
	var stack_detail_w: float = body.get_string_size(detail_text, HORIZONTAL_ALIGNMENT_LEFT, -1, stack_detail_px).x
	while stack_detail_px > 10 and stack_detail_w > line_budget:
		stack_detail_px -= 1
		stack_detail_w = body.get_string_size(detail_text, HORIZONTAL_ALIGNMENT_LEFT, -1, stack_detail_px).x
	return {
		"stacked": true,
		"height": 66.0,
		"pitch": 74.0,
		"label_px": stack_label_px,
		"label_w": stack_label_w,
		"detail_text": detail_text,
		"detail_px": stack_detail_px,
		"detail_w": stack_detail_w,
		"price_text": price_text,
		"price_px": price_px,
		"price_w": price_w,
		"text_left": text_left,
		"right_pad": stack_right,
	}


func _list_total_height(panel_width: float) -> float:
	var box_width: float = maxf(120.0, panel_width - _side_pad(panel_width) * 2.0)
	var total: float = 0.0
	for i: int in options.size():
		total += float(_row_metrics(i, box_width).pitch)
	return total


func _panel() -> Rect2:
	var safe: Rect2 = Type.safe_rect(get_viewport())
	var width: float = _panel_width(safe)
	var lines: int = description_lines().size()
	var height: float = 576.0 if run_map != null else (493.0 + 25.0 * float(maxi(0, lines - 2)) if cards else 240.0 + _list_total_height(width) + 25.0 * float(maxi(0, lines - 1)))
	if report != null:
		height = 624.0
	var extent := Vector2(width, minf(height, safe.size.y - 38.0))
	return Rect2((safe.get_center() - extent * 0.5).round(), extent)


func _item_rect(i: int) -> Rect2:
	var panel := _panel()
	if cards:
		var w: float = (panel.size.x - 80.0) / options.size()
		var top_y: float = 191.0 + 25.0 * float(maxi(0, description_lines().size() - 2))
		return Rect2(panel.position + Vector2(46.0 + i * w, top_y), Vector2(w - 12.0, maxf(120.0, panel.size.y - top_y - 54.0)))
	var pad: float = _side_pad(panel.size.x)
	var box_w: float = panel.size.x - pad * 2.0
	var remaining: float = 0.0
	for j: int in range(i, options.size()):
		remaining += float(_row_metrics(j, box_w).pitch)
	var m: Dictionary = _row_metrics(i, box_w)
	return Rect2(panel.position.x + pad, panel.end.y - 50.0 - remaining, box_w, float(m.height))


func option_text_bounds(index: int) -> Dictionary:
	var box: Rect2 = _item_rect(index)
	if cards:
		return {"box": box, "stacked": false}
	var m: Dictionary = _row_metrics(index, box.size.x)
	var center: Vector2 = box.get_center()
	if not bool(m.stacked):
		var lx: float = box.position.x + 75.0
		var lrect := Rect2(lx, center.y - float(m.label_px) * 0.5, float(m.label_w), float(m.label_px))
		var dx: float = box.end.x - float(m.right_pad) - float(m.detail_w)
		var drect := Rect2(dx, center.y - float(m.detail_px) * 0.5, float(m.detail_w), float(m.detail_px))
		return {"box": box, "stacked": false, "label_rect": lrect, "detail_rect": drect, "price_rect": Rect2()}
	var tx: float = box.position.x + float(m.text_left)
	var lrect := Rect2(tx, box.position.y + 8.0, float(m.label_w), float(m.label_px))
	var prect := Rect2()
	if not String(m.price_text).is_empty():
		var px_x: float = box.end.x - float(m.right_pad) - float(m.price_w)
		prect = Rect2(px_x, box.position.y + 11.0, float(m.price_w), float(m.price_px))
	var drect := Rect2(tx, box.position.y + 39.0, float(m.detail_w), float(m.detail_px))
	return {"box": box, "stacked": true, "label_rect": lrect, "detail_rect": drect, "price_rect": prect}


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
		var lines: PackedStringArray = description_lines()
		for i: int in lines.size():
			_center(lines[i], mid + Vector2(0, 137 + i * 25), 18, SMOKE)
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
	var m: Dictionary = _row_metrics(index, box.size.x)
	var font := Type.font()
	if bool(m.stacked):
		var icon_pos := Vector2(box.position.x + 28.0, center.y)
		if option.icon != null:
			draw_texture_rect(option.icon, Rect2(icon_pos - Vector2(16.0, 16.0), Vector2(32.0, 32.0)), false)
		else:
			_center("0%d" % (index + 1), icon_pos + Vector2(0, 5), 14, tint)
		var tx: float = box.position.x + float(m.text_left)
		draw_string(Type.display_font(), Vector2(tx, box.position.y + 27.0), option.label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(m.label_px), PAPER if option.enabled else tint)
		var price_text: String = String(m.price_text)
		if not price_text.is_empty():
			draw_string(font, Vector2(box.end.x - float(m.right_pad) - float(m.price_w), box.position.y + 25.0), price_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(m.price_px), tint)
		var detail_text: String = String(m.detail_text)
		if not detail_text.is_empty():
			draw_string(font, Vector2(tx, box.position.y + 53.0), detail_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(m.detail_px), tint)
		if selected:
			_gem(Vector2(box.position.x, center.y), 6, tint)
		return
	var pos: Vector2 = Vector2(box.position.x + 37.0, center.y)
	if option.icon != null:
		draw_texture_rect(option.icon, Rect2(pos - Vector2(18, 18), Vector2(36, 36)), false)
	else:
		_center("0%d" % (index + 1), pos + Vector2(0, 5), 14, tint)
	draw_string(Type.display_font(), pos + Vector2(38, 8), option.label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(m.label_px), PAPER if option.enabled else tint)
	if not String(m.detail_text).is_empty():
		draw_string(font, Vector2(box.end.x - float(m.right_pad) - float(m.detail_w), center.y + 6.0), String(m.detail_text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(m.detail_px), tint)
	if selected:
		_gem(Vector2(box.position.x, center.y), 6, tint)


func _center(value: String, at: Vector2, pixels: int, color: Color, writing: bool = false) -> void:
	var font: Font = Type.display_font() if writing else Type.font()
	var width: float = font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	draw_string(font, (at - Vector2(width*0.5,0)).round(),value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)


func _rule(mid: Vector2, w: float, color: Color) -> void:
	draw_line(mid - Vector2(w,0),mid + Vector2(w,0),Color(color,0.5))
	_gem(mid,4,color)


func _gem(at: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r,at+Vector2.DOWN*r,at+Vector2.LEFT*r]),color)
