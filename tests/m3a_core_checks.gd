extends "res://tests/m2_suite.gd"
## Pure generation, combat and persistence contracts for the expanded floor.
const C = preload("res://src/core/combat_constants.gd")
const Charms = preload("res://src/art/relic_art.gd")
const Bestiary = preload("res://src/art/night_bestiary.gd")
const Vault = preload("res://src/art/vault_art.gd")


func exercise() -> bool:
	_maps()
	_collections()
	_qualities()
	_counters()
	_rewards()
	_save_contract()
	return true


func _maps() -> void:
	var gen := Gen.new()
	var clone := Gen.new()
	var widths: Array[int] = []
	var heights: Array[int] = []
	var sizes: Array[int] = []
	var rolls: Array[StringName] = []
	var relics: Array[StringName] = []
	var branches: int = 0
	for index: int in 100:
		var seed_value: int = 7726+index*109 if index%2 == 0 else -index
		gen.generate(seed_value, Gen.M35)
		clone.generate(seed_value, Gen.M35)
		var available: Array[StringName] = []
		var total: int = 0
		var kinds: Array[int] = []
		var wave_ok: bool = false
		var no_overlap: bool = true
		var safe: bool = true
		if gen.rooms.size() not in sizes:
			sizes.append(gen.rooms.size())
		for area: Gen.Room in gen.rooms.values():
			total += area.spawns.size()
			safe = safe and Gen.valid_dimensions(area) and Gen.valid_jumps(area)
			no_overlap = no_overlap and area.bounds().end == Vector2i(area.width, 288 + area.depth)
			if area.width not in widths:
				widths.append(area.width)
			if area.height not in heights:
				heights.append(area.height)
			for trap: Vector3i in area.hazards:
				for platform: Rect2i in Gen.safe_surfaces(area):
					if platform.position.y == trap.y:
						no_overlap = no_overlap and (platform.end.x <= trap.x-30 or platform.position.x >= trap.x+30)
			for enemy: Vector3i in area.spawns:
				if enemy.z not in kinds:
					kinds.append(enemy.z)
			for id: StringName in area.offerings:
				safe = safe and not available.has(id)
				available.append(id)
				if id not in relics:
					relics.append(id)
			for site: Gen.Site in area.sites:
				if site.rank > 0:
					safe = safe and Weapons.valid_roll(site.item,site.rank,site.affix)
					if not rolls.has(site.affix):
						rolls.append(site.affix)
			if area.kind == Gen.AMBUSH:
				wave_ok = area.waves.size() in [2,3] and area.wave_end(-1) == 0 and area.wave_end(area.waves.size()-1) == area.spawns.size()
			if not area.hidden_exit.is_empty():
				branches += 1
				safe = safe and area.gates[area.hidden_exit].x > area.wall_x()
		var all_reached: bool = gen.reachable().size() == gen.rooms.size() and gen.reachable(false).size() == gen.rooms.size()-1
		_check(all_reached and gen.valid_graph() and safe and no_overlap and wave_ok and total >= 45 and total <= 65 and
			kinds.size() == 7 and available.size() == 9 and gen.serialize() == clone.serialize(),
			"seed %d · BFS, 60 Hz, safe routes, 7 enemy types, unique offers and replay" % seed_value)
	_check(C.PHYSICS_HZ == 60 and Gen.jump_reach(88) > 95 and Gen.jump_reach(180) < 0, "double jump reaches wall route but not full tower")
	_check(640 in widths and 960 in widths and 1120 in widths and 1280 in widths,"functional widths and all long galleries")
	_check(288 in heights and 320 in heights and 480 in heights and 600 in heights,"room height extrema")
	_check(sizes.size() == 5 and 15 in sizes and 19 in sizes and branches == 100,"all five floor lengths and one secret per floor")
	_check(rolls.size() == 5 and relics.size() == 18,"all modifiers and relics occur in real drops")
	var ambush: Gen.Room
	for room: Gen.Room in gen.rooms.values():
		if room.kind == Gen.AMBUSH:
			ambush = room
	ambush.hazards[0].x = 29
	_check(not Gen.valid_jumps(ambush),"hazard at spawn invalidates route")
	ambush.hazards[0].x = 296
	ambush.ledge(100,-115)
	_check(not Gen.valid_jumps(ambush),"ceiling collision fails route validation")
	var wide := Atlas.room_size(ambush,Vector2(92,76),true)
	var basic := Atlas.room_size(gen.rooms[Gen.ENTRY],Vector2(92,76),true)
	_check(wide.x > basic.x*1.85 and wide.y > basic.y,"map scales halls along both axes")
	print("M3A Wuwang: 100 layout 3 seeds, BFS + 60 Hz + hazard-free routes checked")


func _collections() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 836
	var collected: Array[StringName] = []
	var inks: Array[PackedByteArray] = []
	for i: int in 6:
		var cards := Relics.draw(rng,collected)
		_check(cards.size() == 3 and Relics.school_of(cards[0]) == 0 and Relics.school_of(cards[1]) == 1 and Relics.school_of(cards[2]) == 2,"three schools round %d" % i)
		for id: StringName in cards:
			var icon := Charms.icon(id)
			var pixels := icon.diffuse_texture.get_image()
			_check(id not in collected and Relics.NAMES.has(id) and Relics.DETAILS.has(id) and icon.normal_texture != null and
				pixels.get_size() == Vector2i(32,32) and pixels.get_used_rect().get_area() > 200 and pixels.get_data() not in inks,"unique illustrated charm %s" % id)
			inks.append(pixels.get_data())
			collected.append(id)
	_check(Relics.draw(rng,collected).is_empty() and collected.size() == 18,"limited pool exhausts at 18")
	for kind: int in [Gen.ARCHER,Gen.BAT,Gen.SHIELD,Gen.MAGE]:
		var distinct: Array[PackedByteArray] = []
		var complete: bool = true
		for pose: int in Bestiary.FRAMES:
			var frame := Bestiary.frame(kind,pose)
			var image := frame.diffuse_texture.get_image()
			complete = complete and frame.normal_texture.get_size() == frame.get_size() and image.get_used_rect().size.y > 20 and image.get_data() not in distinct
			distinct.append(image.get_data())
		_check(complete,"six distinct native normal-mapped poses for " + Gen.MONSTERS[kind-1])
	for chain: bool in [false,true]:
		_check(Vault.gate(chain,true,false).normal_texture != null and Vault.gate(chain,false,false) != Vault.gate(chain,true,false),"independent gate frames " + str(chain))


func _qualities() -> void:
	var state := State.new()
	_check(state.equip_weapon(0,Weapons.MAIN_ID,1,Weapons.BLOSSOM),"same-slot refinement")
	_check(not state.equip_weapon(1,Weapons.MAIN_ID,2,Weapons.SWIFT),"cannot duplicate another slot")
	_check(not state.equip_weapon(0,Weapons.MAIN_ID),"same weapon cannot be downgraded")
	_check(not state.equip_weapon(1,Weapons.OFF_ID,1,Weapons.SUNDER),"no refined defence-only weapon")
	_check(not state.equip_weapon(0,Weapons.FAN,1) and not state.equip_weapon(0,Weapons.FAN,0,Weapons.REAPER),"quality and modifier must agree")
	_check(is_equal_approx(state.weapon_hit(100,false,false,1,Weapons.SWIFT),118),"refinement +18 percent")
	_check(is_equal_approx(state.weapon_hit(100,false,false,2,Weapons.CRUEL),135),"quality +35 percent, no crit modifier on normal attacks")
	_check(is_equal_approx(state.weapon_hit(10,true,false,2,Weapons.CRUEL),10*1.35*1.6*1.30),"stack critical modifier")
	_check(is_equal_approx(state.weapon_hit(10,false,true,1,Weapons.SUNDER),17.7),"extra shield damage")
	_check(is_equal_approx(state.weapon_hit(10,false,false,1,Weapons.SUNDER),11.8),"sunder ignores unshielded targets")
	state.swap_hands()
	_check(state.weapon_ranks == [0,1] and state.weapon_mods == [&"",Weapons.BLOSSOM] and state.active_slot()==1,"X preserves bound modifiers")
	var proc: int = 0
	for i: int in 4000:
		proc += int(state.mark_proc(Weapons.BLOSSOM))
	_check(proc >= 930 and proc <= 1070 and not state.mark_proc(Weapons.SWIFT),"blood blossom proc frequency and exclusivity")


func _counters() -> void:
	var state := State.new()
	state.take_relic(Relics.FRENZY)
	for i: int in 25:
		state.on_kill()
	_check(state.streak == 25 and state.best_streak == 25,"25 flawless kills")
	_check(state.activate_skill() and state.hp == 75 and state.streak == 25,"intentional skill cost preserves streak")
	_check(state.armor_left == 2.0 and is_equal_approx(state.attack_speed(),1.2),"two seconds of hyperarmour and attack speed")
	state.tick(2)
	_check(state.armor_left == 0 and is_equal_approx(state.attack_speed(),1),"frenzy expires exactly")
	state.receive_damage(31)
	_check(state.streak == 0 and state.best_streak == 25,"injury clears only the live streak")
	_check(is_equal_approx(state.attack_speed(),1.12),"low HP speed remains independent")
	state.take_relic(Relics.COUPON)
	state.on_kill()
	state.receive_damage(100)
	_check(state.coupon_used and state.hp==1 and state.rally == 0 and state.streak==0,"single-use voucher saves lethal damage")
	state.receive_damage(1)
	_check(state.hp==0,"second lethal hit kills")
	var trip := Run.new()
	trip.start(7726,{},Gen.M35)
	trip.state.take_relic(Relics.PAPER)
	_check(trip.travel("r1") and trip.state.paper_ready,"enter a fresh battle with paper")
	trip.state.on_kill()
	_check(trip.state.receive_damage(26)==0 and not trip.state.paper_ready and trip.state.streak==1,"paper intercepts once")
	_check(trip.travel("r0") and trip.travel("r1") and not trip.state.paper_ready,"repeated doors do not farm paper")
	_check(trip.travel("r2") and trip.state.paper_ready,"next fresh battle grants paper")


func _rewards() -> void:
	var trip := Run.new()
	for time: float in [299.9,300.0,300.0001]:
		trip.start(7726,{},Gen.M35)
		trip.current = "r10"
		trip.visits["r10"] = Run.Visit.new()
		trip.elapsed = time
		_check(trip.travel("r11") and trip.speed_open() == (time<=300),"inclusive speed gate at %.4f" % time)
		trip.elapsed += 20
		_check(trip.travel("r10") and trip.travel("r11") and is_equal_approx(trip.arrival,time),"arrival locked after leaving the gate")
	_check(trip.rating()=="B" and not trip.grant_vault(&"vault_speed"),"late and locked")
	trip.state.best_streak = 24
	_check(not trip.chain_open() and not trip.grant_vault(&"vault_chain",trip.room().offerings[0]),"24 is below goal")
	trip.state.best_streak = 25
	_check(trip.chain_open() and trip.rating()=="A" and trip.state.streak==0,"best, not current streak controls chain gate")
	_check(not trip.grant_vault(&"vault_chain",&"fake"),"no arbitrary vault relic")
	trip.arrival = 300
	trip.state.hp = 1
	trip.state.rally = 42
	_check(trip.rating()=="S" and trip.grant_vault(&"vault_speed") and trip.state.hp==100 and trip.state.rally==0,"S and free full heal")
	trip.state.hp = 19
	_check(not trip.grant_vault(&"vault_speed") and trip.state.hp==19 and trip.state.crystals==15,"no repeated healing or payout")
	_check(trip.grant_vault(&"vault_chain",trip.room().offerings[1]) and trip.state.crystals==35 and trip.state.relics.size()==1,"chain grants 20 and a choice")
	_check(not trip.grant_vault(&"vault_chain",trip.room().offerings[0]) and trip.bonus_crystals==35,"both receipts idempotent")
	_check(trip.room().sites[0].rank==2 and trip.room().sites[1].rank==2,"two superb weapons")
	trip.state.crystals += 11
	trip.elite_crystals = 6
	_check(trip.base_crystals()==5,"base, elite and bonus buckets")
	_check(SaveManager.save_run(1,trip.serialize())==OK,"write gate receipts")
	var again := Run.new()
	_check(again.restore(SaveManager.load_run(1)) and again.rating()=="S" and not again.grant_vault(&"vault_speed"),"gate state survives disk")
	_check(SaveManager.settle(1,again,true)==OK and SaveManager.settle(1,again,true)==OK and int(SaveManager.load_meta(1).soul_crystals)==46,"settlement pays detailed total once")


func _save_contract() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/m2_run.json"))
	var old := Run.new()
	_check(raw.expedition_version==1 and old.restore(raw),"genuine M2 JSON fixture imports")
	_check(old.map.layout==Gen.LEGACY and old.map.rooms.size()==12 and old.current=="r1" and old.combat.shots[0].kind=="fan","old topology and live fan")
	_check(old.serialize().expedition_version==2 and old.state.weapon_ranks==[0,0] and old.state.best_streak==0,"migrated fields default safely")
	_check(SaveManager.save_run(2,old.serialize())==OK,"write migrated v2 envelope")
	var again := Run.new()
	_check(again.restore(SaveManager.load_run(2)) and again.map.layout==1 and again.map.serialize()==old.map.serialize(),"legacy generation preserved on second load")
	var trip := Run.new()
	trip.start(7726,{},Gen.M35)
	trip.current = "r9"
	trip.visits.r9 = Run.Visit.new()
	trip.position = Vector2(1180,238)
	trip.state.equip_weapon(0,Weapons.FAN,2,Weapons.REAPER)
	trip.state.take_relic(Relics.COUPON)
	trip.state.coupon_used = true
	trip.state.take_relic(Relics.FRENZY)
	trip.state.activate_skill()
	trip.state.mark_proc(Weapons.BLOSSOM)
	trip.state.streak = 8
	trip.state.best_streak = 21
	trip.poems.append("moon_ferry")
	trip.count_kill(Gen.BAT)
	_check(SaveManager.save_run(3,trip.serialize())==OK and again.restore(SaveManager.load_run(3)),"large room beyond old bounds saves and restores")
	_check(again.state.coupon_used and again.state.armor_left==2.0 and again.state.weapon_ranks==[2,0] and again.state.weapon_mods[0]==Weapons.REAPER,"tier, affix, armour and coupon resume")
	_check(again.poems==trip.poems and again.defeated==trip.defeated and again.state.best_streak==21 and again.state.streak==8,"lore, distribution and streaks resume")
	_check(again.state.proc_roll==trip.state.proc_roll and again.state.mark_proc(Weapons.BLOSSOM)==trip.state.mark_proc(Weapons.BLOSSOM),"roll stream resumes")
	var good := again.serialize()
	for id: String in ["ranks","affixes","stream","armor","streak","defeated","arrival","bonus","poems"]:
		var broken := good.duplicate(true)
		broken.extras[id] = null
		_check(not Run.valid_data(broken),"invalid field rejected " + id)
	var forged := good.duplicate(true)
	forged.room_map.r9.width += 16
	_check(not Run.valid_data(forged),"layout truth cannot be overridden by a checkpoint")
	forged = good.duplicate(true)
	forged.extras.ranks[0] = 3
	_check(not Run.valid_data(forged),"forged weapon level")
	forged = good.duplicate(true)
	forged.position[0] = 1290
	_check(not Run.valid_data(forged),"too far even in large room")
	forged = good.duplicate(true)
	forged.layout_version = 44
	_check(not Run.valid_data(forged),"unknown layout")
	# Preserve both generations while a newer game owns the slot.
	var path := temp.path_join("slot_3_run.json")
	var next_map := JSON.stringify(forged,"",true,true)
	var file := FileAccess.open(path + ".bak",FileAccess.WRITE)
	file.store_string(JSON.stringify(good,"",true,true))
	file.close()
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(next_map)
	file.close()
	_check(SaveManager.has_newer_save(3) and again.restore(SaveManager.load_run(3)),"new layout permits backup inspection only")
	_check(SaveManager.save_run(3,good)==ERR_FILE_UNRECOGNIZED and SaveManager.clear_run(3)==ERR_FILE_UNRECOGNIZED,
		"older build cannot replace or clear a future layout")
	_check(FileAccess.get_file_as_string(path)==next_map,"future map survives fallback inspection byte for byte")
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(good,"",true,true))
	file.close()
	file = FileAccess.open(path + ".bak",FileAccess.WRITE)
	file.store_string(next_map)
	file.close()
	_check(SaveManager.has_newer_save(3) and SaveManager.save_run(3,good)==ERR_FILE_UNRECOGNIZED
		and FileAccess.get_file_as_string(path+".bak")==next_map,"rotating saves protects future layouts in backup too")
