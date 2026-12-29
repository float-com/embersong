extends CharacterBody2D

const C := preload("res://src/core/combat_constants.gd")
const Layers := preload("res://src/core/collision_layers.gd")
const Math := preload("res://src/core/combat_math.gd")
const Pixel := preload("res://src/art/procedural_pixel_factory.gd")
const Projectile := preload("res://src/entities/projectiles/wisp_projectile.gd")
const Trail := preload("res://src/entities/player/pixel_trail.gd")
const HitFlash := preload("res://assets/shaders/hit_flash.gdshader")
const CombatEffect := preload("res://src/art/combat_effect.gd")

const DUMMY: int = 0
const GUARD: int = 1
const LANTERN: int = 2
const _DPS_WINDOW: float = 4.0
const _COMBO_WINDOW: float = 2.20
const _GUARD_WINDUP: float = 0.46
const _LANTERN_WINDUP: float = 0.52

@export_enum("Practice dummy", "Night guard", "Nether lantern") var kind: int = DUMMY

var maximum_hp: float = 320.0
var health: float = 320.0
var blossom: Math.Blossom = Math.Blossom.new()
var combo_hits: int = 0
var last_damage: float = 0.0
var stun_left: float = 0.0
var spawn_position: Vector2
var facing: float = -1.0
var _sprite: Sprite2D
var _light: PointLight2D
var _mark_sprite: Sprite2D
var _flash_material: ShaderMaterial
var _flash_left: float = 0.0
var _clock: float = 0.0
var _combo_left: float = 0.0
var _recent_damage: Array[Vector2] = []
var _last_owner: Node2D
var _blossom_owner: Node2D
var _attack_cooldown: float = 0.0
var _windup_left: float = 0.0
var _lunge_left: float = 0.0
var _has_swung: bool = false
var _knockback_left: float = 0.0
var _wall_base_damage: float = 0.0
var _home_heading: float = -1.0
var _wall_ready: bool = false


func _ready() -> void:
	spawn_position = global_position
	maximum_hp = 9999.0 if kind == DUMMY else (122.0 if kind == GUARD else 84.0)
	add_to_group(&"training_enemies")
	collision_layer = Layers.ENEMY
	collision_mask = Layers.WORLD | Layers.ONE_WAY
	floor_snap_length = 2.0
	if kind == LANTERN:
		motion_mode = MOTION_MODE_FLOATING
		collision_mask = Layers.WORLD
	_build_body()
	reset_training_state()


func _build_body() -> void:
	var collider := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 17) if kind == LANTERN else Vector2(16, 24)
	collider.shape = rect
	collider.position.y = _body_center_height()
	add_child(collider)

	_sprite = Sprite2D.new()
	_sprite.position.y = 0.0 if kind == LANTERN else (-15.0 if kind == DUMMY else -19.0)
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = HitFlash
	_sprite.material = _flash_material
	add_child(_sprite)
	_mark_sprite = Sprite2D.new()
	_mark_sprite.texture = Pixel.asset(&"blood_blossom")
	_mark_sprite.modulate = Color(1.54, 1.07, 0.92, 0.98)
	_mark_sprite.z_index = 1
	add_child(_mark_sprite)
	_light = PointLight2D.new()
	_light.position.y = _body_center_height()
	_light.texture = Pixel.light_texture()
	_light.height = 35.0
	_light.texture_scale = 0.58
	_light.color = Color("#91eccc")
	_light.energy = 0.60
	_light.enabled = kind == LANTERN
	add_child(_light)
	z_index = 2


func reset_training_state() -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	collision_layer = Layers.ENEMY
	visible = true
	health = maximum_hp
	blossom = Math.Blossom.new()
	combo_hits = 0
	last_damage = 0.0
	stun_left = 0.0
	_flash_left = 0.0
	_clock = 0.0
	_combo_left = 0.0
	_recent_damage.clear()
	_last_owner = null
	_blossom_owner = null
	_attack_cooldown = 0.90
	_windup_left = 0.0
	_lunge_left = 0.0
	_has_swung = false
	_knockback_left = 0.0
	_wall_base_damage = 0.0
	_home_heading = -1.0
	_wall_ready = false
	facing = -1.0
	_update_visuals()


func enemy_id() -> StringName:
	match kind:
		DUMMY:
			return &"practice_dummy"
		GUARD:
			return &"night_guard"
		_:
			return &"nether_lantern"


func is_alive() -> bool:
	return health > 0.0


func combat_center() -> Vector2:
	return global_position + Vector2(0, _body_center_height())


func damage_per_second() -> float:
	var total: float = 0.0
	for entry: Vector2 in _recent_damage:
		total += entry.y
	var elapsed: float = _clock - _recent_damage[0].x if not _recent_damage.is_empty() else _DPS_WINDOW
	return total / clampf(elapsed, 1.0, _DPS_WINDOW)


func receive_player_hit(
	amount: float, knockback: Vector2, critical: bool, owner: Node2D, damage_kind: StringName = &"normal"
) -> float:
	if amount <= 0.0 or not is_alive():
		return 0.0
	if not knockback.is_zero_approx():
		velocity = knockback
		_knockback_left = 0.30
		_wall_ready = absf(knockback.x) >= C.WALL_SLAM_SPEED
		_wall_base_damage = amount
		_last_owner = owner
		_windup_left = 0.0
		_lunge_left = 0.0
		_attack_cooldown = maxf(0.35, _attack_cooldown)
	var applied: float = _record_damage(amount, owner, damage_kind, critical)
	if kind == DUMMY and (damage_kind == &"normal" or damage_kind == &"critical" or damage_kind == &"parry"):
		combo_hits += 1
		_combo_left = _COMBO_WINDOW
	return applied


func apply_blossom(owner: Node2D) -> void:
	if is_alive():
		blossom.apply()
		_blossom_owner = owner


func parry_stun(duration: float) -> void:
	if not is_alive():
		return
	stun_left = maxf(stun_left, duration)
	_windup_left = 0.0
	_lunge_left = 0.0
	velocity.x = 0.0
	_attack_cooldown = 0.50
	_flash_left = 0.13
	_flash_material.set_shader_parameter("flash_color", Color("#ffc759"))
	_update_visuals()


func launch_wisp() -> Node2D:
	var player := _get_player()
	if player == null or not is_alive():
		return null
	var start: Vector2 = combat_center() + Vector2(facing * 8, -2.0)
	var direction: Vector2 = (player.global_position + Vector2(0, -12) - start).normalized()
	var shot := Projectile.new()
	get_parent().add_child(shot)
	shot.global_position = start
	shot.launch(direction, self, player)
	return shot


func _physics_process(delta: float) -> void:
	if HitstopManager.frozen() or not is_alive():
		return
	_clock += delta
	_flash_left = maxf(0.0, _flash_left - delta)
	_combo_left = maxf(0.0, _combo_left - delta)
	stun_left = maxf(0.0, stun_left - delta)
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_knockback_left = maxf(0.0, _knockback_left - delta)
	while not _recent_damage.is_empty() and _recent_damage[0].x < _clock - _DPS_WINDOW:
		_recent_damage.pop_front()
	if _combo_left <= 0.0:
		combo_hits = 0
	var tick_damage: float = blossom.tick(delta)
	if tick_damage > 0.0:
		if is_instance_valid(_blossom_owner) and _blossom_owner.has_method(&"blossom_damage"):
			tick_damage = float(_blossom_owner.call(&"blossom_damage", tick_damage))
		_record_damage(tick_damage, _blossom_owner, &"blossom", false)
		if not is_alive():
			return

	if _knockback_left > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 118.0 * delta)
	elif stun_left > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 660.0 * delta)
	else:
		_wall_ready = false
		match kind:
			DUMMY:
				velocity.x = move_toward(velocity.x, 0.0, 620.0 * delta)
			GUARD:
				_tick_guard(delta, _get_player())
			LANTERN:
				_tick_lantern(delta, _get_player())

	if kind != LANTERN:
		velocity.y = minf(C.MAX_FALL_SPEED, velocity.y + C.DOWN_GRAVITY * delta)
	var impact_speed: float = velocity.x
	move_and_slide()
	if _wall_ready and is_on_wall():
		_try_wall_slam(impact_speed)
	_update_visuals()


func _tick_guard(delta: float, player: Node2D) -> void:
	if _lunge_left > 0.0:
		_lunge_left = maxf(0.0, _lunge_left - delta)
		velocity.x = facing * 215.0
		if not _has_swung and player != null:
			var difference: Vector2 = player.global_position - global_position
			if absf(difference.x) < 27.0 and absf(difference.y) < 23.0 and difference.x * facing >= -7.0:
				_has_swung = true
				_emit_slash()
				player.call(&"receive_enemy_attack", 17.0, self, combat_center())
		return
	if _windup_left > 0.0:
		_windup_left = maxf(0.0, _windup_left - delta)
		velocity.x = move_toward(velocity.x, 0.0, delta * 800.0)
		if _windup_left <= 0.0:
			_lunge_left = 0.21
			_has_swung = false
			_attack_cooldown = 1.30
			SfxSynth.play(&"swing")
		return
	if player != null:
		var difference: Vector2 = player.global_position - global_position
		if absf(difference.x) < 108.0 and absf(difference.y) < 32.0:
			facing = 1.0 if difference.x >= 0.0 else -1.0
			if absf(difference.x) < 56.0 and _attack_cooldown <= 0.0:
				_windup_left = _GUARD_WINDUP
			velocity.x = facing * (44.0 if absf(difference.x) >= 28.0 else 0.0)
			return

	var home_distance: float = global_position.x - spawn_position.x
	if absf(home_distance) > 30.0:
		_home_heading = -signf(home_distance)
	facing = _home_heading
	velocity.x = 23.0 * _home_heading


func _tick_lantern(delta: float, player: Node2D) -> void:
	var rest_height: float = spawn_position.y + sin(_clock * 2.65) * 7.0
	var rest_x: float = spawn_position.x + cos(_clock * 1.20) * 7.0
	velocity.y = clampf((rest_height - global_position.y) * 4.0, -47.0, 47.0)
	velocity.x = clampf((rest_x - global_position.x) * 3.0, -45.0, 45.0)
	if player == null:
		return
	var difference: Vector2 = player.global_position - global_position
	facing = 1.0 if difference.x >= 0.0 else -1.0
	if _windup_left > 0.0:
		_windup_left = maxf(0.0, _windup_left - delta)
		if _windup_left <= 0.0:
			launch_wisp()
			_attack_cooldown = 2.45
	elif _attack_cooldown <= 0.0 and absf(difference.x) < 228.0 and absf(difference.y) < 145.0:
		_windup_left = _LANTERN_WINDUP


func _try_wall_slam(speed: float) -> void:
	var bonus: float = Math.wall_slam_damage(_wall_base_damage, absf(speed))
	if bonus <= 0.0:
		return
	_wall_ready = false
	parry_stun(C.WALL_SLAM_STUN)
	_record_damage(bonus, _last_owner, &"wall", true)
	SfxSynth.play(&"wall")
	HitstopManager.impact(&"heavy", Vector2(signf(speed), 0), combat_center())


func _record_damage(amount: float, owner: Node2D, damage_kind: StringName, critical: bool) -> float:
	if amount <= 0.0 or not is_alive():
		return 0.0
	last_damage = amount if kind == DUMMY else minf(health, amount)
	health = maxf(1.0 if kind == DUMMY else 0.0, health - amount)
	_recent_damage.append(Vector2(_clock, last_damage))
	_flash_left = 0.12
	_flash_material.set_shader_parameter("flash_color", Color("#ffc65d") if critical else Color("#fff1d7"))
	_update_visuals()
	var label_kind: StringName = &"critical" if critical and damage_kind == &"normal" else damage_kind
	var direction: float = signf(velocity.x)
	var tint: Color = Color("#ff4454") if damage_kind == &"blossom" else Color("#ff7230")
	var style: StringName = label_kind if is_alive() else &"death"
	if damage_kind == &"wall" and is_instance_valid(owner):
		direction = signf(owner.global_position.x - global_position.x)
	CombatEffect.new().play(get_parent(), combat_center(), style, direction, tint)
	GameEvents.damage_number.emit(combat_center(), last_damage, label_kind)
	if not is_alive():
		visible = false
		collision_layer = 0
		velocity = Vector2.ZERO
		if is_instance_valid(owner) and owner.has_method(&"confirm_enemy_defeat"):
			owner.call(&"confirm_enemy_defeat")
		GameEvents.enemy_defeated.emit(enemy_id())
	return last_damage


func _body_center_height() -> float:
	return 0.0 if kind == LANTERN else -12.0


func _get_player() -> Node2D:
	return get_tree().get_first_node_in_group(&"training_player") as Node2D


func _update_visuals() -> void:
	var identifier: StringName = &"dummy"
	if kind == GUARD:
		identifier = &"guard"
	elif kind == LANTERN:
		identifier = &"lantern_wisp"
	if kind != DUMMY:
		if _flash_left > 0.07:
			identifier = StringName(String(identifier) + "_hurt")
		elif _windup_left > 0.0:
			identifier = StringName(String(identifier) + "_telegraph")
		elif floori(_clock * 5.0) % 2 == 1:
			identifier = StringName(String(identifier) + "_idle_1")
	_sprite.texture = Pixel.asset(identifier)
	_sprite.flip_h = facing < 0.0
	_flash_material.set_shader_parameter("hit_flash", clampf(_flash_left * 4.8, 0.0, 0.63))
	_mark_sprite.visible = blossom.stacks > 0
	_mark_sprite.position = Vector2(-12, _body_center_height() - 19 + 2 * sin(_clock * 5.0))
	_light.energy = 0.65 + 0.10 * sin(_clock * 5.0) + (0.45 if _windup_left > 0.0 else 0.0)
	queue_redraw()


func _draw() -> void:
	var crown: float = -38.0 if kind == GUARD else -16.0
	if kind != DUMMY and is_alive() and health < maximum_hp:
		var hp_bar := Rect2(-12, crown - 5, 24, 3)
		draw_rect(hp_bar, Color("#220f1e"))
		draw_rect(Rect2(hp_bar.position + Vector2(1, 1), Vector2(ceilf(22 * health / maximum_hp), 1)), Color("#ff7360"))
	if _mark_sprite.visible:
		for i: int in blossom.stacks:
			draw_rect(Rect2(_mark_sprite.position + Vector2(-4 + i * 3, 6), Vector2(2, 1)), Color(1.5, 0.35, 0.25))
	if kind != DUMMY and is_alive() and _windup_left > 0.0:
		var top: float = crown - 18.0
		var pulse: float = 1.18 + 0.21 * sin(_clock * 30.0)
		var gold := Color(pulse, pulse * 0.78, pulse * 0.35)
		draw_rect(Rect2(-2, top - 1, 4, 11), Color("#291b27"))
		draw_rect(Rect2(-1, top, 2, 6), gold)
		draw_rect(Rect2(-1, top + 8, 2, 2), gold)
	if is_alive() and stun_left > 0.0:
		for index: int in 3:
			var phase: float = _clock * 8.0 + index * TAU / 3.0
			var point := Vector2(cos(phase) * 9, (crown - 9 if kind != DUMMY else -35.0) + sin(phase) * 2.0)
			draw_rect(Rect2(point.round(), Vector2(2, 2)), Color(1.25, 0.95, 0.45))


func _emit_slash() -> void:
	var effect := Trail.new()
	effect.texture = Pixel.asset(&"fx_arc")
	effect.tint = Color(0.85, 0.72, 1.15, 0.85)
	effect.flip_h = facing < 0.0
	effect.lifetime = 0.18
	effect.z_index = 4
	effect.add_to_group(&"training_transients")
	get_parent().add_child(effect)
	effect.global_position = combat_center() + Vector2(13.0 * facing, 0)
