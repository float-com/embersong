extends "res://src/world/night_stage.gd"
## A single live room. Crossings replace it as a unit, so an old projectile,
## light, camera or AI cannot tick in the next encounter.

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

class Point extends RefCounted:
	var at: Vector2
	var type: StringName
	var name: String
	var key: String
	var dest: String = ""
	var item: StringName
	var price: int
	var image: Sprite2D
	var glow: PointLight2D
	var used: bool = false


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
	stage_width = Generator.WIDTH
	if room.kind == Generator.SHAFT:
		ceiling = room.top() - 20
	_build_stage()
	_scenery()
	_masonry()
	_spawn_hero()
	_spawn_enemies()
	_resume_combat()
	_build_points()
	_setup_camera()
	GameEvents.screen_shake.connect(_shake)
	player.swing_opened.connect(_on_swing)


func _setup_camera() -> void:
	camera = Camera2D.new()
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
	_sky.vertical = room.kind == Generator.SHAFT
	_landmarks()
	for x: int in range(22, Generator.WIDTH-39, 48):
		var rail := _picture(_terrain, Props.railing(), Vector2(x,213))
		rail.modulate = Color("#a88caf")
		if (x + room.variant) % 5 != 1:
			_picture(_terrain, Props.bushes(), Vector2(x-8,221), x % 4 == 2)
	for x: int in [100, 518]:
		if x > 400 and not room.hidden_exit.is_empty():
			continue
		var flip: bool = x > 320
		_picture(_terrain, Props.lamp_post(), Vector2(x-9 if not flip else x-35,144),flip)
		_hang_lantern(Vector2(x+(-23 if flip else 23),162),6)
	if room.kind in [Generator.ALTAR, Generator.CURSED_CHEST, Generator.BOSS_GATE, Generator.ELITE, Generator.SHOP]:
		_lantern_arc()
		_add_light(_terrain,Vector2(318,195),tint,0.60,211)
	if room.kind == Generator.SHAFT:
		for i: int in range(1, 5):
			var x: int = 21 if i % 2 == 0 else 571
			var strut := _picture(_terrain, Props.bracket(), Vector2(x if x == 21 else x+26,92-i*65),x != 21)
			strut.scale = Vector2(1.9,1.4)
			strut.position.x -= 23.0 if x > 21 else 0.0
			_hang_lantern(Vector2(x+24,92-i*65),9)
	_add_light(_terrain, Vector2(154,196), Color("#bddaff"), 0.61, 193)
	_add_light(_terrain, Vector2(447,183), Color("#78caba"), 0.46, 165)


func _landmarks() -> void:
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
	if room.kind == Generator.SHAFT:
		# Vertical ropes and bronze joints emphasize the climbing route.
		for x: int in [98, 462]:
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
			var x: int = 147 if side == 0 else 493
			if room.kind == Generator.BOSS_GATE:
				x = 404 if side == 0 else 569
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
		for x: int in ([229,397] if room.kind != Generator.BOSS_GATE else [296,369]):
			var burner := _picture(_terrain,Decor.prop(&"votive"),Vector2(x-34,171))
			burner.modulate = Color("#cbadc3")
			burner.z_index = -1
			_incense.append(Vector2(x,178))
			_add_light(_terrain,Vector2(x,192),Color("#ff673c"),1.05,86)


func _lantern_arc() -> void:
	var line := Line2D.new()
	line.width = 1
	line.default_color = Color("#c09170")
	line.z_index = -1
	_terrain.add_child(line)
	for step: int in range(-16,17):
		var u: float = step / 16.0
		var drop: int = 28 if room.kind == Generator.SHOP else 51
		var at := Vector2(320+step*20,drop-roundi(92*u*u))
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
	_solid(Rect2i(16,240,Generator.WIDTH-32,16), &"stone_edge", Layers.WORLD)
	for row: int in 4:
		for column: int in Generator.WIDTH/16:
			var tile: Sprite2D = _tile(_terrain, &"stone", Vector2(column * 16, 256 + row * 16), column%3 == 0)
			var v: float = 0.67 - row * 0.16
			tile.modulate = Color(v * 0.84, v * 0.96, v)
	var crown: int = mini(96, room.top() - 112)
	for x: int in [0, Generator.WIDTH - 16]:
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
		if platform.position.y >= 145 or room.kind == Generator.SHAFT:
			_hang_lantern(left+Vector2(28,8),5)
	if not room.hidden_exit.is_empty():
		_solid(Rect2i(Generator.WALL_X,-460,16,524), &"", Layers.WORLD)
		_solid(Rect2i(Generator.WALL_X,64,16,80), &"wall", Layers.WORLD)
		_picture(_terrain,Props.coping(),Vector2(Generator.WALL_X-4,52))
		if not run.visit().broken():
			_wall = StaticBody2D.new()
			_wall.name = "VeiledPassage"
			_wall.collision_layer = Layers.WORLD
			_wall.collision_mask = 0
			_wall.position = Vector2(Generator.WALL_X,144)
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
	player.snap_companion()


func _spawn_enemies() -> void:
	var actors: Array[Node2D] = [player]
	if room.kind == Generator.CURSED_CHEST and not run.visit().taken.has("site_0"):
		_setup_shadows(actors)
		return
	for index: int in room.spawns.size():
		var spot: Vector3i = room.spawns[index]
		var enemy := Enemy.new()
		enemy.kind = spot.z
		enemy.in_dungeon = true
		enemy.position = Vector2(spot.x,spot.y)
		add_child(enemy)
		if not run.visit().foes.is_empty():
			enemy.restore(run.visit().foes[index], player)
		enemy.defeated.connect(_on_kill.bind(enemy))
		actors.append(enemy)
		foes.append(enemy)
	_setup_shadows(actors)


func wake_wardens() -> void:
	if room.kind != Generator.CURSED_CHEST or not foes.is_empty():
		return
	for sprite: Sprite2D in _shadows:
		sprite.queue_free()
	_shadows.clear()
	_spawn_enemies()


func _physics_process(_delta: float) -> void:
	_place_shadows()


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
	return room.kind == Generator.AMBUSH and enemies_left() > 0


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
		var p := Point.new()
		p.at = Vector2(site.at)
		p.type = site.kind
		p.key = "site_%d" % index
		p.item = site.item
		p.price = site.price
		match p.type:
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
	chest.at = Vector2(run.visit().drop_x,Generator.FLOOR_Y)
	chest.name = "石魁宝匣"
	_register(chest)


func _register(point: Point) -> void:
	var texture := Decor.prop(point.type)
	point.image = _picture(_terrain, texture, point.at)
	point.image.centered = true
	point.image.z_index = 2
	var hue: Color = Decor.JADE if point.type in [&"arch",&"heal",&"gadget"] else Decor.GOLD
	if point.type in [&"curse", &"finish"]:
		hue = Decor.PLUM
	point.glow = _add_light(_terrain,point.at-Vector2(0,texture.get_height()*0.48),hue,0.8,95)
	points.append(point)


func refresh_points() -> void:
	for p: Point in points:
		var art: StringName = p.type
		p.used = p.key in run.visit().taken
		if p.type == &"arch":
			art = &"blocked" if locked() else &"arch"
			p.image.visible = p.dest != room.hidden_exit or run.visit().broken()
		elif p.used:
			match p.type:
				&"altar": art = &"spent"
				&"heal": p.image.modulate = Color("#52607a")
				_: art = &"empty"
		p.image.texture = Decor.prop(art)
		p.image.position = p.at - Vector2(0,p.image.texture.get_height()*0.5)
		p.glow.enabled = p.image.visible and not p.used


func _on_swing(origin: Vector2, direction: float, reach: float, height: float) -> void:
	if not is_instance_valid(_wall) or run.visit().broken():
		return
	var dx: float = (Generator.WALL_X - origin.x) * direction
	if dx < 0.0 or dx > reach + 5.0 or origin.y + height * 0.5 < 144:
		return
	run.visit().cracks += 1
	var at := Vector2(Generator.WALL_X,origin.y)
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
	var crystals: int = 6 if elite else 1
	run.kills += 1
	run.state.coins += coins
	run.state.crystals += crystals
	if elite:
		run.visit().drop_x = clampi(roundi(enemy.position.x),Generator.DROP_MIN,Generator.DROP_MAX)
		_elite_chest()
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
		run.visit().foes.append(enemy.snapshot())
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
			"wisp": Wisp.new().resume(data,player,foes)
			"bomb", "lamp": Gadget.new().resume(data,player,foes)
			"fan": Volley.new().resume(data,player,foes)
