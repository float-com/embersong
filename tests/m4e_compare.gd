extends Node
## Repeatable comparison fixtures. Copied unchanged to the baseline build.
## Stage positions and effect ages are fixed for stills only. The clear movie
## has its own continuous input driver.
const App = preload("res://src/world/embersong.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Stage = preload("res://src/world/night_stage.gd")
const Patterns = preload("res://src/core/boss_patterns.gd")
var screen: SubViewport
var app: App
var output: String
var failures := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_review.call_deferred()


func _review() -> void:
	output = OS.get_environment("EMBERSONG_COMPARE_OUT")
	if output.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(output)!=OK:
		get_tree().quit(2)
		return
	var folder := OS.get_temp_dir().path_join("m4e-compare-%s"%Time.get_ticks_usec())
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		get_tree().quit(2)
		return
	SaveManager.configure_directory(folder)
	SettingsManager.configure_path(folder.path_join("settings.cfg"))
	SettingsManager.reset_defaults()
	SettingsManager.set_value(&"touch_mode","on")
	SettingsManager.set_value(&"touch_preset","phone")
	SettingsManager.set_value(&"touch_scale",1.0)
	SettingsManager.set_value(&"joystick_mode","fixed")
	InputRouter.active_device = &"touch"
	screen = SubViewport.new()
	screen.size = Vector2i(1600,720)
	screen.world_2d = World2D.new()
	screen.use_hdr_2d = get_viewport().use_hdr_2d
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	app = App.new()
	app.fixed_seed = "7726"
	app.process_mode = PROCESS_MODE_PAUSABLE
	screen.add_child(app)
	await _frames(12)
	(app.toast_overlay.get_parent() as CanvasLayer).hide()
	app._select(4)
	await _frames(18)
	_set_hero(app.hub,Vector2(565,240))
	await _snap("hall",app.hub)
	_set_hero(app.hub,Vector2(788,240))
	await _snap("threshold",app.hub)
	var run := Run.new()
	run.start(7726,SaveManager.default_meta(),3)
	for sample: Array in [[Gen.BAMBOO_HALL,Vector2(341,240),"gallery"],
			[Gen.PAGODA_TOWER,Vector2(334,16),"tower"],
			[Gen.ELITE,Vector2(316,240),"cliff"]]:
		for room: Gen.Room in run.map.rooms.values():
			if room.kind!=sample[0]: continue
			run.current = room.id
			run.visits[room.id] = Run.Visit.new()
			run.position = sample[1]
			if room.kind==Gen.PAGODA_TOWER: run.position = Vector2(room.platforms[3].get_center().x,room.platforms[3].position.y)
			app._play(run)
			var stage := app.dungeon.level
			for foe in stage.foes: foe.set_physics_process(false)
			await _frames(3)
			_set_hero(stage,run.position)
			await _snap(sample[2],stage)
			break
	run.current = run.map.gate_id
	run.visits[run.current] = Run.Visit.new()
	run.enter_boss_arena()
	app._enter_boss_arena(run)
	var arena := app.boss_arena
	var boss := arena.boss
	boss.set_physics_process(false)
	boss.phase = 2
	boss.phase2_triggered = true
	boss.health = boss.maximum_hp*.34
	boss.position = Vector2(466,240)
	boss.facing = -1
	boss.move = &"flame_pillars"
	boss.pillars = Patterns.build_pillar_layout(197,0)
	for p: Dictionary in boss.pillars: p.age = .85
	arena._blood_moon_blend = 1
	arena._apply_blood_moon_tint()
	await _frames(3)
	_set_hero(arena,Vector2(197,240))
	boss._update_visuals()
	await _snap("pillars",arena)
	boss.pillars.clear()
	boss.position = Vector2(142,240)
	boss.move = &"iai_triple"
	boss._windup_left = .26
	boss._update_visuals()
	_set_hero(arena,Vector2(70,240))
	await _snap("wall",arena)
	arena.player._ghost.sweep(1,arena.player._ultimate_reach(),.116)
	await _snap("sweep",arena,2)
	screen.free()
	HitstopManager.clear()
	SfxSynth.stop_bgm()
	await _frames(44)
	print("M4E comparison fixed camera captures issues=",failures)
	get_tree().quit(0 if failures==0 else 1)


func _set_hero(room: Stage, pos: Vector2) -> void:
	room.player.set_physics_process(false)
	room.player.position = pos
	room.player.velocity = Vector2.ZERO
	room.player.apply_floor_snap()
	room.player.facing = 1.0
	room.player.fill_ultimate()
	room.player._update_visuals()
	room.player.snap_companion()
	room._update_camera(0,true)
	room.camera.force_update_scroll()


func _frames(n: int) -> void:
	for i: int in n: await get_tree().process_frame


func _snap(label: String, room: Stage, delay := 22) -> void:
	if room.hud: room.hud._notice_left = 0
	await _frames(delay)
	await RenderingServer.frame_post_draw
	var im := screen.get_texture().get_image()
	if im.get_format() in [Image.FORMAT_RGBH,Image.FORMAT_RGBAH,Image.FORMAT_RGBAF,Image.FORMAT_RGBF]:
		im.linear_to_srgb()
	im.convert(Image.FORMAT_RGB8)
	print(label," camera=",room.camera.get_screen_center_position()," zoom=",room.camera.zoom," feet=",room.player.position," size=",im.get_size())
	if im.get_size()!=screen.size or im.save_png(output.path_join(label+".png"))!=OK: failures += 1
