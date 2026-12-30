extends Control
## Dedicated Wardrobe Panel (妆奁衣柜) displaying all 8 Hu Tao outfits with
## live layered Hu Tao pose preview (idle / run / attack), animated ghost companion
## with outfit bow & accessory, 8-color palette swatches, ownership checks, and
## explicit Equip vs Cancel semantics.

signal closed(equipped_outfit: StringName)

const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Armory = preload("res://src/art/armory_art.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const UiType = preload("res://src/ui/ui_type.gd")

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
var _preview_root := Node2D.new()
var _body := Sprite2D.new()
var _layers: Array[Sprite2D] = []
var _ghost := Sprite2D.new()
var _pal_mat: ShaderMaterial
var _ghost_mat: ShaderMaterial
var _stick: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outfits = Outfits.all_outfits()
	add_child(_preview_root)
	_preview_root.add_child(_body)
	_preview_root.add_child(_ghost)
	_pal_mat = Pixel.palette_material(Outfits.DIRECTOR_COLORS)
	_ghost_mat = Pixel.palette_material(Outfits.DIRECTOR_COLORS)
	_ghost.material = _ghost_mat
	resized.connect(queue_redraw)
	hide()


func open_for_slot(slot: int) -> void:
	save_slot = slot
	meta = SaveManager.load_meta(slot)
	current_equipped = MetaUpgrades.formal_outfit_for_meta(meta)
	selected_idx = maxi(0, Outfits.ALL_IDS.find(current_equipped))
	pose_idx = 0
	status_message = ""
	_sync_preview_palette()
	InputRouter.clear()
	show()
	get_tree().paused = true
	queue_redraw()


func dismiss() -> void:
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
	pose_idx = (pose_idx + 1) % POSES.size()
	queue_redraw()


func _sync_preview_palette() -> void:
	var o: Outfits.Outfit = selected_outfit()
	Pixel.set_palette(_pal_mat, o.palette)
	Pixel.set_palette(_ghost_mat, o.palette)
	_ghost_mat.set_shader_parameter(&"slot_5", o.bow_color)
	_ghost_mat.set_shader_parameter(&"slot_1", o.bow_color.lightened(0.25))


func _panel() -> Rect2:
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var w: float = minf(1020.0, safe.size.x - 48.0)
	var h: float = minf(610.0, safe.size.y - 36.0)
	return Rect2((safe.get_center() - Vector2(w, h) * 0.5).round(), Vector2(w, h))


func _card_rect(index: int) -> Rect2:
	var p: Rect2 = _panel()
	var list_w: float = clampf(p.size.x * 0.52, 260.0, 520.0)
	var cols: int = 2 if list_w >= 390.0 else 1
	var col: int = index % cols
	var row: int = index / cols
	var cw: float = (list_w - 14.0 * float(cols - 1)) / float(cols)
	var ch: float = 96.0 if cols == 2 else 52.0
	var top_y: float = p.position.y + 104.0
	return Rect2(p.position.x + 28.0 + float(col) * (cw + 14.0), top_y + float(row) * (ch + 10.0), cw, ch)


func _equip_rect() -> Rect2:
	var p: Rect2 = _panel()
	var rx: float = p.position.x + clampf(p.size.x * 0.52, 260.0, 520.0) + 52.0
	var rw: float = p.end.x - rx - 28.0
	return Rect2(rx, p.end.y - 108.0, rw, 44.0)


func _pose_rect() -> Rect2:
	var eq: Rect2 = _equip_rect()
	return Rect2(eq.position.x, eq.position.y - 46.0, eq.size.x * 0.48, 36.0)


func _back_rect() -> Rect2:
	var p: Rect2 = _panel()
	return Rect2(p.end.x - 94.0, p.position.y + 16.0, 76.0, 40.0)


func _process(delta: float) -> void:
	if not visible:
		return
	var dt: float = delta / maxf(Engine.time_scale, 0.001)
	_clock += dt
	var p: Rect2 = _panel()
	var rx: float = p.position.x + clampf(p.size.x * 0.52, 260.0, 520.0) + 52.0
	var rw: float = p.end.x - rx - 28.0
	var pose: StringName = POSES[pose_idx]
	var clip := Pixel.player_clip(pose)
	var frame: int = clip.index_at(_clock) if clip != null else floori(_clock * 6.0) % maxi(1, Pixel.frame_count(pose))
	var encoded: bool = Pixel.apply_player_frame(_body, pose, frame, 1.0)
	Pixel.apply_weapon_layers(_body, clip, frame, _layers)
	_body.material = _pal_mat if encoded else null
	var draw_scale: float = 2.65 / maxf(_body.scale.x, 0.01) if clip != null else 3.5
	_preview_root.scale = Vector2.ONE * draw_scale
	_preview_root.position = Vector2(rx + rw * 0.5 + 8.0, p.position.y + 322.0).round()
	_ghost.texture = Pixel.ghost_frame(floori(_clock * 7.0))
	_ghost.position = Vector2(-34.0, -30.0 + sin(_clock * 3.0) * 2.0)
	_ghost.scale = Vector2.ONE * 0.62
	_ghost.flip_h = false
	queue_redraw()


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
	if _pose_rect().has_point(at):
		cycle_pose()
		return
	for i: int in _outfits.size():
		if _card_rect(i).has_point(at):
			if selected_idx == i:
				try_equip_selected()
			else:
				selected_idx = i
				status_message = ""
				_sync_preview_palette()
				queue_redraw()
			return


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#060a19c2"))
	var p: Rect2 = _panel()
	var font: Font = UiType.font()
	var disp: Font = UiType.display_font()
	draw_rect(p, Color("#111727fa"))
	draw_rect(p, Color("#926e55"), false, 2.0)
	draw_rect(p.grow(-6.0), Color("#624842"), false, 1.0)
	var owned_count: int = 0
	for o: Outfits.Outfit in _outfits:
		if is_owned(o.id):
			owned_count += 1
	draw_string(font, p.position + Vector2(28.0, 34.0), "往生堂前厅 / 妆奁衣柜 / 已藏 %d / %d" % [owned_count, _outfits.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)
	draw_string(disp, p.position + Vector2(28.0, 74.0), "堂主衣橱", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, PAPER)
	var back: Rect2 = _back_rect()
	draw_rect(back, Color("#242a3d"))
	draw_rect(back, Color(SMOKE, 0.5), false, 1.0)
	_center("返回", back.get_center() + Vector2(0, 5), 15, SMOKE)

	# Left grid of 8 outfits
	for i: int in _outfits.size():
		var o: Outfits.Outfit = _outfits[i]
		var r: Rect2 = _card_rect(i)
		var owned: bool = is_owned(o.id)
		var sel: bool = i == selected_idx
		var eq: bool = o.id == current_equipped
		draw_rect(r, Color("#352230") if sel else Color("#1c2234"))
		draw_rect(r, o.particle_color if sel else Color("#52586c", 0.55), false, 2.0 if sel else 1.0)
		draw_rect(Rect2(r.position, Vector2(4.0, r.size.y)), o.particle_color if owned else Color("#5c6070"))
		var tag: String = "已出战" if eq else ("已拥有" if owned else "未解锁")
		var tag_col: Color = JADE if eq else (GOLD if owned else SMOKE)
		draw_string(disp, r.position + Vector2(14.0, 28.0), o.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PAPER if owned else SMOKE)
		var tw: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2(r.end.x - 10.0 - tw, r.position.y + 24.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tag_col)
		if r.size.y >= 72.0:
			draw_string(font, r.position + Vector2(14.0, 50.0), o.subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(o.particle_color, 0.9) if owned else SMOKE)
			for si: int in 8:
				var sw := Rect2(r.position.x + 14.0 + float(si) * 18.0, r.position.y + 66.0, 14.0, 14.0)
				draw_rect(sw, o.palette[si])
				draw_rect(sw, Color("#0d101b"), false, 1.0)

	# Right live stage box
	var sel_o: Outfits.Outfit = selected_outfit()
	var rx: float = p.position.x + clampf(p.size.x * 0.52, 260.0, 520.0) + 52.0
	var rw: float = p.end.x - rx - 28.0
	var stage_box := Rect2(rx, p.position.y + 104.0, rw, 232.0)
	draw_rect(stage_box, Color("#171e31"))
	draw_rect(stage_box, Color(sel_o.particle_color, 0.55), false, 1.5)
	draw_string(disp, Vector2(rx, stage_box.end.y + 26.0), sel_o.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, sel_o.particle_color)
	draw_string(font, Vector2(rx, stage_box.end.y + 46.0), sel_o.subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER)
	# Unlock / rule description
	var rule_y: float = stage_box.end.y + 70.0
	var rule_text: String = ("已解锁 · " + sel_o.unlock_condition) if is_owned(sel_o.id) else ("解锁条件：" + sel_o.unlock_condition)
	var wrapped := _wrap(rule_text, rw - 8.0, 14)
	for li: int in mini(2, wrapped.size()):
		draw_string(font, Vector2(rx, rule_y + float(li) * 20.0), wrapped[li], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, JADE if is_owned(sel_o.id) else GOLD)
	# Pose button
	var pb: Rect2 = _pose_rect()
	draw_rect(pb, Color("#242b3f"))
	draw_rect(pb, Color(GOLD, 0.55), false, 1.0)
	_center("动作：%s (X)" % POSE_LABELS[pose_idx], pb.get_center() + Vector2(0, 5), 13, PAPER)
	# Equip button
	var eb: Rect2 = _equip_rect()
	var can_eq: bool = is_owned(sel_o.id) and sel_o.id != current_equipped
	draw_rect(eb, Color("#402532") if can_eq else Color("#232736"))
	draw_rect(eb, JADE if can_eq else Color(SMOKE, 0.45), false, 2.0 if can_eq else 1.0)
	var btn_label: String = "已穿着出战" if sel_o.id == current_equipped else ("换装出战 (Enter/F)" if is_owned(sel_o.id) else "尚未解锁（仅预览）")
	_center(btn_label, eb.get_center() + Vector2(0, 6), 17, PAPER if is_owned(sel_o.id) else SMOKE)
	if not status_message.is_empty():
		draw_string(font, Vector2(rx, p.end.y - 38.0), status_message, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, JADE if is_owned(sel_o.id) else RED)
	draw_string(font, Vector2(p.position.x + 28.0, p.end.y - 18.0), "方向键挑选    Enter/F 确认装备    X 切换展示动作    Esc 返回（取消预览）", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, SMOKE)


func _center(text: String, at: Vector2, px: int, col: Color) -> void:
	var w: float = UiType.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(UiType.font(), (at - Vector2(w * 0.5, 0.0)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


static func _wrap(text: String, max_w: float, px: int) -> PackedStringArray:
	var out := PackedStringArray()
	var font: Font = UiType.font()
	var cur: String = ""
	for i: int in text.length():
		var ch: String = text[i]
		if not cur.is_empty() and font.get_string_size(cur + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > max_w:
			out.append(cur)
			cur = ch
		else:
			cur += ch
	if not cur.is_empty():
		out.append(cur)
	return out
