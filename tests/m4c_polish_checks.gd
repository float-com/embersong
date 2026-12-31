extends "res://tests/m3b3_checks.gd"
## Reuse M3B.3's real viewport, save-directory and modal input helpers.
## Outfit, boss and audio integration checks are separate M4C suites.

const Title = preload("res://src/ui/title_screen.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")


func exercise() -> bool:
	var prev_dev := InputRouter.active_device
	screen = SubViewport.new()
	screen.world_2d = World2D.new()
	screen.size = Vector2i(1280,720)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	await _title()
	_portraits()
	for layer: String in ["run", "meta", "success"]:
		await _shop_trial(layer)
	await _threshold()
	await _gate_buttons(false)
	await _gate_buttons(true)
	InputRouter.active_device = prev_dev
	return true


func _title() -> void:
	var meta := SaveManager.default_meta()
	meta.unlocked_outfits.append(String(Outfits.NETHER_ID))
	meta.hub_outfit = String(Outfits.NETHER_ID)
	_check(SaveManager.save_meta(3, meta) == OK, "separate cover theme saved")
	var title := Title.new()
	screen.add_child(title)
	_check(title._key.texture != null and title._key.texture.get_width() >= 1024
		and title.painting(Title.LOGO_PATH).get_width() >= 1024 and title._key.scale == Vector2.ONE
		and title.find_children("*","Sprite2D",true,false).is_empty(), "painted HD title without a scaled gameplay sprite")
	for extent: Vector2i in [Vector2i(1280,720),Vector2i(1600,720),Vector2i(1280,960)]:
		screen.size = extent
		title.reload_slot(1)
		# The title lays out its painted plane on idle frames, independently of physics.
		await get_tree().process_frame
		await get_tree().process_frame
		var safe := UiType.safe_rect(screen)
		var regions: Array[Rect2] = [title.logo_rect(),title._key.get_rect()]
		for i: int in 7:
			regions.append(title.item_rect(i))
		var valid := true
		for i: int in regions.size():
			valid = valid and regions[i].has_area() and safe.encloses(regions[i])
			for j: int in i:
				valid = valid and not regions[i].intersects(regions[j])
		_check(valid, "title art, logo and seven hit regions inside safe area without overlap %s" % extent)
		var accent := title.accent
		_tap_vp(screen, title.item_rect(3).position + Vector2(332,29), true)
		_check(title.slot == 3 and title.outfit_id == Outfits.NETHER_ID and title.accent != accent
			and title._light.get_shader_parameter(&"accent") == title.accent, "slot 3 touch relights key art %s" % extent)
	screen.size = Vector2i(1280,720)
	title.free()


func _portraits() -> void:
	# Relative light/dark changes across the face distinguish new artwork from
	# a palette multiplier. Check every pair of cached in-game textures.
	var masks: Array[PackedByteArray] = []
	for outfit: Outfits.Outfit in Outfits.all_outfits():
		var art := Pixel.portrait(outfit.portrait_id).diffuse_texture.get_image()
		_check(art.get_width() >= 256 and FileAccess.file_exists("res://assets/sprites/%s.png" % outfit.portrait_id), "dedicated portrait " + String(outfit.id))
		var bits := PackedByteArray()
		for y: int in range(48,209,8):
			for x: int in range(48,201,8):
				bits.append(int(art.get_pixel(x,y).r > art.get_pixel(x+8,y).r))
		for previous: PackedByteArray in masks:
			var changed := 0
			for i: int in bits.size():
				changed += int(bits[i] != previous[i])
			_check(changed > bits.size()*0.14, "different portrait contours %s / %s" % [outfit.id,masks.find(previous)])
		masks.append(bits)


func _end(node: Node) -> void:
	get_tree().paused=false
	HitstopManager.clear()
	InputRouter.clear()
	node.free()
	await get_tree().process_frame


func _shop_trial(layer: String) -> void:
	_clear_slots()
	var clean:=SaveManager.default_meta()
	_check(SaveManager.save_meta(2,clean)==OK,"shop meta")
	var r:=Run.new()
	r.start(7726,clean,Gen.CURRENT,0,Run.VERSION)
	r.current=_find(r,Gen.SHOP)
	r.visits[r.current]=Run.Visit.new()
	r.state.coins=100
	var g:=Builder.new()
	g.save_slot=2
	g.run=r
	screen.add_child(g)
	await _ticks(4)
	for pt: Stage.Point in g.level.points:
		if pt.type==&"shop":
			g.level.player.position=pt.at
	var hero:=g.level.player
	_check(hero.begin_parry(),"parry first")
	_check(g.checkpoint()==OK,"checkpoint with open umbrella")
	_check(g.interact() and g._mode==&"shop","shop interaction")
	await get_tree().process_frame
	var idx:=g._stock.find(&"dragons_bane")
	_check(idx>=0,"stock")
	_tap_vp(screen,g.menu._item_rect(idx).get_center(),true)
	await get_tree().process_frame
	var path:=temp.path_join("slot_2_"+layer+".json.bak")
	if layer != "success":
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		DirAccess.make_dir_absolute(path)
		_write_json(path.path_join("block.json"),{})
	var before:=hero._parry_left
	var armed:=hero._parry_whiff_armed
	_tap_vp(screen,g.menu._item_rect(1).get_center(),true)
	await get_tree().process_frame
	var disk:=SaveManager.peek_run(2)
	var meta:=SaveManager.peek_meta(2)
	var checkpoint: Dictionary = disk.combat.hero
	if layer == "success":
		_check(g.last_save == OK and not r.state.weapon_slots.has(Weapons.OFF_ID) and hero._parry_left == 0.0
			and not hero._parry_whiff_armed and checkpoint.parry_left == 0.0 and not checkpoint.parry_whiff, "committed swap disarms umbrella")
	else:
		_check(g.last_save != OK and g._mode == &"offer_error" and r.state.coins == 100
			and disk.coins == 100 and not meta.unlocked_weapons.has("dragons_bane"), layer + " failed purchase")
		_check(before > 0 and armed and hero._parry_left == before and hero._parry_whiff_armed == armed
			and r.combat.hero.parry_left == before and r.combat.hero.parry_whiff == armed
			and checkpoint.parry_left == before and checkpoint.parry_whiff == armed, layer + " exact RAM and disk guard restoration")
		_remove_dir_recursive(path)
	await _end(g)


func _threshold() -> void:
	for hp: float in [15.0,15.0078125,15.02]:
		_clear_slots()
		var r:=_make_boss_run()
		if hp==15.0078125:
			r.state.receive_damage(14)
			r.state.receive_damage(28)
			r.state.use_flask()
			for i: int in 4:
				r.state.activate_skill()
				r.state.tick(45.0)
			r.state.receive_damage(16)
			_check(r.state.hp==hp,"fraction via gameplay state")
		else:
			r.state.hp=hp
		var a:=_spawn_boss_arena(1,r)
		await _ticks(4)
		a.boss.health=1.0
		a.boss.phase=2
		a.boss.phase2_triggered=true
		a.boss.invuln_left=0.0
		a.boss.blossom.apply(1)
		var initial:=r.state.hp
		InputRouter.buffer_action(&"gadget_2")
		await _ticks(6)
		var meta:=SaveManager.peek_meta(1)
		var edge := Achievements.is_unlocked(meta,Achievements.EDGE_OF_DEATH)
		_check(initial == hp and r.state.max_hp == 100 and r.boss_defeated and edge == (hp == 15.0)
			and meta.unlocked_outfits.has(String(Outfits.REINDEER_ID)) == edge, "seal finish HP " + str(hp))
		await _end(a)
		_clear_slots()
		var game := Builder.new()
		game.save_slot = 1
		game.run = Run.new()
		game.run.start(7726, SaveManager.default_meta(), Gen.CURRENT, 0, Run.VERSION)
		screen.add_child(game)
		await _ticks(3)
		game._on_enemy_killed_detail({"is_elite":true,"in_dungeon":true,"pre_hp_fraction":hp/100.0})
		_check(Achievements.is_unlocked(SaveManager.peek_meta(1),Achievements.EDGE_OF_DEATH) == (hp == 15.0), "elite HP " + str(hp))
		await _end(game)


func _gate_buttons(escape: bool) -> void:
	_clear_slots()
	var r:=Run.new()
	r.start(7726,SaveManager.default_meta(),Gen.CURRENT,0,Run.VERSION)
	r.current=r.map.gate_id
	r.visits[r.current]=Run.Visit.new()
	_check(SaveManager.save_run(1,r.serialize())==OK,"gate seed 2")
	var g:=Builder.new()
	g.save_slot=1
	g.run=r
	screen.add_child(g)
	await _ticks(3)
	for pt: Stage.Point in g.level.points:
		if pt.type==&"finish":
			g.level.player.position=pt.at
	_check(g.interact() and g._mode==&"finish","gate dialog")
	var clean := SaveManager.default_meta()
	var b := Run.new()
	b.start(3258, clean, Gen.CURRENT, 0, Run.VERSION)
	for i: int in 2:
		_check(SaveManager.save_meta(1,clean)==OK and SaveManager.save_run(1,b.serialize())==OK, "replacement B written")
	var h := _slot_hashes(1)
	await get_tree().process_frame
	_tap_vp(screen, g.menu._item_rect(0).get_center())
	await _ticks(2)
	_check(g._mode == &"gate_conflict" and g.menu.visible and g.menu.options.size()==1, "conflict replaces finish mode")
	if escape:
		_key_vp(screen,KEY_ESCAPE)
	else:
		_tap_vp(screen, g.menu._item_rect(0).get_center(),true)
	await _ticks(2)
	_check(not g.menu.visible and g._mode == &"" and not get_tree().paused and r.current == r.map.gate_id
		and not g._transitioning and not h.values().has("<missing>") and _slot_hashes(1)==h, "one action resumes gate and preserves all four files; escape=%s" % escape)
	await _end(g)
