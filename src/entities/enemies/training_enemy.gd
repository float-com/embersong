extends CharacterBody2D

const C := preload("res://src/core/combat_constants.gd")
const Layers := preload("res://src/core/collision_layers.gd")
const Math := preload("res://src/core/combat_math.gd")
const Pixel := preload("res://src/art/procedural_pixel_factory.gd")
const Projectile := preload("res://src/entities/projectiles/wisp_projectile.gd")
const Trail := preload("res://src/entities/player/pixel_trail.gd")
const HitFlash := preload("res://assets/shaders/hit_flash.gdshader")
const CombatEffect := preload("res://src/art/combat_effect.gd")
const GolemArt := preload("res://src/art/golem_art.gd")
const Dungeon := preload("res://src/core/dungeon_generator.gd")

const Family = preload("res://src/entities/enemies/tribe_slime_behavior.gd")
const Bestiary := preload("res://src/art/night_bestiary.gd")
const Spirit := preload("res://src/art/spirit_effect.gd")
const Weapons := preload("res://src/core/weapon_catalog.gd")
const Synergy := preload("res://src/core/synergy_catalog.gd")
const MetaUpgrades := preload("res://src/core/meta_upgrades.gd")
const ARCHER: int = Dungeon.ARCHER
const BAT: int = Dungeon.BAT
const SHIELD: int = Dungeon.SHIELD
const MAGE: int = Dungeon.MAGE
const WARD_RANGE: float = 207.0
const DUMMY: int = 0
const GUARD: int = Dungeon.GUARD
const LANTERN: int = Dungeon.WISP
const GOLEM: int = Dungeon.GOLEM
const MAX_POISE: float = 100.0
signal defeated
const _DPS_WINDOW: float = 4.0
const _COMBO_WINDOW: float = 2.20
const _GUARD_WINDUP: float = 0.46
const _LANTERN_WINDUP: float = 0.52

@export_enum("Practice dummy", "Night guard", "Nether lantern", "Red golem", "Tomb archer", "Scarlet bat", "Bronze sentinel", "Nether mage") var kind: int = DUMMY
var in_dungeon: bool = false
var encounter_active: bool = true
var family: Family
var hp_scale: float = 1.0
var atk_scale: float = 1.0
var elite_affix: StringName = &""
var frost_ward_active: bool = false
var _ember_aura_clock: float = 0.0
var _ember_aura_warn: float = 0.0
var poise: float = MAX_POISE
var smash: bool = true
var _turn_delay: float = 0.0

var aim: Vector2 = Vector2.ZERO
var _dive_vector: Vector2 = Vector2.DOWN
var _ward_caster: Node2D
var _ward_ally: Node2D
var _saved_ward: int = -1
var exposed_left: float = 0.0
var trap_left: float = 0.0
var trail_left: float = 0.0
var block_left: float = 0.0
var squash_left: float = 0.0
var _sprite_height: float
var reaper_kill: bool = false
var _reaper_push: bool = false
var maximum_hp: float = 320.0
var health: float = 320.0
var blossom: Math.Blossom = Math.Blossom.new()
var status: Math.StatusState = Math.StatusState.new()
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
var _status_owner: Node2D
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
	if in_dungeon:
		maximum_hp = 79.0 if kind == GUARD else 32.5
	if kind == GOLEM:
		maximum_hp = 360.0
	match kind:
		ARCHER: maximum_hp = 45.0
		BAT: maximum_hp = 27.0
		SHIELD: maximum_hp = 122.0
		MAGE: maximum_hp = 67.0
	if kind >= Dungeon.TORCH_BRUTE and kind <= Dungeon.CRYO_SLIME:
		family = Family.new(self)
	if kind != DUMMY and not is_equal_approx(hp_scale, 1.0):
		maximum_hp = roundf(maximum_hp * hp_scale)
	frost_ward_active = kind == GOLEM and elite_affix == &"frost_ward"
	add_to_group(&"training_enemies")
	collision_layer = Layers.ENEMY
	collision_mask = Layers.WORLD | Layers.ONE_WAY
	floor_snap_length = 2.0
	if kind in [LANTERN,BAT]:
		motion_mode = MOTION_MODE_FLOATING
		collision_mask = Layers.WORLD
	_build_body()
	reset_training_state()


func _build_body() -> void:
	var collider := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 17) if kind in [LANTERN,BAT] else Vector2(16, 24)
	if kind == GOLEM:
		rect.size = Vector2(32, 49)
	elif kind in [ARCHER, SHIELD, MAGE]:
		rect.size = Vector2(16, 32)
	if family:
		rect.size = Vector2(23,18) if family.slime else Vector2(19,32)
	collider.shape = rect
	collider.position.y = _body_center_height()
	add_child(collider)

	_sprite = Sprite2D.new()
	_sprite.position.y = 0.0 if kind == LANTERN else (-15.0 if kind == DUMMY else -19.0)
	if kind == GOLEM:
		_sprite.position.y = -39.0
	match kind:
		ARCHER: _sprite.position.y = -25
		BAT: _sprite.position.y = 0
		SHIELD: _sprite.position.y = -29
		MAGE: _sprite.position.y = -31
	if family:
		_sprite.position.y = -20 if family.slime else -33
	_sprite_height = _sprite.position.y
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
	if kind == GOLEM:
		_light.enabled = true
		_light.height = 44
		_light.texture_scale = 1.04
		_light.color = Color("#ff6d43")
	if kind >= ARCHER and kind <= MAGE:
		_light.enabled = true
		_light.texture_scale = 0.49
		_light.color = [Color("#ff766c"),Color("#ed454a"),Color("#f9b677"),Color("#9dbbff")][kind-ARCHER]
	if family:
		_light.enabled = true
		_light.texture_scale = .36
		_light.color = Family.GLOW[family.index]
	add_child(_light)
	z_index = 2


func reset_training_state() -> void:
	if family: family.reset()
	global_position = spawn_position
	velocity = Vector2.ZERO
	collision_layer = Layers.ENEMY
	visible = true
	aim = Vector2.ZERO
	_dive_vector = Vector2.DOWN
	_ward_caster = null
	_ward_ally = null
	_saved_ward = -1
	exposed_left = 0
	trap_left = 0
	trail_left = 0
	block_left = 0
	squash_left = 0
	reaper_kill = false
	_reaper_push = false
	health = maximum_hp
	poise = MAX_POISE
	smash = true
	_turn_delay = 0.0
	blossom = Math.Blossom.new()
	status = Math.StatusState.new()
	combo_hits = 0
	last_damage = 0.0
	stun_left = 0.0
	_flash_left = 0.0
	_clock = 0.0
	_combo_left = 0.0
	_recent_damage.clear()
	_last_owner = null
	_blossom_owner = null
	_status_owner = null
	_attack_cooldown = 0.90 + (fposmod(spawn_position.x*0.013,0.64) if kind == BAT else 0.0)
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
	if family: return Family.IDS[family.index]
	match kind:
		DUMMY:
			return &"practice_dummy"
		GUARD:
			return &"night_guard"
		GOLEM:
			return &"red_golem"
		ARCHER: return &"tomb_archer"
		BAT: return &"scarlet_bat"
		SHIELD: return &"bronze_sentinel"
		MAGE: return &"nether_mage"
		_: return &"nether_lantern"


func is_boss() -> bool:
	return false


func _scaled_attack(base: float) -> float:
	return base if is_equal_approx(atk_scale, 1.0) else roundf(base * atk_scale)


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
	amount: float, knockback: Vector2, critical: bool, owner: Node2D, damage_kind: StringName = &"normal",
	poise_damage: float = 18.0, weight: StringName = &"light", affix: StringName = &"", side: float = 0.0
) -> float:
	if amount <= 0.0 or not is_alive():
		return 0.0
	if kind == GOLEM and frost_ward_active:
		if weight == &"heavy" or weight == &"dive" or damage_kind == &"burn":
			frost_ward_active = false
			Spirit.new().play(get_parent(), combat_center(), &"shatter", facing, 42.0)
			SfxSynth.play(&"frost_shatter")
		else:
			amount *= 0.65
	if kind == SHIELD and stun_left <= 0:
		var direction: float = side
		if direction == 0:
			direction = owner.global_position.x - global_position.x if is_instance_valid(owner) else -knockback.x
		if weight == &"dive":
			parry_stun(C.PARRY_STUN)
			Spirit.new().play(get_parent(),combat_center(),&"poise")
			SfxSynth.play(&"rupture")
		elif weight == &"light" and damage_kind == &"normal" and facing*direction >= 0:
			block_left = 0.17
			var point := combat_center()+Vector2(facing*15,-4)
			Spirit.new().play(get_parent(),point,&"block",facing)
			HitstopManager.impact(&"block",Vector2(facing,-0.2),point)
			SfxSynth.play(&"clang")
			_update_visuals()
			return 0.0
	if affix == Weapons.SUNDER:
		poise_damage *= 1.5
	if kind == GOLEM and poise > 0.0:
		poise = maxf(0.0, poise - poise_damage)
		if poise == 0.0:
			parry_stun(1.65)
			GameEvents.combat_bubble.emit(combat_center(), "破绽！")
		else:
			knockback = Vector2.ZERO
	# Frost Shatter: heavy, dive or wall impacts shatter frosted enemies for +35% burst.
	var shattered_frost: bool = false
	if status.frosted() and (weight == &"heavy" or weight == &"dive" or damage_kind == &"wall"):
		if status.consume_shatter() > 1.0:
			amount *= Synergy.SHATTER_BONUS
			critical = true
			shattered_frost = true
			Spirit.new().play(get_parent(), combat_center(), &"shatter", facing, 38.0)
			GameEvents.combat_bubble.emit(combat_center() + Vector2(0.0, -28.0), "碎冰！")
			SfxSynth.play(&"frost_shatter")
	# Oil + Fire/Pyro Ignite: triggers explosive splash + Burning.
	var is_fire_hit: bool = (
		damage_kind in [&"blossom", &"burn", &"fire"]
		or (is_instance_valid(owner) and owner.get("state") != null and owner.state.skill_active() and damage_kind == &"normal")
	)
	if family:
		is_fire_hit = is_fire_hit or damage_kind in [&"fire",&"pyro",&"ignite"] or weight==&"spell" and damage_kind==&"normal"
		amount = family.defend(amount,owner,is_fire_hit,weight)
	var should_ignite: bool = status.oiled() and is_fire_hit
	if not knockback.is_zero_approx():
		velocity = knockback
		_knockback_left = 0.30
		_wall_ready = absf(knockback.x) >= C.WALL_SLAM_SPEED
		_wall_base_damage = amount
		_reaper_push = affix == Weapons.REAPER
		_last_owner = owner
		_windup_left = 0.0
		_lunge_left = 0.0
		_attack_cooldown = maxf(0.35, _attack_cooldown)
	var applied: float = _record_damage(amount, owner, damage_kind, critical, affix == Weapons.REAPER)
	if should_ignite and is_alive():
		_trigger_ignite(owner)
	if kind == DUMMY and (damage_kind == &"normal" or damage_kind == &"critical" or damage_kind == &"parry"):
		combo_hits += 1
		_combo_left = _COMBO_WINDOW
	if shattered_frost:
		_flash_material.set_shader_parameter("flash_color", Color("#8ff6ff"))
	return applied


func apply_oil(owner: Node2D) -> void:
	if is_alive():
		status.apply_oil()
		_status_owner = owner
		queue_redraw()


func apply_frost(owner: Node2D) -> void:
	if is_alive():
		status.apply_frost()
		_status_owner = owner
		_update_visuals()


func apply_burn(owner: Node2D) -> bool:
	if not is_alive():
		return false
	_status_owner = owner
	if family and not status.oiled():
		family.panic_or_shatter(owner)
		if not is_alive(): return false
	if status.oiled():
		_trigger_ignite(owner)
		return true
	status.apply_burn()
	queue_redraw()
	return false


func _trigger_ignite(owner: Node2D) -> void:
	if not status.try_ignite():
		return
	_status_owner = owner
	var origin: Vector2 = combat_center()
	var scale: float = 1.0
	if is_instance_valid(owner) and owner.has_method(&"crimson_scroll_scale"):
		scale = float(owner.call(&"crimson_scroll_scale"))
	var burst: float = Synergy.IGNITE_BURST_DAMAGE * scale
	CombatEffect.new().play(get_parent(), origin, &"dive", 1.0, Color("#ff682b"), Synergy.IGNITE_RADIUS)
	GameEvents.combat_bubble.emit(origin + Vector2(0.0, -28.0), "爆燃！")
	SfxSynth.play(&"oil_ignite")
	var victims: Array[Node2D] = []
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var foe := node as Node2D
		if foe != null and foe.get_parent() == get_parent() and bool(foe.call(&"is_alive")):
			if Vector2(foe.call(&"combat_center")).distance_to(origin) <= Synergy.IGNITE_RADIUS:
				# Clear oil on splash targets first so chained ignites stay bounded.
				var st: Math.StatusState = foe.get("status") as Math.StatusState
				if st != null:
					st.oil_left = 0.0
					st.apply_burn()
				victims.append(foe)
	for victim: Node2D in victims:
		if bool(victim.call(&"is_alive")):
			# Splash has already installed burn. Signal panic once at ignition
			# rather than repeatedly extending it on damage-over-time ticks.
			if victim.get(&"kind")==Dungeon.TORCH_BRUTE:
				var tribe := victim.get(&"family") as Family
				if tribe: tribe.panic_or_shatter(owner)
			victim.call(&"_record_damage", burst, owner, &"burn", true, false, false)


func knock_away(direction: float) -> void:
	if is_alive():
		parry_stun(0.35)
		velocity = Vector2(direction*243,-106)
		_knockback_left = 0.31
		_wall_ready = false


func apply_blossom(owner: Node2D) -> void:
	if is_alive():
		blossom.apply(int(owner.call(&"blossom_limit")) if is_instance_valid(owner) and owner.has_method(&"blossom_limit") else C.BLOSSOM_STACK_CAP)
		_blossom_owner = owner


func on_parried_melee(hero: Node2D) -> void:
	if family:
		family.parried(hero)
	else:
		parry_stun(C.PARRY_STUN)


func parry_stun(duration: float) -> void:
	if not is_alive():
		return
	stun_left = maxf(stun_left, duration)
	if kind == GOLEM:
		poise = 0.0
		if frost_ward_active:
			frost_ward_active = false
			Spirit.new().play(get_parent(), combat_center(), &"shatter", facing, 42.0)
			SfxSynth.play(&"frost_shatter")
		# Interrupting a gold sweep cancels its recovery timer. Advance to
		# the red attack now so a successful guard cannot loop gold forever.
		if not smash and (_lunge_left > 0.0 or _windup_left > 0.0):
			smash = true
	_windup_left = 0.0
	_lunge_left = 0.0
	velocity.x = 0.0
	_attack_cooldown = 0.50
	_flash_left = 0.13
	_flash_material.set_shader_parameter("flash_color", Color("#ffc759"))
	_update_visuals()


func launch_wisp(angle: float = 0.0) -> Node2D:
	var player := _get_player()
	if player == null or not is_alive():
		return null
	var start: Vector2 = combat_center() + Vector2(facing * 8, -2.0)
	var direction: Vector2 = (player.global_position + Vector2(0, -12) - start).normalized()
	var shot := Projectile.new()
	get_parent().add_child(shot)
	shot.global_position = start
	shot.launch(direction.rotated(angle), self, player)
	if not is_equal_approx(atk_scale, 1.0):
		shot.damage = _scaled_attack(shot.damage)
	return shot


func set_encounter(active: bool) -> void:
	if encounter_active == active:
		return
	encounter_active = active
	if not active:
		# Keep the body, gravity and all existing status timers in the simulation.
		# An interrupted ranged warning must never fire immediately on re-entry.
		_windup_left = 0.0
		_lunge_left = 0.0
		_ward_ally = null
		_attack_cooldown = maxf(_attack_cooldown,0.25)
		if _knockback_left <= 0:
			velocity.x = 0
		if kind in [LANTERN,BAT]:
			velocity.y = 0


func _physics_process(delta: float) -> void:
	if HitstopManager.frozen():
		return
	if not is_alive():
		if family: family.death_step(delta)
		return
	if family:
		family.panic = maxf(0,family.panic-delta)
		family.bounce = maxf(0,family.bounce-delta)
	_clock += delta
	_flash_left = maxf(0.0, _flash_left - delta)
	squash_left = maxf(0.0,squash_left-delta)
	block_left = maxf(0.0,block_left-delta)
	exposed_left = maxf(0.0,exposed_left-delta)
	trap_left = maxf(0.0,trap_left-delta)
	trail_left = maxf(0.0,trail_left-delta)
	_combo_left = maxf(0.0, _combo_left - delta)
	stun_left = maxf(0.0, stun_left - delta)
	_turn_delay = maxf(0.0, _turn_delay - delta)
	if kind == GOLEM and poise <= 0.0 and stun_left <= 0.0:
		poise = MAX_POISE
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_knockback_left = maxf(0.0, _knockback_left - delta)
	while not _recent_damage.is_empty() and _recent_damage[0].x < _clock - _DPS_WINDOW:
		_recent_damage.pop_front()
	if _combo_left <= 0.0:
		combo_hits = 0
	var marked: bool = blossom.stacks > 0
	var tick_damage: float = blossom.tick(delta)
	if tick_damage > 0.0:
		if is_instance_valid(_blossom_owner) and _blossom_owner.has_method(&"blossom_damage"):
			tick_damage = float(_blossom_owner.call(&"blossom_damage", tick_damage))
		_record_damage(tick_damage, _blossom_owner, &"blossom", false, false, marked)
		if not is_alive():
			return
	var burn_damage: float = status.tick(delta)
	if burn_damage > 0.0:
		var b_scale: float = 1.0
		if is_instance_valid(_status_owner) and _status_owner.has_method(&"crimson_scroll_scale"):
			b_scale = float(_status_owner.call(&"crimson_scroll_scale"))
		_record_damage(burn_damage * b_scale, _status_owner, &"burn", false, false, false)
		if not is_alive():
			return

	var pace: float = status.speed_scale()
	var ai_delta: float = delta * pace * (1.18 if kind == GOLEM and elite_affix == &"frenzy" else 1.0)
	if kind == GOLEM and elite_affix == &"ember_aura" and stun_left <= 0.0 and is_alive():
		_tick_ember_aura(ai_delta, _get_player())
	if _knockback_left > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 118.0 * delta)
	elif stun_left > 0.0 or not encounter_active:
		velocity.x = move_toward(velocity.x, 0.0, 660.0 * delta)
		if not encounter_active:
			_windup_left = 0.0
			_lunge_left = 0.0
	else:
		_wall_ready = false
		match kind:
			DUMMY:
				velocity.x = move_toward(velocity.x, 0.0, 620.0 * delta)
			GUARD:
				_tick_guard(ai_delta, _get_player())
			LANTERN:
				_tick_lantern(ai_delta, _get_player())
			GOLEM:
				_tick_golem(ai_delta, _get_player())

			ARCHER: _tick_archer(ai_delta,_get_player())
			BAT: _tick_bat(ai_delta,_get_player())
			SHIELD: _tick_shield(ai_delta,_get_player())
			MAGE: _tick_mage(ai_delta,_get_player())
			_: if family: family.tick(ai_delta,_get_player())
		if pace < 0.99:
			velocity.x *= pace
			if kind in [LANTERN, BAT]:
				velocity.y *= pace

	if kind not in [LANTERN,BAT]:
		velocity.y = minf(C.MAX_FALL_SPEED, velocity.y + C.DOWN_GRAVITY * delta)
	var impact_speed: float = velocity.x
	move_and_slide()
	if _wall_ready and is_on_wall():
		_try_wall_slam(impact_speed)
	_update_visuals()


func _tick_archer(delta: float, hero: Node2D) -> void:
	velocity.x = 0.0
	if hero == null:
		return
	var target := hero.global_position + Vector2(0,-14)
	if _windup_left > 0:
		if _windup_left > C.AIM_LOCK + 0.00001:
			aim = target
			facing = 1 if aim.x >= global_position.x else -1
		_windup_left = maxf(0.0,_windup_left-delta)
		if _windup_left <= 0.00001:
			_windup_left = 0.0
			var shot := Projectile.new()
			get_parent().add_child(shot)
			shot.global_position = _bow_tip()
			shot.launch(shot.global_position.direction_to(aim),self,hero,true)
			if not is_equal_approx(atk_scale, 1.0):
				shot.damage = _scaled_attack(shot.damage)
			_lunge_left = 0.18
			_attack_cooldown = 2.19
			SfxSynth.play(&"arrow")
		return
	_lunge_left = maxf(0.0,_lunge_left-delta)
	if target.distance_to(global_position) <= 376:
		_turn_to(target.x-global_position.x)
		if _attack_cooldown <= 0.0:
			aim = target
			_windup_left = C.ARROW_AIM
			SfxSynth.play(&"draw_bow")


func _bow_tip() -> Vector2:
	var origin := global_position + Vector2(facing*10,-23)
	return origin + origin.direction_to(aim)*minf(13,origin.distance_to(aim)*0.35)


func _tick_bat(delta: float, hero: Node2D) -> void:
	var orbit: float = _clock*2.33 + spawn_position.x*0.079
	if _lunge_left > 0.0:
		_lunge_left = maxf(0.0,_lunge_left-delta)
		velocity = _dive_vector * 289.0
		if hero and not _has_swung:
			var p := hero.global_position + Vector2(0,-14)
			if Geometry2D.get_closest_point_to_segment(p,global_position,global_position+velocity*delta).distance_to(p) < 17.0:
				_has_swung = true
				hero.call(&"receive_enemy_attack",_scaled_attack(12.0),self,combat_center())
		return
	if _windup_left > 0.0:
		velocity = Vector2(-facing*27,-21)
		_windup_left = maxf(0.0,_windup_left-delta)
		if _windup_left <= 0:
			_dive_vector = global_position.direction_to(aim)
			_lunge_left = clampf(global_position.distance_to(aim)/289+0.08,0.26,0.83)
			_attack_cooldown = _lunge_left+1.68
			_has_swung = false
		return
	var perch := spawn_position + Vector2(cos(orbit)*26,sin(orbit*1.4)*12)
	if hero and hero.global_position.distance_to(global_position) < 268:
		var p := hero.global_position + Vector2(0,-14)
		var flank: float = -1.0 if int(spawn_position.x)%3 == 0 else 1.0
		# Return upwards after a miss before choosing the next approach.
		if _attack_cooldown < 1.13:
			perch = p+Vector2(flank*75+cos(orbit)*34,-80+sin(orbit)*25)
		facing = signf(p.x-global_position.x) if absf(p.x-global_position.x)>1 else facing
		if _attack_cooldown <= 0.0 and absf(p.y-global_position.y)<166:
			aim = p
			_windup_left = 0.38
			SfxSynth.play(&"screech")
	velocity = ((perch-global_position)*4.15).limit_length(141.0)


func _tick_shield(delta: float, hero: Node2D) -> void:
	velocity.x = 0
	if not hero:
		return
	var dist := hero.global_position-global_position
	if _lunge_left > 0.0:
		_lunge_left = maxf(0,_lunge_left-delta)
		velocity.x = facing*151.0
		if not _has_swung and absf(dist.y) < 29 and dist.x*facing > -6 and dist.x*facing < 36:
			_has_swung = true
			_emit_slash()
			hero.call(&"receive_enemy_attack",_scaled_attack(22.0),self,combat_center())
		return
	if _windup_left > 0.0:
		_windup_left = maxf(0,_windup_left-delta)
		if _windup_left == 0:
			_lunge_left = 0.22
			_attack_cooldown = 1.65
			_turn_delay = 0.76
			_has_swung = false
			SfxSynth.play(&"reap")
		return
	if dist.length() < 262 and absf(dist.y) < 44 and _turn_to(dist.x):
		_turn_delay = 0.56
		if absf(dist.x) < 59 and _attack_cooldown <= 0:
			_windup_left = 0.52
		elif absf(dist.x) > 31:
			velocity.x = facing*32


func warded() -> bool:
	return is_instance_valid(_ward_caster) and bool(_ward_caster.call(&"maintains_ward",self))


func maintains_ward(ally: Node2D) -> bool:
	return is_alive() and kind == MAGE and stun_left <= 0 and ally == _ward_ally and global_position.distance_to(ally.global_position) <= WARD_RANGE


func set_ward(source: Node2D) -> void:
	_ward_caster = source


func restore_ward(foes: Array) -> void:
	if kind == MAGE and _saved_ward >= 0 and _saved_ward < foes.size() and foes[_saved_ward] != self:
		_ward_ally = foes[_saved_ward]
		_ward_ally.call(&"set_ward",self)


func _protect_ally() -> void:
	if is_instance_valid(_ward_ally) and bool(_ward_ally.call(&"is_alive")) and maintains_ward(_ward_ally) and bool(_ward_ally.call(&"warded")):
		return
	_ward_ally = null
	var nearest: float = WARD_RANGE
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var foe := node as Node2D
		if not foe or foe == self or foe.get_parent() != get_parent() or not bool(foe.call(&"is_alive")) or bool(foe.call(&"warded")):
			continue
		var distance: float = foe.global_position.distance_to(global_position)
		if distance < nearest:
			nearest = distance
			_ward_ally = foe
	if _ward_ally:
		_ward_ally.call(&"set_ward",self)


func _tick_mage(delta: float, hero: Node2D) -> void:
	velocity.x = 0.0
	_protect_ally()
	if not hero:
		return
	_lunge_left = maxf(0,_lunge_left-delta)
	if _windup_left > 0:
		_windup_left = maxf(0,_windup_left-delta)
		if _windup_left <= 0.00001:
			_windup_left = 0.0
			_lunge_left = 0.28
			_attack_cooldown = 2.72
			Spirit.new().play(get_parent(),aim,&"pillar",1,C.MAGE_RADIUS)
			SfxSynth.play(&"eruption")
			var dist := aim-hero.global_position
			if absf(dist.x) <= C.MAGE_RADIUS and dist.y >= -5 and dist.y <= 67:
				hero.call(&"receive_enemy_attack",29.0,self,aim,false)
		return
	var distance := hero.global_position-global_position
	if distance.length() < 296 and _turn_to(distance.x) and _attack_cooldown == 0:
		aim = hero.global_position
		if get_parent().has_method(&"floor_at"):
			aim.y = float(get_parent().call(&"floor_at",aim))
		else:
			aim.y = global_position.y
		_windup_left = C.MAGE_WARNING
		SfxSynth.play(&"seal")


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
			_turn_delay = 0.48
			_has_swung = false
			_attack_cooldown = 1.30
			SfxSynth.play(&"swing")
		return
	if player != null:
		var difference: Vector2 = player.global_position - global_position
		if absf(difference.x) < (225.0 if in_dungeon else 108.0) and absf(difference.y) < 32.0:
			if in_dungeon and not _turn_to(difference.x):
				velocity.x = 0.0
				return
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


func _turn_to(dx: float) -> bool:
	if dx * facing < 0.0 and _turn_delay > 0.0:
		return false
	facing = 1.0 if dx >= 0 else -1.0
	# Commit to a direction long enough for a dodge through the body.
	_turn_delay = 0.43 if kind == GOLEM else 0.33
	return true


func _tick_golem(delta: float, player: Node2D) -> void:
	if player == null:
		return
	var distance: Vector2 = player.global_position - global_position
	if _lunge_left > 0.0:
		_lunge_left = maxf(0.0, _lunge_left - delta)
		if _lunge_left == 0.0:
			smash = not smash
		return
	if _windup_left > 0.0:
		_windup_left = maxf(0.0, _windup_left - delta)
		if _windup_left > 0.0:
			return
		var point := global_position + Vector2(facing * 32, -2)
		_lunge_left = 0.29
		_attack_cooldown = 1.12
		_turn_delay = 0.66
		if smash:
			CombatEffect.new().play(get_parent(), point, &"dive", facing, Color("#ff3c29"), 31)
			GameEvents.screen_shake.emit(Vector2.DOWN, 4.0)
			SfxSynth.play(&"cleave")
		else:
			CombatEffect.new().play(get_parent(), combat_center(), &"dragon", facing, Color("#ffd683"), 49)
			SfxSynth.play(&"reap")
		if distance.x * facing >= -5 and distance.x * facing <= (70.0 if smash else 63.0) and absf(distance.y) < 39:
			player.call(&"receive_enemy_attack", _scaled_attack(34.0 if smash else 21.0), self, combat_center(), not smash)
		return
	velocity.x = 0.0
	if not _turn_to(distance.x):
		return
	if absf(distance.x) > 52:
		velocity.x = facing * 41.0
	elif absf(distance.y) < 42 and _attack_cooldown <= 0.0:
		_windup_left = 0.84 if smash else 0.56


func _tick_ember_aura(delta: float, hero: Node2D) -> void:
	if hero == null:
		return
	if _ember_aura_warn > 0.0:
		_ember_aura_warn = maxf(0.0, _ember_aura_warn - delta)
		if _ember_aura_warn <= 0.0:
			Spirit.new().play(get_parent(), combat_center(), &"frenzy", facing, 54.0)
			SfxSynth.play(&"fire")
			if hero.global_position.distance_to(global_position) <= 58.0 and absf(hero.global_position.y - global_position.y) < 36.0:
				hero.call(&"receive_enemy_attack", _scaled_attack(10.0), self, combat_center(), false)
		return
	_ember_aura_clock += delta
	if _ember_aura_clock >= 2.6 and hero.global_position.distance_to(global_position) <= 160.0:
		_ember_aura_clock = 0.0
		_ember_aura_warn = 0.45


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
			if in_dungeon:
				launch_wisp(-0.6)
				launch_wisp(0.6)
			_attack_cooldown = 2.45
	elif _attack_cooldown <= 0.0 and absf(difference.x) < 228.0 and absf(difference.y) < 145.0:
		_windup_left = _LANTERN_WINDUP


func _try_wall_slam(speed: float) -> void:
	var bonus: float = Math.wall_slam_damage(_wall_base_damage, absf(speed))
	if is_instance_valid(_last_owner) and _last_owner.has_method(&"wall_bonus"):
		bonus *= float(_last_owner.call(&"wall_bonus"))
	if bonus <= 0.0:
		return
	_wall_ready = false
	parry_stun(C.WALL_SLAM_STUN)
	GameEvents.wall_slam_triggered.emit({"enemy": self, "owner": _last_owner, "bonus": bonus})
	if status.frosted() and status.consume_shatter() > 1.0:
		bonus *= Synergy.SHATTER_BONUS
		Spirit.new().play(get_parent(), combat_center(), &"shatter", facing, 38.0)
		SfxSynth.play(&"frost_shatter")
	_record_damage(bonus, _last_owner, &"wall", true, _reaper_push)
	SfxSynth.play(&"wall")
	HitstopManager.impact(&"heavy", Vector2(signf(speed), 0), combat_center())


func _record_damage(amount: float, owner: Node2D, damage_kind: StringName, critical: bool, reaper: bool = false, marked: bool = false) -> float:
	if amount <= 0.0 or not is_alive():
		return 0.0
	if family and damage_kind in [&"burn",&"blossom"]:
		if family.ice_shell:
			amount += family.shatter()
		elif kind == Dungeon.TORCH_BRUTE and not status.burning():
			family.panic_or_shatter(owner)
	if warded():
		amount *= 0.50
	if exposed_left > 0:
		amount *= C.EROSION_POWER
	squash_left = C.SQUASH_TIME
	last_damage = amount if kind == DUMMY else minf(health, amount)
	health = maxf(1.0 if kind == DUMMY else 0.0, health - amount)
	_recent_damage.append(Vector2(_clock, last_damage))
	_flash_left = 0.12
	_flash_material.set_shader_parameter("flash_color", Color("#ffc65d") if critical else Color("#fff1d7"))
	_update_visuals()
	var label_kind: StringName = &"critical" if critical and damage_kind in [&"normal",&"fire"] else damage_kind
	var direction: float = signf(velocity.x)
	var tint: Color = Color("#ff4454") if damage_kind == &"blossom" else Color("#ff7230")
	var style: StringName = label_kind if is_alive() else &"death"
	if damage_kind == &"wall" and is_instance_valid(owner):
		direction = signf(owner.global_position.x - global_position.x)
	var theme := CombatEffect.blossom_theme(owner if damage_kind == &"blossom" else null)
	CombatEffect.new().play(get_parent(), combat_center(), style, direction, tint, 1.0, false, false, theme)
	GameEvents.damage_number.emit(combat_center(), last_damage, label_kind)
	if not is_alive():
		collision_layer = 0
		if family:
			family.die(owner)
		else:
			visible = false
			velocity = Vector2.ZERO
		if is_instance_valid(owner) and owner.has_method(&"confirm_enemy_defeat"):
			owner.call(&"confirm_enemy_defeat", self)
		reaper_kill = reaper
		HitstopManager.finisher()
		# The red slime stays visible and kickable until the actual detonation.
		if kind != Dungeon.PYRO_SLIME:
			var debris := &"shatter"
			if family:
				debris = &"ice_chip" if kind == Dungeon.CRYO_SLIME else &"cinders"
			Spirit.new().play(get_parent(),combat_center(),debris,facing,54.0 if kind == GOLEM else 37.0)
		SfxSynth.play(&"rupture")
		GameEvents.enemy_defeated.emit(enemy_id())
		defeated.emit()
		if (marked or blossom.stacks > 0) and is_instance_valid(owner) and owner.has_method(&"spread_blossom"):
			owner.call(&"spread_blossom",combat_center())
	return last_damage


func _body_center_height() -> float:
	if kind == GOLEM:
		return -24.5
	if family and family.slime: return -9.0
	return 0.0 if kind in [LANTERN,BAT] else (-16.0 if kind >= ARCHER else -12.0)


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
	if kind == GOLEM:
		var pose: int = floori(_clock * 3.2) % 2
		if _windup_left > 0.0:
			pose = 2 if smash else 3
		elif _lunge_left > 0.0:
			pose = 4
		elif stun_left > 0.0:
			pose = 5
		_sprite.texture = GolemArt.frame(pose)
		_light.color = Color("#ff3618") if smash else Color("#ffe080")
	elif not family:
		_sprite.texture = Bestiary.frame(kind,_new_pose()) if kind >= ARCHER else Pixel.asset(identifier)
	_deform()
	if family: family.animate()
	_sprite.show_behind_parent = warded() or exposed_left > 0.0
	_sprite.flip_h = facing < 0.0
	_sprite.modulate = Color("#9ceaff") if status.frosted() else (Color("#c5b3e8") if status.oiled() else Color.WHITE)
	_flash_material.set_shader_parameter("hit_flash", clampf(_flash_left * 4.8, 0.0, 0.63))
	_mark_sprite.visible = blossom.stacks > 0
	if _mark_sprite.visible:
		CombatEffect.dress_blossom(_mark_sprite, _blossom_owner)
	_mark_sprite.position = Vector2(-12, _body_center_height() - 19 + 2 * sin(_clock * 5.0))
	_light.energy = 0.65 + 0.10 * sin(_clock * 5.0) + (0.45 if _windup_left > 0.0 else 0.0)
	if kind == GOLEM and _windup_left > 0.0:
		_light.energy += 1.15
	queue_redraw()


func _draw_threat() -> void:
	var center := Vector2(0,_body_center_height())
	if warded():
		var radius: float = (26 if kind == SHIELD else 20) + 1.2*sin(_clock*5)
		Spirit.rim(self,center,radius,27,Color(0.19,1.18,1.97,0.93),_clock,56,true)
		Spirit.rim(self,center,radius+3,30,Color(0.27,0.5,1.4,0.66),-_clock*0.6,42)
		draw_circle(center,radius,Color(0.13,0.56,1.12,0.15))
		for side: int in [-1,1]:
			var orb := Vector2.from_angle(_clock*2.6)*Vector2(radius,27)*side
			Spirit.glint(self,orb+center,Spirit.ICE,2)
		var source: Vector2 = _ward_caster.call(&"combat_center")
		var link: Vector2 = to_local(source)-center
		for i: int in 12:
			var t: float = fposmod(_clock*0.63 + i/12.0,1)
			Spirit.dot(self,center+link*t+Vector2(0,-sin(t*PI)*17),Color(0.31,0.92,1.71,0.75),2,1)
	if exposed_left > 0:
		var p := center+Vector2(11,-13)
		Spirit.rim(self,p,5,6,Spirit.PEACH,_clock,14,true)
		for i: int in 2:
			var y: int = i*4
			draw_line(p+Vector2(-3,y-3),p+Vector2(0,y),Spirit.GOLD)
			draw_line(p+Vector2(3,y-3),p+Vector2(0,y),Spirit.GOLD)
	# M3.5 Status Synergy Visuals: Oil drips, Burning flames, Frost crystals
	if status.oiled():
		for i: int in 4:
			var drip: float = fposmod(_clock * 16.0 + float(i) * 5.3, 18.0)
			var ox: float = -7.0 + float(i) * 5.0
			draw_rect(Rect2(Vector2(ox, center.y - 6.0 + drip).round(), Vector2(2, 3)), Color("#2b184a", 0.92))
			draw_rect(Rect2(Vector2(ox, center.y - 6.0 + drip).round(), Vector2(1, 1)), Color("#8962c9", 0.9))
	if status.burning():
		for i: int in 4:
			var phase: float = _clock * 11.0 + float(i) * 1.7
			var fx: float = -6.0 + float(i) * 4.0 + sin(phase) * 1.5
			var fy: float = center.y - 4.0 - fposmod(phase * 1.8, 12.0)
			draw_rect(Rect2(Vector2(fx, fy).round(), Vector2(2, 3)), Color("#ff5b2b", 0.92))
			draw_rect(Rect2(Vector2(fx, fy - 1.0).round(), Vector2(1, 2)), Color("#ffe06e", 0.95))
	if status.frosted():
		for i: int in 3:
			var a: float = _clock * 2.2 + float(i) * TAU / 3.0
			var ic := center + Vector2(cos(a) * 11.0, sin(a) * 6.0)
			draw_rect(Rect2((ic - Vector2(1, 2)).round(), Vector2(2, 4)), Color("#7beaff", 0.88))
			draw_rect(Rect2((ic - Vector2(2, 1)).round(), Vector2(4, 2)), Color("#d4fbff", 0.95))
	if _windup_left <= 0:
		return
	match kind:
		ARCHER:
			var a := to_local(_bow_tip())
			var ray := to_local(aim)-a
			var end := a+ray.normalized()*maxf(ray.length()+54,112.0)
			var fixed: bool = _windup_left <= C.AIM_LOCK+0.00001
			var pulse: bool = not fixed or floori(_windup_left*44.0)%2 == 0
			var core: Color = Spirit.GOLD if fixed and pulse else Spirit.RED
			draw_line(a,end,Color(1.55,0.01,0.04,0.18),4)
			draw_line(a,end,core,1.0)
			if pulse:
				for i: int in 7:
					var t: float = fposmod(i/7.0+_clock*0.8,1.0)
					var spot := a.lerp(end,t)
					draw_line(spot,spot+ray.normalized()*8.0,Spirit.WHITE if fixed else Color(1.9,0.42,0.41))
			Spirit.rim(self,to_local(aim),7,7,core,_clock*3,28)
			Spirit.glint(self,a,core,4 if fixed else 2)
		BAT:
			for i: int in 8:
				Spirit.dot(self,to_local(aim)*(i+1.0)/8,Spirit.PEACH,2)
		MAGE:
			Spirit.warning(self,to_local(aim),C.MAGE_RADIUS,1.0-_windup_left/C.MAGE_WARNING)


func _deform() -> void:
	var t: float = 1.0 - squash_left/C.SQUASH_TIME
	# A single damped overshoot, pivoted on the feet.
	var spring: float = cos(t*PI*1.5)*(1-t)
	_sprite.scale = Vector2(1-0.16*spring,1+0.18*spring)
	var recoil: float = sin(block_left*137.0)*block_left*21
	_sprite.position.x = roundf(-facing*recoil - facing*spring*1.5)
	_sprite.position.y = roundf(_sprite_height*_sprite.scale.y)


func _new_pose() -> int:
	if stun_left > 0:
		return 4
	if _flash_left > 0.07 or block_left > 0:
		return 5
	if _windup_left > 0:
		return 2
	if _lunge_left > 0:
		return 3
	if kind == BAT:
		return [0,5,1,5][floori(_clock*14.0)%4]
	return floori(_clock*4.6)%2


func _draw() -> void:
	if family:
		family.draw_threat()
		if not is_alive(): return
	_draw_threat()
	var crown: float = -38.0 if kind == GUARD else -16.0
	if family: crown = -40 if family.slime else -48
	if kind >= ARCHER and kind <= MAGE:
		crown = [-45.0,-22.0,-55.0,-57.0][kind-ARCHER]
	if kind == GOLEM:
		crown = -76.0
		draw_rect(Rect2(-27, crown - 6, 54, 8), Color("#120e1b"))
		draw_rect(Rect2(-26, crown - 5, 52 * health / maximum_hp, 3), Color("#ff5c47"))
		draw_rect(Rect2(-26, crown - 1, 52 * poise / MAX_POISE, 2), Color("#ffd675"))
		if elite_affix != &"":
			var af_col: Color = Color("#ff7852") if elite_affix == &"ember_aura" else (Color("#7ceaff") if elite_affix == &"frost_ward" else Color("#ff5c8a"))
			draw_rect(Rect2(-18, crown - 15, 36, 7), Color("#161124e8"))
			draw_rect(Rect2(-18, crown - 15, 36, 7), af_col, false, 1.0)
			draw_rect(Rect2(-15, crown - 13, 30, 3), Color(af_col, 0.72))
		if frost_ward_active:
			Spirit.rim(self, Vector2(0, _body_center_height()), 30.0, 32.0, Color("#7aeaff", 0.85), _clock * 2.0, 32, true)
		if _ember_aura_warn > 0.0:
			var frac: float = 1.0 - _ember_aura_warn / 0.45
			Spirit.warning(self, Vector2(0, -4.0), 56.0, frac)
		if _windup_left > 0.0:
			var tint := Color(1.8,0.13,0.09) if smash else Color(1.5,1.13,0.41)
			var span: float = 70 if smash else 63
			draw_rect(Rect2(-5 if facing > 0 else -span, -3, span + 5, 2), tint)
			for i: int in 7:
				draw_rect(Rect2((9 * i + 6) * facing, -7, 2, 2), tint)
	elif kind != DUMMY and is_alive() and health < maximum_hp:
		var hp_bar := Rect2(-12, crown - 5, 24, 3)
		draw_rect(hp_bar, Color("#220f1e"))
		draw_rect(Rect2(hp_bar.position + Vector2(1, 1), Vector2(ceilf(22 * health / maximum_hp), 1)), Color("#ff7360"))
	if _mark_sprite.visible:
		for i: int in blossom.stacks:
			var theme := CombatEffect.blossom_theme(_blossom_owner)
			draw_rect(Rect2(_mark_sprite.position + Vector2(-4 + i * 3, 6), Vector2(2, 1)), CombatEffect.O.get_outfit(theme).particle_color)
	if kind != DUMMY and is_alive() and _windup_left > 0.0:
		var top: float = crown - 18.0
		var pulse: float = 1.18 + 0.21 * sin(_clock * 30.0)
		var gold := Color(pulse, pulse * 0.78, pulse * 0.35)
		if kind == GOLEM and smash:
			gold = Color(1.8, 0.14, 0.07)
		draw_rect(Rect2(-2, top - 1, 4, 11), Color("#291b27"))
		draw_rect(Rect2(-1, top, 2, 6), gold)
		draw_rect(Rect2(-1, top + 8, 2, 2), gold)
	if is_alive() and stun_left > 0.0:
		for index: int in 3:
			var phase: float = _clock * 8.0 + index * TAU / 3.0
			var point := Vector2(cos(phase) * 9, (crown - 9 if kind != DUMMY else -35.0) + sin(phase) * 2.0)
			draw_rect(Rect2(point.round(), Vector2(2, 2)), Color(1.25, 0.95, 0.45))


func snapshot(foes: Array = []) -> Dictionary:
	var out: Dictionary = {
		"position": [position.x, position.y], "velocity": [velocity.x, velocity.y], "facing": facing,
		"patrol": _home_heading,
		"hp": health, "stun": stun_left, "marks": blossom.stacks, "burn": blossom.time_left,
		"pulse": blossom.until_tick, "poise": poise, "smash": smash, "cooldown": _attack_cooldown,
		"windup": _windup_left, "lunge": _lunge_left, "swung": _has_swung, "turn_delay": _turn_delay,
		"push": _knockback_left, "wall_damage": _wall_base_damage if _wall_ready else 0.0, "clock": _clock,
		"aim": [aim.x,aim.y], "dive_vector": [_dive_vector.x,_dive_vector.y],
		"ward":foes.find(_ward_ally) if is_instance_valid(_ward_ally) else -1,
		"exposed":exposed_left, "trap_left":trap_left, "trail_left":trail_left, "reaper_push":_reaper_push
	}
	if status.oil_left > 0.0 or status.burn_left > 0.0 or status.frost_left > 0.0:
		out["oil"] = status.oil_left
		out["ignite"] = status.burn_left
		out["ignite_tick"] = status.burn_tick
		out["frost"] = status.frost_left
	if kind == GOLEM and elite_affix != &"":
		out["frost_ward"] = frost_ward_active
		out["ember_clock"] = _ember_aura_clock
		out["ember_warn"] = _ember_aura_warn
	if family: family.save_to(out)
	return out


func restore(data: Dictionary, hero: Node2D) -> void:
	position = Vector2(data.position[0], data.position[1])
	velocity = Vector2(data.velocity[0], data.velocity[1])
	facing = float(data.facing)
	_home_heading = float(data.get("patrol",-1.0))
	health = float(data.hp)
	stun_left = float(data.stun)
	blossom.stacks = int(data.marks)
	blossom.time_left = float(data.burn)
	blossom.until_tick = float(data.pulse)
	_blossom_owner = hero
	status = Math.StatusState.new()
	status.oil_left = float(data.get("oil", 0.0))
	status.burn_left = float(data.get("ignite", 0.0))
	status.burn_tick = float(data.get("ignite_tick", 0.0))
	status.frost_left = float(data.get("frost", 0.0))
	_status_owner = hero
	poise = float(data.poise)
	smash = data.smash
	_attack_cooldown = float(data.cooldown)
	_windup_left = float(data.windup)
	_lunge_left = float(data.lunge)
	_has_swung = data.swung
	_turn_delay = float(data.turn_delay)
	_knockback_left = float(data.push)
	_wall_base_damage = float(data.wall_damage)
	_wall_ready = _wall_base_damage > 0.0
	_last_owner = hero
	_clock = float(data.clock)
	if data.has("aim"):
		aim = Vector2(data.aim[0],data.aim[1])
		_dive_vector = Vector2(data.dive_vector[0],data.dive_vector[1])
		_saved_ward = int(data.ward)
		exposed_left = float(data.exposed)
		trap_left = float(data.trap_left)
		trail_left = float(data.trail_left)
		_reaper_push = data.reaper_push
	if data.has("frost_ward"):
		frost_ward_active = bool(data.frost_ward)
	if data.has("ember_clock"):
		_ember_aura_clock = float(data.ember_clock)
	if data.has("ember_warn"):
		_ember_aura_warn = float(data.ember_warn)
	if family: family.restore(data,hero)
	visible = is_alive() or (family and family.ticking())
	collision_layer = Layers.ENEMY if is_alive() else 0
	_update_visuals()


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
