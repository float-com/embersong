extends RefCounted
## The generator owns the geometry. Physics, the door prompts, the map, save
## validation and the jump verifier consume these same integer coordinates.

const C = preload("res://src/core/combat_constants.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")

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
const LORE: Array[StringName] = [&"moon_ferry", &"bamboo_guest", &"sea_lights"]

class Site extends RefCounted:
	var kind: StringName
	var at: Vector2i
	var item: StringName
	var price: int

	func _init(type: StringName, point: Vector2i, contents: StringName, cost: int) -> void:
		kind = type
		at = point
		item = contents
		price = cost


class Room extends RefCounted:
	var id: String
	var kind: String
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

	func top() -> int:
		var height: int = FLOOR_Y
		for platform: Rect2i in platforms:
			height = mini(height, platform.position.y)
		return height

	func terrain() -> Array[Rect2i]:
		var floor_tile := Rect2i(16, FLOOR_Y, WIDTH - 32, 16)
		# No jump depends on crossing the sealed wall.
		if not hidden_exit.is_empty():
			floor_tile.size.x = WALL_X - 16
		var surfaces: Array[Rect2i] = [floor_tile]
		surfaces.append_array(platforms)
		return surfaces

	func serialize() -> Dictionary:
		var map: Dictionary = {
			"kind": kind, "cell": [cell.x, cell.y], "variant": variant, "hidden_exit": hidden_exit,
			"gates": {}, "platforms": [], "spawns": [], "sites": [], "offerings": []
		}
		for dest: String in gates:
			map.gates[dest] = [gates[dest].x, gates[dest].y]
		for tile: Rect2i in platforms:
			map.platforms.append([tile.position.x, tile.position.y, tile.size.x])
		for spot: Vector3i in spawns:
			map.spawns.append([spot.x, spot.y, spot.z])
		for prop: Site in sites:
			map.sites.append([String(prop.kind), prop.at.x, prop.at.y, String(prop.item), prop.price])
		for relic: StringName in offerings:
			map.offerings.append(String(relic))
		return map


var rooms: Dictionary[String, Room] = {}
var gate_id: String
var secret_id: String
var _rng := RandomNumberGenerator.new()
var _occupied: Dictionary[Vector2i, bool] = {}
var _loot: Array[StringName] = []


static func shop_stock(featured: StringName) -> Array[StringName]:
	return [featured, Weapons.MAIN_ID, Weapons.OFF_ID, Gadgets.BOMB, Gadgets.LANTERN, Gadgets.SEAL]


func generate(run_seed: int) -> Dictionary[String, Room]:
	_rng.seed = run_seed
	rooms.clear()
	_occupied.clear()
	_loot = [Weapons.BANE, Weapons.BLADES, Weapons.FAN, Weapons.SCYTHE]
	for index: int in range(_loot.size() - 1, 0, -1):
		var pick: int = _rng.randi_range(0, index)
		var held: StringName = _loot[index]
		_loot[index] = _loot[pick]
		_loot[pick] = held
	# Ten distinct rooms guarantee both risk branches AND a separate secret.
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


func _new_room(type: String, cell: Vector2i) -> Room:
	var room := Room.new()
	room.kind = type
	room.id = "r%d" % rooms.size()
	room.cell = cell
	room.variant = _rng.randi_range(0, 3)
	rooms[room.id] = room
	_occupied[cell] = true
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
		portal = Vector2i(592, FLOOR_Y)
	elif host.kind == SHAFT:
		var ledge: Rect2i = host.platforms[1]
		portal = Vector2i(ledge.get_center().x, ledge.position.y)
	elif host.kind == BAMBOO:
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
			room.offerings = Relics.draw(_rng)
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
	if rooms.size() < 9 or rooms.size() > 12 or not rooms.has(ENTRY) or rooms[ENTRY].kind != START:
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
			if room.hidden_exit != secret_id or not room.gates.has(secret_id) or room.gates[secret_id].x <= WALL_X + 16:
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


static func valid_jumps(room: Room) -> bool:
	var surfaces: Array[Rect2i] = room.terrain()
	var seen: Array[int] = [0]
	var cursor: int = 0
	while cursor < seen.size():
		var origin: Rect2i = surfaces[seen[cursor]]
		cursor += 1
		for i: int in range(1, surfaces.size()):
			if i in seen:
				continue
			var target: Rect2i = surfaces[i]
			if target.size.x < 24 or target.position.x < 16 or target.end.x > surfaces[0].end.x:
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
		if point.y == FLOOR_Y and point.x >= 24 and point.x <= WIDTH - 24:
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
