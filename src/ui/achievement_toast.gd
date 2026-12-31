extends Control
## Non-blocking queued notification banner for achievements, outfits, and weapons.
## During a boss fight, keep the health bar visible even for queued rewards.

const UiType = preload("res://src/ui/ui_type.gd")

const DISPLAY_SECONDS: float = 2.8
const FADE_IN: float = 0.22
const FADE_OUT: float = 0.30
const PAPER := Color("#fff3d9")
const SMOKE := Color("#d0c6c2")
const PLATE := Color("#161124f0")

var _active: Dictionary = {}
var _age: float = 0.0
var _font: Font
var _display: Font
var boss_active := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 60
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = UiType.font()
	_display = UiType.display_font()
	AchievementService.toast_enqueued.connect(_on_enqueued)
	AchievementService.queue_cleared.connect(_on_cleared)
	_advance()


func _on_enqueued(_entry: Dictionary) -> void:
	if _active.is_empty():
		_advance()


func _on_cleared() -> void:
	_active = {}
	_age = 0.0
	queue_redraw()


func _advance() -> void:
	_active = AchievementService.pop_toast()
	_age = 0.0
	queue_redraw()


func active_toast() -> Dictionary:
	return _active


func _process(delta: float) -> void:
	if _active.is_empty():
		if not AchievementService.pending_toasts().is_empty():
			_advance()
		return
	var dt: float = delta / maxf(Engine.time_scale, 0.001)
	_age += dt
	if _age >= DISPLAY_SECONDS:
		_advance()
		return
	queue_redraw()


func banner_rect(title: String, sub: String) -> Rect2:
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	var slide: float = (1.0 - smoothstep(0.0, FADE_IN, _age)) * 18.0
	var title_w: float = _display.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var sub_w: float = _font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var w: float = clampf(maxf(title_w, sub_w) + 56.0, 236.0, minf(392.0, safe.size.x - 40.0))
	var h: float = 68.0 if not sub.is_empty() else 52.0
	if boss_active:
		return Rect2((safe.position + Vector2(28,134-slide)).round(),Vector2(w,h))
	return Rect2(roundf(safe.get_center().x - w * 0.5), roundf(safe.position.y + 18.0 - slide), w, h)


func _draw() -> void:
	if _active.is_empty() or _font == null:
		return
	var alpha: float = clampf(_age / FADE_IN, 0.0, 1.0) * clampf((DISPLAY_SECONDS - _age) / FADE_OUT, 0.0, 1.0)
	var accent: Color = _active.get("color", Color("#ffcf83"))
	var heading: String = String(_active.get("heading", "成就解锁"))
	var title: String = String(_active.get("title", ""))
	var sub: String = String(_active.get("subtitle", ""))
	var box := banner_rect(title,sub)
	var bg := Color(PLATE, PLATE.a * alpha)
	draw_rect(box, bg)
	draw_rect(box, Color(accent, 0.85 * alpha), false, 1.5)
	draw_rect(Rect2(box.position, Vector2(4.0, box.size.y)), Color(accent, alpha))
	var gem := Vector2(box.position.x + 22.0, box.get_center().y)
	draw_colored_polygon(PackedVector2Array([
		gem + Vector2(0, -8), gem + Vector2(8, 0), gem + Vector2(0, 8), gem + Vector2(-8, 0)
	]), Color(accent, alpha))
	draw_colored_polygon(PackedVector2Array([
		gem + Vector2(0, -4), gem + Vector2(4, 0), gem + Vector2(0, 4), gem + Vector2(-4, 0)
	]), Color(PAPER, alpha))
	draw_string(_font, box.position + Vector2(38.0, 19.0), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(accent, alpha))
	draw_string(_display, box.position + Vector2(38.0, 41.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(PAPER, alpha))
	if not sub.is_empty():
		draw_string(_font, box.position + Vector2(38.0, 58.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(SMOKE, alpha))
