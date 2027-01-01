extends "res://tests/m4d_mobile_ux_checks.gd"
## Armoury tests use on-disk run and meta JSON in the suite's temporary directory.
const Forge = preload("res://src/core/synergy_catalog.gd")
const Meta = preload("res://src/core/meta_upgrades.gd")
const BowArt = preload("res://src/art/armory_art.gd")
const BOLT := &"shadow_crossbow"
const BOW := &"plum_longbow"
const DART := &"crimson_kunai"
const SHIELD := &"iron_warden_shield"
const MIRROR := &"blossom_mirror"
const EXTRA: Array[StringName] = [BOLT, BOW, DART, SHIELD, MIRROR]


func exercise() -> bool:
	_check(Weapons.default_slots() == [Weapons.MAIN_ID, Weapons.OFF_ID], "classic slots remain unchanged")
	for id: StringName in EXTRA:
		var gear := Weapons.get_weapon(id)
		if not _check(gear != null, "catalog has " + String(id)):
			continue
		_check(gear.get("category") == (&"defense" if id in [SHIELD,MIRROR] else &"ranged"), "weapon class " + String(id))
		for rank: int in [1,2]:
			var trip := Run.new()
			trip.start(1273, SaveManager.load_meta(1))
			var st := trip.state
			st.coins = 300
			_check(st.equip_weapon(1, id, rank, Weapons.CRUEL), "equip ranked " + String(id))
			_check(st.reforge_weapon(1) and st.weapon_synergy_list(1).size() == rank, "reforge " + String(id))
			var snap := trip.serialize()
			_check(SaveManager.save_run(1, snap) == OK, "write " + String(id))
			var cold := Run.new()
			_check(cold.restore(SaveManager.load_run(1)) and cold.state.weapon_slots == st.weapon_slots
				and cold.state.weapon_mods[1] == Weapons.CRUEL and cold.state.weapon_ranks[1] == rank
				and cold.state.weapon_synergy_list(1) == st.weapon_synergy_list(1), "cold ranked " + String(id))
	var starter := SaveManager.load_meta(2)
	for id: StringName in [BOLT,SHIELD]:
		var pair: Array[StringName] = [Weapons.MAIN_ID, id]
		_check(SaveManager.save_hub_loadout(2, pair, StringName(starter.equipped_outfit), 0, false) == OK, "starter trial " + String(id))
		var trip := Run.new()
		trip.start(1878, SaveManager.load_meta(2))
		_check(trip.state.weapon_slots == pair, "hub carries trial into run")
	_check(not Meta.valid_hub_weapons([SHIELD,MIRROR],[SHIELD,MIRROR]), "hub rejects two non-attacking guards")
	var failed := SaveManager.load_meta(2).duplicate(true)
	failed.hub_weapons = ["staff_of_homa", "invalid_bow"]
	_check(SaveManager.save_meta(2,failed) != OK, "unknown permanent weapon rejected")
	_decks()
	await _rack()
	return true


func _decks() -> void:
	var first := {}
	var offered := {}
	var crates := {}
	for i: int in range(72):
		var trip := Run.new()
		trip.start(98312+i, SaveManager.load_meta(3))
		for area: Gen.Room in trip.map.rooms.values():
			for point: Gen.Site in area.sites:
				if point.kind == &"weapon" and area.kind == Gen.START:
					first[point.item] = true
				if point.kind == &"shop":
					offered[point.item] = true
				if point.rank > 0:
					crates[point.item] = true
		if i > 1: continue
		var fresh := trip.serialize()
		var bad := fresh.duplicate(true)
		bad.arsenal_version = 2
		_check(not Run.new().restore(bad), "unknown arsenal generation refused")
		bad.arsenal_version = 1
		bad.weapons = [String(SHIELD),String(MIRROR)]
		_check(not Run.new().restore(bad), "run rejects two shields")
		var legacy := Gen.new()
		legacy.generate(trip.run_seed, Gen.SEAMLESS_V4, false, false)
		fresh.erase("arsenal_version")
		fresh.room_map = legacy.serialize()
		var cold := Run.new()
		_check(cold.restore(fresh) and not cold.map.expanded_arsenal
			and Run._same_layout(fresh.room_map, cold.map.serialize()), "M4E layout four preserves original stock")
	for id: StringName in EXTRA:
		_check(first.has(id) and offered.has(id) and crates.has(id), "first table, shop and chest include " + String(id))


func _rack() -> void:
	var art := {}
	var hands := {}
	for id: StringName in Weapons.ALL:
		var w := Weapons.get_weapon(id)
		_check(w.category in [&"melee",&"ranged",&"defense"] and (w.guard!=null)==(id in Weapons.GUARDS), "explicit class " + String(id))
		if id not in EXTRA: continue
		var picture := (BowArt.icon(id).diffuse_texture as Texture2D).get_image()
		var held := (BowArt.weapon(id).diffuse_texture as Texture2D).get_image()
		_check(picture.get_used_rect().get_area() >= 500 and held.get_used_rect().get_area() >= 800, "visible art " + String(id))
		art[hash(picture.get_data())] = true
		hands[hash(held.get_data())] = true
	_check(art.size() == 5 and hands.size() == 5, "five distinct icons and held sprites")
	screen = SubViewport.new()
	screen.size = Vector2i(960,720)
	screen.world_2d = World2D.new()
	add_child(screen)
	var hub := Hub.new()
	hub.save_slot = 3
	screen.add_child(hub)
	await _ticks(3)
	hub._open_weapon_slot_picker(1)
	for id: StringName in [BOLT,SHIELD]:
		var idx := hub._rack_pool.find(id)
		_check(idx >= 0 and hub.menu.options[idx].enabled, "fresh file rack trial " + String(id))
		hub._on_menu_choice(idx)
		_check(hub.player.state.weapon_slots[1] == id and SaveManager.load_meta(3).hub_weapons[1] == id, "trial applied")
		hub._open_weapon_slot_picker(1)
	hub._on_menu_choice(hub._rack_pool.size())
	_check(hub._rack_pool == [BOW,DART,MIRROR] and not hub.menu.options[0].enabled, "preview locked gear")
	var meta := SaveManager.load_meta(3)
	for id: StringName in EXTRA: meta.unlocked_weapons.append(String(id))
	_check(SaveManager.save_meta(3,meta)==OK, "save all known weapons")
	hub.meta = meta
	for p: int in 3:
		hub._open_weapon_slot_picker(1,p)
		var all_inside := true
		for idx: int in hub.menu.options.size():
			all_inside = all_inside and hub.menu._panel().encloses(hub.menu._item_rect(idx))
		_check(all_inside, "rack page fits tablet")
		for id: StringName in hub._rack_pool.duplicate():
			if id not in EXTRA: continue
			hub._open_weapon_slot_picker(1,p)
			hub._on_menu_choice(hub._rack_pool.find(id))
			var cold := Run.new()
			cold.start(113, SaveManager.load_meta(3))
			_check(cold.state.weapon_slots[1] == id, "hub saves to next run " + String(id))
	hub.free()
	SfxSynth.stop_bgm()
	await _ticks(4)
