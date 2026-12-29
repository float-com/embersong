extends RefCounted
## The generator owns the geometry. Physics, the door prompts, the map, save
## validation and the jump verifier consume these same integer coordinates.

const C = preload("res://src/core/combat_constants.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")

const LEGACY: int = 1
const CURRENT: int = 2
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
const ENTRY: String = "r0"
const GUARD: int = 1
const WISP: int = 2
const GOLEM: int = 3
const ARCHER: int = 4
const BAT: int = 5
const SHIELD: int = 6
const MAGE: int = 7
const SPIKES: int = 1
const FIRE: int = 2
const DANGER_HALF: int = 22
const MONSTERS: Array[String] = ["巡夜阴兵","幽冥灯灵","赤面石魁","荒冢骨弓","赤煞扑翼","缚魂盾卫","冥火咒师"]
const LORE: Array[StringName] = [&"moon_ferry", &"bamboo_guest", &"sea_lights"]

class Site extends RefCounted:
	var kind: StringName
	var at: Vector2i
	var item: StringName
	var price: int
	var rank: int = 0
	var affix: StringName = &""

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
	var layout: int = CURRENT
	var hazards: Array[Vector3i] = []
	var waves: Array[int] = []
	var cell: Vector2i
	var variant: int
	var gates: Dictionary[String, Vector2i] = {}
	var platforms: Array[Rect2i] = []
	var spawns: Array[Vector3i] = []
	var sites: Array[Site] = []
	var offerings: Array[StringName] = []
	var hidden_exit: String = ""

	func site(type: StringName, x: int, item: StringName = &"", price: int = 0, y: int = FLOOR_Y) -> void:
		sites.append(Site.new(type, Vector2i(x, y), item, price))

	func ledge(x: int, y: int, width: int = 112) -> void:
		platforms.append(Rect2i(x, y, width, 16))

	func bounds() -> Rect2i:
		# The stone paving stays on one shared Y datum across all templates.
		return Rect2i(0, 288 - height, width, height)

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

	func ground_below(point: Vector2) -> float:
		var floor_y: float = FLOOR_Y
		for platform: Rect2i in platforms:
			if point.x >= platform.position.x and point.x < platform.end.x and point.y <= platform.position.y + 1:
				floor_y = minf(floor_y, platform.position.y)
		return floor_y

	func top() -> int:
		var height: int = FLOOR_Y
		for platform: Rect2i in platforms:
			height = mini(height, platform.position.y)
		return height

	func terrain() -> Array[Rect2i]:
		var floor_tile := Rect2i(16, FLOOR_Y, walk_end() - 16, 16)
		var surfaces: Array[Rect2i] = [floor_tile]
		surfaces.append_array(platforms)
		return surfaces

	func serialize() -> Dictionary:
		var map: Dictionary = {
			"kind": kind, "cell": [cell.x, cell.y], "variant": variant, "hidden_exit": hidden_exit,
			"gates": {}, "platforms": [], "spawns": [], "sites": [], "offerings": []
		}
		if layout == CURRENT:
			map["width"] = width
			map["height"] = height
			map["waves"] = waves.duplicate()
			map["hazards"] = []
			for trap: Vector3i in hazards:
				map.hazards.append([trap.x, trap.y, trap.z])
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
			map.sites.append(fields)
		for relic: StringName in offerings:
			map.offerings.append(String(relic))
		return map


var rooms: Dictionary[String, Room] = {}
var layout: int = CURRENT
var _offered: Array[StringName] = []
var gate_id: String
var secret_id: String
var _rng := RandomNumberGenerator.new()
var _occupied: Dictionary[Vector2i, bool] = {}
var _loot: Array[StringName] = []


static func shop_stock(featured: StringName) -> Array[StringName]:
	return [featured, Weapons.MAIN_ID, Weapons.OFF_ID, Gadgets.BOMB, Gadgets.LANTERN, Gadgets.SEAL]


func generate(run_seed: int, version: int = CURRENT) -> Dictionary[String, Room]:
	layout = version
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
	if layout == CURRENT:
		_build_floor()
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


func _new_room(type: String, cell: Vector2i) -> Room:
	var room := Room.new()
	room.kind = type
	room.layout = layout
	room.id = "r%d" % rooms.size()
	room.cell = cell
	room.variant = _rng.randi_range(0, 3)
	rooms[room.id] = room
	_occupied[cell] = true
	if layout == CURRENT:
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
	elif host.kind in [BAMBOO, BAMBOO_HALL] or (host.kind == AMBUSH and layout == CURRENT):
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
	if room.kind in [BAMBOO_HALL, AMBUSH, ELITE]:
		return room.width >= 960 and room.width <= 1280 and room.height >= 320 and room.height <= 384
	if room.vertical():
		return room.width >= 640 and room.width <= 800 and room.height >= 480 and room.height <= 600
	return room.width == 640 and room.height == 288


# Split the ground at each hazard, leaving a full player radius as margin.
# Verify the safe islands even if the periodic traps are always active.
static func safe_surfaces(room: Room) -> Array[Rect2i]:
	var safe: Array[Rect2i] = []
	var left: int = 16
	for trap: Vector3i in room.hazards:
		var right: int = trap.x - DANGER_HALF - 8
		if trap.z not in [SPIKES,FIRE] or trap.y != FLOOR_Y or right - left < 48:
			return []
		safe.append(Rect2i(left,FLOOR_Y,right-left,16))
		left = trap.x + DANGER_HALF + 8
	if room.walk_end() - left < 48:
		return []
	safe.append(Rect2i(left,FLOOR_Y,room.walk_end() - left,16))
	safe.append_array(room.platforms)
	return safe


static func valid_jumps(room: Room) -> bool:
	var surfaces := safe_surfaces(room)
	if not valid_dimensions(room) or surfaces.is_empty():
		return false
	if room.layout == CURRENT:
		for ledge: Rect2i in room.platforms:
			if ledge.position.y < room.bounds().position.y + 68 or ledge.position.y >= FLOOR_Y:
				return false
		for spawn: Vector3i in room.spawns:
			if spawn.x < 24 or spawn.x > room.walk_end() - 8 or spawn.y <= room.bounds().position.y or spawn.y > FLOOR_Y:
				return false
			if spawn.z < GUARD or spawn.z > MAGE:
				return false
		if room.kind == AMBUSH:
			if room.waves.size() not in [2,3] or room.wave_end(room.waves.size()-1) != room.spawns.size():
				return false
			for index: int in room.waves.size():
				if room.waves[index] < 1 or (index > 0 and room.waves[index] <= room.waves[index-1]):
					return false
	var seen: Array[int] = [0]
	var cursor: int = 0
	while cursor < seen.size():
		var origin: Rect2i = surfaces[seen[cursor]]
		cursor += 1
		for i: int in range(1, surfaces.size()):
			if i in seen:
				continue
			var target: Rect2i = surfaces[i]
			if target.size.x < 24 or target.position.x < 16 or target.end.x > room.walk_end():
				return false
			var gap: int = maxi(origin.position.x - target.end.x, target.position.x - origin.end.x)
			if jump_reach(origin.position.y - target.position.y) >= maxi(0, gap + 20):
				seen.append(i)
	if seen.size() != surfaces.size():
		return false
	# Every door and pickup must be supported, including the concealed door
	# on the continuation of the floor past the shattered section.
	var points: Array[Vector2i] = room.gates.values()
	for prop: Site in room.sites:
		points.append(prop.at)
	for point: Vector2i in points:
		if point.y == FLOOR_Y and point.x >= 24 and point.x <= room.width - 24:
			if point.x >= room.walk_end() and point != room.gates.get(room.hidden_exit, Vector2i.ZERO):
				return false
			for trap: Vector3i in room.hazards:
				if absi(trap.x-point.x) < DANGER_HALF + 12:
					return false
			continue
		var supported: bool = false
		for surface: Rect2i in surfaces:
			if surface.position.y == point.y and point.x >= surface.position.x + 8 and point.x <= surface.end.x - 8:
				supported = true
		if not supported:
			return false
	return true


func valid() -> bool:
	if not valid_graph():
		return false
	for room: Room in rooms.values():
		if not valid_jumps(room):
			return false
	return true
