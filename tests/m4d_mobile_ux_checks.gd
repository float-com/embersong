extends "res://tests/m2_suite.gd"
## Real CharacterBody2D contacts, input router, touch events and isolated SaveManager.

const Layers = preload("res://src/core/collision_layers.gd")
const Slab = preload("res://src/world/breakable_floor.gd")
const Touch = preload("res://src/ui/touch_controls.gd")
const UiType = preload("res://src/ui/ui_type.gd")
const PanelSettings = preload("res://src/ui/settings_panel.gd")
const Hub = preload("res://src/world/wangsheng_hub.gd")
const Court = preload("res://src/world/training_courtyard.gd")
const Arena = preload("res://src/world/boss_arena.gd")
const Patterns = preload("res://src/core/boss_patterns.gd")
const App = preload("res://src/world/embersong.gd")
const Title = preload("res://src/ui/title_screen.gd")
const Hud = preload("res://src/ui/hud.gd")

var screen: SubViewport
var field: Node2D
var hero: Player


func exercise() -> bool:
	var previous := InputRouter.active_device
	screen = SubViewport.new()
	screen.size = Vector2i(1600,720)
	screen.world_2d = World2D.new()
	add_child(screen)
	await _jump_arcs()
	await _direction()
	await _ledges()
	_clear_field()
	var previous_path := SettingsManager.get_settings_path()
	_preferences()
	await _touch_scenes()
	await _menu_flow()
	SettingsManager.configure_path(previous_path)
	InputRouter.active_device = previous
	return true


func _clear_field() -> void:
	if is_instance_valid(field):
		field.free()
	for key: StringName in [&"jump", &"move_right", &"move_down", &"attack"]:
		Input.action_release(key)
	InputRouter.clear()


func _press_ui(box: Rect2) -> void:
	_finger(7,box.get_center(),true)
	_finger(7,box.get_center(),false)


func _menu_flow() -> void:
	SettingsManager.set_value(&"touch_mode","on",false)
	InputRouter.active_device = &"touch"
	var recorded: Array[StringName] = []
	var listen := func(id: StringName) -> void: recorded.append(id)
	SfxSynth.ui_cue.connect(listen)
	var title := Title.new()
	title.slot = 3
	screen.add_child(title)
	await _ticks(2)
	var fresh := title.item_rect(1)
	_check(fresh.size.y >= 72 and fresh.size.y > title.item_rect(0).size.y and title.choice == 1,
		"empty slot promotes Start over disabled Continue")
	var events: Array[int] = []
	title.selected.connect(func(i: int) -> void: events.append(i))
	_press_ui(title.item_rect(0))
	_check(events.is_empty(),"disabled Continue is inert")
	_press_ui(fresh)
	var pulse := screen.get_node_or_null("MenuFeedback/Press") as Control
	_check(events == [1] and recorded == [&"ui_confirm"] and pulse != null and pulse.visible
		and pulse.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Start confirms synchronously with a click and pass-through flash")
	var hover := InputEventMouseMotion.new()
	hover.position = title.item_rect(2).get_center()
	screen.push_input(hover,true)
	screen.push_input(hover,true)
	_check(recorded.count(&"ui_hover")==1,"hover plays exactly once per new target")
	var tones: Array[PackedByteArray] = []
	for id: StringName in [&"ui_hover",&"ui_confirm",&"ui_cancel",&"ui_slot"]:
		var clip := SfxSynth._synthesize(id,0.15,9)
		_check(clip.data != PackedByteArray() and not tones.has(clip.data),"distinct UI timbre "+String(id))
		tones.append(clip.data)
	var trip := Run.new()
	trip.start(7726, SaveManager.default_meta(), Gen.CURRENT,0,Run.VERSION)
	_check(SaveManager.save_run(2,trip.serialize()) == OK,"seed resumable expedition")
	title.reload_slot(2)
	_check(title.choice == 0 and title.item_rect(0).size.y >= 72 and title.item_rect(1).size.y < title.item_rect(0).size.y,
		"valid checkpoint promotes Continue")
	for extent: Vector2i in [Vector2i(1280,720), Vector2i(1600,720), Vector2i(1280,960)]:
		screen.size = extent
		title.reload_slot(2)
		title._process(0)
		var zones: Array[Rect2] = [title.logo_rect(),title._key.get_rect()]
		var safe := UiType.safe_rect(screen)
		var clear := true
		for n: int in 7:
			var hit := title.item_rect(n)
			for prev: Rect2 in zones:
				clear = clear and not prev.intersects(hit)
			clear = clear and hit.has_area() and safe.encloses(hit)
			zones.append(hit)
		var third := title.item_rect(3).position+Vector2(332,29)
		_finger(4,third,true)
		_finger(4,third,false)
		_check(clear and title.slot==3 and not recorded.is_empty() and recorded.back()==&"ui_slot", "safe continue CTA and slot 3 "+str(extent))
	title.free()
	screen.size = Vector2i(1600,720)
	await _ticks(14)
	_check(not is_instance_valid(pulse) or not pulse.visible,"press glow expires without capturing input")
	var app := App.new()
	app.fixed_seed = "7726"
	screen.add_child(app)
	app.title.reload_slot(3)
	_press_ui(app.title.item_rect(6))
	_press_ui(app.settings_panel._value_regions(11).right_rect)
	var adjusted: bool = app.settings_panel.visible and SettingsManager.joystick_mode == "floating"
	_press_ui(app.settings_panel._back_rect())
	_check(adjusted and not app.settings_panel.visible and not recorded.is_empty() and recorded.back()==&"ui_cancel","settings press/back while paused")
	_press_ui(app.title.item_rect(5))
	_press_ui(app.save_slots._use_btn_rect(2))
	_check(not recorded.is_empty() and recorded.back()==&"ui_slot","slot management plays slot sound")
	_press_ui(app.save_slots._back_rect())
	_press_ui(app.title.item_rect(2))
	app._pause_practice()
	_check("记录" in app.menu.description and not "F " in app.menu.description,"practice pause explains the mobile record button")
	_press_ui(app.menu._item_rect(0))
	app._home()
	_press_ui(app.title.item_rect(1))
	var fade := app.ink
	_check(app.hub != null and fade != null and fade.visible and fade.mouse_filter == Control.MOUSE_FILTER_IGNORE,"title to hub ink never blocks")
	if is_instance_valid(app.hub):
		var hub := app.hub
		for id: StringName in [&"wardrobe",&"soul_furnace",&"archive_wall",&"weapon_rack"]:
			recorded.clear()
			hub.open_station(id)
			match id:
				&"wardrobe":
					_press_ui(hub.wardrobe._card_rect(1))
					_press_ui(hub.wardrobe._pose_rect())
					_press_ui(hub.wardrobe._back_rect())
				&"soul_furnace":
					_press_ui(hub.furnace._row_rect(1))
					_press_ui(hub.furnace._back_rect())
				&"archive_wall":
					_press_ui(hub.archive._tab_rect(1))
					_press_ui(hub.archive._back_rect())
				&"weapon_rack":
					_press_ui(hub.menu._back_rect())
			_check(not hub.has_open_modal() and not recorded.is_empty() and recorded.back() == &"ui_cancel"
				and (id == &"weapon_rack" or recorded.size() >= 2),String(id)+" click and back feedback")
		await _ticks(16)
		_check(fade != null and not fade.visible,"ink fades off in under 250 ms")
		hub.player.position = hub.stations.back().at
		await _ticks(3)
		var safe := UiType.safe_rect(screen)
		var gate := hub.touch._button_center(8,safe,hub.touch._layout_scale(safe))
		_finger(3,gate,true)
		await _ticks(2)
		_finger(3,gate,false)
		_check(hub.menu.visible and hub._mode == &"wuwang_gate" and not hub.touch.overlay_visible(),"gate opens difficulty picker via visible touch prompt")
		_press_ui(hub.menu._item_rect(0))
		await _ticks(2)
		_check(app.dungeon != null and fade != null and fade.visible,"hub/dungeon transition")
		trip.current = trip.map.gate_id
		trip.visits[trip.current] = Run.Visit.new()
		trip.enter_boss_arena()
		app._enter_boss_arena(trip)
		_check(app.boss_arena != null and fade != null and fade.visible,"arena transition")
		for extent: Vector2i in [Vector2i(1280,720),Vector2i(1280,960),Vector2i(1600,720)]:
			screen.size = extent
			var clear := true
			for age: float in [0.0,0.1,1.0]:
				app.toast_overlay._age = age
				var banner := app.toast_overlay.banner_rect("初握护摩","获得一件新的主武器")
				clear = clear and UiType.safe_rect(screen).encloses(banner) and not app.boss_arena.boss_bar_rect().grow(6).intersects(banner)
			_check(clear,"achievement never covers boss vitals "+str(extent))
		app._home()
		_check(not app.toast_overlay.boss_active,"title restores default toast position")
	app.free()
	get_tree().paused = false
	SfxSynth.ui_cue.disconnect(listen)


func _fixture(feet: Vector2) -> void:
	_clear_field()
	field = Node2D.new()
	screen.add_child(field)
	hero = Player.new()
	hero.position = feet
	field.add_child(hero)


func _block(box: Rect2, wood := false) -> void:
	var body := StaticBody2D.new()
	body.position = box.get_center()
	body.collision_layer = Layers.ONE_WAY if wood else Layers.WORLD
	body.collision_mask = 0
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = box.size
	collider.shape = shape
	collider.one_way_collision = wood
	collider.one_way_collision_margin = 2.0
	body.add_child(collider)
	field.add_child(body)


func _finger(index: int, at: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.index = index
	e.pressed = pressed
	screen.push_input(e, true)


func _space(pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.physical_keycode = KEY_SPACE
	key.pressed = pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()


func _steer(pad: Touch, direction: Vector2) -> void:
	var safe := UiType.safe_rect(screen)
	var scale := pad._layout_scale(safe)
	var home := Touch._home(safe,scale)
	_finger(1,home,true)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = home+direction*(Touch.JOYSTICK_RADIUS*scale+1)
	screen.push_input(drag,true)


func _jump_arcs() -> void:
	var hz := Engine.physics_ticks_per_second
	for rate: int in [60,100]:
		Engine.physics_ticks_per_second = rate
		for mobile: bool in [false,true]:
			for height: int in [76,96,100]:
				await _quick_climb(rate, mobile, height)
	Engine.physics_ticks_per_second = hz
	var peaks: Array[float] = []
	for hold: int in [3,23]:
		_fixture(Vector2(100,239))
		_block(Rect2(0,240,480,20))
		await _ticks(4)
		var peak := hero.position.y
		InputRouter.touch_action(&"jump",true)
		for frame: int in 34:
			if frame == hold:
				InputRouter.touch_action(&"jump",false)
			await _ticks(1)
			peak = minf(peak,hero.position.y)
		peaks.append(240.0-peak)
	print("M4D single jump short/held: %.2f / %.2f px" % peaks)
	_check(peaks[0] > 36 and peaks[0] < peaks[1]-8, "protected first tap still allows precise short hops")
	_fixture(Vector2(100,239))
	_block(Rect2(0,240,480,20))
	await _ticks(4)
	InputRouter.touch_action(&"jump",true)
	await _ticks(57)
	InputRouter.touch_action(&"jump",false)
	_check(hero.velocity.y > 0 and not hero.is_on_floor() and hero.position.y > 190,"late jump fixture is gliding after a full ascent")
	InputRouter.touch_action(&"jump",true)
	await _ticks(1)
	_check(hero._air_jump_used and hero.velocity.y < -300 and is_zero_approx(hero._lift_left),"descending cannot refund height already spent")


func _quick_climb(rate: int, mobile: bool, height: int) -> void:
	_fixture(Vector2(40,239))
	_block(Rect2(0,240,512,32))
	# Same one-way landing as the left Boss terrace, then a taller dungeon ledge.
	_block(Rect2(112,240-height,152,100 if height == 100 else 8),height != 100)
	var pad := Touch.new()
	pad.player = hero
	field.add_child(pad)
	pad.set_overlay(mobile)
	await _ticks(4)
	var safe := UiType.safe_rect(screen)
	var jump := pad._button_center(1,safe,pad._layout_scale(safe))
	var start := hero.position.y
	var peak := start
	var tap := 3 if rate == 60 else 4
	var gap := roundi(rate * 0.10) if height == 76 else roundi(rate * 0.21)
	var used := false
	var landed := 0
	var lifted := true
	if mobile:
		_steer(pad,Vector2(0.866,0.50))
	else:
		Input.action_press(&"move_right")
	for f: int in rate:
		if f in [0,tap,gap,gap+tap]:
			var down := f == 0 or f == gap
			if mobile:
				_finger(3,jump,down)
			else:
				_space(down)
		if hero.position.x > 175 and (pad._joystick_id == 1 or Input.is_action_pressed(&"move_right")):
			if mobile:
				_finger(1,Touch._home(safe,pad._layout_scale(safe)),false)
			Input.action_release(&"move_right")
		await _ticks(1)
		if f < tap and hero.velocity.y >= 0:
			lifted = false
		peak = minf(peak,hero.position.y)
		used = used or hero._air_jump_used
		if hero.is_on_floor() and absf(hero.position.y - (240-height)) < 0.5 and hero.position.x > 112:
			landed += 1
		else:
			landed = 0
	var tag := "%s %d ms x2, %d px" % ["touch" if mobile else "space",roundi(tap*1000.0/rate),height]
	print("M4D ",tag," peak=%.2f stable=%d" % [start-peak,landed])
	_check(lifted and used and start-peak >= 105.0, tag+" reaches 105 px without losing the second lift")
	_check(landed >= 6 and not hero._is_dive, tag+" stands on the landing for six consecutive frames")


func _push_and_tap(direction: Vector2, index: int) -> void:
	var pad := Touch.new()
	pad.player = hero
	field.add_child(pad)
	pad.set_overlay(true)
	_steer(pad,direction)
	_check(InputRouter.axis().distance_to(direction) < 0.01,"real stick axis "+str(direction))
	var safe := UiType.safe_rect(screen)
	_finger(2,pad._button_center(index,safe,pad._layout_scale(safe)),true)


func _direction() -> void:
	for direction: Vector2 in [Vector2(0.866,0.50),Vector2(-0.766,0.643),Vector2.DOWN]:
		var down := direction == Vector2.DOWN
		_fixture(Vector2(145,178))
		_block(Rect2(10,180,300,8),true)
		await _ticks(4)
		_push_and_tap(direction,1)
		await _ticks(3)
		_check((hero.velocity.y > 0 and hero._drop_left > 0) if down else (hero.velocity.y < -220 and hero._drop_left == 0),
			"one-way jump vs intentional drop "+str(direction))
		for action: StringName in [&"jump",&"attack"]:
			_fixture(Vector2(140,120))
			hero.velocity.y = -40
			_push_and_tap(direction,1 if action == &"jump" else 0)
			await _ticks(2)
			var ok := hero._is_dive and not hero._air_jump_used if down else not hero._is_dive
			if not down:
				ok = ok and ((hero._air_jump_used and hero.velocity.y < -260) if action == &"jump" else hero._attack != null)
			_check(ok,"%s respects deliberate down, not running diagonals %s" % [action,direction])


func _ledges() -> void:
	for height: int in [1,2,16,17,28,29]:
		_fixture(Vector2(137.8,210))
		_block(Rect2(145,210-height,120,120))
		hero.set_physics_process(false)
		await _ticks(2)
		var rise := hero._ledge_rise(1.0,16.0)
		_check(is_equal_approx(rise,height) if height in [2,16] else is_inf(rise),"only vault within 2..16 at "+str(height))
		hero._try_jump(Vector2.RIGHT,false,-1)
		_check((hero._air_jump_used and hero._wall_lock_left == 0) if height <= 28 else hero.velocity.x < -190,
			"wall kick suppression through the last pixel at "+str(height))
	for height: int in [24,72]:
		_fixture(Vector2(137.8,210))
		_block(Rect2(145,210-height,120,120))
		InputRouter.touch_move(Vector2.RIGHT)
		await _ticks(2)
		_check(hero.is_on_wall(), "actual contact before jump at %d" % height)
		InputRouter.touch_action(&"jump",true)
		await _ticks(2)
		_check((hero.velocity.x >= 0 and hero._air_jump_used and hero._wall_lock_left <= 0) if height==24 else (
			hero.velocity.x < -190 and hero._wall_lock_left > 0), "lip priority vs high wall kick %d" % height)
	for kind: String in ["stone","wood","cracked","blocked","tall","hurt","drop","fast","dive"]:
		_fixture(Vector2(137.8,210))
		if kind == "cracked":
			var slab := Slab.new()
			slab.setup(0,Rect2i(145,200,80,16))
			field.add_child(slab)
		else:
			_block(Rect2(145,176 if kind == "tall" else 200,112,8 if kind == "wood" else 88),kind=="wood")
		if kind == "blocked":
			_block(Rect2(112,160,100,18))
		hero._air_jump_used = true
		hero.velocity = Vector2(72,360 if kind=="fast" else 0)
		if kind == "hurt":
			hero._hurt_left = 0.3
		elif kind == "drop":
			hero._drop_left = 0.3
		elif kind == "dive":
			hero.use_weapon(0,true)
		InputRouter.touch_move(Vector2.RIGHT)
		await _ticks(8)
		if kind in ["stone","wood"]:
			_check(hero.is_on_floor() and absf(hero.position.y-200) < 0.5 and hero.position.x > 145,kind+" 10px vault lands")
		else:
			_check(hero.position.y > 208 and (kind == "fast" or hero.position.x < 139),kind+" blocks assistance safely")
	for side: int in [-1,1]:
		for overlap: int in [3,6,8]:
			_fixture(Vector2(150,201))
			var edge := 150+side*(7-overlap)
			_block(Rect2(edge if side > 0 else edge-80,156,80,16))
			hero.velocity.y = -240
			await _ticks(2)
			var slide := (150-hero.position.x)*side
			_check((slide >= overlap and slide < overlap+0.6 and hero.velocity.y < -160 and hero.position.y < 196) if overlap <= 6
				else (slide < 0.1 and hero.position.y >= 199.9), "ceiling side %d overlap %d" % [side,overlap])
	_fixture(Vector2(150,201))
	_block(Rect2(154,156,80,16))
	_block(Rect2(122,154,20,92))
	hero.velocity.y = -240
	await _ticks(2)
	_check(hero.position.x >= 149 and hero.position.y >= 199.9,"never nudge through a side wall")


func _preferences() -> void:
	var path := temp.path_join("settings.cfg")
	var config := ConfigFile.new()
	config.set_value("touch","opacity",0.75)
	config.save(path)
	SettingsManager.configure_path(path)
	_check(not SettingsManager.last_load_recovered and SettingsManager.joystick_mode == "fixed"
		and SettingsManager.touch_opacity == 0.75, "old config silently selects fixed and retains opacity")
	config.set_value("touch","joystick_mode","unknown")
	config.save(path)
	SettingsManager.configure_path(path)
	_check(SettingsManager.joystick_mode == "fixed", "invalid joystick preference falls back")
	SettingsManager.set_value(&"joystick_mode","floating")
	SettingsManager.configure_path(path)
	var loaded := ConfigFile.new()
	_check(loaded.load(path) == OK and loaded.get_value("touch","joystick_mode","") == "floating"
		and SettingsManager.joystick_mode == "floating", "floating survives disk round-trip")
	var panel := PanelSettings.new()
	screen.add_child(panel)
	panel.open_panel()
	var row_found := PanelSettings.ROWS.size() > 11
	if _check(row_found,"settings has dedicated joystick control"):
		var bounds := panel._row_rect(11)
		var arrows := panel._value_regions(11)
		var left: Rect2 = arrows.left_rect
		var right: Rect2 = arrows.right_rect
		_check(panel._row_rect(7).end.y <= bounds.position.y and bounds.end.y <= panel._row_rect(8).position.y
			and bounds.size.y >= 42 and left.size.x >= 60 and right.size.x >= 60 and not left.intersects(right),
			"large separate arrow targets between preset and FPS")
		_finger(6,left.get_center(),true)
		_finger(6,left.get_center(),false)
		_check(panel.value_text(11) == "固定摇杆" and panel.choice == 11, "left arrow selects fixed")
		_finger(6,right.get_center(),true)
		_finger(6,right.get_center(),false)
		_check(panel.value_text(11) == "随手摇杆" and SettingsManager.joystick_mode == "floating", "right arrow selects floating")
	panel.dismiss()
	panel.free()
	SettingsManager.reset_defaults()
	SettingsManager.set_value(&"touch_mode","on")


func _touch_scenes() -> void:
	InputRouter.active_device = &"touch"
	var hub := Hub.new()
	screen.add_child(hub)
	await _ticks(3)
	_check(hub.touch.context_mode == &"hub" and hub.touch.overlay_visible(),"hub owns a contextual touch overlay")
	_check(not "F " in hub.hud.custom_subline and not "Esc" in hub.hud.controls_hint_text(), "no keyboard labels in touch hall")
	var pad := hub.touch
	_check(not pad.button_visible(8) and hub.gate_guide_alpha() > 0.8,"guide only, no empty interaction at spawn")
	_sticks(pad,hub.hud.ability_dock_rect())
	for station: Hub.Station in hub.stations:
		hub.player.position = station.at
		await _ticks(2)
		var hint: String = hub.station_hint(station)
		_check(pad.button_visible(8) and not "记录" in hint and "互动" in hint and not "F " in hint
			and pad._caption(8) != "记录", "touch station "+String(station.id))
	_check(is_zero_approx(hub.gate_guide_alpha()) and "出发" in pad._caption(8),"gate replaces the guide with departure")
	_matrix(pad,hub.hud,&"hub",[0,1,2,3,4,8])
	hub.free()
	var court := Court.new()
	screen.add_child(court)
	_check(court.touch.context_mode == &"training" and court.touch._caption(8)=="记录","training owns record and practice controls")
	_matrix(court.touch,court.hud,&"training",[0,1,2,3,4,5,8,9,10])
	court.free()
	var run_data := Run.new()
	run_data.start(7726,SaveManager.default_meta(),Gen.CURRENT,0,Run.VERSION)
	var dungeon := Builder.new()
	dungeon.run = run_data
	screen.add_child(dungeon)
	dungeon.level.player.position = Vector2(320,110)
	await _ticks(2)
	_check(dungeon.level.touch.context_mode==&"dungeon" and not dungeon.level.touch.button_visible(8),"no empty dungeon interaction")
	for p: Stage.Point in dungeon.level.points:
		if p.type == &"weapon":
			dungeon.level.player.position = p.at
			break
	await _ticks(2)
	_check(dungeon.level.nearest() != null and dungeon.level.touch.button_visible(8),"dungeon loot activates interaction")
	var controls := dungeon.level.touch
	var safe := UiType.safe_rect(screen)
	var button := controls._button_center(6,safe,controls._layout_scale(safe))
	_check(controls.covers_label(Rect2(button-Vector2(36,15),Vector2(72,30)))
		and not controls.covers_label(Rect2(safe.get_center(),Vector2(50,30))),"hide distant door text behind ability buttons only")
	_matrix(dungeon.level.touch,dungeon.hud,&"dungeon",[0,1,2,3,4,5,6,7,8,9,10])
	dungeon.free()
	run_data.current = run_data.map.gate_id
	run_data.visits[run_data.current] = Run.Visit.new()
	run_data.enter_boss_arena()
	var arena := Arena.new()
	arena.run = run_data
	screen.add_child(arena)
	await _ticks(2)
	_check(arena.touch.context_mode==&"boss" and not "Esc" in arena.controls_hint()
		and not "F " in arena.hud.controls_hint_text(), "boss touch leaves saving to pause")
	var combat := arena.touch
	var center := arena.boss.get_global_transform_with_canvas()*Vector2(0,-28)
	_check(combat.combat_visibility(center,40) <= 0.5
		and combat.combat_visibility(Vector2(5,5),40) == 1.0,"preserve the boss silhouette under the right thumb")
	_matrix(arena.touch,arena.hud,&"boss",[0,1,2,3,4,5,6,7,9,10],arena)
	await _arena_jump(arena)
	arena.free()
	screen.size = Vector2i(1600,720)
	SettingsManager.reset_defaults()


func _arena_jump(arena: Arena) -> void:
	screen.size = Vector2i(1600,720)
	arena.boss.set_physics_process(false)
	var player := arena.player
	player.position = Vector2(40,Patterns.FLOOR_Y-1)
	player.velocity = Vector2.ZERO
	await _ticks(4)
	var pad := arena.touch
	var safe := UiType.safe_rect(screen)
	var jump := pad._button_center(1,safe,pad._layout_scale(safe))
	_steer(pad,Vector2(0.866,0.5))
	var early_dive := false
	var peak := player.position.y
	var stable := 0
	var ledge := Patterns.LEFT_PLATFORM
	for f: int in 60:
		if f in [0,3,6,9]:
			_finger(3,jump,f==0 or f==6)
		await _ticks(1)
		early_dive = early_dive or player._is_dive
		peak = minf(peak,player.position.y)
		if player.is_on_floor() and absf(player.position.y-ledge.position.y)<0.5 and player.position.x > ledge.position.x and player.position.x < ledge.end.x:
			stable += 1
		else:
			stable = 0
	_finger(1,Touch._home(safe,pad._layout_scale(safe)),false)
	print("M4D boss left platform, 30 deg, 50 ms x2 peak=%.2f stable=%d" % [Patterns.FLOOR_Y-peak,stable])
	_check(Patterns.FLOOR_Y-peak >= 105 and not early_dive and stable >= 6,"real boss left platform, running at 30 degrees and tapping twice")


func _sticks(pad: Touch, dock: Rect2) -> void:
	var safe := UiType.safe_rect(screen)
	var k := pad._layout_scale(safe)
	var r := 68.0*k
	var home := Vector2(145*k,safe.end.y-117*k)
	_finger(9,home+Vector2(1.45*r,0),true)
	_check(pad._joystick_origin.is_equal_approx(home) and InputRouter.axis().x > 0.95,"fixed wide ring steers immediately")
	pad._drag(9,home-Vector2(3*r,0))
	_check(InputRouter.axis().x < -0.95 and pad._joystick_origin.is_equal_approx(home),"fixed stick clamped without drift")
	_finger(9,home,false)
	_check(InputRouter.axis().is_zero_approx() and not pad._press(9,home+Vector2(2*r,0)), "fixed outside ring cannot steer")
	pad._release(9)
	SettingsManager.set_value(&"joystick_mode","floating",false)
	var at := Vector2(440,650)
	_finger(9,at,true)
	_check(not Rect2(pad._joystick_origin,Vector2.ZERO).grow(r).intersects(dock)
		and InputRouter.axis().is_zero_approx(),"floating at 440,650 clears dock and starts neutral")
	pad._drag(9,at+Vector2(42,0))
	for i: int in [0,1,2,0,1,2]:
		var p := pad._button_center(i,safe,k)
		_finger(4,p,true)
		var pressed := InputRouter.pressed(Touch.ACTIONS[i])
		_finger(4,p,false)
		_check(pressed and InputRouter.axis().x > 0.80 and pad._joystick_id == 9,"right tap leaves left stick held "+str(i))
	_finger(9,at,false)
	at = Vector2(510,360)
	_finger(9,at,true)
	_check(pad._joystick_origin.is_equal_approx(at),"floating follows thumb above dock")
	SettingsManager.set_value(&"joystick_mode","fixed",false)
	_check(InputRouter.axis().is_zero_approx() and pad._joystick_id == Touch.NO_FINGER,"switching mode cancels old fingers")
	InputRouter.clear()


func _matrix(pad: Touch, hud: Hud, mode: StringName, visible: Array, arena: Arena = null) -> void:
	var default_min := INF
	var max_scale_min := INF
	var radii := [52,40,40,40,34,34,30,30,36,28,28]
	var actions := [&"attack",&"jump",&"dash",&"parry",&"skill",&"ultimate",&"gadget_1",&"gadget_2",
		&"interact",&"use_flask",&"swap_weapons"]
	if mode == &"training":
		actions[9] = &"reset_training"
		actions[10] = &"cycle_outfit"
	var active: Array = []
	for idx: int in 11:
		if pad.button_visible(idx):
			active.append(idx)
	_check(active == visible, "%s shows correct actions %s" % [mode,active])
	for extent: Vector2i in [Vector2i(1600,720),Vector2i(1280,720),Vector2i(1280,768),Vector2i(1280,960)]:
		screen.size = extent
		var safe := UiType.safe_rect(screen)
		for preset: String in ["phone","tablet"]:
			SettingsManager.set_value(&"touch_preset",preset,false)
			for factor: float in [0.8,1.0,1.3]:
				SettingsManager.set_value(&"touch_scale",factor,false)
				var tag := "%s %s %s x%.1f" % [mode,extent,preset,factor]
				var k := pad._layout_scale(safe)
				var dock: Rect2 = hud.ability_dock_rect()
				InputRouter.active_device = &"gamepad"
				var mixed := hud.ability_dock_rect()
				InputRouter.active_device = &"touch"
				var top := arena.boss_bar_rect() if arena != null else Rect2()
				var joy := Vector2(145*k,safe.end.y-117*k)
				var ring := Rect2(joy,Vector2.ZERO).grow(68*k)
				var clear := safe.encloses(ring) and not dock.intersects(ring)
				var mixed_clear := mixed.has_area() and not mixed.intersects(ring)
				var sized := Touch.JOYSTICK_RADIUS >= 68 and (factor != 1.0 or k >= 1.02)
				var dispatch := true
				var min_gap := INF
				for i: int in 11:
					var c := pad._button_center(i,safe,k)
					var r := pad._radius(i)*k
					InputRouter.clear()
					_finger(8,c,true)
					var got: StringName = pad._fingers.get(8,&"")
					_finger(8,c,false)
					if i not in visible:
						dispatch = dispatch and got == &""
						continue
					dispatch = dispatch and got == actions[i] and InputRouter.consume(actions[i])
					sized = sized and r >= float(radii[i])*k-0.01
					var box := Rect2(c,Vector2.ZERO).grow(r+6.0)
					clear = clear and safe.encloses(box) and not dock.intersects(box) and not top.intersects(box)
					mixed_clear = mixed_clear and not mixed.intersects(box)
					if mode == &"dungeon":
						clear = clear and not box.intersects(Rect2(safe.end.x-252,18,228,178))
					for j: int in visible:
						if j < i:
							min_gap = minf(min_gap,c.distance_to(pad._button_center(j,safe,k))-r-pad._radius(j)*k)
				if factor == 1.0:
					default_min = minf(min_gap,default_min)
				elif factor == 1.3:
					max_scale_min = minf(min_gap,max_scale_min)
				_check(sized and min_gap >= (14.0 if factor == 1.0 else 10.0), tag+" radii & gap %.2f" % min_gap)
				_check(clear,tag+" avoids dock, safe edges, boss bar and map")
				_check(mixed_clear,tag+" gamepad and touch dock also stays clear")
				_check(dispatch,tag+" real touch center dispatch and hidden suppression")
	print("M4D %s minimum gaps, 1.0x=%.2f 1.3x=%.2f" % [mode,default_min,max_scale_min])
	SettingsManager.set_value(&"touch_preset","phone",false)
	SettingsManager.set_value(&"touch_scale",1.0,false)
	InputRouter.clear()
