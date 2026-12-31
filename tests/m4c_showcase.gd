extends Node
## Scripted review reel. Uses a disposable slot, real wardrobe UI and game
## scenes, with staged encounters in lieu of a full expedition speedrun.
## --fixed-fps 30 --write-movie demo.avi res://tests/m4c_showcase.tscn
## Without --write-movie, pass -- --stills for the gallery and posed stills.

const Gallery = preload("res://tests/m4c_gallery.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Player = preload("res://src/entities/player/player_controller.gd")
const App = preload("res://src/world/embersong.gd")
const Scene = preload("res://src/world/embersong.tscn")
const Run = preload("res://src/core/dungeon_run.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const BossScript = preload("res://src/entities/enemies/boss_wuwang.gd")
const Patterns = preload("res://src/core/boss_patterns.gd")
const Clock = preload("res://src/core/play_clock.gd")
var output: String
var failed := false
var app: App
var start_frame: int
var hero: Player


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_capture.call_deferred()


func _capture() -> void:
	output = OS.get_environment("EMBERSONG_PREVIEW_OUT")
	var scratch := OS.get_temp_dir().path_join("m4c-demo-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	if output.is_empty() or DirAccess.make_dir_recursive_absolute(output) != OK or DirAccess.make_dir_recursive_absolute(scratch) != OK:
		get_tree().quit(2)
		return
	SaveManager.configure_directory(scratch)
	SettingsManager.configure_path(scratch.path_join("settings.cfg"))
	SettingsManager.reset_defaults()
	if not OS.get_cmdline_user_args().has("--stills"):
		# Leave peak headroom on the PCM recorder for simultaneous impacts.
		SettingsManager.set_value(&"master_volume", 0.66)
	var meta := SaveManager.default_meta()
	meta.soul_crystals = 285
	meta.highest_heat = 1
	meta.boss_kills = 1
	meta.lifetime_stats.clears = 1
	meta.discovered_lore = ["moon_ferry","bamboo_guest"]
	meta.unlocked_weapons = ["staff_of_homa","wangsheng_umbrella","dragons_bane"]
	for id: StringName in Outfits.ALL_IDS:
		if not meta.unlocked_outfits.has(String(id)):
			meta.unlocked_outfits.append(String(id))
	if SaveManager.save_meta(1,meta) != OK:
		push_error("Showcase slot unavailable")
		get_tree().quit(2)
		return
	app = Scene.instantiate() as App
	app.process_mode = Node.PROCESS_MODE_PAUSABLE
	app.fixed_seed = "7726"
	add_child(app)
	start_frame = Engine.get_process_frames()
	if OS.get_cmdline_user_args().has("--stills"):
		await _stills()
	else:
		await _movie()
	_drive(0.0)
	HitstopManager.clear()
	get_tree().paused = false
	app.free()
	await get_tree().process_frame
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	DirAccess.remove_absolute(scratch)
	print("Showcase complete. Frames ",Engine.get_process_frames()-start_frame)
	get_tree().quit(1 if failed else 0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _snap(label: String, vp: Viewport = null) -> void:
	if vp == null:
		vp = get_viewport()
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	if img.get_format() in [Image.FORMAT_RGBH, Image.FORMAT_RGBAH, Image.FORMAT_RGBAF, Image.FORMAT_RGBF]:
		img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	print("Capture ", label, " ",img.get_size())
	if img.save_png(output.path_join(label+".png")) != OK:
		failed = true


func _board(child: Node, extent: Vector2i, label: String) -> void:
	var vp := SubViewport.new()
	vp.world_2d = World2D.new()
	vp.size = extent
	vp.use_hdr_2d = get_viewport().use_hdr_2d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	vp.add_child(child)
	await _frames(6)
	await _snap(label,vp)
	vp.free()


func _stills() -> void:
	await _board(Gallery.new(),Gallery.SIZE,"outfits")
	await _board(load("res://src/world/wangsheng_hub.tscn").instantiate(), Vector2i(2400,720), "hall-wide")
	app._select(4)
	var hub := app.hub
	await _frames(20)
	await _snap("hall")
	hub.open_station(&"wardrobe")
	var closet := hub.wardrobe
	closet._click(closet._card_rect(4).get_center())
	closet.toggle_dance()
	await _frames(12)
	await _snap("wardrobe")
	closet._click(closet._card_rect(2).get_center())
	closet.try_equip_selected()
	closet.dismiss()
	await _frames(4)
	app._enter_boss_arena(_boss_run())
	await _frames(6)
	var arena := app.boss_arena
	arena.hud._notice_left = 0.0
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
	await _frames(4)
	await _snap("boss-p1")

	# 7b. 3-Hit Parry Break Kneel Execute Window
	arena.boss.poise = 0.0
	arena.boss.kneel_left = 1.9
	arena.boss.move = &"kneel"
	arena.boss._parry_break_count = 1
	arena.boss.health = arena.boss.maximum_hp * 0.68
	arena.boss._update_visuals()
	arena.player.position = Vector2(458.0, float(Patterns.FLOOR_Y))
	arena.player._update_visuals()
	arena.player.snap_companion()
	await _frames(3)
	await _snap("boss-break")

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
	arena.player.snap_companion()
	arena._blood_moon_blend = 1.0
	arena._apply_blood_moon_tint()
	arena.player.position = Vector2(369.0, float(Patterns.FLOOR_Y))
	arena.player._update_visuals()
	arena._update_camera(0.0, true)
	arena.camera.force_update_scroll()
	await _frames(4)
	await _snap("boss-p2")


func _boss_run() -> Run:
	var run := Run.new()
	run.start(7726,SaveManager.load_meta(1),Gen.CURRENT,0,Run.VERSION)
	run.current = run.map.gate_id
	run.visits[run.current] = Run.Visit.new()
	run.enter_boss_arena()
	SaveManager.save_run(1,run.serialize())
	return run


func _drive(horizontal: float) -> void:
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	if horizontal != 0:
		Input.action_press(&"move_right" if horizontal > 0 else &"move_left")


func _movie() -> void:
	# Gate the edit by presented frames, including hitstop and dramatic slow-mo.
	Clock.capture_fps = 30
	await _frames(80)
	app.title.choice = 4
	await _frames(18)
	app._select(4)
	var hub := app.hub
	await _frames(22)
	for i: int in 47:
		_drive(-1.0 if hub.player.position.x > 270 else 0.0)
		await _frames(1)
	_drive(0)
	print("Hall ",hub.player.position, " BGM ",SfxSynth._bgm_track)
	hub.open_station(&"wardrobe")
	var closet := hub.wardrobe
	await _frames(18)
	for i: int in [1,7,4,2]:
		closet._click(closet._card_rect(i).get_center())
		if i == 4:
			closet.toggle_dance()
		await _frames(28)
	if not closet.try_equip_selected():
		failed = true
	await _frames(21)
	closet.dismiss()
	_drive(1.0)
	await _frames(62)
	_drive(0)
	var run := Run.new()
	run.start(7726,SaveManager.load_meta(1),Gen.CURRENT,0,Run.VERSION)
	run.current = "r3"
	run.visits[run.current] = Run.Visit.new()
	run.position = Vector2(122,239)
	SaveManager.save_run(1,run.serialize())
	app._play(run)
	var level := app.dungeon.level
	hero = level.player
	await _frames(2)
	# This encounter opens on the lower lane with a pack in front of Hu Tao.
	for i: int in level.foes.size():
		level.foes[i].position = Vector2(301+i*84,239)
	print("Night ",level.foes.size()," BGM ",SfxSynth._bgm_track)
	for f: int in 250:
		var victim: Enemy
		var nearest := INF
		for foe: Enemy in level.foes:
			if is_instance_valid(foe) and foe.is_alive():
				var dist := hero.position.distance_to(foe.position)
				if dist < nearest:
					nearest = dist
					victim = foe
		if victim == null:
			_drive(1.0)
		else:
			var dx := victim.position.x - hero.position.x
			_drive(signf(dx) if absf(dx) > 36 else 0.0)
			if not HitstopManager.frozen() and hero._action_available():
				if f < 28 and not hero.state.skill_active() and absf(dx) < 135:
					InputRouter.buffer_action(&"skill")
				elif f > 85 and hero.state.dash_cd <= 0.0 and absf(dx) > 80:
					InputRouter.buffer_action(&"dash")
				elif absf(dx) <= 72:
					hero.facing = signf(dx) if absf(dx)>1 else hero.facing
					InputRouter.buffer_action(&"attack")
		await _frames(1)
	_drive(0)
	print("Night kills ",run.kills," HP ",hero.state.hp)
	failed = failed or run.kills == 0
	var finale := _boss_run()
	app._enter_boss_arena(finale)
	var arena := app.boss_arena
	var boss := arena.boss
	hero = arena.player
	hero.position.x = 322
	hero.snap_companion()
	arena._update_camera(0.0,true)
	# Start midway through P1 with Q charged. Damage and phase transitions
	# after this cut are entirely handled by the regular combat scripts.
	boss.health = boss.maximum_hp * 0.74
	hero.fill_ultimate()
	var blood_frame := -1
	var cast := false
	var breaks := 0
	for f: int in 545:
		if arena.ended:
			break
		var dx := boss.position.x - hero.position.x
		var face := signf(dx)
		if f % 45 == 0:
			print("Boss +",f," ", boss.move," HP ",boss.health," hero ",hero.state.hp," BGM ",SfxSynth._bgm_track)
		if boss.phase == 2 and blood_frame < 0:
			blood_frame = f
			print("Blood moon +",f)
		breaks = maxi(breaks,boss._parry_break_count)
		if not HitstopManager.frozen():
			_drive(face if absf(dx) > 48 else 0.0)
			if boss.move == &"iai_triple" and boss.phase == 1:
				if boss._windup_left < 0.10 and boss._windup_left > 0.0 and hero.state.parry_cd <= 0.0:
					InputRouter.buffer_action(&"parry")
			elif boss.invuln_left > 0:
				_drive(-face if absf(dx) < 142 else 0.0)
			elif hero._action_available() and boss.health > 0:
				if hero.state.hp < 44 and hero.state.flasks_remaining > 0:
					InputRouter.buffer_action(&"use_flask")
				elif boss.phase == 2 and f > blood_frame + 84 and not cast and absf(dx) <= 108:
					hero.facing = face
					cast = hero.begin_ultimate()
					if cast:
						print("Q +",f," ",hero.state.energy)
				elif not hero.state.skill_active() and hero.state.skill_cd <= 0.0 and absf(dx) < 126:
					InputRouter.buffer_action(&"skill")
				elif boss.phase == 2 and not cast and f < blood_frame + 75:
					if absf(dx)<57 and hero.state.dash_cd <= 0:
						InputRouter.buffer_action(&"dash")
				elif absf(dx)<66 and absf(boss.position.y - hero.position.y) < 58:
					if face != 0:
						hero.facing = face
					InputRouter.buffer_action(&"attack")
				elif absf(dx)>130 and hero.state.dash_cd <= 0 and f>50:
					InputRouter.buffer_action(&"dash")
		await _frames(1)
	_drive(0)
	print("Finale HP ",boss.health," breaks ",breaks," Q ",cast," P2 ",blood_frame)
	failed = failed or not cast or blood_frame < 0 or hero.state.hp <= 0.0
	SfxSynth.stop_bgm()
	await _frames(15)
	for voice: Node in SfxSynth.get_children():
		if voice is AudioStreamPlayer:
			voice.stop()
	await _frames(8)
	Clock.capture_fps = 0
