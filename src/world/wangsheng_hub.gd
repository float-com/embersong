extends "res://src/world/night_stage.gd"
## Wangsheng Funeral Parlor Hub (往生堂前厅): walkable safe home base with 6
## distinct interactive stations, Weapon Rack, Wardrobe, Soul Furnace, Archive
## Wall, Wuwang Gate (Heat 0-2 departure), Training Courtyard side door, and
## the 25-second idle "slacking_director" hidden Easter egg.

signal expedition_requested(heat: int)
signal training_requested
signal title_requested
signal settings_requested

const HubArt = preload("res://src/art/hub_art.gd")
const Decor = preload("res://src/art/dungeon_art.gd")
const Armory = preload("res://src/art/armory_art.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const Menu = preload("res://src/ui/field_menu.gd")
const WardrobePanel = preload("res://src/ui/wardrobe_panel.gd")
const FurnacePanel = preload("res://src/ui/furnace_panel.gd")
const ArchivePanel = preload("res://src/ui/archive_panel.gd")
const UiType = preload("res://src/ui/ui_type.gd")

const HUB_WIDTH: float = 960.0
const FLOOR_Y: int = 240
const SLACK_SECONDS: float = 25.0


class Station extends RefCounted:
	var id: StringName
	var label: String
	var subtitle: String
	var at: Vector2
	var sprite: Sprite2D
	var glow: PointLight2D


@export_range(1, 3, 1) var save_slot: int = 1

var meta: Dictionary = {}
var stations: Array[Station] = []
var menu: Menu
var wardrobe: WardrobePanel
var furnace: FurnacePanel
var archive: ArchivePanel
var selected_weapons: Array[StringName] = Weapons.default_slots()
var selected_heat: int = 0
var random_weapon_enabled: bool = false
var idle_seconds: float = 0.0
var slacking_triggered: bool = false

var _mode: StringName = &""
var _rack_slot: int = 0
var _rack_pool: Array[StringName] = []
var _window_focused: bool = true
var _touch_enabled: bool = false
var _last_touch_mode: String = ""
var _prompt_layer: Control


func _ready() -> void:
	stage_width = HUB_WIDTH
	stage_bounds = Rect2(0, -48, HUB_WIDTH, 336)
	AchievementService.set_active_slot(save_slot)
	meta = SaveManager.load_meta(save_slot)
	_load_saved_loadout()
	_build_stage()
	_build_hub_architecture()
	_spawn_hero()
	_build_stations()
	_setup_camera()
	_setup_ui()
	_setup_shadows([player])
	GameEvents.screen_shake.connect(_shake)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	hud.notice("往生堂前厅 · 靠近站点按 F 互动，最右侧石门开启无妄夜行")


func _load_saved_loadout() -> void:
	var unlocked: Array = meta.get("unlocked_weapons", [String(Weapons.MAIN_ID), String(Weapons.OFF_ID)])
	var hw: Variant = meta.get("hub_weapons")
	if hw is Array and MetaUpgrades.valid_hub_weapons(hw as Array, unlocked):
		selected_weapons = [StringName((hw as Array)[0]), StringName((hw as Array)[1])]
	else:
		selected_weapons = Weapons.default_slots()
	var max_heat: int = clampi(int(meta.get("highest_heat", 0)), 0, MetaUpgrades.MAX_HEAT)
	selected_heat = clampi(int(meta.get("hub_heat", 0)), 0, max_heat)
	var up: Dictionary = meta.get("meta_upgrades", {})
	random_weapon_enabled = bool(up.get("random_starting_weapon", false))


func _build_hub_architecture() -> void:
	_sky._panorama.self_modulate = Color("#b2d2f4")
	_sky.travel_width = HUB_WIDTH
	# Bright, warm Liyue parlor interior (left -> center) opening to cool moonlit bamboo sky at the eastern stone gate!
	var ambient := CanvasModulate.new()
	ambient.name = "HubAmbient"
	ambient.color = Color("#a897a6")
	add_child(ambient)
	var moon := DirectionalLight2D.new()
	moon.name = "HubMoonlight"
	moon.color = Color("#bed6fa")
	moon.energy = 0.56
	moon.rotation_degrees = -32.0
	add_child(moon)
	# Layered warm rosewood hall interior (x = 16..768) with moonlight lattice windows showing night sky!
	var wall_bg := ColorRect.new()
	wall_bg.position = Vector2(16, -24)
	wall_bg.size = Vector2(752, 264)
	wall_bg.color = Color("#3b252e")
	wall_bg.z_index = -12
	_terrain.add_child(wall_bg)
	# Lower carved wainscot band & warm gold trim rail
	var wainscot := ColorRect.new()
	wainscot.position = Vector2(16, 178)
	wainscot.size = Vector2(752, 62)
	wainscot.color = Color("#4c2831")
	wainscot.z_index = -11
	_terrain.add_child(wainscot)
	var dado := ColorRect.new()
	dado.position = Vector2(16, 176)
	dado.size = Vector2(752, 4)
	dado.color = Color("#c88a55")
	dado.z_index = -10
	_terrain.add_child(dado)
	# Decorative moonlit lattice windows (花格木窗) breaking up the back wall with rich indigo depth!
	for wx: int in [116, 264, 428, 560, 668]:
		var win_frame := ColorRect.new()
		win_frame.position = Vector2(wx - 3, 86)
		win_frame.size = Vector2(58, 72)
		win_frame.color = Color("#6e3238")
		win_frame.z_index = -11
		_terrain.add_child(win_frame)
		var win_sky := ColorRect.new()
		win_sky.position = Vector2(wx, 89)
		win_sky.size = Vector2(52, 66)
		win_sky.color = Color("#1b2a4a")
		win_sky.z_index = -10
		_terrain.add_child(win_sky)
		var win_glow := ColorRect.new()
		win_glow.position = Vector2(wx + 4, 94)
		win_glow.size = Vector2(44, 24)
		win_glow.color = Color("#2e4874")
		win_glow.z_index = -10
		_terrain.add_child(win_glow)
		# Crisp lattice mullions
		for gx: int in [wx + 17, wx + 34]:
			var bar_v := ColorRect.new()
			bar_v.position = Vector2(gx, 89)
			bar_v.size = Vector2(2, 66)
			bar_v.color = Color("#7d3c3f")
			bar_v.z_index = -9
			_terrain.add_child(bar_v)
		for gy: int in [110, 132]:
			var bar_h := ColorRect.new()
			bar_h.position = Vector2(wx, gy)
			bar_h.size = Vector2(52, 2)
			bar_h.color = Color("#7d3c3f")
			bar_h.z_index = -9
			_terrain.add_child(bar_h)
		# Outer golden rim highlight
		var win_gold := ReferenceRect.new()
		win_gold.position = Vector2(wx - 3, 86)
		win_gold.size = Vector2(58, 72)
		win_gold.border_color = Color("#cf9458", 0.72)
		win_gold.border_width = 1.0
		win_gold.editor_only = false
		win_gold.z_index = -9
		_terrain.add_child(win_gold)
	# Vertical carved timber ribs
	for rib_x: int in range(64, 760, 76):
		var rib := ColorRect.new()
		rib.position = Vector2(rib_x, 42)
		rib.size = Vector2(5, 198)
		rib.color = Color("#542a31")
		rib.z_index = -11
		_terrain.add_child(rib)
	# Crimson-gold floor runner carpet (织金红毯) stretching across the main parlor floor!
	var carpet := ColorRect.new()
	carpet.position = Vector2(68, 237)
	carpet.size = Vector2(688, 5)
	carpet.color = Color("#9b2638")
	carpet.z_index = -4
	_terrain.add_child(carpet)
	var carpet_trim := ColorRect.new()
	carpet_trim.position = Vector2(68, 237)
	carpet_trim.size = Vector2(688, 1)
	carpet_trim.color = Color("#f0be74")
	carpet_trim.z_index = -4
	_terrain.add_child(carpet_trim)
	# Top wooden beam & dougong brackets + decorative plaque with crisp gold calligraphy
	var beam := ColorRect.new()
	beam.position = Vector2(16, 24)
	beam.size = Vector2(756, 18)
	beam.color = Color("#742e39")
	beam.z_index = -9
	_terrain.add_child(beam)
	var beam_gold := ColorRect.new()
	beam_gold.position = Vector2(16, 40)
	beam_gold.size = Vector2(756, 2)
	beam_gold.color = Color("#e0a65c")
	beam_gold.z_index = -9
	_terrain.add_child(beam_gold)
	for px: int in [56, 336, 616, 758]:
		var pillar := _picture(_terrain, HubArt.station(&"pillar"), Vector2(px, 60))
		pillar.z_index = -8
	var plaque_box := ColorRect.new()
	plaque_box.position = Vector2(432, 46)
	plaque_box.size = Vector2(104, 32)
	plaque_box.color = Color("#2a131c")
	plaque_box.z_index = -7
	_terrain.add_child(plaque_box)
	var plaque_border := ReferenceRect.new()
	plaque_border.position = Vector2(432, 46)
	plaque_border.size = Vector2(104, 32)
	plaque_border.border_color = Color("#f2be72")
	plaque_border.border_width = 2.0
	plaque_border.editor_only = false
	plaque_border.z_index = -6
	_terrain.add_child(plaque_border)
	var plaque_lbl := Label.new()
	plaque_lbl.position = Vector2(432, 46)
	plaque_lbl.size = Vector2(104, 32)
	plaque_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plaque_lbl.text = "往 生 堂"
	plaque_lbl.add_theme_font_override("font", UiType.display_font())
	plaque_lbl.add_theme_font_size_override("font_size", 17)
	plaque_lbl.add_theme_color_override("font_color", Color("#ffe098"))
	plaque_lbl.z_index = -6
	_terrain.add_child(plaque_lbl)
	_add_light(_terrain, Vector2(484, 72), Color("#ffd28e"), 1.25, 224.0)
	# Hanging warm red lanterns inside the hall + cool blue lantern by the eastern gate
	for lx: int in [176, 368, 592, 696]:
		_hang_lantern(Vector2(lx, 44), 10)
	_add_light(_terrain, Vector2(160, 182), Color("#ffad70"), 1.20, 310.0)
	_add_light(_terrain, Vector2(420, 182), Color("#ffa668"), 1.25, 340.0)
	_add_light(_terrain, Vector2(640, 182), Color("#ffae6c"), 1.15, 290.0)
	_add_light(_terrain, Vector2(855, 175), Color("#8cd0ff"), 1.35, 280.0)
	# Floor & walls + loft play-testing wooden gallery
	_solid(Rect2i(16, FLOOR_Y, int(HUB_WIDTH) - 32, 16), &"stone_edge", Layers.WORLD)
	for row: int in 4:
		for col: int in int(HUB_WIDTH) / 16:
			var tile := _tile(_terrain, &"stone", Vector2(col * 16, 256 + row * 16), (col + row) % 3 == 0)
			var v: float = 0.78 - 0.14 * float(row)
			tile.modulate = Color(v * 0.94, v * 0.88, v)
	_solid(Rect2i(0, -160, 16, 460), &"wall", Layers.WORLD)
	_solid(Rect2i(int(HUB_WIDTH) - 16, -160, 16, 460), &"wall", Layers.WORLD)
	_solid(Rect2i(0, -48, int(HUB_WIDTH), 16), &"", Layers.WORLD)
	# Walkable upper loft ledge for testing jumps/combos safely
	_solid(Rect2i(356, 152, 248, 16), &"platform", Layers.ONEWAY, true)
	_picture(_terrain, Props.bracket(), Vector2(356, 152))
	_picture(_terrain, Props.bracket(), Vector2(579, 152), true)
	# Plum blossoms & railing near eastern porch
	for rx: int in range(772, 920, 48):
		var rail := _picture(_terrain, Props.railing(), Vector2(rx, 213))
		rail.modulate = Color("#a88caf")


func _spawn_hero() -> void:
	player = Player.new()
	player.name = "HuTao"
	player.in_dungeon = false
	player.position = Vector2(480.0, float(FLOOR_Y) - 1.0)
	player.facing = 1.0
	add_child(player)
	player.state.weapon_slots = selected_weapons.duplicate()
	player.state.drawn_slot = 0 if selected_weapons[0] != Weapons.OFF_ID else 1
	player.refresh_equipment()
	player.set_outfit(MetaUpgrades.formal_outfit_for_meta(meta))
	player.snap_companion()


func _build_stations() -> void:
	var defs: Array[Array] = [
		[&"courtyard_door", "练功庭院", "自由试招与弹反", 128.0, Color("#ffb67a")],
		[&"wardrobe", "妆奁衣柜", "八套装束与预览", 264.0, Color("#ff8cb2")],
		[&"weapon_rack", "兵器陈列架", "起手兵器搭配", 408.0, Color("#f2b672")],
		[&"soul_furnace", "往生魂炉", "魂晶永久成长", 552.0, Color("#73f0d8")],
		[&"archive_wall", "成就与碑文壁", "18 成就与 3 碑文", 696.0, Color("#e8c882")],
		[&"wuwang_gate", "无妄坡石门", "选择劫数并出发", 846.0, Color("#7cc2ff")],
	]
	for d: Array in defs:
		var st := Station.new()
		st.id = d[0]
		st.label = d[1]
		st.subtitle = d[2]
		st.at = Vector2(float(d[3]), float(FLOOR_Y))
		var tex: CanvasTexture = HubArt.station(st.id)
		st.sprite = _picture(_terrain, tex, st.at)
		st.sprite.centered = true
		st.sprite.position = st.at - Vector2(0.0, tex.get_height() * 0.5)
		st.sprite.z_index = -3
		st.glow = _add_light(_terrain, st.sprite.position, d[4], 0.85, 118.0)
		stations.append(st)


func _setup_camera() -> void:
	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_top = -48
	camera.limit_right = int(HUB_WIDTH)
	camera.limit_bottom = 288
	add_child(camera)
	camera.make_current()
	_update_camera(0.0, true)
	camera.force_update_scroll()


func _setup_ui() -> void:
	SettingsManager.ensure_loaded()
	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 5
	add_child(ui_layer)
	hud = Hud.new()
	hud.player = player
	hud.custom_header = "往生堂 · 前厅"
	hud.custom_subline = "F 互动站点   ·   魂晶 %d   ·   最高 %d 劫" % [int(meta.get("soul_crystals", 0)), int(meta.get("highest_heat", 0))]
	hud.custom_controls_hint = "A D  走动     空格  跳跃     F  站点互动     Esc  前厅菜单     B  气泡"
	hud.back_label = "菜单"
	hud.hide_training_hints = true
	ui_layer.add_child(hud)
	hud.back_requested.connect(_open_pause_menu)
	_prompt_layer = _HubOverlay.new()
	_prompt_layer.set(&"hub", self)
	ui_layer.add_child(_prompt_layer)
	touch = Touch.new()
	touch.player = player
	ui_layer.add_child(touch)
	_last_touch_mode = SettingsManager.touch_mode
	_touch_enabled = SettingsManager.default_touch_visible()
	touch.set_overlay(_touch_enabled)
	hud.set_touch_shown(_touch_enabled)

	var modal_layer := CanvasLayer.new()
	modal_layer.layer = 25
	add_child(modal_layer)
	menu = Menu.new()
	modal_layer.add_child(menu)
	menu.chosen.connect(_on_menu_choice)
	wardrobe = WardrobePanel.new()
	modal_layer.add_child(wardrobe)
	wardrobe.closed.connect(_on_wardrobe_closed)
	furnace = FurnacePanel.new()
	modal_layer.add_child(furnace)
	furnace.closed.connect(_on_furnace_closed)
	archive = ArchivePanel.new()
	modal_layer.add_child(archive)
	archive.closed.connect(_on_archive_closed)


func _on_settings_changed() -> void:
	if SettingsManager.touch_mode != _last_touch_mode:
		_last_touch_mode = SettingsManager.touch_mode
		if is_instance_valid(touch) and is_instance_valid(hud):
			_touch_enabled = SettingsManager.default_touch_visible()
			touch.set_overlay(_touch_enabled)
			hud.set_touch_shown(_touch_enabled)


func has_open_modal() -> bool:
	return menu.visible or wardrobe.visible or furnace.visible or archive.visible


func nearest_station() -> Station:
	var best: float = 52.0
	var picked: Station = null
	for st: Station in stations:
		var diff: Vector2 = (player.position - st.at).abs()
		if diff.y <= 30.0 and diff.x < best:
			best = diff.x
			picked = st
	return picked


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_window_focused = false
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_window_focused = true


func _physics_process(delta: float) -> void:
	_place_shadows()
	if has_open_modal() or get_tree().paused:
		return
	if InputRouter.consume(&"toggle_touch"):
		_touch_enabled = not _touch_enabled
		touch.set_overlay(_touch_enabled)
		hud.set_touch_shown(_touch_enabled)
	if InputRouter.consume(&"toggle_bubbles"):
		hud.toggle_bubbles()
	if InputRouter.consume(&"pause"):
		_open_pause_menu()
		return
	if InputRouter.consume(&"interact"):
		interact()
		return
	_tick_slacking_easter_egg(delta)


func _process(delta: float) -> void:
	super._process(delta)
	var near := nearest_station()
	for i: int in stations.size():
		var st: Station = stations[i]
		var lit: bool = st == near
		st.glow.energy = (1.35 if lit else 0.72) + 0.16 * sin(_clock * 4.0 + float(i))
		st.sprite.modulate = Color(1.16, 1.12, 1.08) if lit else Color.WHITE
	if is_instance_valid(_prompt_layer):
		_prompt_layer.queue_redraw()


func _tick_slacking_easter_egg(delta: float) -> void:
	var moving: bool = (
		not player.is_on_floor() or absf(player.velocity.x) > 4.0 or absf(player.velocity.y) > 4.0
		or player._attack != null or player._dash_left > 0.0 or player._parry_left > 0.0 or player._cast_left > 0.0
		or InputRouter.axis().length() > 0.10
		or InputRouter.pressed(&"attack") or InputRouter.pressed(&"jump") or InputRouter.pressed(&"dash")
	)
	if moving:
		idle_seconds = 0.0
		if slacking_triggered:
			slacking_triggered = false
			player._ghost.set_slacking(false)
		return
	if not _window_focused:
		return
	idle_seconds += delta
	if idle_seconds >= SLACK_SECONDS and not slacking_triggered:
		slacking_triggered = true
		player._ghost.set_slacking(true)
		GameEvents.combat_bubble.emit(player.global_position, "呼……堂里没什么客人，摸会儿鱼吧～")
		SfxSynth.play(&"hub_wardrobe")
		AchievementService.unlock(save_slot, Achievements.SLACKING_DIRECTOR)
		meta = SaveManager.load_meta(save_slot)


func interact() -> bool:
	if has_open_modal():
		return false
	var st := nearest_station()
	if st == null:
		hud.notice("走到站点前按 F 互动")
		return false
	idle_seconds = 0.0
	if slacking_triggered:
		slacking_triggered = false
		player._ghost.set_slacking(false)
	return open_station(st.id)


func open_station(id: StringName) -> bool:
	if has_open_modal():
		return false
	meta = SaveManager.load_meta(save_slot)
	_load_saved_loadout()
	match id:
		&"courtyard_door":
			InputRouter.clear()
			training_requested.emit()
			return true
		&"wardrobe":
			touch.set_modal(true)
			wardrobe.open_for_slot(save_slot)
			return true
		&"soul_furnace":
			touch.set_modal(true)
			furnace.open_for_slot(save_slot)
			return true
		&"archive_wall":
			touch.set_modal(true)
			archive.open_for_slot(save_slot)
			return true
		&"weapon_rack":
			_open_weapon_rack()
			return true
		&"wuwang_gate":
			_open_wuwang_gate()
			return true
	return false


func _open_weapon_rack() -> void:
	_mode = &"weapon_rack"
	touch.set_modal(true)
	var unlocked: Array = meta.get("unlocked_weapons", [String(Weapons.MAIN_ID), String(Weapons.OFF_ID)])
	var w0 := Weapons.get_weapon(selected_weapons[0])
	var w1 := Weapons.get_weapon(selected_weapons[1])
	var desc: String = "已收录 %d / 6 兵器。起手需含至少一把主武器，禁双纸伞或同名重复。\n其余兵器在地牢中实际装备后将永久收录于此。" % unlocked.size()
	var opts: Array[Menu.Option] = [
		Menu.Option.new("槽位 1：" + w0.display_name, _weapon_brief(w0.id), Armory.icon(w0.id), Armory.COLORS[w0.id]),
		Menu.Option.new("槽位 2：" + w1.display_name, _weapon_brief(w1.id), Armory.icon(w1.id), Armory.COLORS[w1.id]),
		Menu.Option.new("随机起手主武器：" + ("已开启" if random_weapon_enabled else "关闭"), "出发时随机抽取已收藏主武器（保留槽位 2 并自动避重）", Decor.prop(&"crystal"), Menu.JADE if random_weapon_enabled else Menu.SMOKE),
		Menu.Option.new("确认出战配装", "保存至槽位 %d" % save_slot, null, Menu.GOLD),
	]
	menu.present("兵器陈列架", "往生堂前厅    /    起手兵器", desc, opts)


func _open_weapon_slot_picker(slot_idx: int) -> void:
	_mode = &"weapon_pick"
	_rack_slot = slot_idx
	var unlocked: Array = meta.get("unlocked_weapons", [String(Weapons.MAIN_ID), String(Weapons.OFF_ID)])
	_rack_pool = Weapons.MAINS.duplicate()
	_rack_pool.append(Weapons.OFF_ID)
	var other: StringName = selected_weapons[1 - slot_idx]
	var opts: Array[Menu.Option] = []
	for id: StringName in _rack_pool:
		var w := Weapons.get_weapon(id)
		var owned: bool = unlocked.has(String(id))
		var cand: Array[StringName] = selected_weapons.duplicate()
		cand[slot_idx] = id
		var legal: bool = owned and MetaUpgrades.valid_hub_weapons([String(cand[0]), String(cand[1])], unlocked)
		var detail: String = _weapon_brief(id) if legal else ("尚未收录（地牢装备解锁）" if not owned else ("另一槽位已携带" if id == other else "至少保留一把主武器"))
		opts.append(Menu.Option.new(w.display_name, detail, Armory.icon(id), Armory.COLORS[id], legal))
	menu.present("选择槽位 %d 兵器" % (slot_idx + 1), "兵器陈列架    /    已藏 %d / 6" % unlocked.size(),
		"选定合法起手兵器，按 Esc 返回陈列架。", opts)


func _weapon_brief(id: StringName) -> String:
	var w := Weapons.get_weapon(id)
	if w.guard != null:
		return "11 帧精准弹反 · 2.5×反弹"
	var crit_short: String = ""
	match id:
		Weapons.MAIN_ID: crit_short = "半血终段/落枪必暴"
		Weapons.BANE: crit_short = "血梅香目标必暴"
		Weapons.BLADES: crit_short = "背刺命中必暴"
		Weapons.FAN: crit_short = "贴脸三瓣/回程必暴"
		Weapons.SCYTHE: crit_short = "斩杀≤40%或眩晕必暴"
		_: crit_short = w.critical_rule
	return "%d 段 %.2fs · 射程 %d · %s" % [w.attack_count, w.combo_seconds(), roundi(w.max_reach()), crit_short]


func _open_wuwang_gate() -> void:
	_mode = &"wuwang_gate"
	touch.set_modal(true)
	var max_heat: int = clampi(int(meta.get("highest_heat", 0)), 0, MetaUpgrades.MAX_HEAT)
	var w0: String = "随机主武器" if random_weapon_enabled else Weapons.get_weapon(selected_weapons[0]).display_name
	var w1 := Weapons.get_weapon(selected_weapons[1]).display_name
	var o_name: String = Outfits.get_outfit(MetaUpgrades.formal_outfit_for_meta(meta)).display_name
	var has_active: bool = SaveManager.slot_state(save_slot) == &"playable"
	var desc: String = "起手：%s + %s   ·   装束：%s   ·   血瓶 %d   ·   盘缠 %d 魂币" % [
		w0, w1, o_name, int(meta.meta_upgrades.get("flask_limit", 1)), int(meta.meta_upgrades.get("starting_coins", 0))
	]
	if has_active:
		desc += "\n注意：本槽位已有未完成断点，出发新局前将二次确认覆盖。"
	var opts: Array[Menu.Option] = []
	for h: int in 3:
		var unlocked: bool = h <= max_heat
		var detail: String = MetaUpgrades.HEAT_DESCS[h] if unlocked else ("需先在 %d 劫击败无妄煞影解锁" % (h - 1))
		var hue: Color = [Menu.JADE, Menu.GOLD, Menu.RED][h]
		opts.append(Menu.Option.new(MetaUpgrades.HEAT_NAMES[h], detail, Decor.prop(&"crystal"), hue, unlocked))
	menu.present("无妄坡石门", "存档 %d    /    最高已解 %d 劫" % [save_slot, max_heat], desc, opts)


func _open_pause_menu() -> void:
	_mode = &"pause"
	touch.set_modal(true)
	var protected_note: String = ""
	if SaveManager.is_slot_protected(save_slot):
		protected_note = "\n当前槽位处于受保护状态，仅可浏览，不会修改原文件。"
	elif SaveManager.slot_state(save_slot) == &"playable":
		protected_note = "\n当前槽位仍有未完成闯关断点，浏览前厅不会覆盖它。"
	menu.present("往生堂前厅", "存档 %d    /    魂晶 %d" % [save_slot, int(meta.get("soul_crystals", 0))],
		"可前往各站点整备，或返回标题页。" + protected_note, [
			Menu.Option.new("继续留在前厅"),
			Menu.Option.new("系统设置", "音量 / 震屏 / 触控 / FPS"),
			Menu.Option.new("返回标题", "保留全部永久进度", null, Menu.JADE),
		])


func _on_menu_choice(index: int) -> void:
	if index < 0:
		if _mode == &"weapon_pick":
			_open_weapon_rack()
			return
		_close_menu()
		return
	match _mode:
		&"weapon_rack":
			if index in [0, 1]:
				_open_weapon_slot_picker(index)
			elif index == 2:
				random_weapon_enabled = not random_weapon_enabled
				_save_loadout_feedback()
				_open_weapon_rack()
			elif index == 3:
				_save_loadout_feedback()
				_close_menu()
		&"weapon_pick":
			if index < _rack_pool.size():
				var picked: StringName = _rack_pool[index]
				selected_weapons[_rack_slot] = picked
				player.state.weapon_slots = selected_weapons.duplicate()
				player.state.drawn_slot = 0 if selected_weapons[0] != Weapons.OFF_ID else 1
				player.refresh_equipment()
				_save_loadout_feedback()
				if picked == Weapons.MAIN_ID:
					AchievementService.unlock(save_slot, Achievements.FIRST_HOMA)
				SfxSynth.play(&"loot")
			_open_weapon_rack()
		&"wuwang_gate":
			var max_heat: int = clampi(int(meta.get("highest_heat", 0)), 0, MetaUpgrades.MAX_HEAT)
			if index > max_heat:
				return
			selected_heat = index
			_save_loadout_feedback()
			if SaveManager.slot_state(save_slot) == &"playable":
				_mode = &"overwrite_depart"
				menu.present("覆盖已有断点并出发？", "无妄坡石门    /    " + MetaUpgrades.HEAT_NAMES[selected_heat],
					"本槽位仍有未完成的局内断点，踏入新局将替换该断点并丢失未结算收益。\n确认要开启新局吗？", [
						Menu.Option.new("取消，保留原断点"),
						Menu.Option.new("确认覆盖并出发", MetaUpgrades.HEAT_NAMES[selected_heat], null, Menu.RED),
					])
			else:
				_close_menu()
				expedition_requested.emit(selected_heat)
		&"overwrite_depart":
			if index == 1:
				_close_menu()
				expedition_requested.emit(selected_heat)
			else:
				_close_menu()
		&"pause":
			if index == 1:
				_mode = &"settings_wait"
				menu.dismiss()
				settings_requested.emit()
			elif index == 2:
				_close_menu()
				title_requested.emit()
			else:
				_close_menu()
		_:
			_close_menu()


func _save_loadout_feedback() -> void:
	if SaveManager.is_slot_protected(save_slot):
		hud.notice("受保护槽位：本次仅临时预览，未写入存档")
		return
	var outfit_id: StringName = MetaUpgrades.formal_outfit_for_meta(meta)
	var err: Error = SaveManager.save_hub_loadout(save_slot, selected_weapons, outfit_id, selected_heat, random_weapon_enabled)
	if err == OK:
		meta = SaveManager.load_meta(save_slot)
	else:
		hud.notice("配装保存失败：" + error_string(err))


func _close_menu() -> void:
	_mode = &""
	menu.dismiss()
	touch.set_modal(false)


func resume_from_settings() -> void:
	if _mode == &"settings_wait":
		_close_menu()


func _on_wardrobe_closed(equipped_id: StringName) -> void:
	meta = SaveManager.load_meta(save_slot)
	player.set_outfit(equipped_id)
	touch.set_modal(false)


func _on_furnace_closed(updated_meta: Dictionary) -> void:
	meta = updated_meta
	hud.custom_subline = "F 互动站点   ·   魂晶 %d   ·   最高 %d 劫" % [int(meta.get("soul_crystals", 0)), int(meta.get("highest_heat", 0))]
	touch.set_modal(false)


func _on_archive_closed() -> void:
	meta = SaveManager.load_meta(save_slot)
	touch.set_modal(false)


class _HubOverlay extends Control:
	var hub: Node

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if not is_instance_valid(hub) or hub.call(&"has_open_modal"):
			return
		var font: Font = UiType.font()
		var disp: Font = UiType.display_font()
		var near: Station = hub.call(&"nearest_station")
		for st: Station in hub.get(&"stations"):
			var p: Vector2 = hub.player.get_canvas_transform() * (st.at - Vector2(0.0, 68.0))
			var active: bool = st == near
			var col: Color = Color("#ffd588") if active else Color("#f0e4d2", 0.92)
			var sz: int = 16 if active else 14
			var w: float = disp.get_string_size(st.label, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			draw_string_outline(disp, Vector2(p.x - w * 0.5, p.y).round(), st.label, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 3, Color("#110d1ce8"))
			draw_string(disp, Vector2(p.x - w * 0.5, p.y).round(), st.label, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
			if active:
				var hint: String = "F 互动 · " + st.subtitle
				var hw: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 24.0
				var box := Rect2(roundf(p.x - hw * 0.5), roundf(p.y + 8.0), hw, 24.0)
				draw_rect(box, Color("#151123eb"))
				draw_rect(box, Color("#ffcf83", 0.85), false, 1.0)
				draw_string(font, Vector2(box.position.x + 12.0, box.position.y + 17.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#fff3d9"))
