extends Control
## Dedicated Settings Panel (系统设置) accessible from Title, Hub, Dungeon, and Boss Pause.
## Changes apply immediately and persist atomically to user://settings.cfg.

signal closed

const UiType = preload("res://src/ui/ui_type.gd")
const Feedback = preload("res://src/ui/ui_feedback.gd")

const PAPER := Color("#fff0d1")
const GOLD := Color("#f0bb78")
const JADE := Color("#99e3ce")
const SMOKE := Color("#bdc2ce")
const RED := Color("#ff8879")

const ROWS: Array[Dictionary] = [
	{"key": &"master_volume", "label": "主音量", "kind": "float", "step": 0.1, "min": 0.0, "max": 1.0},
	{"key": &"sfx_volume", "label": "音效音量", "kind": "float", "step": 0.1, "min": 0.0, "max": 1.0},
	{"key": &"bgm_volume", "label": "音乐音量", "kind": "float", "step": 0.1, "min": 0.0, "max": 1.0},
	{"key": &"combat_bubbles", "label": "战斗气泡（与 B 键同步）", "kind": "bool"},
	{"key": &"touch_mode", "label": "触控按钮（F9 为临时预览）", "kind": "enum", "values": ["auto", "on", "off"], "labels": ["自动", "常开", "关闭"]},
	{"key": &"touch_scale", "label": "触控按钮缩放", "kind": "float", "step": 0.1, "min": 0.8, "max": 1.3},
	{"key": &"touch_opacity", "label": "触控透明度", "kind": "float", "step": 0.1, "min": 0.2, "max": 1.0},
	{"key": &"touch_preset", "label": "触控布局预设", "kind": "enum", "values": ["phone", "tablet"], "labels": ["手机紧凑", "平板宽屏"]},
	{"key": &"show_fps", "label": "显示帧率（FPS）", "kind": "bool"},
	{"key": &"reset_defaults", "label": "恢复默认设置", "kind": "action"},
	{"key": &"shake_scale", "label": "屏幕震动", "kind": "float", "step": 0.1, "min": 0.0, "max": 1.0},
	{"key": &"joystick_mode", "label": "左手摇杆模式", "kind": "enum", "values": ["fixed", "floating"], "labels": ["固定摇杆", "随手摇杆"]},
	{"key": &"camera_framing", "label": "镜头景别", "kind": "enum", "values": ["auto", "mobile_close", "standard"], "labels": ["自动", "手机近景", "标准远景"]},
]
# Rows are persistent control IDs. Navigation follows the visual order.
const ROW_ORDER: Array[int] = [0, 1, 2, 10, 3, 4, 5, 6, 7, 11, 12, 8, 9]

var choice: int = 0
var status_message: String = ""
var last_error: Error = OK
var _stick: bool = false
var _was_paused: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	hide()


func open_panel() -> void:
	SettingsManager.ensure_loaded()
	choice = 0
	last_error = OK
	status_message = "更改自动保存，三个存档槽共用。"
	_was_paused = get_tree().paused
	InputRouter.clear()
	show()
	get_tree().paused = true
	queue_redraw()


func dismiss() -> void:
	Feedback.play(self,_back_rect(),&"ui_cancel")
	hide()
	get_tree().paused = _was_paused
	InputRouter.clear()
	closed.emit()


func adjust(index: int, direction: int) -> Error:
	if index < 0 or index >= ROWS.size():
		return ERR_INVALID_PARAMETER
	var row: Dictionary = ROWS[index]
	var key: StringName = row.key
	var err: Error = OK
	var targets := _value_regions(index)
	var hit: Rect2 = targets.left_rect if direction < 0 else targets.right_rect
	Feedback.play(self, _row_rect(index) if row.kind == "action" else hit)
	match String(row.kind):
		"float":
			var cur: float = float(SettingsManager.get(key))
			var nxt: float = clampf(snappedf(cur + float(direction) * float(row.step), 0.01), float(row.min), float(row.max))
			err = SettingsManager.set_value(key, nxt)
		"bool":
			err = SettingsManager.set_value(key, not bool(SettingsManager.get(key)))
		"enum":
			var vals: Array = row.values
			var idx: int = vals.find(String(SettingsManager.get(key)))
			idx = posmod(idx + (1 if direction >= 0 else -1), vals.size())
			err = SettingsManager.set_value(key, vals[idx])
		"action":
			err = SettingsManager.reset_defaults()
			status_message = "已恢复默认设置。" if err == OK else ("恢复默认写入失败：%s" % error_string(err))
			last_error = err
			queue_redraw()
			return err
	last_error = err
	status_message = "已保存设置。" if err == OK else ("设置写入失败（%s），请检查磁盘权限。" % error_string(err))
	queue_redraw()
	return err


func value_text(index: int) -> String:
	var row: Dictionary = ROWS[index]
	var key: StringName = row.key
	match String(row.kind):
		"float":
			return "%d%%" % roundi(float(SettingsManager.get(key)) * 100.0)
		"bool":
			return "开启" if bool(SettingsManager.get(key)) else "关闭"
		"enum":
			var vals: Array = row.values
			var labs: Array = row.labels
			var idx: int = vals.find(String(SettingsManager.get(key)))
			return String(labs[maxi(0, idx)])
		_:
			return "确认重置"


func _panel() -> Rect2:
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var w: float = minf(810.0, safe.size.x - 48.0)
	var h: float = minf(790.0, safe.size.y - 24.0)
	return Rect2((safe.get_center() - Vector2(w, h) * 0.5).round(), Vector2(w, h))


func _row_rect(index: int) -> Rect2:
	var p: Rect2 = _panel()
	var top: float = p.position.y + 74.0
	var pitch: float = (p.size.y - 120.0) / float(ROWS.size())
	return Rect2(p.position.x + 28.0, top + float(ROW_ORDER.find(index)) * pitch, p.size.x - 56.0, pitch - 2.0)


func _move_choice(direction: int) -> void:
	choice = ROW_ORDER[posmod(ROW_ORDER.find(choice) + direction, ROW_ORDER.size())]
	Feedback.play(self,_row_rect(choice),&"ui_hover")
	queue_redraw()


func _back_rect() -> Rect2:
	var p: Rect2 = _panel()
	return Rect2(p.end.x - 126.0, p.position.y + 14.0, 98.0, 50.0)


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
		if m.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		if absf(m.axis_value) < 0.28:
			_stick = false
			return
		if _stick or absf(m.axis_value) < 0.58:
			return
		_stick = true
		if m.axis == JOY_AXIS_LEFT_Y:
			_move_choice(1 if m.axis_value > 0.0 else -1)
		else:
			adjust(choice, 1 if m.axis_value > 0.0 else -1)
		return
	if not event.is_pressed():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or (event is InputEventJoypadButton and event.is_action_pressed(&"dash")):
		dismiss()
	elif event.is_action_pressed(&"move_down"):
		_move_choice(1)
	elif event.is_action_pressed(&"move_up"):
		_move_choice(-1)
	elif event.is_action_pressed(&"move_left"):
		adjust(choice, -1)
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
		adjust(choice, 1)


func _value_regions(index: int) -> Dictionary:
	var r: Rect2 = _row_rect(index)
	var half := minf(110.0,r.size.x * 0.22)
	return {"left_rect": Rect2(r.end.x - 2.0*half,r.position.y,half,r.size.y),
		"right_rect": Rect2(r.end.x-half,r.position.y,half,r.size.y)}


func _click(at: Vector2) -> void:
	if _back_rect().has_point(at) or not _panel().has_point(at):
		dismiss()
		return
	for i: int in ROWS.size():
		var r: Rect2 = _row_rect(i)
		if r.has_point(at):
			choice = i
			if String(ROWS[i].kind) == "action":
				adjust(i, 1)
				return
			var reg: Dictionary = _value_regions(i)
			var dir: int = -1 if (reg.left_rect as Rect2).has_point(at) else 1
			adjust(i, dir)
			return


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#060a19c8"))
	var p: Rect2 = _panel()
	var font: Font = UiType.font()
	var disp: Font = UiType.display_font()
	draw_rect(p, Color("#111727fa"))
	draw_rect(p, Color("#926e55"), false, 2.0)
	draw_rect(p.grow(-6.0), Color("#624842"), false, 1.0)
	var touch := InputRouter.touch_prompts()
	draw_string(disp, p.position + Vector2(28,52), "系统设置", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, PAPER)
	draw_string(font, p.position + Vector2(190,48), "全局配置  ·  自动保存", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD)
	var back: Rect2 = _back_rect()
	draw_rect(back, Color("#242a3d"))
	draw_rect(back, Color(SMOKE, 0.5), false, 1.0)
	_center("返回", back.get_center() + Vector2(0, 6), 18, PAPER)

	for i: int in ROWS.size():
		var row: Dictionary = ROWS[i]
		var r: Rect2 = _row_rect(i)
		var sel: bool = i == choice
		var is_reset: bool = String(row.kind) == "action"
		var accent: Color = RED if is_reset else (GOLD if sel else JADE)
		draw_rect(r, Color("#362332") if sel else Color("#1c2234"))
		draw_rect(r, accent if sel else Color("#4a5064", 0.5), false, 1.5 if sel else 1.0)
		draw_rect(Rect2(r.position, Vector2(4.0, r.size.y)), accent)
		var cy: float = r.get_center().y + 6.0
		var caption := String(row.label).get_slice("（",0) if touch else String(row.label)
		draw_string(font, Vector2(r.position.x + 18.0, cy),caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)
		var reg: Dictionary = _value_regions(i)
		var center_x: float = reg.right_rect.position.x
		_center(value_text(i),Vector2(center_x,cy),18,RED if is_reset else JADE)
		if not is_reset:
			for side: int in [-1,1]:
				var mid := Vector2(center_x + side * 80.0,r.get_center().y)
				draw_rect(Rect2(mid-Vector2(26,16),Vector2(52,32)),Color(accent,0.10))
				draw_polyline(PackedVector2Array([mid+Vector2(-4*side,-7),mid+Vector2(4*side,0),
					mid+Vector2(-4*side,7)]),accent,2.5,true)

	draw_string(font, Vector2(p.position.x + 28.0, p.end.y - 21.0), status_message, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, JADE if last_error == OK else RED)
	var hint := "轻触左右箭头调整" if touch else "↑↓ 选择   ←→ / Enter 调整   Esc 返回"
	if InputRouter.active_device == &"gamepad":
		hint = "方向键调整    返回键关闭"
	draw_string(font, Vector2(p.end.x - 264,p.end.y-21), hint, HORIZONTAL_ALIGNMENT_RIGHT, 236, 14, SMOKE)


func _center(text: String, at: Vector2, px: int, col: Color) -> void:
	var w: float = UiType.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(UiType.font(), (at - Vector2(w * 0.5, 0.0)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
