extends RefCounted

const BUNDLED_CJK_FALLBACK: String = "res://assets/fonts/noto_sans_sc_fallback.otf"

static var _font: Font
static var _display: Font
static var _numbers: Font
static var _cjk_fallback: Font
static var _cjk_checked: bool = false


static func _load_font_file(path: String) -> Font:
	if ResourceLoader.exists(path, "Font"):
		var loaded := ResourceLoader.load(path, "Font") as Font
		if loaded != null:
			return loaded
	if FileAccess.file_exists(path):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if not bytes.is_empty():
			var font_file := FontFile.new()
			font_file.data = bytes
			return font_file
	return null


static func _bundled_cjk_fallback() -> Font:
	if not _cjk_checked:
		_cjk_checked = true
		_cjk_fallback = _load_font_file(BUNDLED_CJK_FALLBACK)
	return _cjk_fallback


static func font() -> Font:
	if _font != null:
		return _font
	for path: String in ["res://assets/fonts/ui.ttf", "res://assets/fonts/ui.otf"]:
		var custom: Font = _load_font_file(path)
		if custom != null:
			_font = custom
			return _font
	var system: SystemFont = SystemFont.new()
	system.font_names = PackedStringArray([
		"Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC", "Noto Sans SC",
		"HarmonyOS Sans SC", "MiSans", "OPPOSans", "Source Han Sans SC",
		"Droid Sans Fallback", "Microsoft YaHei", "SimHei", "sans-serif"
	])
	system.allow_system_fallback = true
	var fallback: Font = _bundled_cjk_fallback()
	if fallback != null:
		system.fallbacks = [fallback]
	_font = system
	return _font


static func display_font() -> Font:
	if _display == null:
		var display := SystemFont.new()
		display.font_names = PackedStringArray([
			"KaiTi", "STKaiti", "Kaiti SC", "Noto Serif CJK SC",
			"Noto Serif SC", "Songti SC", "SimSun"
		])
		display.font_weight = 600
		display.allow_system_fallback = true
		display.fallbacks = [font()]
		_display = display
	return _display


static func numeric_font() -> Font:
	if _numbers == null:
		var numbers := SystemFont.new()
		numbers.font_names = PackedStringArray(["Georgia", "Noto Serif", "Times New Roman"])
		numbers.font_weight = 700
		numbers.fallbacks = [font()]
		_numbers = numbers
	return _numbers


static func safe_rect(viewport: Viewport) -> Rect2:
	var bounds: Rect2 = viewport.get_visible_rect()
	if DisplayServer.get_name() == "headless" or not OS.has_feature("mobile"):
		return bounds
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var window_size: Vector2i = DisplayServer.window_get_size()
	if window_size.x <= 0 or window_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return bounds
	var screen_window: Rect2 = Rect2(Vector2(DisplayServer.window_get_position()), Vector2(window_size))
	var intersection: Rect2 = Rect2(safe).intersection(screen_window)
	if intersection.size.x <= 0.0 or intersection.size.y <= 0.0:
		return bounds
	var factor: Vector2 = bounds.size / Vector2(window_size)
	return Rect2(bounds.position + (intersection.position - screen_window.position) * factor, intersection.size * factor)
