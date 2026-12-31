extends Control
## Dedicated Wardrobe Panel (妆奁衣柜) displaying all 8 Hu Tao outfits with
## live layered Hu Tao pose preview (idle / run / attack), animated ghost companion
## with outfit bow & accessory, 8-color palette swatches, ownership checks, and
## explicit Equip vs Cancel semantics.

signal closed(equipped_outfit: StringName)

const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Preview = preload("res://src/art/outfit_preview.gd")
const Accessories = preload("res://src/art/outfit_accessories.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const UiType = preload("res://src/ui/ui_type.gd")
const Feedback = preload("res://src/ui/ui_feedback.gd")

const PAPER := Color("#fff0d1")
const GOLD := Color("#f0bb78")
const JADE := Color("#99e3ce")
const SMOKE := Color("#bdc2ce")
const RED := Color("#ff8879")
const POSES: Array[StringName] = [&"idle", &"run", &"attack_3"]
const POSE_LABELS: Array[String] = ["待机", "奔跑", "挥枪"]

var save_slot: int = 1
var meta: Dictionary = {}
var selected_idx: int = 0
var pose_idx: int = 0
var current_equipped: StringName = Outfits.DEFAULT_ID
var status_message: String = ""

var _clock: float = 0.0
var _outfits: Array[Outfits.Outfit] = []
var _preview_root := Preview.new()
var enhanced: bool = false
var _stick: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outfits = Outfits.all_outfits()
	add_child(_preview_root)
	resized.connect(queue_redraw)
	hide()


func open_for_slot(slot: int) -> void:
	save_slot = slot
	meta = SaveManager.load_meta(slot)
	current_equipped = MetaUpgrades.formal_outfit_for_meta(meta)
	selected_idx = maxi(0, Outfits.ALL_IDS.find(current_equipped))
	pose_idx = 0
	enhanced = false
	status_message = ""
	_sync_preview_palette()
	InputRouter.clear()
	show()
	get_tree().paused = true
	queue_redraw()


func dismiss() -> void:
	Feedback.play(self,_back_rect(),&"ui_cancel")
	hide()
	get_tree().paused = false
	InputRouter.clear()
	closed.emit(current_equipped)


func selected_outfit() -> Outfits.Outfit:
	return _outfits[clampi(selected_idx, 0, _outfits.size() - 1)]


func is_owned(id: StringName) -> bool:
	var unlocked: Array = meta.get("unlocked_outfits", [String(Outfits.DEFAULT_ID)])
	return unlocked.has(String(id))


func try_equip_selected() -> bool:
	Feedback.play(self,_equip_rect())
	var outfit: Outfits.Outfit = selected_outfit()
	if not is_owned(outfit.id):
		status_message = "尚未永久解锁该装束，仅可预览。"
		queue_redraw()
		return false
	if SaveManager.is_slot_protected(save_slot):
		status_message = "本槽位处于只读保护状态，无法保存装束。"
		queue_redraw()
		return false
	var latest: Dictionary = SaveManager.load_meta(save_slot).duplicate(true)
	latest["hub_outfit"] = String(outfit.id)
	latest["equipped_outfit"] = String(outfit.id)
	var err: Error = SaveManager.save_meta(save_slot, latest)
	if err != OK:
		status_message = "装束写入失败（%s），请重试。" % error_string(err)
		queue_redraw()
		return false
	meta = latest
	current_equipped = outfit.id
	status_message = "已换上「%s」，将随本次出发进入无妄坡。" % outfit.display_name
	SfxSynth.play(&"hub_wardrobe")
	queue_redraw()
	return true


func cycle_pose() -> void:
	Feedback.play(self,_pose_rect())
	pose_idx = (pose_idx + 1) % POSES.size()
	_clock = 0.48 if enhanced else 0.0
	_update_preview()


func _sync_preview_palette() -> void:
	_clock = 0.0
	_update_preview()


func _panel() -> Rect2:
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var span := Vector2(minf(1160, safe.size.x - 36), minf(660, safe.size.y - 24))
	return Rect2((safe.get_center() - span * 0.5).round(), span)


func _stage() -> Rect2:
	var p := _panel()
	var left := roundf(p.size.x * 0.47)
	return Rect2(p.position + Vector2(left, 87), Vector2(p.size.x - left - 26, p.size.y - 377))


func _card_rect(index: int) -> Rect2:
	var p := _panel()
	var span := Vector2(roundf((_stage().position.x - p.position.x - 62) * 0.5), floorf((p.size.y - 199) * 0.25))
	return Rect2(p.position + Vector2(26, 87) + Vector2(index % 2, index / 2) * (span + Vector2(10, 10)), span)


func _equip_rect() -> Rect2:
	var s := _stage()
	return Rect2(s.position.x, _panel().end.y - 103, s.size.x, 50)


func _pose_rect() -> Rect2:
	var eq := _equip_rect()
	return Rect2(eq.position - Vector2(0, 57), Vector2(floorf(eq.size.x * 0.5) - 5, 46))


func _dance_rect() -> Rect2:
	var r := _pose_rect()
	r.position.x = _equip_rect().end.x - r.size.x
	return r


func _back_rect() -> Rect2:
	var p := _panel()
	return Rect2(p.end.x - 108, p.position.y + 22, 82, 42)


func toggle_dance() -> void:
	Feedback.play(self,_dance_rect())
	enhanced = not enhanced
	_clock = 0
	_update_preview()


func _update_preview() -> void:
	var s := _stage()
	var pose: StringName = POSES[pose_idx]
	var seconds := _clock
	if enhanced and _clock < 0.48:
		pose = &"skill_e"
	elif enhanced:
		seconds -= 0.48
	_preview_root.position = Vector2(s.position.x + s.size.x * 0.735, s.end.y - 20).round()
	_preview_root.scale = Vector2.ONE * minf(s.size.x / 153.0, (s.size.y - 26) / 62.0)
	_preview_root.show_frame(selected_outfit().id, pose, seconds, enhanced)
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_clock += delta / maxf(Engine.time_scale, 0.001)
		_update_preview()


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
		if m.axis == JOY_AXIS_LEFT_X:
			_move_sel(1 if m.axis_value > 0.0 else -1)
		else:
			_move_sel(2 if m.axis_value > 0.0 else -2)
		return
	if not event.is_pressed():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or (event is InputEventJoypadButton and event.is_action_pressed(&"dash")):
		dismiss()
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
		try_equip_selected()
	elif event.is_action_pressed(&"skill"):
		toggle_dance()
	elif event.is_action_pressed(&"swap_weapons") or event.is_action_pressed(&"map"):
		cycle_pose()
	elif event.is_action_pressed(&"move_right"):
		_move_sel(1)
	elif event.is_action_pressed(&"move_left"):
		_move_sel(-1)
	elif event.is_action_pressed(&"move_down"):
		_move_sel(2)
	elif event.is_action_pressed(&"move_up"):
		_move_sel(-2)


func _move_sel(delta: int) -> void:
	selected_idx = posmod(selected_idx + delta, _outfits.size())
	Feedback.play(self,_card_rect(selected_idx),&"ui_hover")
	status_message = ""
	_sync_preview_palette()
	queue_redraw()


func _click(at: Vector2) -> void:
	if _back_rect().has_point(at) or not _panel().has_point(at):
		dismiss()
		return
	if _equip_rect().has_point(at):
		try_equip_selected()
		return
	if _dance_rect().has_point(at):
		toggle_dance()
		return
	if _pose_rect().has_point(at):
		cycle_pose()
		return
	for i: int in _outfits.size():
		if _card_rect(i).has_point(at):
			if selected_idx == i:
				try_equip_selected()
			else:
				selected_idx = i
				Feedback.play(self,_card_rect(i),&"ui_slot")
				status_message = ""
				_sync_preview_palette()
				queue_redraw()
			return


func _portrait(o: Outfits.Outfit, center: Vector2, radius: float, edge: Color) -> void:
	draw_circle(center, radius + 4, Color("#180f1d"))
	draw_arc(center, radius + 3, 0, TAU, 96, Color(edge, 0.67), 1.4, true)
	draw_arc(center, radius, 0, TAU, 96, GOLD, 1.5, true)
	var half := Vector2.ONE * roundf(radius * 256 / 228)
	draw_texture_rect(Pixel.portrait(o.portrait_id), Rect2(center - half, half * 2), false)


func _diamond(at: Vector2, radius: float, tone: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		at + Vector2.UP * radius, at + Vector2.RIGHT * radius,
		at + Vector2.DOWN * radius, at + Vector2.LEFT * radius]), tone)


func _card(index: int) -> void:
	var r := _card_rect(index)
	var outfit := _outfits[index]
	var active: bool = index == selected_idx
	var equipped: bool = outfit.id == current_equipped
	var owned := is_owned(outfit.id)
	var edge := outfit.particle_color
	var width := mini(36, floori(r.size.x * 0.15))
	draw_rect(r, Color("#211923").lerp(edge, 0.19 if active else 0.025))
	draw_rect(r, Color(edge, 1.0 if active else 0.18), false, 2.0 if active else 1.0)
	if active:
		draw_rect(r.grow(-5), Color(GOLD, 0.48), false, 1.0)
		_diamond(Vector2(r.position.x + 1, r.get_center().y), 6, GOLD)
	var origin := Vector2(r.position.x + width + 17, r.get_center().y).round()
	_portrait(outfit, origin, width, edge)
	var info := origin + Vector2(width + 16, 0)
	var label: String = "已穿着" if equipped else ("已收藏" if owned else "未解锁")
	var tone: Color = JADE if equipped else (GOLD if owned else SMOKE)
	draw_string(UiType.display_font(), info - Vector2(0, 12), outfit.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAPER)
	draw_string(UiType.font(), info + Vector2(0, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tone)
	for i: int in 8:
		draw_rect(Rect2(info + Vector2(i * 14, 25), Vector2(12, 6)), outfit.palette[i])


func _live_stage(outfit: Outfits.Outfit, tone: Color) -> void:
	var s := _stage()
	var center := s.get_center()
	var ink := Accessories.colors(outfit.id)
	var head := Vector2(s.position.x + s.size.x * 0.232, center.y).round()
	var stage := Vector2(_preview_root.position.x, center.y)
	var radius: float = floorf(minf(s.size.x * 0.19, s.size.y * 0.41))
	draw_rect(s, Color("#130f1b"))
	for i: int in range(20, 0, -1):
		var r: float = radius * 1.16 * i / 20
		draw_circle(stage, r, Color(ink[1], 0.035 if enhanced else 0.018))
		draw_circle(head, r, Color(ink[2], 0.025))
	draw_arc(stage, radius, -2.85, -0.15, 64, Color(tone, 0.44), 1.2, true)
	draw_arc(stage, radius - 6, 0.12, 2.8, 64, Color(tone, 0.21), 1, true)
	for i: int in 29:
		var u: float = fposmod(_clock * 0.09 + i * 0.27, 1.0)
		var at := s.position + Vector2(13 + (i * 83) % int(s.size.x - 26), s.size.y * (1.0 - u))
		_diamond(at, 1 + i % 3, Color(tone, 0.68 * sin(PI * u)))
	draw_rect(s, Color(tone, 0.42), false, 1.0)
	for side: int in [-1, 1]:
		var at := head + Vector2(0, side * (radius + 12))
		_diamond(at, 4, GOLD)
		draw_arc(head, radius + 8, side * PI * 0.5 - 1.31, side * PI * 0.5 + 1.31, 64, Color(GOLD, 0.63), 1.2, true)
	_portrait(outfit, head, radius, tone)
	draw_line(_preview_root.position + Vector2(-103, 1), _preview_root.position + Vector2(103, 1), Color(tone, 0.46), 1)
	var labels := Accessories.details(outfit.id)
	for i: int in 3:
		var x: float = s.position.x + s.size.x * [0.211, 0.585, 0.862][i]
		var tag: String = ["造型饰品", "刀光", "大招"][i]
		_center(tag, Vector2(x, s.end.y + 25), 14, tone)
		_center(labels[i], Vector2(x, s.end.y + 51), 17, PAPER)
		if i > 0:
			var border: float = s.position.x + s.size.x * (0.44 if i == 1 else 0.73)
			draw_line(Vector2(border, s.end.y + 14), Vector2(border, s.end.y + 53), Color(GOLD, 0.23))
	var owned := is_owned(outfit.id)
	var rule := ("已解锁   " if owned else "解锁条件   ") + outfit.unlock_condition
	_center(rule, Vector2(center.x, s.end.y + 91), 15, JADE if owned else GOLD)


func _button(r: Rect2, label: String, color: Color, highlighted: bool = false) -> void:
	draw_rect(r, Color("#261a25").lerp(color, 0.22 if highlighted else 0.04))
	draw_rect(r, Color(color, 0.9 if highlighted else 0.43), false, 1.5)
	if highlighted:
		_diamond(Vector2(r.position.x + 15, r.get_center().y), 4, GOLD)
		_diamond(Vector2(r.end.x - 15, r.get_center().y), 4, GOLD)
	_center(label, r.get_center() + Vector2(0, 6), 17, PAPER if highlighted else color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#06050edd"))
	var p := _panel()
	var o := selected_outfit()
	var tone := o.particle_color.lerp(PAPER, 0.33)
	var owned := is_owned(o.id)
	var equipped := o.id == current_equipped
	var count := 0
	for outfit: Outfits.Outfit in _outfits:
		if is_owned(outfit.id):
			count += 1
	draw_rect(p, Color("#17121bee"))
	draw_rect(p, Color("#997354"), false, 2)
	draw_rect(p.grow(-6), Color("#714438"), false, 1)
	for corner: Vector2 in [p.position, p.end, Vector2(p.position.x, p.end.y), Vector2(p.end.x, p.position.y)]:
		_diamond(corner, 6, GOLD)
	draw_string(UiType.display_font(), p.position + Vector2(26, 59), "堂主衣橱", HORIZONTAL_ALIGNMENT_LEFT, -1, 35, PAPER)
	draw_string(UiType.font(), p.position + Vector2(201, 54), "往生堂  ·  妆奁    已藏 %d / %d" % [count, _outfits.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD)
	for i: int in _outfits.size():
		_card(i)
	var title := Vector2(_stage().position.x, p.position.y + 57)
	draw_string(UiType.display_font(), title, o.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 31, tone)
	draw_string(UiType.font(), title + Vector2(181, -4), o.subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, PAPER)
	_button(_back_rect(), "返回", GOLD)
	_live_stage(o, tone)
	var touch := InputRouter.touch_prompts()
	_button(_pose_rect(), ("" if touch else "X   ")+"切换动作  ·  " + POSE_LABELS[pose_idx], GOLD)
	_button(_dance_rect(), ("" if touch else "E   ") + ("收起蝶舞" if enhanced else "试招  ·  彼岸蝶舞"), tone, enhanced)
	var label := "已穿着出战" if equipped else ("换装出战" if owned else "尚未解锁  ·  仅可预览")
	_button(_equip_rect(), label, JADE if owned else SMOKE, owned and not equipped)
	if not status_message.is_empty():
		_center(status_message, _equip_rect().get_center() + Vector2(0, 55), 14, JADE if owned else RED)
	var hint := "轻触装束预览，再次轻触换装" if touch else "方向键挑选     Enter / F 换装     Esc 返回"
	draw_string(UiType.font(), Vector2(p.position.x + 27, p.end.y - 39), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, SMOKE)


func _center(text: String, at: Vector2, px: int, col: Color) -> void:
	var w: float = UiType.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(UiType.font(), (at - Vector2(w * 0.5, 0.0)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
