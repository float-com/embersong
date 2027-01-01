extends RefCounted
## The generator owns the geometry. Physics, the door prompts, the map, save
## validation and the jump verifier consume these same integer coordinates.

const C = preload("res://src/core/combat_constants.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")

const LEGACY: int = 1
const M3A: int = 2
const M35: int = 3
const SEAMLESS_V4: int = 4
const CURRENT: int = SEAMLESS_V4
const Wings = preload("res://src/core/wuwang_wings.gd")
const CRYPT_Y: int = 320
const CRYPT_DEPTH: int = 96
const BIOME_OUTDOOR: int = 0
const BIOME_INDOOR: int = 1
const BIOME_TOWER: int = 2
const BAMBOO_HALL: String = "BAMBOO_HALL"
const PAGODA_TOWER: String = "PAGODA_TOWER"
const START: String = "START"
const BAMBOO: String = "BAMBOO"
const SHAFT: String = "SHAFT"
const AMBUSH: String = "AMBUSH"
const ALTAR: String = "ALTAR"
const SHOP: String = "SHOP"
const BOSS_GATE: String = "BOSS_GATE"
const CURSED_CHEST: String = "CURSED_CHEST"
const ELITE: String = "ELITE"
const SECRET: String = "SECRET"
const REQUIRED: Array[String] = [START, BAMBOO, SHAFT, AMBUSH, ALTAR, SHOP, BOSS_GATE, CURSED_CHEST, ELITE, SECRET]
const NAMES: Dictionary[String, String] = {
	BAMBOO_HALL: "千篁廊", PAGODA_TOWER: "浮灯楼",
	START: "望月渡", BAMBOO: "夜竹林", SHAFT: "悬灯栈", AMBUSH: "伏魂阵", ALTAR: "三生祠",
	SHOP: "夜行市", BOSS_GATE: "无妄关", CURSED_CHEST: "忌火龛", ELITE: "赤面岩", SECRET: "海灯密室"
}
const WIDTH: int = 640
const FLOOR_Y: int = 240
const WALL_X: int = 544
const DROP_MIN: int = 105
const DROP_MAX: int = 568
const PLAYER_WIDTH: int = 14
const PLAYER_HEIGHT: int = 28
const PASSAGE_CLEARANCE: int = PLAYER_HEIGHT + 1
const MIN_OPENING_WIDTH: int = 24
const MIN_HEADROOM: int = 32
const CHAIN_MARGIN: int = 8
const ENTRY: String = "r0"
const GUARD: int = 1
const WISP: int = 2
const GOLEM: int = 3
const ARCHER: int = 4
const BAT: int = 5
const SHIELD: int = 6
const MAGE: int = 7
const TORCH_BRUTE: int = 8
const STONE_SLINGER: int = 9
const PYRO_SLIME: int = 10
const CRYO_SLIME: int = 11
const SPIKES: int = 1
const FIRE: int = 2
const DANGER_HALF: int = 22
const MONSTERS: Array[String] = ["巡夜阴兵","幽冥灯灵","赤面石魁","荒冢骨弓","赤煞扑翼","缚魂盾卫","冥火咒师",
	"狂焰山魈","掷岩山魈","赤焰灵泥","玄冰灵泥"]
const LORE: Array[StringName] = [&"moon_ferry", &"bamboo_guest", &"sea_lights"]

class Site extends RefCounted:
	var kind: StringName
	var at: Vector2i
	var item: StringName
	var price: int
	var rank: int = 0
	var affix: StringName = &""
	var synergies: Array[StringName] = []

	func _init(type: StringName, point: Vector2i, contents: StringName, cost: int) -> void:
		kind = type
		at = point
		item = contents
		price = cost


class Room extends RefCounted:
	var id: String
	var kind: String
	var width: int = WIDTH
	var height: int = 288
	var depth: int = 0
	var layout: int = CURRENT
	var expanded_arsenal := false
	var craft_v2: bool = false
	var hazards: Array[Vector3i] = []
	var waves: Array[int] = []
	var acts: Array[int] = []
	var chains: Array[Vector3i] = []
	var slabs: Array[Rect2i] = []
	var terraces: Array[Rect2i] = []
	var floor_segments: Array[Rect2i] = []
	var crypts: Array[Rect2i] = []
	var steps: Array[Rect2i] = []
	var cell: Vector2i
	var variant: int
	var gates: Dictionary[String, Vector2i] = {}
	var platforms: Array[Rect2i] = []
	var spawns: Array[Vector3i] = []
	var sites: Array[Site] = []
	var offerings: Array[StringName] = []
	var hidden_exit: String = ""

	func is_wing() -> bool:
		return layout == SEAMLESS_V4 and not acts.is_empty()

	func act_index(x: float) -> int:
		for i: int in range(acts.size()-1, 0, -1):
			if x >= acts[i]:
				return i
		return 0

	func is_expanded() -> bool:
		return layout >= M3A

	func has_craft() -> bool:
		return layout >= M35 or (layout == M3A and craft_v2)

	func has_sunken() -> bool:
		return layout >= M35 and not crypts.is_empty()

	func bottom_floor() -> int:
		return CRYPT_Y if has_sunken() else FLOOR_Y

	func sub_biome() -> int:
		if kind in [AMBUSH, CURSED_CHEST, ELITE, SECRET, ALTAR]:
			return BIOME_INDOOR
		if kind in [SHAFT, PAGODA_TOWER]:
			return BIOME_TOWER
		return BIOME_OUTDOOR

	func site(type: StringName, x: int, item: StringName = &"", price: int = 0, y: int = FLOOR_Y) -> void:
		sites.append(Site.new(type, Vector2i(x, y), item, price))

	func ledge(x: int, y: int, width: int = 112) -> void:
		platforms.append(Rect2i(x, y, width, 16))

	func bounds() -> Rect2i:
		# Main floor stays at Y=240; rooms with a sunken crypt extend downward by `depth`.
		return Rect2i(0, 288 - height, width, height + depth)

	func wall_x() -> int:
		return width - (WIDTH - WALL_X)

	func walk_end() -> int:
		return width - 16 if hidden_exit.is_empty() else wall_x()

	func vertical() -> bool:
		return kind in [SHAFT, PAGODA_TOWER]

	func wave_end(index: int) -> int:
		if waves.is_empty():
			return spawns.size()
		var count: int = 0
		for i: int in mini(index + 1, waves.size()):
			count += waves[i]
		return count

	func ground_below(point: Vector2, broken_slabs: Array[int] = []) -> float:
		var floor_y: float = float(bottom_floor())
		for seg: Rect2i in _main_floors(broken_slabs):
			if point.x >= seg.position.x and point.x < seg.end.x and point.y <= seg.position.y + 1:
				floor_y = minf(floor_y, float(seg.position.y))
		for platform: Rect2i in platforms:
			if point.x >= platform.position.x and point.x < platform.end.x and point.y <= platform.position.y + 1:
				var blocked_by_hole: bool = false
				for s_idx: int in broken_slabs:
					if s_idx >= 0 and s_idx < slabs.size():
						var s: Rect2i = slabs[s_idx]
						if s.position.y == platform.position.y and point.x >= s.position.x and point.x < s.end.x:
							blocked_by_hole = true
							break
				if not blocked_by_hole:
					floor_y = minf(floor_y, float(platform.position.y))
		for step: Rect2i in steps:
			if point.x >= step.position.x and point.x < step.end.x and point.y <= step.position.y + 1:
				floor_y = minf(floor_y, float(step.position.y))
		for crypt: Rect2i in crypts:
			if point.x >= crypt.position.x and point.x < crypt.end.x and point.y <= crypt.end.y + 1:
				floor_y = minf(floor_y, float(crypt.end.y))
		return floor_y

	func _main_floors(broken_slabs: Array[int] = []) -> Array[Rect2i]:
		if floor_segments.is_empty():
			return [Rect2i(16, FLOOR_Y, walk_end() - 16, 16)]
		var out: Array[Rect2i] = []
		for seg: Rect2i in floor_segments:
			var clamped_end: int = mini(seg.end.x, walk_end())
			if clamped_end > seg.position.x:
				out.append(Rect2i(seg.position.x, seg.position.y, clamped_end - seg.position.x, seg.size.y))
		for s_idx: int in slabs.size():
			if s_idx in broken_slabs:
				continue
			var s: Rect2i = slabs[s_idx]
			if s.position.y == FLOOR_Y:
				out.append(s)
		return out

	func top() -> int:
		var height_top: int = FLOOR_Y
		for platform: Rect2i in platforms:
			height_top = mini(height_top, platform.position.y)
		return height_top

	func terrain(broken_slabs: Array[int] = []) -> Array[Rect2i]:
		var surfaces: Array[Rect2i] = _main_floors(broken_slabs)
		surfaces.append_array(platforms)
		surfaces.append_array(steps)
		for crypt: Rect2i in crypts:
			surfaces.append(Rect2i(crypt.position.x, crypt.end.y, crypt.size.x, 16))
		return surfaces

	func serialize() -> Dictionary:
		var map: Dictionary = {
			"kind": kind, "cell": [cell.x, cell.y], "variant": variant, "hidden_exit": hidden_exit,
			"gates": {}, "platforms": [], "spawns": [], "sites": [], "offerings": []
		}
		if is_expanded():
			map["width"] = width
			map["height"] = height
			map["waves"] = waves.duplicate()
			map["hazards"] = []
			for trap: Vector3i in hazards:
				map.hazards.append([trap.x, trap.y, trap.z])
		if has_craft():
			map["biome"] = sub_biome()
			map["chains"] = []
			for link: Vector3i in chains:
				map.chains.append([link.x, link.y, link.z])
			map["slabs"] = []
			for slab: Rect2i in slabs:
				map.slabs.append([slab.position.x, slab.position.y, slab.size.x])
			map["terraces"] = []
			for step: Rect2i in terraces:
				map.terraces.append([step.position.x, step.position.y, step.size.x])
		if layout >= SEAMLESS_V4:
			map["acts"] = acts.duplicate()
		if layout >= M35:
			map["depth"] = depth
			map["floors"] = []
			for seg: Rect2i in floor_segments:
				map.floors.append([seg.position.x, seg.position.y, seg.size.x])
			map["crypts"] = []
			for c: Rect2i in crypts:
				map.crypts.append([c.position.x, c.position.y, c.size.x, c.size.y])
			map["steps"] = []
			for st: Rect2i in steps:
				map.steps.append([st.position.x, st.position.y, st.size.x, st.size.y])
		for dest: String in gates:
			map.gates[dest] = [gates[dest].x, gates[dest].y]
		for tile: Rect2i in platforms:
			map.platforms.append([tile.position.x, tile.position.y, tile.size.x])
		for spot: Vector3i in spawns:
			map.spawns.append([spot.x, spot.y, spot.z])
		for prop: Site in sites:
			var fields: Array = [String(prop.kind), prop.at.x, prop.at.y, String(prop.item), prop.price]
			if prop.rank > 0:
				fields.append_array([prop.rank, String(prop.affix)])
			if not prop.synergies.is_empty():
				var syn_names: Array[String] = []
				for s: StringName in prop.synergies:
					syn_names.append(String(s))
				fields.append(syn_names)
			map.sites.append(fields)
		for relic: StringName in offerings:
			map.offerings.append(String(relic))
		return map


var rooms: Dictionary[String, Room] = {}
var layout: int = CURRENT
var expanded_arsenal := false
var craft_v2: bool = false
var _offered: Array[StringName] = []
var gate_id: String
var secret_id: String
var last_seed: int = 0
var last_error: String = ""
var _rng := RandomNumberGenerator.new()
var _occupied: Dictionary[Vector2i, bool] = {}
var _loot: Array[StringName] = []


static func shop_stock(featured: StringName) -> Array[StringName]:
	return [featured, Weapons.MAIN_ID, Weapons.OFF_ID, Gadgets.BOMB, Gadgets.LANTERN, Gadgets.SEAL]


static func shop_stock_for(featured: StringName, run_seed: int, room_id: String, reroll_index: int, expanded := false) -> Array[StringName]:
	if reroll_index <= 0:
		return shop_stock(featured)
	var rng := RandomNumberGenerator.new()
	var mixed: int = (run_seed * 1103515245 + reroll_index * 2654435) ^ (room_id.hash() * 40503)
	rng.seed = mixed if mixed != 0 else (reroll_index * 9973 + 31)
	var pool: Array[StringName] = (Weapons.ROLLABLE if expanded else Weapons.MAINS).duplicate()
	var first_idx: int = rng.randi_range(0, pool.size() - 1)
	var first: StringName = pool[first_idx]
	if first == featured and pool.size() > 1:
		first_idx = (first_idx + 1) % pool.size()
		first = pool[first_idx]
	pool.remove_at(first_idx)
	var second: StringName = pool[rng.randi_range(0, pool.size() - 1)]
	return [first, second, Weapons.OFF_ID, Gadgets.BOMB, Gadgets.LANTERN, Gadgets.SEAL]


static func shop_item_roll(item_id: StringName, run_seed: int, room_id: String, reroll_index: int) -> Dictionary:
	if reroll_index <= 0 or item_id not in Weapons.ROLLABLE:
		return {"rank": 0, "affix": &"", "synergies": [] as Array[StringName]}
	var rng := RandomNumberGenerator.new()
	var mixed: int = (run_seed * 1664525 + reroll_index * 1013904223) ^ (room_id.hash() * 65537 + String(item_id).hash())
	rng.seed = mixed if mixed != 0 else (reroll_index * 7919 + 13)
	var rank: int = 1 if rng.randi_range(0, 1) == 1 else 0
	var affix: StringName = Weapons.AFFIXES[rng.randi_range(0, Weapons.AFFIXES.size() - 1)] if rank > 0 else &""
	var syns: Array[StringName] = Synergy.roll_weapon_synergies(rng, maxi(1, rank), item_id) if rank > 0 else ([] as Array[StringName])
	return {"rank": rank, "affix": affix, "synergies": syns}


func generate(run_seed: int, version: int = CURRENT, legacy_m35: bool = false, expanded := true) -> Dictionary[String, Room]:
	layout = version
	expanded_arsenal = expanded and version == SEAMLESS_V4
	craft_v2 = version == M3A and legacy_m35
	last_seed = run_seed
	last_error = ""
	_rng.seed = run_seed
	_offered.clear()
	rooms.clear()
	_occupied.clear()
	_loot = [Weapons.BANE, Weapons.BLADES, Weapons.FAN, Weapons.SCYTHE]
	for index: int in range(_loot.size() - 1, 0, -1):
		var pick: int = _rng.randi_range(0, index)
		var held: StringName = _loot[index]
		_loot[index] = _loot[pick]
		_loot[pick] = held
	if layout >= M3A:
		if layout == SEAMLESS_V4:
			Wings.build(self)
		else:
			_build_floor()
		if layout >= M35:
			_decorate_craft_v3(run_seed)
		elif craft_v2:
			_decorate_m35_v2(run_seed)
		return rooms
	# Keep the v1 draw order, doors and maps byte compatible with existing runs.
	var spine: Array[String] = [START, BAMBOO, SHAFT, ALTAR, AMBUSH, SHOP, BOSS_GATE]
	if _rng.randi_range(0, 1) == 1:
		spine[2] = ALTAR
		spine[3] = SHAFT
	for extra: int in _rng.randi_range(0, 2):
		spine.insert(_rng.randi_range(2, spine.size() - 2), BAMBOO if extra == 0 else SHAFT)
	var main: Array[Room] = []
	var cell := Vector2i.ZERO
	for type: String in spine:
		var room := _new_room(type, cell)
		if not main.is_empty():
			var previous: Room = main.back()
			var exit := Vector2i(WIDTH - 48, FLOOR_Y)
			if previous.kind == SHAFT:
				var crest: Rect2i = previous.platforms.back()
				exit = Vector2i(crest.get_center().x, crest.position.y)
			_connect(previous, room, exit)
		main.append(room)
		cell += Vector2i.UP if type == SHAFT else Vector2i.RIGHT
	gate_id = main.back().id
	# Place the curse early so five kills are available on the onward path.
	_branch(main[1], CURSED_CHEST)
	var elite_hosts: Array[int] = []
	for index: int in range(2, main.size() - 2):
		if not _free_neighbours(main[index]).is_empty():
			elite_hosts.append(index)
	var elite_index: int = elite_hosts[_rng.randi_range(0, elite_hosts.size() - 1)]
	_branch(main[elite_index], ELITE)
	var hosts: Array[Room] = []
	for i: int in range(2, main.size() - 1):
		if i != elite_index and main[i].kind != SHAFT and not _free_neighbours(main[i]).is_empty():
			hosts.append(main[i])
	var host: Room = hosts[_rng.randi_range(0, hosts.size() - 1)]
	var secret: Room = _branch(host, SECRET)
	secret_id = secret.id
	host.hidden_exit = secret.id
	var next: String = main[main.find(host) + 1].id
	host.gates[next] = Vector2i(489, FLOOR_Y)
	return rooms


# M3A. The route rises at each tower. Adjacent cells above and below the
# spine are reserved for optional excursions, never for mandatory keys.
func _build_floor() -> void:
	var extra: int = _rng.randi_range(0, 4)
	var spine: Array[String] = [START, BAMBOO, SHAFT, BAMBOO_HALL, ALTAR, PAGODA_TOWER,
		BAMBOO_HALL, AMBUSH, ALTAR, BAMBOO_HALL, SHOP, BOSS_GATE]
	if _rng.randi_range(0, 1) == 1:
		spine[2] = BAMBOO_HALL
		spine[3] = SHAFT
	if _rng.randi_range(0, 1) == 1:
		spine[5] = BAMBOO_HALL
		spine[6] = PAGODA_TOWER
	if extra >= 1:
		spine.insert(_rng.randi_range(7, 10), PAGODA_TOWER)
	if extra >= 3:
		spine.insert(_rng.randi_range(3, 8), BAMBOO)
	var route: Array[Room] = []
	var cell := Vector2i.ZERO
	for type: String in spine:
		var area := _new_room(type, cell)
		if not route.is_empty():
			var previous: Room = route.back()
			var exit := Vector2i(previous.width - 48, FLOOR_Y)
			if previous.vertical():
				var summit: Rect2i = previous.platforms.back()
				exit = Vector2i(summit.get_center().x, summit.position.y)
			_connect(previous, area, exit)
		route.append(area)
		cell += Vector2i.UP if area.vertical() else Vector2i.RIGHT
	gate_id = route.back().id
	_branch(route[1], CURSED_CHEST)
	var hosts: Array[Room] = []
	for i: int in range(2, route.size() - 2):
		if route[i].kind in [BAMBOO_HALL, AMBUSH]:
			hosts.append(route[i])
	# Reserve a wall on a large floor. Its masonry extends all the way to
	# the ceiling, so even the wall-jump shortcut cannot bypass it.
	var host: Room = hosts.pop_at(_rng.randi_range(0, hosts.size() - 1))
	var secret: Room = _branch(host, SECRET)
	secret_id = secret.id
	host.hidden_exit = secret.id
	var next: String = route[route.find(host) + 1].id
	host.gates[next] = Vector2i(host.wall_x() - 56, FLOOR_Y)
	# All hosts below have at least one free side. Removing a used host
	# also keeps interaction points unique when two rooms share a column.
	for i: int in range(2, route.size() - 2):
		if route[i].kind == ALTAR:
			hosts.append(route[i])
	for i: int in (1 + extra / 2):
		var choices: Array[Room] = []
		for candidate: Room in hosts:
			if not _free_neighbours(candidate).is_empty():
				choices.append(candidate)
		var from: Room = choices[_rng.randi_range(0, choices.size() - 1)]
		hosts.erase(from)
		var branch := _branch(from, ELITE if i == 0 else BAMBOO_HALL)
		if i > 0:
			branch.spawns.pop_back()
			branch.site(&"heal", branch.width - 80)
			_treasure(branch, &"cache", branch.width - 185, 1)


func _decorate_m35_v2(run_seed: int) -> void:
	# Exact M3.5 v2 historical decoration preserved byte-for-byte for saved M3.5 runs.
	var craft_rng := RandomNumberGenerator.new()
	craft_rng.seed = (run_seed ^ 0x5A35F17) if run_seed != 0 else 94592791
	var hall_index: int = 0
	var tower_scrolled: bool = false
	var dual_pairs: Array[StringName] = [&"0_1", &"0_2", &"1_2"]
	var ids: Array[String] = rooms.keys()
	ids.sort()
	for id: String in ids:
		var area: Room = rooms[id]
		for prop: Site in area.sites:
			if prop.rank > 0:
				prop.synergies = Synergy.roll_weapon_synergies(craft_rng, prop.rank, prop.item)
			elif prop.kind == &"gadget":
				prop.synergies = Synergy.roll_m35_legacy_gadget(craft_rng, prop.item)
		match area.kind:
			BAMBOO_HALL:
				area.chains.append(Vector3i(122, 128, FLOOR_Y - 12))
				area.chains.append(Vector3i(area.width - 216, 112, FLOOR_Y - 12))
				if area.platforms.size() >= 4:
					var left_deck: Rect2i = area.platforms[0]
					var right_deck: Rect2i = area.platforms[3]
					area.terraces.append(left_deck)
					area.terraces.append(right_deck)
					if _slab_safe(area, left_deck):
						area.slabs.append(Rect2i(left_deck.position.x + 40, left_deck.position.y, 64, 16))
					elif _slab_safe(area, right_deck):
						area.slabs.append(Rect2i(right_deck.position.x + 40, right_deck.position.y, 64, 16))
				if hall_index == 0:
					area.site(&"scroll", 184, &"tri")
				elif hall_index == 1:
					area.site(&"scroll_dual", 184, dual_pairs[craft_rng.randi_range(0, 2)])
				hall_index += 1
			AMBUSH:
				area.chains.append(Vector3i(122, 128, FLOOR_Y - 12))
				area.chains.append(Vector3i(area.width - 216, 112, FLOOR_Y - 12))
				if area.platforms.size() >= 4:
					area.terraces.append(area.platforms[0])
					area.terraces.append(area.platforms[3])
					if _slab_safe(area, area.platforms[0]):
						area.slabs.append(Rect2i(area.platforms[0].position.x + 40, area.platforms[0].position.y, 64, 16))
			ELITE:
				area.chains.append(Vector3i(184, 128, FLOOR_Y - 12))
				area.chains.append(Vector3i(area.width - 184, 128, FLOOR_Y - 12))
				if area.platforms.size() >= 4:
					area.terraces.append(area.platforms[0])
					area.terraces.append(area.platforms[3])
				area.site(&"scroll", 184, &"tri")
			PAGODA_TOWER, SHAFT:
				var top_y: int = area.top() - 20
				area.chains.append(Vector3i(128, top_y, FLOOR_Y - 12))
				area.chains.append(Vector3i(area.width - 128, top_y, FLOOR_Y - 12))
				if area.kind == PAGODA_TOWER and not tower_scrolled and area.platforms.size() >= 3:
					var perch: Rect2i = area.platforms[2]
					if _spot_free(area, perch.get_center().x, perch.position.y):
						area.site(&"scroll", perch.get_center().x, &"tri", 0, perch.position.y)
						tower_scrolled = true
			CURSED_CHEST:
				if area.platforms.size() >= 2:
					var p: Rect2i = area.platforms[1]
					area.terraces.append(area.platforms[0])
					area.terraces.append(p)
					area.site(&"scroll_dual", p.get_center().x, dual_pairs[craft_rng.randi_range(0, 2)], 0, p.position.y)
			SECRET:
				if not area.platforms.is_empty():
					var deck: Rect2i = area.platforms[0]
					area.terraces.append(deck)
					if _slab_safe(area, deck):
						area.slabs.append(Rect2i(deck.position.x + 56, deck.position.y, 64, 16))
				area.site(&"scroll", 232, &"tri")
			SHOP:
				area.site(&"reforge", 508, &"reforge")


func _decorate_craft_v3(run_seed: int) -> void:
	# M3.5.1 (layout=3): true sunken crypts below Y=240, segmented solid floors,
	# walkable stepped stone stairs, solid breakable slabs, verified return chains
	# and strictly eligible weapon/gadget synergy rolls.
	var craft_rng := RandomNumberGenerator.new()
	craft_rng.seed = (run_seed ^ 0x5A35F17) if run_seed != 0 else 94592791
	var hall_index: int = 0
	var tower_scrolled: bool = false
	var dual_pairs: Array[StringName] = [&"0_1", &"0_2", &"1_2"]
	var ids: Array[String] = rooms.keys()
	ids.sort()
	for id: String in ids:
		var area: Room = rooms[id]
		for prop: Site in area.sites:
			if prop.rank > 0:
				prop.synergies = Synergy.roll_weapon_synergies(craft_rng, prop.rank, prop.item)
			elif prop.kind == &"gadget":
				prop.synergies = Synergy.roll_gadget_synergy(craft_rng, prop.item)
		if area.is_wing():
			continue
		match area.kind:
			BAMBOO_HALL:
				area.depth = CRYPT_DEPTH
				# Segmented main floor at Y=240 with a real 64px breach at x=400..464.
				area.floor_segments.append(Rect2i(16, FLOOR_Y, 384, 16))
				area.floor_segments.append(Rect2i(464, FLOOR_Y, area.width - 480, 16))
				area.slabs.append(Rect2i(400, FLOOR_Y, 64, 16))
				# Sunken stone crypt chamber below Y=256 with walkable floor at Y=320 (64px headroom).
				area.crypts.append(Rect2i(352, FLOOR_Y + 16, 192, CRYPT_Y - (FLOOR_Y + 16)))
				# Stepped stone terrace stair (left), crypt interior step, and return stone perch.
				area.steps.append(Rect2i(356, 224, 36, 16))
				area.steps.append(Rect2i(352, 304, 32, 16))
				area.steps.append(Rect2i(384, 282, 40, 16))
				area.chains.append(Vector3i(122, 128, FLOOR_Y - 4))
				area.chains.append(Vector3i(area.width - 216, 112, FLOOR_Y - 4))
				area.chains.append(Vector3i(432, 204, CRYPT_Y - 4))
				if area.platforms.size() >= 4:
					area.terraces.append(area.platforms[0])
					area.terraces.append(area.platforms[3])
				if hall_index == 0:
					if not area.spawns.is_empty() and area.spawns[0].z == GUARD:
						area.spawns[0] = Vector3i(436, CRYPT_Y - 1, GUARD)
					area.site(&"scroll", 508, &"tri", 0, CRYPT_Y)
				elif hall_index == 1:
					area.site(&"scroll_dual", 508, dual_pairs[craft_rng.randi_range(0, 2)], 0, CRYPT_Y)
				else:
					area.site(&"heal", 508, &"", 0, CRYPT_Y)
				hall_index += 1
			AMBUSH:
				area.depth = CRYPT_DEPTH
				area.floor_segments.append(Rect2i(16, FLOOR_Y, 480, 16))
				area.floor_segments.append(Rect2i(560, FLOOR_Y, area.width - 576, 16))
				area.slabs.append(Rect2i(496, FLOOR_Y, 64, 16))
				area.crypts.append(Rect2i(464, FLOOR_Y + 16, 160, CRYPT_Y - (FLOOR_Y + 16)))
				area.steps.append(Rect2i(580, 224, 36, 16))
				area.steps.append(Rect2i(480, 282, 40, 16))
				area.chains.append(Vector3i(122, 128, FLOOR_Y - 4))
				area.chains.append(Vector3i(area.width - 216, 112, FLOOR_Y - 4))
				area.chains.append(Vector3i(528, 204, CRYPT_Y - 4))
				if area.platforms.size() >= 4:
					area.terraces.append(area.platforms[0])
					area.terraces.append(area.platforms[3])
				area.site(&"heal", 592, &"", 0, CRYPT_Y)
			ELITE:
				area.steps.append(Rect2i(136, 224, 36, 16))
				area.chains.append(Vector3i(184, 128, FLOOR_Y - 4))
				area.chains.append(Vector3i(area.width - 184, 128, FLOOR_Y - 4))
				if area.platforms.size() >= 4:
					area.terraces.append(area.platforms[0])
					area.terraces.append(area.platforms[3])
				area.site(&"scroll", 184, &"tri")
			PAGODA_TOWER, SHAFT:
				var top_y: int = area.top() - 20
				area.chains.append(Vector3i(128, top_y, FLOOR_Y - 4))
				area.chains.append(Vector3i(area.width - 128, top_y, FLOOR_Y - 4))
				if area.kind == PAGODA_TOWER and not tower_scrolled and area.platforms.size() >= 3:
					var perch: Rect2i = area.platforms[2]
					if _spot_free(area, perch.get_center().x, perch.position.y):
						area.site(&"scroll", perch.get_center().x, &"tri", 0, perch.position.y)
						tower_scrolled = true
			CURSED_CHEST:
				if area.platforms.size() >= 2:
					var p: Rect2i = area.platforms[1]
					area.terraces.append(area.platforms[0])
					area.terraces.append(p)
					area.site(&"scroll_dual", p.get_center().x, dual_pairs[craft_rng.randi_range(0, 2)], 0, p.position.y)
			SECRET:
				if not area.platforms.is_empty():
					area.terraces.append(area.platforms[0])
				area.site(&"scroll", 232, &"tri")
			SHOP:
				area.site(&"reforge", 508, &"reforge")


static func _slab_safe(area: Room, deck: Rect2i) -> bool:
	if deck.size.x < 128:
		return false
	for gate: Vector2i in area.gates.values():
		if gate.y == deck.position.y and gate.x >= deck.position.x - 8 and gate.x <= deck.end.x + 8:
			return false
	for trap: Vector3i in area.hazards:
		if trap.x >= deck.position.x + 16 and trap.x <= deck.end.x - 16:
			return false
	return true


static func _spot_free(area: Room, x: int, y: int) -> bool:
	for gate: Vector2i in area.gates.values():
		if gate.y == y and absi(gate.x - x) < 42:
			return false
	for prop: Site in area.sites:
		if prop.at.y == y and absi(prop.at.x - x) < 42:
			return false
	return true


func _treasure(area: Room, type: StringName, x: int, rank: int, y: int = FLOOR_Y) -> void:
	var id: StringName = Weapons.MAINS[_rng.randi_range(0, Weapons.MAINS.size() - 1)]
	area.site(type, x, id, 0, y)
	var box: Site = area.sites.back()
	box.rank = rank
	box.affix = Weapons.AFFIXES[_rng.randi_range(0, Weapons.AFFIXES.size() - 1)]


func _altar_pool() -> Array[StringName]:
	# Every altar has a distinct card for each school. A skipped card can
	# never displace a later reward or repeat an already chosen effect.
	var cards := Relics.draw(_rng, _offered)
	_offered.append_array(cards)
	return cards


func _populate_large(area: Room) -> void:
	var v: int = area.variant
	match area.kind:
		BAMBOO_HALL, AMBUSH, ELITE:
			_hall(area)
		SHAFT, PAGODA_TOWER:
			_tower(area)
		ALTAR:
			area.site(&"altar", 318)
			area.offerings = _altar_pool()
			area.site(&"heal", 160)
		BOSS_GATE:
			_treasure(area, &"vault_speed", 184, 2)
			_treasure(area, &"vault_chain", 360, 2)
			area.offerings = _altar_pool()
			area.site(&"finish", 537)
		_:
			_populate(area)
			match area.kind:
				BAMBOO:
					if area.spawns.size() < 4:
						area.spawns.append(Vector3i(293,111,ARCHER))
				SECRET:
					_treasure(area,&"cache",312,2,144)
				CURSED_CHEST:
					_treasure(area,&"cursed_cache",168,1 + int(v == 3),160)


func _hall(area: Room) -> void:
	var v: int = area.variant
	var ordinal: int = 0
	for existing: Room in rooms.values():
		if existing != area and existing.kind == BAMBOO_HALL:
			ordinal += 1
	area.width = [960,1120,1280][ordinal % 3] if area.kind == BAMBOO_HALL else (1280 if area.kind == AMBUSH else 960)
	area.height = 320 + 16 * ((v + ordinal) % 5)
	var x: int = area.width / 2
	var r: int = area.width - 288
	# A lower run and a broken upper gallery. Platform 2 can carry a side
	# gate while leaving a full lane for fighting underneath it.
	area.ledge(112,176,144)
	area.ledge(288,128,144)
	area.ledge(x-48,88,144)
	area.ledge(r,160,144)
	if area.width >= 1120:
		area.ledge(x+96,176,128)
		area.ledge(x+144,96,160)
		area.ledge(336,192,128)
	if area.width == 1280:
		area.ledge(464,112,112)
		area.ledge(896,144,96)
	if area.kind == ELITE:
		area.spawns = [Vector3i(x,239,GOLEM)]
		_treasure(area,&"spoils",x,2)
		return
	area.hazards = [Vector3i(296, FLOOR_Y, SPIKES), Vector3i(x+105, FLOOR_Y, FIRE)]
	if area.kind == AMBUSH:
		area.site(&"weapon", x, _loot[2])
		area.waves.assign([3,4,5] if v % 2 == 0 else [5,6])
		area.spawns = [Vector3i(203,239,GUARD),Vector3i(428,239,GUARD),Vector3i(544,157,WISP)]
		if area.waves.size() == 2:
			area.spawns.append_array([Vector3i(680,136,BAT),Vector3i(735,120,BAT)])
		area.spawns.append_array([Vector3i(432,239,SHIELD),Vector3i(827,239,MAGE),
			Vector3i(912,239,GUARD),Vector3i(r+60,159,ARCHER)])
		if area.waves.size() == 3:
			area.spawns.append_array([Vector3i(261,239,SHIELD),Vector3i(463,142,BAT),
				Vector3i(508,114,BAT),Vector3i(812,175,ARCHER),Vector3i(952,239,MAGE)])
		else:
			area.spawns.append_array([Vector3i(647,149,BAT),Vector3i(700,130,BAT)])
		return
	area.spawns = [Vector3i(217,239,GUARD),Vector3i(365,127,ARCHER),
		Vector3i(x-12,122,BAT),Vector3i(x+39,96,BAT),Vector3i(r-26,239,SHIELD),
		Vector3i(r+101,239,MAGE if (v+ordinal)%3 != 0 else GUARD)]
	if ordinal == 0:
		area.spawns[5].z = MAGE
	if ordinal == 1:
		area.spawns[0].z = SHIELD
		area.spawns[5] = Vector3i(r+61,159,MAGE)
	area.site(&"gadget",r+53,Gadgets.ALL[(ordinal+v)%3],0,160)


func _tower(area: Room) -> void:
	var v: int = area.variant
	var high: bool = area.kind == PAGODA_TOWER
	area.width = [640,704,736,800][v] if high else 640
	area.height = [544,576,592,600][v] if high else 480 + v * 16
	var count: int = 7 if high else 6
	var step: int = 56 if high else 48
	var mid: int = area.width / 2
	# Main switchback route. Wall routes on both sides are one jump
	# shorter, with small landings for players who release the wall.
	for i: int in count:
		var direction: int = 1 if (i + v) % 2 else -1
		var x: int = mid + direction * (64 + 16 * _rng.randi_range(0,1))
		area.ledge(x-72,FLOOR_Y - (i+1)*step,144)
	var summit: Rect2i = area.platforms.pop_back()
	for edge: int in [16, area.width - 112]:
		for i: int in (4 if high else 3):
			area.ledge(edge,FLOOR_Y - (i+1)*88,96)
	area.platforms.append(summit)
	var perch: Rect2i = area.platforms[3]
	area.site(&"heal",perch.get_center().x,&"",0,perch.position.y)
	if high:
		area.spawns = [Vector3i(mid-75,119,BAT),Vector3i(mid-21,92,BAT),
			Vector3i(mid+34,118,BAT),Vector3i(area.width-64,-25,ARCHER)]
		area.site(&"gadget",74,Gadgets.BOMB,0,64)
	else:
		area.site(&"poem",485,LORE[1])
		area.spawns = [Vector3i(mid+128,158,WISP),Vector3i(62,63,ARCHER),Vector3i(mid-121,1,WISP)]


func _new_room(type: String, cell: Vector2i, populate: bool = true) -> Room:
	var room := Room.new()
	room.kind = type
	room.layout = layout
	room.expanded_arsenal = expanded_arsenal
	room.craft_v2 = craft_v2
	room.id = "r%d" % rooms.size()
	room.cell = cell
	room.variant = _rng.randi_range(0, 3)
	rooms[room.id] = room
	_occupied[cell] = true
	if not populate:
		return room
	if layout >= M3A:
		_populate_large(room)
	else:
		_populate(room)
	return room


func _connect(origin: Room, target: Room, at: Vector2i) -> void:
	origin.gates[target.id] = at
	target.gates[origin.id] = Vector2i(48, FLOOR_Y)


func _free_neighbours(host: Room) -> Array[Vector2i]:
	var options: Array[Vector2i] = []
	for direction: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT]:
		if not _occupied.has(host.cell + direction):
			options.append(host.cell + direction)
	return options


func _branch(host: Room, type: String) -> Room:
	var options: Array[Vector2i] = _free_neighbours(host)
	var room := _new_room(type, options[_rng.randi_range(0, options.size() - 1)])
	var portal := Vector2i(320, 144)
	if type == SECRET:
		portal = Vector2i(host.width - 48, FLOOR_Y)
	elif host.vertical():
		var ledge: Rect2i = host.platforms[1]
		portal = Vector2i(ledge.get_center().x, ledge.position.y)
	elif host.kind in [BAMBOO, BAMBOO_HALL] or (host.kind == AMBUSH and layout >= M3A):
		var ledge: Rect2i = host.platforms[2]
		portal = Vector2i(ledge.get_center().x, ledge.position.y)
	else:
		host.ledge(256, 144, 128)
	_connect(host, room, portal)
	return room


func _populate(room: Room) -> void:
	var v: int = room.variant
	match room.kind:
		START:
			room.site(&"weapon", 213, _loot[0])
			room.site(&"gadget", 347, Gadgets.LANTERN)
			room.site(&"poem", 462, LORE[0])
			room.ledge(128, 144)
			room.ledge(416, 144)
		BAMBOO:
			var shift: int = 16 * (v % 3 - 1)
			room.ledge(112 + shift, 176, 128)
			room.ledge(400 + shift, 176, 112)
			room.ledge(256 + shift, 112, 128)
			room.spawns = [Vector3i(219, 239, GUARD), Vector3i(358, 239, GUARD), Vector3i(430 + shift, 133, WISP)]
			if v >= 2:
				room.spawns.append(Vector3i(281 + shift, 111, GUARD))
			if room.id == "r1":
				room.site(&"weapon", 416, _loot[1])
			else:
				# Extra combat rooms offer utility instead of a duplicate weapon.
				room.site(&"gadget", 416, Gadgets.ALL[v % Gadgets.ALL.size()])
		SHAFT:
			var count: int = 6 + v % 3
			for step: int in count:
				var side: int = (step + v) % 2
				var x: int = 144 + side * 144 + 16 * _rng.randi_range(-1, 1)
				room.ledge(x, FLOOR_Y - (step + 1) * 48, 128)
			room.spawns = [Vector3i(421, 160, WISP), Vector3i(161, 31, WISP)]
			var first: bool = true
			for previous: Room in rooms.values():
				if previous != room and previous.kind == SHAFT:
					first = false
			if first:
				room.site(&"poem", 485, LORE[1])
			else:
				room.site(&"gadget", 485, Gadgets.BOMB)
			var ledge: Rect2i = room.platforms[3]
			room.site(&"heal", ledge.get_center().x, &"", 0, ledge.position.y)
		ALTAR:
			room.site(&"altar", 313)
			room.offerings = Relics.draw(_rng, [], true)
			room.site(&"heal", 164)
		AMBUSH:
			room.spawns = [Vector3i(178, 239, GUARD), Vector3i(378, 239, GUARD),
				Vector3i(475, 239, GUARD), Vector3i(304, 168, WISP)]
			room.ledge(96, 176)
			room.ledge(416, 176)
			room.site(&"weapon", 317, _loot[2])
		SHOP:
			room.site(&"shop", 260, _loot[3], 35)
			room.site(&"heal", 405)
			room.ledge(128, 144)
		BOSS_GATE:
			room.site(&"finish", 506)
		CURSED_CHEST:
			room.site(&"curse", 322)
			room.ledge(112, 160)
			room.ledge(448, 160)
			# These wardens wake only when the player accepts the risk. Even a
			# late detour after clearing the floor can still lift the curse.
			room.spawns = [Vector3i(107,239,GUARD),Vector3i(210,239,GUARD),Vector3i(441,239,GUARD),
				Vector3i(544,239,GUARD),Vector3i(468,134,WISP)]
		ELITE:
			room.spawns = [Vector3i(400, 239, GOLEM)]
		SECRET:
			room.site(&"poem", 291, LORE[2])
			room.site(&"heal", 439)
			room.site(&"gadget", 158, Gadgets.SEAL)
			room.ledge(224, 144, 176)


func serialize() -> Dictionary:
	var result: Dictionary = {}
	for id: String in rooms:
		result[id] = rooms[id].serialize()
	return result


func reachable(include_secrets: bool = true) -> Array[String]:
	var seen: Array[String] = []
	if not rooms.has(ENTRY):
		return seen
	seen.append(ENTRY)
	var cursor: int = 0
	while cursor < seen.size():
		var room: Room = rooms[seen[cursor]]
		cursor += 1
		for dest: String in room.gates:
			if dest == room.hidden_exit and not include_secrets:
				continue
			if rooms.has(dest) and not seen.has(dest):
				seen.append(dest)
	return seen


func valid_graph() -> bool:
	if layout == SEAMLESS_V4:
		return Wings.valid_graph(self)
	var legacy: bool = layout == LEGACY
	if rooms.size() < (9 if legacy else 15) or rooms.size() > (12 if legacy else 19):
		return false
	if not rooms.has(ENTRY) or rooms[ENTRY].kind != START:
		return false
	var kinds: Array[String] = []
	var cells: Array[Vector2i] = []
	var seals: int = 0
	for room: Room in rooms.values():
		if room.cell in cells:
			return false
		cells.append(room.cell)
		kinds.append(room.kind)
		if room.kind in [SECRET, BOSS_GATE, ELITE, CURSED_CHEST] and room.gates.size() != 1:
			return false
		if not room.hidden_exit.is_empty():
			if room.hidden_exit != secret_id or not room.gates.has(secret_id) or room.gates[secret_id].x <= room.wall_x() + 16:
				return false
			seals += 1
		for dest: String in room.gates:
			if not rooms.has(dest) or not rooms[dest].gates.has(room.id):
				return false
			if (rooms[dest].cell - room.cell).length_squared() != 1:
				return false
	for type: String in REQUIRED:
		if not kinds.has(type):
			return false
	if not legacy:
		if not kinds.has(PAGODA_TOWER) or kinds.count(BAMBOO_HALL) < 3 or kinds.count(ALTAR) < 2:
			return false
		var population: int = 0
		for area: Room in rooms.values():
			population += area.spawns.size()
		if population < 45 or population > 65:
			return false
	var open: Array[String] = reachable(false)
	return seals == 1 and gate_id in open and secret_id not in open and open.size() == rooms.size() - 1 and reachable().size() == rooms.size()


# Conservative double jump from rest. Integrate the same asymmetric gravity
# and horizontal acceleration as CharacterBody2D. No glide, dash or wall jump.
static var _jump_table: Dictionary[int, float] = {}


static func jump_reach(rise: int) -> float:
	if not _jump_table.has(rise):
		_jump_table[rise] = _simulate(rise)
	return _jump_table[rise]


static func _simulate(rise: int) -> float:
	var dt: float = 1.0 / C.PHYSICS_HZ
	var v: float = C.JUMP_VELOCITY
	var speed: float = 0.0
	var height: float = 0.0
	var distance: float = 0.0
	var doubled: bool = false
	for step: int in C.PHYSICS_HZ * 2:
		if v >= 0.0 and not doubled:
			v = C.DOUBLE_JUMP_VELOCITY
			doubled = true
		v = minf(C.MAX_FALL_SPEED, v + (C.UP_GRAVITY if v < 0 else C.DOWN_GRAVITY) * dt)
		height -= v * dt
		if doubled and v > 0.0 and height < rise:
			return distance if height + v * dt >= rise else -1.0
		speed = minf(C.MOVE_SPEED, speed + C.AIR_ACCEL * dt)
		distance += speed * dt
	return -1.0


static func valid_dimensions(room: Room) -> bool:
	if room.layout == LEGACY:
		return true
	if room.is_wing():
		return room.width >= 1920 and room.width <= 2880 and room.height >= 320 and room.height <= 384 and room.depth in [0, CRYPT_DEPTH]
	if room.kind in [BAMBOO_HALL, AMBUSH, ELITE]:
		return room.width >= 960 and room.width <= 1280 and room.height >= 320 and room.height <= 384 and room.depth in [0, CRYPT_DEPTH]
	if room.vertical():
		return room.width >= 640 and room.width <= 800 and room.height >= 480 and room.height <= 600 and room.depth == 0
	return room.width == 640 and room.height == 288 and room.depth == 0


static func _is_return_perch(st: Rect2i) -> bool:
	return st.position.y > FLOOR_Y and st.position.y < CRYPT_Y - 24 and st.size.y <= 16


static func _solid_world_rects(room: Room, broken_slabs: Array[int]) -> Array[Rect2i]:
	var solids: Array[Rect2i] = []
	if room.floor_segments.is_empty():
		solids.append(Rect2i(16, FLOOR_Y, room.width - 32, 16))
	else:
		for seg: Rect2i in room.floor_segments:
			solids.append(seg)
	for s_idx: int in room.slabs.size():
		if s_idx in broken_slabs:
			continue
		var s: Rect2i = room.slabs[s_idx]
		if s.position.y == FLOOR_Y:
			solids.append(s)
	for st: Rect2i in room.steps:
		if not _is_return_perch(st):
			solids.append(st)
	var room_bounds: Rect2i = room.bounds()
	if room.has_sunken():
		var bottom_y: int = room_bounds.end.y
		var sorted_crypts: Array[Rect2i] = room.crypts.duplicate()
		sorted_crypts.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.position.x < b.position.x)
		var cursor_x: int = 16
		for c: Rect2i in sorted_crypts:
			if c.position.x > cursor_x:
				solids.append(Rect2i(cursor_x, FLOOR_Y + 16, c.position.x - cursor_x, bottom_y - (FLOOR_Y + 16)))
			solids.append(Rect2i(c.position.x, c.end.y, c.size.x, maxi(16, bottom_y - c.end.y)))
			cursor_x = maxi(cursor_x, c.end.x)
		if cursor_x < room.width - 16:
			solids.append(Rect2i(cursor_x, FLOOR_Y + 16, room.width - 16 - cursor_x, bottom_y - (FLOOR_Y + 16)))
	solids.append(Rect2i(0, room_bounds.position.y - 320, 16, room_bounds.size.y + 400))
	solids.append(Rect2i(room.walk_end(), room_bounds.position.y - 320, room.width - room.walk_end(), room_bounds.size.y + 400))
	return solids


static func _subtract_interval(spans: Array[Vector2i], cut_lo: int, cut_hi: int) -> Array[Vector2i]:
	if cut_hi <= cut_lo:
		return spans
	var out: Array[Vector2i] = []
	for sp: Vector2i in spans:
		if cut_hi <= sp.x or cut_lo >= sp.y:
			out.append(sp)
		else:
			if cut_lo > sp.x:
				out.append(Vector2i(sp.x, cut_lo))
			if cut_hi < sp.y:
				out.append(Vector2i(cut_hi, sp.y))
	return out


static func _intersect_intervals(spans: Array[Vector2i], keep: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for sp: Vector2i in spans:
		for kp: Vector2i in keep:
			var lo: int = maxi(sp.x, kp.x)
			var hi: int = mini(sp.y, kp.y)
			if hi > lo:
				out.append(Vector2i(lo, hi))
	return out


static func _merge_floor_rects(rects: Array[Rect2i]) -> Array[Rect2i]:
	if rects.size() <= 1:
		return rects.duplicate()
	var ordered: Array[Rect2i] = rects.duplicate()
	ordered.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.position.x < b.position.x)
	var merged: Array[Rect2i] = [ordered[0]]
	for i: int in range(1, ordered.size()):
		var prev: Rect2i = merged[merged.size() - 1]
		var cur: Rect2i = ordered[i]
		if cur.position.y == prev.position.y and cur.position.x <= prev.end.x:
			var new_end: int = maxi(prev.end.x, cur.end.x)
			merged[merged.size() - 1] = Rect2i(prev.position.x, prev.position.y, new_end - prev.position.x, prev.size.y)
		else:
			merged.append(cur)
	return merged


static func _rect_blocked(solids: Array[Rect2i], probe: Rect2i) -> bool:
	if probe.size.x <= 0 or probe.size.y <= 0:
		return false
	for s: Rect2i in solids:
		if probe.position.x < s.end.x and probe.end.x > s.position.x and probe.position.y < s.end.y and probe.end.y > s.position.y:
			return true
	return false


static func _open_slab_gaps(room: Room, broken_slabs: Array[int], slab_idx: int, solids: Array[Rect2i] = []) -> Array[Vector2i]:
	if slab_idx < 0 or slab_idx >= room.slabs.size() or slab_idx not in broken_slabs:
		return []
	var slab: Rect2i = room.slabs[slab_idx]
	if slab.position.y != FLOOR_Y:
		return []
	var lo: int = maxi(16, slab.position.x)
	var hi: int = mini(room.walk_end(), slab.end.x)
	if hi - lo < MIN_OPENING_WIDTH:
		return []
	var spans: Array[Vector2i] = [Vector2i(lo, hi)]
	if room.has_sunken():
		var crypt_air: Array[Vector2i] = []
		for c: Rect2i in room.crypts:
			if c.position.y <= FLOOR_Y + 16 and c.end.y - c.position.y >= MIN_HEADROOM:
				crypt_air.append(Vector2i(c.position.x, c.end.x))
		spans = _intersect_intervals(spans, crypt_air)
	var world_solids: Array[Rect2i] = solids if not solids.is_empty() else _solid_world_rects(room, broken_slabs)
	var shaft_top: int = FLOOR_Y - PLAYER_HEIGHT + 1
	var shaft_bot: int = FLOOR_Y + 16 + PLAYER_HEIGHT - 1
	for block: Rect2i in world_solids:
		if block.end.y > shaft_top and block.position.y < shaft_bot:
			spans = _subtract_interval(spans, block.position.x, block.end.x)
	var usable: Array[Vector2i] = []
	for sp: Vector2i in spans:
		if sp.y - sp.x >= MIN_OPENING_WIDTH:
			usable.append(sp)
	return usable


static func _all_crypt_open_gaps(room: Room, broken_slabs: Array[int], solids: Array[Rect2i] = []) -> Array[Vector2i]:
	if not room.has_sunken():
		return []
	var spans: Array[Vector2i] = []
	for c: Rect2i in room.crypts:
		if c.position.y <= FLOOR_Y + 16 and c.end.y - c.position.y >= MIN_HEADROOM:
			var lo: int = maxi(16, c.position.x)
			var hi: int = mini(room.walk_end(), c.end.x)
			if hi > lo:
				spans.append(Vector2i(lo, hi))
	var world_solids: Array[Rect2i] = solids if not solids.is_empty() else _solid_world_rects(room, broken_slabs)
	var shaft_top: int = FLOOR_Y - PLAYER_HEIGHT + 1
	var shaft_bot: int = FLOOR_Y + 16 + PLAYER_HEIGHT - 1
	for block: Rect2i in world_solids:
		if block.end.y > shaft_top and block.position.y < shaft_bot:
			spans = _subtract_interval(spans, block.position.x, block.end.x)
	var usable: Array[Vector2i] = []
	for sp: Vector2i in spans:
		if sp.y - sp.x >= MIN_OPENING_WIDTH:
			usable.append(sp)
	return usable


static func _trim_surface_by_solids(rect: Rect2i, solids: Array[Rect2i]) -> Array[Rect2i]:
	var spans: Array[Vector2i] = [Vector2i(rect.position.x, rect.end.x)]
	var body_top: int = rect.position.y - PASSAGE_CLEARANCE
	for block: Rect2i in solids:
		if block.position.y < rect.position.y and block.end.y > body_top:
			spans = _subtract_interval(spans, block.position.x, block.end.x)
	var out: Array[Rect2i] = []
	for sp: Vector2i in spans:
		if sp.y - sp.x >= PLAYER_WIDTH + 2:
			out.append(Rect2i(sp.x, rect.position.y, sp.y - sp.x, rect.size.y))
	return out


# Split every main floor segment at each hazard, leaving a full player radius
# as margin. Broken slabs are excluded so they cannot act as support.
static func safe_surfaces(room: Room, broken_slabs: Array[int] = []) -> Array[Rect2i]:
	var safe: Array[Rect2i] = []
	var solids: Array[Rect2i] = _solid_world_rects(room, broken_slabs)
	var bases: Array[Rect2i] = _merge_floor_rects(room._main_floors(broken_slabs))
	for base: Rect2i in bases:
		var left: int = base.position.x
		var seg_end: int = mini(base.end.x, room.walk_end())
		if seg_end <= left:
			continue
		for trap: Vector3i in room.hazards:
			if trap.z not in [SPIKES, FIRE] or trap.y != FLOOR_Y:
				return []
			if trap.x + DANGER_HALF + 8 <= left or trap.x - DANGER_HALF - 8 >= seg_end:
				continue
			var right: int = trap.x - DANGER_HALF - 8
			if right - left < 48:
				return []
			safe.append_array(_trim_surface_by_solids(Rect2i(left, FLOOR_Y, right - left, 16), solids))
			left = trap.x + DANGER_HALF + 8
		if seg_end - left < 24:
			return []
		safe.append_array(_trim_surface_by_solids(Rect2i(left, FLOOR_Y, seg_end - left, 16), solids))
	for plat: Rect2i in room.platforms:
		var split_done: bool = false
		for s_idx: int in broken_slabs:
			if s_idx >= 0 and s_idx < room.slabs.size():
				var s: Rect2i = room.slabs[s_idx]
				if s.position.y == plat.position.y and s.position.x >= plat.position.x and s.end.x <= plat.end.x:
					if s.position.x - plat.position.x >= 24:
						safe.append_array(_trim_surface_by_solids(Rect2i(plat.position.x, plat.position.y, s.position.x - plat.position.x, 16), solids))
					if plat.end.x - s.end.x >= 24:
						safe.append_array(_trim_surface_by_solids(Rect2i(s.end.x, plat.position.y, plat.end.x - s.end.x, 16), solids))
					split_done = true
					break
		if not split_done:
			safe.append_array(_trim_surface_by_solids(plat, solids))
	for step: Rect2i in room.steps:
		safe.append_array(_trim_surface_by_solids(step, solids))
	for crypt: Rect2i in room.crypts:
		safe.append_array(_trim_surface_by_solids(Rect2i(crypt.position.x, crypt.end.y, crypt.size.x, 16), solids))
	return safe


static func _crypt_should_be_open(room: Room, broken_slabs: Array[int], c: Rect2i) -> bool:
	for s_idx: int in broken_slabs:
		if s_idx >= 0 and s_idx < room.slabs.size():
			var s: Rect2i = room.slabs[s_idx]
			if s.position.y == FLOOR_Y and mini(s.end.x, c.end.x) - maxi(s.position.x, c.position.x) >= MIN_OPENING_WIDTH:
				return true
	return false


static func _unsealed_crypt_gaps(room: Room, broken_slabs: Array[int], c: Rect2i, solids: Array[Rect2i]) -> Array[Vector2i]:
	var lo: int = maxi(16, c.position.x)
	var hi: int = mini(room.walk_end(), c.end.x)
	if hi <= lo:
		return []
	var spans: Array[Vector2i] = [Vector2i(lo, hi)]
	var shaft_top: int = FLOOR_Y - PLAYER_HEIGHT + 1
	var shaft_bot: int = FLOOR_Y + 16 + PLAYER_HEIGHT - 1
	for block: Rect2i in solids:
		if block.end.y > shaft_top and block.position.y < shaft_bot:
			spans = _subtract_interval(spans, block.position.x, block.end.x)
	for s_idx: int in broken_slabs:
		if s_idx >= 0 and s_idx < room.slabs.size():
			var s: Rect2i = room.slabs[s_idx]
			if s.position.y == FLOOR_Y:
				spans = _subtract_interval(spans, s.position.x, s.end.x)
	var leaks: Array[Vector2i] = []
	for sp: Vector2i in spans:
		if sp.y - sp.x >= PLAYER_WIDTH:
			leaks.append(sp)
	return leaks


static func _crypt_is_open(room: Room, broken_slabs: Array[int], surface: Rect2i, _solids: Array[Rect2i] = []) -> bool:
	for c: Rect2i in room.crypts:
		if surface.position.x >= c.position.x - 4 and surface.end.x <= c.end.x + 4 and surface.position.y >= c.position.y and surface.position.y <= c.end.y + 4:
			return _crypt_should_be_open(room, broken_slabs, c)
	for s_idx: int in broken_slabs:
		if s_idx >= 0 and s_idx < room.slabs.size():
			var s: Rect2i = room.slabs[s_idx]
			if s.position.y == FLOOR_Y and mini(s.end.x, surface.end.x + 16) - maxi(s.position.x, surface.position.x - 16) >= MIN_OPENING_WIDTH:
				return true
	return false


static func _same_zone_clear(origin: Rect2i, target: Rect2i, room: Room, world_solids: Array[Rect2i], orig_sub: bool, gap: int) -> bool:
	var x_lo: int = 0
	var x_hi: int = 0
	var going_right: bool = true
	if origin.end.x <= target.position.x:
		x_lo = maxi(origin.position.x, origin.end.x - PLAYER_WIDTH)
		x_hi = mini(target.end.x, target.position.x + PLAYER_WIDTH)
		going_right = true
	elif target.end.x <= origin.position.x:
		x_lo = maxi(target.position.x, target.end.x - PLAYER_WIDTH)
		x_hi = mini(origin.end.x, origin.position.x + PLAYER_WIDTH)
		going_right = false
	else:
		return true
	if x_hi <= x_lo:
		return true
	var bot_bound: int = maxi(origin.position.y, target.position.y)
	var top_bound: int = (FLOOR_Y + 16) if orig_sub else room.bounds().position.y
	var xs: Array[int] = [x_lo, x_hi]
	for seam_x: int in [origin.position.x, origin.end.x, target.position.x, target.end.x]:
		if seam_x > x_lo and seam_x < x_hi and seam_x not in xs:
			xs.append(seam_x)
	for b: Rect2i in world_solids:
		if b.end.x <= x_lo or b.position.x >= x_hi:
			continue
		if b.position.y >= bot_bound or b.end.y <= top_bound:
			continue
		var bx0: int = clampi(b.position.x, x_lo, x_hi)
		var bx1: int = clampi(b.end.x, x_lo, x_hi)
		if bx0 not in xs:
			xs.append(bx0)
		if bx1 not in xs:
			xs.append(bx1)
	xs.sort()
	# Verify continuous reachable vertical passage across consecutive x-slices
	# including origin exit lip and target entry lip, respecting PASSAGE_CLEARANCE.
	var prev_bands: Array[Vector2i] = []
	var slice_count: int = xs.size() - 1
	for step_i: int in slice_count:
		var si: int = step_i if going_right else (slice_count - 1 - step_i)
		var sx0: int = xs[si]
		var sx1: int = xs[si + 1]
		if sx1 <= sx0:
			continue
		var free_y: Array[Vector2i] = [Vector2i(top_bound, bot_bound)]
		for b: Rect2i in world_solids:
			if b.end.x <= sx0 or b.position.x >= sx1:
				continue
			if b.position.y >= bot_bound or b.end.y <= top_bound:
				continue
			free_y = _subtract_interval(free_y, b.position.y, b.end.y)
		var next_bands: Array[Vector2i] = []
		for fy: Vector2i in free_y:
			if fy.y - fy.x < PASSAGE_CLEARANCE:
				continue
			var need_rise: int = maxi(0, origin.position.y - fy.y)
			if jump_reach(need_rise) < maxi(0, gap + 20):
				continue
			if step_i == 0:
				if fy.x <= origin.position.y - PASSAGE_CLEARANCE:
					next_bands.append(fy)
			else:
				var linked: bool = false
				for prev: Vector2i in prev_bands:
					if mini(prev.y, fy.y) - maxi(prev.x, fy.x) >= PASSAGE_CLEARANCE:
						linked = true
						break
				if linked:
					next_bands.append(fy)
		if next_bands.is_empty():
			return false
		prev_bands = next_bands
	for band: Vector2i in prev_bands:
		if band.x <= target.position.y - PASSAGE_CLEARANCE:
			return true
	return false


static func _surface_has_open_slab(room: Room, broken_slabs: Array[int], x_lo: int, x_hi: int, solids: Array[Rect2i] = []) -> bool:
	for gap: Vector2i in _all_crypt_open_gaps(room, broken_slabs, solids):
		if mini(gap.y, x_hi) - maxi(gap.x, x_lo) >= MIN_OPENING_WIDTH:
			return true
	return false


static func _edge_valid(origin: Rect2i, target: Rect2i, room: Room, broken_slabs: Array[int], solids: Array[Rect2i] = []) -> bool:
	var orig_sub: bool = origin.position.y > FLOOR_Y
	var targ_sub: bool = target.position.y > FLOOR_Y
	var world_solids: Array[Rect2i] = solids if not solids.is_empty() else _solid_world_rects(room, broken_slabs)
	# Crossing between main arena (<=240) and sunken crypt (>240) requires an actual unobstructed opening!
	if orig_sub != targ_sub:
		var gaps: Array[Vector2i] = _all_crypt_open_gaps(room, broken_slabs, world_solids)
		if gaps.is_empty():
			return false
		if not orig_sub and targ_sub:
			# Dropping DOWN into crypt through a real unobstructed opening above target
			for g: Vector2i in gaps:
				var gap_to_open: int = maxi(origin.position.x - g.y, g.x - origin.end.x)
				if gap_to_open > 36:
					continue
				if g.x < target.position.x - 16 or g.y > target.end.x + 16:
					continue
				# Check no solid wall blocks stepping/dropping from origin into the opening
				var band_top: int = mini(origin.position.y, FLOOR_Y) - PLAYER_HEIGHT + 1
				if origin.end.x <= g.x and _rect_blocked(world_solids, Rect2i(origin.end.x, band_top, g.x - origin.end.x, FLOOR_Y - band_top)):
					continue
				if origin.position.x >= g.y and _rect_blocked(world_solids, Rect2i(g.y, band_top, origin.position.x - g.y, FLOOR_Y - band_top)):
					continue
				var drop_lo: int = maxi(g.x, target.position.x)
				var drop_hi: int = mini(g.y, target.end.x)
				if drop_hi - drop_lo < PLAYER_WIDTH:
					continue
				# Check clear vertical drop shaft below floor lip into crypt
				var shaft_spans: Array[Vector2i] = [Vector2i(drop_lo, drop_hi)]
				for block: Rect2i in world_solids:
					if block.end.y > FLOOR_Y + 16 and block.position.y < target.position.y:
						shaft_spans = _subtract_interval(shaft_spans, block.position.x, block.end.x)
				for sp: Vector2i in shaft_spans:
					if sp.y - sp.x >= PLAYER_WIDTH:
						return true
			return false
		# Climbing / jumping UP out of sunken crypt through an unobstructed opening!
		var rise_out: int = origin.position.y - target.position.y
		for g: Vector2i in gaps:
			# 1. Climbable iron chain passing cleanly inside the unobstructed opening
			for ch: Vector3i in room.chains:
				if ch.x < g.x + CHAIN_MARGIN or ch.x > g.y - CHAIN_MARGIN:
					continue
				if ch.x < origin.position.x - 16 or ch.x > origin.end.x + 16 or origin.position.y < ch.y or origin.position.y > ch.z + 20:
					continue
				if ch.x < target.position.x - 40 or ch.x > target.end.x + 40 or target.position.y < ch.y - 28 or target.position.y > ch.z + 12 or ch.y > target.position.y - 16:
					continue
				var climb_top: int = mini(ch.y, target.position.y - PLAYER_HEIGHT)
				var climb_bot: int = mini(origin.position.y, ch.z)
				if _rect_blocked(world_solids, Rect2i(ch.x - PLAYER_WIDTH / 2, climb_top, PLAYER_WIDTH, maxi(0, climb_bot - climb_top))):
					continue
				var vault_top: int = target.position.y - PLAYER_HEIGHT + 1
				if target.position.x > ch.x and _rect_blocked(world_solids, Rect2i(ch.x, vault_top, target.position.x - ch.x, target.position.y - vault_top)):
					continue
				if target.end.x < ch.x and _rect_blocked(world_solids, Rect2i(target.end.x, vault_top, ch.x - target.end.x, target.position.y - vault_top)):
					continue
				return true
			# 2. Direct 60Hz jump up through the unobstructed shaft from a floor/perch beneath it
			var up_lo: int = maxi(origin.position.x, g.x)
			var up_hi: int = mini(origin.end.x, g.y)
			if up_hi - up_lo < MIN_OPENING_WIDTH:
				continue
			var exit_gap: int = maxi(g.x - target.end.x, target.position.x - g.y)
			if jump_reach(rise_out + 16) < maxi(0, exit_gap + 16):
				continue
			# Verify vertical shaft from origin up to target headroom has >= PLAYER_WIDTH contiguous clearance
			var up_spans: Array[Vector2i] = [Vector2i(up_lo, up_hi)]
			var asc_top: int = target.position.y - PLAYER_HEIGHT + 1
			for block: Rect2i in world_solids:
				if block.end.y > asc_top and block.position.y < origin.position.y:
					up_spans = _subtract_interval(up_spans, block.position.x, block.end.x)
			var clear_ascent: bool = false
			for sp: Vector2i in up_spans:
				if sp.y - sp.x >= MIN_OPENING_WIDTH:
					clear_ascent = true
					break
			if not clear_ascent:
				continue
			# Verify no solid wall sits between the shaft edge and the target landing surface
			var exit_top: int = target.position.y - PLAYER_HEIGHT + 1
			if target.position.x > g.y and _rect_blocked(world_solids, Rect2i(g.y, exit_top, target.position.x - g.y, FLOOR_Y - exit_top)):
				continue
			if target.end.x < g.x and _rect_blocked(world_solids, Rect2i(target.end.x, exit_top, g.x - target.end.x, FLOOR_Y - exit_top)):
				continue
			return true
		return false
	# Same zone (both above/on FLOOR_Y, or both inside sunken crypt)
	var gap: int = maxi(origin.position.x - target.end.x, target.position.x - origin.end.x)
	if jump_reach(origin.position.y - target.position.y) >= maxi(0, gap + 20):
		if _same_zone_clear(origin, target, room, world_solids, orig_sub, gap):
			return true
	# Also allow climbable chain transitions inside the same zone when unobstructed
	for ch: Vector3i in room.chains:
		if ch.x >= origin.position.x - 16 and ch.x <= origin.end.x + 16 and origin.position.y >= ch.y - 8 and origin.position.y <= ch.z + 20:
			if ch.x >= target.position.x - 24 and ch.x <= target.end.x + 24 and target.position.y >= ch.y - 24 and target.position.y <= ch.z + 16:
				if _same_zone_clear(origin, target, room, world_solids, orig_sub, 0):
					return true
	return false


static func _bfs_surfaces(start: int, surfaces: Array[Rect2i], room: Room, broken_slabs: Array[int], solids: Array[Rect2i] = []) -> Array[int]:
	var seen: Array[int] = [start]
	var cursor: int = 0
	while cursor < seen.size():
		var origin: Rect2i = surfaces[seen[cursor]]
		cursor += 1
		for i: int in surfaces.size():
			if i in seen:
				continue
			if _edge_valid(origin, surfaces[i], room, broken_slabs, solids):
				seen.append(i)
	return seen


static func _point_surface_index(point: Vector2i, surfaces: Array[Rect2i], room: Room) -> int:
	if point.y == FLOOR_Y and point == room.gates.get(room.hidden_exit, Vector2i.ZERO):
		return 0
	for i: int in surfaces.size():
		var s: Rect2i = surfaces[i]
		if s.position.y == point.y and point.x >= s.position.x + 6 and point.x <= s.end.x - 6:
			return i
	return -1


static var _reach_cache: Dictionary[String, String] = {}


static func _room_state_key(room: Room, broken_slabs: Array[int]) -> String:
	var parts := PackedStringArray([
		str(room.layout), room.kind, str(room.width), str(room.height), str(room.depth),
		"1" if not room.hidden_exit.is_empty() else "0",
		str(room.floor_segments), str(room.platforms), str(room.slabs),
		str(room.crypts), str(room.steps), str(room.chains), str(room.hazards),
		str(room.waves), str(room.spawns), str(broken_slabs)
	])
	var gate_pts := PackedStringArray()
	for dest: String in room.gates:
		gate_pts.append(("%s:%s" % ["H" if dest == room.hidden_exit else "G", str(room.gates[dest])]))
	gate_pts.sort()
	parts.append(",".join(gate_pts))
	var site_pts := PackedStringArray()
	for prop: Site in room.sites:
		site_pts.append(str(prop.at))
	parts.append(",".join(site_pts))
	return "|".join(parts)


static func valid_jumps_diag(room: Room, broken_slabs: Array[int] = []) -> String:
	var cache_key: String = _room_state_key(room, broken_slabs)
	if _reach_cache.has(cache_key):
		var cached: String = _reach_cache[cache_key]
		return "" if cached.is_empty() else ("room=%s %s" % [room.id, cached])
	var err: String = _compute_jumps_diag(room, broken_slabs)
	if _reach_cache.size() < 4096:
		_reach_cache[cache_key] = err
	return "" if err.is_empty() else ("room=%s %s" % [room.id, err])


static func _blocking_detail(target: Rect2i, solids: Array[Rect2i], seen: Array[int], surfaces: Array[Rect2i]) -> String:
	var best_block := Rect2i()
	var best_clear: int = 9999
	for s_idx: int in seen:
		var orig: Rect2i = surfaces[s_idx]
		if (orig.position.y > FLOOR_Y) != (target.position.y > FLOOR_Y):
			continue
		var x0: int = mini(orig.end.x, target.end.x)
		var x1: int = maxi(orig.position.x, target.position.x)
		if x1 <= x0:
			continue
		for b: Rect2i in solids:
			if b.end.x <= x0 or b.position.x >= x1:
				continue
			if b.position.y < target.position.y and b.end.y > target.position.y - PASSAGE_CLEARANCE:
				var clr: int = maxi(0, target.position.y - b.end.y)
				if clr < best_clear:
					best_clear = clr
					best_block = b
	if best_clear < PASSAGE_CLEARANCE:
		return " blocker=%s clearance=%d<%d" % [str(best_block), best_clear, PASSAGE_CLEARANCE]
	return ""


static func _compute_jumps_diag(room: Room, broken_slabs: Array[int]) -> String:
	var surfaces := safe_surfaces(room, broken_slabs)
	if not valid_dimensions(room):
		return "broken=%s invalid_dimensions" % str(broken_slabs)
	if surfaces.is_empty():
		return "broken=%s empty_safe_surfaces" % str(broken_slabs)
	if room.is_expanded():
		for ledge: Rect2i in room.platforms:
			if ledge.position.y < room.bounds().position.y + 68 or ledge.position.y >= FLOOR_Y:
				return "broken=%s bad_ledge=%s" % [str(broken_slabs), str(ledge)]
		for crypt: Rect2i in room.crypts:
			if crypt.size.x < 96 or crypt.size.y < 48 or crypt.end.y > room.bounds().end.y - 32:
				return "broken=%s bad_crypt=%s" % [str(broken_slabs), str(crypt)]
		for spawn: Vector3i in room.spawns:
			if spawn.x < 24 or spawn.x > room.walk_end() - 8 or spawn.y <= room.bounds().position.y or spawn.y > room.bottom_floor():
				return "broken=%s bad_spawn=%s" % [str(broken_slabs), str(spawn)]
			if spawn.z < GUARD or spawn.z > (CRYO_SLIME if room.layout == SEAMLESS_V4 else MAGE):
				return "broken=%s bad_spawn_kind=%s" % [str(broken_slabs), str(spawn)]
		if room.kind == AMBUSH:
			if room.waves.size() not in [2,3] or room.wave_end(room.waves.size()-1) != room.spawns.size():
				return "broken=%s bad_waves" % str(broken_slabs)
			for index: int in room.waves.size():
				if room.waves[index] < 1 or (index > 0 and room.waves[index] <= room.waves[index-1]):
					return "broken=%s bad_wave_order" % str(broken_slabs)
	var solids: Array[Rect2i] = _solid_world_rects(room, broken_slabs)
	for s_idx: int in broken_slabs:
		if s_idx < 0 or s_idx >= room.slabs.size():
			return "broken=%s invalid_slab_index=%d" % [str(broken_slabs), s_idx]
		var slab: Rect2i = room.slabs[s_idx]
		if slab.position.y == FLOOR_Y and _open_slab_gaps(room, broken_slabs, s_idx, solids).is_empty():
			return "broken=%s blocked_slab_opening=%s" % [str(broken_slabs), str(slab)]
	for c: Rect2i in room.crypts:
		var leaks: Array[Vector2i] = _unsealed_crypt_gaps(room, broken_slabs, c, solids)
		if not leaks.is_empty():
			return "broken=%s unsealed_crypt_gap=%s" % [str(broken_slabs), str(leaks[0])]
	for i: int in surfaces.size():
		var target: Rect2i = surfaces[i]
		if target.size.x < PLAYER_WIDTH + 2 or target.position.x < 16 or target.end.x > room.walk_end():
			return "broken=%s bad_surface=%s" % [str(broken_slabs), str(target)]
	var seen: Array[int] = _bfs_surfaces(0, surfaces, room, broken_slabs, solids)
	# Verify all non-crypt surfaces are reachable in every state, AND crypt surfaces
	# are sealed when slabs are intact vs reachable + returnable when broken!
	for i: int in surfaces.size():
		var s: Rect2i = surfaces[i]
		var in_crypt: bool = s.position.y > FLOOR_Y
		if not in_crypt:
			if i not in seen:
				return "broken=%s start=%s unreachable_surface=%s%s" % [str(broken_slabs), str(surfaces[0]), str(s), _blocking_detail(s, solids, seen, surfaces)]
		else:
			var crypt_open: bool = _crypt_is_open(room, broken_slabs, s, solids)
			if crypt_open:
				if i not in seen:
					return "broken=%s start=%s unreachable_crypt=%s%s" % [str(broken_slabs), str(surfaces[0]), str(s), _blocking_detail(s, solids, seen, surfaces)]
				# Returnability check: must be able to return from this crypt surface back to main entry surface 0!
				var back: Array[int] = _bfs_surfaces(i, surfaces, room, broken_slabs, solids)
				if 0 not in back:
					return "broken=%s start=%s no_return_to=%s" % [str(broken_slabs), str(s), str(surfaces[0])]
			else:
				if i in seen:
					return "broken=%s start=%s leaked_sealed_crypt=%s" % [str(broken_slabs), str(surfaces[0]), str(s)]
	# Every door and pickup must be supported on a valid surface (and reachable in its required state).
	for dest: String in room.gates:
		var gp: Vector2i = room.gates[dest]
		if gp == room.gates.get(room.hidden_exit, Vector2i.ZERO):
			if gp.y != FLOOR_Y or gp.x <= room.wall_x() + 16 or gp.x > room.width - 24:
				return "broken=%s bad_secret_gate=%s" % [str(broken_slabs), str(gp)]
			continue
		var gi: int = _point_surface_index(gp, surfaces, room)
		if gi < 0 or gi not in seen:
			return "broken=%s start=%s unreachable_gate=%s(%s)" % [str(broken_slabs), str(surfaces[0]), dest, str(gp)]
	for prop: Site in room.sites:
		var pi: int = _point_surface_index(prop.at, surfaces, room)
		if pi < 0:
			return "broken=%s unsupported_site=%s(%s)" % [str(broken_slabs), String(prop.kind), str(prop.at)]
		var in_crypt: bool = prop.at.y > FLOOR_Y
		if not in_crypt and pi not in seen:
			return "broken=%s start=%s unreachable_site=%s(%s)" % [str(broken_slabs), str(surfaces[0]), String(prop.kind), str(prop.at)]
		if in_crypt and _crypt_is_open(room, broken_slabs, Rect2i(prop.at.x, prop.at.y, 1, 1), solids) and pi not in seen:
			return "broken=%s start=%s unreachable_crypt_site=%s(%s)" % [str(broken_slabs), str(surfaces[0]), String(prop.kind), str(prop.at)]
	return ""


static func valid_jumps(room: Room, broken_slabs: Array[int] = []) -> bool:
	return valid_jumps_diag(room, broken_slabs).is_empty()


static func valid_room_states_diag(room: Room) -> String:
	var err: String = valid_jumps_diag(room, [])
	if not err.is_empty():
		return err
	if room.slabs.is_empty():
		return ""
	var all_broken: Array[int] = []
	for s_idx: int in room.slabs.size():
		all_broken.append(s_idx)
		err = valid_jumps_diag(room, [s_idx])
		if not err.is_empty():
			return err
	if all_broken.size() > 1:
		err = valid_jumps_diag(room, all_broken)
		if not err.is_empty():
			return err
	return ""


static func valid_room_states(room: Room) -> bool:
	return valid_room_states_diag(room).is_empty()


func valid() -> bool:
	last_error = ""
	if not valid_graph():
		last_error = "seed=%d invalid_room_graph" % last_seed
		return false
	for room: Room in rooms.values():
		var err: String = valid_room_states_diag(room)
		if not err.is_empty():
			last_error = "seed=%d %s" % [last_seed, err]
			return false
	return true
