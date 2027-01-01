extends RefCounted
## Data-only expedition. This owns the shared hero state, the immutable layout,
## Heat rules, mid-Boss checkpoint snapshot, and per-room changes.
## Scene nodes never enter a save file.

const Generator = preload("res://src/core/dungeon_generator.gd")
const State = preload("res://src/core/run_state.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const Combat = preload("res://src/core/combat_snapshot.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const C = preload("res://src/core/combat_constants.gd")
const IN_RUN_ACHIEVEMENTS: Array[StringName] = [
	Achievements.FIRST_HOMA, Achievements.FIRST_PARRY, Achievements.FIRST_SEAL,
	Achievements.DEFEAT_GOLEM, Achievements.CONQUER_CURSE, Achievements.EDGE_OF_DEATH,
	Achievements.GOLDEN_SHIELD_5, Achievements.HALF_OFF_COFFIN, Achievements.WALL_GHOST_10,
	Achievements.DESPERATE_SOOTHER,
]
const MODE: String = "wuwang"
const LEGACY_V2: int = 2
const VERSION: int = 3
const BREAK_HITS: int = 2
const BOSS_ARENA_WIDTH: int = 880
const MAX_SAFE_COUNTER: float = 2147483647.0
const BOSS_MOVES: Array[String] = [
	"idle", "iai_triple", "leap_wisps", "wall_charge",
	"teleport_backstab", "flame_pillars", "kneel", "phase2_shift", "dissolve"
]
const PENDING_STATES: Array[String] = ["", "victory", "defeat"]
const HERO_TIMERS: Array[String] = ["energy", "rally", "rally_left", "skill_left", "skill_cd",
	"skill_bonus", "dash_cd", "parry_cd", "parry_crit_left", "lantern_left", "shot_left"]
const FOE_VALUES: Array[String] = ["hp", "stun", "marks", "burn", "pulse", "poise", "cooldown", "windup",
	"lunge", "push", "wall_damage", "turn_delay", "clock"]


class Visit extends RefCounted:
	var taken: Array[String] = []
	var foes: Array[Dictionary] = []
	var cracks: int = 0
	var drop_x: int = 0
	var drop_positions: Array[int] = []
	var shop_reroll_count: int = 0
	var wave: int = 0
	var wave_left: float = 0.0
	var hazard_clock: float = 0.0
	var drops: Array[Dictionary] = []
	var trails: Array[Dictionary] = []
	var broken_slabs: Array[int] = []

	func serialize() -> Dictionary:
		var out: Dictionary = {"taken": taken.duplicate(), "foes": foes.duplicate(true), "cracks": cracks, "drop_x": drop_x,
			"wave": wave, "wave_left": wave_left, "hazard_clock": hazard_clock,
			"drops": drops.duplicate(true), "trails": trails.duplicate(true)}
		if not broken_slabs.is_empty():
			out["broken_slabs"] = broken_slabs.duplicate()
		if not drop_positions.is_empty():
			out["drop_positions"] = drop_positions.duplicate()
		if shop_reroll_count > 0:
			out["shop_reroll_count"] = shop_reroll_count
		return out

	func broken() -> bool:
		return cracks >= BREAK_HITS


var map := Generator.new()
var state := State.new()
var expedition_version: int = VERSION
var run_seed: int
var run_id: String
var current: String
var visits: Dictionary[String, Visit] = {}
var combat: Dictionary = {}
var position := Vector2(116, 239)
var velocity := Vector2.ZERO
var facing: float = 1.0
var invulnerable: float = 0.0
var air_jumps_used: int = 0
# Old callers can still prepare a checkpoint with one spent air jump.
var air_jump_used: bool:
	get: return air_jumps_used > 0
	set(used): air_jumps_used = 1 if used else 0
var elapsed: float = 0.0
var kills: int = 0
var parries: int = 0
var arrival: float = -1.0
var elite_crystals: int = 0
var bonus_crystals: int = 0
var defeated: Array[int] = []
var poems: Array[String] = []

# M3B v3 expedition fields (Boss Arena, Heat 0..2, Shop Rerolls, Run Achievement Trackers)
var heat: int = 0
var stage: String = "dungeon"
var boss_snapshot: Dictionary = {}
var boss_defeated: bool = false
var boss_hit_taken: bool = false
var boss_parry_breaks: int = 0
var pending_settlement: String = ""
var parry_streak: int = 0
var wall_slams: int = 0
var coupon_window: float = 0.0
var shop_rerolls_left: int = 0
var starting_coins_granted: int = 0
var retained_fraction: float = 0.0
var homa_tempered: bool = false
var earned_achievements: Array[String] = []
var has_persisted_checkpoint: bool = false


func start(value: int, meta: Dictionary, layout: int = Generator.CURRENT, run_heat: int = 0, version: int = VERSION) -> void:
	expedition_version = clampi(version, 1, VERSION)
	run_seed = value
	run_id = "%d-%d-%d" % [run_seed, int(Time.get_unix_time_from_system() * 1000000.0), Time.get_ticks_usec()]
	map.generate(run_seed, layout)
	visits.clear()
	combat = {}
	current = Generator.ENTRY
	visits[current] = Visit.new()
	state = State.new()
	state.proc_roll = posmod(run_seed, 2147483646) + 1
	_restore_extras({})
	var upgrades: Dictionary = meta.get("meta_upgrades", {})
	state.flask_limit = clampi(int(upgrades.get("flask_limit", 1)), 1, 4)
	state.flasks_remaining = state.flask_limit
	state.coins = int(upgrades.get("starting_coins", 0))
	starting_coins_granted = state.coins
	retained_fraction = clampf(float(upgrades.get("retained_coin_fraction", 0.0)), 0.0, 0.40)
	shop_rerolls_left = clampi(int(upgrades.get("shop_rerolls", 0)), 0, 2)
	heat = clampi(run_heat, 0, MetaUpgrades.MAX_HEAT) if expedition_version >= 3 else 0
	stage = "dungeon"
	boss_snapshot = {}
	boss_defeated = false
	boss_hit_taken = false
	boss_parry_breaks = 0
	pending_settlement = ""
	parry_streak = 0
	wall_slams = 0
	coupon_window = 0.0
	homa_tempered = false
	earned_achievements.clear()
	has_persisted_checkpoint = false
	if expedition_version >= 3:
		state.outfit_id = MetaUpgrades.formal_outfit_for_meta(meta)
		_apply_hub_loadout(meta)
	else:
		state.outfit_id = Outfits.get_outfit(StringName(meta.get("equipped_outfit", ""))).id
	position = Vector2(116, 239)
	velocity = Vector2.ZERO
	facing = 1.0
	invulnerable = 0.0
	air_jump_used = false
	elapsed = 0.0
	kills = 0
	parries = 0


func _apply_hub_loadout(meta: Dictionary) -> void:
	var unlocked: Array = meta.get("unlocked_weapons", [String(Weapons.MAIN_ID), String(Weapons.OFF_ID)])
	var upgrades: Dictionary = meta.get("meta_upgrades", {})
	var chosen: Array[StringName] = Weapons.default_slots()
	var hub_w: Variant = meta.get("hub_weapons")
	if hub_w is Array and MetaUpgrades.valid_hub_weapons(hub_w as Array, unlocked):
		chosen = [StringName((hub_w as Array)[0]), StringName((hub_w as Array)[1])]
	if bool(upgrades.get("random_starting_weapon", false)):
		# Preserve player's chosen slot 2 (supporting dual-main no-umbrella builds!)
		# and roll slot 1 from unlocked main weapons excluding slot 2 to prevent duplicates.
		var second: StringName = chosen[1]
		var pool: Array[StringName] = []
		var owned_mains: Array[StringName] = []
		for w: StringName in Weapons.OFFENSE:
			if unlocked.has(String(w)):
				owned_mains.append(w)
				if w != second:
					pool.append(w)
		var rr := RandomNumberGenerator.new()
		rr.seed = (run_seed * 6364136223846793005 + 1442695040888963407) ^ 0x5EED101
		if not pool.is_empty():
			var pick: StringName = pool[rr.randi_range(0, pool.size() - 1)]
			chosen = [pick, second]
		elif not owned_mains.is_empty():
			var pick: StringName = owned_mains[rr.randi_range(0, owned_mains.size() - 1)]
			var fallback_second: StringName = Weapons.OFF_ID if unlocked.has(String(Weapons.OFF_ID)) else second
			if fallback_second == pick:
				fallback_second = Weapons.OFF_ID
			chosen = [pick, fallback_second]
	state.weapon_slots = chosen
	state.drawn_slot = 0 if chosen[0] in Weapons.OFFENSE else 1
	# Homa Temper: deterministic roll from run_seed (never re-rolled on reload, never buffs Umbrella).
	var chance: float = MetaUpgrades.temper_chance(meta)
	if chance > 0.0:
		var tr := RandomNumberGenerator.new()
		tr.seed = (run_seed ^ 0x7E49E21) if run_seed != 0 else 772613
		if chance >= 0.999 or tr.randf() < chance:
			var main_slot: int = 0 if state.weapon_slots[0] in Weapons.OFFENSE else (1 if state.weapon_slots[1] in Weapons.OFFENSE else -1)
			if main_slot >= 0:
				var wid: StringName = state.weapon_slots[main_slot]
				var affix: StringName = Weapons.AFFIXES[tr.randi_range(0, Weapons.AFFIXES.size() - 1)]
				if Weapons.valid_roll(wid, 1, affix):
					state.weapon_ranks[main_slot] = 1
					state.weapon_mods[main_slot] = affix
					homa_tempered = true


func effective_spawns(area: Generator.Room) -> Array[Vector3i]:
	if expedition_version >= 3 and heat >= 2 and area.kind == Generator.ELITE and area.spawns.size() == 1:
		var mid: int = area.width / 2
		var left_x: int = clampi(mid - 140, 140, area.walk_end() - 220)
		var right_x: int = clampi(mid + 140, left_x + 160, area.walk_end() - 100)
		return [
			Vector3i(left_x, Generator.FLOOR_Y - 1, Generator.GOLEM),
			Vector3i(right_x, Generator.FLOOR_Y - 1, Generator.GOLEM),
		]
	return area.spawns


func uses_boss_arena() -> bool:
	return expedition_version >= 3


func room() -> Generator.Room:
	return map.rooms[current]


func visit() -> Visit:
	return visits[current]


func can_travel(dest: String) -> bool:
	if stage != "dungeon":
		return false
	if not room().gates.has(dest) or (dest == room().hidden_exit and not visit().broken()):
		return false
	if room().kind == Generator.AMBUSH and not cleared(current):
		return false
	return state.hp > 0.0


func travel(dest: String) -> bool:
	if not can_travel(dest):
		return false
	var from: String = current
	current = dest
	combat = {}
	parry_streak = 0
	if not visits.has(current):
		visits[current] = Visit.new()
		if not effective_spawns(room()).is_empty() and state.relics.has(Relics.PAPER):
			state.paper_ready = true
		if current == map.gate_id:
			arrival = elapsed
	var entry: Vector2i = room().gates[from]
	position = Vector2(entry) - Vector2(0, 1)
	facing = 1.0 if entry.x < room().width * 0.5 else -1.0
	velocity = Vector2.ZERO
	air_jump_used = false
	invulnerable = maxf(invulnerable, 0.38)
	return true


func enter_boss_arena() -> bool:
	if not uses_boss_arena() or room().kind != Generator.BOSS_GATE or state.hp <= 0.0:
		return false
	stage = "boss_arena"
	combat = {}
	boss_snapshot = {}
	boss_defeated = false
	boss_hit_taken = false
	boss_parry_breaks = 0
	parry_streak = 0
	position = Vector2(180.0, float(Generator.FLOOR_Y) - 1.0)
	velocity = Vector2.ZERO
	facing = 1.0
	air_jump_used = false
	invulnerable = maxf(invulnerable, 0.45)
	if state.relics.has(Relics.PAPER):
		state.paper_ready = true
	return true


func cleared(id: String) -> bool:
	if not visits.has(id) or not map.rooms.has(id):
		return false
	var progress := visits[id]
	var expected_count: int = effective_spawns(map.rooms[id]).size()
	if progress.foes.size() != expected_count:
		return false
	for foe: Dictionary in progress.foes:
		if foe.hp > 0.0:
			return false
	return true


func count_kill(kind: int) -> void:
	kills += 1
	if kind >= 1 and kind <= defeated.size():
		defeated[kind - 1] += 1


func record_achievement(id: StringName) -> void:
	if expedition_version < 3 or id not in IN_RUN_ACHIEVEMENTS:
		return
	var key: String = String(id)
	if not earned_achievements.has(key):
		earned_achievements.append(key)


func speed_open() -> bool:
	return arrival >= 0.0 and arrival <= C.SPEED_TARGET


func chain_open() -> bool:
	return state.best_streak >= C.CHAIN_TARGET


func rating() -> String:
	if speed_open() and chain_open():
		return "S"
	return "A" if speed_open() or chain_open() else "B"


func grant_vault(key: StringName, chosen: StringName = &"") -> bool:
	# The equipment claim has its own receipt. Declining a comparison never
	# consumes the weapon and reopening it never awards the supplies twice.
	if room().kind != Generator.BOSS_GATE or not map.layout >= Generator.M3A or String(key) in visit().taken:
		return false
	var reward: int
	if key == &"vault_speed" and speed_open():
		reward = 15
		state.heal(state.max_hp)
		state.rally = 0.0
		state.rally_left = 0.0
	elif key == &"vault_chain" and chain_open() and chosen in room().offerings and state.take_relic(chosen):
		reward = 20
	else:
		return false
	visit().taken.append(String(key))
	bonus_crystals += reward
	state.crystals += reward
	return true


func base_crystals() -> int:
	return state.crystals - bonus_crystals - elite_crystals


func _extras() -> Dictionary:
	var out: Dictionary = {
		"arrival": arrival, "elite": elite_crystals, "bonus": bonus_crystals,
		"poems": poems.duplicate(), "defeated": defeated.duplicate(), "air_jumps_used": air_jumps_used,
		"ranks": state.weapon_ranks.duplicate(), "affixes": _strings(state.weapon_mods),
		"streak": state.streak, "best": state.best_streak, "stream": state.proc_roll,
		"armor": state.armor_left, "coupon": state.coupon_used, "paper": state.paper_ready
	}
	if map.layout >= Generator.M35 or map.craft_v2:
		out["weapon_synergies"] = [_strings(state.weapon_synergy_list(0)), _strings(state.weapon_synergy_list(1))]
		out["gadget_synergies"] = [_strings(state.gadget_synergy_list(0)), _strings(state.gadget_synergy_list(1))]
		out["scrolls"] = state.scrolls.duplicate()
		out["reforge_count"] = state.reforge_count
	if expedition_version >= 3:
		out["heat"] = heat
		out["stage"] = stage
		out["boss"] = boss_snapshot.duplicate(true)
		out["boss_defeated"] = boss_defeated
		out["boss_hit_taken"] = boss_hit_taken
		out["boss_parry_breaks"] = boss_parry_breaks
		out["pending_settlement"] = pending_settlement
		out["parry_streak"] = parry_streak
		out["wall_slams"] = wall_slams
		out["coupon_window"] = coupon_window
		out["shop_rerolls_left"] = shop_rerolls_left
		out["starting_coins_granted"] = starting_coins_granted
		out["retained_fraction"] = retained_fraction
		out["homa_tempered"] = homa_tempered
		if not earned_achievements.is_empty():
			out["earned_achievements"] = earned_achievements.duplicate()
	return out


func _restore_extras(extra: Dictionary) -> void:
	arrival = float(extra.get("arrival", -1.0))
	elite_crystals = int(extra.get("elite", 0))
	bonus_crystals = int(extra.get("bonus", 0))
	poems.assign(extra.get("poems", []))
	defeated.assign(extra.get("defeated", []))
	while defeated.size() < Generator.MONSTERS.size():
		defeated.append(0)
	state.scrolls.assign([1, 1, 1])
	state.weapon_synergies = [[], []]
	state.gadget_synergies = [[], []]
	state.reforge_count = 0
	heat = 0
	stage = "dungeon"
	boss_snapshot = {}
	boss_defeated = false
	boss_hit_taken = false
	boss_parry_breaks = 0
	pending_settlement = ""
	parry_streak = 0
	wall_slams = 0
	coupon_window = 0.0
	shop_rerolls_left = 0
	starting_coins_granted = 0
	retained_fraction = 0.0
	homa_tempered = false
	earned_achievements.clear()
	if extra.is_empty():
		for id: String in visits:
			for index: int in visits[id].foes.size():
				if visits[id].foes[index].hp == 0 and index < map.rooms[id].spawns.size():
					defeated[map.rooms[id].spawns[index].z - 1] += 1
		elite_crystals = mini(state.crystals, defeated[Generator.GOLEM - 1] * 6)
		return
	state.weapon_ranks.assign(extra.ranks)
	state.weapon_mods.assign(extra.affixes)
	if extra.has("scrolls"):
		state.scrolls.assign([int(extra.scrolls[0]), int(extra.scrolls[1]), int(extra.scrolls[2])])
	if extra.has("weapon_synergies"):
		for slot: int in 2:
			var w_syns: Array[StringName] = State._synergy_list(extra.weapon_synergies[slot])
			state.weapon_synergies[slot] = Synergy.normalize_legacy_synergies(state.weapon_slots[slot], w_syns)
	if extra.has("gadget_synergies"):
		for slot: int in 2:
			var g_syns: Array[StringName] = State._synergy_list(extra.gadget_synergies[slot])
			state.gadget_synergies[slot] = Synergy.normalize_legacy_synergies(state.gadget_slots[slot], g_syns)
	state.reforge_count = int(extra.get("reforge_count", 0))
	state.streak = int(extra.streak)
	state.best_streak = int(extra.best)
	state.proc_roll = int(extra.stream)
	state.armor_left = float(extra.armor)
	state.coupon_used = extra.coupon
	state.paper_ready = extra.paper
	if expedition_version >= 3 and extra.has("heat"):
		heat = clampi(int(extra.heat), 0, MetaUpgrades.MAX_HEAT)
		stage = String(extra.get("stage", "dungeon"))
		var b_raw: Variant = extra.get("boss", {})
		boss_snapshot = (b_raw as Dictionary).duplicate(true) if b_raw is Dictionary else {}
		boss_defeated = bool(extra.get("boss_defeated", false))
		boss_hit_taken = bool(extra.get("boss_hit_taken", false))
		boss_parry_breaks = int(extra.get("boss_parry_breaks", 0))
		pending_settlement = String(extra.get("pending_settlement", ""))
		parry_streak = int(extra.get("parry_streak", 0))
		wall_slams = int(extra.get("wall_slams", 0))
		coupon_window = float(extra.get("coupon_window", 0.0))
		shop_rerolls_left = int(extra.get("shop_rerolls_left", 0))
		starting_coins_granted = int(extra.get("starting_coins_granted", 0))
		retained_fraction = float(extra.get("retained_fraction", 0.0))
		homa_tempered = bool(extra.get("homa_tempered", false))
		if extra.has("earned_achievements"):
			for raw_ach: Variant in extra.earned_achievements:
				earned_achievements.append(String(raw_ach))


func serialize() -> Dictionary:
	var stats: Dictionary = {}
	for key: String in HERO_TIMERS:
		stats[key] = state.get(key)
	var progress: Dictionary = {}
	for id: String in visits:
		progress[id] = visits[id].serialize()
	var out: Dictionary = {
		"schema_version": 1, "mode": MODE, "expedition_version": expedition_version, "run_id": run_id, "seed": str(run_seed),
		"room_id": current, "room_map": map.serialize(), "explored_rooms": visits.keys(), "progress": progress,
		"hp": state.hp, "max_hp": state.max_hp, "flasks_remaining": state.flasks_remaining, "flask_limit": state.flask_limit,
		"weapons": _strings(state.weapon_slots), "drawn_slot": state.drawn_slot,
		"skills": _strings(state.gadget_slots), "cooldowns": state.gadget_cds.duplicate(), "relics": _strings(state.relics),
		"coins": state.coins, "soul_crystals": state.crystals, "curse": state.curse, "outfit": String(state.outfit_id),
		"elapsed_seconds": elapsed, "kills": kills, "parries": parries, "timers": stats,
		"position": [position.x, position.y], "velocity": [velocity.x, velocity.y],
		"facing": facing, "invulnerable": invulnerable, "air_jump_used": air_jump_used,
		"combat": combat.duplicate(true)
	}
	if expedition_version >= LEGACY_V2:
		out["layout_version"] = map.layout
		if map.expanded_arsenal:
			out["arsenal_version"] = 1
		out["extras"] = _extras()
	return out


static func _is_m35_v2_layout(data: Dictionary) -> bool:
	if int(data.get("layout_version", Generator.LEGACY)) != Generator.M3A:
		return false
	var rmap: Variant = data.get("room_map")
	if not rmap is Dictionary or not (rmap as Dictionary).has(Generator.ENTRY):
		return false
	var entry: Variant = (rmap as Dictionary)[Generator.ENTRY]
	return entry is Dictionary and (entry as Dictionary).has("biome")


func restore(data: Dictionary) -> bool:
	if not valid_data(data):
		return false
	expedition_version = maxi(LEGACY_V2, int(data.expedition_version))
	run_seed = String(data.seed).to_int()
	run_id = data.run_id
	var lv: int = int(data.get("layout_version", Generator.LEGACY))
	map.generate(run_seed, lv, _is_m35_v2_layout(data), data.has("arsenal_version"))
	current = data.room_id
	visits.clear()
	for id: String in data.explored_rooms:
		var record: Dictionary = data.progress[id]
		var progress := Visit.new()
		progress.taken.assign(record.taken)
		for snapshot: Dictionary in record.foes:
			var foe := snapshot.duplicate(true)
			foe.marks = int(foe.marks)
			if foe.has("ward"):
				foe.ward = int(foe.ward)
			progress.foes.append(foe)
		progress.cracks = int(record.cracks)
		progress.drop_x = int(record.drop_x)
		progress.drop_positions.clear()
		for dx: Variant in record.get("drop_positions", []):
			progress.drop_positions.append(int(dx))
		progress.shop_reroll_count = int(record.get("shop_reroll_count", 0))
		progress.wave = int(record.get("wave", 0))
		progress.wave_left = float(record.get("wave_left", 0))
		progress.hazard_clock = float(record.get("hazard_clock", 0))
		progress.drops.assign(record.get("drops", []).duplicate(true))
		progress.trails.assign(record.get("trails", []).duplicate(true))
		progress.broken_slabs.clear()
		for slab_idx: Variant in record.get("broken_slabs", []):
			progress.broken_slabs.append(int(slab_idx))
		for drop: Dictionary in progress.drops:
			drop.value = int(drop.value)
			drop.bounces = int(drop.bounces)
		visits[id] = progress
	state = State.new(float(data.max_hp))
	state.hp = float(data.hp)
	state.flasks_remaining = int(data.flasks_remaining)
	state.flask_limit = int(data.flask_limit)
	state.weapon_slots = Weapons.restore_slots(data.weapons)
	state.drawn_slot = int(data.drawn_slot)
	state.gadget_slots.assign(data.skills)
	state.gadget_cds.assign(data.cooldowns)
	state.relics.assign(data.relics)
	state.coins = int(data.coins)
	state.crystals = int(data.soul_crystals)
	state.curse = int(data.curse)
	state.outfit_id = StringName(data.outfit)
	for key: String in HERO_TIMERS:
		state.set(key, float(data.timers[key]))
	elapsed = float(data.elapsed_seconds)
	kills = int(data.kills)
	parries = int(data.parries)
	position = Vector2(data.position[0], data.position[1])
	velocity = Vector2(data.velocity[0], data.velocity[1])
	facing = float(data.facing)
	invulnerable = float(data.invulnerable)
	air_jumps_used = int(data.get("extras", {}).get("air_jumps_used", int(data.air_jump_used)))
	_restore_extras(data.get("extras", {}))
	combat = Combat.restore(data.get("combat", {}))
	return true


static func _strings(ids: Array[StringName]) -> Array[String]:
	var result: Array[String] = []
	for id: StringName in ids:
		result.append(String(id))
	return result


static func valid_data(data: Dictionary) -> bool:
	var exp_ver: Variant = data.get("expedition_version")
	if data.get("mode") != MODE or not _counter(exp_ver) or int(exp_ver) not in [1, LEGACY_V2, VERSION] or data.get("schema_version") != 1:
		return false
	var ev: int = int(exp_ver)
	if ev == 1:
		if data.has("extras") or data.has("layout_version"):
			return false
	elif not _counter(data.get("layout_version")) or int(data.get("layout_version")) not in [Generator.LEGACY, Generator.M3A, Generator.M35, Generator.CURRENT]:
		return false
	if not data.get("seed") is String or not data.seed.is_valid_int() or str(String(data.seed).to_int()) != data.seed:
		return false
	if not data.get("run_id") is String or data.run_id.is_empty() or not data.get("room_id") is String:
		return false
	if not data.get("room_map") is Dictionary or not data.get("progress") is Dictionary or not data.get("timers") is Dictionary:
		return false
	if not _strings_unique(data.get("explored_rooms")) or not data.explored_rooms.has(data.room_id) or not data.explored_rooms.has(Generator.ENTRY):
		return false
	if not _strings_unique(data.get("skills")) or not _strings_unique(data.get("weapons")) or not _strings_unique(data.get("relics")):
		return false
	if data.weapons.size() != 2 or data.skills.size() != 2 or not _pair(data.get("cooldowns")):
		return false
	for i: int in 2:
		if Weapons.get_weapon(data.weapons[i]) == null or not Gadgets.ALL.has(data.skills[i]) or data.cooldowns[i] < 0.0:
			return false
	if StringName(data.weapons[0]) in Weapons.GUARDS and StringName(data.weapons[1]) in Weapons.GUARDS:
		return false
	for id: String in data.relics:
		if not Relics.IDS.has(id):
			return false
	for key: String in ["flask_limit", "flasks_remaining", "curse", "coins", "soul_crystals", "drawn_slot", "kills", "parries"]:
		if not _counter(data.get(key)):
			return false
	if data.flask_limit < 1 or data.flask_limit > 4 or data.flasks_remaining > data.flask_limit or data.curse > State.CURSE_KILLS or data.drawn_slot > 1:
		return false
	for key: String in ["hp", "max_hp", "elapsed_seconds", "invulnerable"]:
		if not _number(data.get(key)) or data[key] < 0.0:
			return false
	if float(data.max_hp) <= 0.0:
		return false
	var pending_state: String = ""
	if ev >= 3 and data.get("extras") is Dictionary:
		var ps_raw: Variant = (data.extras as Dictionary).get("pending_settlement", "")
		if not ps_raw is String or String(ps_raw) not in PENDING_STATES:
			return false
		pending_state = String(ps_raw)
	if pending_state == "defeat":
		if float(data.hp) != 0.0:
			return false
	elif float(data.hp) <= 0.0:
		return false
	if data.hp < 0.0 or data.hp > data.max_hp or not Outfits.valid_id_string(data.get("outfit")):
		return false
	if not _pair(data.get("position")) or not _pair(data.get("velocity")) or not data.get("air_jump_used") is bool:
		return false
	if data.get("facing") not in [-1.0, 1.0] or data.position[0] < 16:
		return false
	for key: String in HERO_TIMERS:
		if not _number(data.timers.get(key)) or data.timers[key] < 0.0:
			return false
	if data.timers.energy > 100.0 or data.timers.lantern_left > Gadgets.LANTERN_DURATION or data.timers.skill_bonus > 4.0:
		return false
	var expected := Generator.new()
	var lv: int = int(data.get("layout_version", Generator.LEGACY))
	var legacy_m35: bool = _is_m35_v2_layout(data)
	if data.has("arsenal_version") and (lv != Generator.SEAMLESS_V4 or not _counter(data.arsenal_version) or data.arsenal_version != 1):
		return false
	expected.generate(String(data.seed).to_int(), lv, legacy_m35, data.has("arsenal_version"))
	if not _same_layout(expected.serialize(), data.room_map) or data.progress.size() != data.explored_rooms.size():
		return false
	var run_heat: int = 0
	var run_stage: String = "dungeon"
	if ev >= LEGACY_V2:
		if not _valid_extras(data, expected, ev):
			return false
		if ev >= 3:
			run_heat = int(data.extras.heat)
			run_stage = String(data.extras.stage)
	var seed_int: int = String(data.seed).to_int()
	for id: String in data.explored_rooms:
		if not expected.rooms.has(id) or not _valid_visit(data.progress.get(id), expected.rooms[id], ev, run_heat, seed_int):
			return false
	var room_data: Generator.Room = expected.rooms[data.room_id]
	var progress: Dictionary = data.progress[data.room_id]
	if run_stage == "boss_arena":
		if room_data.kind != Generator.BOSS_GATE:
			return false
		if data.position[0] > BOSS_ARENA_WIDTH - 16 or data.position[1] < -200 or data.position[1] > Generator.FLOOR_Y + 2 or absf(data.velocity[0]) > 10000 or absf(data.velocity[1]) > 10000:
			return false
	else:
		if data.position[0] > room_data.width - 16 or data.position[1] < room_data.top() - 640 or data.position[1] > room_data.bottom_floor() + 1 or absf(data.velocity[0]) > 10000 or absf(data.velocity[1]) > 10000:
			return false
		if data.position[1] > Generator.FLOOR_Y + 4:
			if not room_data.has_sunken():
				return false
			var broken_list: Array = progress.get("broken_slabs", [])
			if broken_list.is_empty():
				return false
			var in_any_crypt: bool = false
			for c: Rect2i in room_data.crypts:
				if data.position[0] >= c.position.x and data.position[0] <= c.end.x and data.position[1] <= c.end.y + 1:
					in_any_crypt = true
					break
			if not in_any_crypt:
				return false
		if not room_data.hidden_exit.is_empty() and progress.cracks < BREAK_HITS and data.position[0] >= room_data.wall_x():
			return false
	var equipped: int = int(data.drawn_slot)
	if StringName(data.weapons[equipped]) in Weapons.GUARDS:
		equipped = 1 - equipped
	var foe_count: int = 1 if run_stage == "boss_arena" else progress.foes.size()
	if not Combat.valid(data.get("combat", {}), data.weapons[equipped], foe_count):
		return false
	for shot: Dictionary in data.get("combat",{}).get("shots",[]):
		if shot.kind=="rock":
			if run_stage!="dungeon" or int(shot.owner)>=room_data.spawns.size() or room_data.spawns[int(shot.owner)].z!=Generator.STONE_SLINGER:
				return false
	return true


static func _valid_boss_snapshot(raw: Variant, boss_defeated_flag: bool, pending: String, run_stage: String, has_combat: bool, expected_parry_breaks: int = 0) -> bool:
	if not raw is Dictionary:
		return false
	var b: Dictionary = raw
	if b.is_empty():
		# Dungeon saves MUST have an empty boss snapshot.
		# In boss_arena, empty boss snapshot is ONLY legal on fresh gate entry
		# (pending == "", boss_defeated == false, and empty combat snapshot).
		if boss_defeated_flag or not pending.is_empty() or (run_stage == "boss_arena" and has_combat):
			return false
		return true
	if run_stage != "boss_arena":
		return false
	for k: String in ["hp", "max_hp", "poise", "max_poise", "move_timer", "cooldown", "kneel_left", "invuln_left", "clock"]:
		if not _number(b.get(k)) or float(b[k]) < 0.0:
			return false
	for opt_k: String in ["windup", "lunge", "poise_idle", "teleport_x", "burn", "pulse", "oil", "ignite", "ignite_tick", "frost", "exposed"]:
		if b.has(opt_k) and (not _number(b.get(opt_k)) or float(b[opt_k]) < 0.0):
			return false
	if b.has("teleport_x") and float(b.teleport_x) > float(BOSS_ARENA_WIDTH):
		return false
	if b.has("slash_hit_done") and not b.slash_hit_done is bool:
		return false
	if b.has("last_move"):
		if not b.last_move is String or (not String(b.last_move).is_empty() and String(b.last_move) not in BOSS_MOVES):
			return false
	# Relics.BLOOM raises max Blossom stacks to 5 (matching _valid_visit foe.marks <= 5).
	if b.has("marks") and (not _counter(b.get("marks")) or int(b.marks) > 5):
		return false
	if b.has("parry_breaks"):
		if not _counter(b.get("parry_breaks")) or float(b.parry_breaks) != float(expected_parry_breaks) or int(b.parry_breaks) != expected_parry_breaks:
			return false
	elif expected_parry_breaks > 0:
		return false
	if float(b.max_hp) <= 0.0 or float(b.hp) > float(b.max_hp) + 0.01:
		return false
	if float(b.max_poise) <= 0.0 or float(b.poise) > float(b.max_poise) + 0.01:
		return false
	if not _counter(b.get("phase")) or int(b.phase) not in [1, 2]:
		return false
	if not _pair(b.get("position")) or not _pair(b.get("velocity")) or not _pair(b.get("aim")):
		return false
	if float(b.position[0]) < 0.0 or float(b.position[0]) > float(BOSS_ARENA_WIDTH) or float(b.position[1]) < -200.0 or float(b.position[1]) > float(Generator.FLOOR_Y) + 2.0:
		return false
	if absf(float(b.velocity[0])) > 10000.0 or absf(float(b.velocity[1])) > 10000.0:
		return false
	if b.get("facing") not in [-1.0, 1.0]:
		return false
	if not b.get("move") is String or String(b.move) not in BOSS_MOVES:
		return false
	# Strict liveness invariant:
	# - pending == "victory" / boss_defeated: boss.hp MUST be exact 0.0.
	# - active fight OR pending == "defeat": boss.hp MUST be > 0 and move != "dissolve".
	if pending == "victory" or boss_defeated_flag:
		if float(b.hp) != 0.0:
			return false
	else:
		if float(b.hp) <= 0.0 or String(b.move) == "dissolve":
			return false
	if not _counter(b.get("move_stage")) or int(b.move_stage) > 3:
		return false
	if not _counter(b.get("combo_parries")) or int(b.combo_parries) > 3:
		return false
	if not _counter(b.get("rng_state")) or not b.get("phase2_triggered") is bool:
		return false
	if float(b.kneel_left) > 3.0:
		return false
	if String(b.move) not in ["kneel", "dissolve"] and float(b.kneel_left) > 0.0:
		return false
	if int(b.phase) >= 2 and not bool(b.phase2_triggered):
		return false
	if int(b.phase) == 1:
		if bool(b.phase2_triggered) or String(b.move) in ["phase2_shift", "teleport_backstab", "flame_pillars"]:
			return false
		if b.has("pillars") and b.pillars is Array and not (b.pillars as Array).is_empty():
			return false
	if b.has("pillars"):
		if not b.pillars is Array or (b.pillars as Array).size() > 16:
			return false
		for p: Variant in b.pillars as Array:
			if not p is Dictionary:
				return false
			var pd: Dictionary = p
			if not _number(pd.get("x")) or float(pd.x) < 0.0 or float(pd.x) > float(BOSS_ARENA_WIDTH):
				return false
			if not _number(pd.get("delay")) or float(pd.delay) < 0.0:
				return false
			if not _number(pd.get("warn")) or float(pd.warn) <= 0.0:
				return false
			if not _number(pd.get("life")) or float(pd.life) <= 0.0:
				return false
			if not _number(pd.get("age")) or float(pd.age) < 0.0:
				return false
			if not pd.get("hit_done") is bool:
				return false
	return true


static func _valid_extras(data: Dictionary, expected: Generator, ev: int) -> bool:
	var extra: Variant = data.get("extras")
	if not extra is Dictionary or not _pair(extra.get("ranks")) or not extra.get("affixes") is Array or extra.affixes.size() != 2:
		return false
	for i: int in 2:
		if not _counter(extra.ranks[i]) or not extra.affixes[i] is String or not Weapons.valid_roll(data.weapons[i], int(extra.ranks[i]), extra.affixes[i]):
			return false
	for key: String in ["elite", "bonus", "streak", "best", "stream"]:
		if not _counter(extra.get(key)):
			return false
	if extra.stream < 1 or extra.stream >= 2147483647 or extra.elite + extra.bonus > data.soul_crystals or extra.best < extra.streak:
		return false
	if extra.has("air_jumps_used"):
		var spent: Variant = extra.air_jumps_used
		if not _counter(spent) or spent > 2 or data.air_jump_used != (spent > 0):
			return false
	if not extra.get("defeated") is Array or extra.defeated.size() not in [7,Generator.MONSTERS.size()] or not _strings_unique(extra.get("poems")):
		return false
	for count: Variant in extra.defeated:
		if not _counter(count):
			return false
	for text_id: String in extra.poems:
		if text_id not in Generator.LORE:
			return false
	if not extra.get("coupon") is bool or not extra.get("paper") is bool or not _number(extra.get("armor")) or extra.armor < 0 or extra.armor > C.CHARM_ARMOR:
		return false
	var strict_synergy: bool = expected.layout >= Generator.M35
	if strict_synergy:
		if not extra.has("scrolls") or not extra.has("reforge_count") or not extra.has("weapon_synergies") or not extra.has("gadget_synergies"):
			return false
	if extra.has("scrolls"):
		if not extra.scrolls is Array or extra.scrolls.size() != Synergy.SCHOOL_COUNT:
			return false
		for lv: Variant in extra.scrolls:
			if not _counter(lv) or int(lv) < 1 or int(lv) > 50:
				return false
	if extra.has("weapon_synergies"):
		if not extra.weapon_synergies is Array or extra.weapon_synergies.size() != 2:
			return false
		for slot: int in 2:
			var ok_w: bool = Synergy.valid_item_synergies(StringName(data.weapons[slot]), extra.weapon_synergies[slot], 2) if strict_synergy else Synergy.valid_synergies(extra.weapon_synergies[slot], 2)
			if not ok_w:
				return false
	if extra.has("gadget_synergies"):
		if not extra.gadget_synergies is Array or extra.gadget_synergies.size() != 2:
			return false
		for slot: int in 2:
			var ok_g: bool = Synergy.valid_item_synergies(StringName(data.skills[slot]), extra.gadget_synergies[slot], 2) if strict_synergy else Synergy.valid_synergies(extra.gadget_synergies[slot], 2)
			if not ok_g:
				return false
	if extra.has("reforge_count") and (not _counter(extra.reforge_count) or int(extra.reforge_count) > 99):
		return false
	if ev < 3:
		for v3_key: String in ["heat", "stage", "boss", "boss_defeated", "pending_settlement", "earned_achievements"]:
			if extra.has(v3_key):
				return false
	if ev >= 3:
		for req: String in ["heat", "stage", "boss", "boss_defeated", "boss_hit_taken", "boss_parry_breaks",
				"parry_streak", "wall_slams", "coupon_window", "shop_rerolls_left",
				"starting_coins_granted", "retained_fraction", "homa_tempered"]:
			if not extra.has(req):
				return false
		if not _counter(extra.heat) or int(extra.heat) > MetaUpgrades.MAX_HEAT:
			return false
		if not extra.stage is String or String(extra.stage) not in ["dungeon", "boss_arena"]:
			return false
		if not extra.boss_defeated is bool or not extra.boss_hit_taken is bool or not extra.homa_tempered is bool:
			return false
		for ck: String in ["boss_parry_breaks", "parry_streak", "wall_slams", "shop_rerolls_left", "starting_coins_granted"]:
			if not _counter(extra[ck]):
				return false
		var pending_s: String = ""
		if extra.has("pending_settlement"):
			if not extra.pending_settlement is String or String(extra.pending_settlement) not in PENDING_STATES:
				return false
			pending_s = String(extra.pending_settlement)
		var stage_s: String = String(extra.stage)
		var defeated_b: bool = bool(extra.boss_defeated)
		var has_combat_snap: bool = data.get("combat") is Dictionary and not (data.combat as Dictionary).is_empty()
		if stage_s == "dungeon":
			if not pending_s.is_empty() or defeated_b or bool(extra.boss_hit_taken) or int(extra.boss_parry_breaks) != 0:
				return false
		else:
			if pending_s == "victory":
				if not defeated_b or float(data.hp) <= 0.0:
					return false
			elif pending_s == "defeat":
				if defeated_b or float(data.hp) != 0.0:
					return false
			else:
				if defeated_b or float(data.hp) <= 0.0:
					return false
				if extra.boss is Dictionary and (extra.boss as Dictionary).is_empty():
					if has_combat_snap or bool(extra.boss_hit_taken) or int(extra.boss_parry_breaks) != 0:
						return false
		if not _valid_boss_snapshot(extra.boss, defeated_b, pending_s, stage_s, has_combat_snap, int(extra.boss_parry_breaks)):
			return false
		if extra.has("earned_achievements"):
			if not _strings_unique(extra.get("earned_achievements")):
				return false
			for raw_ach: Variant in extra.earned_achievements as Array:
				if StringName(String(raw_ach)) not in IN_RUN_ACHIEVEMENTS:
					return false
		if int(extra.shop_rerolls_left) > 2 or int(extra.starting_coins_granted) > 90:
			return false
		if not _number(extra.coupon_window) or float(extra.coupon_window) < 0.0 or float(extra.coupon_window) > 10.5:
			return false
		if not _number(extra.retained_fraction) or float(extra.retained_fraction) < 0.0 or float(extra.retained_fraction) > 0.4001:
			return false
	if not _number(extra.get("arrival")) or (extra.arrival < 0.0 and extra.arrival != -1.0) or extra.arrival > data.elapsed_seconds:
		return false
	var earned: int = 0
	if data.progress.has(expected.gate_id) and expected.layout >= Generator.M3A:
		var receipts: Array = data.progress[expected.gate_id].taken
		if "vault_speed" in receipts:
			if extra.arrival < 0.0 or extra.arrival > C.SPEED_TARGET:
				return false
			earned += 15
		elif "site_0" in receipts:
			return false
		if "vault_chain" in receipts:
			if extra.best < C.CHAIN_TARGET:
				return false
			var found: bool = false
			for id: StringName in expected.rooms[expected.gate_id].offerings:
				found = found or String(id) in data.relics
			if not found:
				return false
			earned += 20
		elif "site_1" in receipts:
			return false
	return earned == extra.bonus


static func _valid_field(record: Dictionary, area: Generator.Room, spawn_count: int) -> bool:
	if not _counter(record.get("wave")) or record.wave >= maxi(1, area.waves.size()):
		return false
	for key: String in ["wave_left", "hazard_clock"]:
		if not _number(record.get(key)) or record[key] < 0:
			return false
	if record.wave_left > C.WAVE_WARNING or (record.wave_left > 0 and area.waves.is_empty()):
		return false
	if not record.get("drops") is Array or record.drops.size() > spawn_count * 8:
		return false
	for drop: Variant in record.drops:
		if not drop is Dictionary or not _pair(drop.get("pos")) or not _pair(drop.get("vel")):
			return false
		if drop.get("kind") not in ["coin", "crystal"] or not _counter(drop.get("value")) or drop.value < 1 or drop.value > 42:
			return false
		if not _number(drop.get("age")) or drop.age < 0 or not _counter(drop.get("bounces")) or drop.bounces > 3:
			return false
		if not drop.get("elite") is bool or not drop.get("pull") is bool:
			return false
	if not record.get("trails") is Array or record.trails.size() > 128:
		return false
	for patch: Variant in record.trails:
		if not patch is Dictionary or not _pair(patch.get("pos")) or not _number(patch.get("left")) or patch.left <= 0 or patch.left > C.FIRE_PATH_TIME:
			return false
	if record.has("broken_slabs"):
		if not record.broken_slabs is Array:
			return false
		var seen_slabs: Dictionary[int, bool] = {}
		for idx: Variant in record.broken_slabs:
			if not _counter(idx) or int(idx) >= area.slabs.size() or seen_slabs.has(int(idx)):
				return false
			seen_slabs[int(idx)] = true
	if record.has("shop_reroll_count"):
		if not _counter(record.shop_reroll_count) or int(record.shop_reroll_count) > 2:
			return false
		if int(record.shop_reroll_count) > 0 and not area.sites.any(
				func(site: Generator.Site) -> bool: return site.kind == &"shop"):
			return false
	if record.has("drop_positions"):
		if not record.drop_positions is Array or (record.drop_positions as Array).size() > 2:
			return false
		for dx: Variant in record.drop_positions as Array:
			if not _counter(dx) or int(dx) < Generator.DROP_MIN or int(dx) > area.width - 72:
				return false
	return true


static func _valid_visit(record: Variant, room_data: Generator.Room, version: int, run_heat: int = 0, seed_int: int = 0) -> bool:
	if not record is Dictionary or not _strings_unique(record.get("taken")) or not record.get("foes") is Array:
		return false
	if not _counter(record.get("cracks")) or record.cracks > BREAK_HITS or not _counter(record.get("drop_x")) or record.drop_x > room_data.width:
		return false
	if room_data.hidden_exit.is_empty() and record.cracks != 0:
		return false
	if record.drop_x > 0 and (room_data.kind != Generator.ELITE or record.drop_x < Generator.DROP_MIN or record.drop_x > room_data.width - 72):
		return false
	if room_data.kind == Generator.CURSED_CHEST and not record.taken.has("site_0") and not record.foes.is_empty():
		return false
	var dual_elite: bool = version >= 3 and run_heat >= 2 and room_data.kind == Generator.ELITE and room_data.spawns.size() == 1
	var spawn_count: int = room_data.spawns.size() + (1 if dual_elite else 0)
	if version >= LEGACY_V2 and not _valid_field(record, room_data, spawn_count):
		return false
	if version == 1 and (record.has("drops") or record.has("trails") or record.has("wave") or record.has("wave_left") or record.has("hazard_clock") or record.has("shop_reroll_count") or record.has("drop_positions") or record.has("broken_slabs")):
		return false
	if not _valid_claims(record, room_data, seed_int):
		return false
	var wave: int = int(record.get("wave", 0))
	var waiting: bool = record.get("wave_left", 0.0) > 0
	var spawned: int = spawn_count if room_data.waves.is_empty() else room_data.wave_end(wave - int(waiting))
	if (not record.foes.is_empty() or wave > 0) and record.foes.size() != spawned:
		return false
	for index: int in record.foes.size():
		var foe: Variant = record.foes[index]
		if not foe is Dictionary or not _pair(foe.get("position")) or not _pair(foe.get("velocity")):
			return false
		if foe.get("facing") not in [-1.0, 1.0] or foe.get("patrol", -1.0) not in [-1.0, 1.0]:
			return false
		if not foe.get("smash") is bool or not foe.get("swung") is bool:
			return false
		for key: String in FOE_VALUES:
			if not _number(foe.get(key)) or foe[key] < 0:
				return false
		var species: int = room_data.spawns[index].z if index < room_data.spawns.size() else Generator.GOLEM
		if foe.has("ice_shell") != (species==Generator.CRYO_SLIME) or not foe.get("ice_shell",false) is bool:
			return false
		if foe.has("panic") != (species==Generator.TORCH_BRUTE) or not Combat._range(foe.get("panic",0),0,1.45):
			return false
		if foe.has("fuse") != (species==Generator.PYRO_SLIME) or not Combat._range(foe.get("fuse",0),0,.55):
			return false
		if foe.get("fuse",0)>0 and foe.hp!=0:
			return false
		if foe.has("aim") or room_data.is_expanded():
			if not _pair(foe.get("aim")) or not _pair(foe.get("dive_vector")) or not foe.get("reaper_push") is bool:
				return false
			if not _number(foe.get("ward")) or foe.ward != floorf(foe.ward) or foe.ward < -1 or foe.ward >= record.foes.size():
				return false
			for field: String in ["exposed", "trap_left", "trail_left"]:
				if not _number(foe.get(field)) or foe[field] < 0 or foe[field] > C.EROSION_TIME:
					return false
		if foe.has("oil") or foe.has("ignite") or foe.has("frost"):
			for s_key: String in ["oil", "ignite", "ignite_tick", "frost"]:
				if foe.has(s_key) and (not _number(foe.get(s_key)) or foe[s_key] < 0):
					return false
		if foe.has("frost_ward") and not foe.get("frost_ward") is bool:
			return false
		for e_key: String in ["ember_clock", "ember_warn"]:
			if foe.has(e_key) and (not _number(foe.get(e_key)) or float(foe[e_key]) < 0.0):
				return false
		if not _counter(foe.marks) or foe.marks > 5 or (foe.marks > 0 and foe.pulse <= 0):
			return false
		if absf(foe.position[0]) > 10000 or absf(foe.position[1]) > 10000 or absf(foe.velocity[0]) > 10000 or absf(foe.velocity[1]) > 10000:
			return false
	if not room_data.waves.is_empty():
		var previous: int = room_data.wave_end(wave - 1)
		for i: int in previous:
			if record.foes[i].hp > 0:
				return false
	if room_data.kind == Generator.ELITE:
		var dead_elites: int = 0
		for f: Dictionary in record.foes:
			if float(f.hp) == 0.0:
				dead_elites += 1
		if dual_elite:
			var dp: Array = record.get("drop_positions", [])
			if dp.size() != dead_elites:
				return false
		elif (record.drop_x > 0) != (dead_elites > 0):
			return false
	return true


static func _valid_claims(record: Dictionary, room_data: Generator.Room, seed_int: int = 0) -> bool:
	if record.taken.is_empty():
		return true
	var allowed: Array[String] = []
	var reroll_count: int = int(record.get("shop_reroll_count", 0))
	for i: int in room_data.sites.size():
		var site: Generator.Site = room_data.sites[i]
		if site.kind in [&"vault_speed", &"vault_chain"]:
			allowed.append(String(site.kind))
		if site.kind == &"shop":
			for item: StringName in Generator.shop_stock_for(site.item, seed_int, room_data.id, reroll_count, room_data.expanded_arsenal):
				var key: String = "sold_" + String(item)
				if not allowed.has(key):
					allowed.append(key)
		elif site.kind not in [&"poem", &"finish", &"spoils", &"reforge"]:
			allowed.append("site_%d" % i)
	if record.drop_x > 0:
		allowed.append("elite_chest")
	var dp: Array = record.get("drop_positions", [])
	for di: int in dp.size():
		allowed.append("elite_chest_%d" % di)
	for claim: String in record.taken:
		if not allowed.has(claim):
			return false
	return true


static func _same_layout(a: Variant, b: Variant) -> bool:
	if a is Dictionary:
		if not b is Dictionary or a.size() != b.size():
			return false
		for key: String in a:
			if not b.has(key) or not _same_layout(a[key], b[key]):
				return false
		return true
	if a is Array:
		if not b is Array or a.size() != b.size():
			return false
		for index: int in a.size():
			if not _same_layout(a[index], b[index]):
				return false
		return true
	if a is int:
		return _number(b) and a == b
	return typeof(a) == typeof(b) and a == b


static func _strings_unique(items: Variant) -> bool:
	if not items is Array:
		return false
	var seen: Dictionary[String, bool] = {}
	for item: Variant in items:
		if not item is String or seen.has(item):
			return false
		seen[item] = true
	return true


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


static func _counter(value: Variant) -> bool:
	if not _number(value):
		return false
	var f: float = float(value)
	return f >= 0.0 and f <= MAX_SAFE_COUNTER and f == floor(f)


static func _pair(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _number(value[0]) and _number(value[1])
