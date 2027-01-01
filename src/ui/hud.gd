extends Control

signal back_requested

const Compact = preload("res://src/ui/mobile_vitals.gd")
const Art = preload("res://src/art/procedural_pixel_factory.gd")
const UiType = preload("res://src/ui/ui_type.gd")
const Touch = preload("res://src/ui/touch_controls.gd")
const Feedback = preload("res://src/ui/ui_feedback.gd")
const OutfitCatalog = preload("res://src/core/outfit_catalog.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Armory = preload("res://src/art/armory_art.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const Constants = preload("res://src/core/combat_constants.gd")
const Player = preload("res://src/entities/player/player_controller.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const VIGNETTE = preload("res://assets/shaders/low_hp_vignette.gdshader")
const SHOCKWAVE = preload("res://assets/shaders/shockwave.gdshader")

const TEXT: Color = Color("#fff3d9")
const MUTED: Color = Color("#d1c2b6")
const GOLD: Color = Color("#ffcf83")
const JADE: Color = Color("#abecdc")
const BORDER: Color = Color("#ad7959")
const PLATE: Color = Color("#170f1dea")
const SHADOW: Color = Color("#120d1d")

class Floater extends RefCounted:
	var at: Vector2
	var message: String
	var color: Color
	var size_px: int
	var age: float = 0.0
	var lifetime: float
	var bubble: bool

class AbilitySlot extends RefCounted:
	var kind: StringName
	var slot_index: int = -1
	var item_id: StringName
	var action: StringName
	var rounds := Vector2i.ZERO
	var role: StringName
	var label: String
	var key_label: String
	var icon: CanvasTexture
	var icon_key: StringName = &""
	var cooldown: float = 0.0
	var duration: float = 0.0
	var active: bool = false
	var rank: int = 0
	var affix: StringName = &""
	var schools: Array[int] = []
	var has_synergy: bool = false

var player: Player
var dummy: Enemy
var custom_header: String = ""
var custom_subline: String = ""
var custom_controls_hint: String = ""
var controls_hint_provider: Callable = Callable()
var back_label: String = "返回"
var hide_training_hints: bool = false
var _font: Font
var _display: Font
var _numbers: Font
var _portrait: TextureRect
var _outfit: OutfitCatalog.Outfit
var _clock: float = 0.0
var _vignette: ColorRect
var _shockwave: ColorRect
var _shock_origin: Vector2
var _wave_age: float = 1.0
var _floaters: Array[Floater] = []
var _notice_text: String = ""
var _notice_left: float = 0.0
var _bubbles_enabled: bool = true
var _touch_shown: bool = false
var _outfit_preview: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = UiType.font()
	_display = UiType.display_font()
	_numbers = UiType.numeric_font()
	_vignette = _overlay(VIGNETTE, -1)
	_shockwave = _overlay(SHOCKWAVE, -2)
	_portrait = TextureRect.new()
	_portrait.name = "HuTaoPortrait"
	_portrait.mouse_filter = MOUSE_FILTER_IGNORE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.size = Vector2(96, 96)
	add_child(_portrait)
	SettingsManager.ensure_loaded()
	_bubbles_enabled = SettingsManager.combat_bubbles
	_on_outfit(player.state.outfit_id)
	GameEvents.outfit_changed.connect(_on_outfit)
	GameEvents.damage_number.connect(_on_damage)
	GameEvents.combat_bubble.connect(_on_bubble)
	GameEvents.shockwave_requested.connect(_on_wave)
	GameEvents.achievement_unlocked.connect(_on_achievement)
	SettingsManager.settings_changed.connect(_sync_settings)


func _sync_settings() -> void:
	SettingsManager.ensure_loaded()
	_bubbles_enabled = SettingsManager.combat_bubbles
	if not _bubbles_enabled:
		for i: int in range(_floaters.size() - 1, -1, -1):
			if _floaters[i].bubble:
				_floaters.remove_at(i)
	queue_redraw()


func toggle_bubbles() -> void:
	_bubbles_enabled = not _bubbles_enabled
	SettingsManager.set_value(&"combat_bubbles", _bubbles_enabled)
	if not _bubbles_enabled:
		for i: int in range(_floaters.size() - 1, -1, -1):
			if _floaters[i].bubble:
				_floaters.remove_at(i)
	notice("战斗气泡已开启" if _bubbles_enabled else "战斗气泡已关闭")


func reset_feedback() -> void:
	_floaters.clear()
	_notice_left = 0.0
	_outfit_preview = 0.0
	_wave_age = 1.0
	_shockwave.hide()
	_vignette.hide()


func set_touch_shown(enabled: bool) -> void:
	_touch_shown = enabled
	_sync_portrait()
	queue_redraw()


func _on_outfit(id: StringName) -> void:
	if _outfit != null:
		_outfit_preview = 1.5
	_outfit = OutfitCatalog.get_outfit(id)
	_portrait.texture = Art.portrait(_outfit.portrait_id)
	_portrait.modulate = Color.WHITE
	_portrait.material = null
	if _portrait.texture.get_width() == Art.PLAYER_DRAW_SIZE.x:
		_portrait.material = Art.palette_material(_outfit.palette)


func notice(message: String) -> void:
	_notice_text = message
	_notice_left = 2.3


func _process(delta: float) -> void:
	_clock += delta
	var elapsed: float = delta / maxf(Engine.time_scale, 0.001)
	_sync_portrait()
	_notice_left = maxf(0.0, _notice_left - elapsed)
	_outfit_preview = maxf(0.0, _outfit_preview - elapsed)
	for index: int in range(_floaters.size() - 1, -1, -1):
		var floater: Floater = _floaters[index]
		floater.age += elapsed
		if floater.age >= floater.lifetime:
			_floaters.remove_at(index)
	_vignette.visible = player.state.is_low_hp() and player.state.hp > 0.0
	_wave_age += elapsed
	if _wave_age < 0.46:
		var shader: ShaderMaterial = _shockwave.material as ShaderMaterial
		shader.set_shader_parameter(&"center", (player.get_canvas_transform() * _shock_origin) / size)
		shader.set_shader_parameter(&"progress", _wave_age / 0.46)
		_shockwave.show()
	else:
		_shockwave.hide()
	queue_redraw()


func dock_visible() -> bool:
	return not _touch_shown or InputRouter.active_device == &"gamepad"


func vitals_rect() -> Rect2:
	var safe := UiType.safe_rect(get_viewport())
	return Rect2(safe.position,Vector2(438,113) if dock_visible() else Vector2(324,114))


func _sync_portrait() -> void:
	if not is_instance_valid(_portrait): return
	var mobile := not dock_visible()
	_portrait.size = Vector2.ONE*(68.0 if mobile else 96.0)
	_portrait.position = UiType.safe_rect(get_viewport()).position + (Vector2(16,11) if mobile else Vector2(24,15))


func _draw() -> void:
	if not is_instance_valid(player) or _font == null:
		return
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	if dock_visible():
		_draw_vitals(safe.position + Vector2(24,16))
	else:
		Compact.draw(self,safe,player.state,player.in_dungeon)
	_draw_title(Vector2(safe.end.x - 29, safe.position.y + 20))
	if dock_visible(): _draw_abilities(Vector2(safe.get_center().x, safe.end.y - 24))
	if _outfit_preview > 0.0 and _portrait.material == null:
		_draw_outfit_preview(safe)
	if dummy != null:
		_draw_dummy(safe)
	for floater: Floater in _floaters:
		_draw_floater(floater, safe)
	if _notice_left > 0.0:
		var at: Vector2 = Vector2(safe.get_center().x, safe.position.y + 95)
		var width: float = _measure(_notice_text, 17) + 44.0
		_panel(Rect2(at.x - width * 0.5, at.y, width, 37), GOLD)
		_label(_notice_text, Vector2(at.x, at.y + 24), 17, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	if SettingsManager.show_fps:
		var fps_text: String = "%d FPS" % Engine.get_frames_per_second()
		var fps_pos := Vector2(safe.position.x + 28.0, safe.end.y - 12.0)
		_label(fps_text, fps_pos, 13, JADE, HORIZONTAL_ALIGNMENT_LEFT, _numbers)
	if player.state.hp <= 0.0 and not player.in_dungeon:
		var at: Vector2 = safe.get_center()
		_panel(Rect2(at.x - 155, at.y - 44, 310, 89), GOLD)
		_label("暂且歇息", at - Vector2(0, 4), 25, TEXT, HORIZONTAL_ALIGNMENT_CENTER, _display)
		var restart: String = "R  重置练功" if not _touch_shown else "轻触右上角「重置」"
		if InputRouter.active_device == &"gamepad":
			restart = _gamepad(&"reset") + "  重置练功"
		_label(restart, at + Vector2(0, 25), 16, MUTED, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_vitals(at: Vector2) -> void:
	var anchor: Vector2 = at + Vector2(48, 47)
	var hp_fraction: float = clampf(player.state.hp / player.state.max_hp, 0.0, 1.0)
	var rally: float = clampf(player.state.rally / player.state.max_hp, 0.0, 1.0 - hp_fraction)
	var low: bool = player.state.is_low_hp()
	var deep_red: Color = Color("#541d30") if low else Color("#341d2c")
	var x: float = at.x + 94.0
	var y: float = at.y + 38.0
	var bar_width: float = 241.0
	# Narrow tapered backing. The portrait is a separate HD layer over its frame.
	var back: PackedVector2Array = PackedVector2Array([
		at + Vector2(43, 5), at + Vector2(331, 5), at + Vector2(365, 35),
		at + Vector2(365, 62), at + Vector2(336, 82), at + Vector2(43, 82)
	])
	draw_colored_polygon(back, Color("#100f1ddf"))
	draw_line(at + Vector2(53, 5), at + Vector2(331, 5), Color("#d39c728e"), 1)
	draw_line(at + Vector2(54, 82), at + Vector2(336, 82), Color("#d39c7266"), 1)
	draw_line(at + Vector2(332, 5), at + Vector2(350, 22), BORDER, 1.0)
	draw_circle(anchor, 48.0, SHADOW, true, -1.0, true)
	draw_circle(anchor, 44.0, deep_red, true, -1.0, true)
	draw_arc(anchor, 46.0, -0.30, TAU - 0.80, 72, BORDER, 2.0, true)
	draw_arc(anchor, 43.0, 0.40, 3.66, 44, GOLD, 1.0, true)
	_label("胡桃", Vector2(x + 4, y - 8), 24, TEXT, HORIZONTAL_ALIGNMENT_LEFT, _display)
	var hp_text: String = "%d / %d" % [ceili(player.state.hp), ceili(player.state.max_hp)]
	_label(hp_text, Vector2(x + bar_width - 1, y - 9), 15, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, _numbers)
	var bar := Rect2(x + 2, y + 2, bar_width, 13)
	draw_rect(bar.grow(3.0), Color("#94664f"))
	draw_rect(bar.grow(2.0), Color("#1a1021"))
	draw_rect(bar, Color("#46313d"))
	if rally > 0.0:
		var rally_bar := Rect2(bar.position.x + bar.size.x * hp_fraction, bar.position.y, bar.size.x * rally, bar.size.y)
		draw_rect(rally_bar, Color("#ed872f"))
		draw_rect(Rect2(rally_bar.position, Vector2(rally_bar.size.x, 2)), Color("#ffd693"))
	if hp_fraction > 0.0:
		var fill: Vector2 = Vector2(roundf(bar.size.x * hp_fraction), bar.size.y)
		draw_rect(Rect2(bar.position, fill), Color("#b6243d") if not low else Color("#dd3a31"))
		draw_rect(Rect2(bar.position, Vector2(fill.x, 8)), Color("#ee4750") if not low else Color("#ff6c42"))
		draw_rect(Rect2(bar.position, Vector2(fill.x, 2)), Color("#ff9a78"))
	var mid: Vector2 = bar.position + Vector2(roundf(bar_width * 0.5), 0)
	draw_line(mid, mid + Vector2(0, 14), Color("#ffe4a7"), 2.0)
	_diamond(mid + Vector2(0, -2), 3.0, GOLD)
	_diamond(mid + Vector2(0, 15), 3.0, GOLD)
	if low or player.state.skill_active():
		var status: String = "血之灶火" if low else ""
		if player.state.skill_active():
			status += "   彼岸蝶舞 %.1fs" % player.state.skill_left
		_label(status.strip_edges(), Vector2(x + 6, y + 37), 14, GOLD)
	elif player.state.parry_crit_left > 0.0:
		_label("弹反   下一击必暴", Vector2(x + 6, y + 37), 14, JADE)
	else:
		_label("安神秘法", Vector2(x + 6, y + 37), 14, MUTED)
		var energy_width: float = clampf(player.state.energy / Constants.ULTIMATE_ENERGY, 0.0, 1.0) * 139.0
		draw_rect(Rect2(x + 76, y + 30, 139, 3), Color("#354154"))
		if energy_width > 0.0:
			draw_rect(Rect2(x + 76, y + 30, energy_width, 3), JADE)
		_diamond(Vector2(x + 219, y + 31), 3, JADE)
	_draw_ultimate(at + Vector2(374, 43))


func _draw_ultimate(center: Vector2) -> void:
	var fraction: float = clampf(player.state.energy / Constants.ULTIMATE_ENERGY, 0.0, 1.0)
	var full: bool = fraction >= 1.0
	var tint: Color = GOLD if full else JADE
	draw_circle(center, 38.0, Color("#100e1ced"), true, -1.0, true)
	draw_arc(center, 37.0, 0, TAU, 68, BORDER, 1.6, true)
	draw_arc(center, 31.0, 0, TAU, 64, Color("#384354"), 4.0, true)
	if full:
		draw_circle(center, 28.0, Color(0.63, 0.19, 0.16, 0.44 + sin(_clock * 7.0) * 0.22))
	if fraction > 0.0:
		draw_arc(center, 31.0, -PI * 0.5, -PI * 0.5 + TAU * fraction, 64, tint, 4.0, true)
	_label("%d%%" % floori(player.state.energy), center + Vector2(0, 2), 15, tint, HORIZONTAL_ALIGNMENT_CENTER, _numbers)
	var hint: String = "Q"
	if InputRouter.active_device == &"gamepad":
		hint = _gamepad(&"ultimate")
	elif _touch_shown:
		hint = "安神"
	_label(hint, center + Vector2(0, 20), 13, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_diamond(center - Vector2(0, 37), 4.0, GOLD if full else BORDER)
	_diamond(center + Vector2(0, 37), 3.0, GOLD if full else BORDER)


func _back_box() -> Rect2:
	var safe := UiType.safe_rect(get_viewport())
	var title: String = custom_header if not custom_header.is_empty() else "无妄坡 · 练功庭院"
	var disp: Font = _display if _display != null else UiType.display_font()
	var title_w: float = disp.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	var title_left: float = safe.end.x - 26.0 - title_w
	var box_x: float = minf(safe.end.x - 357.0, roundf(title_left - 18.0 - 96.0))
	return Rect2(box_x, safe.position.y + 19, 96, 45)


func _input(event: InputEvent) -> void:
	if back_requested.get_connections().is_empty() or get_tree().paused:
		return
	var at: Vector2
	if event is InputEventScreenTouch and event.pressed:
		at = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		at = (event as InputEventMouseButton).position
	else:
		return
	if _back_box().has_point(at):
		Feedback.play(self,_back_box())
		get_viewport().set_input_as_handled()
		back_requested.emit()


func _draw_title(at: Vector2) -> void:
	var touch_labels: bool = _touch_shown and InputRouter.active_device != &"gamepad"
	var touch_visible: bool = _touch_shown
	if not back_requested.get_connections().is_empty():
		var back: Rect2 = _back_box()
		var pad_back_label: String = _gamepad(&"pause") if hide_training_hints else "Back"
		var legend: String = back_label if touch_labels else (pad_back_label + " " + back_label if InputRouter.active_device == &"gamepad" else "Esc  " + back_label)
		_panel(back, GOLD)
		var lpx: int = 13 if _measure(legend, 15) > back.size.x - 14.0 else 15
		_label(legend, back.get_center() + Vector2(0, 5), lpx, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var title: String = custom_header if not custom_header.is_empty() else "无妄坡 · 练功庭院"
	var end: Vector2 = at - Vector2(6, 0)
	var b: Vector2 = end + Vector2(-304, 0)
	var bottom: float = 65.0 if touch_visible else 90.0
	draw_polygon(PackedVector2Array([
		b, end + Vector2(25, 0), end + Vector2(25, bottom), b + Vector2(0, bottom)
	]), PackedColorArray([Color("#0c142200"), Color("#0c1422ec"), Color("#0c1422ed"), Color("#0c142200")]))
	_label(title, end + Vector2(0, 25), 25, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, _display)
	draw_line(end + Vector2(-225, 36), end + Vector2(-6, 36), Color("#f5c083b4"), 1.0)
	_diamond(end + Vector2(-1, 36), 3.5, GOLD)
	if hide_training_hints:
		var line2: String = custom_subline if not custom_subline.is_empty() else _outfit.display_name
		_label(line2, end + Vector2(0, 58), 15, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		if not touch_visible:
			var sub_hint: String = "%s  暂停" % _gamepad(&"pause") if InputRouter.active_device == &"gamepad" else "Esc  暂停     F9  触控     B  气泡"
			_label(sub_hint, end + Vector2(0, 81), 13, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var change: String = "C  换装"
	if InputRouter.active_device == &"gamepad":
		change = _gamepad(&"outfit") + "  换装"
	elif touch_labels:
		change = ""
	var look: String = _outfit.display_name
	if not change.is_empty():
		look = change + "    " + look
	_label(look, end + Vector2(0, 58), 16, Color("#ffc1cf") if _outfit.training_trial else GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	if not touch_visible:
		var hint: String = "R  重置     H  压血     G  充能     F9  触控"
		if InputRouter.active_device == &"gamepad":
			hint = "%s  重置     %s  保存断点" % [_gamepad(&"reset"), _gamepad(&"record")]
		_label(hint, end + Vector2(0, 81), 13, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_outfit_preview(safe: Rect2) -> void:
	var fade: float = smoothstep(0.0, 0.28, _outfit_preview) * (1.0 - smoothstep(1.36, 1.5, _outfit_preview))
	var anchor: Vector2 = Vector2(safe.end.x - 116 + (1.0 - fade) * 38.0, safe.position.y + (253 if _touch_shown else 215))
	var tint: Color = Color(_outfit.particle_color, fade)
	var shadow := Color("#120e20", fade * 0.82)
	var extent: float = 96.0
	# Slide the portrait off the playfield if the player jumps into the corner.
	if (player.get_global_transform_with_canvas() * Vector2(0, -24)).distance_to(anchor) < 164.0:
		return
	draw_circle(anchor, extent - 10.0, shadow, true, -1.0, true)
	draw_arc(anchor, extent - 5.0, -PI, 0.75 * PI, 70, Color(GOLD, fade * 0.82), 1.0, true)
	for i: int in 3:
		var theta: float = 0.26 * i + 0.48 * _outfit_preview + PI
		_diamond(anchor + Vector2.from_angle(theta) * 93.0, 3.0 + i, tint)
	draw_texture_rect(_portrait.texture, Rect2(anchor - Vector2(96, 104), Vector2(192, 192)), false, Color(Color.WHITE, fade))
	draw_rect(Rect2(anchor + Vector2(-82, 66), Vector2(164, 34)), shadow)
	draw_line(anchor + Vector2(-82, 100), anchor + Vector2(82, 100), tint, 1.0)
	_label(_outfit.display_name, anchor + Vector2(0, 90), 23, Color(TEXT, fade), HORIZONTAL_ALIGNMENT_CENTER, _display)


func slot_role_label(slot: int) -> String:
	if is_instance_valid(player) and slot in [0, 1]:
		var id := player.state.weapon_slots[slot]
		if id in Weapons.GUARDS: return "弹反"
		if id in Weapons.LAUNCHERS: return "射击"
	return "攻击"


func controls_hint_text() -> String:
	if controls_hint_provider.is_valid():
		return String(controls_hint_provider.call())
	if InputRouter.active_device == &"gamepad":
		if not custom_controls_hint.is_empty():
			return "左摇杆  移动     %s  跳跃     %s  互动     %s  菜单" % [
				_gamepad(&"jump"), _gamepad(&"interact"), _gamepad(&"pause")
			]
		return "左摇杆  移动      %s  三连跳 / 长按滑翔      ↓ + 跳  下穿      ↓ + 攻击  落枪      %s  安神秘法" % [_gamepad(&"jump"), _gamepad(&"ultimate")]
	if _touch_shown:
		return "左摇杆移动    轻点可三连跳    摇杆向下 + 跳 下穿    向下 + 攻击 落枪"
	if not custom_controls_hint.is_empty():
		return custom_controls_hint
	return "A D  移动     空格  三连跳 / 长按滑翔     ↓ + 跳  下穿     ↓ + 攻击  落枪     Q  安神秘法     F  记录断点     B  气泡"


func ability_slots() -> Array[AbilitySlot]:
	var entries: Array[AbilitySlot] = []
	if not is_instance_valid(player):
		return entries
	var st := player.state
	# Whenever the touch overlay is visible (including mixed gamepad + F9 touch preview),
	# keep the compact 4-cell dock geometry so it clears both the left joystick and right touch buttons,
	# while still displaying gamepad button prompts when active_device == &"gamepad".
	var compact_dock: bool = _touch_shown
	var touch_labels: bool = _touch_shown and InputRouter.active_device != &"gamepad"
	var drawn_idx: int = st.active_slot()
	for i: int in 2:
		var wid: StringName = st.weapon_slots[i]
		var weapon := Weapons.get_weapon(wid)
		var is_umbrella: bool = wid in Weapons.GUARDS
		var entry := AbilitySlot.new()
		entry.kind = &"weapon"
		entry.slot_index = i
		entry.item_id = wid
		entry.action = &"attack" if i == 0 else &"parry"
		entry.role = &"parry" if is_umbrella else &"attack"
		if wid in Weapons.LAUNCHERS:
			entry.role = &"shoot"
			entry.rounds = Vector2i(player.ammunition(i),Weapons.CAPACITY[wid])
		entry.label = weapon.display_name if weapon != null else String(wid)
		entry.icon = Armory.icon(wid)
		entry.cooldown = st.parry_cd if is_umbrella else 0.0
		entry.duration = Constants.PARRY_COOLDOWN if is_umbrella else 0.0
		entry.active = i == drawn_idx and not is_umbrella
		if player.in_dungeon:
			entry.rank = st.weapon_ranks[i]
			entry.affix = st.weapon_mods[i]
			entry.schools = Synergy.weapon_schools(wid)
			entry.has_synergy = not st.weapon_synergy_list(i).is_empty()
		entry.key_label = "%.1fs" % entry.cooldown if entry.cooldown > 0.0 else ("就绪" if touch_labels else _input_label(entry.action))
		entries.append(entry)
	if player.in_dungeon:
		for g: int in 2:
			var gid: StringName = st.gadget_slots[g]
			var cd: float = st.gadget_cds[g]
			var entry := AbilitySlot.new()
			entry.kind = &"gadget"
			entry.slot_index = g
			entry.item_id = gid
			entry.action = &"gadget_1" if g == 0 else &"gadget_2"
			entry.role = &"gadget"
			entry.label = Gadgets.SHORT[gid]
			entry.icon = Armory.icon(gid)
			entry.cooldown = cd
			entry.duration = maxf(cd, st.cooldown(g))
			entry.schools = Synergy.gadget_schools(gid)
			entry.has_synergy = not st.gadget_synergy_list(g).is_empty()
			entry.key_label = "%.1fs" % cd if cd > 0.0 else ("就绪" if touch_labels else _input_label(entry.action))
			entries.append(entry)
	if not player.in_dungeon or not compact_dock:
		var dash_e := AbilitySlot.new()
		dash_e.kind = &"dash"
		dash_e.item_id = &"dash"
		dash_e.action = &"dash"
		dash_e.role = &"dash"
		dash_e.label = "化蝶"
		dash_e.icon_key = &"dash_icon"
		dash_e.cooldown = st.dash_cd
		dash_e.duration = Constants.DASH_COOLDOWN
		dash_e.key_label = "%.1fs" % st.dash_cd if st.dash_cd > 0.0 else ("就绪" if touch_labels else _input_label(&"dash"))
		entries.append(dash_e)
		var skill_e := AbilitySlot.new()
		skill_e.kind = &"skill"
		skill_e.item_id = &"skill"
		skill_e.action = &"skill"
		skill_e.role = &"skill"
		skill_e.label = "彼岸蝶舞"
		skill_e.icon_key = &"flame_icon"
		skill_e.cooldown = st.skill_cd
		skill_e.duration = Constants.SKILL_COOLDOWN
		skill_e.key_label = "%.1fs" % st.skill_cd if st.skill_cd > 0.0 else ("就绪" if touch_labels else _input_label(&"skill"))
		entries.append(skill_e)
	return entries


func _dock_layout(safe: Rect2, at: Vector2, count: int, compact_dock: bool, wide_name: bool, pad: float) -> Dictionary:
	var base_cell: float = (125.0 if compact_dock else 148.0) if (player.in_dungeon or wide_name) else (113.0 if compact_dock else 139.0)
	if not compact_dock or count <= 0:
		return {"cell": base_cell, "start_x": at.x - base_cell * float(count) * 0.5}
	if InputRouter.active_device != &"gamepad":
		base_cell = 111.0 if wide_name else 104.0
	var k := Touch.layout_scale_for(safe,SettingsManager.touch_preset,SettingsManager.touch_scale)
	var span := Touch.dock_span(safe,k,SettingsManager.touch_preset)
	var left_bound := span.x
	var right_bound := span.y
	var avail_w: float = maxf(0.0, right_bound - left_bound)
	var max_cell: float = floorf((avail_w - pad * 2.0) / float(count))
	var cell: float = clampf(minf(base_cell, max_cell), 52.0, base_cell)
	var inner_w: float = cell * float(count)
	var min_start_x: float = left_bound + pad
	var max_start_x: float = right_bound - pad - inner_w
	var desired_start_x: float = at.x - inner_w * 0.5
	var start_x: float = clampf(desired_start_x, min_start_x, max_start_x) if min_start_x <= max_start_x else (left_bound + right_bound - inner_w) * 0.5
	return {"cell": cell, "start_x": start_x}


# Keep the reserved geometry for mixed-input handoffs and floating stick limits.
# Painting the dock is gated by dock_visible().
func ability_dock_rect() -> Rect2:
	if not is_instance_valid(player):
		return Rect2()
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var at: Vector2 = Vector2(safe.get_center().x, safe.end.y - 24.0)
	var compact_dock: bool = _touch_shown
	var entries: Array[AbilitySlot] = ability_slots()
	var count: int = entries.size()
	if count == 0:
		return Rect2()
	var wide_name: bool = false
	for entry: AbilitySlot in entries:
		if entry.label.length() > 4:
			wide_name = true
			break
	var pad: float = 10.0 if player.in_dungeon else 9.0
	var layout: Dictionary = _dock_layout(safe, at, count, compact_dock, wide_name, pad)
	var cell: float = float(layout["cell"])
	var start := Vector2(float(layout["start_x"]), at.y - 61.0)
	return Rect2(start - Vector2(pad, 0.0), Vector2(cell * float(count) + pad * 2.0, 61.0))


func _draw_ability_dock(at: Vector2, show_school_pips: bool = false) -> Rect2:
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var compact_dock: bool = _touch_shown
	var entries: Array[AbilitySlot] = ability_slots()
	var count: int = entries.size()
	if count == 0:
		return Rect2()
	var wide_name: bool = false
	for entry: AbilitySlot in entries:
		if entry.label.length() > 4:
			wide_name = true
			break
	var pad: float = 10.0 if player.in_dungeon else 9.0
	var layout: Dictionary = _dock_layout(safe, at, count, compact_dock, wide_name, pad)
	var cell: float = float(layout["cell"])
	var start := Vector2(float(layout["start_x"]), at.y - 61.0)
	var dock := Rect2(start - Vector2(pad, 0.0), Vector2(cell * float(count) + pad * 2.0, 61.0))
	_panel(dock, BORDER)
	for i: int in count:
		var pos: Vector2 = start + Vector2(float(i) * cell, 0.0)
		var entry: AbilitySlot = entries[i]
		if i > 0:
			draw_line(pos + Vector2(0, 11), pos + Vector2(0, 50), Color("#694445") if player.in_dungeon else Color("#604042"), 1.0)
		_ability(pos, entry.icon_key, entry.label, entry.action, entry.cooldown, entry.duration, entry.icon, cell)
		if entry.kind == &"weapon":
			if entry.rounds.y > 0:
				var pip := pos + Vector2(36 if _touch_shown else 44, 42)
				draw_circle(pip,10,PLATE,true,-1,true)
				_label(str(entry.rounds.x),pip+Vector2(0,5),14,JADE,HORIZONTAL_ALIGNMENT_CENTER)
			if entry.rank > 0:
				var accent: Color = GOLD if entry.rank == 2 else JADE
				var badge: Vector2 = pos + Vector2(10, 9)
				draw_rect(Rect2(badge - Vector2(4, 5), Vector2(25, 17)), Color("#3d1822"))
				_label("+%d" % entry.rank, badge + Vector2(0, 8), 14, accent)
				_label(Weapons.MOD_NAMES[entry.affix], pos + Vector2(cell - 5, 46), 12, accent, HORIZONTAL_ALIGNMENT_RIGHT)
			if entry.active and (player.in_dungeon or not player.state.weapon_slots.has(Weapons.OFF_ID)):
				draw_line(pos + Vector2(9, 59), pos + Vector2(cell - 9, 59), GOLD, 2.0)
			if show_school_pips and not entry.schools.is_empty():
				_draw_school_pips(pos + Vector2(cell - 10, 12), entry.schools)
			if entry.has_synergy:
				draw_rect(Rect2(pos + Vector2(10, 48), Vector2(5, 5)), Color("#78f2dc"))
		elif entry.kind == &"gadget":
			if show_school_pips and not entry.schools.is_empty():
				_draw_school_pips(pos + Vector2(cell - 10, 12), entry.schools)
			if entry.has_synergy:
				draw_rect(Rect2(pos + Vector2(10, 48), Vector2(5, 5)), Color("#78f2dc"))
	return Rect2(start, Vector2(cell * float(count), 61.0))


func _draw_school_pips(right_top: Vector2, schools: Array[int]) -> void:
	for idx: int in schools.size():
		var pip := Rect2(right_top - Vector2(float(idx) * 9.0 + 6.0, 0.0), Vector2(6.0, 6.0))
		draw_rect(pip, Synergy.SCHOOL_COLORS[schools[idx]])


func _draw_abilities(at: Vector2) -> void:
	var dock: Rect2 = _draw_ability_dock(at, false)
	if _touch_shown or dock.size.x <= 0.0:
		return
	_label(controls_hint_text(), Vector2(at.x, dock.position.y - 13.0), 14, TEXT, HORIZONTAL_ALIGNMENT_CENTER)


func _ability(at: Vector2, icon: StringName, label: String, action: StringName, cooldown: float, duration: float, custom: CanvasTexture = null, cell_w: float = 125.0) -> void:
	var compact_dock: bool = _touch_shown
	var touch_labels: bool = _touch_shown and InputRouter.active_device != &"gamepad"
	var radius: float = clampf(cell_w * 0.145, 13.0, 17.0) if compact_dock else 21.0
	var center: Vector2 = at + Vector2((radius + 8.0) if compact_dock else 30.0, 30.0)
	draw_circle(center, radius, Color("#3d2130"), true, -1.0, true)
	draw_arc(center, radius, 0.0, TAU, 48, Color("#975d44"), 1.0, true)
	if cooldown > 0.0 and duration > 0.0:
		draw_arc(center, radius, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - clampf(cooldown / duration, 0.0, 1.0)), 48, GOLD, 2.0, true)
	var side: float = radius * 1.88
	draw_texture_rect(custom if custom != null else Art.asset(icon), Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(1, 1, 1, 0.40 if cooldown > 0.0 else 1.0))
	var pos: Vector2 = center + Vector2(radius + (6.0 if compact_dock and cell_w < 118.0 else 8.0), -2.0)
	var title_px: int = (12 if cell_w < 108.0 else 14) if compact_dock else 16
	_label(label, pos, title_px, TEXT, HORIZONTAL_ALIGNMENT_LEFT, _display)
	var state_label: String = "%.1fs" % cooldown if cooldown > 0.0 else _input_label(action)
	if touch_labels and cooldown <= 0.0:
		state_label = "就绪"
	_label(state_label, pos + Vector2(0, 18), 12, MUTED if cooldown > 0.0 else GOLD)


func _draw_dummy(safe: Rect2) -> void:
	var dps: float = dummy.damage_per_second()
	var active: bool = dummy.combo_hits > 0 or dummy.blossom.stacks > 0 or dps > 0.0
	if not active:
		var sign: Vector2 = dummy.get_global_transform_with_canvas() * Vector2(0, -37)
		if sign.x < 45.0 or sign.x > size.x - 45.0 or sign.y < 128.0 or sign.y > size.y - 130.0:
			return
		_label("练功木桩", sign - Vector2(0, 6), 14, TEXT, HORIZONTAL_ALIGNMENT_CENTER, _display)
		_diamond(sign + Vector2(0, 2), 2.4, GOLD)
		return
	var at: Vector2 = safe.position + Vector2(33, 128)
	_panel(Rect2(at, Vector2(265, 57)), BORDER)
	_label("木桩", at + Vector2(15, 22), 15, TEXT, HORIZONTAL_ALIGNMENT_LEFT, _display)
	_label("%d 连击" % dummy.combo_hits, at + Vector2(65, 22), 16, GOLD)
	_label("血梅香  ×%d" % dummy.blossom.stacks, at + Vector2(248, 22), 14, Color("#ff9292"), HORIZONTAL_ALIGNMENT_RIGHT)
	_label("单次  %.1f" % dummy.last_damage, at + Vector2(15, 44), 14, MUTED)
	_label("DPS  %.1f" % dps, at + Vector2(248, 44), 14, TEXT, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_floater(floater: Floater, safe: Rect2) -> void:
	var point: Vector2 = player.get_canvas_transform() * floater.at
	var fade: float = 1.0 - smoothstep(0.59, 1.0, floater.age / floater.lifetime)
	var rise: float = 1.0 - exp(-floater.age * 9.0)
	var tint: Color = floater.color
	tint.a *= fade
	var pixels: int = floater.size_px
	if floater.bubble:
		point = player.get_global_transform_with_canvas() * Vector2(0, -46)
		point.y -= 19.0 + 9.0 * rise
		var w: float = _measure(floater.message, pixels) + 25.0
		point.x = clampf(point.x, safe.position.x + 12.0 + w * 0.5, safe.end.x - 12.0 - w * 0.5)
		point.y = maxf(point.y, safe.position.y + 27.0)
		var back := Color(0.105, 0.065, 0.10, 0.87 * fade)
		draw_rect(Rect2(point.x - w * 0.5, point.y - 23.0, w, 31.0), back)
		draw_colored_polygon(PackedVector2Array([point + Vector2(-5, 8), point + Vector2(6, 8), point + Vector2(-3, 14)]), back)
		_label(floater.message, point, pixels, tint, HORIZONTAL_ALIGNMENT_CENTER)
		return
	point.y -= 47.0 + 27.0 * rise + 30.0 * floater.age
	if floater.message.begins_with("+"):
		point.x -= 55
	if floater.message == "弹反":
		point.x += 64.0 * player.facing
	point.x += 14.0 * rise
	var burst: float = 1.0 + 0.40 * sin(clampf(floater.age / 0.16, 0.0, 1.0) * PI)
	pixels = roundi(pixels * burst)
	var glyphs: Font = _numbers if floater.message[0] in "0123456789+-" else _font
	var width: float = glyphs.get_string_size(floater.message, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	if point.x < -width or point.x > size.x + width:
		return
	var margin: float = width * 0.5 + 6.0
	point.x = clampf(point.x, safe.position.x + margin, safe.end.x - margin)
	point.y = maxf(point.y, safe.position.y + pixels + 6.0)
	var origin: Vector2 = (point - Vector2(width / 2.0, 0.0)).round()
	draw_string_outline(glyphs, origin, floater.message, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 5, Color("#380e21", fade * 0.96))
	draw_string(glyphs, origin, floater.message, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)


func _label(value: String, at: Vector2, pixels: int, tint: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, font: Font = null) -> void:
	var start: Vector2 = at
	var face: Font = _font if font == null else font
	if align != HORIZONTAL_ALIGNMENT_LEFT:
		var measure: float = face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
		start.x -= measure * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
	draw_string_outline(face, start.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 3, Color(SHADOW, tint.a * 0.87))
	draw_string(face, start.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)


func _measure(value: String, pixels: int) -> float:
	return _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x


func _diamond(at: Vector2, radius: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		at - Vector2(radius, 0), at - Vector2(0, radius),
		at + Vector2(radius, 0), at + Vector2(0, radius)
	]), tint)


func _panel(box: Rect2, accent: Color) -> void:
	var a: Vector2 = box.position
	var b: Vector2 = box.end
	var corners := PackedVector2Array([
		a + Vector2(10, 0), Vector2(b.x - 10, a.y), Vector2(b.x, a.y + 10),
		b - Vector2(0, 10), b - Vector2(10, 0), Vector2(a.x + 10, b.y),
		Vector2(a.x, b.y - 10), a + Vector2(0, 10), a + Vector2(10, 0)
	])
	draw_colored_polygon(corners, PLATE)
	draw_polyline(corners, Color(accent, 0.80), 1.0, true)
	draw_line(a + Vector2(11, 3), Vector2(b.x - 11, a.y + 3), Color(accent, 0.32))
	_diamond(Vector2(a.x, box.get_center().y), 4.0, accent)
	_diamond(Vector2(b.x, box.get_center().y), 4.0, accent)


func _overlay(shader: Shader, depth: int) -> ColorRect:
	var overlay: ColorRect = ColorRect.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.z_index = depth
	var shader_material: ShaderMaterial = ShaderMaterial.new()
	shader_material.shader = shader
	overlay.material = shader_material
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.hide()
	if shader == VIGNETTE:
		shader_material.set_shader_parameter(&"intensity", 0.77)
	return overlay


func _on_wave(origin: Vector2, strength: float) -> void:
	_shock_origin = origin
	_wave_age = 0.0
	(_shockwave.material as ShaderMaterial).set_shader_parameter(&"strength", strength)


func _on_damage(at: Vector2, amount: float, kind: StringName) -> void:
	var message: String = str(roundi(amount))
	var tint: Color = TEXT
	var pixels: int = 20
	match kind:
		&"critical":
			message += "!"
			tint = GOLD
			pixels = 27
		&"blossom":
			tint = Color("#ff797c")
			pixels = 17
		&"burn":
			tint = Color("#ff9d42")
			pixels = 17
		&"hurt":
			message = "-%d" % roundi(amount)
			tint = Color("#ff8f79")
		&"parry":
			message = "弹反" if amount <= 0.0 else "反弹 %d" % roundi(amount)
			tint = JADE
		&"wall":
			message = "撞墙 %d" % roundi(amount)
			tint = GOLD
		&"heal":
			message = "+%d" % roundi(amount)
			tint = Color("#aee1a0")
	# Fix the label at the point of impact. A dive can put the target directly
	# beneath the hat, so leave space for the whole silhouette and any dialogue.
	var offset: Vector2 = at - player.global_position
	if kind not in [&"heal", &"parry"] and absf(offset.x) < 24.0 and offset.y > -32.0:
		at.y = player.global_position.y - 32.0
		for existing: Floater in _floaters:
			if existing.bubble:
				var side: float = signf(offset.x) if absf(offset.x) > 3.0 else player.facing
				at.x = player.global_position.x + side * 34.0
				break
	_spawn_floater(at, message, tint, pixels, 0.72, false)


func _on_bubble(at: Vector2, message: String) -> void:
	if _bubbles_enabled:
		for index: int in range(_floaters.size() - 1, -1, -1):
			if _floaters[index].bubble:
				_floaters.remove_at(index)
		_spawn_floater(at, message, TEXT, 17, 1.3, true)


func _on_achievement(id: StringName) -> void:
	if id == &"first_parry":
		notice("成就解锁 · 首次完美弹反")


func _spawn_floater(at: Vector2, message: String, tint: Color, pixels: int, lifetime: float, bubble: bool) -> void:
	var floater: Floater = Floater.new()
	floater.at = at
	floater.message = message
	floater.color = tint
	floater.size_px = pixels
	floater.lifetime = lifetime
	floater.bubble = bubble
	if _floaters.size() >= 32:
		_floaters.pop_front()
	_floaters.append(floater)


func _input_label(action: StringName) -> String:
	if InputRouter.active_device != &"gamepad" and _touch_shown:
		return "触控"
	if InputRouter.active_device == &"gamepad":
		if action in [&"gadget_1", &"gadget_2"]:
			var left: bool = action == &"gadget_1"
			match InputRouter.gamepad_family():
				&"playstation": return "L2" if left else "R2"
				&"nintendo": return "ZL" if left else "ZR"
				_: return "LT" if left else "RT"
		return _gamepad(action)
	match action:
		&"gadget_1": return "1"
		&"gadget_2": return "2"
		&"attack": return "左键 / J"
		&"parry": return "右键 / K"
		&"dash": return "Shift / L"
		&"swap_weapons": return "X"
		&"interact": return "F"
		&"use_flask": return "R"
		&"pause": return "Esc"
		&"jump": return "空格"
		&"ultimate": return "Q"
		_: return "E"


func _gamepad(action: StringName) -> String:
	var family: StringName = InputRouter.gamepad_family()
	match action:
		&"attack":
			return "□" if family == &"playstation" else ("Y" if family == &"nintendo" else "X")
		&"dash":
			return "○" if family == &"playstation" else ("A" if family == &"nintendo" else "B")
		&"parry":
			return "R1" if family == &"playstation" else ("R" if family == &"nintendo" else "RB")
		&"skill":
			return "L1" if family == &"playstation" else ("L" if family == &"nintendo" else "LB")
		&"outfit", &"swap_weapons":
			return "R3" if family != &"xbox" else "RS"
		&"jump":
			return InputRouter.confirm_button()
		&"ultimate":
			return "△" if family == &"playstation" else ("X" if family == &"nintendo" else "Y")
		&"record", &"interact":
			return "L3" if family != &"xbox" else "LS"
		&"use_flask":
			return "↑"
		&"pause":
			return "OPTIONS" if family == &"playstation" else ("＋" if family == &"nintendo" else "MENU")
		_:
			return "OPTIONS" if family == &"playstation" else ("＋" if family == &"nintendo" else "MENU")
