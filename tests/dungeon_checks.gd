extends "res://tests/m2_suite.gd"


func exercise() -> bool:
	_topology()
	_arsenal()
	_conditions()
	_round_trip()
	return true


func _topology() -> void:
	var gen := Gen.new()
	var other := Gen.new()
	var lengths: Dictionary[int,int] = {}
	var signatures: Dictionary[String,bool] = {}
	var passed: int = 0
	for index: int in 100:
		var value: int = (index - 50) * 104729 + 7726
		gen.generate(value, Gen.LEGACY)
		other.generate(value, Gen.LEGACY)
		var snapshot: String = JSON.stringify(gen.serialize())
		lengths[gen.rooms.size()] = lengths.get(gen.rooms.size(),0) + 1
		signatures[snapshot] = true
		var ok: bool = gen.valid() and snapshot == JSON.stringify(other.serialize())
		var open: Array[String] = gen.reachable(false)
		ok = ok and gen.gate_id in open and gen.secret_id not in open and gen.reachable().size() == gen.rooms.size()
		var kinds: Array[String] = []
		var lore: Array[StringName] = []
		var gear: Array[StringName] = []
		for room: Gen.Room in gen.rooms.values():
			kinds.append(room.kind)
			if room.kind == Gen.ALTAR:
				ok = ok and room.offerings.size() == 3
				for school: int in room.offerings.size():
					ok = ok and Relics.LEGACY_IDS.find(room.offerings[school]) / 3 == school
			for site: Gen.Site in room.sites:
				if site.kind == &"poem":
					lore.append(site.item)
				if site.kind in [&"weapon", &"shop"]:
					gear.append(site.item)
			if room.kind == Gen.SECRET:
				ok = ok and room.id == gen.secret_id and room.gates.size() == 1
				var host: Gen.Room = gen.rooms[room.gates.keys()[0]]
				ok = ok and host.hidden_exit == room.id and host.gates[room.id].x > Gen.WALL_X+16
		for kind: String in Gen.REQUIRED:
			ok = ok and kinds.has(kind)
		for id: StringName in Gen.LORE:
			ok = ok and id in lore
		for id: StringName in [Weapons.BANE, Weapons.BLADES, Weapons.FAN, Weapons.SCYTHE]:
			ok = ok and gear.count(id) == 1
		if _check(ok, "seed %d layout, BFS, heights, optional branches, loot, lore and deterministic replay" % value):
			passed += 1
	_check(signatures.size() == 100 and lengths.size() == 3, "distinct seeds produce different maps of 10, 11 or 12 rooms")
	print("M2 Wuwang topology: %d/100 seeds, rooms %s" % [passed, str(lengths)])
	gen.rooms[gen.gate_id].gates.clear()
	_check(not gen.valid_graph(), "disconnected exit rejected")
	var bad: Gen.Room = gen.rooms[Gen.ENTRY]
	bad.ledge(64, -800)
	_check(not Gen.valid_jumps(bad), "unreachable ledge rejected")
	gen.generate(7726, Gen.LEGACY)
	gen.rooms[Gen.ENTRY].site(&"heal", 55, &"", 0, 37)
	_check(not gen.valid(), "pickup without footing rejected")
	var trip := Run.new()
	trip.start(7726, {}, Gen.LEGACY)
	_check(Atlas.revealed(trip).size() == 2, "mist shows only the start and frontier")
	var secret_host: String = trip.map.rooms[trip.map.secret_id].gates.keys()[0]
	trip.current = secret_host
	trip.visits[secret_host] = Run.Visit.new()
	_check(not trip.can_travel(trip.map.secret_id) and not trip.map.secret_id in Atlas.revealed(trip), "sealed secret hidden from map and travel")
	trip.visit().cracks = Run.BREAK_HITS
	if trip.room().kind == Gen.AMBUSH:
		_check(not trip.can_travel(trip.map.secret_id), "breach cannot bypass the ambush")
		for spawn: Vector3i in trip.room().spawns:
			trip.visit().foes.append({"hp": 0.0})
	_check(trip.map.secret_id in Atlas.revealed(trip) and trip.travel(trip.map.secret_id) and trip.travel(secret_host), "breach unlocks a two-way passage")
	_check(not trip.travel(Gen.ENTRY), "non-neighbour shortcut rejected")


func _arsenal() -> void:
	var cadence: Array[Array] = [[18,22,30],[11,11,13,17],[9,9,10,10,15],[20,21,27],[33,45]]
	var cues: Array[StringName] = []
	for i: int in Weapons.MAINS.size():
		var gear := Weapons.get_weapon(Weapons.MAINS[i])
		var actual: Array[int] = []
		for move: Frames.Attack in gear.attacks:
			actual.append(move.total_frames())
		_check(actual == cadence[i], "%s combo frame totals" % gear.display_name)
		var forced := Weapons.Contact.new()
		forced.forced = true
		_check(Weapons.is_critical(gear.id,1,forced), "%s carries parry crit" % gear.display_name)
		_check(not Weapons.is_critical(gear.id,1,Weapons.Contact.new()), "%s ordinary opening hit" % gear.display_name)
		_check(not cues.has(gear.swing_cue), "%s distinct sound" % gear.display_name)
		cues.append(gear.swing_cue)
	var hit := Weapons.Contact.new()
	hit.low_hp = true
	_check(not Weapons.is_critical(Weapons.MAIN_ID,2,hit) and Weapons.is_critical(Weapons.MAIN_ID,3,hit) and Weapons.is_critical(Weapons.MAIN_ID,Frames.DIVE_STAGE,hit), "Homa low health finisher and plunge only")
	hit.marked = true
	_check(Weapons.is_critical(Weapons.BANE,4,hit) and not Weapons.is_critical(Weapons.BLADES,4,hit), "marked prey procs Bane, not daggers")
	hit.behind = true
	_check(Weapons.is_critical(Weapons.BLADES,5,hit), "dagger backstab")
	hit.point_blank = true
	_check(Weapons.is_critical(Weapons.FAN,2,hit), "fan all three petals in close quarters")
	hit.point_blank = false
	hit.returning = true
	_check(Weapons.is_critical(Weapons.FAN,1,hit), "fan return crit")
	hit.remaining = 0.40001
	_check(not Weapons.is_critical(Weapons.SCYTHE,2,hit), "scythe above threshold")
	hit.remaining = 0.4
	_check(Weapons.is_critical(Weapons.SCYTHE,1,hit), "scythe includes 40 percent")
	hit.remaining = 1.0
	hit.stunned = true
	_check(Weapons.is_critical(Weapons.SCYTHE,2,hit), "scythe stunned execution")
	var scythe := Weapons.get_weapon(Weapons.SCYTHE)
	_check(scythe.attacks[0].knockback.x < 0 and scythe.attacks[1].knockback.x > 300 and scythe.attacks[1].poise_damage >= 90, "scythe pull and crushing follow-through")
	var s := State.new()
	_check(s.equip_weapon(1,Weapons.BANE) and s.equip_weapon(0,Weapons.OFF_ID) and s.drawn_weapon() == Weapons.BANE, "umbrella fits either slot")
	_check(not s.equip_weapon(1,Weapons.OFF_ID) and not s.equip_weapon(2,Weapons.FAN), "invalid and duplicate weapon rejected")
	_check(s.equip_weapon(0,Weapons.FAN) and s.drawn_weapon() == Weapons.FAN, "two primary weapons may coexist")

func _conditions() -> void:
	var s := State.new()
	s.open_curse()
	_check(s.curse == 5 and s.coins == 90 and s.crystals == 7, "curse grants both rewards and sets five kills")
	_check(s.activate_skill() and s.hp == 75 and s.curse == 5, "curse does not confuse skill cost with incoming damage")
	_check(s.receive_damage(0.01) == 75 and s.hp == 0 and s.use_flask() == 0, "curse makes even chip damage lethal")
	s = State.new()
	s.open_curse()
	for i: int in 4:
		s.on_kill()
	_check(s.curse == 1, "curse persists after fourth kill")
	s.on_kill()
	_check(s.curse == 0 and s.receive_damage(7) == 7, "fifth kill lifts curse")
	_check(s.activate_gadget(0) and s.gadget_cds[0] == 7 and not s.activate_gadget(0), "seven second bomb cooldown")
	_check(s.activate_gadget(1) and s.gadget_cds[1] == 8, "eight second seal independent of bomb")
	s.tick(6.0)
	_check(s.equip_gadget(0,Gadgets.LANTERN) and not s.activate_gadget(0), "replacing an item keeps its slot cooldown")
	s.tick(1.0)
	_check(s.activate_gadget(0) and s.lantern_left == 9.0 and s.gadget_cds == [11.0,1.0], "lantern duration and eleven second cooldown")
	s.tick(9.0)
	_check(s.lantern_left == 0 and not s.activate_gadget(0) and s.gadget_cds[0] == 2.0, "lantern ends before cooldown")
	_check(s.take_relic(Relics.HASTE) and is_equal_approx(s.gadget_cds[0],1.4) and is_equal_approx(s.cooldown(1),5.6), "haste scales ongoing and future cooldowns")
	_check(not s.take_relic(Relics.HASTE) and not s.take_relic(&"fake"), "duplicate and unknown relic rejected")
	s.take_relic(Relics.BLOOM)
	s.take_relic(Relics.IMPACT)
	_check(s.blossom_limit() == 5 and s.wall_bonus() == 2.0, "blossom and wall relics")
	s.take_relic(Relics.RALLY)
	s.receive_damage(20)
	_check(s.rally_left == 4.5 and is_equal_approx(s.recover_rally(90),20.0*0.9), "rally extension and recovery rate")
	s.hp = 40
	var base: float = s.weapon_damage(10,true)
	s.take_relic(Relics.RAGE)
	_check(is_equal_approx(s.weapon_damage(10,true),base*1.45), "rage scales low health criticals")
	s.take_relic(Relics.GUARD)
	s.take_relic(Relics.MIRROR)
	s.perfect_parry()
	_check(s.energy == 40 and s.hp == 46, "parry relics grant healing and double charge")
	s.take_relic(Relics.DANCE)
	s.take_relic(Relics.LIFE)
	s.activate_skill()
	s.on_kill()
	_check(is_equal_approx(s.skill_bonus,1.6) and s.hp == 38.5, "dance and life on kill")
	_check(s.relics.size() == 9 and Relics.draw(RandomNumberGenerator.new(),s.relics,true).is_empty(), "no owned relic re-offered")


func _round_trip() -> void:
	var meta := SaveManager.default_meta()
	meta.meta_upgrades.flask_limit = 3
	meta.meta_upgrades.starting_coins = 15
	var trip := Run.new()
	trip.start(-9223372036854775807,meta,Gen.LEGACY)
	var s := trip.state
	_check(s.coins == 15 and s.flasks_remaining == 3 and s.use_flask() == 0, "meta flask capacity and full health guard")
	s.receive_damage(67)
	_check(s.use_flask() == 40 and s.flasks_remaining == 2, "flask heals forty percent")
	s.equip_weapon(0,Weapons.BANE)
	s.equip_weapon(1,Weapons.SCYTHE)
	s.equip_gadget(0,Gadgets.LANTERN)
	s.take_relic(Relics.HASTE)
	s.activate_gadget(0)
	s.activate_gadget(1)
	s.activate_skill()
	s.perfect_parry()
	s.open_curse()
	s.on_kill()
	s.tick(0.625)
	s.dash_cd = 0.125
	s.shot_left = 0.25
	trip.visit().taken.append("site_0")
	trip.travel("r1")
	trip.position = Vector2(129.5, 151.25)
	trip.velocity = Vector2(-51,89.125)
	trip.air_jump_used = true
	trip.facing = -1
	trip.parries = 3
	trip.kills = 11
	trip.elapsed = 83.75
	var before := trip.serialize()
	_check(SaveManager.save_run(2,before) == OK and not SaveManager.has_run(1), "run is isolated to slot two")
	var loaded := Run.new()
	_check(loaded.restore(SaveManager.load_run(2)) and loaded.run_seed == trip.run_seed, "signed 64-bit seed survives JSON")
	_check(JSON.stringify(loaded.serialize(),"",true,true) == JSON.stringify(before,"",true,true), "every expedition field survives save and restore")
	var damaged := before.duplicate(true)
	damaged.room_map.r1.gates.clear()
	_check(not loaded.restore(damaged) and loaded.current == "r1", "inconsistent topology cannot mutate live state")
	damaged = before.duplicate(true)
	damaged.skills[1] = damaged.skills[0]
	_check(not Run.valid_data(damaged), "duplicate skills rejected")
	damaged = before.duplicate(true)
	damaged.timers.skill_left = -1.0
	_check(not Run.valid_data(damaged), "negative timers rejected")
	damaged = before.duplicate(true)
	damaged.progress.r0.cracks = 2
	_check(not Run.valid_data(damaged), "no breakable wall in the starting room")
	damaged = before.duplicate(true)
	damaged.progress.r1.taken.append("sold_staff_of_homa")
	_check(not Run.valid_data(damaged), "store receipts must belong to an actual shop")
	damaged = before.duplicate(true)
	damaged.progress.r1.drop_x = 170
	_check(not Run.valid_data(damaged), "an elite chest cannot spawn in bamboo")
	damaged = before.duplicate(true)
	damaged.position[1] = -5000
	_check(not Run.valid_data(damaged), "corrupt player coordinates above a room are rejected")
	trip.state.coins += 5
	_check(SaveManager.save_run(2,trip.serialize()) == OK, "second checkpoint rotates backup")
	var file := FileAccess.open(temp.path_join("slot_2_run.json"),FileAccess.WRITE)
	file.store_string("{")
	file.close()
	_check(loaded.restore(SaveManager.load_run(2)) and loaded.state.coins == before.coins, "corrupt expedition restored from backup")
	_check(SaveManager.settle(2,loaded,true) == OK and SaveManager.settle(2,loaded,true) == OK, "terminal settlement can be retried")
	var paid := SaveManager.load_meta(2)
	_check(not SaveManager.has_run(2) and paid.soul_crystals == 7 and paid.lifetime_stats.runs == 1 and paid.lifetime_stats.clears == 1, "settlement pays once and clears both files")
	SaveManager.save_run(2,loaded.serialize())
	_check(SaveManager.playable_run(2).is_empty() and not SaveManager.has_run(2), "crash between payout and checkpoint removal cannot resume a paid run")
