extends Control

const UiType = preload("res://src/ui/ui_type.gd")
const Art = preload("res://src/art/procedural_pixel_factory.gd")
const Player = preload("res://src/entities/player/player_controller.gd")
const Combat = preload("res://src/core/combat_constants.gd")
const Armory = preload("res://src/art/armory_art.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")

const MOUSE_FINGER: int = -10
const NO_FINGER: int = -100
const JOYSTICK_RADIUS: float = 59.0
const ACCENT: Color = Color("#f6c289")
const JADE: Color = Color("#99dbce")
const BUTTON_TEXT: Color = Color("#fff0db")
const ACTIONS: Array[StringName] = [
	&"attack", &"jump", &"dash", &"parry", &"skill", &"ultimate",
	&"tactical_one", &"tactical_two", &"interact", &"reset_training", &"cycle_outfit"
]
const LABELS: Array[String] = ["攻击", "跳", "化蝶", "弹反", "蝶舞", "安神", "Ⅰ", "Ⅱ", "记录", "重置", "换装"]
const ICONS: Array[StringName] = [&"spear_icon", &"", &"dash_icon", &"umbrella_icon", &"flame_icon"]
const OFFSETS: Array[Vector2] = [
	Vector2(-71, -91), Vector2(-176, -66), Vector2(-153, -139),
	Vector2(-63, -185), Vector2(-139, -222), Vector2(-55, -264),
	Vector2(-214, -208), Vector2(-232, -150), Vector2(-260, -82),
	Vector2(-143, 128), Vector2(-62, 128)
]

@export_range(0.72, 1.35, 0.01) var control_scale: float = 1.0
@export_range(0.20, 1.0, 0.01) var control_opacity: float = 0.80
var layout_preset: String = "phone"

var _wanted: bool = false
var _modal: bool = false
var _fade: Tween
var _joystick_id: int = NO_FINGER
var _joystick_origin: Vector2 = Vector2.ZERO
var _joystick_start: Vector2 = Vector2.ZERO
var _joystick_travel: Vector2 = Vector2.ZERO
var _fingers: Dictionary[int, StringName] = {}
var _font: Font
var player: Player


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = UiType.font()
	resized.connect(queue_redraw)
	SettingsManager.settings_changed.connect(_sync_settings)
	_sync_settings()
	hide()


func _sync_settings() -> void:
	SettingsManager.ensure_loaded()
	control_scale = SettingsManager.touch_scale
	control_opacity = SettingsManager.touch_opacity
	layout_preset = SettingsManager.touch_preset
	queue_redraw()


func set_overlay(enabled: bool) -> void:
	_wanted = enabled
	if _fade:
		_fade.kill()
	visible = enabled and not _modal
	modulate.a = float(visible)
	set_process_input(visible)
	if not visible:
		_cancel_all()
	queue_redraw()


func set_modal(open: bool) -> void:
	if _modal == open:
		return
	_modal = open
	var active: bool = _wanted and not open
	# Stop steering before the menu gets the event, even during the fade.
	set_process_input(active)
	if open:
		_cancel_all()
	if _fade:
		_fade.kill()
	if not _wanted:
		hide()
		return
	show()
	_fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fade.tween_property(self,"modulate:a",float(active),0.15)
	if open:
		_fade.tween_callback(hide)


func overlay_visible() -> bool:
	return visible and not _modal


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not overlay_visible():
		return
	var handled: bool = false
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		handled = _press(touch.index, touch.position) if touch.pressed else _release(touch.index)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		handled = _drag(drag.index, drag.position)
	elif event is InputEventMouseButton and not OS.has_feature("mobile"):
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			handled = _press(MOUSE_FINGER, mouse.position) if mouse.pressed else _release(MOUSE_FINGER)
	elif event is InputEventMouseMotion and not OS.has_feature("mobile"):
		handled = _drag(MOUSE_FINGER, (event as InputEventMouseMotion).position)
	if handled:
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE]:
		if _joystick_id != NO_FINGER or not _fingers.is_empty():
			_cancel_all()


func _draw() -> void:
	if not visible or _font == null:
		return
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var k: float = _layout_scale(safe)
	var hero: Vector2 = player.get_global_transform_with_canvas() * Vector2(0, -25)
	var anchor: Vector2 = _joystick_origin if _joystick_id != NO_FINGER else safe.end - Vector2(safe.size.x - 145.0 * k, 117.0 * k)
	var ring: Color = Color(0.72, 0.87, 0.88, 0.37 * control_opacity)
	draw_circle(anchor, JOYSTICK_RADIUS * k, Color(0.057, 0.084, 0.12, 0.62 * control_opacity), true, -1.0, true)
	draw_arc(anchor, JOYSTICK_RADIUS * k, 0.0, TAU, 52, ring, 2.0, true)
	draw_arc(anchor, JOYSTICK_RADIUS * k - 9.0, 0.25, PI - 0.25, 20, ring, 1.0, true)
	var knob_radius: float = 23.0 * k
	var knob_padding: Vector2 = Vector2.ONE * (knob_radius + 2.0)
	var knob: Vector2 = (anchor + _joystick_travel).clamp(safe.position + knob_padding, safe.end - knob_padding)
	draw_circle(knob, knob_radius, Color(0.52, 0.76, 0.75, 0.68 * control_opacity), true, -1.0, true)
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var tip: Vector2 = anchor + dir * JOYSTICK_RADIUS * k
		var base: Vector2 = tip - dir * 8.0 * k
		var side: Vector2 = dir.orthogonal() * 4.0 * k
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), Color(JADE, control_opacity * 0.93))
	for index: int in ACTIONS.size():
		var center: Vector2 = _button_center(index, safe, k)
		var radius: float = _radius(index) * k
		var held: bool = _fingers.values().has(_action(index))
		var opacity: float = control_opacity
		if not held:
			opacity *= lerpf(0.25, 1.0, smoothstep(radius, radius + 67.0 * k, center.distance_to(hero)))
		var base: Color = Color(0.08, 0.10, 0.16, 0.87) if not held else Color(0.42, 0.29, 0.29, 0.96)
		base.a *= opacity
		var trim: Color = ACCENT if index == 0 or index == 4 or index == 5 else JADE
		trim.a = opacity * (0.98 if held else (0.37 if index in [6,7] and not player.in_dungeon else 0.71))
		draw_circle(center, radius, base, true, -1.0, true)
		draw_arc(center, radius, 0.0, TAU, 44, trim, 2.0 if index < 6 else 1.0, true)
		draw_arc(center, maxf(radius - 5.0, 4.0), -2.4, -1.6, 9, trim, 1.0, true)
		var remaining: float = _remaining(index)
		if index == 5 and remaining == 0.0:
			draw_circle(center, radius - 3.0, Color("#d44739", 0.67 * opacity), true, -1, true)
		elif remaining > 0.0 and remaining < 1.0:
			draw_arc(center, radius - 2.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - remaining), 44, Color(ACCENT, opacity), 3.0, true)
		var icon: CanvasTexture = _icon(index)
		var font_size: int = roundi((23.0 if index == 1 else 15.0) * k)
		var baseline: float = 0.0
		if icon != null:
			var half_side: float = radius * 0.56
			var origin: Vector2 = center - Vector2(half_side, half_side + 7.5 * k)
			draw_texture_rect(icon, Rect2(origin, Vector2.ONE * half_side * 2.0), false, Color(Color.WHITE, opacity * (0.4 if remaining > 0 else 1.0)))
			baseline = radius * 0.48
			font_size = roundi((14.0 if index == 0 else 12.0) * k)
		var label: String = _caption(index)
		var width: float = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var label_color: Color = BUTTON_TEXT
		label_color.a = opacity * (0.54 if index in [6,7] and not player.in_dungeon else 1.0)
		draw_string(_font, center + Vector2(-width * 0.5, baseline + font_size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, label_color)


func _action(index: int) -> StringName:
	if player.in_dungeon:
		match index:
			6: return &"gadget_1"
			7: return &"gadget_2"
			9: return &"use_flask"
			10: return &"swap_weapons"
	return ACTIONS[index]


func _caption(index: int) -> String:
	if index in [0, 3]:
		return "弹反" if player.state.weapon_slots[0 if index == 0 else 1] == Weapons.OFF_ID else "攻击"
	if player.in_dungeon:
		match index:
			6, 7: return Gadgets.SHORT[player.state.gadget_slots[index-6]]
			8: return "互动"
			9: return "饮药"
			10: return "换手"
	return LABELS[index]


func _icon(index: int) -> CanvasTexture:
	if index in [0, 3]:
		return Armory.icon(player.state.weapon_slots[0 if index == 0 else 1])
	if player.in_dungeon and index in [6, 7]:
		return Armory.icon(player.state.gadget_slots[index - 6])
	return Art.asset(ICONS[index]) if index < ICONS.size() and not ICONS[index].is_empty() else null


func _remaining(index: int) -> float:
	if index in [0, 3]:
		return player.state.parry_cd / Combat.PARRY_COOLDOWN if player.state.weapon_slots[0 if index == 0 else 1] == Weapons.OFF_ID else 0.0
	if player.in_dungeon and index in [6, 7]:
		return minf(1.0, player.state.gadget_cds[index - 6] / player.state.cooldown(index - 6))
	match ACTIONS[index]:
		&"dash": return player.state.dash_cd / Combat.DASH_COOLDOWN
		&"skill": return player.state.skill_cd / Combat.SKILL_COOLDOWN
		&"ultimate": return 1.0 - player.state.energy / Combat.ULTIMATE_ENERGY
		_: return 0.0


func _press(finger: int, at: Vector2) -> bool:
	if _modal:
		return false
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var k: float = _layout_scale(safe)
	var best_idx: int = -1
	var best_dist: float = INF
	for index: int in ACTIONS.size():
		var dist: float = at.distance_to(_button_center(index, safe, k))
		if dist <= _radius(index) * k + 4.0 and dist < best_dist:
			best_dist = dist
			best_idx = index
	if best_idx >= 0:
		var action: StringName = _action(best_idx)
		_fingers[finger] = action
		InputRouter.touch_action(action, true)
		queue_redraw()
		return true
	if _joystick_id == NO_FINGER and at.x < safe.position.x + safe.size.x * 0.43 and at.y > safe.end.y - safe.size.y * 0.57:
		_joystick_id = finger
		_joystick_start = at
		var pad: float = (JOYSTICK_RADIUS + 5.0) * k
		var min_x: float = safe.position.x + pad
		var max_x: float = safe.get_center().x - pad
		var dock_half_w: float = (125.0 * 4.0 + 20.0) * 0.5 if player.in_dungeon else (113.0 * 4.0 + 18.0) * 0.5
		var dock_left: float = maxf(safe.position.x + (145.0 + JOYSTICK_RADIUS) * k + 10.0, safe.get_center().x - dock_half_w)
		if at.y + pad > safe.end.y - 96.0:
			max_x = minf(max_x, dock_left - pad - 4.0)
		_joystick_origin = Vector2(clampf(at.x, min_x, maxf(min_x, max_x)), clampf(at.y, safe.position.y + pad, safe.end.y - pad))
		_drag(finger, at)
		return true
	return false


func _drag(finger: int, at: Vector2) -> bool:
	if finger == _joystick_id:
		var k: float = _layout_scale(UiType.safe_rect(get_viewport()))
		var radius: float = JOYSTICK_RADIUS * k
		_joystick_travel = (at - _joystick_start).limit_length(radius)
		var direction: Vector2 = _joystick_travel / radius
		var magnitude: float = maxf((direction.length() - 0.14) / 0.86, 0.0)
		InputRouter.touch_move(direction.normalized() * magnitude)
		queue_redraw()
		return true
	return _fingers.has(finger)


func _release(finger: int) -> bool:
	if finger == _joystick_id:
		_joystick_id = NO_FINGER
		_joystick_travel = Vector2.ZERO
		InputRouter.touch_move(Vector2.ZERO)
		queue_redraw()
		return true
	if not _fingers.has(finger):
		return false
	var action: StringName = _fingers[finger]
	_fingers.erase(finger)
	if not _fingers.values().has(action):
		InputRouter.touch_action(action, false)
	queue_redraw()
	return true


func _cancel_all() -> void:
	if _joystick_id != NO_FINGER:
		_release(_joystick_id)
	for finger: int in _fingers.keys():
		_release(finger)


static func layout_scale_for(safe: Rect2, preset: String, scale_value: float) -> float:
	var aspect: float = safe.size.x / maxf(safe.size.y, 1.0)
	var base: float = 0.90 if aspect > 1.72 else 1.10
	if preset == "tablet":
		base *= 1.08
	var scale: float = scale_value * base
	var spread: float = 1.16 if preset == "tablet" else 1.0
	# Keep clear vertical separation between top-right utility buttons and the
	# highest combat button ("安神") on mid-height wide screens (e.g. 1280x768 @ 1.30x).
	var max_scale: float = maxf(0.60, (safe.size.y - 242.0) / (264.0 * spread + 71.0))
	return minf(scale, max_scale)


func _layout_scale(safe: Rect2) -> float:
	return layout_scale_for(safe, layout_preset, control_scale)


func _button_center(index: int, safe: Rect2, k: float) -> Vector2:
	var spread: float = 1.16 if layout_preset == "tablet" else 1.0
	var offset: Vector2 = OFFSETS[index] * k * spread
	if index >= 9:
		if player.in_dungeon:
			return Vector2(safe.end.x + offset.x, safe.position.y + 224.0 + 15.0 * k)
		return Vector2(safe.end.x + offset.x, safe.position.y + 99.0 + 24.0 * k)
	return safe.end + offset


func _radius(index: int) -> float:
	if index == 0:
		return 44.0
	if index < 6:
		return 32.0
	return 24.0
