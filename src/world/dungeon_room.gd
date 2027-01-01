extends "res://src/world/night_stage.gd"
## A single live room. Crossings replace it as a unit, so an old projectile,
## light, camera or AI cannot tick in the next encounter.

const C = preload("res://src/core/combat_constants.gd")
const Spirit = preload("res://src/art/spirit_effect.gd")
const Architecture = preload("res://src/art/night_architecture.gd")
const BiomeArt = preload("res://src/art/biome_art.gd")
const ClimbChain = preload("res://src/world/climb_chain.gd")
const BreakableFloor = preload("res://src/world/breakable_floor.gd")
const Vault = preload("res://src/art/vault_art.gd")
const Field = preload("res://src/world/hazard_field.gd")
const Pickup = preload("res://src/world/spirit_pickup.gd")
const Generator = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Wisp = preload("res://src/entities/projectiles/wisp_projectile.gd")
const Gadget = preload("res://src/entities/projectiles/gadget_projectile.gd")
const Ranged = preload("res://src/entities/projectiles/ranged_volley.gd")
const Volley = preload("res://src/entities/projectiles/fan_volley.gd")
const Decor = preload("res://src/art/dungeon_art.gd")
const Effect = preload("res://src/art/combat_effect.gd")
const Trail = preload("res://src/entities/player/pixel_trail.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")

signal reward_received(coins: int, crystals: int, elite: bool)
signal passage_opened
signal enemy_fallen(elite: bool)
signal wave_changed(wave: int)
signal pickups_settled

class Point extends RefCounted:
	var at: Vector2
	var type: StringName
	var name: String
	var key: String
	var dest: String = ""
	var item: StringName
	var price: int
	var rank: int = 0
	var affix: StringName = &""
	var synergies: Array[StringName] = []
	var image: Sprite2D
	var glow: PointLight2D
	var used: bool = false


var field: Field
var pickups: Array[Pickup] = []
var chains: Array[ClimbChain] = []
var slabs: Array[BreakableFloor] = []
var _sconce_lights: Array[PointLight2D] = []
var _save_delay: float = 0
var run: Run
var room: Generator.Room
var foes: Array[Enemy] = []
var points: Array[Point] = []
var _wall: StaticBody2D
var _fissure: Sprite2D
var _festival: Array[Sprite2D] = []
var _banners: Array[Sprite2D] = []
var _incense: Array[Vector2] = []


func _ready() -> void:
	room = run.room()
	stage_width = room.width
	if room.is_expanded():
		stage_bounds = Rect2(room.bounds())
	elif room.kind == Generator.SHAFT:
		ceiling = room.top() - 20
	_build_stage()
	_scenery()
	_masonry()
	_spawn_hero()
	if room.is_expanded():
		field = Field.new()
		field.configure(run,player,foes)
		add_child(field)
		for drop: Dictionary in run.visit().drops:
			var item := Pickup.new()
			item.resume(drop,player)
			pickups.append(item)
			item.collected.connect(_collect.bind(item))
	_spawn_enemies()
	_resume_combat()
	_build_points()
	_setup_camera()
	_update_encounters()
	GameEvents.screen_shake.connect(_shake)
	player.swing_opened.connect(_on_swing)


func _setup_camera() -> void:
	camera = Camera2D.new()
	if stage_bounds.has_area():
		camera.limit_left = int(stage_bounds.position.x)
		camera.limit_top = int(stage_bounds.position.y)
		camera.limit_right = int(stage_bounds.end.x)
		camera.limit_bottom = int(stage_bounds.end.y)
	add_child(camera)
	camera.make_current()
	_update_camera(0, true)
	camera.force_update_scroll()


func _scenery() -> void:
	var tint: Color = [Color("#c1d9eb"),Color("#bcc8fa"),Color("#b4e2d8"),Color("#dfc6d1")][room.variant]
	match room.kind:
		Generator.ELITE, Generator.CURSED_CHEST, Generator.AMBUSH:
			tint = Color("#d899a9")
		Generator.ALTAR, Generator.SECRET:
			tint = Color("#9adee4")
		Generator.BOSS_GATE:
			tint = Color("#f1bfad")
	_sky._panorama.self_modulate = tint
	_sky._panorama.flip_h = room.variant == 3
	_sky.vertical = room.vertical()
	_sky.travel_width = stage_width
	var indoor: bool = false
	if room.has_craft():
		var biome_id: int = room.sub_biome()
		indoor = biome_id == Generator.BIOME_INDOOR
		_sky.configure_biome(biome_id, Rect2(room.bounds()), run.run_seed + room.variant * 41)
		_sky.frame_room(room.gates.values(),room.kind in [Generator.AMBUSH,Generator.ELITE],room.variant)
		if room.is_wing():
			_sky.frame_wing(room.acts,room.kind==Generator.BAMBOO_HALL)
		var ambient := get_node_or_null("NightAmbient") as CanvasModulate
		var moon := get_node_or_null("Moonlight") as DirectionalLight2D
		if ambient != null:
			if indoor:
				ambient.color = Color("#2e2944")
			elif biome_id == Generator.BIOME_TOWER:
				ambient.color = Color("#3c3756")
			else:
				ambient.color = Color("#4a4362")
		if moon != null:
			moon.energy = 0.24 if indoor else (0.50 if biome_id == Generator.BIOME_TOWER else 0.65)
	_landmarks()
	if indoor:
		_indoor_sconces()
		_weathered_details(true)
	else:
		for x: int in range(22, room.width-39, 48):
			var rail := _picture(_terrain, Props.railing(), Vector2(x,213))
			rail.modulate = Color("#a88caf")
			if (x + room.variant) % 5 != 1:
				_picture(_terrain, Props.bushes(), Vector2(x-8,221), x % 4 == 2)
		if room.has_craft():
			_weathered_details(false)
	for x: int in [100, room.width-122]:
		if x > 400 and not room.hidden_exit.is_empty():
			continue
		if indoor:
			continue
		var flip: bool = x > 320
		_picture(_terrain, Props.lamp_post(), Vector2(x-9 if not flip else x-35,144),flip)
		_hang_lantern(Vector2(x+(-23 if flip else 23),162),6)
	if room.kind in [Generator.ALTAR, Generator.CURSED_CHEST, Generator.BOSS_GATE, Generator.ELITE, Generator.SHOP]:
		_lantern_arc()
		_add_light(_terrain,Vector2(318,195),tint,0.52 if indoor else 0.60,211)
	if room.vertical():
		for i: int in range(1, 5):
			var x: int = 21 if i % 2 == 0 else room.width-69
			var strut := _picture(_terrain, Props.bracket(), Vector2(x if x == 21 else x+26,92-i*65),x != 21)
			strut.scale = Vector2(1.9,1.4)
			strut.position.x -= 23.0 if x > 21 else 0.0
			_hang_lantern(Vector2(x+24,92-i*65),9)
	if not indoor:
		_add_light(_terrain, Vector2(154,196), Color("#bddaff"), 0.61, 193)
		_add_light(_terrain, Vector2(447,183), Color("#78caba"), 0.46, 165)


func _indoor_sconces() -> void:
	var sconce_tex: CanvasTexture = BiomeArt.wall_sconce()
	var step: float = 216.0 if room.width >= 900 else 184.0
	var sx: float = 118.0
	while sx < room.width - 96.0:
		var holder := _picture(_terrain, sconce_tex, Vector2(roundf(sx - 10.0), 146.0))
		holder.z_index = -3
		var flame := _add_light(_terrain, Vector2(sx, 156.0), Color("#ff8a48"), 1.62, 168.0)
		_sconce_lights.append(flame)
		sx += step


func _weathered_details(indoor: bool) -> void:
	var stele_tex: CanvasTexture = BiomeArt.weathered_stele()
	var moss_tex: CanvasTexture = BiomeArt.moss_clump()
	var stride: int = 164 if room.width >= 900 else 148
	var x: int = 86 + (room.variant * 23) % 44
	var idx: int = 0
	while x < room.width - 92:
		if (idx + room.variant) % 2 == 0:
			var stele := _picture(_terrain, stele_tex, Vector2(x, 240 - stele_tex.get_height()), idx % 3 == 0)
			stele.z_index = -2
			stele.modulate = Color("#8f9cb8") if indoor else Color("#a9b8cc")
		var clump := _picture(_terrain, moss_tex, Vector2(x - 12, 232), idx % 2 == 1)
		clump.z_index = 1
		idx += 1
		x += stride


func _landmarks() -> void:
	if room.is_expanded():
		_pavilions()
	if room.kind == Generator.SECRET:
		var glow := CanvasItemMaterial.new()
		glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		for i: int in 24:
			var paper := _picture(_terrain,Decor.prop(&"festival"),Vector2.ZERO)
			paper.material = glow
			paper.z_index = -3
			_festival.append(paper)
			if i%3 == 0:
				_add_light(paper,Vector2(9,17),Color("#ff9b4e"),0.78,78)
		_drift_lights()
	if room.vertical():
		# Vertical ropes and bronze joints emphasize the climbing route.
		for x: int in [98, room.width-178]:
			var rope := Line2D.new()
			rope.width = 2
			rope.default_color = Color("#865350")
			rope.points = PackedVector2Array([Vector2(x,room.top()-247),Vector2(x,205)])
			rope.z_index = -1
			_terrain.add_child(rope)
			for y: int in range(room.top()-173,184,64):
				var knot := _picture(_terrain,Props.tassel(),Vector2(x-2,y))
				knot.modulate = Color("#9bbada")
	var danger: bool = room.kind in [Generator.AMBUSH,Generator.ELITE,Generator.CURSED_CHEST]
	if danger or room.kind in [Generator.ALTAR,Generator.BOSS_GATE,Generator.SECRET]:
		for side: int in [0,1]:
			var x: int = 147 if side == 0 else room.width-147
			if room.kind == Generator.BOSS_GATE:
				x = 404 if side == 0 else 569
				if room.is_expanded():
					x = 83 if side == 0 else 588
			if room.kind != Generator.SECRET:
				var post := _picture(_terrain,Decor.prop(&"watch"),Vector2(x-27,110))
				post.modulate = Color("#998195") if danger else Color("#91a5bb")
				post.z_index = -2
				_add_light(_terrain,Vector2(x,135),Decor.PLUM if danger else Decor.GOLD,0.7,81)
			var flag := _picture(_terrain,Decor.prop(&"ward" if danger else &"prayer"),Vector2(x, -8 if side == 1 else 2))
			flag.offset = Vector2(-17,0)
			flag.z_index = -1
			_banners.append(flag)
	if room.kind in [Generator.ALTAR, Generator.BOSS_GATE, Generator.CURSED_CHEST]:
		for x: int in ([229,397] if room.kind != Generator.BOSS_GATE else [265,447] if room.is_expanded() else [296,369]):
			var burner := _picture(_terrain,Decor.prop(&"votive"),Vector2(x-34,171))
			burner.modulate = Color("#cbadc3")
			burner.z_index = -1
			_incense.append(Vector2(x,178))
			_add_light(_terrain,Vector2(x,192),Color("#ff673c"),1.05,86)


func _pavilions() -> void:
	if room.kind == Generator.PAGODA_TOWER:
		# The space between these two wings is the main switchback. Leave
		# a clear silhouette around the top landing, gate and moon.
		for side: int in [-1,1]:
			var x: int = 112 if side == -1 else room.width-112
			var y: int = room.top() - 26 + (15 if side == 1 else 0)
			var crown: bool = true
			while y < Generator.FLOOR_Y:
				var storey := _picture(_terrain,Architecture.wing(crown),Vector2(x-72,y-44))
				storey.z_index = -4
				storey.self_modulate = Color("#8796b6")
				_add_light(_terrain,Vector2(x,y+52),Color("#ffae6a"),0.46,104)
				crown = false
				y += 104
	if room.kind in [Generator.BAMBOO_HALL,Generator.AMBUSH,Generator.SHAFT]:
		var bells: Array[int] = [room.width/2-168,room.width/2+168]
		if room.vertical():
			bells.assign([172,room.width-172])
		if room.kind == Generator.BAMBOO_HALL:
			bells.assign([room.width/2 + (147 if room.variant%2 else -136)])
		for x: int in bells:
			var y: int = (room.top()-14 if room.vertical() else (-7 if room.kind==Generator.AMBUSH else -19))
			var bell := _picture(_terrain,Architecture.chime(),Vector2(x,y))
			bell.offset = Vector2(-25,0)
			bell.z_index = -2
			bell.self_modulate = Color("#99bfe0")
			_banners.append(bell)
			var thread := Line2D.new()
			thread.width = 1
			thread.default_color = Color("#85685c")
			thread.z_index = -2
			thread.points = PackedVector2Array([Vector2(x-65,y-71),Vector2(x,y+9),Vector2(x+65,y-71)])
			_terrain.add_child(thread)


func _lantern_arc() -> void:
	var line := Line2D.new()
	line.width = 1
	line.default_color = Color("#c09170")
	line.z_index = -1
	_terrain.add_child(line)
	for step: int in range(-16,17):
		var u: float = step / 16.0
		var drop: int = 28 if room.kind == Generator.SHOP else 51
		var at := Vector2(room.width*0.5+step*room.width/32.0,drop-roundi(92*u*u))
		line.add_point(at)
		if step % 4 == 0 and at.y > -6:
			_hang_lantern(at, 5 + posmod(step*3,14))


func _drift_lights() -> void:
	for i: int in _festival.size():
		var paper: Sprite2D = _festival[i]
		var height: float = fposmod(i*79 + _clock*(7+i%5),222.0)
		var x: float = 37 + (i*131)%552 + 6*sin(_clock*0.76 + i)
		paper.position = Vector2(x, 171-height).round()
		var power: float = 0.68 + (i%3)*0.29
		paper.self_modulate = Color(power*1.18,power,power,smoothstep(0,54,height))
	for i: int in _banners.size():
		_banners[i].rotation = sin(_clock*1.45+i)*0.03


func _masonry() -> void:
	if room.floor_segments.is_empty():
		_solid(Rect2i(16,240,room.width-32,16), &"stone_edge", Layers.WORLD)
		for row: int in 4:
			for column: int in room.width/16:
				var tile: Sprite2D = _tile(_terrain, &"stone", Vector2(column * 16, 256 + row * 16), column%3 == 0)
				var v: float = 0.67 - row * 0.16
				tile.modulate = Color(v * 0.84, v * 0.96, v)
		_picture(_terrain, Surface.foundation(room.width - 32), Vector2(16, 256))
	else:
		_build_sunken_floor()
	var crown: int = mini(96, room.top() - 112)
	if room.is_expanded():
		_solid(Rect2i(0,room.bounds().position.y,room.width,16),&"",Layers.WORLD)
		crown = maxi(room.bounds().position.y, crown)
	var wall_bottom: int = room.bounds().end.y if room.has_sunken() else 256
	for x: int in [0, room.width - 16]:
		_solid(Rect2i(x,crown,16,wall_bottom-crown), &"wall", Layers.WORLD)
		_solid(Rect2i(x,crown-480,16,480), &"", Layers.WORLD)
		_picture(_terrain, Props.coping(), Vector2(x-4,crown-12))
	for platform: Rect2i in room.platforms:
		var is_terrace: bool = platform in room.terraces
		var matching_slab: int = -1
		for s_idx: int in room.slabs.size():
			var s_rect: Rect2i = room.slabs[s_idx]
			if s_rect.position.y == platform.position.y and s_rect.position.x >= platform.position.x and s_rect.end.x <= platform.end.x:
				matching_slab = s_idx
				break
		if is_terrace:
			_draw_terrace_support(platform, matching_slab >= 0)
		if matching_slab >= 0:
			var s_rect: Rect2i = room.slabs[matching_slab]
			var left_w: int = s_rect.position.x - platform.position.x
			var right_w: int = platform.end.x - s_rect.end.x
			if left_w > 0:
				_platform_segment(Rect2i(platform.position.x, platform.position.y, left_w, 16), is_terrace)
			if right_w > 0:
				_platform_segment(Rect2i(s_rect.end.x, platform.position.y, right_w, 16), is_terrace)
			var slab_node := BreakableFloor.new()
			slab_node.setup(matching_slab, s_rect, matching_slab in run.visit().broken_slabs, false)
			slab_node.shattered.connect(_on_slab_shattered)
			_terrain.add_child(slab_node)
			slabs.append(slab_node)
		else:
			_platform_segment(platform, is_terrace)
		var left := Vector2(platform.position)
		var right := left + Vector2(platform.size.x,0)
		if not is_terrace:
			_picture(_terrain,Props.bracket(),left)
			_picture(_terrain,Props.bracket(),right-Vector2(25,0),true)
			_picture(_terrain,Props.tassel(),left+Vector2(6,16))
			_picture(_terrain,Props.tassel(),right+Vector2(-11,16))
		if platform.position.y >= 145 or room.vertical():
			_hang_lantern(left+Vector2(28,8),5)
	for st: Rect2i in room.steps:
		_build_step(st)
	_mark_upper_paths()
	for link: Vector3i in room.chains:
		var slab_gate: int = -1
		if link.z > Generator.FLOOR_Y:
			for s_idx: int in room.slabs.size():
				var s_rect: Rect2i = room.slabs[s_idx]
				if s_rect.position.y == Generator.FLOOR_Y and link.x >= s_rect.position.x and link.x <= s_rect.end.x:
					slab_gate = s_idx
					break
		var chain := ClimbChain.new()
		chain.setup(float(link.x), float(link.y), float(link.z), slab_gate)
		_terrain.add_child(chain)
		chains.append(chain)
	if not room.hidden_exit.is_empty():
		_solid(Rect2i(room.wall_x(),-460,16,524), &"", Layers.WORLD)
		_solid(Rect2i(room.wall_x(),64,16,80), &"wall", Layers.WORLD)
		_picture(_terrain,Props.coping(),Vector2(room.wall_x()-4,52))
		if not run.visit().broken():
			_wall = StaticBody2D.new()
			_wall.name = "VeiledPassage"
			_wall.collision_layer = Layers.WORLD
			_wall.collision_mask = 0
			_wall.position = Vector2(room.wall_x(),144)
			var block := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(16,96)
			block.position = rect.size * 0.5
			block.shape = rect
			_wall.add_child(block)
			_terrain.add_child(_wall)
			_fissure = _picture(_wall,Decor.prop(&"sealed" if run.visit().cracks == 0 else &"cracked"),Vector2.ZERO)
			_add_light(_wall, Vector2(0,49), Decor.JADE, 0.68, 76)


func _build_sunken_floor() -> void:
	# 1. Segmented solid main floor at Y=240
	for seg: Rect2i in room.floor_segments:
		_solid(seg, &"stone_edge", Layers.WORLD)
	# 2. Solid WORLD cracked stone slabs sealing the crypt openings
	for s_idx: int in room.slabs.size():
		var s_rect: Rect2i = room.slabs[s_idx]
		if s_rect.position.y != Generator.FLOOR_Y:
			continue
		var slab_node := BreakableFloor.new()
		slab_node.setup(s_idx, s_rect, s_idx in run.visit().broken_slabs, true)
		slab_node.shattered.connect(_on_slab_shattered)
		_terrain.add_child(slab_node)
		slabs.append(slab_node)
	# 3. Subterranean foundation + real sunken crypt chambers (Y=256..320+)
	var bottom_y: int = room.bounds().end.y
	var cursor_x: int = 16
	for crypt: Rect2i in room.crypts:
		if crypt.position.x > cursor_x:
			_solid(Rect2i(cursor_x, 256, crypt.position.x - cursor_x, bottom_y - 256), &"", Layers.WORLD)
			_fill_stone_blocks(Rect2i(cursor_x, 256, crypt.position.x - cursor_x, bottom_y - 256))
		# Sunken crypt interior masonry backdrop (shaded so sconces & Homa light it!)
		var wall_tex: CanvasTexture = BiomeArt.crypt_wall()
		var cols: int = ceili(float(crypt.size.x) / 64.0)
		for c: int in cols:
			var bx: int = crypt.position.x + c * 64
			var tile := _picture(_terrain, wall_tex, Vector2(bx, crypt.position.y))
			tile.z_index = -8
			tile.region_enabled = true
			tile.region_rect = Rect2(0, 0, mini(64, crypt.end.x - bx), mini(64, crypt.size.y))
			tile.modulate = Color("#8f9cb8")
		# Carved recessed archway & warm flickering bronze wall sconce inside the crypt
		var arch_x: int = crypt.position.x + (crypt.size.x - 48) / 2
		var arch := _picture(_terrain, BiomeArt.terrace_arch(), Vector2(arch_x, crypt.end.y - 48))
		arch.z_index = -7
		arch.modulate = Color("#9aa9c4")
		var sconce_x: float = float(crypt.end.x - 34)
		var sconce := _picture(_terrain, BiomeArt.wall_sconce(), Vector2(sconce_x - 10.0, float(crypt.position.y + 12)))
		sconce.z_index = -6
		var sconce_light := _add_light(_terrain, Vector2(sconce_x, float(crypt.position.y + 22)), Color("#ff9852"), 1.75, 162.0)
		_sconce_lights.append(sconce_light)
		var cool_glow := _add_light(_terrain, Vector2(float(crypt.position.x + 60), float(crypt.end.y - 22)), Color("#76f0d8"), 0.85, 128.0)
		_sconce_lights.append(cool_glow)
		# Walkable sunken crypt floor at Y = crypt.end.y (320) + solid bedrock underneath
		_solid(Rect2i(crypt.position.x, crypt.end.y, crypt.size.x, 16), &"stone_edge", Layers.WORLD)
		if bottom_y > crypt.end.y + 16:
			_solid(Rect2i(crypt.position.x, crypt.end.y + 16, crypt.size.x, bottom_y - (crypt.end.y + 16)), &"", Layers.WORLD)
			_fill_stone_blocks(Rect2i(crypt.position.x, crypt.end.y + 16, crypt.size.x, bottom_y - (crypt.end.y + 16)))
		cursor_x = crypt.end.x
	if cursor_x < room.width - 16:
		_solid(Rect2i(cursor_x, 256, room.width - 16 - cursor_x, bottom_y - 256), &"", Layers.WORLD)
		_fill_stone_blocks(Rect2i(cursor_x, 256, room.width - 16 - cursor_x, bottom_y - 256))


func _fill_stone_blocks(area: Rect2i) -> void:
	var cols: int = ceili(float(area.size.x) / 16.0)
	var rows: int = ceili(float(area.size.y) / 16.0)
	for row: int in rows:
		var y: int = area.position.y + row * 16
		var v: float = maxf(0.24, 0.67 - float(row) * 0.09)
		for col: int in cols:
			var x: int = area.position.x + col * 16
			if x >= area.end.x or y >= area.end.y:
				continue
			var tile: Sprite2D = _tile(_terrain, &"stone", Vector2(x, y), (col + row) % 3 == 0)
			tile.modulate = Color(v * 0.84, v * 0.96, v)
	if area.position.y == 256 and area.size.x > 0:
		_picture(_terrain, Surface.foundation(area.size.x), Vector2(area.position))


func _build_step(st: Rect2i) -> void:
	# Crypt return perch (y == 282, thin 16px ledge) is one-way so Dive Slam falls cleanly through and jumps ascend cleanly.
	var is_return_perch: bool = Generator._is_return_perch(st)
	_solid(st,&"platform" if is_return_perch else &"",Layers.ONE_WAY if is_return_perch else Layers.WORLD,is_return_perch)
	if not is_return_perch:
		_picture(_terrain,Surface.stone(st.size.x),Vector2(st.position))


func _spawn_hero() -> void:
	player = Player.new()
	player.name = "HuTao"
	player.state = run.state
	player.in_dungeon = true
	player.position = run.position
	player.facing = run.facing
	player.velocity = run.velocity
	player._invulnerable_left = run.invulnerable
	player.air_jumps_used = run.air_jumps_used
	add_child(player)
	if room.is_expanded():
		player._sprite.self_modulate = Color(1.23,1.17,1.17)
		_add_light(player,Vector2(-7,-32),Color("#ffdbb0"),0.37,61)
	player.snap_companion()


func _spawn_enemies() -> void:
	var visit: Run.Visit = run.visit()
	var sealed: bool = room.kind == Generator.CURSED_CHEST and not visit.taken.has("site_0")
	if not room.waves.is_empty() and visit.foes.is_empty() and visit.wave_left <= 0:
		visit.wave_left = C.WAVE_WARNING
	var effective: Array[Vector3i] = run.effective_spawns(room)
	var count: int = 0 if sealed else (effective.size() if room.waves.is_empty() else room.wave_end(visit.wave-int(visit.wave_left>0)))
	_spawn_to(count,true)
	for enemy: Enemy in foes:
		enemy.restore_ward(foes)


func _spawn_to(count: int, restoring: bool) -> void:
	var effective: Array[Vector3i] = run.effective_spawns(room)
	for index: int in range(foes.size(),count):
		var spot: Vector3i = effective[index]
		var enemy := Enemy.new()
		enemy.kind = spot.z
		enemy.in_dungeon = true
		if run.expedition_version >= 3 and run.heat > 0:
			enemy.hp_scale = MetaUpgrades.heat_hp_scale(run.heat)
			enemy.atk_scale = MetaUpgrades.heat_atk_scale(run.heat)
			if enemy.kind == Enemy.GOLEM:
				enemy.elite_affix = MetaUpgrades.elite_affix_for(run.run_seed, run.heat, index)
		enemy.position = Vector2(spot.x,spot.y)
		add_child(enemy)
		if restoring and index < run.visit().foes.size():
			enemy.restore(run.visit().foes[index], player)
		enemy.defeated.connect(_on_kill.bind(enemy))
		foes.append(enemy)
	for shadow: Sprite2D in _shadows:
		shadow.queue_free()
	_shadows.clear()
	var actors: Array[Node2D] = [player]
	actors.append_array(foes)
	_setup_shadows(actors)


func wake_wardens() -> void:
	if room.kind == Generator.CURSED_CHEST and foes.is_empty():
		_spawn_enemies()
		refresh_points()


func floor_at(point: Vector2) -> float:
	return room.ground_below(point, run.visit().broken_slabs)


func _update_encounters() -> void:
	if not room.is_wing():
		return
	var range_x := get_viewport_rect().size.x / camera.zoom.x * 1.2
	for foe: Enemy in foes:
		foe.set_encounter(absf(foe.position.x - player.position.x) <= range_x)


func _physics_process(delta: float) -> void:
	_place_shadows()
	if HitstopManager.frozen():
		return
	var visit := run.visit()
	if visit.wave_left > 0:
		visit.wave_left = maxf(0.0,visit.wave_left-delta)
		if visit.wave_left < 0.00001:
			visit.wave_left = 0.0
			_spawn_to(room.wave_end(visit.wave),false)
			SfxSynth.play(&"gate")
			for i: int in range(room.wave_end(visit.wave-1),foes.size()):
				Spirit.new().play(self,foes[i].combat_center(),&"spawn",1,28)
			refresh_points()
			wave_changed.emit(visit.wave+1)
	_update_encounters()
	if _save_delay > 0:
		_save_delay = maxf(0.0,_save_delay-delta)
		if _save_delay == 0:
			pickups_settled.emit()


func _process(delta: float) -> void:
	super._process(delta)
	_sky.protect_actor(player.combat_center(),delta)
	_drift_lights()
	if not _incense.is_empty():
		queue_redraw()
	for i: int in _sconce_lights.size():
		_sconce_lights[i].energy = 1.54 + 0.19 * sin(_clock * 6.4 + float(i) * 1.9) + 0.08 * sin(_clock * 13.7 - float(i))
	for i: int in points.size():
		var point: Point = points[i]
		if point.glow != null:
			point.glow.energy = 0.82 + 0.24 * sin(_clock * 3.7 + i)
			point.glow.enabled = point.image.visible and not point.used


func _draw() -> void:
	for p: Point in points:
		if not p.used and ((p.type==&"vault_speed" and run.speed_open()) or (p.type==&"vault_chain" and run.chain_open())):
			Vault.portal(self,p.at,p.type==&"vault_chain",_clock)
	for burner: Vector2 in _incense:
		for i: int in 20:
			var age: float = fposmod(_clock*12.0+i*1.9,39.0)
			var smoke := Vector2(sin(age*0.21+_clock)*(age*0.21),-age)
			draw_rect(Rect2((burner+smoke).round(),Vector2(2+i%2,2)),Color("#d7f3fc",(39-age)*0.014))


func enemies_left() -> int:
	var count: int = 0
	for enemy: Enemy in foes:
		count += int(enemy.is_alive())
	return count


func locked() -> bool:
	return room.kind == Generator.AMBUSH and (foes.size() < room.spawns.size() or enemies_left() > 0)


func nearest() -> Point:
	var best: float = 41.0
	var choice: Point
	for point: Point in points:
		if not point.image.visible or point.used:
			continue
		var difference: Vector2 = (player.position - point.at).abs()
		if difference.y <= 21.0 and difference.x < best:
			best = difference.x
			choice = point
	return choice


func _build_points() -> void:
	for dest: String in room.gates:
		var door := Point.new()
		door.type = &"arch"
		door.at = Vector2(room.gates[dest])
		door.dest = dest
		door.key = "gate_" + dest
		door.name = Generator.NAMES[run.map.rooms[dest].kind]
		_register(door)
	for index: int in room.sites.size():
		var site: Generator.Site = room.sites[index]
		if site.kind == &"spoils":
			continue
		var p := Point.new()
		p.at = Vector2(site.at)
		p.type = site.kind
		p.key = "site_%d" % index
		p.item = site.item
		p.price = site.price
		p.rank = site.rank
		p.affix = site.affix
		p.synergies = site.synergies.duplicate()
		match p.type:
			&"vault_speed": p.name = "疾行宝库门"
			&"vault_chain": p.name = "无伤赤蝶门"
			&"cache", &"cursed_cache": p.name = Weapons.QUALITY[p.rank] + "兵器匣"
			&"weapon": p.name = "兵器匣"
			&"gadget": p.name = "奇术匣"
			&"poem": p.name = "打油诗碑"
			&"shop": p.name = "往生行商"
			&"heal": p.name = "梅花灯笼"
			&"curse": p.name = "诅咒宝箱"
			&"altar": p.name = "三生祭坛"
			&"scroll": p.name = "威力卷轴"
			&"scroll_dual": p.name = "双色卷轴"
			&"reforge": p.name = "词缀重铸炉"
			&"finish": p.name = "挑战无妄煞影" if run.uses_boss_arena() else "穿过无妄关"
		_register(p)
	var is_dual_elite: bool = run.expedition_version >= 3 and run.heat >= 2 and room.kind == Generator.ELITE
	if is_dual_elite and not run.visit().drop_positions.is_empty():
		for di: int in run.visit().drop_positions.size():
			_elite_chest(di, run.visit().drop_positions[di])
	elif run.visit().drop_x > 0:
		_elite_chest(-1, run.visit().drop_x)
	refresh_points()


func _elite_chest(dual_index: int = -1, chest_x: int = 0) -> void:
	var chest := Point.new()
	chest.type = &"spoils"
	chest.key = "elite_chest" if dual_index < 0 else ("elite_chest_%d" % dual_index)
	chest.item = Weapons.SCYTHE
	for site: Generator.Site in room.sites:
		if site.kind == &"spoils":
			chest.item = site.item
			chest.rank = site.rank
			chest.affix = site.affix
			chest.synergies = site.synergies.duplicate()
			break
	if dual_index >= 1:
		# Independent deterministic roll for second elite chest in Heat 2
		var rng := RandomNumberGenerator.new()
		rng.seed = (run.run_seed ^ 0x4E17E2) + dual_index * 919
		var pool: Array[StringName] = Weapons.ROLLABLE if room.expanded_arsenal else Weapons.MAINS
		chest.item = pool[rng.randi_range(0, pool.size() - 1)]
		chest.rank = 2
		chest.affix = Weapons.AFFIXES[rng.randi_range(0, Weapons.AFFIXES.size() - 1)]
		chest.synergies = Synergy.roll_weapon_synergies(rng, 2, chest.item)
	var px: int = chest_x if chest_x > 0 else run.visit().drop_x
	chest.at = Vector2(px, Generator.FLOOR_Y)
	chest.name = "石魁宝匣" if dual_index < 0 else ("石魁宝匣 %d" % (dual_index + 1))
	_register(chest)


func _register(point: Point) -> void:
	var texture := _point_art(point,point.type)
	point.image = _picture(_terrain, texture, point.at)
	point.image.centered = true
	point.image.z_index = 2
	var hue: Color = Decor.JADE if point.type in [&"arch",&"heal",&"gadget",&"scroll_dual"] else Decor.GOLD
	if point.type in [&"curse", &"finish", &"reforge"]:
		hue = Decor.PLUM if point.type != &"reforge" else Color("#ff8d4a")
	elif point.type == &"scroll":
		hue = Color("#d7a8ff")
	point.glow = _add_light(_terrain,point.at-Vector2(0,texture.get_height()*0.48),hue,0.92 if point.type in [&"scroll",&"scroll_dual",&"reforge"] else 0.8,108 if point.type == &"reforge" else 95)
	points.append(point)


func _point_art(point: Point, art: StringName) -> CanvasTexture:
	if point.type in [&"vault_speed",&"vault_chain"]:
		var chain: bool = point.type == &"vault_chain"
		return Vault.gate(chain,run.chain_open() if chain else run.speed_open(),point.used)
	if art == &"scroll":
		return BiomeArt.scroll_pedestal(false)
	if art == &"scroll_dual":
		return BiomeArt.scroll_pedestal(true)
	if art == &"reforge":
		return BiomeArt.reforge_furnace()
	if art in [&"cache",&"cursed_cache"]:
		return Decor.prop(&"spoils")
	return Decor.prop(art)


func _platform_segment(rect: Rect2i, terrace: bool) -> void:
	# Both kinds are pass-through. The stone piers behind a gallery are scenery.
	_solid(rect,&"platform",Layers.ONEWAY,true)
	if terrace:
		_picture(_terrain,Props.bracket(),Vector2(rect.position))
		_picture(_terrain,Props.bracket(),Vector2(rect.end.x-25,rect.position.y),true)


func _mark_upper_paths() -> void:
	for threshold: Vector2i in room.gates.values():
		if threshold.y>=Generator.FLOOR_Y: continue
		var nearest := INF
		var approach := Vector2i.ZERO
		for p: Rect2i in room.platforms:
			var rise := p.position.y-threshold.y
			if rise<24 or rise>128: continue
			var x := clampi(threshold.x,p.position.x+20,p.end.x-20)
			var distance := absf(x-threshold.x)+rise*.8
			if distance<nearest:
				nearest = distance
				approach = Vector2i(x,p.position.y)
		for point: Vector2i in [threshold,approach]:
			if point==Vector2i.ZERO: continue
			var inlay := _picture(_terrain,Surface.seal(),Vector2(point)+Vector2(-8,1))
			inlay.set_meta(&"gate_stamp",true)
			inlay.self_modulate = Color(1.55,1.35,1.06)
			inlay.z_index = 1


func _draw_terrace_support(platform: Rect2i, has_slab: bool) -> void:
	var body_tex: CanvasTexture = BiomeArt.terrace_body()
	var arch_tex: CanvasTexture = BiomeArt.terrace_arch()
	var pier_rows: int = maxi(1, (Generator.FLOOR_Y - (platform.position.y + 16)) / 16)
	# Left and right stone masonry piers supporting the elevated terrace
	for px: int in [platform.position.x, platform.end.x - 16]:
		for row: int in pier_rows:
			var block := _picture(_terrain, body_tex, Vector2(px, platform.position.y + 16 + row * 16), row % 2 == 1)
			block.z_index = -5
			block.modulate = Color("#8f9cb8")
	# Dark recessed stone arch beneath the terrace (background depth only, never blocks movement)
	var span_w: int = platform.size.x - 32
	if span_w >= 48 and not has_slab:
		var arch_x: int = platform.position.x + (platform.size.x - 48) / 2
		var arch_y: int = maxi(platform.position.y + 16, Generator.FLOOR_Y - 48)
		var arch := _picture(_terrain, arch_tex, Vector2(arch_x, arch_y))
		arch.z_index = -6
		arch.modulate = Color("#8592ad")


func _on_slab_shattered(slab_index: int) -> void:
	if slab_index not in run.visit().broken_slabs:
		run.visit().broken_slabs.append(slab_index)
	_save_delay = 0.20


func refresh_points() -> void:
	for p: Point in points:
		var art: StringName = p.type
		p.used = p.key in run.visit().taken
		if p.type == &"cursed_cache":
			p.image.visible = "site_0" in run.visit().taken
		if p.type == &"arch":
			art = &"blocked" if locked() else &"arch"
			p.image.visible = p.dest != room.hidden_exit or run.visit().broken()
		elif p.used:
			match p.type:
				&"altar": art = &"spent"
				&"heal", &"scroll", &"scroll_dual": p.image.modulate = Color("#52607a")
				_: art = &"empty"
		p.image.texture = _point_art(p,art)
		if p.type in [&"vault_speed",&"vault_chain"]:
			var lit: bool = run.chain_open() if p.type == &"vault_chain" else run.speed_open()
			p.image.modulate = Color(1.28,1.15,0.97) if lit and not p.used else Color(0.63,0.62,0.78)
			p.glow.color = Color("#ff9952") if lit else Color("#749db4")
			p.glow.texture_scale = 1.42
		p.image.position = p.at - Vector2(0,p.image.texture.get_height()*0.5)
		p.glow.enabled = p.image.visible and not p.used


func _on_swing(origin: Vector2, direction: float, reach: float, height: float) -> void:
	if not is_instance_valid(_wall) or run.visit().broken():
		return
	var dx: float = (room.wall_x() - origin.x) * direction
	if dx < 0.0 or dx > reach + 5.0 or origin.y + height * 0.5 < 144:
		return
	run.visit().cracks += 1
	var at := Vector2(room.wall_x(),origin.y)
	SfxSynth.play(&"wall")
	HitstopManager.impact(&"heavy",Vector2.RIGHT,at)
	Effect.new().play(self,at,&"wall",-1,Decor.JADE)
	if run.visit().broken():
		_wall.collision_layer = 0
		_wall.queue_free()
		refresh_points()
		passage_opened.emit()
	else:
		_fissure.texture = Decor.prop(&"cracked")


func _on_kill(enemy: Enemy) -> void:
	var elite: bool = enemy.kind == Enemy.GOLEM
	var coins: int = 40 if elite else (9 if enemy.kind == Enemy.GUARD else 7)
	coins += 2 if enemy.reaper_kill else 0
	var crystals: int = 6 if elite else 1
	run.count_kill(enemy.kind)
	if elite:
		var is_dual_elite: bool = run.expedition_version >= 3 and run.heat >= 2 and room.kind == Generator.ELITE
		var cx: int = clampi(roundi(enemy.position.x), Generator.DROP_MIN, room.width - 72)
		if is_dual_elite:
			for prev_x: int in run.visit().drop_positions:
				if absi(cx - prev_x) < 48:
					cx = clampi(prev_x + (56 if prev_x + 56 <= room.width - 72 else -56), Generator.DROP_MIN, room.width - 72)
			var di: int = run.visit().drop_positions.size()
			run.visit().drop_positions.append(cx)
			if run.visit().drop_x == 0:
				run.visit().drop_x = cx
			_elite_chest(di, cx)
		else:
			run.visit().drop_x = cx
			_elite_chest(-1, cx)
	if room.layout == Generator.LEGACY:
		_classic_rewards(enemy,coins,crystals,elite)
	else:
		_scatter(enemy.combat_center(),coins,crystals,elite)
	var visit := run.visit()
	if not room.waves.is_empty() and not enemies_left() and visit.wave+1 < room.waves.size():
		visit.wave += 1
		visit.wave_left = C.WAVE_WARNING
		SfxSynth.play(&"seal")
	refresh_points()
	enemy_fallen.emit(elite)


func _scatter(origin: Vector2, coins: int, crystals: int, elite: bool) -> void:
	var pieces: int = 5 if elite else 3
	var shards: int = 3 if elite else 1
	for i: int in (pieces+shards):
		var gold: bool = i < pieces
		var value: int = coins/pieces+int(i < coins%pieces) if gold else crystals/shards
		var side: float = 1 if (i + run.kills)%2 == 1 else -1
		var offset: float = fposmod((i+run.kills)*0.618,1.0)
		# Limit the longest elite throw so a player standing at the kill
		# can recover the whole payout after the third bounce.
		var motion := Vector2(side*(36+offset*45),-119-mini(i,5)*18-offset*24)
		var item := Pickup.new()
		item.launch(player,origin,motion,&"coin" if gold else &"crystal",value,elite)
		item.collected.connect(_collect.bind(item))
		pickups.append(item)


func unclaimed_crystals() -> int:
	var remaining := 0
	for item: Pickup in pickups:
		if item.kind == &"crystal" and not item.is_queued_for_deletion():
			remaining += item.value
	return remaining


func _collect(item: Pickup) -> void:
	if not pickups.has(item):
		return
	pickups.erase(item)
	var gold: bool = item.kind == &"coin"
	var coins: int = item.value if gold else 0
	var crystals: int = 0 if gold else item.value
	run.state.coins += coins
	run.state.crystals += crystals
	if item.elite:
		run.elite_crystals += crystals
	_save_delay = 0.32
	reward_received.emit(coins,crystals,false)


func _classic_rewards(enemy: Enemy, coins: int, crystals: int, elite: bool) -> void:
	run.state.coins += coins
	run.state.crystals += crystals
	if elite:
		run.elite_crystals += crystals
	for i: int in (11 if elite else 4):
		var trail := Trail.new()
		trail.texture = Decor.prop(&"crystal" if i%3 == 0 else &"coin")
		trail.position = enemy.combat_center()
		trail.drift = Vector2.from_angle(-0.4 - float(i%5) * 0.56) * (28 + 14 * (i%4))
		trail.scale = Vector2.ONE * 0.68
		trail.end_scale = Vector2.ONE * 0.42
		trail.lifetime = 0.62
		trail.z_index = 8
		trail.add_to_group(&"training_transients")
		add_child(trail)
	refresh_points()
	reward_received.emit(coins, crystals, elite)


func capture() -> void:
	run.position = player.position
	run.velocity = player.velocity
	run.facing = player.facing
	run.invulnerable = player._invulnerable_left
	run.air_jumps_used = player.air_jumps_used
	run.visit().foes.clear()
	for enemy: Enemy in foes:
		run.visit().foes.append(enemy.snapshot(foes))
	run.visit().drops.clear()
	for item: Pickup in pickups:
		run.visit().drops.append(item.snapshot())
	var shots: Array[Dictionary] = []
	for child: Node in get_children():
		if child.is_queued_for_deletion():
			continue
		if child is Wisp:
			shots.append((child as Wisp).snapshot(foes))
		elif child is Gadget:
			shots.append((child as Gadget).snapshot(foes))
		elif child is Ranged:
			shots.append((child as Ranged).snapshot(foes))
		elif child is Volley:
			shots.append((child as Volley).snapshot(foes))
	run.combat = {"hero":player.snapshot(foes),"shots":shots}


func _resume_combat() -> void:
	if run.combat.is_empty():
		return
	player.resume_action(run.combat.hero,foes)
	for data: Dictionary in run.combat.shots:
		match data.kind:
			"wisp", "arrow", "rock": Wisp.new().resume(data,player,foes)
			"bomb", "lamp", "trinity": Gadget.new().resume(data,player,foes)
			"volley": Ranged.new().resume(data,player,foes)
			"fan": Volley.new().resume(data,player,foes)
