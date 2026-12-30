extends Node
## Directed Vulkan Mobile GPU captures for M3B:
## Wangsheng Hub, Weapon Rack, Soul Furnace, Wardrobe, 8-Outfit Same-Pose GPU Sheet,
## Archive Wall, Save Slot Menu, Settings Panel, Boss Phase 1, 3-Hit Parry Break,
## Boss Phase 2 Blood Moon + Flame Pillars, Boss Victory Reward Wall, and 20:9 F9 Touch.

const App = preload("res://src/world/embersong.gd")
const Scene = preload("res://src/world/embersong.tscn")
const Run = preload("res://src/core/dungeon_run.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Ui = preload("res://src/ui/ui_type.gd")
const BossScript = preload("res://src/entities/enemies/boss_wuwang.gd")
const Patterns = preload("res://src/core/boss_patterns.gd")

var output: String
var _ok: bool = true
var _count: int = 0


func capture(directory: String) -> bool:
	output = directory
	var orig_save: String = SaveManager.get_save_directory()
	var orig_cfg: String = SettingsManager.get_settings_path()
	var scratch: String = OS.get_temp_dir().path_join("embersong-m3b-preview-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(scratch) != OK:
		return false
	SaveManager.configure_directory(scratch)
	SettingsManager.configure_path(scratch.path_join("settings.cfg"))
	SettingsManager.reset_defaults()

	# Seed a rich realistic M3B slot 1 + slot 2 + slot 3 for Showcase captures
	var meta1: Dictionary = SaveManager.default_meta()
	meta1["soul_crystals"] = 285
	meta1["highest_heat"] = 1
	meta1["boss_kills"] = 1
	meta1["unlocked_weapons"] = [
		String(Weapons.MAIN_ID), String(Weapons.OFF_ID),
		String(Weapons.BANE), String(Weapons.BLADES), String(Weapons.FAN), String(Weapons.SCYTHE),
	]
	meta1["unlocked_outfits"] = [
		String(Outfits.DEFAULT_ID), String(Outfits.TRIAL_ID),
		String(Outfits.NETHER_ID), String(Outfits.LANTERN_ID), String(Outfits.ECLIPSE_ID),
	]
	meta1["discovered_lore"] = ["moon_ferry", "bamboo_guest"]
	meta1["titles"] = ["零伤赤蝶"]
	meta1["lifetime_stats"]["clears"] = 1
	meta1["lifetime_stats"]["kills"] = 68
	meta1["lifetime_stats"]["perfect_parries"] = 21
	meta1["achievements"] = {
		"first_homa": {"timestamp": 100.0, "progress": 1},
		"first_parry": {"timestamp": 101.0, "progress": 1},
		"first_clear_wuwang": {"timestamp": 102.0, "progress": 1},
		"golden_shield_5": {"timestamp": 103.0, "progress": 5},
	}
	MetaUpgrades.apply_level(meta1, &"flask_limit", 1)
	MetaUpgrades.apply_level(meta1, &"starting_coins", 1)
	SaveManager.save_meta(1, meta1)

	var meta2: Dictionary = SaveManager.default_meta()
	meta2["soul_crystals"] = 92
	meta2["highest_heat"] = 0
	meta2["lifetime_stats"]["runs"] = 3
	SaveManager.save_meta(2, meta2)
	var r2 := Run.new()
	r2.start(7726, meta2, Gen.CURRENT, 0, Run.VERSION)
	r2.current = "r3"
	r2.visits["r3"] = Run.Visit.new()
	SaveManager.save_run(2, r2.serialize())

	var ok_scenes: bool = await _capture_app_scenes()
	var ok_board: bool = await _capture_8_outfit_board()
	var ok_wide: bool = await _capture_ultrawide_touch()

	get_tree().paused = false
	HitstopManager.clear()
	InputRouter.clear()
	SaveManager.configure_directory(orig_save)
	SettingsManager.configure_path(orig_cfg)
	for fname: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(fname))
	DirAccess.remove_absolute(scratch)
	var passed: bool = _ok and ok_scenes and ok_board and ok_wide
	print("M3B GPU captures: ", _count, " -> ", directory, " ", "OK" if passed else "FAILED")
	return passed


func _ticks(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _snap(name: String, vp: Viewport = null) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var src: Viewport = vp if vp != null else get_viewport()
	var img: Image = src.get_texture().get_image()
	if img == null or img.save_png(output.path_join(name + ".png")) != OK:
		printerr("Failed saving M3B preview ", name)
		_ok = false
		return
	_count += 1


func _capture_app_scenes() -> bool:
	var app := Scene.instantiate() as App
	app.fixed_seed = "7726"
	add_child(app)
	await _ticks(4)

	# 1. Save Slot Management & Settings Panel from Title
	app._select(5)
	await _ticks(3)
	await _snap("m3b-slots")
	app.save_slots.dismiss()
	await _ticks(2)

	app._select(6)
	await _ticks(3)
	await _snap("m3b-settings")
	app.settings_panel.dismiss()
	await _ticks(2)

	# 2. Wangsheng Hub hall + 6 stations
	app._select(4)
	await _ticks(6)
	var hub := app.hub
	if hub == null:
		app.free()
		return false
	hub.player.position = Vector2(468.0, 239.0)
	hub.player.facing = 1.0
	hub.player.snap_companion()
	hub._update_camera(0.0, true)
	hub.camera.force_update_scroll()
	await _ticks(4)
	await _snap("m3b-hub")

	# 3. Weapon Rack modal
	hub.open_station(&"weapon_rack")
	await _ticks(3)
	await _snap("m3b-weapon-rack")
	hub._close_menu()
	await _ticks(2)

	# 4. Soul Furnace panel
	hub.open_station(&"soul_furnace")
	await _ticks(3)
	await _snap("m3b-furnace")
	hub.furnace.dismiss()
	await _ticks(2)

	# 5. Wardrobe panel (live Hu Tao + ghost preview + 8 outfits)
	hub.open_station(&"wardrobe")
	hub.wardrobe.selected_idx = 4 # crimson_eclipse!
	hub.wardrobe._sync_preview_palette()
	await _ticks(4)
	await _snap("m3b-wardrobe")
	hub.wardrobe.dismiss()
	await _ticks(2)

	# 6. Archive Wall (Hidden tab showing unlocked + locked clues)
	hub.open_station(&"archive_wall")
	hub.archive.tab = 1
	hub.archive.queue_redraw()
	await _ticks(3)
	await _snap("m3b-archive")
	hub.archive.dismiss()
	await _ticks(2)

	# 7. Boss Arena: Phase 1, 3-Hit Parry Break Kneel, Phase 2 Blood Moon + Flame Pillars, Victory Reward Wall
	var boss_run := Run.new()
	boss_run.start(7726, SaveManager.load_meta(1), Gen.CURRENT, 0, Run.VERSION)
	boss_run.current = boss_run.map.gate_id
	boss_run.visits[boss_run.current] = Run.Visit.new()
	boss_run.state.crystals = 34
	boss_run.kills = 46
	boss_run.elapsed = 178.0
	boss_run.arrival = 178.0
	boss_run.state.best_streak = 28
	boss_run.parries = 9
	boss_run.poems = ["moon_ferry", "bamboo_guest"]
	boss_run.enter_boss_arena()
	app._enter_boss_arena(boss_run)
	await _ticks(5)
	var arena := app.boss_arena
	if arena == null:
		app.free()
		return false
	arena.boss.set_physics_process(false)
	arena.player.set_physics_process(false)

	# 7a. Phase 1 Iai Windup face-off
	arena.player.position = Vector2(360.0, float(Patterns.FLOOR_Y))
	arena.player.facing = 1.0
	arena.player.state.skill_left = 7.0
	arena.player._update_visuals()
	arena.player.snap_companion()
	arena.boss.position = Vector2(532.0, float(Patterns.FLOOR_Y))
	arena.boss.facing = -1.0
	arena.boss.move = &"iai_triple"
	arena.boss._windup_left = 0.28
	arena.boss._update_visuals()
	arena._update_camera(0.0, true)
	arena.camera.force_update_scroll()
	await _ticks(4)
	await _snap("m3b-boss-p1")

	# 7b. 3-Hit Parry Break Kneel Execute Window
	arena.boss.poise = 0.0
	arena.boss.kneel_left = 1.9
	arena.boss.move = &"kneel"
	arena.boss._parry_break_count = 1
	arena.boss.health = arena.boss.maximum_hp * 0.68
	arena.boss._update_visuals()
	arena.player.position = Vector2(458.0, float(Patterns.FLOOR_Y))
	arena.player._update_visuals()
	Pixel.apply_player_frame(arena.player._sprite, &"attack_3", 3, 1.0)
	await _ticks(3)
	await _snap("m3b-boss-break")

	# 7c. Phase 2 Blood Moon + Active & Warning Flame Pillars
	arena.boss.phase = 2
	arena.boss.phase2_triggered = true
	arena.boss.kneel_left = 0.0
	arena.boss.poise = 72.0
	arena.boss.health = arena.boss.maximum_hp * 0.34
	arena.boss.move = &"teleport_backstab"
	arena.boss.move_stage = 1
	arena.boss._windup_left = 0.26
	arena.boss.position = Vector2(520.0, float(Patterns.FLOOR_Y))
	arena.boss.pillars = [
		{"x": 168.0, "delay": 0.0, "warn": 0.4, "life": 0.5, "age": 0.55, "hit_done": false},
		{"x": 310.0, "delay": 0.0, "warn": 0.4, "life": 0.5, "age": 0.62, "hit_done": false},
		{"x": 620.0, "delay": 0.0, "warn": 0.4, "life": 0.5, "age": 0.28, "hit_done": false},
		{"x": 744.0, "delay": 0.0, "warn": 0.4, "life": 0.5, "age": 0.52, "hit_done": false},
	]
	arena.boss._update_visuals()
	arena._blood_moon_blend = 1.0
	arena._apply_blood_moon_tint()
	arena.player.position = Vector2(420.0, float(Patterns.FLOOR_Y))
	arena.player._update_visuals()
	arena._update_camera(0.0, true)
	arena.camera.force_update_scroll()
	await _ticks(4)
	await _snap("m3b-boss-p2")

	# 7d. M3B Boss Victory Reward Wall
	arena.boss.pillars.clear()
	arena.run.boss_defeated = true
	arena.run.boss_hit_taken = false
	SaveManager.save_run(1, arena.run.serialize())
	arena._settle(true)
	await _ticks(4)
	await _snap("m3b-settlement")

	app.free()
	await get_tree().process_frame
	return true


func _capture_8_outfit_board() -> bool:
	var vp := SubViewport.new()
	vp.size = Vector2i(1440, 820)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)

	var root_n := Node2D.new()
	vp.add_child(root_n)
	var bg := ColorRect.new()
	bg.size = Vector2(1440, 820)
	bg.color = Color("#110e1c")
	root_n.add_child(bg)

	var title := Label.new()
	title.position = Vector2(36, 16)
	title.size = Vector2(900, 44)
	title.text = "往生堂衣柜  ·  胡桃八套装束同姿势对照"
	title.add_theme_font_override("font", Ui.display_font())
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#fff0d1"))
	root_n.add_child(title)

	var sub := Label.new()
	sub.position = Vector2(940, 22)
	sub.size = Vector2(464, 34)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sub.text = "8 槽调色板  /  分层护摩  /  小幽灵同步换装"
	sub.add_theme_font_override("font", Ui.font())
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color("#a9b8cf"))
	root_n.add_child(sub)

	var outfits: Array[Outfits.Outfit] = Outfits.all_outfits()
	var clip := Pixel.player_clip(&"idle")
	var sample_centers: Array[Vector2i] = []
	for i: int in outfits.size():
		var o: Outfits.Outfit = outfits[i]
		var col: int = i % 4
		var row: int = i / 4
		var x: float = 32.0 + float(col) * 348.0
		var y: float = 78.0 + float(row) * 356.0
		var card := ColorRect.new()
		card.position = Vector2(x, y)
		card.size = Vector2(332.0, 338.0)
		card.color = Color("#1b1729")
		root_n.add_child(card)
		var bar := ColorRect.new()
		bar.position = Vector2(x, y)
		bar.size = Vector2(332.0, 3.0)
		bar.color = o.particle_color
		root_n.add_child(bar)

		# Live layered Hu Tao sprite in exact same pose (idle frame 0)
		var holder := Node2D.new()
		holder.position = Vector2(x + 132.0, y + 216.0)
		root_n.add_child(holder)
		var body := Sprite2D.new()
		var layers: Array[Sprite2D] = []
		holder.add_child(body)
		var mat := Pixel.palette_material(o.palette)
		var encoded: bool = Pixel.apply_player_frame(body, &"idle", 0, 1.0)
		Pixel.apply_weapon_layers(body, clip, 0, layers)
		body.material = mat if encoded else null
		var zf: float = 3.2 / maxf(body.scale.x, 0.01) if clip != null else 4.0
		holder.scale = Vector2.ONE * zf

		# Ghost companion with outfit bow color
		var ghost := Sprite2D.new()
		ghost.position = Vector2(x + 258.0, y + 132.0)
		ghost.texture = Pixel.ghost_frame(0, &"idle")
		var gmat := Pixel.palette_material(o.palette)
		gmat.set_shader_parameter(&"slot_5", o.bow_color)
		ghost.material = gmat
		ghost.scale = Vector2.ONE * 4.5
		root_n.add_child(ghost)

		var nm := Label.new()
		nm.position = Vector2(x + 16.0, y + 228.0)
		nm.size = Vector2(300.0, 30.0)
		nm.text = "%d. %s" % [i + 1, o.display_name]
		nm.add_theme_font_override("font", Ui.display_font())
		nm.add_theme_font_size_override("font_size", 22)
		nm.add_theme_color_override("font_color", Color("#fff0d1"))
		root_n.add_child(nm)

		var desc := Label.new()
		desc.position = Vector2(x + 16.0, y + 260.0)
		desc.size = Vector2(300.0, 24.0)
		desc.text = o.subtitle
		desc.add_theme_font_override("font", Ui.font())
		desc.add_theme_font_size_override("font_size", 14)
		desc.add_theme_color_override("font_color", o.particle_color.lightened(0.2))
		root_n.add_child(desc)

		# 8-color palette swatches
		for s: int in 8:
			var sw := ColorRect.new()
			sw.position = Vector2(x + 16.0 + float(s) * 37.0, y + 294.0)
			sw.size = Vector2(31.0, 24.0)
			sw.color = o.palette[s]
			root_n.add_child(sw)
		sample_centers.append(Vector2i(int(x + 16.0 + 3.0 * 37.0 + 14.0), int(y + 294.0 + 12.0)))

	await get_tree().process_frame
	await get_tree().process_frame
	var img: Image = vp.get_texture().get_image()
	var saved_ok: bool = img != null and img.save_png(output.path_join("m3b-outfits-8.png")) == OK
	# GPU readback check: confirm all 8 rendered coat swatch pixels match exact palette[3]!
	var gpu_ok: bool = saved_ok
	if gpu_ok:
		var distinct: Dictionary[String, bool] = {}
		for i: int in outfits.size():
			var c: Color = img.get_pixelv(sample_centers[i])
			var expected: Color = outfits[i].palette[3]
			if absi(c.r8 - expected.r8) > 4 or absi(c.g8 - expected.g8) > 4 or absi(c.b8 - expected.b8) > 4:
				printerr("M3B 8-outfit GPU colour mismatch on ", outfits[i].id, " got=", c, " want=", expected)
				gpu_ok = false
			distinct[c.to_html(false)] = true
		if distinct.size() < 7:
			printerr("M3B 8-outfit GPU rendered coat colours not distinct enough: ", distinct.size())
			gpu_ok = false
	if gpu_ok:
		_count += 1
	vp.free()
	await get_tree().process_frame
	return gpu_ok


func _capture_ultrawide_touch() -> bool:
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 720)
	vp.world_2d = World2D.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)

	var app := Scene.instantiate() as App
	app.fixed_seed = "7726"
	vp.add_child(app)
	await _ticks(3)
	var boss_run := Run.new()
	boss_run.start(7726, SaveManager.load_meta(1), Gen.CURRENT, 1, Run.VERSION)
	boss_run.current = boss_run.map.gate_id
	boss_run.visits[boss_run.current] = Run.Visit.new()
	boss_run.enter_boss_arena()
	app._enter_boss_arena(boss_run)
	await _ticks(4)
	var arena := app.boss_arena
	if arena == null:
		vp.free()
		return false
	arena.boss.set_physics_process(false)
	arena.player.set_physics_process(false)
	arena._show_touch(true)
	arena.boss.phase = 2
	arena._blood_moon_blend = 0.85
	arena._apply_blood_moon_tint()
	arena.player.position = Vector2(360.0, float(Patterns.FLOOR_Y))
	arena.boss.position = Vector2(560.0, float(Patterns.FLOOR_Y))
	arena._update_camera(0.0, true)
	arena.camera.force_update_scroll()
	await _ticks(4)
	await _snap("m3b-wide-touch", vp)

	vp.free()
	await get_tree().process_frame
	return true
