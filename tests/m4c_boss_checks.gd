extends "res://tests/m2_suite.gd"
## Exercise the real camera and touch layout under each required aspect ratio.

const Scene = preload("res://src/world/boss_arena.tscn")
const Arena = preload("res://src/world/boss_arena.gd")
const UiType = preload("res://src/ui/ui_type.gd")
const Art = preload("res://src/art/boss_art.gd")
const Patterns = preload("res://src/core/boss_patterns.gd")


func exercise() -> bool:
	var screen := SubViewport.new()
	screen.world_2d = World2D.new()
	screen.size = Vector2i(1280, 720)
	add_child(screen)
	var expedition := Run.new()
	expedition.start(7726, SaveManager.load_meta(1), Gen.CURRENT, 0, Run.VERSION)
	expedition.current = expedition.map.gate_id
	expedition.visits[expedition.current] = Run.Visit.new()
	expedition.enter_boss_arena()
	var arena := Scene.instantiate() as Arena
	arena.run = expedition
	arena.save_slot = 1
	screen.add_child(arena)
	arena._show_touch(true)
	var light := arena.get_node_or_null("SpiritLight") as DirectionalLight2D
	_check(light != null and light.energy > 0.0
		and (light.range_item_cull_mask & arena.player._ghost._sprite.light_mask) != 0
		and (light.range_item_cull_mask & arena.player._sprite.light_mask) == 0,
		"M4C moon-independent light reaches the spirit and leaves the player unchanged")
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1280, 960)]:
		screen.size = resolution
		await _ticks(2)
		arena._update_camera(0, true)
		arena.camera.force_update_scroll()
		var safe := UiType.safe_rect(screen)
		var plate := arena.boss_bar_rect()
		var floor_y := (arena.player.get_canvas_transform() * Vector2(0, Patterns.FLOOR_Y)).y
		var hero := Rect2(safe.position, Vector2(436, 112))
		var back := arena.hud._back_box()
		var title := Rect2(back.end.x, safe.position.y, safe.end.x - back.end.x, 115)
		var tag := "M4C Boss %s " % str(resolution)
		_check(plate.has_area() and safe.encloses(plate) and plate.end.y < safe.position.y + safe.size.y * 0.35
			and absf(plate.get_center().x - safe.get_center().x) < safe.size.x * 0.05, tag + "top center")
		_check(plate.end.y < floor_y - 160, tag + "player and boss foot contact remain clear")
		_check(not plate.intersects(hero) and not plate.intersects(back) and not plate.intersects(title),
			tag + "no vital, pause or title overlap")
		var clear := arena.touch.overlay_visible()
		for preset: String in ["phone", "tablet"]:
			arena.touch.layout_preset = preset
			var scale := arena.touch._layout_scale(safe)
			for index: int in arena.touch.ACTIONS.size():
				var center := arena.touch._button_center(index, safe, scale)
				var radius := arena.touch._radius(index) * scale + 4
				clear = clear and not plate.intersects(Rect2(center, Vector2.ZERO).grow(radius))
		_check(clear, tag + "both touch presets clear of the plate")
	arena._on_boss_poise_broken()
	_check(arena._boss_hud.get(&"_impact_left") > 0, "M4C poise break starts the gold flash")
	var distinct := true
	for pose: int in 9:
		var cold := Art.frame(pose, 1)
		var blood := Art.frame(pose, 2)
		distinct = distinct and cold != blood and cold.normal_texture != null and blood.normal_texture != null
	_check(distinct, "M4C independent phase art and normal maps across all nine poses")
	return true
