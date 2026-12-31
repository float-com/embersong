extends Control
## Dedicated Soul Furnace Panel (往生魂炉) for the 5 permanent meta upgrades.
## Atomic single-write purchases via SaveManager.purchase_upgrade().

signal closed(meta: Dictionary)

const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Decor = preload("res://src/art/dungeon_art.gd")
const UiType = preload("res://src/ui/ui_type.gd")
const Feedback = preload("res://src/ui/ui_feedback.gd")

const PAPER := Color("#fff0d1")
const GOLD := Color("#f0bb78")
const JADE := Color("#99e3ce")
const SMOKE := Color("#bdc2ce")
const RED := Color("#ff8879")

var save_slot: int = 1
var meta: Dictionary = {}
var choice: int = 0
var status_message: String = ""
var last_error: Error = OK
var _stick: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	hide()


func open_for_slot(slot: int) -> void:
	save_slot = slot
	meta = SaveManager.load_meta(slot)
	choice = 0
	status_message = "轻触选中项目确认锻造，下次出发生效。" if InputRouter.touch_prompts() else "选择升级项并按 Enter / F 确认锻造。新购起手成长将于下次出发时生效。"
	last_error = OK
	InputRouter.clear()
	show()
	get_tree().paused = true
	queue_redraw()


func dismiss() -> void:
	Feedback.play(self,_back_rect(),&"ui_cancel")
	hide()
	get_tree().paused = false
	InputRouter.clear()
	closed.emit(meta)


func try_buy(index: int = -1) -> Error:
	var idx: int = choice if index < 0 else index
	if idx < 0 or idx >= MetaUpgrades.UPGRADE_IDS.size():
		return ERR_INVALID_PARAMETER
	Feedback.play(self,_row_rect(idx))
	var id: StringName = MetaUpgrades.UPGRADE_IDS[idx]
	var res: Dictionary = SaveManager.purchase_upgrade(save_slot, id)
	last_error = res.error
	if last_error == OK:
		meta = res.meta
		status_message = "锻造成功！「%s」升至 Lv.%d（%s），消耗 %d 魂晶。" % [
			MetaUpgrades.upgrade_name(id), int(res.level),
			MetaUpgrades.value_label(id, int(res.level)), int(res.cost)
		]
		SfxSynth.play(&"hub_forge")
	elif last_error == ERR_ALREADY_EXISTS:
		status_message = "「%s」已达最高等级。" % MetaUpgrades.upgrade_name(id)
	elif last_error == ERR_CANT_ACQUIRE_RESOURCE:
		status_message = "幽冥魂晶不足，尚需 %d 魂晶。" % MetaUpgrades.next_cost(meta, id)
	elif last_error == ERR_FILE_UNRECOGNIZED:
		status_message = "本槽位处于只读保护状态，无法锻造。"
	else:
		status_message = "写入失败（%s），未扣款，可重试。" % error_string(last_error)
	queue_redraw()
	return last_error


func _panel() -> Rect2:
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var w: float = minf(840.0, safe.size.x - 48.0)
	var h: float = minf(580.0, safe.size.y - 36.0)
	return Rect2((safe.get_center() - Vector2(w, h) * 0.5).round(), Vector2(w, h))


func _row_rect(index: int) -> Rect2:
	var p: Rect2 = _panel()
	return Rect2(p.position.x + 32.0, p.position.y + 114.0 + float(index) * 76.0, p.size.x - 64.0, 66.0)


func _back_rect() -> Rect2:
	var p: Rect2 = _panel()
	return Rect2(p.end.x - 94.0, p.position.y + 16.0, 76.0, 40.0)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	InputRouter.observe_device(event)
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			dismiss()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_click(mb.position)
		return
	if event is InputEventScreenTouch and event.pressed:
		_click((event as InputEventScreenTouch).position)
		return
	if event.is_echo() or event is InputEventMouseMotion or event is InputEventScreenDrag:
		return
	if event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if m.axis != JOY_AXIS_LEFT_Y:
			return
		if absf(m.axis_value) < 0.28:
			_stick = false
			return
		if _stick or absf(m.axis_value) < 0.58:
			return
		_stick = true
		choice = posmod(choice + (1 if m.axis_value > 0.0 else -1), MetaUpgrades.UPGRADE_IDS.size())
		Feedback.play(self,_row_rect(choice),&"ui_hover")
		queue_redraw()
		return
	if not event.is_pressed():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or (event is InputEventJoypadButton and event.is_action_pressed(&"dash")):
		dismiss()
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
		try_buy(choice)
	elif event.is_action_pressed(&"move_down"):
		choice = posmod(choice + 1, MetaUpgrades.UPGRADE_IDS.size())
		Feedback.play(self,_row_rect(choice),&"ui_hover")
		queue_redraw()
	elif event.is_action_pressed(&"move_up"):
		choice = posmod(choice - 1, MetaUpgrades.UPGRADE_IDS.size())
		Feedback.play(self,_row_rect(choice),&"ui_hover")
		queue_redraw()
	elif event is InputEventKey:
		var k: int = (event as InputEventKey).physical_keycode - KEY_1
		if k >= 0 and k < MetaUpgrades.UPGRADE_IDS.size():
			choice = k
			try_buy(k)


func _click(at: Vector2) -> void:
	if _back_rect().has_point(at) or not _panel().has_point(at):
		dismiss()
		return
	for i: int in MetaUpgrades.UPGRADE_IDS.size():
		if _row_rect(i).has_point(at):
			if choice == i:
				try_buy(i)
			else:
				choice = i
				Feedback.play(self,_row_rect(i),&"ui_hover")
				queue_redraw()
			return


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#060a19c2"))
	var p: Rect2 = _panel()
	var font: Font = UiType.font()
	var disp: Font = UiType.display_font()
	var crystals: int = int(meta.get("soul_crystals", 0))
	draw_rect(p, Color("#111727fa"))
	draw_rect(p, Color("#926e55"), false, 2.0)
	draw_rect(p.grow(-6.0), Color("#624842"), false, 1.0)
	draw_string(font, p.position + Vector2(32.0, 34.0), "往生堂前厅 / 永久成长", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)
	draw_string(disp, p.position + Vector2(32.0, 74.0), "往生魂炉", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, PAPER)
	draw_texture_rect(Decor.prop(&"crystal"), Rect2(p.end.x - 284.0, p.position.y + 42.0, 28.0, 28.0), false)
	draw_string(disp, Vector2(p.end.x - 250.0, p.position.y + 66.0), "持有 %d 魂晶" % crystals, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, JADE)
	var back: Rect2 = _back_rect()
	draw_rect(back, Color("#242a3d"))
	draw_rect(back, Color(SMOKE, 0.5), false, 1.0)
	_center("返回", back.get_center() + Vector2(0, 5), 15, SMOKE)

	for i: int in MetaUpgrades.UPGRADE_IDS.size():
		var id: StringName = MetaUpgrades.UPGRADE_IDS[i]
		var r: Rect2 = _row_rect(i)
		var lv: int = MetaUpgrades.current_level(meta, id)
		var cap: int = MetaUpgrades.max_level(id)
		var cost: int = MetaUpgrades.next_cost(meta, id)
		var maxed: bool = cost < 0
		var afford: bool = not maxed and crystals >= cost
		var sel: bool = i == choice
		draw_rect(r, Color("#362332") if sel else Color("#1c2234"))
		var accent: Color = JADE if afford else (GOLD if maxed else Color("#6e7386"))
		draw_rect(r, accent if sel else Color(accent, 0.35), false, 2.0 if sel else 1.0)
		draw_rect(Rect2(r.position, Vector2(4.0, r.size.y)), accent)
		draw_string(disp, r.position + Vector2(18.0, 28.0), MetaUpgrades.upgrade_name(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PAPER)
		# Level pips
		for pi: int in cap:
			var pip := Rect2(r.position.x + 178.0 + float(pi) * 16.0, r.position.y + 14.0, 11.0, 11.0)
			draw_rect(pip, GOLD if pi < lv else Color("#2f354a"))
			draw_rect(pip, Color("#8f6f54"), false, 1.0)
		var cur_lbl: String = MetaUpgrades.value_label(id, lv)
		var eff_str: String = cur_lbl + ("  （已满级）" if maxed else ("  →  " + MetaUpgrades.value_label(id, lv + 1)))
		draw_string(font, r.position + Vector2(262.0, 26.0), eff_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GOLD if maxed else JADE)
		var price_str: String = "已满级" if maxed else ("%d 魂晶" % cost)
		var pw: float = font.get_string_size(price_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(font, Vector2(r.end.x - 18.0 - pw, r.position.y + 28.0), price_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, JADE if afford else (GOLD if maxed else RED))
		draw_string(font, r.position + Vector2(18.0, 52.0), MetaUpgrades.upgrade_desc(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, SMOKE)

	var foot_col: Color = JADE if last_error == OK else RED
	draw_string(font, Vector2(p.position.x + 32.0, p.end.y - 44.0), status_message, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, foot_col)
	var hint := "轻触选择，再次轻触确认   ·   满级累计 %d 魂晶" if InputRouter.touch_prompts() else "↑↓ 选择   Enter / F 确认锻造   1–5 快速锻造   Esc 返回   ·   满级累计 %d 魂晶"
	draw_string(font, Vector2(p.position.x + 32.0,p.end.y - 18.0),hint % MetaUpgrades.total_max_cost(),HORIZONTAL_ALIGNMENT_LEFT,-1,14,SMOKE)


func _center(text: String, at: Vector2, px: int, col: Color) -> void:
	var w: float = UiType.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(UiType.font(), (at - Vector2(w * 0.5, 0.0)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
