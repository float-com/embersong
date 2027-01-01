extends "res://tests/m2_suite.gd"
## M3.5 core contracts: 3 sub-biome art, scrolls, status synergies, reforge economy,
## spatial terrain generation and backward-compatible save migration.

const Math = preload("res://src/core/combat_math.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const BiomeArt = preload("res://src/art/biome_art.gd")
const GroundMist = preload("res://assets/shaders/ground_mist.gdshader")


func exercise() -> bool:
	_biomes_and_art()
	_scrolls_and_scaling()
	_status_and_synergies()
	_reforge_economy()
	_generator_craft()
	_save_and_audio()
	return true


func _biomes_and_art() -> void:
	var r := Gen.Room.new()
	for kind: String in [Gen.START, Gen.BAMBOO, Gen.BAMBOO_HALL, Gen.SHOP, Gen.BOSS_GATE]:
		r.kind = kind
		_check(r.sub_biome() == Gen.BIOME_OUTDOOR, "outdoor sub-biome " + kind)
	for kind: String in [Gen.AMBUSH, Gen.CURSED_CHEST, Gen.ELITE, Gen.SECRET, Gen.ALTAR]:
		r.kind = kind
		_check(r.sub_biome() == Gen.BIOME_INDOOR, "indoor sub-biome " + kind)
	for kind: String in [Gen.SHAFT, Gen.PAGODA_TOWER]:
		r.kind = kind
		_check(r.sub_biome() == Gen.BIOME_TOWER, "tower sub-biome " + kind)
	_check(GroundMist != null and GroundMist is Shader, "ground mist shader resource valid")
	var assets: Array[CanvasTexture] = [
		BiomeArt.crypt_wall(), BiomeArt.stone_pillar(), BiomeArt.timber_beam(),
		BiomeArt.lattice_window(), BiomeArt.wall_sconce(), BiomeArt.fg_bamboo(),
		BiomeArt.fg_eaves(), BiomeArt.terrace_cap(), BiomeArt.terrace_body(),
		BiomeArt.terrace_arch(), BiomeArt.slab(true), BiomeArt.slab(false),
		BiomeArt.chain_link(), BiomeArt.chain_anchor(), BiomeArt.weathered_stele(),
		BiomeArt.moss_clump(), BiomeArt.scroll_pedestal(false), BiomeArt.scroll_pedestal(true),
		BiomeArt.reforge_furnace(), BiomeArt.school_icon(0), BiomeArt.school_icon(1), BiomeArt.school_icon(2)
	]
	for idx: int in assets.size():
		var tex: CanvasTexture = assets[idx]
		var img: Image = tex.diffuse_texture.get_image()
		_check(tex.normal_texture != null and tex.normal_texture.get_size() == tex.get_size() and img.get_used_rect().get_area() > 20,
			"M3.5 biome/craft normal-mapped asset #%d" % idx)


func _scrolls_and_scaling() -> void:
	_check(is_equal_approx(Synergy.scroll_multiplier(1), 1.0), "scroll lv1 = 1.0x")
	_check(is_equal_approx(Synergy.scroll_multiplier(2), 1.15), "scroll lv2 = 1.15x")
	_check(is_equal_approx(Synergy.scroll_multiplier(5), pow(1.15, 4.0)), "scroll lv5 = 1.15^4")
	var st := State.new(100.0)
	_check(st.scrolls == [1, 1, 1], "default scrolls start at [1,1,1]")
	_check(is_equal_approx(st.weapon_scroll_scale(Weapons.MAIN_ID), 1.0), "default Homa scale 1.0")
	# Diminishing HP curve: Wangsheng > Crimson > Nether
	var c_hp1: float = Synergy.hp_gain(Synergy.CRIMSON, 2)
	var n_hp1: float = Synergy.hp_gain(Synergy.NETHER, 2)
	var w_hp1: float = Synergy.hp_gain(Synergy.WANGSHENG, 2)
	_check(w_hp1 > c_hp1 and c_hp1 > n_hp1 and n_hp1 > 0.0, "HP gain order Wangsheng > Crimson > Nether")
	_check(Synergy.hp_gain(Synergy.CRIMSON, 5) < c_hp1, "HP gain diminishes at higher scroll levels")
	# Taking a scroll raises max HP and heals by gained amount
	st.hp = 60.0
	var gained: float = st.take_scroll(Synergy.WANGSHENG)
	_check(is_equal_approx(gained, 28.0) and is_equal_approx(st.max_hp, 128.0) and is_equal_approx(st.hp, 88.0),
		"Wangsheng scroll raises max HP and heals equally")
	_check(is_equal_approx(st.weapon_scroll_scale(Weapons.SCYTHE), 1.15), "Scythe scales with Wangsheng scroll")
	_check(is_equal_approx(st.weapon_scroll_scale(Weapons.MAIN_ID), 1.0), "Homa unaffected by Wangsheng scroll")
	_check(is_equal_approx(st.ultimate_scroll_scale(), 1.15), "Ultimate uses highest scroll stat")
	# Dual-color weapons use higher of their two colors
	st.take_scroll(Synergy.NETHER)
	st.take_scroll(Synergy.NETHER)
	_check(st.scrolls[Synergy.NETHER] == 3 and st.scrolls[Synergy.CRIMSON] == 1, "Nether raised to 3 while Crimson stays 1")
	_check(is_equal_approx(st.weapon_scroll_scale(Weapons.BANE), pow(1.15, 2.0)), "Dual-color Dragon's Bane takes higher Nether stat")
	_check(is_equal_approx(st.weapon_scroll_scale(Weapons.BLADES), pow(1.15, 2.0)), "Dual-color Butterfly Blades takes higher Nether stat")
	_check(is_equal_approx(st.gadget_scroll_scale(Gadgets.LANTERN), pow(1.15, 2.0)), "Nether Lantern scales with Nether scroll")
	_check(is_equal_approx(st.gadget_scroll_scale(Gadgets.BOMB), 1.0), "Crimson Bomb unaffected by Nether scroll")


func _status_and_synergies() -> void:
	var st := Math.StatusState.new()
	_check(not st.oiled() and not st.burning() and not st.frosted() and is_equal_approx(st.speed_scale(), 1.0), "fresh StatusState clean")
	st.apply_oil()
	_check(st.oiled() and is_equal_approx(st.oil_left, Synergy.OIL_DURATION), "Oil lasts 6.0s")
	_check(st.try_ignite() and not st.oiled() and st.burning(), "Ignite consumes Oil and sets Burning")
	_check(not st.try_ignite(), "second ignite without Oil returns false")
	var ticks: int = 0
	for _i: int in 45:
		if st.tick(0.1) > 0.0:
			ticks += 1
	_check(ticks >= 5 and not st.burning(), "Burning ticks repeatedly across 4.5s and expires")
	st.apply_frost()
	_check(st.frosted() and is_equal_approx(st.speed_scale(), Synergy.FROST_SLOW), "Frost applies 40% slow (0.60x)")
	_check(st.consume_shatter() > 1.0 and not st.frosted(), "Shatter consumes Frost once")
	# All 5 bonus synergy multipliers
	_check(is_equal_approx(Synergy.synergy_multiplier([Synergy.VS_OIL], true, false, false, false, false, false), 1.60), "+60% vs Oil")
	_check(is_equal_approx(Synergy.synergy_multiplier([Synergy.VS_BURN], false, true, false, false, false, false), 1.60), "+60% vs Burn")
	_check(is_equal_approx(Synergy.synergy_multiplier([Synergy.VS_BLOSSOM], false, false, true, false, false, false), 1.50), "+50% vs Blossom")
	_check(is_equal_approx(Synergy.synergy_multiplier([Synergy.VS_FROST], false, false, false, true, false, false), 1.75), "+75% vs Frost")
	_check(is_equal_approx(Synergy.synergy_multiplier([Synergy.VS_FROST], false, false, false, false, true, false), 1.75), "+75% vs Stunned")
	_check(is_equal_approx(Synergy.synergy_multiplier([Synergy.VS_BEHIND], false, false, false, false, false, true), 1.50), "+50% vs Behind")
	_check(is_equal_approx(Synergy.synergy_multiplier([Synergy.VS_OIL, Synergy.VS_BLOSSOM], true, false, true, false, false, false), 2.40), "bonus synergies multiply cleanly")


func _reforge_economy() -> void:
	_check(Synergy.reforge_cost(0) == 25 and Synergy.reforge_cost(1) == 40 and Synergy.reforge_cost(4) == 85 and Synergy.reforge_cost(9) == 85,
		"reforge cost escalates 25 -> 40 -> 55 -> 70 -> 85 cap")
	var st := State.new()
	st.coins = 20
	_check(not st.reforge_weapon(0), "reforge fails without enough coins")
	st.coins = 200
	st.equip_weapon(0, Weapons.MAIN_ID, 2, Weapons.CRUEL, [Synergy.COAT_OIL, Synergy.VS_BURN])
	_check(st.reforge_weapon(0) and st.coins == 175 and st.reforge_count == 1, "first weapon reforge costs 25")
	_check(st.weapon_synergy_list(0).size() == 2 and Synergy.valid_synergies(st.weapon_synergy_list(0), 2), "+2 weapon keeps 2 valid synergies on reforge")
	_check(st.reforge_gadget(0) and st.coins == 135 and st.reforge_count == 2, "second reforge (gadget) costs 40")
	_check(st.gadget_synergy_list(0).size() == 1 and Synergy.valid_synergies(st.gadget_synergy_list(0), 2), "gadget gets 1 valid synergy on reforge")
	st.swap_hands()
	_check(st.weapon_synergy_list(1).size() == 2, "swap_hands preserves weapon synergies on correct slot")


func _generator_craft() -> void:
	var gen := Gen.new()
	var clone := Gen.new()
	var all_ok: bool = true
	var min_scrolls: int = 99
	var max_scrolls: int = 0
	var any_chains: bool = false
	var any_slabs: bool = false
	var any_terraces: bool = false
	var any_reforge: bool = false
	var any_synergies: bool = false
	for idx: int in 50:
		var s: int = 7726 + idx * 73
		gen.generate(s, Gen.M35)
		clone.generate(s, Gen.M35)
		var scrolls: int = 0
		var reforges: int = 0
		for area: Gen.Room in gen.rooms.values():
			all_ok = all_ok and Gen.valid_jumps(area)
			any_chains = any_chains or not area.chains.is_empty()
			any_slabs = any_slabs or not area.slabs.is_empty()
			any_terraces = any_terraces or not area.terraces.is_empty()
			for site: Gen.Site in area.sites:
				if site.kind in [&"scroll", &"scroll_dual"]:
					scrolls += 1
				elif site.kind == &"reforge":
					reforges += 1
					any_reforge = true
				if not site.synergies.is_empty():
					any_synergies = true
					all_ok = all_ok and Synergy.valid_synergies(site.synergies, 2)
		min_scrolls = mini(min_scrolls, scrolls)
		max_scrolls = maxi(max_scrolls, scrolls)
		all_ok = all_ok and scrolls >= 5 and scrolls <= 6 and reforges == 1 and gen.valid_graph() and gen.serialize() == clone.serialize()
	_check(all_ok, "50 seeds valid: 5-6 scrolls, 1 reforge, valid jumps, deterministic craft")
	_check(min_scrolls >= 5 and max_scrolls <= 6, "scroll count stays in 5..6 band (%d..%d)" % [min_scrolls, max_scrolls])
	_check(any_chains and any_slabs and any_terraces and any_reforge and any_synergies, "chains, slabs, terraces, reforge and synergies all generated")


func _save_and_audio() -> void:
	# 1. Legacy M2 save still migrates cleanly
	var old_raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/m2_run.json"))
	var migrated := Run.new()
	_check(migrated.restore(old_raw) and migrated.state.scrolls == [1, 1, 1] and migrated.state.reforge_count == 0,
		"M2 legacy save migrates cleanly with M3.5 defaults")
	# 2. M3.5 full state round-trips and catches tampering
	var trip := Run.new()
	trip.start(7726, {}, Gen.M35)
	trip.state.take_scroll(Synergy.CRIMSON)
	trip.state.take_scroll(Synergy.NETHER)
	trip.state.equip_weapon(0, Weapons.MAIN_ID, 2, Weapons.CRUEL, [Synergy.COAT_OIL, Synergy.VS_BURN])
	trip.state.equip_gadget(0, Gadgets.BOMB, [Synergy.INFLICT_FROST])
	trip.state.reforge_count = 3
	var hall_id: String = ""
	for id: String in trip.map.rooms:
		if not trip.map.rooms[id].slabs.is_empty():
			hall_id = id
			break
	_check(not hall_id.is_empty(), "found room with breakable floor slab")
	trip.visits[hall_id] = Run.Visit.new()
	trip.visits[hall_id].broken_slabs.append(0)
	var data: Dictionary = trip.serialize()
	var loaded := Run.new()
	_check(loaded.restore(data) and loaded.state.scrolls == [2, 2, 1] and loaded.state.reforge_count == 3,
		"M3.5 scrolls and reforge_count round-trip")
	_check(loaded.state.weapon_synergy_list(0) == [Synergy.COAT_OIL, Synergy.VS_BURN] and loaded.state.gadget_synergy_list(0) == [Synergy.INFLICT_FROST],
		"M3.5 weapon and gadget synergies round-trip")
	_check(loaded.visits[hall_id].broken_slabs == [0], "M3.5 broken_slabs round-trip")
	# Tamper rejections
	var bad_scroll := data.duplicate(true)
	bad_scroll.extras.scrolls = [0, 1, 1]
	_check(not Run.valid_data(bad_scroll), "reject scroll level below 1")
	var bad_syn := data.duplicate(true)
	bad_syn.extras.weapon_synergies = [["fake_affix"], []]
	_check(not Run.valid_data(bad_syn), "reject unknown synergy affix")
	var bad_slab := data.duplicate(true)
	bad_slab.progress[hall_id].broken_slabs = [99]
	_check(not Run.valid_data(bad_slab), "reject out-of-range broken_slabs index")
	# 3. Synthesize all 8 new M3.5 SFX cues
	var synth := SfxSynth
	for cue: StringName in [&"step_stone", &"step_wood", &"chain", &"slab_break", &"oil_ignite", &"frost_shatter", &"scroll", &"reforge"]:
		_check(synth.DUNGEON_CUES.has(cue), "SFX catalog contains " + String(cue))
		var wav: AudioStreamWAV = synth._synthesize(cue, synth.DUNGEON_CUES[cue], 7)
		_check(wav != null and wav.data.size() > 1000, "SFX synthesizes PCM audio for " + String(cue))
