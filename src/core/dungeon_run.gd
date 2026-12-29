extends RefCounted
## Data-only expedition. This owns the shared hero state, the immutable layout
## and per-room changes. Scene nodes never enter a save file.

const Generator = preload("res://src/core/dungeon_generator.gd")
const State = preload("res://src/core/run_state.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Combat = preload("res://src/core/combat_snapshot.gd")
const MODE: String = "wuwang"
const VERSION: int = 1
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

	func serialize() -> Dictionary:
		return {"taken": taken.duplicate(), "foes": foes.duplicate(true), "cracks": cracks, "drop_x": drop_x}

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


func start(value: int, meta: Dictionary) -> void:
	run_seed = value
	run_id = "%d-%d-%d" % [run_seed, int(Time.get_unix_time_from_system() * 1000000.0), Time.get_ticks_usec()]
	map.generate(run_seed)
	visits.clear()
	combat = {}
	current = Generator.ENTRY
	visits[current] = Visit.new()
	state = State.new()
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
	if room().kind == Generator.AMBUSH:
		if visit().foes.size() != room().spawns.size():
			return false
		for enemy: Dictionary in visit().foes:
			if enemy.hp > 0.0:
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
	var entry: Vector2i = room().gates[from]
	position = Vector2(entry) - Vector2(0, 1)
	facing = 1.0 if entry.x < Generator.WIDTH / 2 else -1.0
	velocity = Vector2.ZERO
	air_jump_used = false
	invulnerable = maxf(invulnerable, 0.38)
	return true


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
		"combat": combat.duplicate(true)
	}


func restore(data: Dictionary) -> bool:
	if not valid_data(data):
		return false
	run_seed = String(data.seed).to_int()
	run_id = data.run_id
	map.generate(run_seed)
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
			progress.foes.append(foe)
		progress.cracks = int(record.cracks)
		progress.drop_x = int(record.drop_x)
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
	combat = Combat.restore(data.get("combat",{}))
	return true


static func _strings(ids: Array[StringName]) -> Array[String]:
	var result: Array[String] = []
	for id: StringName in ids:
		result.append(String(id))
	return result


static func valid_data(data: Dictionary) -> bool:
	if data.get("mode") != MODE or data.get("expedition_version") != VERSION or data.get("schema_version") != 1:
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
	if data.get("facing") not in [-1.0, 1.0] or data.position[0] < 16 or data.position[0] > Generator.WIDTH - 16 or data.position[1] > Generator.FLOOR_Y + 1:
		return false
	for key: String in HERO_TIMERS:
		if not _number(data.timers.get(key)) or data.timers[key] < 0.0:
			return false
	if data.timers.energy > 100.0 or data.timers.lantern_left > Gadgets.LANTERN_DURATION or data.timers.skill_bonus > 4.0:
		return false
	var expected := Generator.new()
	expected.generate(String(data.seed).to_int())
	if not _same_layout(expected.serialize(), data.room_map) or data.progress.size() != data.explored_rooms.size():
		return false
	for id: String in data.explored_rooms:
		if not expected.rooms.has(id) or not _valid_visit(data.progress.get(id), expected.rooms[id]):
			return false
	var room_data: Generator.Room = expected.rooms[data.room_id]
	var progress: Dictionary = data.progress[data.room_id]
	if data.position[1] < room_data.top() - 640 or absf(data.velocity[0]) > 10000 or absf(data.velocity[1]) > 10000:
		return false
	if not room_data.hidden_exit.is_empty() and progress.cracks < BREAK_HITS and data.position[0] >= Generator.WALL_X:
		return false
	var equipped: int = int(data.drawn_slot)
	if data.weapons[equipped] == Weapons.OFF_ID:
		equipped = 1-equipped
	return Combat.valid(data.get("combat",{}),data.weapons[equipped],progress.foes.size())


static func _valid_visit(record: Variant, room_data: Generator.Room) -> bool:
	if not record is Dictionary or not _strings_unique(record.get("taken")) or not record.get("foes") is Array:
		return false
	if not _counter(record.get("cracks")) or record.cracks > BREAK_HITS or not _counter(record.get("drop_x")) or record.drop_x > Generator.WIDTH:
		return false
	if room_data.hidden_exit.is_empty() and record.cracks != 0:
		return false
	if record.drop_x > 0 and (room_data.kind != Generator.ELITE or record.drop_x < Generator.DROP_MIN or record.drop_x > Generator.DROP_MAX):
		return false
	if not _valid_claims(record,room_data):
		return false
	# A sealed chest has no instantiated wardens. An injected foe list
	# would let invalid projectile indices survive the load check.
	if room_data.kind == Generator.CURSED_CHEST and not record.taken.has("site_0") and not record.foes.is_empty():
		return false
	if not record.foes.is_empty() and record.foes.size() != room_data.spawns.size():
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
		if not _counter(foe.marks) or foe.marks > 5 or (foe.marks > 0 and foe.pulse <= 0):
			return false
		if absf(foe.position[0]) > 10000 or absf(foe.position[1]) > 10000 or absf(foe.velocity[0]) > 10000 or absf(foe.velocity[1]) > 10000:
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
		if site.kind == &"shop":
			for item: StringName in Generator.shop_stock(site.item):
				allowed.append("sold_" + String(item))
		elif site.kind not in [&"poem", &"finish"]:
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
