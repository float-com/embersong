extends Node
## M4B cross-platform packaging, mobile touch layout, CJK font fallback, and
## export preset compliance checks.

const BossArenaScene = preload("res://src/world/boss_arena.tscn")
const BossArenaScript = preload("res://src/world/boss_arena.gd")
const Generator = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Touch = preload("res://src/ui/touch_controls.gd")
const UiType = preload("res://src/ui/ui_type.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")

var assertions: int = 0
var failures: Array[String] = []
var screen: SubViewport


func run(_saves: Node) -> Dictionary:
	assertions = 0
	failures.clear()
	SettingsManager.configure_path(OS.get_temp_dir().path_join("embersong-m4b-settings.cfg"))
	SettingsManager.reset_defaults()

	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)

	await _test_tablet_and_multi_aspect_touch()
	await _test_floating_joystick_clears_dock()
	_test_android_cjk_font_fallback()
	_test_export_presets_and_asset_loader()

	SettingsManager.reset_defaults()
	screen.free()
	await get_tree().process_frame
	return {"assertions": assertions, "failures": failures}


func _check(ok: bool, detail: String) -> void:
	assertions += 1
	if not ok:
		failures.append(detail)


func _ticks(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _touch_event(vp: Viewport, finger: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = finger
	ev.position = pos
	ev.pressed = pressed
	vp.push_input(ev, true)


func _drag_event(vp: Viewport, finger: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = finger
	ev.position = pos
	vp.push_input(ev, true)


func _dock_clears_touch(dock: Rect2, touch: Touch, vp: Viewport) -> bool:
	if not dock.has_area():
		return false
	var safe: Rect2 = UiType.safe_rect(vp)
	var k: float = touch._layout_scale(safe)
	var joy_center: Vector2 = safe.end - Vector2(safe.size.x - 145.0 * k, 117.0 * k)
	var joy_r: float = Touch.JOYSTICK_RADIUS * k
	if dock.intersects(Rect2(joy_center - Vector2.ONE * joy_r, Vector2.ONE * joy_r * 2.0)):
		return false
	for idx: int in Touch.ACTIONS.size():
		var c: Vector2 = touch._button_center(idx, safe, k)
		var r: float = touch._radius(idx) * k
		if dock.intersects(Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2.0)):
			return false
	return true


func _spawn_boss_arena() -> BossArenaScript:
	var r := Run.new()
	r.start(7726, SaveManager.default_meta(), Generator.CURRENT, 0, Run.VERSION)
	r.current = r.map.gate_id
	r.visits[r.current] = Run.Visit.new()
	r.enter_boss_arena()
	r.state.equip_weapon(1, Weapons.FAN, 0, &"")
	r.state.weapon_slots.reverse()
	var arena := BossArenaScene.instantiate() as BossArenaScript
	arena.save_slot = 1
	arena.run = r
	screen.add_child(arena)
	return arena


func _test_tablet_and_multi_aspect_touch() -> void:
	var arena := _spawn_boss_arena()
	await _ticks(4)
	arena.boss.set_physics_process(false)
	arena._show_touch(true)
	var pad: Touch = arena.touch

	var all_clear: bool = true
	var all_centers_hit_self: bool = true
	var swap_vs_ult_clear: bool = true
	var bad_case: String = ""

	for vp_sz: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1280, 768), Vector2i(1280, 960)]:
		screen.size = vp_sz
		for preset: String in ["phone", "tablet"]:
			for sc: float in [1.0, 1.30]:
				SettingsManager.set_value(&"touch_preset", preset)
				SettingsManager.set_value(&"touch_scale", sc)
				var safe: Rect2 = UiType.safe_rect(screen)
				var k: float = pad._layout_scale(safe)
				var dock: Rect2 = arena.hud.ability_dock_rect()
				if not _dock_clears_touch(dock, pad, screen):
					all_clear = false
					bad_case = "dock %s %s %.2f" % [vp_sz, preset, sc]
				var c5: Vector2 = pad._button_center(5, safe, k)
				var c10: Vector2 = pad._button_center(10, safe, k)
				var r5: float = pad._radius(5) * k
				var r10: float = pad._radius(10) * k
				if c5.distance_to(c10) < (r5 + r10 + 10.0):
					swap_vs_ult_clear = false
					bad_case = "swap/ult %s %s %.2f dist=%.1f" % [vp_sz, preset, sc, c5.distance_to(c10)]
				for idx: int in Touch.ACTIONS.size():
					var pt: Vector2 = pad._button_center(idx, safe, k)
					_touch_event(screen, 1, pt, true)
					var got: StringName = pad._fingers.get(1, &"")
					var expected: StringName = pad._action(idx)
					_touch_event(screen, 1, pt, false)
					InputRouter.clear()
					if got != expected:
						all_centers_hit_self = false
						bad_case = "hit %s %s %.2f idx=%d got=%s want=%s" % [vp_sz, preset, sc, idx, got, expected]

	_check(all_clear, "M4B touch dock clears all buttons & joystick across 16:9/20:9/5:3/4:3 (%s)" % bad_case)
	_check(swap_vs_ult_clear, "M4B tablet 1.30x keeps >=10px gap between swap_weapons and ultimate (%s)" % bad_case)
	_check(all_centers_hit_self, "M4B tapping every touch button center dispatches its exact action (%s)" % bad_case)

	# Direct reproduction of M3B.3 Codex finding: 1280x768, tablet, 1.30x tapping swap center.
	screen.size = Vector2i(1280, 768)
	SettingsManager.set_value(&"touch_preset", "tablet")
	SettingsManager.set_value(&"touch_scale", 1.30)
	var safe_tab: Rect2 = UiType.safe_rect(screen)
	var k_tab: float = pad._layout_scale(safe_tab)
	var swap_pt: Vector2 = pad._button_center(10, safe_tab, k_tab)
	_touch_event(screen, 2, swap_pt, true)
	var allocated: StringName = pad._fingers.get(2, &"")
	_touch_event(screen, 2, swap_pt, false)
	InputRouter.clear()
	_check(allocated == &"swap_weapons", "M4B 1280x768 tablet 1.30x swap center allocates swap_weapons (got %s)" % allocated)

	arena.free()
	await get_tree().process_frame


func _test_floating_joystick_clears_dock() -> void:
	screen.size = Vector2i(1280, 720)
	SettingsManager.set_value(&"joystick_mode","floating",false)
	SettingsManager.set_value(&"touch_preset", "phone")
	SettingsManager.set_value(&"touch_scale", 1.0)
	var arena := _spawn_boss_arena()
	await _ticks(4)
	arena.boss.set_physics_process(false)
	arena._show_touch(true)
	var pad: Touch = arena.touch
	var dock: Rect2 = arena.hud.ability_dock_rect()

	var pos := Vector2(440.0, 650.0)
	_touch_event(screen, 1, pos, true)
	var k: float = pad._layout_scale(UiType.safe_rect(screen))
	var r: float = Touch.JOYSTICK_RADIUS * k
	var ring_box := Rect2(pad._joystick_origin - Vector2.ONE * r, Vector2.ONE * r * 2.0)
	var center_outside: bool = not dock.has_point(pad._joystick_origin)
	var ring_clear: bool = not dock.intersects(ring_box)
	_drag_event(screen, 1, pos + Vector2(42.0, 0.0))
	var steers_right: bool = InputRouter.axis().x > 0.5
	_touch_event(screen, 1, pos + Vector2(42.0, 0.0), false)
	InputRouter.clear()

	_check(pad._joystick_id == Touch.NO_FINGER and center_outside and ring_clear and steers_right,
		"M4B floating joystick at (440,650) clears ability dock while preserving directional steering")

	arena.free()
	await get_tree().process_frame


func _test_android_cjk_font_fallback() -> void:
	var ui_font: Font = UiType.font()
	var sys: SystemFont = ui_font as SystemFont
	var has_sans: bool = sys != null and sys.font_names.has("sans-serif")
	var has_fallback: bool = sys != null and sys.allow_system_fallback and not sys.fallbacks.is_empty()
	_check(has_sans and has_fallback,
		"M4B UiType.font() enables Android sans-serif + bundled CJK FontFile fallback")

	var bundled: Font = UiType._bundled_cjk_fallback()
	var sample: String = "烬火长歌胡桃往生堂无妄煞影弹反换手安神血梅香"
	var all_glyphs: bool = bundled != null
	if all_glyphs:
		for i: int in sample.length():
			if not bundled.has_char(sample.unicode_at(i)):
				all_glyphs = false
				break
	_check(all_glyphs, "M4B bundled Noto Sans SC fallback covers core Chinese UI glyphs")


func _test_export_presets_and_asset_loader() -> void:
	var cfg := ConfigFile.new()
	var loaded: Error = cfg.load("res://export_presets.cfg")
	var filters_ok: bool = loaded == OK
	if filters_ok:
		for sec: String in ["preset.0", "preset.1"]:
			var inc: String = String(cfg.get_value(sec, "include_filter", ""))
			var exc: String = String(cfg.get_value(sec, "exclude_filter", ""))
			for req: String in ["assets/sprites/*.json", "assets/sprites/hutao/*.png", "assets/scenery/*.png", "assets/fonts/*", "assets/shaders/*"]:
				if not inc.contains(req):
					filters_ok = false
			for ban: String in ["tools/*", "tests/*", "docs/*", "*.pmx", "*.blend", "override.cfg"]:
				if not exc.contains(ban):
					filters_ok = false
	_check(filters_ok, "M4B export_presets.cfg includes runtime sprites/scenery/fonts and excludes tools/tests/docs/models")

	var sky: Image = Pixel.load_image("res://assets/scenery/moon_pass.png")
	var hero: Image = Pixel.load_image("res://assets/sprites/hutao/player_idle_0.png")
	var has_palette_marker: bool = false
	if hero != null and hero.get_size() == Vector2i(128, 96):
		for y: int in hero.get_height():
			for x: int in hero.get_width():
				var px: Color = hero.get_pixel(x, y)
				if px.a > 0.5 and absf(px.b - 253.0 / 255.0) < 0.004:
					has_palette_marker = true
					break
			if has_palette_marker:
				break
	_check(sky != null and not sky.is_empty() and hero != null and hero.get_size() == Vector2i(128, 96) and has_palette_marker,
		"M4B Pixel.load_image loads moon_pass.png and lossless 128x96 palette-encoded Hu Tao frames")
