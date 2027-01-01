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
const STATION_ACTIONS := {&"courtyard_door":"练功", &"wardrobe":"衣柜", &"weapon_rack":"兵器架",
	&"soul_furnace":"魂炉", &"archive_wall":"碑廊", &"wuwang_gate":"出发闯关"}


class Station extends RefCounted:
	var id: StringName
	var label: String
	var subtitle: String
	var at: Vector2
	var sprite: Sprite2D
	var glow: PointLight2D
	var aura: Sprite2D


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
var _rack_page := 0
var _window_focused: bool = true
var _touch_enabled: bool = false
var _last_touch_mode: String = ""
var _prompt_layer: Control
var _bamboo: Array[Sprite2D] = []
var _ornaments: _HallDetails
var _unlit := CanvasItemMaterial.new()
var _additive := CanvasItemMaterial.new()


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
	_refresh_hints(true)
	InputRouter.device_changed.connect(_on_device_changed)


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


func _decor(texture: Texture2D, at: Vector2, depth: int, parent: Node2D = null) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.position = at
	sprite.centered = false
	sprite.z_index = depth
	sprite.texture = texture
	sprite.material = _unlit
	(parent if parent != null else _terrain).add_child(sprite)
	return sprite


func _aura(at: Vector2, extent: Vector2, tint: Color, depth: int, parent: Node2D = null) -> Sprite2D:
	var sprite := _decor(Art.light_texture(), at, depth, parent)
	sprite.material = _additive
	sprite.scale = extent / 128.0
	sprite.centered = true
	sprite.modulate = tint
	return sprite


func _contact(id: String, at: Vector2, width: float) -> void:
	# Set on the boards above the standing lamp wash, below the furnishing.
	var shade := _decor(Art.light_texture(),at+Vector2(1,1),-5)
	shade.centered = true
	shade.name = "Contact_"+id
	shade.modulate = Color("#120b19",.96)
	shade.scale = Vector2(width*1.65,13.0)/128.0


func _build_hub_architecture() -> void:
	_unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_additive.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sky._panorama.self_modulate = Color("#d0eeff")
	_sky.travel_width = HUB_WIDTH
	var ambient := CanvasModulate.new()
	ambient.name = "HubAmbient"
	ambient.color = Color("#c8b7bf")
	add_child(ambient)
	var moon := DirectionalLight2D.new()
	moon.name = "HubMoonlight"
	moon.color = Color("#c6e9ff")
	moon.energy = 0.46
	moon.rotation_degrees = -32.0
	add_child(moon)
	# The lattice is open, showing the same parallax mountains as the courtyard.
	for x: int in range(48, 768, 144):
		var bamboo := _decor(HubArt.decor(&"bamboo"), Vector2(x + 8, 35), -17)
		bamboo.flip_h = _bamboo.size() % 2 == 0
		_bamboo.append(bamboo)
		_aura(Vector2(x + 72, 104), Vector2(166, 158), Color("#5bbfff", 0.21), -18)
		_decor(HubArt.decor(&"bay"), Vector2(x, -48), -15)
	_decor(HubArt.decor(&"bay"), Vector2(-96, -48), -15)
	for x: int in range(48, 769, 144):
		_decor(HubArt.station(&"pillar"), Vector2(x - 42, 0), -12)
		_aura(Vector2(x, 234), Vector2(198, 64), Color("#ff8438", 0.23), -6)
		_contact("Post%d"%x,Vector2(x,FLOOR_Y),50)
		_aura(Vector2(x, 31), Vector2(188, 86), Color("#ff9d56",.21 if x!=480 else .10), -11)
		var hanger := Node2D.new()
		hanger.position = Vector2(x, 23 if x == 480 else 33)
		hanger.z_index = -10
		_terrain.add_child(hanger)
		# Central beam carries the inscribed board instead of a lamp.
		if x == 480:
			_decor(HubArt.station(&"plaque"), Vector2(-62, 36), 0, hanger)
			var inscription := Label.new()
			inscription.position = Vector2(-50, 40)
			inscription.size = Vector2(100, 36)
			inscription.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			inscription.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			inscription.text = "往 生 堂"
			inscription.add_theme_font_override("font", UiType.display_font())
			inscription.add_theme_font_size_override("font_size", 20)
			inscription.add_theme_color_override("font_color", Color("#ffe294"))
			inscription.material = _unlit
			hanger.add_child(inscription)
			_aura(Vector2(0, 57), Vector2(180, 65), Color("#ff9d46", 0.15), 1, hanger)
			continue
		_decor(HubArt.decor(&"lamp"), Vector2(-18, 0), 0, hanger)
		_aura(Vector2(0, 32), Vector2(200, 188), Color("#ff5823", 0.48), -1, hanger)
		_aura(Vector2(0, 32), Vector2(74, 88), Color("#ff872c", 0.26), 1, hanger)
		_add_light(hanger, Vector2(0, 32), Color("#ffac5c"), 1.3, 202).name = "Flame"
		_lanterns.append(hanger)
	for x: int in [14, 330, 592, 750]:
		var branch := _decor(HubArt.decor(&"plum"), Vector2(x, 18), -11)
		branch.flip_h = x == 592
		branch.flip_v = true
		branch.modulate = Color("#db9e89")
	_decor(HubArt.decor(&"floor"), Vector2(0, FLOOR_Y), -8)
	_decor(Surface.foundation(960, true), Vector2(0, FLOOR_Y + 16), -7)
	_decor(HubArt.decor(&"loft"), Vector2(356, 152), -7)
	_solid(Rect2i(16, FLOOR_Y, int(HUB_WIDTH) - 32, 16), &"", Layers.WORLD)
	_solid(Rect2i(0, -160, 16, 460), &"", Layers.WORLD)
	_solid(Rect2i(int(HUB_WIDTH) - 16, -160, 16, 460), &"", Layers.WORLD)
	_solid(Rect2i(0, -48, int(HUB_WIDTH), 16), &"", Layers.WORLD)
	_solid(Rect2i(356, 152, 248, 16), &"", Layers.ONEWAY, true)
	_ornaments = _HallDetails.new()
	_ornaments.hub = self
	_ornaments.material = _unlit
	_ornaments.z_index = -1
	_terrain.add_child(_ornaments)


func _spawn_hero() -> void:
	player = Player.new()
	player.name = "HuTao"
	player.in_dungeon = false
	player.position = Vector2(480.0, float(FLOOR_Y) - 1.0)
	player.facing = 1.0
	add_child(player)
	player.state.weapon_slots = selected_weapons.duplicate()
	player.state.drawn_slot = 0 if selected_weapons[0] in Weapons.OFFENSE else 1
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
		_contact(String(st.id),st.at,tex.get_width())
		st.sprite = _picture(_terrain, tex, st.at)
		st.sprite.centered = true
		st.sprite.position = st.at - Vector2(0.0, tex.get_height() * 0.5)
		st.sprite.z_index = -3
		st.aura = _aura(st.sprite.position, Vector2(172, 136), Color("#ffbc54", 0.0), -4)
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
	hud.back_label = "菜单"
	hud.hide_training_hints = true
	ui_layer.add_child(hud)
	hud.back_requested.connect(_open_pause_menu)
	_prompt_layer = _HubOverlay.new()
	_prompt_layer.set(&"hub", self)
	ui_layer.add_child(_prompt_layer)
	touch = Touch.new()
	touch.set_context(&"hub")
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
			_refresh_hints(true)


func _on_device_changed(_device: StringName) -> void:
	_refresh_hints()


func _refresh_hints(welcome := false) -> void:
	var pad := InputRouter.active_device == &"gamepad"
	var mobile := _touch_enabled and not pad
	var stats := "魂晶 %d   ·   最高 %d 劫" % [int(meta.get("soul_crystals",0)), int(meta.get("highest_heat",0))]
	hud.custom_subline = stats if mobile else (hud._gamepad(&"interact") if pad else "F") + " 互动站点   ·   " + stats
	hud.custom_controls_hint = "左摇杆走动，靠近站点轻触「互动」" if mobile else "A D  走动     空格  跳跃     F  站点互动     Esc  前厅菜单     B  气泡"
	if welcome:
		if mobile:
			hud.notice("向右走到无妄坡石门，轻触「出发闯关」")
		else:
			hud.notice("往生堂前厅 · 靠近站点按 %s 互动，最右侧石门开启无妄夜行" % [hud._gamepad(&"interact") if pad else "F"])


func station_hint(st: Station) -> String:
	if InputRouter.active_device == &"gamepad":
		return hud._gamepad(&"interact") + " 互动 · " + st.subtitle
	return ("互动 · " if _touch_enabled else "F 互动 · ") + st.subtitle


func gate_guide_alpha() -> float:
	if has_open_modal() or stations.is_empty():
		return 0.0
	var gate: Station = stations.back()
	if nearest_station() == gate:
		return 0.0
	return lerpf(0.33,1.0,smoothstep(52,245,absf(gate.at.x-player.position.x)))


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
		_refresh_hints(true)
	if _touch_enabled:
		var near := nearest_station()
		touch.set_interact_prompt(near != null, STATION_ACTIONS[near.id] if near != null else "互动")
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
	var near := nearest_station() if not has_open_modal() else null
	for i: int in stations.size():
		var st: Station = stations[i]
		var lit: bool = st == near
		st.glow.energy = (1.02 if lit else 0.25) + 0.04 * sin(_clock * 4.0 + float(i))
		st.aura.modulate.a = move_toward(st.aura.modulate.a, 0.34, delta * 2.65) if lit else 0.0
		st.sprite.modulate = Color(1.16, 1.12, 1.08) if lit else (Color.WHITE if st.id == &"wuwang_gate" else Color("#d1c6ce"))
	for j: int in _bamboo.size():
		_bamboo[j].position.x = 56.0 + j * 144 + roundf(sin(_clock * 1.1 + j) * 2.5)
	_ornaments.queue_redraw()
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
		hud.notice("走近站点，轻触亮起的互动按钮" if _touch_enabled else "走到站点前按 F 互动")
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
	var desc: String = "已收录 %d / 11 兵器。逐影连弩、玄铁镇狱盾可直接试用。\n两槽分别出招，至少保留一把攻击兵器。只有装备防具才能弹反。" % unlocked.size()
	var opts: Array[Menu.Option] = [
		Menu.Option.new("槽位 1：" + w0.display_name, _weapon_brief(w0.id), Armory.icon(w0.id), Armory.COLORS[w0.id]),
		Menu.Option.new("槽位 2：" + w1.display_name, _weapon_brief(w1.id), Armory.icon(w1.id), Armory.COLORS[w1.id]),
		Menu.Option.new("随机起手主武器：" + ("已开启" if random_weapon_enabled else "关闭"), "出发时随机抽取已收藏主武器（保留槽位 2 并自动避重）", Decor.prop(&"crystal"), Menu.JADE if random_weapon_enabled else Menu.SMOKE),
		Menu.Option.new("确认出战配装", "保存至槽位 %d" % save_slot, null, Menu.GOLD),
	]
	menu.present("兵器陈列架", "往生堂前厅    /    起手兵器", desc, opts)


func _open_weapon_slot_picker(slot_idx: int, page := 0) -> void:
	_mode = &"weapon_pick"
	_rack_slot = slot_idx
	var unlocked: Array = meta.get("unlocked_weapons", [String(Weapons.MAIN_ID), String(Weapons.OFF_ID)])
	_rack_page = posmod(page, 3)
	_rack_pool = Weapons.ALL.slice([0, 4, 7][_rack_page], [4, 7, 11][_rack_page])
	var other: StringName = selected_weapons[1 - slot_idx]
	var opts: Array[Menu.Option] = []
	for id: StringName in _rack_pool:
		var w := Weapons.get_weapon(id)
		var owned: bool = Weapons.available(id, unlocked)
		var cand: Array[StringName] = selected_weapons.duplicate()
		cand[slot_idx] = id
		var legal: bool = owned and MetaUpgrades.valid_hub_weapons([String(cand[0]), String(cand[1])], unlocked)
		var detail: String = _weapon_brief(id)
		if Weapons.OFF_ID in selected_weapons and Weapons.OFF_ID not in cand:
			detail += " · 将失去空中滑翔"
		if not owned:
			detail = "待收录  ·  " + detail
		elif not legal:
			detail = "另一槽位已携带" if id == other else "至少保留一把攻击兵器"
		opts.append(Menu.Option.new(w.display_name, detail, Armory.icon(id), Armory.COLORS[id], legal))
	var headings := ["初行四器", "流火新藏", "旧馆名兵"]
	opts.append(Menu.Option.new("下一页  〉", headings[(_rack_page + 1) % 3], null, Menu.GOLD))
	menu.present("选择槽位 %d 兵器" % (slot_idx + 1), "%s    /    %d · 3" % [headings[_rack_page], _rack_page + 1],
		"初行四器随时可用。无妄坡内实际装备其他兵器即可永久收录。", opts)


func _weapon_brief(id: StringName) -> String:
	var w := Weapons.get_weapon(id)
	match id:
		Weapons.OFF_ID: return "11 帧弹反 · 2.5 倍反射 · 含空中滑翔"
		Weapons.WARDEN: return "13 帧宽窗 · 早按格挡减伤 65% · 群体反震"
		Weapons.MIRROR: return "11 帧弹反 · 3 倍反射 · 追火回能"
		Weapons.CROSSBOW: return "8 支连射 · 血梅、灼烧、冥油必暴"
		Weapons.LONGBOW: return "5 支贯穿 · 远射必暴 · 一箭破冰"
		Weapons.KUNAI: return "双镖 ×6 组 · 追踪挂梅 · 第三镖必暴"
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
			if index == _rack_pool.size():
				_open_weapon_slot_picker(_rack_slot, _rack_page + 1)
				return
			if index < _rack_pool.size() and menu.options[index].enabled:
				var picked: StringName = _rack_pool[index]
				selected_weapons[_rack_slot] = picked
				player.state.weapon_slots = selected_weapons.duplicate()
				player.state.drawn_slot = 0 if selected_weapons[0] in Weapons.OFFENSE else 1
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
	_refresh_hints()
	touch.set_modal(false)


func _on_archive_closed() -> void:
	meta = SaveManager.load_meta(save_slot)
	touch.set_modal(false)


class _HallDetails extends Node2D:
	var hub: Node
	var clock: float
	const HEAT := [Color("#ffb340"), Color("#ff5d21"), Color("#ec0e3c")]

	func _glow(at: Vector2, extent: Vector2, tint: Color) -> void:
		draw_texture_rect(Art.light_texture(), Rect2(at - extent * 0.5, extent), false, tint)

	func _diamond(at: Vector2, r: float, color: Color) -> void:
		var p := at.round()
		draw_colored_polygon(PackedVector2Array([p - Vector2(0, r * 1.5), p + Vector2(r, 0),
				p + Vector2(0, r * 1.5), p - Vector2(r, 0)]), color)
		draw_line(p - Vector2(0, r), p + Vector2(0, r * 0.5), HubArt.SILK, 1)

	func _fire(at: Vector2, tint: Color, scale_factor: float) -> void:
		_glow(at - Vector2(0, 8), Vector2(76, 68) * scale_factor, Color(tint, 0.55))
		for j: int in range(-3, 4):
			var t := clock * 6.0 + j * 2.7 + at.x
			var h := (24.0 - absf(j) * 4.0 + 3.0 * sin(t)) * scale_factor
			for k: int in ceili(h):
				var f := k / h
				var dx := 4.0 * f * sin(f * 6.0 - t)
				var x := at.x + (float(j) * 4.0 + dx) * scale_factor
				var r := roundf(4.3 * (1.0 - f) * scale_factor)
				var c := tint.lerp(Color.WHITE, (1.0 - f) * 0.72)
				draw_rect(Rect2(roundf(x) - r, at.y - k, r * 2 + 1, 1), c)
			var lift := fposmod(t * 1.7, 15.0)
			draw_rect(Rect2(at.x + j * 5 + sin(t), at.y - h - lift, 1, 2), Color(tint, 1.0 - lift / 15))

	func _draw() -> void:
		clock = hub.get(&"_clock")
		var progress: Dictionary = hub.get(&"meta")
		for st: Station in hub.get(&"stations"):
			var base := st.at
			var lit := st.aura.modulate.a>0.0
			match st.id:
				&"wardrobe":
					if not lit: continue
					var mirror := base + Vector2(43, -36)
					_glow(mirror, Vector2(42, 42), Color("#fff0ae", 0.23 + 0.12 * sin(clock * 2)))
					_diamond(mirror + Vector2(4, -3), 1.8 + 0.9 * sin(clock * 2), Color.WHITE)
				&"weapon_rack":
					var owned: Array = progress.get("unlocked_weapons", [])
					var ids: Array[StringName] = []
					for item: StringName in Weapons.ALL:
						if Weapons.available(item, owned):
							ids.append(item)
					var n := 0
					for id: StringName in ids:
						var cols := mini(6, ids.size() - 6 * (n / 6))
						var px := (n % 6 - (cols - 1) * 0.5) * 14
						var point := base + Vector2(px - 9.0, -64.0 - 17 * (n / 6))
						if id in Weapons.NEW_GEAR:
							draw_texture_rect(Armory.icon(id), Rect2(point + Vector2(1, 4),Vector2(16,16)), false)
						else:
							draw_texture(HubArt.station(id), point)
						if lit and id == Weapons.MAIN_ID:
							_glow(point + Vector2(9, 10), Vector2(44, 48), Color("#ff5517", 0.30 + 0.1 * sin(clock * 4)))
							_diamond(point + Vector2(9, 11), 2, HubArt.GOLD)
						n += 1
				&"soul_furnace":
					_fire(base + Vector2(-1, -40), Color("#40eac8") if lit else Color("#328e96"), .94 if lit else .55)
					if not lit: continue
					for j: int in 7:
						var t := j * 2.6 + clock * 1.26
						var p := base + Vector2(32.0 * cos(t), -47 - 12.0 * sin(t) - j % 3 * 4)
						_diamond(p, 2 + j % 2, HubArt.JADE)
				&"archive_wall":
					var count := Achievements.unlocked_count(progress)
					var lore: Array = progress.get("discovered_lore", [])
					for j: int in 3:
						var origin := base + Vector2((j - 1) * 24, -69 + absi(j - 1) * 13)
						if j < lore.size():
							_glow(origin, Vector2(33, 38), Color("#ffc24e", 0.38))
							_diamond(origin, 3, HubArt.GOLD)
						for k: int in 6:
							if k * 3 + j < count:
								var p := origin + Vector2(0, 12 + k * 5)
								draw_rect(Rect2(p.x - 5, p.y, 11, 1), HubArt.GOLD)
								draw_rect(Rect2(p.x - 3 + k % 3, p.y - 1, 1, 3), HubArt.SILK)
				&"wuwang_gate":
					var tint: Color = HEAT[hub.get(&"selected_heat")]
					_diamond(base + Vector2(0, -87), 5, tint)
					for d: int in [-1, 1]:
						_fire(base + Vector2(d * 32, -99), tint, 0.91 if lit else .62)
		for k: int in 100:
			var x := fposmod(k * 79.7 + sin(clock * 0.45 + k) * 9.0, 960.0)
			var y := 240.0 - fposmod(k * 17.3 + clock * (2.5 + k % 5), 232.0)
			var a := 0.56 + 0.38 * sin(k * 1.7 + clock * 1.9)
			draw_rect(Rect2(roundf(x), roundf(y), 1, 1 if k % 12 else 2), Color(HubArt.GOLD, a))


class _HubOverlay extends Control:
	var hub: Node

	func _draw_guide(alpha: float) -> void:
		var safe := UiType.safe_rect(get_viewport())
		var side := 1.0 if hub.player.position.x <= hub.stations.back().at.x else -1.0
		var pulse := 0.5+0.5*sin(hub._clock * 3.2)
		var origin := Vector2(safe.end.x-172,safe.position.y+142).round()
		draw_set_transform(origin)
		var shape := PackedVector2Array([Vector2(-138,0),Vector2(-116,-24),Vector2(106,-24),
			Vector2(133,0),Vector2(106,24),Vector2(-116,24),Vector2(-138,0)])
		draw_colored_polygon(shape.slice(0,6),Color("#451922",0.94*alpha))
		draw_polyline(shape,Color("#f6c279",alpha),1.7,true)
		draw_line(Vector2(-110,-19),Vector2(100,-19),Color("#fd936b",alpha*0.48))
		draw_line(Vector2(-110,19),Vector2(100,19),Color("#fd936b",alpha*0.48))
		draw_string(UiType.font(),Vector2(-106,6),"无妄坡石门 · 出发闯关",HORIZONTAL_ALIGNMENT_CENTER,189,18,Color("#ffedbc",alpha))
		for j: int in 2:
			var tip := Vector2(97 + side * (5*pulse+10*j),0)
			draw_polyline(PackedVector2Array([tip-Vector2(8*side,9),tip,tip-Vector2(8*side,-9)]),
				Color("#ffd675",alpha*(1.0-0.4*j)),3.0,true)
		draw_set_transform(Vector2.ZERO)

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if not is_instance_valid(hub) or hub.call(&"has_open_modal"):
			return
		var font: Font = UiType.font()
		var disp: Font = UiType.display_font()
		var near: Station = hub.call(&"nearest_station")
		var guide: float = hub.call("gate_guide_alpha")
		if guide > 0.0:
			_draw_guide(guide)
		for st: Station in hub.get(&"stations"):
			var active: bool = st == near
			var height := 136 if st.id == &"wuwang_gate" else 94
			var p: Vector2 = (hub.player.get_canvas_transform() * (st.at - Vector2(0, height))).round()
			var sz := 18 if active else 17
			var label: String = hub.call("station_hint",st) if active else st.label
			var face := font if active else disp
			var w := face.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			if p.x < w * 0.5 + 14.0 or p.x > size.x - w * 0.5 - 14.0:
				continue
			var color := HubArt.SILK if active else Color("#d8c7b7")
			var at := Vector2(roundf(p.x - w * 0.5), p.y)
			draw_texture_rect(Art.light_texture(), Rect2(p.x - w * 1.2 - 34, p.y - 31, w * 2.4 + 68, 48), false, Color("#140f1c", 0.93))
			if active:
				draw_line(p+Vector2(-w*.5,5),p+Vector2(w*.5,5),HubArt.GOLD,1.5)
			for d: int in [-1, 1] if active else []:
				var x := p.x + d * (w * 0.5 + 10)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 3, p.y - 6), Vector2(x, p.y - 10), Vector2(x + 3, p.y - 6), Vector2(x, p.y - 2)]), HubArt.GOLD)
			draw_string_outline(face, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 3, Color("#211324"))
			draw_string(face, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, color)
