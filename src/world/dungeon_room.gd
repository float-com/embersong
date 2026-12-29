extends "res://src/world/night_stage.gd"
## A single live room. Crossings replace it as a unit, so an old projectile,
## light, camera or AI cannot tick in the next encounter.

const C = preload("res://src/core/combat_constants.gd")
const Spirit = preload("res://src/art/spirit_effect.gd")
const Architecture = preload("res://src/art/night_architecture.gd")
const Vault = preload("res://src/art/vault_art.gd")
const Field = preload("res://src/world/hazard_field.gd")
const Pickup = preload("res://src/world/spirit_pickup.gd")
const Generator = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Wisp = preload("res://src/entities/projectiles/wisp_projectile.gd")
const Gadget = preload("res://src/entities/projectiles/gadget_projectile.gd")
const Volley = preload("res://src/entities/projectiles/fan_volley.gd")
const Decor = preload("res://src/art/dungeon_art.gd")
const Effect = preload("res://src/art/combat_effect.gd")
const Trail = preload("res://src/entities/player/pixel_trail.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")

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
	var image: Sprite2D
	var glow: PointLight2D
	var used: bool = false


var field: Field
var pickups: Array[Pickup] = []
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
	if room.layout == Generator.CURRENT:
		stage_bounds = Rect2(room.bounds())
	elif room.kind == Generator.SHAFT:
		ceiling = room.top() - 20
	_build_stage()
	_scenery()
	_masonry()
	_spawn_hero()
	if room.layout == Generator.CURRENT:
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
	_landmarks()
	for x: int in range(22, room.width-39, 48):
		var rail := _picture(_terrain, Props.railing(), Vector2(x,213))
		rail.modulate = Color("#a88caf")
		if (x + room.variant) % 5 != 1:
			_picture(_terrain, Props.bushes(), Vector2(x-8,221), x % 4 == 2)
	for x: int in [100, room.width-122]:
		if x > 400 and not room.hidden_exit.is_empty():
			continue
		var flip: bool = x > 320
		_picture(_terrain, Props.lamp_post(), Vector2(x-9 if not flip else x-35,144),flip)
		_hang_lantern(Vector2(x+(-23 if flip else 23),162),6)
	if room.kind in [Generator.ALTAR, Generator.CURSED_CHEST, Generator.BOSS_GATE, Generator.ELITE, Generator.SHOP]:
		_lantern_arc()
		_add_light(_terrain,Vector2(318,195),tint,0.60,211)
	if room.vertical():
		for i: int in range(1, 5):
			var x: int = 21 if i % 2 == 0 else room.width-69
			var strut := _picture(_terrain, Props.bracket(), Vector2(x if x == 21 else x+26,92-i*65),x != 21)
			strut.scale = Vector2(1.9,1.4)
			strut.position.x -= 23.0 if x > 21 else 0.0
			_hang_lantern(Vector2(x+24,92-i*65),9)
	_add_light(_terrain, Vector2(154,196), Color("#bddaff"), 0.61, 193)
	_add_light(_terrain, Vector2(447,183), Color("#78caba"), 0.46, 165)


func _landmarks() -> void:
	if room.layout == Generator.CURRENT:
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
				if room.layout == Generator.CURRENT:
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
		for x: int in ([229,397] if room.kind != Generator.BOSS_GATE else [265,447] if room.layout == Generator.CURRENT else [296,369]):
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
				storey.self_modulate = Color("#acbcdc")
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
	_solid(Rect2i(16,240,room.width-32,16), &"stone_edge", Layers.WORLD)
	for row: int in 4:
		for column: int in room.width/16:
			var tile: Sprite2D = _tile(_terrain, &"stone", Vector2(column * 16, 256 + row * 16), column%3 == 0)
			var v: float = 0.67 - row * 0.16
			tile.modulate = Color(v * 0.84, v * 0.96, v)
	var crown: int = mini(96, room.top() - 112)
	if room.layout == Generator.CURRENT:
		_solid(Rect2i(0,room.bounds().position.y,room.width,16),&"",Layers.WORLD)
		crown = maxi(room.bounds().position.y, crown)
	for x: int in [0, room.width - 16]:
		_solid(Rect2i(x,crown,16,256-crown), &"wall", Layers.WORLD)
		_solid(Rect2i(x,crown-480,16,480), &"", Layers.WORLD)
		_picture(_terrain, Props.coping(), Vector2(x-4,crown-12))
	for platform: Rect2i in room.platforms:
		_solid(platform, &"platform", Layers.ONEWAY, true)
		var left := Vector2(platform.position)
		var right := left + Vector2(platform.size.x,0)
		_picture(_terrain,Props.bracket(),left)
		_picture(_terrain,Props.bracket(),right-Vector2(25,0),true)
		_picture(_terrain,Props.tassel(),left+Vector2(6,16))
		_picture(_terrain,Props.tassel(),right+Vector2(-11,16))
		if platform.position.y >= 145 or room.vertical():
			_hang_lantern(left+Vector2(28,8),5)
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


func _spawn_hero() -> void:
	player = Player.new()
	player.name = "HuTao"
	player.state = run.state
	player.in_dungeon = true
	player.position = run.position
	player.facing = run.facing
	player.velocity = run.velocity
	player._invulnerable_left = run.invulnerable
	player._air_jump_used = run.air_jump_used
	add_child(player)
	if room.layout == Generator.CURRENT:
		player._sprite.self_modulate = Color(1.23,1.17,1.17)
		_add_light(player,Vector2(-7,-32),Color("#ffdbb0"),0.37,61)
	player.snap_companion()


func _spawn_enemies() -> void:
	var visit: Run.Visit = run.visit()
	var sealed: bool = room.kind == Generator.CURSED_CHEST and not visit.taken.has("site_0")
	if not room.waves.is_empty() and visit.foes.is_empty() and visit.wave_left <= 0:
		visit.wave_left = C.WAVE_WARNING
	var count: int = 0 if sealed else room.wave_end(visit.wave-int(visit.wave_left>0))
	_spawn_to(count,true)
	for enemy: Enemy in foes:
		enemy.restore_ward(foes)


func _spawn_to(count: int, restoring: bool) -> void:
	for index: int in range(foes.size(),count):
		var spot: Vector3i = room.spawns[index]
		var enemy := Enemy.new()
		enemy.kind = spot.z
		enemy.in_dungeon = true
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
	return room.ground_below(point)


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
	if _save_delay > 0:
		_save_delay = maxf(0.0,_save_delay-delta)
		if _save_delay == 0:
			pickups_settled.emit()


func _process(delta: float) -> void:
	super._process(delta)
	_drift_lights()
	if not _incense.is_empty():
		queue_redraw()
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
			&"finish": p.name = "穿过无妄关"
		_register(p)
	if run.visit().drop_x > 0:
		_elite_chest()
	refresh_points()


func _elite_chest() -> void:
	var chest := Point.new()
	chest.type = &"spoils"
	chest.key = "elite_chest"
	chest.item = Weapons.SCYTHE
	for site: Generator.Site in room.sites:
		if site.kind == &"spoils":
			chest.item = site.item
			chest.rank = site.rank
			chest.affix = site.affix
	chest.at = Vector2(run.visit().drop_x,Generator.FLOOR_Y)
	chest.name = "石魁宝匣"
	_register(chest)


func _register(point: Point) -> void:
	var texture := _point_art(point,point.type)
	point.image = _picture(_terrain, texture, point.at)
	point.image.centered = true
	point.image.z_index = 2
	var hue: Color = Decor.JADE if point.type in [&"arch",&"heal",&"gadget"] else Decor.GOLD
	if point.type in [&"curse", &"finish"]:
		hue = Decor.PLUM
	point.glow = _add_light(_terrain,point.at-Vector2(0,texture.get_height()*0.48),hue,0.8,95)
	points.append(point)


func _point_art(point: Point, art: StringName) -> CanvasTexture:
	if point.type in [&"vault_speed",&"vault_chain"]:
		var chain: bool = point.type == &"vault_chain"
		return Vault.gate(chain,run.chain_open() if chain else run.speed_open(),point.used)
	if art in [&"cache",&"cursed_cache"]:
		return Decor.prop(&"spoils")
	return Decor.prop(art)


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
				&"heal": p.image.modulate = Color("#52607a")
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
		run.visit().drop_x = clampi(roundi(enemy.position.x),Generator.DROP_MIN,room.width-72)
		_elite_chest()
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
	run.air_jump_used = player._air_jump_used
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
		elif child is Volley:
			shots.append((child as Volley).snapshot(foes))
	run.combat = {"hero":player.snapshot(foes),"shots":shots}


func _resume_combat() -> void:
	if run.combat.is_empty():
		return
	player.resume_action(run.combat.hero,foes)
	for data: Dictionary in run.combat.shots:
		match data.kind:
			"wisp", "arrow": Wisp.new().resume(data,player,foes)
			"bomb", "lamp", "trinity": Gadget.new().resume(data,player,foes)
			"fan": Volley.new().resume(data,player,foes)
