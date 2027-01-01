extends Control

const UiType = preload("res://src/ui/ui_type.gd")
const Art = preload("res://src/art/procedural_pixel_factory.gd")
const Player = preload("res://src/entities/player/player_controller.gd")
const BossPatterns = preload("res://src/core/boss_patterns.gd")
const Combat = preload("res://src/core/combat_constants.gd")
const Armory = preload("res://src/art/armory_art.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")

const MOUSE_FINGER: int = -10
const NO_FINGER: int = -100
const JOYSTICK_RADIUS: float = 68.0
const RADII: Array[float] = [54.0,41.0,41.0,41.0,35.0,35.0,31.0,31.0,37.0,29.0,29.0]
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
	Vector2(-94,-86), Vector2(-82,-214), Vector2(-218,-73),
	Vector2(-203,-184), Vector2(-322,-158), Vector2(-295,-269),
	Vector2(-162,0), Vector2(-67,0), Vector2(-425,-180),
	Vector2(-162,0), Vector2(-67,0)
]

@export_range(0.72, 1.35, 0.01) var control_scale: float = 1.0
@export_range(0.20, 1.0, 0.01) var control_opacity: float = 0.80
var layout_preset: String = "phone"
var context_mode: StringName = &"training"
var joystick_mode: String = "fixed"
var _can_interact: bool = false
var _interaction: String = "互动"
var _prompt_age: float = 0.0
var _clock: float = 0.0
var _tapped: Dictionary[int,float] = {}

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
var boss: Node2D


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
	if joystick_mode != SettingsManager.joystick_mode or layout_preset != SettingsManager.touch_preset or not is_equal_approx(control_scale,SettingsManager.touch_scale):
		_cancel_all()
	joystick_mode = SettingsManager.joystick_mode
	control_scale = SettingsManager.touch_scale
	control_opacity = SettingsManager.touch_opacity
	layout_preset = SettingsManager.touch_preset
	queue_redraw()


func set_context(mode: StringName) -> void:
	_cancel_all()
	context_mode = mode
	_can_interact = false
	queue_redraw()


func set_interact_prompt(available: bool, short_label: String = "互动") -> void:
	if _can_interact == available and _interaction == short_label:
		return
	_can_interact = available
	_interaction = short_label
	_prompt_age = 0.0
	if not available and context_mode != &"training":
		for finger: int in _fingers.keys():
			if _fingers[finger] == &"interact":
				_release(finger)
	queue_redraw()


func button_visible(index: int) -> bool:
	match index:
		0,1,2,3,4: return true
		5: return context_mode != &"hub"
		6,7: return context_mode in [&"dungeon",&"boss"]
		8: return context_mode == &"training" or (_can_interact and context_mode in [&"hub",&"dungeon"])
		9,10: return context_mode != &"hub"
	return false


# Hand off only a live movement contact. Releases received during the
# deferred door crossing must win over a stale position from the last tick.
class Stick extends RefCounted:
	var finger: int
	var start: Vector2
	var origin: Vector2
	var travel: Vector2
	var mode: String


func active_stick() -> Stick:
	if _joystick_id == NO_FINGER or not overlay_visible():
		return null
	var held := Stick.new()
	held.finger = _joystick_id
	held.start = _joystick_start
	held.origin = _joystick_origin
	held.travel = _joystick_travel
	held.mode = joystick_mode
	return held


func continue_stick(held: Stick) -> void:
	if held == null or not overlay_visible() or held.mode != joystick_mode:
		return
	_joystick_id = held.finger
	_joystick_start = held.start
	_joystick_origin = held.origin
	_joystick_travel = held.travel
	_update_steering(JOYSTICK_RADIUS * _layout_scale(UiType.safe_rect(get_viewport())))


func _update_steering(radius: float) -> void:
	var direction := _joystick_travel / radius
	var magnitude := maxf((direction.length() - 0.10) / 0.90,0.0)
	InputRouter.touch_move(direction.normalized() * magnitude)
	queue_redraw()


func set_overlay(enabled: bool) -> void:
	_wanted = enabled
	InputRouter.track_touch_overlay(self,enabled)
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


func covers_label(box: Rect2) -> bool:
	if not overlay_visible():
		return false
	var safe := UiType.safe_rect(get_viewport())
	var k := _layout_scale(safe)
	for i: int in ACTIONS.size():
		if not button_visible(i):
			continue
		var c := _button_center(i,safe,k)
		if c.distance_to(c.clamp(box.position,box.end)) < _radius(i)*k+7.0:
			return true
	var stick := _home(safe,k) if _joystick_id == NO_FINGER else _joystick_origin
	return stick.distance_to(stick.clamp(box.position,box.end)) < JOYSTICK_RADIUS*k+6.0


func combat_visibility(center: Vector2, radius: float, backplate: bool = true) -> float:
	if not is_instance_valid(boss) or not boss.is_visible_in_tree():
		return 1.0
	# Cover the raised weapon as well as the center of mass, at the live zoom.
	var pose := boss.get_global_transform_with_canvas()
	var reach := pose.x.length()*28.0
	var target := Geometry2D.get_closest_point_to_segment(center,pose*Vector2(0,-66),pose*Vector2(0,-4))
	var fade := lerpf(.14,1.0,smoothstep(radius+reach,radius+reach+62.0,center.distance_to(target)))
	if "pillars" in boss:
		var canvas := boss.get_canvas_transform()
		for p: Dictionary in boss.get(&"pillars"):
			if p.age<p.delay or p.age>=p.delay+p.warn+p.life:
				continue
			var feet := Vector2(p.x,BossPatterns.FLOOR_Y)
			# Scale the full warning seal into screen pixels. Keep the original
			# finger feedback, icon and lettering on the smaller footprint.
			var extent := 38.0 if backplate else 22.0
			var half := BossPatterns.PILLAR_WIDTH*.5*canvas.x.length() if backplate else 26.0
			var tip := feet - Vector2(0,BossPatterns.PILLAR_HEIGHT if p.age>=p.delay+p.warn else extent)
			var point := Geometry2D.get_closest_point_to_segment(center,canvas*feet,canvas*tip)
			fade = minf(fade,lerpf(.22,1.0,smoothstep(radius+half,radius+half+50,center.distance_to(point))))
	return fade


func _process(delta: float) -> void:
	if visible:
		_clock += delta
		_prompt_age += delta
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not overlay_visible():
		return
	var handled: bool = false
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		InputRouter.observe_device(event)
		handled = _press(touch.index, touch.position) if touch.pressed and not touch.canceled else _release(touch.index)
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
	if what == NOTIFICATION_EXIT_TREE:
		InputRouter.track_touch_overlay(self,false)
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE]:
		if _joystick_id != NO_FINGER or not _fingers.is_empty():
			_cancel_all()


func _draw() -> void:
	if not visible or _font == null or not is_instance_valid(player):
		return
	var safe := UiType.safe_rect(get_viewport())
	var k := _layout_scale(safe)
	var hero := player.get_global_transform_with_canvas() * Vector2(0,-25)
	_draw_stick(safe,k)
	for index: int in ACTIONS.size():
		if button_visible(index):
			_draw_key(index,_button_center(index,safe,k),hero,k)


func stick_visibility(anchor: Vector2, radius: float) -> float:
	if not is_instance_valid(player): return 1.0
	var world := player.get_global_transform_with_canvas()
	var body := Geometry2D.get_closest_point_to_segment(anchor,world*Vector2(0,-29),world*Vector2(0,-1))
	return lerpf(.14,1.0,smoothstep(radius*.68,radius+54,anchor.distance_to(body)))


func _draw_stick(safe: Rect2,k: float) -> void:
	var held := _joystick_id != NO_FINGER
	var anchor := _joystick_origin if held else _home(safe,k)
	var radius := JOYSTICK_RADIUS*k
	var alpha := control_opacity * (0.48 if not held and joystick_mode == "floating" else 1.0)
	var visibility := minf(stick_visibility(anchor,radius),combat_visibility(anchor,radius))
	var ink := Color("#0d1827",0.65*alpha*visibility)
	alpha *= lerpf(.22,1.0,visibility)
	var axis := InputRouter.axis() if held else Vector2.ZERO
	var down := Player._is_intentional_down(axis)
	draw_circle(anchor,radius,ink,true,-1,true)
	draw_arc(anchor,radius,0,TAU,64,Color(JADE,0.58*alpha),2.0,true)
	draw_arc(anchor,radius-7*k,0,TAU,56,Color(JADE,0.24*alpha),1.0,true)
	if axis.length_squared() > 0.01:
		var mid := axis.angle()
		var tint := ACCENT if down else JADE
		draw_arc(anchor,radius-6*k,mid-0.62,mid+0.62,24,Color(tint,alpha*0.82),8*k,true)
		draw_arc(anchor,radius+3*k,mid-0.45,mid+0.45,20,Color(tint,alpha),2*k,true)
	for dir: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		var lit := dir == Vector2.DOWN and down
		var tip := anchor + dir * (radius + (13 if lit else -9)*k)
		var base := tip-dir*(13 if lit else 8)*k
		var side := dir.orthogonal()*(10 if lit else 6)*k
		draw_colored_polygon(PackedVector2Array([tip,base+side,base-side]),Color(ACCENT if lit else JADE,alpha))
	var knob := anchor + _joystick_travel * 0.62
	alpha *= lerpf(.53,1.0,visibility)
	draw_circle(knob,27*k,Color("#091324",alpha*0.8),true,-1,true)
	draw_circle(knob,24*k,Color(ACCENT if down else JADE,alpha*(0.86 if held else 0.52)),true,-1,true)
	draw_arc(knob,21*k,-2.65,-0.45,24,Color(BUTTON_TEXT,alpha*0.78),1.8*k,true)


func _draw_key(index: int, center: Vector2, hero: Vector2,k: float) -> void:
	var held := _fingers.values().has(_action(index))
	var flash := maxf(0.0,1.0-(_clock-_tapped.get(index,-1.0))/0.12)
	var interact := index == 8 and context_mode != &"training"
	var remaining := _remaining(index)
	var charged := index == 5 and remaining <= 0
	var beat := 0.5+0.5*sin(_clock*5.0)
	var opacity := control_opacity
	var pressure := 1.0 if held else flash
	var radius := _radius(index) * k * (1.0-0.08*pressure)
	var visibility := 1.0
	var plate := 1.0
	if not interact:
		var player_fade := lerpf(0.23,1.0,smoothstep(radius,radius+62*k,center.distance_to(hero)))
		visibility = minf(combat_visibility(center,radius,false),player_fade)
		if held: visibility = maxf(visibility,.45)
		plate = visibility if held else minf(visibility,combat_visibility(center,radius))
		opacity *= visibility
		if (index == 5 and not charged) or (context_mode == &"hub" and index == 4):
			opacity *= 0.61
	var tint := ACCENT if index in [0,4,5] or interact else JADE
	if interact:
		radius *= lerpf(0.80,1.0,smoothstep(0,0.15,_prompt_age))
		opacity = maxf(opacity,0.84)
	if charged or interact:
		var glow := Color("#ffb95a",(0.32+0.24*beat)*plate)
		draw_arc(center,radius+(4+beat*3)*k,0,TAU,52,glow,3.2*k,true)
		draw_circle(center,radius,Color("#a22623" if charged else "#97401d",0.91*plate),true,-1,true)
	else:
		draw_circle(center,radius,Color("#101826" if index != 0 else "#301d25",0.83*opacity*plate/visibility),true,-1,true)
	if pressure > 0:
		draw_circle(center,radius,Color(tint,0.32*pressure*visibility),true,-1,true)
		draw_arc(center,radius+(1.0-flash)*7*k,0,TAU,48,Color(BUTTON_TEXT,maxf(pressure,flash)),2.4*k,true)
	draw_arc(center,radius,0,TAU,56,Color(tint,opacity*(1.0 if index < 4 or interact or charged else 0.78)),2*k,true)
	if index == 1:
		for n: int in 2:
			var from := -2.58+n*1.06
			var lit := n < 2-player.air_jumps_used
			draw_arc(center,radius+4*k,from,from+0.94,18,Color("#0b131a",opacity),6*k,true)
			draw_arc(center,radius+4*k,from,from+0.94,18,Color(JADE if lit else Color("#716768"),opacity),3.7*k,true)
	else:
		draw_arc(center,radius-4*k,-2.45,-0.68,28,Color(tint,opacity*0.56),1.3*k,true)
	if remaining > 0 and remaining < 1:
		draw_arc(center,radius-4*k,-PI*0.5,-PI*0.5+TAU*(1-remaining),52,Color(ACCENT,opacity),3*k,true)
	var rounds := ammo_state(index)
	if rounds.y > 0:
		_draw_magazine(center, radius, k, opacity, rounds)
	var icon := _icon(index)
	var label := _caption(index)
	var px := 26 if index == 1 else (18 if index < 6 or interact else 16)
	var baseline := 0.0
	if icon != null:
		var half_side := radius * (0.49 if index in [6,7] else 0.54)
		var origin := center - Vector2(half_side, half_side + 8*k)
		draw_texture_rect(icon,Rect2(origin,Vector2.ONE*half_side*2),false,Color(Color.WHITE,opacity*(0.46 if remaining > 0 else 1.0)))
		baseline = radius*0.46
		px = 18 if index == 0 else (13 if index in [6,7] else 15)
		if index in [6,7]:
			var badge := center-Vector2(radius*0.75,radius*0.72)
			draw_circle(badge,10*k,Color("#172734",opacity),true,-1,true)
			_label("Ⅰ" if index == 6 else "Ⅱ",badge,roundi(13*k),Color(JADE,opacity))
	if interact and context_mode == &"hub":
		_label("出发" if label == "出发闯关" else "互动",center-Vector2(0,10*k),roundi(16*k),Color("#ffe3a2"))
		_label("闯关" if label == "出发闯关" else label,center+Vector2(0,10*k),roundi(18*k),BUTTON_TEXT)
	else:
		_label(label,center+Vector2(0,baseline),roundi(px*k),Color(BUTTON_TEXT,minf(1.0,opacity*1.18)))


func _label(label: String, center: Vector2, px: int, tint: Color) -> void:
	var w := _font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var at := (center+Vector2(-w*0.5,px*0.35)).round()
	draw_string_outline(_font,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,3,Color("#0c0b14",tint.a*0.86))
	draw_string(_font,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)


func _action(index: int) -> StringName:
	if not button_visible(index):
		return &""
	if context_mode in [&"dungeon",&"boss"]:
		match index:
			6: return &"gadget_1"
			7: return &"gadget_2"
			9: return &"use_flask"
			10: return &"swap_weapons"
	return ACTIONS[index]


func ammo_state(index: int) -> Vector2i:
	if index not in [0,3] or not is_instance_valid(player): return Vector2i.ZERO
	var slot := 0 if index == 0 else 1
	var id: StringName = player.state.weapon_slots[slot]
	return Vector2i(player.ammunition(slot), int(Weapons.CAPACITY.get(id,0)))


func _draw_magazine(center: Vector2, radius: float, k: float, opacity: float, rounds: Vector2i) -> void:
	var arc := 2.54 / float(rounds.y)
	for i: int in rounds.y:
		var a := -2.84 + i * arc
		var tint := JADE if i < rounds.x else Color("#60474b")
		draw_arc(center, radius+4*k, a, a+arc-.042, 10, Color("#110f1d",opacity), 7*k, true)
		draw_arc(center, radius+4*k, a, a+arc-.042, 10, Color(tint,opacity), 4*k, true)
	var bead := center+Vector2(radius*.63,-radius*.37)
	draw_circle(bead,11*k,Color("#101322",opacity),true,-1,true)
	_label(str(rounds.x),bead,roundi(16*k),Color(JADE if rounds.x>0 else ACCENT,opacity))


func _caption(index: int) -> String:
	if index == 8 and context_mode != &"training":
		return _interaction
	if index in [0, 3]:
		var id: StringName = player.state.weapon_slots[0 if index == 0 else 1]
		if id in Weapons.GUARDS: return "弹反"
		if id in Weapons.LAUNCHERS: return "射击"
		return "副攻" if index == 3 else "攻击"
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
		return player.state.parry_cd / Combat.PARRY_COOLDOWN if player.state.weapon_slots[0 if index == 0 else 1] in Weapons.GUARDS else 0.0
	if player.in_dungeon and index in [6, 7]:
		return minf(1.0, player.state.gadget_cds[index - 6] / player.state.cooldown(index - 6))
	match ACTIONS[index]:
		&"dash": return player.state.dash_cd / Combat.DASH_COOLDOWN
		&"skill": return player.state.skill_cd / Combat.SKILL_COOLDOWN
		&"ultimate": return 1.0 - player.state.energy / Combat.ULTIMATE_ENERGY
		_: return 0.0


func _press(finger: int, at: Vector2) -> bool:
	if _modal or finger == _joystick_id or _fingers.has(finger):
		return false
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var k: float = _layout_scale(safe)
	var best_idx: int = -1
	var best_dist: float = INF
	for index: int in ACTIONS.size():
		if not button_visible(index):
			continue
		var dist: float = at.distance_to(_button_center(index, safe, k))
		if dist <= _radius(index) * k + 6.0 and dist < best_dist:
			best_dist = dist
			best_idx = index
	if best_idx >= 0:
		var action: StringName = _action(best_idx)
		_fingers[finger] = action
		_tapped[best_idx] = _clock
		InputRouter.touch_action(action, true)
		queue_redraw()
		return true
	if _joystick_id != NO_FINGER or not safe.has_point(at):
		return false
	var home := _home(safe,k)
	if joystick_mode == "fixed":
		if at.distance_to(home) > 1.55 * JOYSTICK_RADIUS * k:
			return false
		_joystick_start = home
		_joystick_origin = home
	else:
		if at.x >= safe.get_center().x or at.y < safe.position.y + 160:
			return false
		# Clamp only the drawing. Even at the very edge the first contact is neutral.
		_joystick_start = at
		var pad := JOYSTICK_RADIUS*k + 6.0
		var limits := dock_span(safe,k,layout_preset)
		var dock_left := clampf(safe.get_center().x-260.0,limits.x,maxf(limits.x,limits.y-520.0))
		var right := safe.get_center().x-pad
		if at.y+pad > safe.end.y-96:
			right = minf(right,dock_left-pad-6)
		_joystick_origin = at.clamp(safe.position+Vector2(pad,pad+94),Vector2(maxf(right,safe.position.x+pad),safe.end.y-pad))
	_joystick_id = finger
	return _drag(finger,at)


func _drag(finger: int, at: Vector2) -> bool:
	if finger == _joystick_id:
		var k: float = _layout_scale(UiType.safe_rect(get_viewport()))
		var radius: float = JOYSTICK_RADIUS * k
		var travel := (at-_joystick_start) * (1.7 if joystick_mode == "floating" else 1.0)
		_joystick_travel = travel.limit_length(radius)
		_update_steering(radius)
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
	_tapped.clear()
	if _joystick_id != NO_FINGER:
		_release(_joystick_id)
	for finger: int in _fingers.keys():
		_release(finger)


static func layout_scale_for(safe: Rect2, preset: String, scale_value: float) -> float:
	# Reserve the map and streak ribbon, two utility rows and the parry arc.
	var base := 1.06 if preset == "tablet" else 1.04
	var fit := maxf(0.6,minf((safe.size.y-210.0)/422.0,safe.size.x/855.0))
	return minf(scale_value*base,fit)


static func _spread(safe: Rect2, preset: String) -> float:
	var wide := smoothstep(1280.0,1600.0,safe.size.x)
	return (1.045 if preset == "tablet" else 1.0) * (1.0+wide*0.06)


static func dock_span(safe: Rect2, k: float, preset: String) -> Vector2:
	return Vector2(safe.position.x + (145.0+JOYSTICK_RADIUS)*k+14.0,
		safe.end.x - (absf(OFFSETS[2].x)*_spread(safe,preset)+RADII[2])*k-14.0)


static func _home(safe: Rect2,k: float) -> Vector2:
	return Vector2(safe.position.x+145*k,safe.end.y-117*k)


func _layout_scale(safe: Rect2) -> float:
	return layout_scale_for(safe, layout_preset, control_scale)


func _button_center(index: int, safe: Rect2, k: float) -> Vector2:
	var offset := OFFSETS[index] * k
	offset.x *= _spread(safe,layout_preset)
	var map_bottom := safe.position.y + 210.0
	if index >= 9:
		var top := map_bottom if context_mode == &"dungeon" else safe.position.y+103.0
		return Vector2(safe.end.x+offset.x,top+RADII[index]*k)
	if index in [6,7]:
		var y := lerpf(map_bottom+114.0*k,safe.end.y-310.0*k,0.32)
		return Vector2(safe.end.x+offset.x,y)
	return safe.end + offset


func _radius(index: int) -> float:
	return RADII[index]
