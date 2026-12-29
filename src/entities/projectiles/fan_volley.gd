extends Node2D
## Three piercing petals share one hit ledger per leg. The centre starts on
## the hand and returns to the *moving* caster, including during a retreat.
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Layers = preload("res://src/core/collision_layers.gd")
const Snapshot = preload("res://src/core/combat_snapshot.gd")

var caster: Node2D
var rank: int = 0
var affix: StringName = &""
var stage: int
var forced: bool
var returning: bool = false
var _home: Vector2
var _out: Vector2
var _sign: float
var _age: float = 0.0
var _travel: float
var _hits: Dictionary[Enemy, bool] = {}
var _petals: Array[Sprite2D] = []
var _path: Array[PackedVector2Array] = []


func launch(user: Node2D, origin: Vector2, facing: float, reach: float, index: int, critical: bool, quality: int = 0, mod_id: StringName = &"") -> void:
	caster = user
	stage = index
	rank = quality
	affix = mod_id
	forced = critical
	_sign = facing
	_home = origin
	_out = origin + Vector2(facing * reach, -4)
	_travel = reach / 384.0
	var query := PhysicsRayQueryParameters2D.create(_home, _out, Layers.WORLD)
	var result: Dictionary = user.get_world_2d().direct_space_state.intersect_ray(query)
	if not result.is_empty():
		_out = result.position
		_travel = maxf(0.08, _home.distance_to(_out) / 384.0)
	_mount()


func snapshot(foes: Array[Enemy]) -> Dictionary:
	var hits: Array[int] = []
	for i: int in foes.size():
		if _hits.has(foes[i]):
			hits.append(i)
	return {"kind":"fan","rank":rank,"affix":String(affix),"start":Snapshot.pack(_home),"vector":Snapshot.pack(_out),
		"duration":_travel,"age":_age,"side":_sign,"returning":returning,"forced":forced,"stage":stage,"hits":hits}


func resume(data: Dictionary, user: Node2D, foes: Array[Enemy]) -> void:
	caster = user
	stage = int(data.stage)
	rank = int(data.get("rank",0))
	affix = StringName(data.get("affix",""))
	forced = data.forced
	returning = data.returning
	_age = float(data.age)
	_travel = float(data.duration)
	_sign = float(data.side)
	_home = Snapshot.unpack(data.start)
	_out = Snapshot.unpack(data.vector)
	for i: int in data.hits:
		_hits[foes[i]] = true
	_mount()


func _mount() -> void:
	add_to_group(&"training_transients")
	caster.get_parent().add_child(self)
	z_index = 6
	var unlit := CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unlit
	for i: int in 3:
		var petal := Sprite2D.new()
		petal.use_parent_material = true
		petal.texture = Pixel.asset(&"blood_blossom")
		petal.modulate = Color(1.66, 1.05, 1.33)
		add_child(petal)
		petal.global_position = _position_at(_age / _travel, i)
		petal.rotation = (_age + (_travel if returning else 0.0)) * 11.0 * _sign
		_petals.append(petal)
		_path.append(PackedVector2Array([petal.global_position]))
	var light := PointLight2D.new()
	light.texture = Pixel.light_texture()
	light.color = Color("#ff5395")
	light.energy = 0.94
	light.height = 23
	light.texture_scale = 0.61
	_petals[1].add_child(light)


func _position_at(p: float, i: int) -> Vector2:
	var at: Vector2 = _out.lerp(caster.global_position + Vector2(0,-14),p) if returning else _home.lerp(_out,p)
	return at + Vector2(0,(i-1)*sin(p*PI)*(13.0+stage*3))


func _physics_process(delta: float) -> void:
	if HitstopManager.frozen():
		return
	if not is_instance_valid(caster):
		queue_free()
		return
	_age += delta
	var p: float = minf(1.0, _age / _travel)
	for i: int in 3:
		var point: Vector2 = _position_at(p,i)
		var petal: Sprite2D = _petals[i]
		petal.rotation += delta * 11.0 * _sign
		petal.global_position = point
		_path[i].append(point)
		if _path[i].size() > 8:
			_path[i].remove_at(0)
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive() or _hits.has(enemy):
			continue
		var target: Vector2 = enemy.combat_center()
		var count: int = 0
		for trace: PackedVector2Array in _path:
			if Geometry2D.get_closest_point_to_segment(target, trace[-2], trace[-1]).distance_squared_to(target) <= 14.0 * 14.0:
				count += 1
		if count > 0:
			_hits[enemy] = true
			caster.call(&"fan_contact", enemy, stage, forced, returning, count == 3 and target.distance_to(_home) <= 26.0, _sign, rank, affix)
	queue_redraw()
	if p >= 1.0:
		if returning:
			queue_free()
		else:
			_hits.clear()
			returning = true
			_age = 0.0


func _draw() -> void:
	for trace: PackedVector2Array in _path:
		for i: int in range(1, trace.size()):
			var strength: float = float(i) / trace.size()
			var tint := Color("#ffb043") if returning else Color("#ff5886")
			draw_line(to_local(trace[i - 1]).round(), to_local(trace[i]).round(), Color(tint, strength), 1.0 + strength * 3)
			draw_line(to_local(trace[i - 1]).round(), to_local(trace[i]).round(), Color("#ffe9ce", strength), 1)
