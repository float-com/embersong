extends Control
## Dedicated Archive Wall Panel (成就与碑文壁) showing:
## Tab 0: 10 Visible Achievements (with live progress bars & rewards)
## Tab 1: 8 Hidden Achievements (silhouettes + clues before unlock; full detail after unlock)
## Tab 2: 3 Lore Poems & Permanent Titles (independent per save slot)

signal closed

const Achievements = preload("res://src/core/achievement_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const DungeonBuilder = preload("res://src/world/dungeon_builder.gd")
const UiType = preload("res://src/ui/ui_type.gd")
const Feedback = preload("res://src/ui/ui_feedback.gd")

const PAPER := Color("#fff0d1")
const GOLD := Color("#f0bb78")
const JADE := Color("#99e3ce")
const SMOKE := Color("#bdc2ce")
const TAB_LABELS: Array[String] = ["显性成就 (10)", "隐藏成就 (8)", "碑文与称号 (3)"]
const PAGE_SIZE: int = 5

var save_slot: int = 1
var meta: Dictionary = {}
var tab: int = 0
var page: int = 0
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
	tab = 0
	page = 0
	InputRouter.clear()
	show()
	get_tree().paused = true
	queue_redraw()


func dismiss() -> void:
	Feedback.play(self,_back_rect(),&"ui_cancel")
	hide()
	get_tree().paused = false
	InputRouter.clear()
	closed.emit()


func _items_for_tab() -> Array:
	if tab == 0:
		var out: Array = []
		for id: StringName in Achievements.VISIBLE_IDS:
			out.append(Achievements.get_entry(id))
		return out
	if tab == 1:
		var out: Array = []
		for id: StringName in Achievements.HIDDEN_IDS:
			out.append(Achievements.get_entry(id))
		return out
	return [&"moon_ferry", &"bamboo_guest", &"sea_lights"]


func _max_pages() -> int:
	return maxi(1, ceili(float(_items_for_tab().size()) / float(PAGE_SIZE)))


func _panel() -> Rect2:
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var w: float = minf(920.0, safe.size.x - 48.0)
	var h: float = minf(600.0, safe.size.y - 36.0)
	return Rect2((safe.get_center() - Vector2(w, h) * 0.5).round(), Vector2(w, h))


func _tab_rect(idx: int) -> Rect2:
	var p: Rect2 = _panel()
	var w: float = (p.size.x - 84.0) / 3.0
	return Rect2(p.position.x + 32.0 + float(idx) * (w + 10.0), p.position.y + 92.0, w, 34.0)


func _back_rect() -> Rect2:
	var p: Rect2 = _panel()
	return Rect2(p.end.x - 94.0, p.position.y + 16.0, 76.0, 40.0)


func _page_prev_rect() -> Rect2:
	var p: Rect2 = _panel()
	return Rect2(p.end.x - 214.0, p.end.y - 52.0, 82.0, 32.0)


func _page_next_rect() -> Rect2:
	var p: Rect2 = _panel()
	return Rect2(p.end.x - 114.0, p.end.y - 52.0, 82.0, 32.0)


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
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_turn_page(1)
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_turn_page(-1)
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
			_switch_tab(posmod(tab + (1 if m.axis_value > 0.0 else -1), 3))
		else:
			_turn_page(1 if m.axis_value > 0.0 else -1)
		return
	if not event.is_pressed():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or (event is InputEventJoypadButton and event.is_action_pressed(&"dash")):
		dismiss()
	elif event.is_action_pressed(&"move_right"):
		_switch_tab(posmod(tab + 1, 3))
	elif event.is_action_pressed(&"move_left"):
		_switch_tab(posmod(tab - 1, 3))
	elif event.is_action_pressed(&"move_down"):
		_turn_page(1)
	elif event.is_action_pressed(&"move_up"):
		_turn_page(-1)
	elif event is InputEventKey:
		var k: int = (event as InputEventKey).physical_keycode - KEY_1
		if k >= 0 and k < 3:
			_switch_tab(k)


func _switch_tab(t: int) -> void:
	tab = clampi(t, 0, 2)
	Feedback.play(self,_tab_rect(tab),&"ui_slot")
	page = 0
	queue_redraw()


func _turn_page(delta: int) -> void:
	Feedback.play(self,_page_prev_rect() if delta < 0 else _page_next_rect(),&"ui_hover")
	page = clampi(page + delta, 0, _max_pages() - 1)
	queue_redraw()


func _click(at: Vector2) -> void:
	if _back_rect().has_point(at) or not _panel().has_point(at):
		dismiss()
		return
	for i: int in 3:
		if _tab_rect(i).has_point(at):
			_switch_tab(i)
			return
	if _page_prev_rect().has_point(at):
		_turn_page(-1)
	elif _page_next_rect().has_point(at):
		_turn_page(1)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#060a19c2"))
	var p: Rect2 = _panel()
	var font: Font = UiType.font()
	var disp: Font = UiType.display_font()
	var unlocked_a: int = Achievements.unlocked_count(meta)
	var unlocked_o: int = (meta.get("unlocked_outfits", []) as Array).size()
	var lore: Array = meta.get("discovered_lore", [])
	draw_rect(p, Color("#111727fa"))
	draw_rect(p, Color("#926e55"), false, 2.0)
	draw_rect(p.grow(-6.0), Color("#624842"), false, 1.0)
	draw_string(font, p.position + Vector2(32.0, 34.0), "存档 %d / 成就 %d / 18   ·   装束 %d / 8   ·   碑文 %d / 3" % [save_slot, unlocked_a, unlocked_o, lore.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)
	draw_string(disp, p.position + Vector2(32.0, 72.0), "往生堂档案壁", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, PAPER)
	var back: Rect2 = _back_rect()
	draw_rect(back, Color("#242a3d"))
	draw_rect(back, Color(SMOKE, 0.5), false, 1.0)
	_center("返回", back.get_center() + Vector2(0, 5), 15, SMOKE)

	for i: int in 3:
		var tr: Rect2 = _tab_rect(i)
		var active: bool = i == tab
		draw_rect(tr, Color("#3a2333") if active else Color("#1c2234"))
		draw_rect(tr, GOLD if active else Color("#52586c", 0.5), false, 2.0 if active else 1.0)
		_center(TAB_LABELS[i], tr.get_center() + Vector2(0, 5), 15, GOLD if active else SMOKE)

	var items: Array = _items_for_tab()
	var start: int = page * PAGE_SIZE
	var finish: int = mini(items.size(), start + PAGE_SIZE)
	if tab < 2:
		for i: int in range(start, finish):
			var entry: Achievements.Entry = items[i]
			var row: int = i - start
			var r := Rect2(p.position.x + 32.0, p.position.y + 140.0 + float(row) * 76.0, p.size.x - 64.0, 68.0)
			var done: bool = Achievements.is_unlocked(meta, entry.id)
			var prog: int = Achievements.progress_for(meta, entry.id)
			draw_rect(r, Color("#262235") if done else Color("#181e2f"))
			draw_rect(r, GOLD if done else Color("#4a5064", 0.6), false, 1.5 if done else 1.0)
			draw_rect(Rect2(r.position, Vector2(4.0, r.size.y)), JADE if done else Color("#555a6e"))
			# Silhouette / unlocked diamond emblem
			var gx := Vector2(r.position.x + 28.0, r.get_center().y)
			draw_colored_polygon(PackedVector2Array([gx + Vector2(0, -10), gx + Vector2(10, 0), gx + Vector2(0, 10), gx + Vector2(-10, 0)]), GOLD if done else Color("#363b4e"))
			var show_secret: bool = entry.hidden and not done
			var name_str: String = "？？？" if show_secret else entry.title
			var desc_str: String = ("线索：" + entry.clue) if show_secret else entry.description
			draw_string(disp, r.position + Vector2(52.0, 28.0), name_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PAPER if done else SMOKE)
			draw_string(font, r.position + Vector2(52.0, 52.0), desc_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER if not show_secret else Color("#9aa2b8"))
			var right_str: String = "已达成" if done else ("%d / %d" % [prog, entry.target] if not show_secret else "隐藏成就")
			var rw: float = font.get_string_size(right_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(font, Vector2(r.end.x - 16.0 - rw, r.position.y + 26.0), right_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, JADE if done else GOLD)
			if not entry.reward_label.is_empty():
				var rew: String = ("奖励：" + entry.reward_label) if (done or not entry.hidden) else "隐藏奖励"
				var reww: float = font.get_string_size(rew, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				draw_string(font, Vector2(r.end.x - 16.0 - reww, r.position.y + 50.0), rew, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GOLD if done else SMOKE)
	else:
		# Lore poems & titles tab
		var titles: Array = meta.get("titles", [])
		var title_line: String = "已获永久称号：" + ("、".join(titles) if not titles.is_empty() else "尚未解锁（无伤击败无妄煞影可获「零伤赤蝶」）")
		draw_string(font, p.position + Vector2(32.0, 162.0), title_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GOLD if not titles.is_empty() else SMOKE)
		for i: int in items.size():
			var pid: StringName = items[i]
			var found: bool = lore.has(String(pid))
			var r := Rect2(p.position.x + 32.0, p.position.y + 182.0 + float(i) * 110.0, p.size.x - 64.0, 98.0)
			draw_rect(r, Color("#242034") if found else Color("#181e2f"))
			draw_rect(r, JADE if found else Color("#4a5064", 0.55), false, 1.5 if found else 1.0)
			var pname: String = "《" + DungeonBuilder.POEM_TITLES[pid] + "》" if found else "未拓印碑文"
			draw_string(disp, r.position + Vector2(18.0, 28.0), pname, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, GOLD if found else SMOKE)
			if found:
				var plines: PackedStringArray = DungeonBuilder.POEMS[pid].split("\n")
				for li: int in plines.size():
					draw_string(font, r.position + Vector2(18.0, 56.0 + float(li) * 22.0), plines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, PAPER)
			else:
				draw_string(font, r.position + Vector2(18.0, 58.0), "在无妄坡的望月渡、悬灯栈或海灯密室寻访打油诗碑即可收录。", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, SMOKE)

	# Pagination controls
	var pages: int = _max_pages()
	if pages > 1:
		var prev_r: Rect2 = _page_prev_rect()
		var next_r: Rect2 = _page_next_rect()
		draw_rect(prev_r, Color("#232a3e") if page > 0 else Color("#181d2b"))
		draw_rect(next_r, Color("#232a3e") if page < pages - 1 else Color("#181d2b"))
		_center("上一页", prev_r.get_center() + Vector2(0, 5), 13, PAPER if page > 0 else SMOKE)
		_center("下一页", next_r.get_center() + Vector2(0, 5), 13, PAPER if page < pages - 1 else SMOKE)
	var hint := "轻触页签切换   ·   第 %d / %d 页" if InputRouter.touch_prompts() else "←→ / 1–3 切页签    ↑↓ 翻页 (%d / %d)    Esc 返回"
	draw_string(font, Vector2(p.position.x + 32.0,p.end.y - 24.0),hint % [page+1,pages],HORIZONTAL_ALIGNMENT_LEFT,-1,14,SMOKE)


func _center(text: String, at: Vector2, px: int, col: Color) -> void:
	var w: float = UiType.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(UiType.font(), (at - Vector2(w * 0.5, 0.0)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
