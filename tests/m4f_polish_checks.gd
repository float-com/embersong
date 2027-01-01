extends "res://tests/m4d_mobile_ux_checks.gd"
## Use live CharacterBody2Ds and route the same two-finger events as Android.
const Lanes = preload("res://src/core/boss_patterns.gd")
const BossF = preload("res://src/entities/enemies/boss_wuwang.gd")
const LimitsF = preload("res://src/core/combat_constants.gd")
const Extents := [Vector2i(1600,720), Vector2i(1680,720), Vector2i(1280,720), Vector2i(960,720)]


func exercise() -> bool:
	var previous := InputRouter.active_device
	var previous_path := SettingsManager.get_settings_path()
	var rate := Engine.physics_ticks_per_second
	SettingsManager.configure_path(temp.path_join("mobile.cfg"))
	SettingsManager.reset_defaults()
	screen = SubViewport.new()
	screen.size = Extents[0]
	screen.world_2d = World2D.new()
	add_child(screen)
	await _dash_cases()
	_clear_field()
	Engine.physics_ticks_per_second = rate
	await _views()
	_clear_field()
	SettingsManager.configure_path(previous_path)
	InputRouter.active_device = previous
	SfxSynth.stop_bgm()
	await _ticks(42)
	return true


func _dash_cases() -> void:
	var passed := 0
	var count := 0
	var minimum := INF
	var maximum := 0.0
	for hz: int in [60,100]:
		Engine.physics_ticks_per_second=hz
		for side: int in [-1,1]:
			for kind: int in [Enemy.SHIELD,Enemy.GOLEM,BossF.BOSS_KIND,-2,Gen.TORCH_BRUTE]:
				for offset: int in [0,8,35,50]:
					_fixture(Vector2(300,239))
					_block(Rect2(0,240,640,40))
					await _ticks(3)
					var foe: Enemy = BossF.new() if kind==BossF.BOSS_KIND else Enemy.new()
					foe.kind=Enemy.GOLEM if kind==-2 else kind
					foe.in_dungeon=true
					foe.position=Vector2(300+side*offset,240)
					field.add_child(foe)
					foe.set_physics_process(false)
					var rear := foe
					if kind==-2:
						rear=Enemy.new()
						rear.kind=Enemy.GOLEM
						rear.position=Vector2(300+side*(offset+32),240)
						field.add_child(rear)
						rear.set_physics_process(false)
					hero.facing=side
					var started := hero.begin_dash()
					var last_x := hero.position.x
					var reversal := 0.0
					var mask_ok := true
					var extra := 0
					for tick: int in ceili(.43*hz):
						if kind==Gen.TORCH_BRUTE and tick<.17*hz:
							foe.position.x-=side*225.0/hz
						await _ticks(1)
						mask_ok = mask_ok and bool(hero.collision_mask & Layers.WORLD)
						if hero._dash_left<=0 and not (hero.collision_mask & Layers.ENEMY):extra+=1
						reversal=maxf(reversal,(last_x-hero.position.x)*side)
						last_x=hero.position.x
					var margin := (hero.position.x-rear.position.x)*side
					minimum=minf(margin,minimum)
					maximum=maxf(reversal,maximum)
					count+=1
					var half := 16 if kind in [-2,Enemy.GOLEM] else (15 if kind==BossF.BOSS_KIND else 8)
					var ok := started and mask_ok and margin>=half+6.95 and reversal<.32 and bool(hero.collision_mask&Layers.ENEMY) and extra<=ceili(.14*hz)+1
					if kind == -2 and offset == 50:
						_check(extra > 1, "late contact uses grace after dash")
					if _check(ok,"dash hz=%d side=%d kind=%d from=%d back=%.2f bounce=%.2f grace=%d"%[hz,side,kind,offset,margin,reversal,extra]):passed+=1
			_fixture(Vector2(300,239))
			_block(Rect2(0,240,640,40))
			_block(Rect2(361 if side==1 else 219,100,20,142))
			await _ticks(3)
			hero.facing=side
			hero.begin_dash()
			await _ticks(ceili(.43*hz))
			_check((hero.position.x-300)*side<54.1 and (hero.position.x-300)*side>=53 and hero.collision_mask&Layers.WORLD,"solid wall stops dash")
			_fixture(Vector2(300,239))
			_block(Rect2(0,240,640,40))
			_block(Rect2(361 if side==1 else 219,100,20,142))
			var corner := Enemy.new()
			corner.kind = Enemy.GOLEM
			corner.position = Vector2(300 + 43 * side, 240)
			field.add_child(corner)
			corner.set_physics_process(false)
			await _ticks(3)
			hero.facing = side
			hero.begin_dash()
			var peak := 0.0
			var lost := 0.0
			for i: int in ceili(.5 * hz):
				await _ticks(1)
				var at := (hero.position.x - 300) * side
				peak = maxf(peak, at)
				lost = maxf(lost, peak - at)
			_check(peak < 54.1 and lost < .32 and (hero.position.x - corner.position.x) * side > 23.0
				and hero.collision_mask & Layers.ENEMY and hero._invulnerable_left <= 0.0,
				"corner stops world sweep and releases contact without rebound, extra immunity or trapping")
	print("M4F dash passes ",passed,"/",count," worst rear margin=",minimum," reversal=",maximum)
	_check(LimitsF.DASH_SPEED*LimitsF.DASH_DURATION>=84 and LimitsF.DASH_SPEED*LimitsF.DASH_DURATION<=92 and LimitsF.DASH_INVINCIBILITY>=.28,"dash tuning and invulnerability")


func _views() -> void:
	var config := SettingsManager.get_settings_path()
	_check(SettingsManager.get("camera_framing")=="auto","old settings default to auto")
	for pref: String in ["standard","mobile_close","auto"]:
		SettingsManager.set_value(&"camera_framing",pref)
		SettingsManager.configure_path(config)
		SettingsManager.ensure_loaded()
		_check(SettingsManager.get("camera_framing")==pref,"camera persisted "+pref)
	SettingsManager.set_value(&"camera_framing","typo",false)
	_check(SettingsManager.get("camera_framing")=="auto","reject unknown framing")
	SettingsManager.set_value(&"touch_mode","on",false)
	InputRouter.active_device=&"touch"
	var trip := Run.new()
	trip.start(7728,{})
	var dungeon := Builder.new()
	dungeon.run=trip
	screen.add_child(dungeon)
	await _ticks(3)
	var stage:=dungeon.level
	var hud:=dungeon.hud
	for extent: Vector2i in Extents:
		screen.size=extent
		stage._update_camera(0,true)
		stage.camera.force_update_scroll()
		var height:=extent.y/stage.camera.zoom.y
		var foot:float=(stage.player.get_canvas_transform()*stage.player.position).y/extent.y
		_check(height>=235.9 and height<=244.1 and foot>=.78 and foot<=.82,"close view %s h %.1f feet %.3f"%[extent,height,foot])
	_check(hud.has_method("vitals_rect") and hud.call("vitals_rect").end.y<=screen.size.y*.18 and hud._portrait.size==Vector2(68,68),"compact portrait and double bar height")
	_check(hud.has_method("dock_visible") and not hud.call("dock_visible"),"pure touch hides desktop dock")
	InputRouter.active_device=&"gamepad"
	_check(hud.has_method("dock_visible") and hud.call("dock_visible"),"mixed gamepad still uses dock")
	screen.size=Vector2i(1280,720)
	stage.touch.set_overlay(false)
	stage._update_camera(0,true)
	_check(is_equal_approx(stage.camera.zoom.y,2.5),"desktop original zoom")
	screen.size=Vector2i(1680,720)
	stage._update_camera(0,true)
	_check(stage.camera.zoom.y>2.94,"auto ultrawide")
	SettingsManager.set_value(&"camera_framing","standard",false)
	stage._update_camera(0,true)
	_check(is_equal_approx(stage.camera.zoom.y,2.5),"forced desktop")
	SettingsManager.set_value(&"camera_framing","mobile_close",false)
	screen.size=Vector2i(1280,720)
	stage._update_camera(0,true)
	_check(stage.camera.zoom.y>2.94,"forced close")
	SettingsManager.set_value(&"camera_framing","auto",false)
	InputRouter.active_device=&"touch"
	stage.touch.set_overlay(true)
	_button_matrix(stage.touch,hud)
	dungeon.free()
	screen.size=Extents[0]
	trip.current=trip.map.gate_id
	trip.visits[trip.current]=Run.Visit.new()
	trip.enter_boss_arena()
	var arena:=Arena.new()
	arena.run=trip
	screen.add_child(arena)
	arena._show_touch(true)
	for extent:Vector2i in Extents:
		screen.size=extent
		arena._update_camera(0,true)
		var height:=extent.y/arena.camera.zoom.y
		var width:=extent.x/arena.camera.zoom.x
		_check(height>=252 and width>=380,"boss telegraph view %s %.1f x %.1f"%[extent,width,height])
		arena.boss.set_physics_process(false)
		arena.player.set_physics_process(false)
		for test: Vector3 in [Vector3(31,841,0),Vector3(840,34,1),Vector3(310,485,0),Vector3(567,395,1)]:
			arena.player.position=Vector2(test.x,240)
			arena.boss.position=Vector2(test.y,240)
			arena.boss.pillars=Lanes.build_pillar_layout(test.x,int(test.z))
			arena._update_camera(.016,true)
			arena.camera.force_update_scroll()
			var view:=arena.get_canvas_transform()
			var feet:=view*arena.player.position
			var hand:=view*(arena.boss.position-Vector2(0,66))
			var box:=Rect2(Vector2.ZERO,extent).grow(-8)
			var lanes:=0
			for p:Dictionary in arena.boss.pillars:
				if box.has_point(view*Vector2(p.x-28,240)) and box.has_point(view*Vector2(p.x+28,240)):
					lanes+=1
			# Opposite walls no longer zoom out past the tablet limit. Keep the
			# raised-hand and physical lane contract for every feasible composition.
			var safe := Rect2(Vector2.ZERO,extent)
			var far := absf(test.x-test.y)>extent.x/arena.camera.zoom.x
			var visible_boss := box.has_point(hand)
			var visible_lanes := lanes>=3
			if far:
				visible_boss = arena.boss_edge(safe)==signi(int(test.y-test.x))
				if extent.x/arena.camera.zoom.x<500:
					visible_lanes = lanes>=2 and lanes+arena.edge_pillars(safe).size()>=3
			_check(box.has_point(feet) and visible_boss and visible_lanes and arena.touch.combat_visibility(hand,35)<.20 and feet.y>extent.y*.75 and feet.y<extent.y*.86,
				"tablet/phone actors, raised weapon, floor and >=3 lanes %s %s hero=%s boss=%s lanes=%d"%[extent,test,feet,hand,lanes])
	arena.free()


func _button_matrix(pad:Touch,hud:Hud) -> void:
	var cases:=0
	var smallest:=INF
	for context:StringName in [&"hub",&"training",&"dungeon",&"boss"]:
		pad.set_context(context)
		pad.set_interact_prompt(true)
		for extent:Vector2i in Extents:
			screen.size=extent
			var safe:=UiType.safe_rect(screen)
			for preset:String in ["phone","tablet"]:
				SettingsManager.set_value(&"touch_preset",preset,false)
				for scale:float in [.8,1.0,1.3]:
					SettingsManager.set_value(&"touch_scale",scale,false)
					var tag:="%s %s %s x%.1f"%[context,extent,preset,scale]
					var k:=pad._layout_scale(safe)
					var c:=PackedVector2Array()
					for i: int in 11:c.append(pad._button_center(i,safe,k))
					var pose:=absf(c[0].x-c[1].x)<32*k and c[0].y-c[1].y>=108*k and absf(c[2].y-c[0].y)<34*k and c[2].x<c[0].x-98*k and c[3].x<c[1].x-78*k and c[3].y<c[2].y-75*k and c[3].y>=c[1].y
					_check(pose,tag+" ordered core arc")
					InputRouter.active_device=&"gamepad"
					var dock:=hud.ability_dock_rect()
					InputRouter.active_device=&"touch"
					var clear:=dock.has_area()
					var hit:=true
					var gap:=INF
					for i:int in 11:
						if not pad.button_visible(i):continue
						var radius:=pad._radius(i)*k
						var r:=Rect2(c[i],Vector2.ZERO).grow(radius+6)
						clear=clear and safe.encloses(r) and not dock.intersects(r)
						if context==&"dungeon":
							clear=clear and not r.intersects(Rect2(safe.end.x-252,18,228,178))
						for j:int in i:
							if pad.button_visible(j):
								gap=minf(gap,c[i].distance_to(c[j])-radius-pad._radius(j)*k)
						InputRouter.clear()
						_finger(7,c[i],true)
						var action:=pad._action(i)
						hit=hit and pad._fingers.get(7,&"")==action and InputRouter.consume(action)
						_finger(7,c[i],false)
					_check(gap>=18 and clear,tag+" safe boundaries, mixed dock and %.2f gap"%gap)
					_check(hit,tag+" centers deliver exactly one action")
					smallest=minf(smallest,gap)
					cases+=1
	print("M4F touch matrix ",cases," minimum gap ",smallest)
	SettingsManager.set_value(&"touch_preset","phone",false)
	SettingsManager.set_value(&"touch_scale",1.0,false)
	InputRouter.clear()
