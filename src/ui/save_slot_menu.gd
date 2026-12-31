extends Control
## Dedicated 3-Slot Save Management Panel (存档管理).
## Read-only preview across slots 1-3, slot switching, and 2-step delete
## confirmation (defaults to Cancel, never touches settings.cfg or other slots,
## strictly locks future-version slots).

signal closed(selected_slot: int)

const Gen = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const UiType = preload("res://src/ui/ui_type.gd")
const Feedback = preload("res://src/ui/ui_feedback.gd")

const PAPER := Color("#fff0d1")
const GOLD := Color("#f0bb78")
const JADE := Color("#99e3ce")
const SMOKE := Color("#bdc2ce")
const RED := Color("#ff8879")

var active_slot: int = 1
var focus_slot: int = 1
var confirming_delete: bool = false
var delete_choice: int = 0 # 0 = Cancel (SAFE DEFAULT!), 1 = Confirm Delete
var status_message: String = ""
var _summaries: Array[Dictionary] = []
var _stick: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	hide()


func open_for_slot(current_slot: int) -> void:
	active_slot = clampi(current_slot, 1, 3)
	focus_slot = active_slot
	confirming_delete = false
	delete_choice = 0
	status_message = "仅读取槽位摘要，不会修改任何存档或设置。"
	_refresh_summaries()
	InputRouter.clear()
	show()
	get_tree().paused = true
	queue_redraw()


func dismiss() -> void:
	Feedback.play(self,_back_rect(),&"ui_cancel")
	confirming_delete = false
	delete_choice = 0
	hide()
	get_tree().paused = false
	InputRouter.clear()
	closed.emit(active_slot)


func _refresh_summaries() -> void:
	_summaries.clear()
	for s: int in [1, 2, 3]:
		var st: StringName = SaveManager.slot_state(s)
		var meta: Dictionary = SaveManager.peek_meta(s)
		var run_d: Dictionary = SaveManager.peek_run(s) if st == &"playable" else {}
		var stats: Dictionary = meta.get("lifetime_stats", {})
		var loc: String = "空断点"
		if st == &"future":
			loc = "新版存档（只读锁定）"
		elif st == &"corrupted":
			loc = "存在损坏层（请返回标题走单层恢复）"
		elif not run_d.is_empty():
			if run_d.get("mode") == Run.MODE:
				var ex: Variant = run_d.get("extras")
				if ex is Dictionary and String((ex as Dictionary).get("pending_settlement", "")) == "victory":
					loc = "待结算 · 无妄煞影已斩"
				elif ex is Dictionary and String((ex as Dictionary).get("pending_settlement", "")) == "defeat":
					loc = "待结算 · 血月终战"
				elif ex is Dictionary and String((ex as Dictionary).get("stage", "dungeon")) == "boss_arena":
					loc = "无妄煞影 · 血月竞技场"
				else:
					var rm: Dictionary = run_d.get("room_map", {})
					var rid: String = String(run_d.get("room_id", "r0"))
					var rkind: String = String((rm.get(rid, {}) as Dictionary).get("kind", "START"))
					loc = "无妄坡 · " + Gen.NAMES.get(rkind, rid)
			else:
				loc = "练功庭院"
		_summaries.append({
			"slot": s,
			"state": st,
			"clears": int(stats.get("clears", 0)),
			"highest_heat": int(meta.get("highest_heat", 0)),
			"outfits": (meta.get("unlocked_outfits", []) as Array).size(),
			"achievements": Achievements.unlocked_count(meta),
			"crystals": int(meta.get("soul_crystals", 0)),
			"lore": (meta.get("discovered_lore", []) as Array).size(),
			"location": loc,
			"has_any": SaveManager.has_layer_files(s, SaveManager.META) or SaveManager.has_layer_files(s, SaveManager.RUN),
		})


func select_focused_slot() -> void:
	Feedback.play(self,_use_btn_rect(focus_slot-1),&"ui_slot")
	active_slot = focus_slot
	AchievementService.set_active_slot(active_slot)
	status_message = "已切换至存档槽 %d。" % active_slot
	queue_redraw()


func request_delete(slot: int) -> bool:
	focus_slot = clampi(slot, 1, 3)
	Feedback.play(self,_del_btn_rect(focus_slot-1))
	var sum: Dictionary = _summaries[focus_slot - 1]
	if sum.state == &"future":
		status_message = "槽位 %d 含新版存档，已只读锁定，禁止删除。" % focus_slot
		queue_redraw()
		return false
	if sum.state == &"corrupted":
		status_message = "槽位 %d 含损坏层，请切至此槽位后在标题页走单层保护恢复。" % focus_slot
		queue_redraw()
		return false
	if not bool(sum.has_any):
		status_message = "槽位 %d 目前为空，无需删除。" % focus_slot
		queue_redraw()
		return false
	confirming_delete = true
	delete_choice = 0 # Always defaults to Cancel!
	queue_redraw()
	return true


func confirm_delete_action() -> Error:
	if not confirming_delete:
		return ERR_INVALID_PARAMETER
	Feedback.play(self,_confirm_btn_rect(delete_choice),&"ui_cancel" if delete_choice == 0 else &"ui_confirm")
	if delete_choice != 1:
		confirming_delete = false
		status_message = "已取消删除，槽位 %d 原样保留。" % focus_slot
		queue_redraw()
		return OK
	var err: Error = SaveManager.delete_slot(focus_slot)
	confirming_delete = false
	delete_choice = 0
	if err == OK:
		if active_slot == focus_slot:
			AchievementService.clear_queue()
		status_message = "已清空槽位 %d 的存档文件（其他槽位与全局设置未受影响）。" % focus_slot
	else:
		status_message = "删除槽位 %d 失败（%s）。" % [focus_slot, error_string(err)]
	_refresh_summaries()
	queue_redraw()
	return err


func _panel() -> Rect2:
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var w: float = minf(880.0, safe.size.x - 48.0)
	var h: float = minf(560.0, safe.size.y - 36.0)
	return Rect2((safe.get_center() - Vector2(w, h) * 0.5).round(), Vector2(w, h))


func _slot_rect(idx: int) -> Rect2:
	var p: Rect2 = _panel()
	return Rect2(p.position.x + 28.0, p.position.y + 102.0 + float(idx) * 124.0, p.size.x - 56.0, 112.0)


func _use_btn_rect(idx: int) -> Rect2:
	var r: Rect2 = _slot_rect(idx)
	return Rect2(r.end.x - 246.0, r.position.y + 36.0, 110.0, 38.0)


func _del_btn_rect(idx: int) -> Rect2:
	var r: Rect2 = _slot_rect(idx)
	return Rect2(r.end.x - 124.0, r.position.y + 36.0, 108.0, 38.0)


func _back_rect() -> Rect2:
	var p: Rect2 = _panel()
	return Rect2(p.end.x - 94.0, p.position.y + 14.0, 76.0, 38.0)


func _confirm_box() -> Rect2:
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var w: float = minf(540.0, safe.size.x - 48.0)
	return Rect2((safe.get_center() - Vector2(w, 250.0) * 0.5).round(), Vector2(w, 250.0))


func _confirm_btn_rect(idx: int) -> Rect2:
	var b: Rect2 = _confirm_box()
	var bw: float = (b.size.x - 60.0) * 0.5
	return Rect2(b.position.x + 22.0 + float(idx) * (bw + 16.0), b.end.y - 62.0, bw, 42.0)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	InputRouter.observe_device(event)
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if confirming_delete:
				Feedback.play(self,_confirm_btn_rect(0),&"ui_cancel")
				confirming_delete = false
				queue_redraw()
			else:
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
		if absf(m.axis_value) < 0.28:
			_stick = false
			return
		if _stick or absf(m.axis_value) < 0.58:
			return
		_stick = true
		if confirming_delete and m.axis == JOY_AXIS_LEFT_X:
			delete_choice = 1 - delete_choice
			Feedback.play(self,_confirm_btn_rect(delete_choice),&"ui_hover")
			queue_redraw()
		elif not confirming_delete and m.axis == JOY_AXIS_LEFT_Y:
			focus_slot = 1 + posmod(focus_slot - 1 + (1 if m.axis_value > 0.0 else -1), 3)
			Feedback.play(self,_slot_rect(focus_slot-1),&"ui_hover")
			queue_redraw()
		return
	if not event.is_pressed():
		return
	if confirming_delete:
		if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or (event is InputEventJoypadButton and event.is_action_pressed(&"dash")):
			Feedback.play(self,_confirm_btn_rect(0),&"ui_cancel")
			confirming_delete = false
			delete_choice = 0
			status_message = "已取消删除，槽位 %d 原样保留。" % focus_slot
			queue_redraw()
		elif event.is_action_pressed(&"move_left") or event.is_action_pressed(&"move_right"):
			delete_choice = 1 - delete_choice
			Feedback.play(self,_confirm_btn_rect(delete_choice),&"ui_hover")
			queue_redraw()
		elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
			confirm_delete_action()
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or (event is InputEventJoypadButton and event.is_action_pressed(&"dash")):
		dismiss()
	elif event.is_action_pressed(&"move_down"):
		focus_slot = 1 + posmod(focus_slot, 3)
		Feedback.play(self,_slot_rect(focus_slot-1),&"ui_hover")
		queue_redraw()
	elif event.is_action_pressed(&"move_up"):
		focus_slot = 1 + posmod(focus_slot - 2, 3)
		Feedback.play(self,_slot_rect(focus_slot-1),&"ui_hover")
		queue_redraw()
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
		select_focused_slot()
	elif event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_DELETE:
		request_delete(focus_slot)


func _click(at: Vector2) -> void:
	if confirming_delete:
		if _confirm_btn_rect(0).has_point(at) or not _confirm_box().has_point(at):
			delete_choice = 0
			confirm_delete_action()
		elif _confirm_btn_rect(1).has_point(at):
			delete_choice = 1
			confirm_delete_action()
		return
	if _back_rect().has_point(at) or not _panel().has_point(at):
		dismiss()
		return
	for i: int in 3:
		if _del_btn_rect(i).has_point(at):
			request_delete(i + 1)
			return
		if _use_btn_rect(i).has_point(at) or _slot_rect(i).has_point(at):
			focus_slot = i + 1
			select_focused_slot()
			return


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#060a19c8"))
	var p: Rect2 = _panel()
	var font: Font = UiType.font()
	var disp: Font = UiType.display_font()
	draw_rect(p, Color("#111727fa"))
	draw_rect(p, Color("#926e55"), false, 2.0)
	draw_rect(p.grow(-6.0), Color("#624842"), false, 1.0)
	draw_string(font, p.position + Vector2(28.0, 32.0), "三槽独立存档 / 当前激活槽位 %d" % active_slot, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD)
	draw_string(disp, p.position + Vector2(28.0, 70.0), "存档管理", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, PAPER)
	var back: Rect2 = _back_rect()
	draw_rect(back, Color("#242a3d"))
	draw_rect(back, Color(SMOKE, 0.5), false, 1.0)
	_center("返回", back.get_center() + Vector2(0, 5), 15, SMOKE)

	for i: int in _summaries.size():
		var s: Dictionary = _summaries[i]
		var r: Rect2 = _slot_rect(i)
		var slot_num: int = int(s.slot)
		var focused: bool = slot_num == focus_slot
		var is_active: bool = slot_num == active_slot
		var st: StringName = s.state
		draw_rect(r, Color("#332231") if focused else Color("#1b2133"))
		draw_rect(r, GOLD if focused else Color("#4a5064", 0.55), false, 2.0 if focused else 1.0)
		draw_rect(Rect2(r.position, Vector2(5.0, r.size.y)), JADE if is_active else (RED if st in [&"future", &"corrupted"] else GOLD))
		var title_s: String = "存档槽 %d" % slot_num + ("  （当前）" if is_active else "")
		draw_string(disp, r.position + Vector2(18.0, 30.0), title_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, JADE if is_active else PAPER)
		var stat_s: String = "通关 %d 次   ·   最高 %d 劫   ·   装束 %d/8   ·   成就 %d/18   ·   魂晶 %d" % [
			int(s.clears), int(s.highest_heat), int(s.outfits), int(s.achievements), int(s.crystals)
		]
		draw_string(font, r.position + Vector2(18.0, 62.0), stat_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PAPER)
		draw_string(font, r.position + Vector2(18.0, 90.0), "断点状态：" + String(s.location), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, RED if st in [&"future", &"corrupted"] else GOLD)
		var ub: Rect2 = _use_btn_rect(i)
		draw_rect(ub, Color("#24393b") if is_active else Color("#242b3f"))
		draw_rect(ub, JADE if is_active else Color(GOLD, 0.55), false, 1.0)
		_center("当前槽位" if is_active else "切换使用", ub.get_center() + Vector2(0, 5), 14, JADE if is_active else PAPER)
		var db: Rect2 = _del_btn_rect(i)
		var can_del: bool = bool(s.has_any) and st not in [&"future", &"corrupted"]
		draw_rect(db, Color("#3a1c24") if can_del else Color("#1f222e"))
		draw_rect(db, RED if can_del else Color(SMOKE, 0.3), false, 1.0)
		_center("新版锁定" if st == &"future" else "删除此槽", db.get_center() + Vector2(0, 5), 14, RED if can_del else SMOKE)

	draw_string(font, Vector2(p.position.x + 28.0, p.end.y - 42.0), status_message, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD)
	var hint := "轻触槽位切换使用   ·   删除需要二次确认" if InputRouter.touch_prompts() else "↑↓ 选槽   Enter 切换使用   Delete 删除（需二次确认）   Esc 返回"
	draw_string(font, Vector2(p.position.x + 28.0, p.end.y - 18.0),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,14,SMOKE)

	if confirming_delete:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#050712c4"))
		var b: Rect2 = _confirm_box()
		var s: Dictionary = _summaries[focus_slot - 1]
		draw_rect(b, Color("#1a1424fc"))
		draw_rect(b, RED, false, 2.0)
		_center("确认删除存档槽 %d？" % focus_slot, Vector2(b.get_center().x, b.position.y + 44.0), 22, RED, true)
		_center("将永久清除槽位 %d 的全部永久与局内文件（含备份）：" % focus_slot, Vector2(b.get_center().x, b.position.y + 82.0), 14, PAPER)
		_center("通关 %d 次 · 魂晶 %d · 装束 %d/8 · 成就 %d/18" % [int(s.clears), int(s.crystals), int(s.outfits), int(s.achievements)], Vector2(b.get_center().x, b.position.y + 110.0), 15, GOLD)
		_center("此操作不可撤销；其他槽位与全局设置不受影响。", Vector2(b.get_center().x, b.position.y + 140.0), 13, SMOKE)
		for ci: int in 2:
			var br: Rect2 = _confirm_btn_rect(ci)
			var sel: bool = ci == delete_choice
			draw_rect(br, Color("#293242") if ci == 0 else Color("#4a1b24"))
			draw_rect(br, (JADE if ci == 0 else RED) if sel else Color(SMOKE, 0.4), false, 2.0 if sel else 1.0)
			_center("取消（默认）" if ci == 0 else "永久删除槽 %d" % focus_slot, br.get_center() + Vector2(0, 6), 15, JADE if ci == 0 else RED)


func _center(text: String, at: Vector2, px: int, col: Color, display: bool = false) -> void:
	var f: Font = UiType.display_font() if display else UiType.font()
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(f, (at - Vector2(w * 0.5, 0.0)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
