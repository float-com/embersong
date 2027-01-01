extends RefCounted
## Layout 4. An act is a landmark inside one physics world. Only links
## between rooms change the scene or create a new visit/checkpoint.
const G = preload("res://src/core/dungeon_generator.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Tools = preload("res://src/core/gadget_catalog.gd")
const ACT_NAMES := {
	G.START: ["月渡残桥", "夜竹林", "沉灯古亭", "三生祠"],
	G.BAMBOO_HALL: ["听风栈", "伏油道", "双檐阁", "夜行市"],
	G.AMBUSH: ["石鼓门", "断旗台", "镇魂庭"]
}


static func build(g: G) -> void:
	var bank := _wing(g,G.START,Vector2i.ZERO)
	var grove := _wing(g,G.BAMBOO_HALL,Vector2i.RIGHT)
	_ferry(g,bank)
	_gallery(g,grove)
	var pagoda := g._new_room(G.PAGODA_TOWER,Vector2i(2,0))
	_switchback(g,pagoda)
	var court := _wing(g,G.AMBUSH,Vector2i(2,-1))
	_siege(g,court)
	var pass_room := g._new_room(G.BOSS_GATE,Vector2i(3,-1))
	var detour := Vector2i.DOWN if bank.variant%2 else Vector2i.UP
	var curse := g._new_room(G.CURSED_CHEST,detour)
	var stack := g._new_room(G.SHAFT,-detour)
	_switchback(g,stack)
	var vault := g._new_room(G.SECRET,Vector2i(1,1))
	var peak := g._new_room(G.ELITE,Vector2i(2,-2))
	g.gate_id = pass_room.id
	g.secret_id = vault.id
	grove.hidden_exit = vault.id
	g._connect(bank,grove,Vector2i(bank.width-48,240))
	g._connect(grove,pagoda,Vector2i(grove.width-156,240))
	var summit: Rect2i = pagoda.platforms.back()
	g._connect(pagoda,court,Vector2i(summit.get_center().x,summit.position.y))
	g._connect(court,pass_room,Vector2i(court.width-48,240))
	g._connect(bank,curse if bank.variant%2 else stack,Vector2i(bank.acts[1]+328,88))
	g._connect(bank,stack if bank.variant%2 else curse,Vector2i(bank.acts[3]+168,96))
	g._connect(grove,vault,Vector2i(grove.width-48,240))
	g._connect(court,peak,Vector2i(court.acts[2]+384,88))
	if g.expanded_arsenal:
		_distribute(g)


static func _distribute(g: G) -> void:
	# A separate deck: no draw here changes platforms, elites or room variants.
	# The first table, gallery and shop never repeat one another's featured gear.
	var dealer := RandomNumberGenerator.new()
	dealer.seed = g.last_seed ^ 0x45C24F
	var offers: Array[StringName] = Weapons.ROLLABLE.duplicate()
	offers.erase(Weapons.MAIN_ID)
	for room: G.Room in g.rooms.values():
		for site: G.Site in room.sites:
			if site.kind in [&"weapon", &"shop"]:
				site.item = offers.pop_at(dealer.randi_range(0, offers.size() - 1))
			elif site.rank > 0 and site.item in Weapons.MAINS:
				site.item = Weapons.ROLLABLE[dealer.randi_range(0, Weapons.ROLLABLE.size() - 1)]


static func _wing(g: G, kind: String, cell: Vector2i) -> G.Room:
	var room := g._new_room(kind,cell,false)
	room.width = 0
	room.height = 336 + room.variant * 16
	for i: int in ACT_NAMES[kind].size():
		room.acts.append(room.width)
		room.width += 640 + 16 * g._rng.randi_range(0,5)
	return room


static func _switchback(g: G, room: G.Room) -> void:
	# Offset only empty relay boards, never the heal or the exit.
	for i: int in [1,4]:
		var board := room.platforms[i]
		board.position.x += 16 if board.get_center().x > room.width / 2 else -16
		room.platforms[i] = board
	var cache: Rect2i = room.platforms[-2]
	g._treasure(room,&"cache",cache.get_center().x,1,cache.position.y)


static func _crypt(room: G.Room, x: int, dual: bool) -> void:
	room.depth = G.CRYPT_DEPTH
	room.floor_segments = [Rect2i(16,240,x-16,16),Rect2i(x+64,240,room.width-x-80,16)]
	room.slabs.append(Rect2i(x,240,64,16))
	room.crypts.append(Rect2i(x-48,256,192,64))
	room.steps = [Rect2i(x-44,224,36,16),Rect2i(x-48,304,32,16),Rect2i(x-16,282,40,16)]
	room.chains.append(Vector3i(x+32,204,316))
	if dual:
		room.site(&"scroll_dual",x+108,&"0_2",0,320)
	else:
		room.site(&"scroll",x+108,&"tri",0,320)


static func _pack(room: G.Room, act: int, spots: Array[Vector3i]) -> void:
	for point: Vector3i in spots:
		room.spawns.append(point + Vector3i(room.acts[act],0,0))


static func _ferry(g: G, r: G.Room) -> void:
	# A safe equipment apron, then a long board high enough for a direct third jump.
	r.site(&"weapon",213,g._loot[0])
	r.site(&"gadget",347,Tools.LANTERN)
	r.site(&"poem",462,G.LORE[0])
	r.ledge(128,168,128)
	r.ledge(320,88,240)
	r.site(&"scroll",380,&"tri",0,88)
	_pack(r,0,[Vector3i(490,239,G.PYRO_SLIME),Vector3i(548,239,G.TORCH_BRUTE),
		Vector3i(600,152,G.WISP),Vector3i(623,239,G.GUARD)])
	var x := r.acts[1]
	r.ledge(x+48,176,144)
	r.ledge(x+232,88,192)
	r.ledge(x+448,144,144)
	r.chains.append(Vector3i(x+272,76,236))
	r.hazards.append(Vector3i(x+218,240,G.SPIKES))
	_pack(r,1,[Vector3i(92,239,G.CRYO_SLIME),Vector3i(154,175,G.STONE_SLINGER),
		Vector3i(322,239,G.SHIELD),Vector3i(406,128,G.BAT),Vector3i(548,143,G.ARCHER)])
	x = r.acts[2]
	_crypt(r,x+272,false)
	r.ledge(x+32,160,160)
	r.ledge(x+192,80,224)
	r.ledge(x+448,144,160)
	r.terraces.append(r.platforms[-1])
	r.site(&"heal",x+114)
	r.site(&"gadget",x+510,Tools.SEAL,0,144)
	_pack(r,2,[Vector3i(66,159,G.STONE_SLINGER),Vector3i(169,239,G.GUARD),
		Vector3i(278,79,G.PYRO_SLIME),Vector3i(374,117,G.BAT),
		Vector3i(434,239,G.TORCH_BRUTE),Vector3i(573,239,G.MAGE)])
	x = r.acts[3]
	r.ledge(x-32,176,128)
	r.ledge(x+96,96,144)
	r.ledge(x+304,152,144)
	r.chains.append(Vector3i(x+396,136,236))
	_pack(r,3,[Vector3i(44,239,G.CRYO_SLIME),Vector3i(152,239,G.GUARD),
		Vector3i(246,119,G.WISP if r.variant<2 else G.BAT),Vector3i(311,239,G.SHIELD)])
	r.site(&"altar",r.width-224)
	r.offerings = g._altar_pool()
	r.site(&"heal",r.width-130)


static func _gallery(g: G, r: G.Room) -> void:
	r.ledge(144,168,160)
	r.ledge(288,88,240)
	r.ledge(480,176,144)
	r.chains.append(Vector3i(338,76,236))
	r.site(&"weapon",164,g._loot[1])
	g._treasure(r,&"cache",442,1,88)
	_pack(r,0,[Vector3i(273,239,G.TORCH_BRUTE),Vector3i(360,87,G.STONE_SLINGER),
		Vector3i(392,239,G.CRYO_SLIME if r.variant%2 else G.PYRO_SLIME),Vector3i(494,120,G.BAT),Vector3i(573,239,G.GUARD)])
	var x := r.acts[1]
	r.ledge(x+16,160,128)
	r.ledge(x+192,112,128)
	r.ledge(x+336,168,112)
	r.ledge(x+448,80,176)
	r.hazards = [Vector3i(x+184,240,G.FIRE),Vector3i(x+474,240,G.SPIKES)]
	r.site(&"scroll_dual",x+536,&"1_2",0,80)
	_pack(r,1,[Vector3i(96,159,G.ARCHER),Vector3i(128,239,G.PYRO_SLIME),
		Vector3i(288,239,G.SHIELD),Vector3i(380,239,G.PYRO_SLIME),
		Vector3i(423,133,G.WISP if r.variant<2 else G.BAT),Vector3i(566,239,G.MAGE)])
	if r.variant in [1,3]:
		_pack(r,1,[Vector3i(345,104,G.BAT)])
	x = r.acts[2]
	r.ledge(x+32,176,144)
	r.ledge(x+112,88,128)
	r.ledge(x+320,88,272)
	r.ledge(x+464,172,128)
	r.terraces.append(r.platforms[-4])
	r.chains.append(Vector3i(x+420,74,236))
	_crypt(r,x+224,true)
	r.site(&"gadget",x+516,Tools.BOMB,0,88)
	_pack(r,2,[Vector3i(104,239,G.CRYO_SLIME),Vector3i(146,87,G.STONE_SLINGER),
		Vector3i(286,150,G.BAT),Vector3i(401,239,G.TORCH_BRUTE),Vector3i(562,239,G.GUARD)])
	x = r.acts[3]
	r.ledge(x-32,160,128)
	r.ledge(x+112,96,144)
	r.ledge(x+336,144,128)
	_pack(r,3,[Vector3i(34,239,G.PYRO_SLIME),Vector3i(116,239,G.GUARD),
		Vector3i(180,95,G.ARCHER if r.variant<2 else G.STONE_SLINGER)])
	r.site(&"altar",r.width-424)
	r.offerings = g._altar_pool()
	r.site(&"shop",r.width-351,g._loot[3],35)
	r.site(&"reforge",r.width-278,&"reforge")
	r.site(&"heal",r.width-216)


static func _siege(g: G, r: G.Room) -> void:
	# Clearing each forward group arms the next. All exits share the same seal.
	r.waves = [4,5,6]
	r.site(&"weapon",123,g._loot[2])
	r.ledge(176,176,128)
	r.ledge(368,112,208)
	r.terraces.append(r.platforms[-1])
	_pack(r,0,[Vector3i(318,239,G.TORCH_BRUTE),Vector3i(408,111,G.STONE_SLINGER),
		Vector3i(488,239,G.PYRO_SLIME),Vector3i(566,157,G.BAT)])
	var x := r.acts[1]
	r.ledge(x+16,160,160)
	r.ledge(x+224,80,224)
	r.ledge(x+480,168,144)
	r.hazards.append(Vector3i(x+216,240,G.FIRE))
	r.site(&"heal",x+386,&"",0,80)
	_pack(r,1,[Vector3i(92,239,G.SHIELD),Vector3i(158,159,G.ARCHER),
		Vector3i(285,239,G.CRYO_SLIME if r.variant<2 else G.PYRO_SLIME),Vector3i(396,120,G.WISP),Vector3i(494,239,G.TORCH_BRUTE)])
	x = r.acts[2]
	r.ledge(x+64,168,176)
	r.ledge(x+288,88,192)
	r.ledge(x+464,176,112)
	r.chains.append(Vector3i(x+336,70,236))
	_pack(r,2,[Vector3i(68,239,G.GUARD),Vector3i(158,167,G.STONE_SLINGER),
		Vector3i(228,239,G.PYRO_SLIME),Vector3i(329,126,G.BAT),
		Vector3i(392,239,G.SHIELD),Vector3i(494,239,G.MAGE)])
	r.site(&"heal",r.width-126)


static func valid_graph(g: G) -> bool:
	var kinds: Array[String] = []
	var cells: Array[Vector2i] = []
	var services: Array[StringName] = []
	var poems: Array[StringName] = []
	var population := 0
	var wings := 0
	var seals := 0
	var crypts := 0
	if g.rooms.size() not in [7,8,9] or not g.rooms.has(G.ENTRY) or g.rooms[G.ENTRY].kind != G.START:
		return false
	for r: G.Room in g.rooms.values():
		if r.cell in cells or r.layout != G.SEAMLESS_V4:
			return false
		cells.append(r.cell)
		kinds.append(r.kind)
		if r.kind in [G.SECRET,G.BOSS_GATE,G.ELITE,G.CURSED_CHEST] and r.gates.size()!=1:
			return false
		if not r.hidden_exit.is_empty():
			if r.hidden_exit != g.secret_id or not r.gates.has(g.secret_id) or r.gates[g.secret_id].x <= r.wall_x()+16:
				return false
			seals += 1
		for dest: String in r.gates:
			if not g.rooms.has(dest) or not g.rooms[dest].gates.has(r.id) or (g.rooms[dest].cell-r.cell).length_squared()!=1:
				return false
		for s: G.Site in r.sites:
			services.append(s.kind)
			if s.kind==&"poem": poems.append(s.item)
		crypts += r.crypts.size()
		population += r.spawns.size()
		if r.is_wing():
			wings += 1
			if r.acts.size() not in [3,4] or r.acts.front()!=0 or not G.valid_dimensions(r):
				return false
			for i: int in r.acts.size():
				var edge := r.acts[i+1] if i+1<r.acts.size() else r.width
				if edge-r.acts[i] < 480 or not r.spawns.any(func(p: Vector3i) -> bool: return r.act_index(p.x)==i):
					return false
	for kind: String in [G.BAMBOO_HALL,G.PAGODA_TOWER,G.SHAFT,G.AMBUSH,G.BOSS_GATE,G.CURSED_CHEST,G.ELITE,G.SECRET]:
		if kind not in kinds:
			return false
	for tag: StringName in [&"shop",&"reforge",&"altar",&"vault_speed",&"vault_chain",&"finish",&"curse",&"spoils"]:
		if tag not in services:
			return false
	for poem: StringName in G.LORE:
		if poem not in poems:
			return false
	var open := g.reachable(false)
	return wings in [3,4] and population >= 50 and crypts>=2 and seals==1 and g.gate_id in open and g.secret_id not in open and open.size()==g.rooms.size()-1 and g.reachable().size()==g.rooms.size()
