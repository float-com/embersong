extends "res://tests/m2_suite.gd"
## M4G contracts. Test through the same physics bodies, signals and snapshots as a room.
const Pickup = preload("res://src/world/spirit_pickup.gd")
const Slab = preload("res://src/world/breakable_floor.gd")
const Layers = preload("res://src/core/collision_layers.gd")
const HudG = preload("res://src/ui/dungeon_hud.gd")
const ArenaG = preload("res://src/world/boss_arena.gd")
const LanesG = preload("res://src/core/boss_patterns.gd")
const STEP := 1.0 / 60.0
var _field: Node2D
var _target: Node2D
var _receipt: Array[int] = []


func exercise() -> bool:
	await _pickup_cases()
	await _door_ledger()
	await _exit_overlay()
	await _framing_cases()
	await _rack_and_report()
	await _bow_and_cancel()
	await _ticks(4)
	return true


func _body(rect: Rect2, layer: int) -> StaticBody2D:
	var wall := StaticBody2D.new()
	wall.position = rect.get_center()
	wall.collision_layer = layer
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	wall.add_child(shape)
	_field.add_child(wall)
	return wall


func _issue(at: Vector2, age: float, bounce: int = 0, kind: StringName = &"crystal") -> Pickup:
	var item := Pickup.new()
	item.launch(_target,at,Vector2.ZERO,kind,1,false)
	item.set_physics_process(false)
	item.age = age
	item.bounces = bounce
	item.collected.connect(func(): _receipt.append(item.value))
	return item


func _pickup_cases() -> void:
	_field = Node2D.new()
	_field.position = Vector2(13,7)
	add_child(_field)
	_target = Node2D.new()
	_field.add_child(_target)
	_body(Rect2(192,100,8,140),Layers.WORLD)
	_body(Rect2(260,240,100,16),Layers.WORLD)
	_body(Rect2(700,198,120,8),Layers.ONE_WAY)
	var slab := Slab.new()
	slab.setup(0,Rect2i(440,240,80,16),false,true)
	_field.add_child(slab)
	await _ticks(2)
	_target.position = Vector2(100,230)
	var near := _issue(Vector2(104.26,210),4*STEP)
	near._physics_process(STEP)
	_check(_receipt.is_empty() and not near.pull,"direct collection cannot precede 100 ms")
	near._physics_process(STEP)
	_check(_receipt==[1] and near.bounces==0,"frame 1512: 4.26px pass pays at step six without a bounce")
	near._physics_process(STEP)
	_check(_receipt==[1],"a second tick in the same frame cannot repay")
	var rim := _issue(Vector2(128,210),.10)
	rim._physics_process(STEP)
	_check(rim.is_queued_for_deletion(),"28px direct radius is inclusive")
	var away := _issue(Vector2(128.1,210),.55)
	away._physics_process(STEP)
	_check(not away.pull and not away.is_queued_for_deletion(),"outside direct range still requires a bounce")
	var coin := _issue(Vector2(100,210),.30,0,&"coin")
	coin._physics_process(STEP)
	_check(not coin.pull and not coin.is_queued_for_deletion(),"coins keep ballistic flight")
	var landed := _issue(Vector2(28,210),.326,1)
	landed._physics_process(STEP)
	_check(not landed.pull,"landed pickup cannot start early")
	landed._physics_process(STEP)
	_check(landed.pull,"ground attraction starts at 350 ms")
	var edge := _issue(Vector2(-12,210),.70,3)
	edge._physics_process(STEP)
	_check(edge.pull,"ordinary landed pull includes 112px")
	var outside := _issue(Vector2(-12.1,210),.70,3)
	outside._physics_process(STEP)
	_check(not outside.pull,"matched-seed decision: no pull at 112.1px")
	var old_shape := outside.snapshot()
	_check(old_shape.size()==8 and old_shape.has_all(["pos","vel","age","kind","pull","bounces","value","elite"]),"M4E/M4F drop field set remains readable")
	var stored := Pickup.new()
	stored.resume(old_shape,_target)
	stored.set_physics_process(false)
	_check(stored.snapshot()==old_shape,"unclaimed legacy drop round trips")
	_target.position = Vector2(186,215)
	for age: float in [.11,.70]:
		var blocked := _issue(Vector2(206,195),age,0 if age<.35 else 3)
		blocked._physics_process(STEP)
		_check(not blocked.pull and not blocked.is_queued_for_deletion(),"thin wall blocks contact and magnet %.2f"%age)
	var resumed := _issue(Vector2(234,195),1.0,2)
	resumed.pull = true
	resumed.velocity = Vector2(-450,0)
	resumed._physics_process(STEP)
	_check(not resumed.pull and resumed.position.x>200 and not resumed.is_queued_for_deletion(),"a blocked resumed magnet releases before advancing")
	_target.position = Vector2(310,246)
	var floor_drop := _issue(Vector2(310,275),.90,3)
	floor_drop._physics_process(STEP)
	_check(not floor_drop.pull,"solid floor blocks upward attraction")
	_target.position = Vector2(480,240)
	var secret := _issue(Vector2(480,290),.7,3)
	secret._physics_process(STEP)
	_check(not secret.pull and not secret.is_queued_for_deletion(),"unbroken crypt slab rejects pull")
	var old_position := secret.position
	for tick: int in 18:
		secret._physics_process(STEP)
	_check(secret.position==old_position and not secret.is_queued_for_deletion(),"sealed crypt stays unpaid over time")
	_barrier_sweep(slab)
	_target.position = Vector2(480,240)
	slab.shatter()
	HitstopManager.clear()
	await _ticks(2)
	if is_instance_valid(secret):
		secret._physics_process(STEP)
		_check(secret.pull,"opening the crypt makes the same drop accessible")
	else:
		_check(false,"sealed crypt drop must survive until opening")
	_target.position = Vector2(760,195)
	var platform := _issue(Vector2(760,224),.70,3)
	platform._physics_process(STEP)
	_check(platform.pull,"a pass-through platform is not a solid seal")
	_field.free()


func _door_ledger() -> void:
	var trip := Run.new()
	trip.start(7728,{},Gen.SEAMLESS_V4)
	var stage := preload("res://src/world/dungeon_room.tscn").instantiate() as Stage
	stage.run = trip
	add_child(stage)
	stage.player.set_physics_process(false)
	for enemy: Enemy in stage.foes: enemy.set_physics_process(false)
	var bar := HudG.new()
	bar.level = stage
	bar.run = trip
	var gate := Stage.Point.new()
	gate.type = &"arch"
	if not _check(bar.has_method("exit_detail"),"door has a contextual crystal reminder"):
		bar.free()
		stage.free()
		return
	_check(bar.call("exit_detail",gate)=="","no reminder for an empty room")
	stage._scatter(Vector2(200,120),40,6,true)
	_check(bar.call("exit_detail",gate)=="本房尚余 6 枚魂晶","count value not shard bodies, ignore coins")
	var plain := Stage.Point.new()
	plain.type = &"scroll"
	_check(bar.call("exit_detail",plain)=="","no reminder at a non-exit")
	var item: Pickup = stage.pickups.back()
	item.position = stage.player.position-Vector2(0,20)
	item.age = .10
	item._physics_process(STEP)
	item._physics_process(STEP)
	stage.capture()
	_check(trip.state.crystals==2 and trip.elite_crystals==2 and trip.base_crystals()==0,"elite payout is idempotent")
	_check(trip.visit().drops.size()==7 and bar.call("exit_detail",gate)=="本房尚余 4 枚魂晶","only unclaimed drops enter the checkpoint and hint")
	bar.free()
	stage.free()
	await _ticks(1)


func _barrier_sweep(slab: Slab) -> void:
	# Replay the same paired seeds with a real WORLD blocker between both endpoints.
	var rng := RandomNumberGenerator.new()
	var rejected := 0
	var cases := 0
	var original := _receipt.size()
	for seed_id: int in [71360,33342,86944,64510,88837,1978,31396,47349,82132,15830]:
		for kit: int in 3:
			rng.seed = seed_id*10+kit
			for test: int in 6:
				var short := test%2 == 0
				var margin := rng.randf_range(2,5) if short else rng.randf_range(10,44)
				var a: Vector2
				var b: Vector2
				if test<2:
					var y := rng.randf_range(112,218)
					a = Vector2(192-margin,y)
					b = Vector2(200+margin,y+2)
				else:
					var x := rng.randf_range(270,350) if test<4 else rng.randf_range(448,512)
					a = Vector2(x,240-margin)
					b = Vector2(x+2,256+margin)
				_target.position = a+Vector2(0,20)
				var drop := _issue(b,.70,0 if short else 3)
				drop._physics_process(STEP)
				cases += 1
				if not drop.pull and not drop.is_queued_for_deletion():
					rejected += 1
				drop.free()
	_check(cases==180 and rejected==cases and _receipt.size()==original and is_instance_valid(slab),
		"walls, floors and slabs: %d/%d blocked across short/landed samples"%[rejected,cases])
	_target.position = Vector2(259,215)
	var moving := _issue(Vector2(227,195),.80,3)
	moving._physics_process(STEP)
	_check(moving.pull,"clear line starts attraction")
	_target.position.x = 185
	moving._physics_process(STEP)
	_check(not moving.pull and moving.position.x>200 and _receipt.size()==original,
		"crossing behind a wall cancels live attraction and blocks payment")
	moving.free()


func _framing_cases() -> void:
	var screen := SubViewport.new()
	screen.world_2d = World2D.new()
	screen.size = Vector2i(960,720)
	add_child(screen)
	var previous := SettingsManager.camera_framing
	SettingsManager.set_value(&"camera_framing","mobile_close",false)
	var arena := ArenaG.new()
	screen.add_child(arena)
	arena.player.set_physics_process(false)
	arena.boss.set_physics_process(false)
	arena._show_touch(true)
	var safe := Rect2(Vector2.ZERO,screen.size)
	var lanes := 0
	var body_ok := 0
	var exact := 0
	var total := 0
	var edge_ok := 0
	var extremes := 0
	var min_zoom := INF
	var has_edges := arena.has_method("boss_edge") and arena.has_method("edge_pillars")
	for hero_x: float in [31,118,196,220,324,440,556,660,684,762,849]:
		for layout: int in 2:
			for jump: float in [-810,-158,-72,-46,46,72,158,810]:
				var foe_x := clampf(hero_x+jump,34,846)
				arena.player.position = Vector2(hero_x,240)
				arena.boss.position = Vector2(foe_x,240)
				arena.boss.pillars = LanesG.build_pillar_layout(hero_x,layout)
				arena._update_camera(STEP,true)
				arena.camera.force_update_scroll()
				var view := arena.get_canvas_transform()
				min_zoom = minf(min_zoom,arena.camera.zoom.x)
				total += 1
				var feet := view*arena.player.position
				var hand := view*Vector2(foe_x,174)
				if safe.grow(-8).has_point(feet) and feet.y>540 and feet.y<617 and (absf(jump)>158 or safe.grow(-8).has_point(hand)):
					body_ok += 1
				if absf(foe_x-hero_x)>500:
					extremes += 1
					if has_edges and arena.call("boss_edge",safe)==signi(int(foe_x-hero_x)):
						edge_ok += 1
				# A 4:3 camera sees at most 452px at this zoom. Check the physically
				# achievable cases separately from the two outer refuge corners.
				var full := 0
				for p: Dictionary in arena.boss.pillars:
					if safe.grow(-8).has_point(view*Vector2(p.x-28,240)) and safe.grow(-8).has_point(view*Vector2(p.x+28,240)):
						full += 1
				var beyond: Array = arena.call("edge_pillars",safe) if has_edges else []
				if full>=3 or (has_edges and full+beyond.size()>=3):
					lanes += 1
				# Compute a lower bound independently. A refuge player or a
				# nearby boss can be farther than the entire viewport from lane 3.
				var left := minf(hero_x,foe_x) if absf(foe_x-hero_x)<=200 else hero_x
				var right := maxf(hero_x,foe_x) if absf(foe_x-hero_x)<=200 else hero_x
				var beyond_fit := (layout==0 and 512+28-left>452) or (layout==1 and right-(368-28)>452)
				if full>=3 or (beyond_fit and full>=2 and not beyond.is_empty()):
					exact += 1
	_check(min_zoom>=2.12,"tablet min zoom >= 2.12 observed %.4f"%min_zoom)
	_check(body_ok==total,"hero feet and melee raised weapon remain visible %d/%d"%[body_ok,total])
	_check(extremes>0 and edge_ok==extremes,"far-side marker tracks both edges %d/%d"%[edge_ok,extremes])
	_check(lanes==total and exact==total,"three lane strips including edge cues %d/%d, physical fit %d/%d"%[lanes,total,exact,total])
	# With the target off-screen, looking away should not replace the
	# third danger on the approach with a closer seal behind the hero.
	for side: int in [-1,1]:
		var tracks := [368,484,600] if side>0 else [512,396,280]
		arena.player.facing = -side
		arena.player.position.x = 255 if side>0 else 625
		arena.boss.position.x = 846 if side>0 else 34
		arena.boss.pillars = LanesG.build_pillar_layout(arena.player.position.x,1 if side>0 else 0)
		arena._update_camera(STEP,true)
		arena.camera.force_update_scroll()
		var projected := arena.get_canvas_transform()
		var shown := 0
		for center: int in tracks:
			if safe.grow(-8).has_point(projected*Vector2(center-28,240)) and safe.grow(-8).has_point(projected*Vector2(center+28,240)):
				shown += 1
		_check(shown==3,"three full seals facing distant boss side %d while looking away (%d/3)"%[side,shown])
	var boss := arena.boss
	boss.move = &"iai_triple"
	boss.move_stage = 2
	boss._windup_left = .10
	if _check(boss.has_method("parry_warning"),"blade and edge indicators share the parry timer"):
		_check(boss.call("parry_warning"),"third iai warns during windup")
		boss._windup_left = 0
		_check(not boss.call("parry_warning"),"no stale third strike glint on recovery")
		boss.move = &"teleport_backstab"
		boss.move_stage = 1
		boss._windup_left = .27
		_check(boss.call("parry_warning"),"reappeared backstab is parryable")
		boss.move = &"wall_charge"
		_check(not boss.call("parry_warning"),"red charge has no parry glint")
	boss.pillars = LanesG.build_pillar_layout(440,0)
	boss.pillars[0].age = .32
	var view := arena.get_canvas_transform()
	var tip := view*Vector2(303,208)
	var alpha := arena.touch.combat_visibility(tip+Vector2(30,-8),30)
	_check(alpha>=.22 and alpha<=.26,"warning fades overlapping button across world-scaled width %.3f"%alpha)
	screen.free()
	SettingsManager.set_value(&"camera_framing",previous,false)
	await _ticks(2)


func _rack_and_report() -> void:
	var screen := SubViewport.new()
	screen.size = Vector2i(960,720)
	screen.world_2d = World2D.new()
	add_child(screen)
	var hub := preload("res://src/world/wangsheng_hub.gd").new()
	hub.save_slot = 3
	screen.add_child(hub)
	await _ticks(3)
	hub._open_weapon_slot_picker(1)
	var paper := hub.menu.options[hub._rack_pool.find(Weapons.OFF_ID)].detail
	var shield := hub.menu.options[hub._rack_pool.find(Weapons.WARDEN)].detail
	_check("含空中滑翔" in paper and not "将失去" in paper,"umbrella confirms retained glide")
	_check("13 帧宽窗 · 早按格挡减伤 65%" in shield and "将失去空中滑翔" in shield,
		"shield details distinguish guard and loss of glide")
	var fit := true
	for width: int in [854,960,1280,1600,1680]:
		screen.size = Vector2i(width,720)
		for page: int in 3:
			hub._open_weapon_slot_picker(1,page)
			for i: int in hub.menu.options.size():
				var bounds := hub.menu.option_text_bounds(i)
				var line: Rect2 = bounds.detail_rect
				fit = fit and bounds.box.encloses(line) and not line.intersects(bounds.label_rect)
				fit = fit and hub.menu._panel().encloses(bounds.box)
	_check(fit,"weapon and loss labels stay in each row on all five screens")
	hub._open_weapon_slot_picker(1,1)
	var darts := hub.menu.options[hub._rack_pool.find(Weapons.KUNAI)]
	_check(not darts.enabled and "双镖 ×6 组" in darts.detail,"locked darts preview gives shot grouping")
	hub.selected_weapons.assign([Weapons.OFF_ID,Weapons.MAIN_ID])
	hub._open_weapon_slot_picker(0)
	_check("将失去空中滑翔" in hub.menu.options[hub._rack_pool.find(Weapons.CROSSBOW)].detail,"losing umbrella in primary slot also warns")
	hub._open_weapon_slot_picker(1)
	_check(not "将失去" in hub.menu.options[hub._rack_pool.find(Weapons.CROSSBOW)].detail,"other slot retains glide")
	hub.menu.dismiss()
	var trip := Run.new()
	trip.start(7728,{})
	var summary := {"title":"零伤赤蝶","no_hit_boss":true,"bill":{"base":4,"boss":0,"total":4,"before":7,"after":11}}
	hub.menu.show_m3b_report(trip,true,"胜","未拾碑文",summary)
	var labels := hub.menu.settlement.measured_labels()
	var name_box := Rect2()
	var caption := Rect2()
	var zero := Color.WHITE
	var gain := Color.WHITE
	for label: Dictionary in labels:
		match label.value:
			"零伤赤蝶": name_box = label.rect
			"Boss 战零受击": caption = label.rect
			"煞影  0": zero = label.get("ink",Color.WHITE)
			"基础  4": gain = label.get("ink",Color.WHITE)
	_check(caption.has_area() and name_box.has_area() and caption.position.y>=name_box.end.y,
		"Boss-only qualifier sits below the no-hit title")
	_check(zero.get_luminance()<gain.get_luminance() and zero.get_luminance()>.28,
		"zero chips remain readable with lower contrast")
	hub.menu.dismiss()
	summary.title = "夜行客"
	hub.menu.show_m3b_report(trip,false,"败","未拾碑文",summary)
	_check(not hub.menu.settlement.measured_labels().any(func(l: Dictionary)->bool: return l.value=="Boss 战零受击"),
		"no other honor receives the caption")
	hub.menu.dismiss()
	screen.free()
	SfxSynth.stop_bgm()
	await _ticks(2)


func _hero_fixture() -> Player:
	_field = Node2D.new()
	add_child(_field)
	_body(Rect2(0,240,660,40),Layers.WORLD)
	var hero := Player.new()
	hero.position = Vector2(220,240)
	_field.add_child(hero)
	return hero


func _bow_and_cancel() -> void:
	var before := InputRouter.active_device
	InputRouter.clear()
	var hero := _hero_fixture()
	await _ticks(3)
	hero.state.equip_weapon(1,Weapons.LONGBOW)
	hero.refresh_equipment()
	_check(hero.use_weapon(1) and hero.ammunition(1)==5,"bow windup does not consume ammunition")
	await _ticks(4)
	var drawing := hero.get_node_or_null("BowDraw") as Node2D
	_check(is_instance_valid(drawing) and drawing.visible and hero.ammunition(1)==5,"golden bow cue in startup")
	_check(SfxSynth.DUNGEON_CUES.has(&"plum_draw") and SfxSynth.DUNGEON_CUES.get(&"plum_draw",1.0)<=.18,"draw sound fits the ten-frame startup")
	await _ticks(7)
	_check(is_instance_valid(drawing) and not drawing.visible and hero.ammunition(1)==4,"draw vanishes at the single shot")
	_field.free()
	for tick: int in [1,2,3]:
		hero = _hero_fixture()
		await _ticks(3)
		InputRouter.touch_action(&"attack",true)
		await _ticks(tick)
		InputRouter.touch_action(&"attack",false)
		InputRouter.touch_action(&"dash",true)
		await _ticks(1)
		_check((hero._dash_left>0 and hero._attack==null) if tick<=2 else (hero._dash_left<=0 and hero._attack!=null),
			"touch slip guard only on two initial ticks, sampled %d"%tick)
		InputRouter.clear()
		_field.free()
	hero = _hero_fixture()
	await _ticks(2)
	InputRouter.active_device = &"keyboard"
	_check(hero.begin_primary_attack() and not hero.begin_dash(),"keyboard retains original startup lock")
	hero._clear_attack()
	InputRouter.active_device = &"touch"
	hero.state.parry_crit_left = .5
	_check(hero.begin_primary_attack() and not hero.begin_dash(),"an earned critical counter cannot be consumed by a slip")
	hero._clear_attack()
	hero.state.equip_weapon(1,Weapons.LONGBOW)
	hero.refresh_equipment()
	_check(hero.use_weapon(1) and not hero.begin_dash(),"offhand shot retains authored startup")
	_field.free()
	InputRouter.active_device = before
	await _ticks(2)


func _exit_overlay() -> void:
	var device := InputRouter.active_device
	var screen := SubViewport.new()
	screen.world_2d = World2D.new()
	screen.size = Vector2i(1600,720)
	add_child(screen)
	var route := Builder.new()
	var trip := Run.new()
	trip.start(7728,{},Gen.SEAMLESS_V4)
	route.run = trip
	screen.add_child(route)
	await _ticks(3)
	var stage := route.level
	var gate: Stage.Point
	for point: Stage.Point in stage.points:
		if point.type==&"arch": gate = point
	stage.player.position = gate.at
	stage.player.set_physics_process(false)
	route._show_touch(true)
	stage._scatter(gate.at-Vector2(192,6),9,3,false)
	var hud := route.hud
	var checks := 0
	var count := 0
	for width: int in [854,960,1280,1600,1680]:
		screen.size = Vector2i(width,720)
		var safe := Rect2(Vector2.ZERO,screen.size)
		for active: StringName in [&"touch",&"gamepad"]:
			InputRouter.active_device = active
			for scale: float in [.82,1.0,1.25]:
				stage.touch.control_scale = scale
				var size_x := 178.0 if active==&"touch" else 248.0
				var start := Vector2(width-141,340)
				var box := Rect2(start-Vector2(size_x/2,52),Vector2(size_x,57))
				if hud.has_method("_prompt_box"):
					box = hud.call("_prompt_box",start,size_x,22.0,safe)
				if safe.encloses(box) and not stage.touch.covers_label(box) and not box.intersects(hud.map_box()):
					checks += 1
				count += 1
	_check(count==30 and count==checks,"gate detail clears live touch circles %d/%d"%[checks,count])
	var dest := gate.dest
	var from := trip.current
	_check(hud.exit_detail(gate)=="本房尚余 3 枚魂晶" and route.interact(),"reminder never blocks travel")
	await _ticks(4)
	_check(trip.current==dest and trip.visits[from].drops.size()==4 and trip.state.crystals==0,
		"departing preserves all unpaid drops in their original room")
	screen.free()
	InputRouter.active_device = device
	await _ticks(3)
