extends Control
## One focus model for keyboard, controller, mouse and real multitouch.
## The overlay alone continues to receive input while the world is paused.

const Type = preload("res://src/ui/ui_type.gd")
const Feedback = preload("res://src/ui/ui_feedback.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Decor = preload("res://src/art/dungeon_art.gd")
const Bestiary = preload("res://src/art/night_bestiary.gd")
const FamilyArt = preload("res://src/art/tribe_slime_art.gd")
const Golem = preload("res://src/art/golem_art.gd")
const Atlas = preload("res://src/ui/dungeon_map.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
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
var _map_x: float = INF
var report: Run
var report_summary: Dictionary = {}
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
	report_summary = {}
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
	report_summary = {}
	lore_line = lore
	victory = won


func show_m3b_report(run: Run, won: bool, note: String, lore: String, summary: Dictionary) -> void:
	var bill: Dictionary = summary.get("bill", {})
	var total_crystals: int = int(bill.get("total", run.state.crystals))
	var heat_label: String = MetaUpgrades.HEAT_NAMES[clampi(run.heat, 0, MetaUpgrades.MAX_HEAT)]
	var heading: String = "无妄煞影已斩" if (won and run.boss_defeated) else ("无妄关已至" if won else "灯火暂歇")
	present(heading, "%s    /    夜行结算" % heat_label, note, [
		Option.new("回到往生堂前厅", "入账 +%d 魂晶（余额 %d → %d）" % [total_crystals, int(bill.get("before", 0)), int(bill.get("after", total_crystals))], Decor.prop(&"crystal"), JADE),
		Option.new("返回标题", "保存永久成长并回到主界面", null, GOLD),
	], false, false)
	report = run
	report_summary = summary.duplicate(true)
	lore_line = lore
	victory = won


func _score(plate: Rect2) -> void:
	if not report_summary.is_empty():
		_score_m3b(plate)
		return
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
	_roster(plate,false)
	draw_line(Vector2(left,y+382),Vector2(right,y+382),Color("#654448"))
	_center("碑文    " + lore_line,Vector2(x,y+416),17,PAPER)
	var shards: String = "幽冥魂晶   %d       基础  %d    +    精英  %d    +    宝库  %d" % [
		report.state.crystals,report.base_crystals(),report.elite_crystals,report.bonus_crystals]
	_center(shards,Vector2(x,y+452),20,JADE)
	_center(description,Vector2(x,y+489),16,tint)


func roster_box(plate: Rect2, index: int) -> Rect2:
	var stride := (plate.size.x-88.0)/float(Gen.MONSTERS.size())
	return Rect2(plate.position+Vector2(44+stride*index,244),Vector2(stride,67))


func _roster(plate: Rect2, compact: bool) -> void:
	for i: int in Gen.MONSTERS.size():
		var box := roster_box(plate,i)
		var x := box.get_center().x
		var y := box.position.y
		var count := report.defeated[i] if i<report.defeated.size() else 0
		var art: Texture2D
		match i+1:
			Gen.GUARD: art = Decor.asset(&"guard")
			Gen.WISP: art = Decor.asset(&"lantern_wisp")
			Gen.GOLEM: art = Golem.frame(0)
			Gen.TORCH_BRUTE,Gen.STONE_SLINGER,Gen.PYRO_SLIME,Gen.CRYO_SLIME: art = FamilyArt.frame(i+1,0)
			_: art = Bestiary.frame(i+1,0)
		var extent := art.get_size()
		var height := 34.0 if compact else 68.0
		extent *= minf((box.size.x-4)/extent.x,height/extent.y)
		var pos := Vector2(x-extent.x*.5,y+height-extent.y)
		draw_texture_rect(art,Rect2(pos.round(),extent.round()),false,Color.WHITE if count else Color(.67,.69,.78))
		_center(Gen.MONSTERS[i],Vector2(x,y+height+14),13 if compact else 15,SMOKE)
		_center("× %d"%count,Vector2(x,y+height+(31 if compact else 42)),15 if compact else 20,JADE if count else SMOKE)


func _score_m3b(plate: Rect2) -> void:
	var x: float = plate.get_center().x
	var y: float = plate.position.y
	var left: float = plate.position.x + 56.0
	var right: float = plate.end.x - 56.0
	var tint: Color = GOLD if victory else RED
	var badge := Vector2(left + 58.0, y + 162.0)
	_gem(badge, 56, Color(tint, 0.14))
	_gem(badge, 51, tint)
	_gem(badge, 49, Color("#392636"))
	_gem(badge, 42, Color("#201c2a"))
	_center(String(report_summary.get("rating", report.rating() if victory else "B")), badge + Vector2(0, 17), 48, tint, true)
	var honor: String = String(report_summary.get("title", ""))
	if not honor.is_empty():
		var h_tint: Color = Color("#ffe388") if bool(report_summary.get("no_hit_boss", false)) else tint
		_center("称号 · " + honor, Vector2(badge.x, y + 234.0), 15, h_tint, true)
	var breaks: int = int(report_summary.get("parry_breaks", 0))
	var values: Array[String] = [
		"%02d:%02d" % [int(report.elapsed) / 60, int(report.elapsed) % 60],
		"%d / %d" % [report.visits.size(), report.map.rooms.size()],
		str(report.state.best_streak),
		str(report.kills),
		"%d 次" % breaks if report.boss_defeated else ("无伤" if bool(report_summary.get("no_hit_boss", false)) else "%d 劫" % report.heat),
	]
	var captions: Array[String] = ["用时", "探索房间", "最高无伤连杀", "击败敌人", "煞影破防" if report.boss_defeated else "当前劫数"]
	for i: int in values.size():
		var pos := Vector2(lerpf(left + 144.0, right - 10.0, (i + 0.5) / float(values.size())), y + 158.0)
		_center(values[i], pos, 27, PAPER, true)
		_center(captions[i], pos + Vector2(0, 26), 14, SMOKE)
	if bool(report_summary.get("no_hit_boss", false)):
		_center("★ Boss 战零受击达成 · 获授金色称号「零伤赤蝶」 ★", Vector2(x + 52.0, y + 224.0), 15, Color("#ffe388"))
	draw_line(Vector2(left, y + 242.0), Vector2(right, y + 242.0), Color("#654448"))
	_roster(plate,true)
	var bill: Dictionary = report_summary.get("bill", {})
	var bill_parts := PackedStringArray([
		"基础 %d" % int(bill.get("base", 0)),
		"精英 %d" % int(bill.get("elite", 0)),
		"宝库 %d" % int(bill.get("vaults", 0)),
	])
	if int(bill.get("boss", 0)) > 0:
		bill_parts.append("煞影 %d" % int(bill.get("boss", 0)))
	if int(bill.get("heat_bonus", 0)) > 0:
		bill_parts.append("劫数加成 +%d (%.2f×)" % [int(bill.get("heat_bonus", 0)), float(bill.get("heat_mult", 1.0))])
	if int(bill.get("retained", 0)) > 0:
		bill_parts.append("遗财折算 +%d" % int(bill.get("retained", 0)))
	_center("幽冥魂晶入账  +%d   （%d → %d）" % [int(bill.get("total", 0)), int(bill.get("before", 0)), int(bill.get("after", 0))], Vector2(x, y + 337.0), 20, JADE, true)
	_center("  +  ".join(bill_parts), Vector2(x, y + 359.0), 15, PAPER)
	draw_line(Vector2(left, y + 370.0), Vector2(right, y + 370.0), Color("#654448"))
	var reward_lines := PackedStringArray()
	var unlocked_heat: int = int(report_summary.get("unlocked_heat", -1))
	if unlocked_heat > 0:
		reward_lines.append("解锁新难度：" + MetaUpgrades.HEAT_NAMES[clampi(unlocked_heat, 0, MetaUpgrades.MAX_HEAT)])
	var new_outfits: Array = report_summary.get("new_outfits", [])
	if not new_outfits.is_empty():
		var o_names := PackedStringArray()
		for oid: Variant in new_outfits:
			o_names.append(Outfits.get_outfit(StringName(oid)).display_name)
		reward_lines.append("新装束：" + "、".join(o_names))
	var new_achs: Array = report_summary.get("new_achievements", [])
	if not new_achs.is_empty():
		var a_names := PackedStringArray()
		for aid: Variant in new_achs:
			var ent := Achievements.get_entry(StringName(aid))
			if ent != null:
				a_names.append("「" + ent.title + "」")
		reward_lines.append("新成就：" + "、".join(a_names))
	if reward_lines.is_empty():
		reward_lines.append("碑文：" + lore_line)
	for ri: int in mini(3, reward_lines.size()):
		_center(reward_lines[ri], Vector2(x, y + 390.0 + float(ri) * 21.0), 16, GOLD if ri == 0 else PAPER)
	_center(description, Vector2(x, y + 458.0), 15, tint)


func atlas(expedition: Run, player_x: float = INF) -> void:
	_map_x = player_x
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


const _NO_LINE_START := "。，、！？：；）》」】…"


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
				if _NO_LINE_START.contains(ch) and current.length() >= 2:
					var carried: String = current[current.length() - 1]
					out.append(current.substr(0, current.length() - 1).strip_edges(false, true))
					current = carried + ch
				else:
					out.append(current.strip_edges(false, true))
					current = ch.strip_edges(true, false)
			else:
				current = candidate
		if not current.is_empty():
			out.append(current)
	return out


static func _compact_eyebrow(text: String) -> String:
	var parts: PackedStringArray = text.split("/")
	if parts.size() <= 1:
		return text.strip_edges()
	var cleaned := PackedStringArray()
	for p: String in parts:
		var s: String = p.strip_edges()
		if not s.is_empty():
			cleaned.append(s)
	return " / ".join(cleaned)


func _back_rect_for(panel: Rect2) -> Rect2:
	return Rect2(panel.end.x - 86.0, panel.position.y + 13.0, 72.0, 44.0)


func _header_layout(panel_width: float, panel_pos: Vector2 = Vector2.ZERO) -> Dictionary:
	var font: Font = Type.font()
	var back_box := Rect2(panel_pos.x + panel_width - 86.0, panel_pos.y + 13.0, 72.0, 44.0)
	var back_w: float = font.get_string_size("返回", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var back_text_rect := Rect2(back_box.get_center().x - back_w * 0.5, back_box.get_center().y - 11.0, back_w, 18.0)
	var left_limit: float = panel_pos.x + 20.0
	var right_limit: float = (back_box.position.x - 10.0) if allow_back else (panel_pos.x + panel_width - 20.0)
	var mid_x: float = panel_pos.x + panel_width * 0.5
	var empty_res: Dictionary = {
		"lines": PackedStringArray(),
		"rects": [] as Array[Rect2],
		"baselines": [] as Array[Vector2],
		"font_size": 15,
		"extra_h": 0.0,
		"mode": "empty",
		"back_rect": back_box,
		"back_text_rect": back_text_rect,
		"clearance_to_back_box": INF,
		"clearance_to_back_text": INF,
	}
	if eyebrow.is_empty():
		return empty_res
	var full_w: float = font.get_string_size(eyebrow, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	if mid_x - full_w * 0.5 >= left_limit and mid_x + full_w * 0.5 <= right_limit:
		var x0: float = roundf(mid_x - full_w * 0.5)
		var r0 := Rect2(x0, panel_pos.y + 25.0, full_w, 18.0)
		return {
			"lines": PackedStringArray([eyebrow]),
			"rects": [r0] as Array[Rect2],
			"baselines": [Vector2(x0, panel_pos.y + 40.0)] as Array[Vector2],
			"font_size": 15,
			"extra_h": 0.0,
			"mode": "centered",
			"back_rect": back_box,
			"back_text_rect": back_text_rect,
			"clearance_to_back_box": back_box.position.x - r0.end.x,
			"clearance_to_back_text": back_text_rect.position.x - r0.end.x,
		}
	var compact: String = _compact_eyebrow(eyebrow)
	var compact_w: float = font.get_string_size(compact, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	if mid_x - compact_w * 0.5 >= left_limit and mid_x + compact_w * 0.5 <= right_limit:
		var x1: float = roundf(mid_x - compact_w * 0.5)
		var r1 := Rect2(x1, panel_pos.y + 25.0, compact_w, 18.0)
		return {
			"lines": PackedStringArray([compact]),
			"rects": [r1] as Array[Rect2],
			"baselines": [Vector2(x1, panel_pos.y + 40.0)] as Array[Vector2],
			"font_size": 15,
			"extra_h": 0.0,
			"mode": "centered_compact",
			"back_rect": back_box,
			"back_text_rect": back_text_rect,
			"clearance_to_back_box": back_box.position.x - r1.end.x,
			"clearance_to_back_text": back_text_rect.position.x - r1.end.x,
		}
	var avail: float = maxf(96.0, right_limit - left_limit)
	for px: int in [15, 14]:
		var cw: float = font.get_string_size(compact, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if cw <= avail:
			var lx: float = roundf(left_limit)
			var rl := Rect2(lx, panel_pos.y + 25.0, cw, float(px) + 3.0)
			return {
				"lines": PackedStringArray([compact]),
				"rects": [rl] as Array[Rect2],
				"baselines": [Vector2(lx, panel_pos.y + 40.0)] as Array[Vector2],
				"font_size": px,
				"extra_h": 0.0,
				"mode": "left_compact",
				"back_rect": back_box,
				"back_text_rect": back_text_rect,
				"clearance_to_back_box": back_box.position.x - rl.end.x,
				"clearance_to_back_text": back_text_rect.position.x - rl.end.x,
			}
	# Multi-line wrap keeping slash-delimited currency/price phrases intact and legible (14px).
	var wrap_px: int = 14
	var segments: PackedStringArray = compact.split(" / ")
	var lines := PackedStringArray()
	var current: String = ""
	for seg: String in segments:
		var cand: String = seg if current.is_empty() else (current + " / " + seg)
		if not current.is_empty() and font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, wrap_px).x > avail:
			lines.append(current)
			current = seg
		else:
			current = cand
	if not current.is_empty():
		lines.append(current)
	var final_lines := PackedStringArray()
	for ln: String in lines:
		if font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, wrap_px).x > avail:
			final_lines.append_array(_wrapped_lines(ln, avail, wrap_px))
		else:
			final_lines.append(ln)
	var rects: Array[Rect2] = []
	var baselines: Array[Vector2] = []
	var max_end_x: float = left_limit
	for i: int in final_lines.size():
		var lw: float = font.get_string_size(final_lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, wrap_px).x
		var bx: float = roundf(left_limit)
		var by: float = panel_pos.y + 33.0 + 20.0 * float(i)
		var lr := Rect2(bx, by - float(wrap_px), lw, float(wrap_px) + 3.0)
		rects.append(lr)
		baselines.append(Vector2(bx, by))
		max_end_x = maxf(max_end_x, lr.end.x)
	return {
		"lines": final_lines,
		"rects": rects,
		"baselines": baselines,
		"font_size": wrap_px,
		"extra_h": 20.0 * float(maxi(0, final_lines.size() - 1)),
		"mode": "wrapped",
		"back_rect": back_box,
		"back_text_rect": back_text_rect,
		"clearance_to_back_box": back_box.position.x - max_end_x,
		"clearance_to_back_text": back_text_rect.position.x - max_end_x,
	}


func header_bounds() -> Dictionary:
	var plate: Rect2 = _panel()
	return _header_layout(plate.size.x, plate.position)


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
	var header_extra: float = float(_header_layout(width).extra_h)
	var lines: int = description_lines().size()
	var height: float = 576.0 if run_map != null else (493.0 + header_extra + 25.0 * float(maxi(0, lines - 2)) if cards else 240.0 + header_extra + _list_total_height(width) + 25.0 * float(maxi(0, lines - 1)))
	if report != null:
		height = (652.0 if not report_summary.is_empty() else 624.0) + header_extra
	var extent := Vector2(width, minf(height, safe.size.y - 38.0))
	return Rect2((safe.get_center() - extent * 0.5).round(), extent)


func _item_rect(i: int) -> Rect2:
	var panel := _panel()
	var header_extra: float = float(_header_layout(panel.size.x, panel.position).extra_h)
	if cards:
		var w: float = (panel.size.x - 80.0) / options.size()
		var top_y: float = 191.0 + header_extra + 25.0 * float(maxi(0, description_lines().size() - 2))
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
	return _back_rect_for(_panel())


func _choose(item: int) -> void:
	if item < 0:
		Feedback.play(self,_back_rect(),&"ui_cancel")
	else:
		Feedback.play(self,_item_rect(item))
	chosen.emit(item)


func _point(at: Vector2, pressed: bool) -> void:
	if allow_back and (_back_rect().has_point(at) or not _panel().has_point(at) or run_map != null):
		if pressed:
			_choose(-1)
		return
	for i: int in options.size():
		if options[i].enabled and _item_rect(i).has_point(at):
			if choice != i and not pressed:
				Feedback.play(self,_item_rect(i),&"ui_hover")
			choice = i
			queue_redraw()
			if pressed:
				_choose(i)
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
			_choose(-1)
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
		_choose(-1)
		return
	if run_map != null:
		if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump") or event.is_action_pressed(&"interact"):
			_choose(-1)
		return
	if event is InputEventKey:
		var key: int = (event as InputEventKey).physical_keycode - KEY_1
		if key >= 0 and key < options.size() and options[key].enabled:
			_choose(key)
			return
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"attack"):
		if choice < options.size() and options[choice].enabled:
			_choose(choice)
		return
	var step: int = 0
	if event.is_action_pressed(&"move_down") or event.is_action_pressed(&"move_right"):
		step = 1
	elif event.is_action_pressed(&"move_up") or event.is_action_pressed(&"move_left"):
		step = -1
	var previous := choice
	for i: int in options.size():
		choice = posmod(choice + step, options.size())
		if options[choice].enabled:
			break
	if previous != choice:
		Feedback.play(self,_item_rect(choice),&"ui_hover")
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
	var hdr: Dictionary = _header_layout(plate.size.x, plate.position)
	var header_extra: float = float(hdr.extra_h)
	var hdr_lines: PackedStringArray = hdr.lines
	var hdr_baselines: Array[Vector2] = hdr.baselines
	var hdr_px: int = int(hdr.font_size)
	for hi: int in hdr_lines.size():
		draw_string(Type.font(), hdr_baselines[hi], hdr_lines[hi], HORIZONTAL_ALIGNMENT_LEFT, -1, hdr_px, GOLD)
	var shift: float = -14 if emblem != null else 0
	var text_width := Type.display_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT,-1,37).x
	if emblem != null:
		draw_texture_rect(emblem, Rect2(mid + Vector2(-text_width*0.5-40, 47 + header_extra),Vector2(50,50)), false)
	_center(title, mid+Vector2(-shift,84 + header_extra),37,PAPER,true)
	_rule(mid+Vector2(0,105 + header_extra),minf(plate.size.x*0.36,295),GOLD)
	if allow_back:
		_center("返回",_back_rect().get_center()+Vector2(0,5),16,SMOKE)
	if run_map != null:
		var view := Rect2(plate.position+Vector2(48,129 + header_extra),Vector2(plate.size.x-96,plate.size.y-217 - header_extra))
		Atlas.paint(self, run_map, view, true, -1, _map_x)
		_center("金框  所在地    白点  长廊位置    碧勾  已清    红点  余敌    ？  未探索     ·     轻触或按地图键收起",Vector2(mid.x,plate.end.y-48),16,SMOKE)
		return
	if report:
		_score(plate)
	else:
		var lines: PackedStringArray = description_lines()
		for i: int in lines.size():
			_center(lines[i], mid + Vector2(0, 137 + header_extra + i * 25), 18, SMOKE)
	for i: int in options.size():
		_option(i)
	var hint: String = "方向键选择     1 – %d  或  F 确认" % options.size()
	if options.size() == 1:
		hint = "Enter  或  F 确认"
	if _pad:
		hint = ("方向键选择     " if options.size() > 1 else "") + InputRouter.confirm_button() + " 确认"
	elif InputRouter.touch_prompts():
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
