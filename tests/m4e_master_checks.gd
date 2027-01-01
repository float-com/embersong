extends "res://tests/m4d_mobile_ux_checks.gd"
## Tests use the regular player, rooms and touch dispatch. No player saves.

func exercise() -> bool:
	var old_device := InputRouter.active_device
	var old_stick := SettingsManager.joystick_mode
	var old_touch := SettingsManager.touch_mode
	var old_hz := Engine.physics_ticks_per_second
	screen = SubViewport.new()
	screen.size = Vector2i(1600,720)
	screen.world_2d = World2D.new()
	add_child(screen)
	SettingsManager.set_value(&"touch_mode","on",false)
	SettingsManager.set_value(&"joystick_mode","fixed",false)
	_migrate()
	_maps()
	await _wing_runtime()
	_score_and_map()
	_readability()
	_plum_defence()
	_silhouettes()
	await _creatures()
	_ecology_save()
	_monster_art()
	for hz: int in [60, 100]:
		Engine.physics_ticks_per_second = hz
		for angle: int in [0, 30, 40]:
			await _quick_taps(hz,angle,3)
		await _quick_taps(hz,0,2)
		await _quick_taps(hz,0,4)
	Engine.physics_ticks_per_second = old_hz
	await _interruptions()
	_input_and_climbing()
	await _direction()
	_air_combo()
	_clear_field()
	for mode: String in ["fixed","floating"]:
		SettingsManager.set_value(&"joystick_mode",mode,false)
		await _door(mode)
		await _lantern_lane(mode)
	SettingsManager.set_value(&"joystick_mode",old_stick,false)
	SettingsManager.set_value(&"touch_mode",old_touch,false)
	InputRouter.active_device = old_device
	SfxSynth.stop_bgm()
	await _ticks(45)
	return true


func _maps() -> void:
	# Golden JSON from 39b8851, including the two historical forms of layout 2.
	var gen := Gen.new()
	for version: Array in [
			[1,false,"bdaa4b6a7d534c55f1fcc6842280c4dc18428126f3c24d5383d7a4f36cf63a76"],
			[2,false,"5a9829cb91f144aacd052ab71a84145b0a8c8f57891de68343a4696098e8035c"],
			[2,true,"d1357f2d5539af62a3976e25c326171a47b045f3a5a114b651ac29b37944aeae"],
			[3,false,"f316665a58a09f01007e6b7e153536819fb7639e150120d8d31e7187364c7141"]]:
		var parts := PackedStringArray()
		for n: int in [-49731,-233,0,17,7726,999031]:
			gen.generate(n,version[0],version[1])
			parts.append(JSON.stringify(gen.serialize(),"",true,true))
		_check("\n".join(parts).sha256_text()==version[2],"baseline seeds unchanged %d/%s"%[version[0],version[1]])
	gen.generate(7726)
	_check(gen.layout == 4 and gen.rooms.size() in [7,8,9],"new games use continuous wings")
	if gen.layout != 4:
		return
	var packs := {}
	for seed_value: int in [-43,-8,0,1,7726,81022]:
		gen.generate(seed_value)
		var replay := Gen.new()
		replay.generate(seed_value)
		var story: Array[StringName] = []
		var kinds: Array[StringName] = []
		var creatures: Array[int] = []
		var relics: Array[StringName] = []
		var wings := 0
		var population := 0
		var crypts := 0
		var zones_ok := true
		for r: Gen.Room in gen.rooms.values():
			crypts += r.crypts.size()
			for s: Gen.Site in r.sites:
				kinds.append(s.kind)
				if s.kind == &"poem":
					story.append(s.item)
			for spot: Vector3i in r.spawns:
				population += 1
				if spot.z not in creatures: creatures.append(spot.z)
			for relic: StringName in r.offerings:
				if relic not in relics: relics.append(relic)
			if r.width >= 1920:
				wings += 1
				var acts: Array = r.serialize().get("acts",[])
				zones_ok = zones_ok and r.width <= 2880 and acts.size() in [3,4]
				for i: int in acts.size():
					var end_x: int = acts[i+1] if i+1 < acts.size() else r.width
					var count := 0
					for spot: Vector3i in r.spawns:
						if spot.x >= acts[i] and spot.x < end_x: count += 1
					zones_ok = zones_ok and count > 0 and end_x - acts[i] >= 480
		_check(gen.valid(),"double jump and real surfaces, seed %d %s"%[seed_value,gen.last_error])
		_check(zones_ok and wings in [3,4] and population >= 50 and creatures.size() == 11,"multiple packs in each wing, 11 enemy types")
		_check(crypts >= 2 and kinds.count(&"shop")==1 and kinds.count(&"reforge")==1 and kinds.count(&"altar")==2 and relics.size()==9,"full economy and subterranean rewards")
		_check(story.size()==3 and Gen.LORE.all(func(p:StringName)->bool:return p in story) and &"vault_chain" in kinds and &"vault_speed" in kinds and &"finish" in kinds,"lore, challenge gates and boss approach")
		_check(gen.serialize()==replay.serialize(),"wing replay is deterministic")
		packs[hash(gen.rooms.r1.spawns.map(func(spot:Vector3i)->int: return spot.z))] = true
	_check(packs.size()>1,"different seeds change encounters as well as rewards")
	var data := Run.new()
	data.start(7726,SaveManager.default_meta())
	var encoded := data.serialize()
	_check(Run.new().restore(JSON.parse_string(JSON.stringify(encoded))),"v4 visit restores")
	encoded.room_map.r0.acts[1] += 1
	_check(not Run.new().restore(encoded),"mismatched v4 beat boundary rejected")


func _wing_runtime() -> void:
	var data := Run.new()
	data.start(7726,SaveManager.default_meta())
	var area := Stage.new()
	area.run = data
	screen.add_child(area)
	var p := area.player
	var distant: Enemy
	for foe: Enemy in area.foes:
		if foe.kind == Gen.ARCHER: distant = foe
	_check(is_instance_valid(distant),"archer on a second-act perch")
	if is_instance_valid(distant):
		distant._windup_left = .08
		await _ticks(14)
		_check(distant.get("encounter_active")==false and distant._windup_left==0 and distant._lunge_left==0,"distant archer cancels fire, no cross-wing shots")
		p.position.x = distant.position.x-240
		await _ticks(2)
		_check(distant.get("encounter_active")==true,"wake inside encounter radius")
		p.position.x = distant.position.x+840
		await _ticks(2)
		_check(distant.get("encounter_active")==false,"sleep again when leaving the act")
	p.position = Vector2(1264,200)
	p.velocity = Vector2(220,0)
	p.facing = 1
	area._follow_room(.016,true)
	var offset := area.camera.position.x - p.position.x
	_check(offset>=36 and offset<=54,"forward camera remains within one telegraph")
	p.facing = -1
	p.velocity.x = -240
	area._follow_room(.016,false)
	_check(area.camera.position.x>p.position.x and area.camera.position.x<p.position.x+offset,"camera eases through reversal")
	for k: int in 80: area._follow_room(.016,false)
	_check(area.camera.position.x<p.position.x-35,"look ahead left")
	var pitch := Vector2(122,95)
	var long_plate := Atlas.room_size(area.room,pitch,true)
	var court := data.map.rooms[_find(data,Gen.AMBUSH)]
	var ratio := long_plate.x/Atlas.room_size(court,pitch,true).x
	_check(absf(ratio-float(area.room.width)/court.width)<.03,"map distinguishes a three screen hall from a four screen hall")
	var slab := area.slabs[0]
	p.position = Vector2(area.room.slabs[0].get_center().x,238)
	p.velocity.y = -200
	p.air_jumps_used = 2
	area.capture()
	_check(data.visit().broken_slabs.is_empty() and is_instance_valid(slab),"triple jump cannot open sealed crypt")
	area.free()
	_check(data.travel("r1") and not data.travel(data.map.secret_id),"concealed door requires wall break")
	data.visit().shop_reroll_count = 1
	_check(Run.new().restore(JSON.parse_string(JSON.stringify(data.serialize()))),"reroll saved at embedded market")
	_check(data.travel("r2") and data.travel("r3"),"main branch reaches the siege")
	area = Stage.new()
	area.run = data
	screen.add_child(area)
	for dest: String in area.room.gates:
		area.player.position = area.room.gates[dest]
		area.player.air_jumps_used = 2
		area.capture()
		_check(area.locked() and not data.travel(dest) and not data.enter_boss_arena(),"all siege doors sealed before waves even at high exit "+dest)
	area.free()
	data.current = data.map.gate_id
	data.visits[data.current] = Run.Visit.new()
	data.air_jumps_used = 2
	_check(not data.grant_vault(&"vault_speed") and not data.grant_vault(&"vault_chain",data.room().offerings[0]),"sealed challenge vaults survive third jump")
	InputRouter.clear()


const Shot4 = preload("res://src/entities/projectiles/wisp_projectile.gd")


func _opponent(kind: int, x: float) -> Enemy:
	var foe := Enemy.new()
	foe.in_dungeon = true
	foe.kind = kind
	foe.position = Vector2(x,239)
	field.add_child(foe)
	foe._attack_cooldown = 0
	return foe


func _ready_ring() -> void:
	HitstopManager.clear()
	_fixture(Vector2(214,239))
	_block(Rect2(0,240,720,24))
	_block(Rect2(468,0,24,240))
	hero.set_physics_process(false)


func _creatures() -> void:
	var ids := {}
	for kind: int in range(Gen.TORCH_BRUTE,Gen.CRYO_SLIME+1):
		_ready_ring()
		var foe := _opponent(kind,354)
		ids[foe.enemy_id()] = true
		await _ticks(3)
		var expected := .42 if kind==8 else (.58 if kind==9 else .48)
		_check(foe._windup_left>expected-.055 and foe._windup_left<=expected,"distinct timed telegraph %d"%kind)
		_check(foe._sprite.texture is CanvasTexture and (foe._sprite.texture as CanvasTexture).normal_texture!=null,"lit warning art %d"%kind)
	_check(ids.size()==4,"four distinct bestiary keys")
	_ready_ring()
	var torch := _opponent(8,352)
	await _ticks(29)
	_check(torch._lunge_left>0 and torch.velocity.x < -260,"torch rush follows lifted club")
	var hp := torch.health
	var safe := hero.state.hp
	hero.begin_parry()
	hero.receive_enemy_attack(18,torch,torch.combat_center())
	HitstopManager.clear()
	_check(hero.state.hp==safe and torch.stun_left>1 and torch.velocity.x>210,"paper parasol stops rush and launches attacker")
	var base := hp-torch.health
	await _ticks(24)
	_check(base>0 and is_equal_approx(hp-torch.health,base*1.25) and torch.stun_left>.70,"parried charge slams against wall for 25% extra")
	_ready_ring()
	torch = _opponent(8,256)
	torch.facing = 1
	var rear := hero._weapon_impact(torch,12,Vector2.ZERO,false,0,&"light",0,&"")
	torch.facing = -1
	var front := hero._weapon_impact(torch,12,Vector2.ZERO,false,0,&"light",0,&"")
	_check(rear > front*1.3,"dash-through backstab always crits the torch")
	torch.apply_burn(hero)
	await _ticks(6)
	_check(torch.snapshot().get("panic",0.0) > 0 and torch._windup_left<=0 and absf(torch.velocity.x)>60,"burned brute panics")
	_ready_ring()
	torch = _opponent(8,285)
	var other := _opponent(8,310)
	torch.apply_oil(hero)
	torch.apply_burn(hero)
	_check(torch.family.panic>0 and other.family.panic>0,"direct and splashed oil ignition start panic on both brutes")
	await _boulder()
	await _slimes()
	_clear_field()
	HitstopManager.clear()


func _boulder() -> void:
	_ready_ring()
	var slinger := _opponent(9,418)
	await _ticks(42)
	var rock: Shot4
	for child: Node in field.get_children():
		if child is Shot4: rock = child
	_check(rock!=null,"slinger releases a real projectile")
	if is_instance_valid(rock):
		var saved := rock.snapshot([slinger])
		_check(saved.kind=="rock" and saved.vector[1]<0,"rock leaves on rising arc")
		var first := rock.position
		await _ticks(9)
		_check(rock.position.y<first.y and rock.snapshot([slinger]).vector[1]>saved.vector[1],"rock follows gravity")
		var base := rock.damage
		var wait := 0
		while is_instance_valid(rock) and not rock._spent and wait<65 and rock.position.distance_to(hero.combat_center())>39:
			wait += 1
			await _ticks(1)
		hero.begin_parry()
		await _ticks(9)
		_check(is_instance_valid(rock) and rock.reflected and is_equal_approx(rock.damage,base*2.5),"perfect guard returns the rock at 2.5x")
		HitstopManager.clear()
		await _ticks(54)
		_check(not slinger.is_alive() or (slinger.health<slinger.maximum_hp and slinger.stun_left>.1),"return arc connects with the slinger")
	_ready_ring()
	_opponent(9,241)
	var hp := hero.state.hp
	await _ticks(37)
	_check(hero.state.hp<hp,"slinger uses club at point blank")


func _slimes() -> void:
	_ready_ring()
	var frost := _opponent(11,353)
	var before := hero.state.hp
	await _ticks(74)
	_check(hero.state.hp<before and hero.snapshot([]).get("chill",0)>0,"ice pounce chills on an actual hit")
	_ready_ring()
	frost = _opponent(11,274)
	var reduced := frost.receive_player_hit(20,Vector2.ZERO,false,hero)
	_check(is_equal_approx(reduced,14),"shell resists 30 percent of a light blow")
	for reason: StringName in [&"burn",&"dive",&"heavy",&"blossom",&"skill"]:
		frost.reset_training_state()
		if reason == &"skill": hero.state.skill_left = 1
		var amount := frost.receive_player_hit(10,Vector2.ZERO,false,hero,reason if reason in [&"burn",&"blossom"] else &"normal",0,reason if reason in [&"dive",&"heavy"] else &"light")
		hero.state.skill_left = 0
		var plain := frost.receive_player_hit(10,Vector2.ZERO,false,hero)
		if reason==&"burn":
			_check(field.get_children().any(func(node): return node is Enemy.Spirit and node.kind==&"ice_chip"),"shatter sprays faceted ice")
		_check(amount>18 and frost.stun_left>.5 and is_equal_approx(plain,10) and frost.snapshot().get("ice_shell",true)==false,"single-use shatter "+String(reason))
	_ready_ring()
	var fire := _opponent(10,294)
	var victim := _opponent(6,328)
	victim.set_physics_process(false)
	victim.apply_oil(hero)
	var hp := victim.health
	fire.receive_player_hit(999,Vector2(75,-45),true,hero)
	HitstopManager.clear()
	_check(not field.get_children().any(func(node): return node is Enemy.Spirit and node.kind==&"shatter"),"no blue death flash during the pyro fuse")
	_check(not fire.is_alive() and fire.visible and is_equal_approx(fire.snapshot().get("fuse",0.0),.55),"pyro death starts a visible 550ms fuse")
	await _ticks(24)
	_check(victim.health==hp and fire.position.x>295 and fire.visible,"lethal strike can launch ticking bomb")
	await _ticks(12)
	_check(not fire.visible and victim.health<hp-30 and victim.status.burning() and not victim.status.oiled(),"pyro death detonates adjacent oil")
	_check(field.get_children().any(func(node): return node is Enemy.Spirit and node.kind==&"cinders"),"golden cinders for the explosion")
	var after := victim.health
	await _ticks(20)
	_check(is_equal_approx(victim.health,after),"bomb cannot detonate twice")


func _ecology_save() -> void:
	const BossBody = preload("res://src/entities/enemies/boss_wuwang.gd")
	var sample := Run.new()
	sample.start(-716,SaveManager.default_meta())
	sample.count_kill(BossBody.BOSS_KIND)
	_check(sample.kills==1 and sample.defeated.count(0)==11,"boss does not count as a torch brute")
	var trip := Run.new()
	trip.start(7726,SaveManager.default_meta())
	var stage := Stage.new()
	stage.run = trip
	screen.add_child(stage)
	var caster: Enemy
	var bomb: Enemy
	var ice: Enemy
	var brute: Enemy
	for foe: Enemy in stage.foes:
		match foe.kind:
			9: caster = foe
			10: bomb = foe
			11: ice = foe
			8: brute = foe
	ice.receive_player_hit(6,Vector2.ZERO,false,stage.player,&"normal",0,&"dive")
	brute.apply_burn(stage.player)
	bomb.receive_player_hit(300,Vector2(125,-84),true,stage.player)
	var rock := Shot4.new()
	stage.add_child(rock)
	rock.global_position = caster.combat_center()
	rock.throw_rock(caster.combat_center()+Vector2(475,-165),caster,stage.player,22)
	stage.capture()
	_check(Run.valid_data(trip.serialize()),"dash away during windup does not poison a rock checkpoint")
	rock.throw_rock(caster.combat_center()+Vector2(-185,62),caster,stage.player,22)
	rock.parry_reflect(stage.player,2.5)
	stage.player.apply_chill()
	stage.capture()
	var serialized := trip.serialize()
	var b := stage.foes.find(bomb)
	var c := stage.foes.find(ice)
	var d := stage.foes.find(brute)
	var saved := Run.new()
	_check(saved.restore(JSON.parse_string(JSON.stringify(serialized))),"debuff, rock, broken crown and fuse cold save")
	for pair: Array in [[b,"fuse",.56],[c,"ice_shell",1],[d,"panic",-1],[c,"fuse",.25],[d,"ice_shell",true]]:
		var invalid := serialized.duplicate(true)
		invalid.progress.r0.foes[pair[0]][pair[1]] = pair[2]
		_check(not Run.valid_data(invalid),"reject mix-up or out-of-range state "+str(pair))
	var bad := serialized.duplicate(true)
	bad.combat.shots[0].owner = c
	_check(not Run.valid_data(bad),"a slime cannot own a reflected boulder")
	bad = serialized.duplicate(true)
	bad.combat.hero.chill = 2.4
	_check(not Run.valid_data(bad),"reject extended freeze")
	stage.free()
	if saved.visits.is_empty(): return
	stage = Stage.new()
	stage.run = saved
	screen.add_child(stage)
	stage.capture()
	var after := saved.serialize()
	_check(after.combat.shots[0].kind=="rock" and after.combat.shots[0].damage==55 and after.combat.shots[0].reflected,"no double multiplier after resume")
	_check(after.progress.r0.foes[b].fuse==.55 and not after.progress.r0.foes[c].ice_shell and after.progress.r0.foes[d].panic>0,"bomb, panic and shell timers restored")
	stage.free()
	HitstopManager.clear()


func _monster_art() -> void:
	var path := "res://src/art/tribe_slime_art.gd"
	if not _check(ResourceLoader.exists(path),"dedicated tribe and slime artwork"): return
	var art: Script = load(path)
	var identities := {}
	for k: int in range(8,12):
		var poses := {}
		for pose: int in [0,1,2,3,4,5,6,7]:
			var frame: CanvasTexture = art.call(&"frame",k,pose,true)
			var im := frame.diffuse_texture.get_image()
			var normal := frame.normal_texture.get_image()
			var digest := hash(im.get_data())
			_check(im.get_used_rect().size.x>12 and im.get_used_rect().size.y>11 and im.get_size()==normal.get_size() and normal.get_data()!=im.get_data(),"lit frame %d pose %d"%[k,pose])
			poses[digest] = true
			if pose==0: identities[digest] = true
		_check(poses.size()==8,"unique idle, windup, attack, stagger, impact, death and alternate frames %d"%k)
	_check(identities.size()==4,"distinct field silhouettes")
	var bare: CanvasTexture = art.call(&"frame",11,0,false)
	var crown: CanvasTexture = art.call(&"frame",11,0,true)
	_check(bare.diffuse_texture.get_image().get_used_rect().size.y<crown.diffuse_texture.get_image().get_used_rect().size.y,"shell goes away on shatter")


func _score_and_map() -> void:
	const Page = preload("res://src/ui/field_menu.gd")
	var page := Page.new()
	screen.add_child(page)
	var data := Run.new()
	data.start(7726,SaveManager.default_meta())
	for k: int in range(1,12): data.count_kill(k)
	data.count_kill(11)
	page.show_m3b_report(data,true,"夜行结束","月渡",{"rating":"A"})
	if _check(page.has_method(&"roster_box"),"report fits the full bestiary"):
		for extent: Vector2i in [Vector2i(1600,720),Vector2i(960,720)]:
			screen.size = extent
			# Eleven nonzero species reflow to six + five from M4F onward.
			var slots: Array[Rect2] = []
			for i: int in 11:
				var item: Rect2 = page.call(&"roster_box",page._panel(),i)
				var ordered := i==0 or (item.position.y>=slots[0].end.y if i==6 else
					item.position.x>=slots[i-1].end.x-.05 and is_equal_approx(item.position.y,slots[i-1].position.y))
				for previous: Rect2 in slots: ordered = ordered and not item.intersects(previous)
				_check(ordered and item.size.x>48 and page._panel().encloses(item) and not page._item_rect(0).intersects(item) and not page._item_rect(1).intersects(item),"roster slot %d in %s"%[i,extent])
				slots.append(item)
	_check(data.defeated[10]==2 and Gen.MONSTERS.size()==11,"last monster tally correctly indexed")
	screen.size = Vector2i(1600,720)
	page.dismiss()
	var r := data.room()
	var box := Rect2(30,15,180,30)
	var marker := Atlas.progress_point(box,r,r.width*.75)
	_check(marker==Vector2(165,45),"map position follows exact 75 percent progress")
	page.atlas(data,638.0)
	_check(page._map_x==638 and data.position.x!=638,"atlas uses live x without changing checkpoint")
	page.dismiss()
	page.free()


func _readability() -> void:
	var trip := Run.new()
	trip.start(7726,SaveManager.default_meta())
	var level := Stage.new()
	level.run = trip
	screen.add_child(level)
	var tops := {}
	var badges := 0
	for item: Node in level._terrain.get_children():
		if item.has_meta(&"gate_stamp"): badges += 1
		if not item is StaticBody2D or item.get_child_count()<2: continue
		var shape := item.get_child(0) as CollisionShape2D
		if not shape or not shape.one_way_collision: continue
		for child: Node in item.get_children():
			if child is Sprite2D and child.name=="Deck":
				var img: Image = child.texture.diffuse_texture.get_image()
				var size: Vector2 = shape.shape.size
				var exact: bool = child.position.y==shape.position.y-size.y*.5 and img.get_width()==int(size.x) and not child.centered
				var n := 0
				for x: int in img.get_width():
					var pixel := img.get_pixel(x,0)
					if pixel.r>pixel.b and pixel.get_luminance()>.57: n += 1
				tops[item.position] = exact and n>=size.x*.90
	for board: Rect2i in level.room.platforms:
		_check(tops.get(Vector2(board.position),false),"lit wood follows actual collision top "+str(board))
	_check(badges>=4,"matching threshold and approach inlays for both high doors")
	var broken: Image = level.slabs[0]._sprite.texture.diffuse_texture.get_image()
	var gaps := 0
	for ix: int in broken.get_width():
		if broken.get_pixel(ix,0).a < .1: gaps += 1
	_check(gaps>=6 and gaps<=20,"interrupted silhouette for a cracked slab")
	var sky := level._sky
	if _check(sky.has_method(&"protect_actor"),"dynamic foreground shielding"):
		var stalk: Sprite2D = sky._fg_items[-1].node
		var before := stalk.self_modulate.a
		var spot := stalk.global_position+stalk.get_rect().get_center()
		for i: int in 18: sky.call(&"protect_actor",spot,1.0/60)
		_check(stalk.self_modulate.a<before*.3,"foreground fades on contact")
		for i: int in 30: sky.call(&"protect_actor",spot+Vector2(300,0),1.0/60)
		_check(stalk.self_modulate.a>=before*.9,"foreground opacity recovers")
	level.free()
	# Distinct low-contrast landmarks in every act, behind walkable boards.
	var shots := {}
	for id: String in ["r0","r1","r3"]:
		trip.current = id
		trip.visits[id] = Run.Visit.new()
		level = Stage.new()
		level.run = trip
		screen.add_child(level)
		var seen := 0
		for entry: Dictionary in level._sky._distance_planes:
			var plane := entry.node as Sprite2D
			if not String(plane.name).begins_with("Landmark"): continue
			var frame: Image = plane.texture.diffuse_texture.get_image()
			var key := hash(frame.get_data())
			_check(not shots.has(key) and frame.get_used_rect().size.y>=75 and plane.z_index < -5,"distinct backdrop with a legible silhouette "+id+" "+str(seen))
			shots[key] = true
			seen += 1
		_check(seen==level.room.acts.size(),"one visual landmark per act "+id)
		level.free()
	var hall := Hub.new()
	screen.add_child(hall)
	for station in hall.stations:
		hall.player.position = station.at
		hall._process(1.0/60)
		var previous := 0
		for other in hall.stations:
			if other!=station and other.aura.modulate.a>.01: previous += 1
		_check(previous==0 and hall._terrain.has_node("Contact_"+String(station.id)),"no trailing focus and grounded furnishing "+String(station.id))
		for frame: int in 16: hall._process(1.0/60)
		var lit := 0
		for other in hall.stations:
			if other.aura.modulate.a>.06: lit += 1
		_check(lit==1 and station.glow.energy>.83 and hall.nearest_station()==station,"only nearest usable station is lit "+String(station.id))
	hall.menu.visible = true
	hall._process(.016)
	_check(hall.stations.all(func(st): return st.aura.modulate.a==0.0),"modals suppress focus")
	hall.free()



func _silhouettes() -> void:
	var themes := {}
	var masks := {}
	for id: StringName in Player.Outfits.ALL_IDS:
		_fixture(Vector2(200,150))
		hero.set_outfit(id)
		hero._update_visuals()
		hero.air_jumps_used = 1
		hero._try_jump(Vector2.RIGHT,false,0.0)
		var petals := 0
		for effect: Node in field.get_children():
			if effect is Player.Trail and is_equal_approx(effect.lifetime,.15):
				petals += 1
				themes[hash(effect.texture.get_image().get_data())] = true
				_check(effect.position.distance_to(hero.global_position)<7 and effect.drift.y>=0.0, "third jump spark at shoes "+String(id))
		_check(petals==3 and hero.air_jumps_used==2,"triple flash "+String(id))
		var mantle := hero._accessories[0].texture.get_image()
		mantle.convert(Image.FORMAT_LA8)
		var shape := BitMap.new()
		shape.create_from_image_alpha(mantle,.55)
		var blades := shape.opaque_to_polygons(mantle.get_used_rect(),1.0)
		masks[hash(blades)] = true
		_check(hero._sprite.has_node("Cuff") and hero._sprite.get_node("Cuff").visible,"wrist socket on authored sprites "+String(id))
	_clear_field()
	_check(masks.size()==8 and themes.size()==8,"eight distinct accessory contours and leap sparks")


func _plum_defence() -> void:
	var arena := Arena.new()
	screen.add_child(arena)
	arena._show_touch(true)
	var b := arena.boss
	var p := arena.player
	b.set_physics_process(false)
	p.set_physics_process(false)
	for variant: int in [0,1]:
		for x: int in [90,790]:
			b.pillars = Patterns.build_pillar_layout(x,variant)
			var corridor := Vector2(60,220) if variant==0 else Vector2(660,820)
			var open := b.pillars.size()==5 and Patterns.PILLAR_WIDTH==48 and Patterns.PILLAR_HEIGHT==172 and corridor.y-corridor.x>=130
			for pillar: Dictionary in b.pillars:
				open = open and (pillar.x+29<corridor.x or pillar.x-29>corridor.y)
			_check(open,"unchanged safe corridor in both attack orders %s %s"%[variant,x])
			for pillar: Dictionary in b.pillars: pillar.age = pillar.delay+pillar.warn
			p.position = Vector2(corridor.x,240)
			p._invulnerable_left = 0
			var hp := p.state.hp
			b._tick_pillars(.01,p)
			p.position.x = corridor.y
			b._tick_pillars(.01,p)
			_check(p.state.hp==hp,"both edges of signalled refuge are safe")
	b.pillars = Patterns.build_pillar_layout(170,0)
	b.pillars[0].age = .55
	p.position = Vector2(310,240)
	var start := p.state.hp
	b._tick_pillars(.01,p)
	_check(p.state.hp==start,"30 px away avoids the pillar")
	p.position.x = 309
	b._tick_pillars(.01,p)
	p._invulnerable_left = 0
	b._tick_pillars(.08,p)
	_check(b.pillars[0].hit_done and p.state.hp==start-Patterns.PILLAR_DAMAGE,"29 px edge takes exactly one hit even without i-frames")
	var path := "res://src/art/plum_fire.gd"
	if _check(ResourceLoader.exists(path),"bespoke plum flame artwork"):
		var art: Script = load(path)
		var poses := {}
		for index: int in 12:
			var image: Image = art.call(&"frame",index).get_image()
			poses[hash(image.get_data())] = true
			var palette := {}
			for y: int in range(0,image.get_height(),4):
				for x: int in range(0,image.get_width(),2):
					palette[image.get_pixel(x,y).to_rgba32()] = true
			_check(image.get_height()==172 and palette.size()>14,"fine core, plume and translucent heat %d"%index)
		_check(poses.size()==12,"animated fire silhouettes")
		# Damage applies across the whole column from its first active frame.
		# No short, flat-cropped flame or invisible damaging tail.
		if _check(art.has_method(&"eruption_tint"),"continuous pillar silhouette"):
			for fraction: float in [0.0,.05,.5,.94,.999]:
				var pose: Color = art.call(&"eruption_tint",fraction)
				_check(pose.r==1.0 and pose.g>=1.0 and pose.a>=.50 and pose.a<=1.0,"full-height live plume with visible core "+str(fraction))
	if _check(arena.touch.has_method(&"stick_visibility"),"fade joystick over actor"):
		var center := p.get_global_transform_with_canvas()*Vector2(0,-12)
		_check(arena.touch.call(&"stick_visibility",center,68.0)<.26 and arena.touch.call(&"stick_visibility",center+Vector2(225,0),68.0)==1.0,"soften at shoes without shrinking the control")
	p._ghost.sweep(1,120,.14)
	_check(p._ghost._light.texture_scale<1.48 and p._ghost._sprite.modulate.a>.86,"bright Q silhouette with compact falloff")
	_check(p._ghost.z_index<b.z_index and arena._pillar_vfx.z_index<b.z_index,"hand and warning remain ahead of plume and Q")
	p._ghost._sweep_pose(.5)
	_check(is_equal_approx(p._ghost._light.energy,2.70) and p._ghost._light.texture_scale<=1.28+.0001,"full brightness, smaller area at apex")
	var at := b.get_canvas_transform()*Vector2(280,215)
	_check(arena.touch.combat_visibility(at,35)<.45,"button dims over a live flame pillar")
	arena.free()
	HitstopManager.clear()


func _migrate() -> void:
	var data := Run.new()
	data.start(7726,SaveManager.default_meta(),3)
	var first := data.serialize()
	for used: int in 3:
		var d := first.duplicate(true)
		d.air_jump_used = used > 0
		d.extras.air_jumps_used = used
		d.position = [165,148]
		d.velocity = [0,-110.5]
		var back := Run.new()
		_check(back.restore(JSON.parse_string(JSON.stringify(d))),"read airborne count %d" % used)
		var saved := back.serialize()
		_check(saved.extras.get("air_jumps_used",-1) == used and saved.air_jump_used == (used>0),"preserve count and legacy flag %d"%used)
		var field_room := Stage.new()
		field_room.run = back
		screen.add_child(field_room)
		var p := field_room.player
		_check(p.get("air_jumps_used")==used and p._lift_left == 0 and not is_finite(p._jump_origin_y),"cold start restores only unspent jumps %d"%used)
		var boosts := 0
		for n: int in 3:
			p.velocity.y = 5
			p._try_jump(Vector2.ZERO,false,0)
			if p.velocity.y < -200: boosts += 1
		_check(boosts == 2-used,"cold start cannot grant extra charges %d"%used)
		field_room.capture()
		_check(back.serialize().extras.get("air_jumps_used") == 2,"room checkpoint records last jump")
		field_room.free()
	for flag: bool in [false,true]:
		var legacy := first.duplicate(true)
		legacy.extras.erase("air_jumps_used")
		legacy.air_jump_used = flag
		legacy.extras.defeated = [1,2,3,4,5,6,7]
		var loaded := Run.new()
		_check(loaded.restore(legacy) and loaded.serialize().extras.get("air_jumps_used") == int(flag),"legacy flag migrates "+str(flag))
		_check(loaded.defeated == [1,2,3,4,5,6,7,0,0,0,0],"legacy counters retain species order")
	for invalid: Variant in [-1,3,0.5,1.25,1e20,INF,NAN,true,"1",null]:
		var d := first.duplicate(true)
		d.extras.air_jumps_used = invalid
		_check(not Run.valid_data(d),"reject invalid air counter "+str(invalid))
	for n: int in [0,6,8,10,12]:
		var d := first.duplicate(true)
		d.extras.defeated = []
		for i: int in n: d.extras.defeated.append(0)
		_check(not Run.valid_data(d),"reject malformed kill counts %d"%n)


func _quick_taps(rate:int, angle:int, count:int) -> void:
	_fixture(Vector2(180 if angle==0 else 40,239))
	_block(Rect2(0,240,640,30))
	_block(Rect2(104,176,152,8),true)
	_block(Rect2(104,88,152,8),true)
	var pad := Touch.new()
	pad.player = hero
	field.add_child(pad)
	pad.set_overlay(true)
	await _ticks(7)
	var safe := UiType.safe_rect(screen)
	var jump := pad._button_center(1,safe,pad._layout_scale(safe))
	if angle>0: _steer(pad,Vector2.RIGHT.rotated(deg_to_rad(angle)))
	var gap := rate/10
	var hold := 3 if rate==60 else 4
	var top := hero.position.y
	var settled := 0
	var best := 0
	var dove := false
	var last_v := 0.0
	var fourth_neutral := false
	for tick: int in roundi(1.55*rate):
		if tick < count*gap and tick%gap in [0,hold]: _finger(5,jump,tick%gap==0)
		if pad._joystick_id == 1 and hero.position.x >= 156: _finger(1,Vector2.ZERO,false)
		await _ticks(1)
		top = minf(top,hero.position.y)
		if tick == 3*gap:
			fourth_neutral = hero.get("air_jumps_used")==2 and hero.velocity.y>=last_v-0.001
		last_v = hero.velocity.y
		dove = dove or hero._is_dive
		if hero.is_on_floor() and absf(hero.position.y-(176 if count==2 else 88))<0.5 and hero.position.x>104 and hero.position.x<256:
			settled += 1
			best = maxi(settled,best)
		else: settled = 0
	var nameplate := "%d Hz / %d taps / %d deg" % [rate,count,angle]
	print("M4E ",nameplate," rise=%.2f stable=%d" % [240-top,best])
	_check(not dove and best>=6,"intentional layer selection "+nameplate)
	_check((240-top<115 if count==2 else 240-top>=152 and 240-top<=165),"quick travel budget "+nameplate)
	if count==4: _check(fourth_neutral,"fourth press has no impulse")
	_clear_field()


func _input_and_climbing() -> void:
	var chain := Player.ClimbChain.new()
	_fixture(Vector2(145,172))
	chain.setup(145,84,232)
	field.add_child(chain)
	hero.air_jumps_used = 2
	hero._try_grab_chain(Vector2.RIGHT,false)
	_check(not hero.on_chain() and hero.air_jumps_used==2,"brushing a chain is not a refresh")
	hero._try_grab_chain(Vector2.UP,false)
	_check(hero.on_chain() and hero.air_jumps_used==0,"grabbing a chain restores two jumps")
	hero._try_jump(Vector2.RIGHT,false,0)
	_check(not hero.on_chain() and hero.velocity.y<0 and hero._coyote_left==0,"jump out of chain spends no air jump and grants no coyote jump")
	hero._try_jump(Vector2.RIGHT,false,0)
	hero._try_grab_chain(Vector2.UP,false)
	_check(not hero.on_chain() and hero.air_jumps_used==1,"no instant refresh after detaching")
	_check(InputRouter.BUFFER_USEC==150000 and InputRouter.JUMP_BUFFER_USEC==120000,"150ms combat / 120ms jump")
	for swapped: bool in [false,true]:
		_fixture(Vector2(160,120))
		hero.in_dungeon = true
		if swapped:
			hero.state.swap_hands()
			hero.refresh_equipment()
		var attack := &"parry" if swapped else &"attack"
		var guard := &"attack" if swapped else &"parry"
		hero._hurt_left = .08
		for key: StringName in [attack,&"jump"]:
			InputRouter.touch_action(key,true)
			InputRouter.touch_action(key,false)
		hero._sample_input(Vector2.ZERO,false,0)
		_check(hero._attack==null and hero.air_jumps_used==0,"tap cannot interrupt damage")
		hero._tick_timers(.08)
		hero._sample_input(Vector2.RIGHT,false,0)
		if _check(hero._attack!=null and hero.air_jumps_used==1,"both taps execute out of stun "+str(swapped)):
			hero._attack_frame = hero._attack.startup+hero._attack.active
			InputRouter.touch_action(guard,true)
			InputRouter.touch_action(guard,false)
			hero._sample_input(Vector2.RIGHT,false,0)
			_check(hero._parry_left>0 and hero._attack==null,"tap guard cancels recovery "+str(swapped))
	_clear_field()
	for count: int in [0,1,2]:
		var current := Run.new()
		current.start(7761,SaveManager.default_meta())
		current.current = current.map.gate_id
		current.visits[current.current] = Run.Visit.new()
		current.enter_boss_arena()
		var stage := Arena.new()
		stage.run = current
		screen.add_child(stage)
		stage.player.position = Vector2(175,122)
		stage.player.velocity.y = -130
		stage.player.air_jumps_used = count
		stage.capture()
		stage.free()
		var saved := Run.new()
		if not _check(saved.restore(JSON.parse_string(JSON.stringify(current.serialize()))),"cold blood moon save "+str(count)): continue
		stage = Arena.new()
		stage.run = saved
		screen.add_child(stage)
		_check(stage.player.air_jumps_used==count and stage.player._lift_left==0 and is_inf(stage.player._jump_origin_y),"arena retains only paid jumps "+str(count))
		stage.free()


func _interruptions() -> void:
	for why: String in ["ceiling","hurt","dash","dive","fall","wall","parry"]:
		_fixture(Vector2(150,200))
		hero._try_jump(Vector2.ZERO,true,0)
		hero._try_jump(Vector2.ZERO,false,0)
		_check(hero._lift_left>0,"fast second lift active before "+why)
		match why:
			"ceiling":
				_block(Rect2(0,142,310,8))
				await _until(func()->bool:return hero.is_on_ceiling(),10)
				_check(hero.is_on_ceiling(),"real ceiling contact")
			"hurt":
				hero.receive_enemy_attack(12,null,Vector2(0,200))
				HitstopManager.clear()
			"dash": _check(hero.begin_dash(),"dash interrupts lift")
			"dive": _check(hero.begin_primary_attack(true),"dive interrupts lift")
			"fall":
				hero.velocity.y = 80
				await _ticks(1)
			"wall":
				hero._try_jump(Vector2.LEFT,false,1.0)
				_check(hero.get("air_jumps_used")==1,"wall kick does not refill")
			"parry":
				hero.begin_primary_attack()
				_check(not hero.begin_parry(),"cannot cancel startup")
				hero._attack_frame = hero._attack.startup+hero._attack.active
				_check(hero.begin_parry() and hero._attack==null,"umbrella cancels recovery")
				continue
		_check(hero._lift_left==0 and not is_finite(hero._jump_origin_y),"invalidate bonus immediately on "+why)
	_clear_field()


func _door(mode: String) -> void:
	var b := Builder.new()
	b.run = Run.new()
	b.run.start(7726,SaveManager.default_meta())
	screen.add_child(b)
	await _ticks(3)
	var touch := b.level.touch
	var home := Touch._home(UiType.safe_rect(screen),touch._layout_scale(UiType.safe_rect(screen)))
	if mode=="floating": home+=Vector2(54,-44)
	_finger(1,home,true)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = home+Vector2(103,0)
	screen.push_input(drag,true)
	var start := touch._joystick_start
	var origin := touch._joystick_origin
	var travel := touch._joystick_travel
	InputRouter.touch_action(&"attack",true)
	InputRouter.touch_action(&"interact",true)
	b.level.player.position = Vector2(b.level.room.gates.r1) - Vector2(0,1)
	_check(b.interact(),mode+" accepts real arch action")
	await get_tree().process_frame
	_check(b.run.current=="r1" and b.last_save==OK,mode+" deferred crossing and write")
	touch = b.level.touch
	_check(touch._joystick_id==1 and touch._joystick_start==start and touch._joystick_origin==origin and touch._joystick_travel==travel and InputRouter.axis().x>.96,mode+" preserves stick through door")
	_check(not InputRouter.consume(&"attack") and not InputRouter.consume(&"interact") and not InputRouter.pressed(&"attack"),"clear one-shot actions")
	# process_frame is before the next physics_frame signal. Sample on both
	# sides of the new player's very first _physics_process.
	var birth := b.level.player.position.x
	await get_tree().physics_frame
	var x := b.level.player.position.x
	var start_frame := Engine.get_physics_frames()
	await get_tree().physics_frame
	print("door %s x at creation=%.3f first physics entry=%.3f after=%.3f frames=%d"%[mode,birth,x,b.level.player.position.x,Engine.get_physics_frames()-start_frame])
	_check(is_equal_approx(birth,x) and Engine.get_physics_frames()-start_frame==1,mode+" measures exactly the first tick")
	_check(b.level.player.position.x>x,mode+" first physics step after crossing")
	for tick: int in 44:
		screen.push_input(drag,true)
		await _ticks(1)
	_check(b.level.player.position.x>x+60,mode+" does not stall for 45 frames")
	_finger(1,home,false)
	_check(InputRouter.axis()==Vector2.ZERO,mode+" release after handoff")
	for why: String in ["release","modal","focus","pause"]:
		_steer(touch,Vector2.RIGHT)
		b._transitioning = true
		match why:
			"release": _finger(1,home,false)
			"modal": touch.set_modal(true)
			"focus": touch.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			"pause": touch.notification(NOTIFICATION_APPLICATION_PAUSED)
		b._cross("r0" if b.run.current=="r1" else "r1")
		touch = b.level.touch
		screen.push_input(drag,true)
		_check(InputRouter.axis().is_zero_approx() and touch._joystick_id==Touch.NO_FINGER,mode+" no drift after "+why)
	b.free()
	InputRouter.clear()


func _lantern_lane(mode:String) -> void:
	var court := Court.new()
	screen.add_child(court)
	var p := court.player
	p.position = Vector2(447,239)
	await _ticks(12)
	var pad := court.touch
	var safe := UiType.safe_rect(screen)
	var jump := pad._button_center(1,safe,pad._layout_scale(safe))
	_steer(pad,Vector2(0.866,0.5))
	var stood := 0
	for f: int in 78:
		if f in [0,3,6,9]: _finger(3,jump,f%6==0)
		if pad._joystick_id==1 and p.position.x>543: _finger(1,Vector2.ZERO,false)
		await _ticks(1)
		if p.is_on_floor() and p.position.x>512 and p.position.x<624 and absf(p.position.y-160)<0.5: stood+=1
	_check(stood>=6,mode+" practice platform #2 reachable from x447")
	var hint: String = court.hud.controls_hint_text()
	_check("三" in hint and "跳" in hint and "两次跳" not in hint,mode+" practice describes the third jump")
	court.free()
	InputRouter.clear()


func _air_combo() -> void:
	_fixture(Vector2(155,141))
	var dummy := Enemy.new()
	dummy.kind = Enemy.DUMMY
	dummy.position = Vector2(188,141)
	field.add_child(dummy)
	for i: int in 3:
		hero.velocity.y = 165.0
		hero.begin_primary_attack()
		hero._hit_attack_targets()
		_check(is_equal_approx(hero.velocity.y,45.0 if i<2 else 165.0),"air combo budget hit "+str(i+1))
		hero._clear_attack()
		HitstopManager.clear()
	hero.begin_primary_attack()
	hero._attack_frame = hero._attack.startup+hero._attack.active
	_check(hero.begin_dash() and hero._attack==null,"dash cancels basic recovery")
	_clear_field()
