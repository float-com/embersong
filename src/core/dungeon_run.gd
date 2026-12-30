extends RefCounted
## Data-only expedition. This owns the shared hero state, the immutable layout
## and per-room changes. Scene nodes never enter a save file.

const Generator = preload("res://src/core/dungeon_generator.gd")
const State = preload("res://src/core/run_state.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const Combat = preload("res://src/core/combat_snapshot.gd")
const C = preload("res://src/core/combat_constants.gd")
const MODE: String = "wuwang"
const VERSION: int = 2
const BREAK_HITS: int = 2
const HERO_TIMERS: Array[String] = ["energy", "rally", "rally_left", "skill_left", "skill_cd",
	"skill_bonus", "dash_cd", "parry_cd", "parry_crit_left", "lantern_left", "shot_left"]
const FOE_VALUES: Array[String] = ["hp", "stun", "marks", "burn", "pulse", "poise", "cooldown", "windup",
	"lunge", "push", "wall_damage", "turn_delay", "clock"]

class Visit extends RefCounted:
	var taken: Array[String] = []
	var foes: Array[Dictionary] = []
	var cracks: int = 0
	var drop_x: int = 0
	var wave: int = 0
	var wave_left: float = 0.0
	var hazard_clock: float = 0.0
	var drops: Array[Dictionary] = []
	var trails: Array[Dictionary] = []
	var broken_slabs: Array[int] = []

	func serialize() -> Dictionary:
		var out: Dictionary = {"taken": taken.duplicate(), "foes": foes.duplicate(true), "cracks": cracks, "drop_x": drop_x,
			"wave":wave, "wave_left":wave_left, "hazard_clock":hazard_clock,
			"drops":drops.duplicate(true), "trails":trails.duplicate(true)}
		if not broken_slabs.is_empty():
			out["broken_slabs"] = broken_slabs.duplicate()
		return out

	func broken() -> bool:
		return cracks >= BREAK_HITS


var map := Generator.new()
var state := State.new()
var run_seed: int
var run_id: String
var current: String
var visits: Dictionary[String, Visit] = {}
var combat: Dictionary = {}
var position := Vector2(116, 239)
var velocity := Vector2.ZERO
var facing: float = 1.0
var invulnerable: float = 0.0
var air_jump_used: bool = false
var elapsed: float = 0.0
var kills: int = 0
var parries: int = 0
var arrival: float = -1.0
var elite_crystals: int = 0
var bonus_crystals: int = 0
var defeated: Array[int] = [0,0,0,0,0,0,0]
var poems: Array[String] = []


func start(value: int, meta: Dictionary, layout: int = Generator.CURRENT) -> void:
	run_seed = value
	run_id = "%d-%d-%d" % [run_seed, int(Time.get_unix_time_from_system() * 1000000.0), Time.get_ticks_usec()]
	map.generate(run_seed,layout)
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
	state.outfit_id = Outfits.get_outfit(StringName(meta.get("equipped_outfit", ""))).id
	position = Vector2(116, 239)
	velocity = Vector2.ZERO
	facing = 1.0
	invulnerable = 0.0
	air_jump_used = false
	elapsed = 0.0
	kills = 0
	parries = 0


func room() -> Generator.Room:
	return map.rooms[current]


func visit() -> Visit:
	return visits[current]


func can_travel(dest: String) -> bool:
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
	if not visits.has(current):
		visits[current] = Visit.new()
		if not room().spawns.is_empty() and state.relics.has(Relics.PAPER):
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


func cleared(id: String) -> bool:
	if not visits.has(id) or not map.rooms.has(id):
		return false
	var progress := visits[id]
	if progress.foes.size() != map.rooms[id].spawns.size():
		return false
	for foe: Dictionary in progress.foes:
		if foe.hp > 0.0:
			return false
	return true


func count_kill(kind: int) -> void:
	kills += 1
	defeated[kind - 1] += 1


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
		"poems": poems.duplicate(), "defeated": defeated.duplicate(),
		"ranks": state.weapon_ranks.duplicate(), "affixes": _strings(state.weapon_mods),
		"streak": state.streak, "best": state.best_streak, "stream": state.proc_roll,
		"armor": state.armor_left, "coupon": state.coupon_used, "paper": state.paper_ready
	}
	if map.layout >= Generator.CURRENT or map.craft_v2:
		out["weapon_synergies"] = [_strings(state.weapon_synergy_list(0)), _strings(state.weapon_synergy_list(1))]
		out["gadget_synergies"] = [_strings(state.gadget_synergy_list(0)), _strings(state.gadget_synergy_list(1))]
		out["scrolls"] = state.scrolls.duplicate()
		out["reforge_count"] = state.reforge_count
	return out


func _restore_extras(extra: Dictionary) -> void:
	arrival = float(extra.get("arrival", -1.0))
	elite_crystals = int(extra.get("elite", 0))
	bonus_crystals = int(extra.get("bonus", 0))
	poems.assign(extra.get("poems", []))
	defeated.assign(extra.get("defeated", [0,0,0,0,0,0,0]))
	state.scrolls.assign([1, 1, 1])
	state.weapon_synergies = [[], []]
	state.gadget_synergies = [[], []]
	state.reforge_count = 0
	if extra.is_empty():
		# Reconstruct the old per-species totals from the original spawn list.
		for id: String in visits:
			for index: int in visits[id].foes.size():
				if visits[id].foes[index].hp == 0:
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
			# Free, deterministic, idempotent migration for legacy M3.5 gadget rolls.
			state.gadget_synergies[slot] = Synergy.normalize_legacy_synergies(state.gadget_slots[slot], g_syns)
	state.reforge_count = int(extra.get("reforge_count", 0))
	state.streak = int(extra.streak)
	state.best_streak = int(extra.best)
	state.proc_roll = int(extra.stream)
	state.armor_left = float(extra.armor)
	state.coupon_used = extra.coupon
	state.paper_ready = extra.paper


func serialize() -> Dictionary:
	var stats: Dictionary = {}
	for key: String in HERO_TIMERS:
		stats[key] = state.get(key)
	var progress: Dictionary = {}
	for id: String in visits:
		progress[id] = visits[id].serialize()
	return {
		"schema_version": 1, "mode": MODE, "expedition_version": VERSION, "run_id": run_id, "seed": str(run_seed),
		"room_id": current, "room_map": map.serialize(), "explored_rooms": visits.keys(), "progress": progress,
		"hp": state.hp, "max_hp": state.max_hp, "flasks_remaining": state.flasks_remaining, "flask_limit": state.flask_limit,
		"weapons": _strings(state.weapon_slots), "drawn_slot": state.drawn_slot,
		"skills": _strings(state.gadget_slots), "cooldowns": state.gadget_cds.duplicate(), "relics": _strings(state.relics),
		"coins": state.coins, "soul_crystals": state.crystals, "curse": state.curse, "outfit": String(state.outfit_id),
		"elapsed_seconds": elapsed, "kills": kills, "parries": parries, "timers": stats,
		"position": [position.x, position.y], "velocity": [velocity.x, velocity.y],
		"facing": facing, "invulnerable": invulnerable, "air_jump_used": air_jump_used,
		"combat": combat.duplicate(true), "layout_version": map.layout, "extras": _extras()
	}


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
	run_seed = String(data.seed).to_int()
	run_id = data.run_id
	var lv: int = int(data.get("layout_version", Generator.LEGACY))
	map.generate(run_seed, lv, _is_m35_v2_layout(data))
	current = data.room_id
	visits.clear()
	for id: String in data.explored_rooms:
		var record: Dictionary = data.progress[id]
		var progress := Visit.new()
		progress.taken.assign(record.taken)
		# Godot JSON stores every number as a double. Restore the integer
		# stack count even for rooms whose enemies are not instantiated yet.
		for snapshot: Dictionary in record.foes:
			var foe := snapshot.duplicate(true)
			foe.marks = int(foe.marks)
			if foe.has("ward"):
				foe.ward = int(foe.ward)
			progress.foes.append(foe)
		progress.cracks = int(record.cracks)
		progress.drop_x = int(record.drop_x)
		progress.wave = int(record.get("wave", 0))
		progress.wave_left = float(record.get("wave_left",0))
		progress.hazard_clock = float(record.get("hazard_clock",0))
		progress.drops.assign(record.get("drops",[]).duplicate(true))
		progress.trails.assign(record.get("trails",[]).duplicate(true))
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
	air_jump_used = data.air_jump_used
	_restore_extras(data.get("extras", {}))
	combat = Combat.restore(data.get("combat",{}))
	return true


static func _strings(ids: Array[StringName]) -> Array[String]:
	var result: Array[String] = []
	for id: StringName in ids:
		result.append(String(id))
	return result


static func valid_data(data: Dictionary) -> bool:
	if data.get("mode") != MODE or (data.get("expedition_version") != 1 and data.get("expedition_version") != VERSION) or data.get("schema_version") != 1:
		return false
	if data.expedition_version == 1:
		if data.has("extras") or data.has("layout_version"):
			return false
	elif not _counter(data.get("layout_version")) or int(data.get("layout_version")) not in [Generator.LEGACY, Generator.M3A, Generator.CURRENT]:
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
	if data.hp <= 0.0 or data.hp > data.max_hp or data.get("outfit") not in [String(Outfits.DEFAULT_ID), String(Outfits.TRIAL_ID)]:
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
	expected.generate(String(data.seed).to_int(), lv, legacy_m35)
	if not _same_layout(expected.serialize(), data.room_map) or data.progress.size() != data.explored_rooms.size():
		return false
	for id: String in data.explored_rooms:
		if not expected.rooms.has(id) or not _valid_visit(data.progress.get(id), expected.rooms[id], int(data.expedition_version)):
			return false
	if data.expedition_version == VERSION and not _valid_extras(data, expected):
		return false
	var room_data: Generator.Room = expected.rooms[data.room_id]
	var progress: Dictionary = data.progress[data.room_id]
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
	if data.weapons[equipped] == Weapons.OFF_ID:
		equipped = 1-equipped
	return Combat.valid(data.get("combat",{}),data.weapons[equipped],progress.foes.size())


static func _valid_extras(data: Dictionary, expected: Generator) -> bool:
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
	if not extra.get("defeated") is Array or extra.defeated.size() != 7 or not _strings_unique(extra.get("poems")):
		return false
	for count: Variant in extra.defeated:
		if not _counter(count):
			return false
	for text_id: String in extra.poems:
		if text_id not in Generator.LORE:
			return false
	if not extra.get("coupon") is bool or not extra.get("paper") is bool or not _number(extra.get("armor")) or extra.armor < 0 or extra.armor > C.CHARM_ARMOR:
		return false
	var strict_synergy: bool = expected.layout >= Generator.CURRENT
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


static func _valid_field(record: Dictionary, area: Generator.Room) -> bool:
	if not _counter(record.get("wave")) or record.wave >= maxi(1, area.waves.size()):
		return false
	for key: String in ["wave_left", "hazard_clock"]:
		if not _number(record.get(key)) or record[key] < 0:
			return false
	if record.wave_left > C.WAVE_WARNING or (record.wave_left > 0 and area.waves.is_empty()):
		return false
	if not record.get("drops") is Array or record.drops.size() > area.spawns.size() * 8:
		return false
	for drop: Variant in record.drops:
		if not drop is Dictionary or not _pair(drop.get("pos")) or not _pair(drop.get("vel")):
			return false
		if drop.get("kind") not in ["coin","crystal"] or not _counter(drop.get("value")) or drop.value < 1 or drop.value > 42:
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
	return true


static func _valid_visit(record: Variant, room_data: Generator.Room, version: int) -> bool:
	if not record is Dictionary or not _strings_unique(record.get("taken")) or not record.get("foes") is Array:
		return false
	if not _counter(record.get("cracks")) or record.cracks > BREAK_HITS or not _counter(record.get("drop_x")) or record.drop_x > room_data.width:
		return false
	if room_data.hidden_exit.is_empty() and record.cracks != 0:
		return false
	if record.drop_x > 0 and (room_data.kind != Generator.ELITE or record.drop_x < Generator.DROP_MIN or record.drop_x > room_data.width - 72):
		return false
	if not _valid_claims(record,room_data):
		return false
	# A sealed chest has no instantiated wardens. An injected foe list
	# would let invalid projectile indices survive the load check.
	if room_data.kind == Generator.CURSED_CHEST and not record.taken.has("site_0") and not record.foes.is_empty():
		return false
	if version == VERSION and not _valid_field(record,room_data):
		return false
	if version == 1 and (record.has("drops") or record.has("trails") or record.has("wave") or record.has("wave_left") or record.has("hazard_clock")):
		return false
	var wave: int = int(record.get("wave",0))
	var waiting: bool = record.get("wave_left", 0.0) > 0
	var spawned: int = room_data.wave_end(wave - int(waiting))
	if (not record.foes.is_empty() or wave > 0) and record.foes.size() != spawned:
		return false
	for foe: Variant in record.foes:
		if not foe is Dictionary or not _pair(foe.get("position")) or not _pair(foe.get("velocity")):
			return false
		if foe.get("facing") not in [-1.0, 1.0] or foe.get("patrol",-1.0) not in [-1.0, 1.0]:
			return false
		if not foe.get("smash") is bool or not foe.get("swung") is bool:
			return false
		for key: String in FOE_VALUES:
			if not _number(foe.get(key)) or foe[key] < 0:
				return false
		if foe.has("aim") or room_data.is_expanded():
			if not _pair(foe.get("aim")) or not _pair(foe.get("dive_vector")) or not foe.get("reaper_push") is bool:
				return false
			if not _number(foe.get("ward")) or foe.ward != floorf(foe.ward) or foe.ward < -1 or foe.ward >= record.foes.size():
				return false
			for field: String in ["exposed","trap_left","trail_left"]:
				if not _number(foe.get(field)) or foe[field] < 0 or foe[field] > C.EROSION_TIME:
					return false
		if foe.has("oil") or foe.has("ignite") or foe.has("frost"):
			for s_key: String in ["oil", "ignite", "ignite_tick", "frost"]:
				if foe.has(s_key) and (not _number(foe.get(s_key)) or foe[s_key] < 0):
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
	if room_data.kind == Generator.ELITE and (record.drop_x > 0) != (not record.foes.is_empty() and record.foes[0].hp == 0):
		return false
	return true


static func _valid_claims(record: Dictionary, room_data: Generator.Room) -> bool:
	if record.taken.is_empty():
		return true
	var allowed: Array[String] = []
	for i: int in room_data.sites.size():
		var site: Generator.Site = room_data.sites[i]
		if site.kind in [&"vault_speed", &"vault_chain"]:
			allowed.append(String(site.kind))
		if site.kind == &"shop":
			for item: StringName in Generator.shop_stock(site.item):
				allowed.append("sold_" + String(item))
		elif site.kind not in [&"poem", &"finish", &"spoils", &"reforge"]:
			allowed.append("site_%d" % i)
	if record.drop_x > 0:
		allowed.append("elite_chest")
	for claim: String in record.taken:
		if not allowed.has(claim):
			return false
	return true


# Godot JSON reads integral values as floats. Validate recursively against the
# seed's template before indexing the nested arrays or trusting a saved door.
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
	return _number(value) and value >= 0 and value == floorf(value)


static func _pair(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _number(value[0]) and _number(value[1])
