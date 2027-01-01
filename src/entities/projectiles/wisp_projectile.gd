extends Node2D

const FamilyArt = preload("res://src/art/tribe_slime_art.gd")
const Bestiary := preload("res://src/art/night_bestiary.gd")
const Pixel := preload("res://src/art/procedural_pixel_factory.gd")
const Layers := preload("res://src/core/collision_layers.gd")
const Trail := preload("res://src/entities/player/pixel_trail.gd")
const Snapshot := preload("res://src/core/combat_snapshot.gd")
const Constants := preload("res://src/core/combat_constants.gd")
const Weapons := preload("res://src/core/weapon_catalog.gd")
const Synergy := preload("res://src/core/synergy_catalog.gd")

const ROCK_GRAVITY := 580.0
var rock := false
var arrow: bool = false
var passed: bool = false
var damage: float = 13.0
var reflected: bool = false
var _parry_synergies: Array[StringName] = []
var _guard_id: StringName = Weapons.OFF_ID
var _guard_rank := 0
var _guard_affix: StringName = &""
var _source: Node2D
var _player: Node2D
var _heading: Vector2 = Vector2.RIGHT
var _sprite: Sprite2D
var _light: PointLight2D
var _life: float = 5.0
var _trail_left: float = 0.0
var _spent: bool = false


func _ready() -> void:
	add_to_group(&"training_transients")
	z_index = 5
	_sprite = Sprite2D.new()
	_sprite.texture = Pixel.asset(&"wisp_projectile")
	add_child(_sprite)
	_light = PointLight2D.new()
	_light.texture = Pixel.light_texture()
	_light.height = 20.0
	_light.texture_scale = 0.45
	_light.color = Color("#8ef9d3")
	_light.energy = 0.95
	add_child(_light)


func launch(direction: Vector2, source: Node2D, player: Node2D, piercing: bool = false) -> void:
	_heading = direction.normalized() if not direction.is_zero_approx() else Vector2.RIGHT
	_source = source
	_player = player
	if piercing:
		_arm_arrow()


static func rock_velocity(start: Vector2, target: Vector2) -> Vector2:
	var distance := target-start
	var time := clampf(absf(distance.x)/264.0,.46,1.05)
	# A dash during lock-on can carry the player beyond the original range.
	# Bound the launch itself. Reflecting the vector still retraces the arc.
	var speed_x := clampf(distance.x/time,-Constants.ROCK_MAX_HORIZONTAL,Constants.ROCK_MAX_HORIZONTAL)
	return Vector2(speed_x,distance.y/time-ROCK_GRAVITY*time*.5)


func throw_rock(target: Vector2, source: Node2D, player: Node2D, power: float) -> void:
	_source = source
	_player = player
	damage = power
	_heading = rock_velocity(global_position,target)
	_arm_rock()


func _arm_rock() -> void:
	rock = true
	_sprite.texture = FamilyArt.rock()
	_sprite.rotation = _heading.angle()
	_sprite.modulate = Color(1.34,1.0,.86)
	_light.color = Color("#ff7736")
	_light.texture_scale = .33


func _arm_arrow() -> void:
	arrow = true
	damage = Constants.ARROW_DAMAGE
	_sprite.texture = Bestiary.arrow()
	_sprite.rotation = _heading.angle()
	_sprite.offset.x = -13
	_sprite.modulate = Color(1.6,0.85,0.75)
	_light.color = Color("#ff2b38")


func snapshot(foes: Array) -> Dictionary:
	var data: Dictionary = {"kind":"rock" if rock else ("arrow" if arrow else "wisp"),"passed":passed,"start":Snapshot.pack(global_position),"vector":Snapshot.pack(_heading),
		"life":_life,"owner":foes.find(_source),"reflected":reflected,"damage":damage}
	if reflected and _guard_id != Weapons.OFF_ID:
		data.guard = String(_guard_id)
		data.guard_rank = _guard_rank
		data.guard_affix = String(_guard_affix)
	if reflected and not _parry_synergies.is_empty():
		var names: Array[String] = []
		for s: StringName in _parry_synergies:
			names.append(String(s))
		data["syns"] = names
	return data


func resume(data: Dictionary, user: Node2D, foes: Array) -> void:
	user.get_parent().add_child(self)
	global_position = Snapshot.unpack(data.start)
	_player = user
	_source = foes[int(data.owner)]
	_heading = Snapshot.unpack(data.vector)
	_life = float(data.life)
	passed = data.get("passed",false)
	reflected = bool(data.reflected)
	_parry_synergies.clear()
	_guard_id = StringName(data.get("guard",Weapons.OFF_ID))
	_guard_rank = int(data.get("guard_rank",0))
	_guard_affix = StringName(data.get("guard_affix",""))
	if reflected and data.has("syns") and Synergy.valid_item_synergies(_guard_id, data.syns, 2):
		for s: Variant in data.syns:
			_parry_synergies.append(StringName(s))
	if data.kind == "arrow":
		_arm_arrow()
	elif data.kind == "rock":
		_arm_rock()
	if data.has("damage"):
		# Preserves exact scaled / already-reflected damage without double-multiplying!
		damage = float(data.damage)
	elif reflected:
		damage *= Constants.PARRY_REFLECT_MULTIPLIER
	if reflected:
		_reflected_color()


func _reflected_color() -> void:
	_sprite.modulate = Color(1.45, 1.04, 0.48)
	_light.color = Color("#ffe5a5")
	_light.energy = 1.35


func parry_reflect(player: Node2D, damage_multiplier: float) -> bool:
	if _spent or reflected:
		return false
	reflected = true
	_player = player
	_parry_synergies.clear()
	if is_instance_valid(player) and "state" in player and player.state != null:
		var off_slot: int = player.state.guard_slot()
		if off_slot >= 0:
			_guard_id = player.state.weapon_slots[off_slot]
			_guard_rank = player.state.weapon_ranks[off_slot]
			_guard_affix = player.state.weapon_mods[off_slot]
			_parry_synergies = player.state.weapon_synergy_list(off_slot)
	damage *= damage_multiplier
	_life = 3.2
	_heading = -_heading
	# Constant gravity is time-reversible. Reversing both components retraces
	# the full arc, including the ascent from a lower platform.
	if rock:
		_reflected_color()
		return true
	if _is_live_enemy(_source):
		_heading = (_enemy_center(_source) - global_position).normalized()
		# A three-flame volley is one telegraph. Deflecting it dispels its
		# two flanks, so neither can hit through the successful parry.
		if not arrow and _source.get("in_dungeon") == true:
			for node: Node in get_tree().get_nodes_in_group(&"training_transients"):
				if node != self and node.get_script() == get_script() and node.get("_source") == _source:
					node.call(&"_despawn")
	if _heading.is_zero_approx():
		_heading = Vector2.RIGHT
	_reflected_color()
	return true


func try_impact() -> bool:
	if _spent or reflected or passed or not is_instance_valid(_player):
		return false
	var damaged: bool = bool(_player.call(&"receive_enemy_attack", damage, self, global_position))
	if arrow:
		# A straight shot crosses the entire room, including the one-way
		# ledges. A successful dodge cannot be hit again from behind.
		passed = true
	elif not reflected:
		_despawn()
	return damaged


func hit_enemy(target: Node2D) -> bool:
	if _spent or not reflected or not _is_live_enemy(target):
		return false
	var direction: float = signf(_heading.x)
	var power := damage
	if _guard_id != Weapons.OFF_ID:
		power = Weapons.refine(damage, _guard_rank, _guard_affix, true, target.kind == target.SHIELD)
		power *= Synergy.synergy_multiplier(_parry_synergies, target.status.oiled(), target.status.burning(),
			target.blossom.stacks > 0, target.status.frosted(), target.stun_left > 0.0, false)
	var applied: float = float(target.call(
		&"receive_player_hit", power, Vector2(direction * 168.0, -39.0),
		true, _player, &"parry",18.0,&"light",_guard_affix
	))
	if applied > 0.0:
		if _guard_affix == Weapons.BLOSSOM and _is_live_enemy(target) and is_instance_valid(_player) and _player.state.mark_proc(_guard_affix):
			target.apply_blossom(_player)
		if rock and _is_live_enemy(target):
			target.call(&"parry_stun",1.15)
		if is_instance_valid(_player) and not _parry_synergies.is_empty() and _player.has_method(&"apply_parry_synergies"):
			_player.call(&"apply_parry_synergies", target, _parry_synergies)
		if is_instance_valid(_player) and _player.has_method(&"credit_rally"):
			_player.call(&"credit_rally", applied)
		HitstopManager.impact(&"heavy", _heading, global_position)
		SfxSynth.play(&"heavy")
	_despawn()
	return applied > 0.0


func _physics_process(delta: float) -> void:
	if _spent or is_queued_for_deletion() or HitstopManager.frozen():
		return
	_life -= delta
	if _life <= 0.0:
		_despawn()
		return

	var seek_target: Node2D = _source if reflected and is_instance_valid(_source) and _is_live_enemy(_source) else _player
	if reflected and seek_target == _player:
		seek_target = _nearest_target()
	if not rock and is_instance_valid(seek_target) and (not arrow or reflected):
		var seek_position: Vector2 = _enemy_center(seek_target) if reflected else seek_target.global_position + Vector2(0, -14)
		var desired: Vector2 = seek_position - global_position
		if not desired.is_zero_approx():
			var turn_rate: float = 5.5 if reflected else 1.30
			_heading = Vector2.from_angle(rotate_toward(_heading.angle(), desired.angle(), turn_rate * delta))

	var start: Vector2 = global_position
	var speed: float = 222.0 if reflected else 104.0
	if arrow:
		speed = Constants.ARROW_SPEED * (1.25 if reflected else 1.0)
	var end: Vector2 = start + _heading * speed * delta
	if rock:
		end = start + _heading * delta + Vector2(0,ROCK_GRAVITY*.5*delta*delta)
		_heading.y += ROCK_GRAVITY*delta
	var query := PhysicsRayQueryParameters2D.create(start, end, Layers.WORLD)
	var collision: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	if not collision.is_empty():
		_despawn()
		return
	global_position = end
	_sprite.rotation = _heading.angle()
	if reflected:
		for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
			var target := node as Node2D
			if _is_live_enemy(_source) and _source.get("in_dungeon") == true and target != _source:
				continue
			if _is_live_enemy(target) and _crosses(start, end, _enemy_center(target), 13.0):
				if hit_enemy(target):
					return
	elif is_instance_valid(_player) and not passed:
		if _crosses(start, end, _player.global_position + Vector2(0, -14), 11.0 if arrow else 13.0):
			try_impact()
			return

	_trail_left -= delta
	if _trail_left <= 0.0:
		_emit_trail()
		_trail_left = 0.020 if arrow else 0.039


func _nearest_target() -> Node2D:
	var candidate: Node2D
	var nearest: float = INF
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var target := node as Node2D
		if _is_live_enemy(target):
			var distance: float = global_position.distance_squared_to(_enemy_center(target))
			if distance < nearest:
				nearest = distance
				candidate = target
	return candidate


func _emit_trail() -> void:
	var effect := Trail.new()
	effect.texture = Pixel.asset(&"wisp_projectile")
	effect.scale = Vector2.ONE * 0.68
	effect.end_scale = Vector2.ONE * 0.23
	effect.tint = Color(1.0, 0.63, 0.30, 0.55) if reflected else Color(0.55, 1.0, 0.85, 0.43)
	effect.lifetime = 0.16
	if rock:
		effect.tint = Color(1.7,1.1,.24,.9) if reflected else Color(1.6,.36,.1,.74)
		effect.lifetime = .12
	if arrow:
		effect.texture = Bestiary.arrow()
		effect.tint = Color(1.7, 1.2, 0.4, 0.72) if reflected else Color(1.6,0.18,0.05,0.6)
		effect.rotation = _heading.angle()
		effect.scale = Vector2(1,0.45)
		effect.end_scale = Vector2(0.5,0.12)
		effect.lifetime = 0.10
	effect.z_index = 4
	effect.add_to_group(&"training_transients")
	get_parent().add_child(effect)
	effect.global_position = global_position


func _despawn() -> void:
	_spent = true
	queue_free()


func _is_live_enemy(target: Node2D) -> bool:
	return is_instance_valid(target) and target.has_method(&"is_alive") and bool(target.call(&"is_alive"))


func _enemy_center(target: Node2D) -> Vector2:
	var center: Vector2 = target.call(&"combat_center")
	return center


func _crosses(start: Vector2, end: Vector2, center: Vector2, radius: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(center, start, end).distance_squared_to(center) <= radius * radius
