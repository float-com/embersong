extends "res://tests/m4f_compare.gd"
## Visual fixtures only. Starting loadouts, enemy positions and timings are
## chosen for legibility; controller, hit detection, particles and HUD are live.
const ClockF = preload("res://src/core/play_clock.gd")
const W = preload("res://src/core/weapon_catalog.gd")
const E = preload("res://src/entities/enemies/training_enemy.gd")
const Room = preload("res://src/world/dungeon_room.gd")
const Hero = preload("res://src/entities/player/player_controller.gd")
const Wisp = preload("res://src/entities/projectiles/wisp_projectile.gd")
const UI = preload("res://src/ui/ui_type.gd")
const Keys = preload("res://src/ui/touch_controls.gd")
var run: Run
var level: Room
var hero: Hero
var keys: Keys
var actors: Array[E] = []
var anchor := 0.0


func _review() -> void:
	ClockF.capture_fps = 60
	if not await _prepare_review(): return
	app.hub._open_weapon_slot_picker(1)
	await _snap("rack",app.hub,15)
	app.hub._close_menu()
	await _world()
	await _chain_frames()
	await _armory_frames()
	await _dash_frames(level)
	await _boss()
	await _dash_frames(app.boss_arena)
	await _extra_stills()
	await _done()


func _world() -> void:
	run = Run.new()
	run.start(7728,SaveManager.default_meta(),4)
	run.position = Vector2(660,240)
	app._play(run)
	level = app.dungeon.level
	hero = level.player
	keys = level.touch
	anchor = level.room.acts[1]
	for foe: E in level.foes:
		foe.position = Vector2(21,239)
		foe.set_physics_process(false)
		foe.hide()
	await _frames(5)
	app.dungeon.hud._notice_left = 0


func _reset(id: StringName, x: float) -> void:
	keys._cancel_all()
	InputRouter.clear()
	HitstopManager.clear()
	for node: Node in get_tree().get_nodes_in_group(&"training_transients"):
		if is_instance_valid(node) and node.get_parent() == level: node.queue_free()
	for foe: E in actors:
		if is_instance_valid(foe): foe.free()
	actors.clear()
	hero.reset_training_state()
	hero.state.weapon_slots = [W.MAIN_ID,id]
	hero.state.drawn_slot = 0
	hero.refresh_equipment()
	_set_hero(level,Vector2(x,239))
	hero.set_physics_process(true)
	await _frames(26)
	app.dungeon.hud._notice_left = 0


func _enemy(kind: int, x: float, y := 240.0, live := false) -> E:
	var foe := E.new()
	foe.in_dungeon = true
	foe.kind = kind
	foe.position = Vector2(x,y)
	level.add_child(foe)
	foe.facing = -1
	foe.set_physics_process(live)
	foe._update_visuals()
	actors.append(foe)
	return foe


func _stick(axis: Vector2) -> void:
	if axis.is_zero_approx():
		keys._release(40)
		return
	var safe := UI.safe_rect(screen)
	var k := keys._layout_scale(safe)
	var base := Keys._home(safe,k)
	if keys._joystick_id != 40: keys._press(40,base)
	keys._drag(40,base+axis*Keys.JOYSTICK_RADIUS*k)


func _key(i: int, held := true) -> void:
	if not held:
		keys._release(50+i)
		return
	var safe := UI.safe_rect(screen)
	if not keys._press(50+i,keys._button_center(i,safe,keys._layout_scale(safe))):
		failures += 1
		print("FAIL did not find key ",i)


func _chain_frames() -> void:
	await _reset(W.OFF_ID,anchor+272)
	_stick(Vector2.UP)
	for i: int in [0,1,2,3,4]:
		await _snap("chain-up-%d"%i,level,10 if i == 0 else 7)
	_stick(Vector2.ZERO)
	await _snap("chain-idle",level,14)
	_stick(Vector2.DOWN)
	await _snap("chain-slide",level,13)
	_stick(Vector2.UP)
	for i: int in 80:
		await _frames(1)
		if hero._climb.vault_left>0.0: break
	await _snap("chain-vault",level,3)
	_stick(Vector2.RIGHT)
	await _snap("chain-land",level,11)
	_stick(Vector2.ZERO)
	if not hero.is_on_floor() or absf(hero.position.y-88)>1: failures+=1


func _armory_frames() -> void:
	await _reset(W.CROSSBOW,512)
	var marked := _enemy(E.GUARD,669)
	marked.apply_blossom(hero)
	_stick(Vector2.RIGHT)
	_key(3)
	await _snap("crossbow",level,9)
	await _snap("crossbow-aim",level,10)
	await _snap("crossbow-impact",level,7)
	_key(3,false)
	_stick(Vector2.ZERO)
	await _reset(W.LONGBOW,530)
	var ice := _enemy(Gen.CRYO_SLIME,658)
	_enemy(E.GUARD,602)
	_enemy(Gen.TORCH_BRUTE,699)
	_key(3)
	await _snap("longbow-draw",level,6)
	_key(3,false)
	await _snap("longbow-arrow",level,9)
	for i: int in 42:
		await _frames(1)
		if not ice.family.ice_shell: break
	await _snap("longbow-ice",level,2)
	if ice.family.ice_shell: failures += 1
	await _reset(W.KUNAI,565)
	var prey := _enemy(Gen.TORCH_BRUTE,712)
	for n: int in range(1,50):
		run.state.proc_roll = n
		if run.state.next_roll()%3==0:
			run.state.proc_roll=n
			break
	_key(3)
	await _snap("kunai",level,8)
	await _snap("kunai-flight",level,12)
	await _snap("kunai-hit",level,15)
	_key(3,false)
	if prey.blossom.stacks<1: failures+=1
	await _reset(W.WARDEN,598)
	var hit := _enemy(E.SHIELD,645)
	_enemy(E.GUARD,688)
	_key(3)
	await _snap("warden-guard",level,6)
	hero.receive_enemy_attack(14,hit,hit.combat_center())
	for foe: E in actors: foe.set_physics_process(true)
	await _snap("warden-flash",level,3)
	await _snap("warden-ring",level,13)
	await _snap("warden-push",level,7)
	_key(3,false)
	await _reset(W.MIRROR,575)
	var source := _enemy(E.MAGE,716)
	var wisp := Wisp.new()
	level.add_child(wisp)
	wisp.position = Vector2(632,219)
	wisp.launch(Vector2.LEFT,source,hero)
	_key(3)
	await _snap("mirror-guard",level,6)
	hero.receive_enemy_attack(14,wisp,wisp.global_position)
	await _snap("mirror-flash",level,8)
	await _snap("mirror-crest",level,9)
	await _snap("mirror-arrows",level,12)
	_key(3,false)
	if source.blossom.stacks!=2: failures+=1


func _dash_frames(stage: Stage) -> void:
	var label := "dash-boss" if stage != level else "dash-golem"
	var foe: E
	if stage == level:
		await _reset(W.CROSSBOW,624)
		foe = _enemy(E.GOLEM,670)
	else:
		foe = app.boss_arena.boss
	var sample := 0
	for gap: int in [4,3,4,3,4,10]:
		await _snap(label+"-%d"%sample,stage,gap)
		if sample == 0: _key(2)
		if sample == 1: _key(2,false)
		sample += 1
	if hero.position.x - foe.position.x < 23: failures += 1


func _boss() -> void:
	run.current = run.map.gate_id
	run.visits[run.current] = Run.Visit.new()
	run.enter_boss_arena()
	app._enter_boss_arena(run)
	level = null
	var arena := app.boss_arena
	hero = arena.player
	keys = arena.touch
	arena.boss.set_physics_process(false)
	arena.boss.position = Vector2(333,240)
	arena.boss.facing = -1
	arena.boss._update_visuals()
	_set_hero(arena,Vector2(287,240))
	hero.set_physics_process(true)
	await _frames(12)


func _extra_stills() -> void:
	const Looks = preload("res://src/core/outfit_catalog.gd")
	var arena := app.boss_arena
	var boss := arena.boss
	boss.phase = 2
	boss.phase2_triggered = true
	boss.health = boss.maximum_hp*.3
	boss.move = &"flame_pillars"
	arena._blood_moon_blend = 1
	arena._apply_blood_moon_tint()
	for width: int in [1600,960]:
		screen.size = Vector2i(width,720)
		boss.position = Vector2(841,240)
		boss.pillars = Patterns.build_pillar_layout(31,0)
		for p: Dictionary in boss.pillars: p.age = .97
		boss._update_visuals()
		_set_hero(arena,Vector2(31,240))
		await _snap("opposite-%d"%width,arena,10)
	var layer := CanvasLayer.new()
	layer.layer = 50
	screen.add_child(layer)
	var view := Menu.new()
	layer.add_child(view)
	for i: int in Looks.ALL_IDS.size():
		screen.size = Vector2i([960,1280,1600,1680,1600,854,1600,1280][i],720)
		run.state.outfit_id = Looks.ALL_IDS[i]
		var win := i in [1,2,4,6]
		run.boss_defeated = win
		run.defeated.fill(0)
		run.kills = 0
		var count: int = [0,3,7,1,11,11,6,5][i]
		for n: int in count:
			run.defeated[10-n] = n+1
			run.kills += n+1
		run.elapsed = 8.3 if i==0 else (179.0 if win else 107.0)
		run.state.best_streak = mini(13,run.kills)
		var total := run.kills+(18 if win else 0)
		var summary := {"rating":"S" if win else "B","title":"零伤赤蝶" if win else "夜行客","no_hit_boss":win,
			"parry_breaks":3 if win else 0,"new_achievements":["first_clear_wuwang"] if win else [],
			"bill":{"base":run.kills,"total":total,"boss":18 if win else 0,"before":19,"after":19+total}}
		view.show_m3b_report(run,win,"血月散尽，一盏红灯送煞影入往生！" if win else "血月未退，回前厅淬火整备，再来斩它！","月渡烟岚" if win else "未拾碑文",summary)
		await _snap("outfit-%d"%i,arena,16)
		view.dismiss()


func _done() -> void:
	screen.free()
	HitstopManager.clear()
	SfxSynth.stop_bgm()
	await _frames(44)
	print("M4F live captures issues=",failures)
	get_tree().quit(0 if failures==0 else 1)
