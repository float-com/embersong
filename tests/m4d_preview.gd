extends Node
## GPU review of the actual scenes. Run with --fixed-fps 60 and a separate
## EMBERSONG_M4D_OUT. Also runs against an archived M4C checkout (-- --before).

const App = preload("res://src/world/embersong.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Stage = preload("res://src/world/dungeon_room.gd")
const Touch = preload("res://src/ui/touch_controls.gd")
const UiType = preload("res://src/ui/ui_type.gd")
const Patterns = preload("res://src/core/boss_patterns.gd")
const Arena = preload("res://src/world/boss_arena.gd")

var screen: SubViewport
var app: App
var output: String
var prefix: String
var before: bool
var issues := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_review.call_deferred()


func _review() -> void:
	var args := OS.get_cmdline_user_args()
	before = "--before" in args
	output = OS.get_environment("EMBERSONG_M4D_OUT")
	if output.is_empty() or DirAccess.make_dir_recursive_absolute(output) != OK or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	for tag: String in ["phone", "tablet", "tablet-130"]:
		if "--phone" in args and tag != "phone":
			continue
		var dir := OS.get_temp_dir().path_join("mobile-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
		if DirAccess.make_dir_recursive_absolute(dir) != OK:
			get_tree().quit(2)
			return
		SaveManager.configure_directory(dir)
		SettingsManager.configure_path(dir.path_join("settings.cfg"))
		SettingsManager.reset_defaults()
		SettingsManager.set_value(&"touch_mode","on")
		SettingsManager.set_value(&"touch_preset","phone" if tag == "phone" else "tablet")
		SettingsManager.set_value(&"touch_scale",1.3 if tag == "tablet-130" else 1.0)
		InputRouter.clear()
		InputRouter.active_device = &"touch"
		prefix = ("before-" if before else "") + tag + "-"
		screen = SubViewport.new()
		screen.size = Vector2i(1600,720) if tag == "phone" else Vector2i(1280,960)
		screen.world_2d = World2D.new()
		screen.use_hdr_2d = get_viewport().use_hdr_2d
		screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(screen)
		app = App.new()
		app.fixed_seed = "7726"
		app.process_mode = PROCESS_MODE_PAUSABLE
		screen.add_child(app)
		await _capture(tag)
		get_tree().paused = false
		HitstopManager.clear()
		InputRouter.clear()
		screen.free()
		await _frames(2)
		for filename: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(filename))
		DirAccess.remove_absolute(dir)
	# Let the final room crossfade finish and the audio thread release both
	# Ogg playbacks before terminating a fixed-FPS capture.
	SfxSynth.stop_bgm()
	await _frames(32)
	for voice: AudioStreamPlayer in SfxSynth._bgm_players.values():
		if voice.playing:
			issues += 1
	print("M4D GPU captures complete, issues=",issues)
	get_tree().quit(0 if issues == 0 else 1)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _snap(label: String, delay := 2) -> void:
	await _frames(delay)
	await RenderingServer.frame_post_draw
	var png := screen.get_texture().get_image()
	if png.get_format() in [Image.FORMAT_RGBH,Image.FORMAT_RGBAH,Image.FORMAT_RGBAF,Image.FORMAT_RGBF]:
		png.linear_to_srgb()
	png.convert(Image.FORMAT_RGB8)
	var name_tag := prefix+label
	print("Frame ",name_tag," ",png.get_size())
	if png.get_size() != screen.size or png.save_png(output.path_join(name_tag+".png")) != OK:
		issues += 1


func _tap(point: Vector2) -> void:
	for on: bool in [true,false]:
		_finger(7,point,on)


func _finger(index: int, point: Vector2, on: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = on
	event.position = point
	event.index = index
	screen.push_input(event,true)


func _capture(tag: String) -> void:
	await _snap("title",20)
	if not before:
		for cue: StringName in [&"ui_hover",&"ui_confirm",&"ui_cancel",&"ui_slot"]:
			var voice: AudioStreamPlayer = SfxSynth._voices.get(cue)
			if voice == null or voice.stream == null or voice.process_mode != Node.PROCESS_MODE_ALWAYS:
				issues += 1
				continue
			SfxSynth.play(cue)
			if not voice.playing:
				issues += 1
		print("Menu voices while running, failures=",issues)
	_tap(app.title.item_rect(6).get_center())
	if not before:
		_tap(app.settings_panel._value_regions(11).right_rect.get_center())
		if not SfxSynth._voices[&"ui_confirm"].playing or not get_tree().paused:
			issues += 1
	await _snap("settings",20)
	app.settings_panel.dismiss()
	if not before:
		SettingsManager.set_value(&"joystick_mode","fixed")
	_tap(app.title.item_rect(1).get_center())
	var hub := app.hub
	if not is_instance_valid(hub):
		issues += 1
		return
	await _snap("hall-entry",21)
	hub.hud._notice_left = 0
	await _snap("hall")
	for i: int in [4,5]:
		hub.player.position = hub.stations[i].at
		hub.player.snap_companion()
		hub._update_camera(0,true)
		hub.camera.force_update_scroll()
		await _snap("station" if i == 4 else "gate",16)
	if tag == "phone" and not before:
		for id: StringName in [&"wardrobe",&"soul_furnace",&"archive_wall",&"weapon_rack"]:
			hub.open_station(id)
			await _snap(String(id),14)
			match id:
				&"wardrobe": hub.wardrobe.dismiss()
				&"soul_furnace": hub.furnace.dismiss()
				&"archive_wall": hub.archive.dismiss()
				&"weapon_rack": hub._on_menu_choice(-1)
		app._practice(false)
		await _snap("training",20)
	var trip := Run.new()
	trip.start(7726,SaveManager.default_meta(),Gen.CURRENT,0,Run.VERSION)
	SaveManager.save_run(1,trip.serialize())
	app._home()
	await _snap("resume",18)
	_tap(app.title.item_rect(0).get_center())
	if not is_instance_valid(app.dungeon):
		issues += 1
		return
	var level := app.dungeon.level
	app.dungeon.hud._notice_left = 0
	for point: Stage.Point in level.points:
		if point.type == &"weapon":
			level.player.position = point.at
			level.player.snap_companion()
			break
	level._update_camera(0,true)
	level.camera.force_update_scroll()
	await _snap("chest",22)
	if level.nearest() == null:
		issues += 1
	if not before and tag=="phone":
		var pad := level.touch
		var safe := UiType.safe_rect(screen)
		var k := pad._layout_scale(safe)
		var home := Vector2(145*k,720-117*k)
		pad._press(2,home+Vector2(0,75))
		await _snap("fixed",3)
		pad._release(2)
		SettingsManager.set_value(&"joystick_mode","floating")
		pad._press(2,Vector2(339,508))
		pad._drag(2,Vector2(378,530.5))
		await _snap("floating",3)
		pad._release(2)
		SettingsManager.set_value(&"joystick_mode","fixed")
	trip.current = "r3"
	trip.visits[trip.current] = Run.Visit.new()
	trip.position = Vector2(190,239)
	app._play(trip)
	level = app.dungeon.level
	level.player.fill_ultimate()
	for i: int in level.foes.size():
		level.foes[i].position = Vector2(302+83*i,239)
	await _frames(14)
	InputRouter.touch_move(Vector2.RIGHT)
	InputRouter.touch_action(&"attack",true)
	await _snap("combat",9)
	InputRouter.touch_action(&"attack",false)
	InputRouter.touch_move(Vector2.ZERO)
	var boss_run := Run.new()
	boss_run.start(7726,SaveManager.default_meta(),Gen.CURRENT,0,Run.VERSION)
	boss_run.current = boss_run.map.gate_id
	boss_run.visits[boss_run.current] = Run.Visit.new()
	boss_run.enter_boss_arena()
	SaveManager.save_run(1,boss_run.serialize())
	app._enter_boss_arena(boss_run)
	await _frames(3)
	var arena := app.boss_arena
	arena.hud._notice_left = 0.0
	arena.boss.set_physics_process(false)
	arena.player.set_physics_process(false)
	arena.player.position = Vector2(360,240)
	arena.player.facing = 1.0
	arena.player.fill_ultimate()
	arena.player._update_visuals()
	arena.player.snap_companion()
	arena.boss.position = Vector2(532,240)
	arena.boss.facing = -1.0
	arena.boss.move = &"iai_triple"
	arena.boss._windup_left = 0.28
	arena.boss._update_visuals()
	arena._update_camera(0.0,true)
	arena.camera.force_update_scroll()
	await _snap("boss",17)
	if not before:
		InputRouter.active_device = &"gamepad"
		await _snap("boss-pad")
		InputRouter.active_device = &"touch"
	if tag == "phone":
		await _jump_sequence(arena)


func _jump_sequence(arena: Arena) -> void:
	# Identical inputs in M4C and M4D. Hold the opponent still so only
	# the player's own launch and collision response determine the result.
	var hero := arena.player
	hero.position = Vector2(40,Patterns.FLOOR_Y-1)
	hero.velocity = Vector2.ZERO
	hero.set_physics_process(true)
	hero.snap_companion()
	arena._update_camera(0.0,true)
	arena.camera.force_update_scroll()
	await _frames(5)
	var safe := UiType.safe_rect(screen)
	var pad := arena.touch
	var k := pad._layout_scale(safe)
	var home := Vector2(145*k,720-117*k)
	var jump := pad._button_center(1,safe,k)
	_finger(1,home,true)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = home + Vector2(0.866,0.5)*(Touch.JOYSTICK_RADIUS*k+1)
	screen.push_input(drag,true)
	var peak := hero.position.y
	var stable := 0
	var dived := false
	var labels := {2:"jump-first",8:"jump-second",29:"jump-peak",53:"jump-land"}
	for i: int in 60:
		await get_tree().physics_frame
		if i in [0,3,6,9]:
			_finger(3,jump,i==0 or i==6)
		await get_tree().process_frame
		peak = minf(peak,hero.position.y)
		dived = dived or hero._is_dive
		var ledge := Patterns.LEFT_PLATFORM
		if hero.is_on_floor() and absf(hero.position.y-ledge.position.y)<0.5 and hero.position.x > ledge.position.x and hero.position.x < ledge.end.x:
			stable += 1
		else:
			stable = 0
		if labels.has(i):
			await _snap(labels[i],0)
	_finger(1,home,false)
	print("Vulkan 30 deg, 50 ms x2: peak=%.2f dive=%s landed_frames=%d" % [Patterns.FLOOR_Y-peak,dived,stable])
	if not before and (Patterns.FLOOR_Y-peak < 105 or dived or stable < 6):
		issues += 1
