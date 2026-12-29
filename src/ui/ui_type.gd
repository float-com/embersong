extends RefCounted

static var _font: Font
static var _display: Font
static var _numbers: Font


static func font() -> Font:
	if _font != null:
		return _font
	for path: String in ["res://assets/fonts/ui.ttf", "res://assets/fonts/ui.otf"]:
		if ResourceLoader.exists(path, "Font"):
			_font = ResourceLoader.load(path, "Font") as Font
			if _font != null:
				return _font
		elif FileAccess.file_exists(path):
			var font_file := FontFile.new()
			if font_file.load_dynamic_font(path) == OK:
				_font = font_file
				return _font
	var system: SystemFont = SystemFont.new()
	system.font_names = PackedStringArray([
		"Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC", "Noto Sans SC",
		"Droid Sans Fallback", "Microsoft YaHei", "SimHei"
	])
	_font = system
	return _font


static func display_font() -> Font:
	if _display == null:
		var display := SystemFont.new()
		display.font_names = PackedStringArray(["KaiTi", "STKaiti", "Kaiti SC", "Noto Serif SC", "Songti SC", "SimSun"])
		display.font_weight = 600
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
