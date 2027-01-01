extends "res://tests/m4e_compare.gd"
## Vulkan stills. Isolated, staged poses at known ranges for visual review.
## For a continuous touch-only run use record_m4e.tscn instead.
const Room = preload("res://src/world/dungeon_room.gd")
const Builder = preload("res://src/world/dungeon_builder.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Player = preload("res://src/entities/player/player_controller.gd")
const Ui = preload("res://src/ui/ui_type.gd")
const O = Player.Outfits
const Art = Player.Pixel
const PHONE := Vector2i(1600,720)
const TABLET := Vector2i(960,720)
const SLOT := 4
var seed_value := 7728
var shots := 0


func _review() -> void:
	output = OS.get_environment("EMBERSONG_SHOWCASE")
	if output.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(output)!=OK:
		get_tree().quit(2)
		return
	var folder := OS.get_temp_dir().path_join("m4e-board-%s"%Time.get_ticks_usec())
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		get_tree().quit(2)
		return
	SaveManager.configure_directory(folder)
	SettingsManager.configure_path(folder.path_join("settings.cfg"))
	SettingsManager.reset_defaults()
	SettingsManager.set_value(&"touch_mode","on")
	SettingsManager.set_value(&"touch_preset","phone")
	SettingsManager.set_value(&"joystick_mode","fixed")
	InputRouter.active_device = &"touch"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="): seed_value = arg.trim_prefix("--seed=").to_int()
	_view(PHONE)
	var args := OS.get_cmdline_user_args()
	if not "--no-hall" in args:
		await _wings()
		await _hud_stills()
	if not "--no-foes" in args:
		await _duels()
	if not "--no-skins" in args: await _clothes()
	get_tree().paused = false
	screen.free()
	HitstopManager.clear()
	SfxSynth.stop_bgm()
	await _frames(44)
	print("M4E GPU staged exhibits ",shots," issues=",failures," seed=",seed_value)
	get_tree().quit(0 if shots>0 and failures==0 else 1)


func _view(dim: Vector2i) -> void:
	if is_instance_valid(screen): screen.free()
	screen = SubViewport.new()
	screen.size = dim
	screen.world_2d = World2D.new()
	screen.use_hdr_2d = get_viewport().use_hdr_2d
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)


func _verify(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func _write(im: Image, label: String) -> void:
	_verify(im.save_png(output.path_join(label+".png"))==OK,label+" write")
	shots += 1


func _still(label: String, delay := 2) -> Image:
	await _frames(delay)
	await RenderingServer.frame_post_draw
	var im := screen.get_texture().get_image()
	if im.get_format() in [Image.FORMAT_RGBH,Image.FORMAT_RGBAH,Image.FORMAT_RGBAF,Image.FORMAT_RGBF]:
		im.linear_to_srgb()
	im.convert(Image.FORMAT_RGBA8 if screen.transparent_bg else Image.FORMAT_RGB8)
	_verify(im.get_size()==screen.size and im.get_used_rect().has_area(),label+" frame")
	_write(im,label)
	return im


func _room_run(id: String) -> Run:
	var trip := Run.new()
	trip.start(seed_value,SaveManager.default_meta())
	trip.current = id
	trip.visits[id] = Run.Visit.new()
	return trip


func _wings() -> void:
	for id: String in ["r0","r1","r3"]:
		var stage := Room.new()
		stage.run = _room_run(id)
		screen.add_child(stage)
		stage.player.set_physics_process(false)
		stage.set_process(false)
		if stage.room.kind==Gen.AMBUSH: stage._spawn_to(stage.room.spawns.size(),false)
		for e: Enemy in stage.foes: e.set_physics_process(false)
		stage.set_physics_process(false)
		var length := stage.room.width
		var panes := ceili(length/640.0)
		var full := Image.create_empty(roundi(length*2.5),720,false,Image.FORMAT_RGB8)
		stage.player.hide()
		stage._place_shadows()
		# Sample overlapping live views. Split midway through each overlap.
		# Thin separators mark the discontinuity of the far parallax layers.
		var edges := PackedInt32Array([0])
		for i: int in range(1,panes):
			edges.append(roundi(800.0+(full.get_width()-1600)*(i-.5)/(panes-1)))
		edges.append(full.get_width())
		for i: int in panes:
			var start := roundi(float(full.get_width()-1600)*i/(panes-1))
			stage.camera.position = Vector2(320+start/2.5,146 if stage.room.has_sunken() else 143)
			stage.camera.force_update_scroll()
			stage._sky.set_view(stage.camera.position,320)
			var frame := await _still("roam-%s-%02d"%[id,i+1])
			var area := Rect2i(edges[i]-start,0,edges[i+1]-edges[i],720)
			full.blit_rect(frame,area,Vector2i(edges[i],0))
			if i>0:
				full.fill_rect(Rect2i(edges[i]-2,0,4,720),Color("#291925"))
				full.fill_rect(Rect2i(edges[i],0,1,720),Color("#d89653"))
		_write(full,"panorama-"+id)
		print("panorama ",id," world=",length,"px ",panes," cameras at 2.5x, cuts=",edges)
		stage.free()


func _hud_stills() -> void:
	for dim: Vector2i in [PHONE,TABLET]:
		_view(dim)
		var key := "phone" if dim==PHONE else "tablet"
		var b := Builder.new()
		b.run = _room_run("r1")
		b.save_slot = SLOT
		screen.add_child(b)
		var stage := b.level
		for e: Enemy in stage.foes: e.set_physics_process(false)
		var h := stage.player
		_set_hero(stage,Vector2(stage.room.acts[1]+38,240))
		b.hud._notice_left = 0
		var ctrl := stage.touch
		var safe := Ui.safe_rect(screen)
		var center := ctrl._home(safe,ctrl._layout_scale(safe))
		ctrl._press(3,center)
		ctrl._drag(3,center+Vector2(78,2))
		for used: int in 3:
			h.air_jumps_used = used
			h.velocity = Vector2(188,-80)
			h.position = Vector2(stage.room.acts[1]+8+used*24,240-65*used)
			h._update_visuals()
			h.snap_companion()
			stage._update_camera(.1,true)
			stage.camera.force_update_scroll()
			await _still("wing-%s-j%d"%[key,2-used],10)
			_verify(ctrl.overlay_visible() and ctrl._joystick_id==3 and h.air_jumps_used==used,"pips "+str(2-used))
		ctrl._release(3)
		b.menu.atlas(b.run,h.position.x)
		await _still("map-"+key,15)
		b.free()
		InputRouter.clear()
		get_tree().paused = false


func _duels() -> void:
	_view(Vector2i(1440,810))
	for kind: int in [8,9,10,11]:
		var stage := Room.new()
		stage.run = _room_run("r0")
		screen.add_child(stage)
		stage.set_process(false)
		stage.camera.zoom = Vector2(5,5)
		var midpoint := float(stage.room.acts[3]+172)
		stage.camera.position = Vector2(midpoint,190)
		stage.camera.force_update_scroll()
		stage._sky.set_view(stage.camera.position,144)
		var e: Enemy
		var oil: Enemy
		for actor: Enemy in stage.foes:
			actor.set_physics_process(false)
			actor.hide()
			actor.collision_layer = 0
			if actor.kind==kind: e = actor
			if actor.kind==8: oil = actor
		if e==null or oil==null:
			_verify(false,"Missing staged species")
			stage.free()
			continue
		var h := stage.player
		h.position = Vector2(midpoint-66,239)
		h.facing = 1
		h.snap_companion()
		e.position = Vector2(midpoint+65,239)
		e.spawn_position = e.position
		e.facing = -1
		e.collision_layer = Enemy.Layers.ENEMY
		e._attack_cooldown = 0
		e.set_encounter(true)
		e.show()
		e.set_physics_process(true)
		await _frames(10)
		await _still("tell-"+str(kind))
		_verify(e._windup_left>0,"actual telegraph "+str(kind))
		var length := 0
		while e._windup_left>0 and length<50:
			length += 1
			await _frames(1)
		await _still("action-"+str(kind),11 if kind!=9 else 15)
		if kind==8:
			h.begin_parry()
			await _still("torch-parry",10)
			_verify(e.stun_left>0 and h.state.hp==h.state.max_hp,"brute repelled")
		elif kind==9:
			var stone: Enemy.Projectile
			for child: Node in stage.get_children():
				if child is Enemy.Projectile and child.rock: stone = child
			if stone:
				for i: int in 26:
					if not is_instance_valid(stone) or stone.position.distance_to(h.combat_center())<41: break
					await _frames(1)
				h.begin_parry()
				for i: int in 210:
					if not is_instance_valid(stone) or (stone.reflected and stone.position.x>=midpoint): break
					await _frames(1)
				await _still("rock-return")
				_verify(is_instance_valid(stone) and stone.position.x >= midpoint,"rock clear of umbrella")
				if is_instance_valid(stone): print("rock crossing ",stone.position," midpoint ",midpoint)
			_verify(is_instance_valid(stone) and stone.reflected,"rock return")
			for i: int in 25:
				if not is_instance_valid(stone): break
				await _frames(1)
			await _still("rock-impact",4)
			_verify(e.stun_left>0 or not e.is_alive(),"reflected impact")
		elif kind==10:
			e.set_physics_process(false)
			e.position = Vector2(midpoint,239)
			e.velocity = Vector2.ZERO
			e._lunge_left = 0
			oil.position = Vector2(midpoint+51,240)
			oil.show()
			oil.apply_oil(h)
			oil._update_visuals()
			h.position.x = midpoint-87
			var before := oil.health
			e.receive_player_hit(88,Vector2.ZERO,false,h)
			e.set_physics_process(true)
			await _still("fuse",23)
			_verify(e.family.ticking(),"red danger ring")
			for i: int in 60:
				if not e.family.ticking(): break
				await _frames(1)
			await _still("oil-ignition",5)
			_verify(not oil.status.oiled() and oil.status.burning() and oil.health<before,"burn oil")
			print("live explosion, oiled target HP ",before," -> ",oil.health," panic=",oil.family.panic)
		else:
			e.position = Vector2(midpoint+6,239)
			e.velocity = Vector2.ZERO
			e._lunge_left = 0
			h.position = Vector2(midpoint-37,239)
			h.begin_skill()
			await _frames(5)
			var before := e.health
			e.receive_player_hit(16,Vector2(74,-72),true,h,&"burn",20,&"spell")
			await _still("ice-shatter",13)
			_verify(not e.family.ice_shell and e.stun_left>0 and before-e.health>16,"crystal shell release")
			print("live ice shatter HP ",before," -> ",e.health," stun=",e.stun_left)
		stage.free()
		HitstopManager.clear()
		InputRouter.clear()
		await _frames(2)


# A transparent sheet uses the live actor and the phone's 2.5x canvas,
# without parallax planes, companion sprites or additive stage lights.
func _clothes() -> void:
	_view(Vector2i(2400,220))
	screen.transparent_bg = true
	screen.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(2.5,2.5))
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = Player.Layers.WORLD
	var hit := CollisionShape2D.new()
	var panel := RectangleShape2D.new()
	panel.size = Vector2(960,10)
	hit.shape = panel
	floor_body.position = Vector2(480,77)
	floor_body.add_child(hit)
	screen.add_child(floor_body)
	var team: Array[Player] = []
	for i: int in O.ALL_IDS.size():
		var h := Player.new()
		h.position = Vector2(48+i*120,71)
		screen.add_child(h)
		h.set_outfit(O.ALL_IDS[i])
		h._ghost.hide()
		h._ghost._light.enabled = false
		h._flare.enabled = false
		team.append(h)
	await _frames(6)
	var costumes := {}
	for h: Player in team:
		h.set_physics_process(false)
		h.velocity = Vector2(188,0)
		h._clock = .52
		h._update_visuals()
		h._clock += .19
		h._update_visuals()
		h._glint.hide()
		_verify(h._visual_action==&"run","run pose "+str(h.state.outfit_id))
	await _skin_strip(team,"run",costumes)
	for h: Player in team:
		h.velocity = Vector2.ZERO
		h.begin_primary_attack()
		h._attack_frame = h._attack.startup+h._attack.active*.5
		h._update_visuals()
		h._glint.hide()
		_verify(h._visual_action==&"attack_1","swing pose "+str(h.state.outfit_id))
	await _skin_strip(team,"cut",costumes)
	for h: Player in team:
		h._emit_attack_fx()
	await _still("skins-slash",4)
	for h: Player in team:
		h._clear_attack()
	await _frames(30)
	for h: Player in team:
		h._try_jump(Vector2.ZERO,true,0)
		h.move_and_slide()
		h._try_jump(Vector2.ZERO,false,0)
	await _frames(18)
	for h: Player in team:
		h._try_jump(Vector2.ZERO,false,0)
		h._update_visuals()
		h._glint.hide()
		_verify(h._visual_action==&"jump" and h.air_jumps_used==2,"leap pose "+str(h.state.outfit_id))
	await _still("skins-leap",2)
	print("M4E phone scale silhouettes ",costumes.size()," contours in 2 poses")


func _skin_strip(team: Array[Player], title: String, masks: Dictionary) -> void:
	await _still("skins-"+title)
	for h: Player in team:
		h.modulate = Color.BLACK
	var row := await _still("silhouette-"+title)
	var distinct := {}
	for i: int in team.size():
		var part := row.get_region(Rect2i(i*300,0,300,220))
		var rect := part.get_used_rect()
		var shape := BitMap.new()
		shape.create_from_image_alpha(part,.52)
		var key := hash(shape.opaque_to_polygons(rect,.55))
		distinct[key] = true
		masks[key] = true
		_verify(rect.size.x>40 and rect.size.y>56 and rect.position.x>0 and rect.end.x<300 and rect.position.y>0 and rect.end.y<220,"uncropped "+title+str(i)+str(rect))
		team[i].modulate = Color.WHITE
	_verify(distinct.size()==8,"eight different silhouettes in "+title)
