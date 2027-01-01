extends Node
## Repeatable comparison fixtures. Copied unchanged to the baseline build.
## Stage positions and effect ages are fixed for stills only. The clear movie
## has its own continuous input driver.
const App = preload("res://src/world/embersong.gd")
const Menu = preload("res://src/ui/field_menu.gd")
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
	if not await _prepare_review(): return
	for w: int in [1600,1680,1280,960]:
		screen.size = Vector2i(w,720)
		_set_hero(app.hub,Vector2(565,240))
		await _snap("hall-%d"%w,app.hub,9)
	var run := Run.new()
	run.start(7728,SaveManager.default_meta(),4)
	run.position=Vector2(673,240)
	app._play(run)
	var stage := app.dungeon.level
	for foe in stage.foes: foe.set_physics_process(false)
	await _frames(3)
	for w: int in [1600,1680,1280,960]:
		screen.size=Vector2i(w,720)
		_set_hero(stage,Vector2(673,240))
		await _snap("dungeon-%d"%w,stage,10)
	screen.size=Vector2i(1600,720)
	InputRouter.active_device=&"gamepad"
	await _snap("mixed-1600",stage,8)
	InputRouter.active_device=&"touch"
	run.current=run.map.gate_id
	run.visits[run.current]=Run.Visit.new()
	run.enter_boss_arena()
	app._enter_boss_arena(run)
	var arena:=app.boss_arena
	var boss:=arena.boss
	boss.set_physics_process(false)
	boss.phase=2
	boss.phase2_triggered=true
	boss.health=boss.maximum_hp*.34
	boss.position=Vector2(485,240)
	boss.facing=-1
	boss.move=&"flame_pillars"
	boss.pillars=Patterns.build_pillar_layout(310,0)
	for p: Dictionary in boss.pillars: p.age=.97
	arena._blood_moon_blend=1
	arena._apply_blood_moon_tint()
	boss._update_visuals()
	for w: int in [1600,1680,1280,960]:
		screen.size=Vector2i(w,720)
		_set_hero(arena,Vector2(310,240))
		await _snap("boss-%d"%w,arena,12)
	var layer := CanvasLayer.new()
	layer.layer=50
	screen.add_child(layer)
	var result:=Menu.new()
	layer.add_child(result)
	for won: bool in [false,true]:
		run.boss_defeated=won
		run.elapsed=137.4
		run.state.best_streak=15
		run.defeated.assign([6,1,1,2,6,5,0,0,0,0,0] if not won else [10,9,1,3,8,6,3,5,4,5,3])
		run.kills=58 if won else 21
		var bill:={"base":44 if won else 13,"elite":0,"vaults":15 if won else 0,"boss":18 if won else 0,"heat_bonus":0,"retained":0,"total":77 if won else 13,"before":19,"after":96 if won else 32}
		var summary:={"bill":bill,"rating":"A" if won else "B","title":"折锋堂主" if won else "夜行客","parry_breaks":1 if won else 0,"unlocked_heat":1 if won else -1,"new_outfits":["snow_plum"] if won else [],"new_achievements":["first_clear_wuwang"] if won else []}
		result.show_m3b_report(run,won,"今夜，梅香又落在故道。","捞月　夜客　归灯",summary)
		for w: int in [1600,1680,1280,960,854]:
			screen.size=Vector2i(w,720)
			await _snap(("victory-" if won else "defeat-")+str(w),arena,12)
		result.dismiss()
	screen.free()
	HitstopManager.clear()
	SfxSynth.stop_bgm()
	await _frames(44)
	print("M4F comparison captures issues=",failures)
	get_tree().quit(0 if failures==0 else 1)


func _prepare_review() -> bool:
	output = OS.get_environment("EMBERSONG_COMPARE_OUT")
	if output.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(output)!=OK:
		get_tree().quit(2)
		return false
	var folder := OS.get_temp_dir().path_join("m4f-compare-%s"%Time.get_ticks_usec())
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		get_tree().quit(2)
		return false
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
	app.fixed_seed = "7728"
	app.process_mode = PROCESS_MODE_PAUSABLE
	screen.add_child(app)
	await _frames(12)
	(app.toast_overlay.get_parent() as CanvasLayer).hide()
	app._select(4)
	await _frames(18)
	return true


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
