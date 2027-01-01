extends CharacterBody2D

const C := preload("res://src/core/combat_constants.gd")
const Layers := preload("res://src/core/collision_layers.gd")
const Frames := preload("res://src/core/frame_data.gd")
const Math := preload("res://src/core/combat_math.gd")
const Outfits := preload("res://src/core/outfit_catalog.gd")
const State := preload("res://src/core/run_state.gd")
const Weapons := preload("res://src/core/weapon_catalog.gd")
const Pixel := preload("res://src/art/procedural_pixel_factory.gd")
const Accessories = preload("res://src/art/outfit_accessories.gd")
const Enemy := preload("res://src/entities/enemies/training_enemy.gd")
const Ghost := preload("res://src/entities/player/ghost_companion.gd")
const Trail := preload("res://src/entities/player/pixel_trail.gd")
const CombatEffect := preload("res://src/art/combat_effect.gd")
const HitFlash := preload("res://assets/shaders/hit_flash.gdshader")
const Armory := preload("res://src/art/armory_art.gd")
const Tactics := preload("res://src/entities/player/tactics.gd")
const Phase := preload("res://src/entities/player/dash_phase.gd")
const Counter := preload("res://src/entities/player/guard_arts.gd")
const Ranged := preload("res://src/entities/projectiles/ranged_volley.gd")
const FanVolley := preload("res://src/entities/projectiles/fan_volley.gd")
const Relics := preload("res://src/core/relic_catalog.gd")
const Synergy := preload("res://src/core/synergy_catalog.gd")
const GripMotion := preload("res://src/entities/player/climb_motion.gd")
const ClimbChain := preload("res://src/world/climb_chain.gd")
const BreakableFloor := preload("res://src/world/breakable_floor.gd")
const Spirit := preload("res://src/art/spirit_effect.gd")
const Snapshot := preload("res://src/core/combat_snapshot.gd")

signal fire_step(at: Vector2)
signal player_damaged(lost: float, coupon_saved: bool)
signal swing_opened(origin: Vector2, direction: float, reach: float, height: float)

const _COMBO_CHAIN_TIME: float = 0.34
const _DIVE_SPEED: float = 478.0
const _ULT_RADIUS: float = C.ULTIMATE_RADIUS
const _ULT_HALF_ANGLE_COS: float = 0.36
const _MOVEMENT_MASK: int = Layers.WORLD | Layers.ONE_WAY | Layers.ENEMY
const _TIMER_EPSILON: float = 0.00002
const _FOOT_HALF_WIDTH := 7.0
const _VAULT_STEP := 6.0
const _EDGE_GAP := 0.25
const _MAX_LIP := 28.0
const _FRAME_EPSILON: float = 0.001
const _IDLE_SEQUENCE: Array[int] = [0, 0, 1, 2, 2, 4, 4, 1, 5, 0, 0, 0, 1, 2, 3, 3, 4, 2, 1, 0]

var state: State = State.new()
var in_dungeon: bool = false
var tactics: Tactics
var facing: float = 1.0
var spawn_position: Vector2
var _sprite: Sprite2D
var _accessories: Array[Sprite2D] = []
var _weapon_sprites: Array[Sprite2D] = []
var _gear: Array[Sprite2D] = []
var _weapon: Weapons.Weapon = Weapons.get_weapon(Weapons.MAIN_ID)
var _is_dive: bool = false
var _visual_frame: int = 0
var _pal_material: ShaderMaterial
var _raw_material := ShaderMaterial.new()
var _visual_action: StringName
var _visual_since: float = 0.0
var _flare: PointLight2D
var _glint: Sprite2D
var _bow_draw: Ranged.BowDraw
# Ephemeral touch intent, never restored into another session.
var _slip_until := -1
var _ghost: Ghost
var _outfit: Outfits.Outfit
var _spear: Weapons.Weapon = Weapons.get_weapon(Weapons.MAIN_ID)
var magazine := Ranged.Magazine.new()
var _coyote_left: float = 0.0
var _jump_buffer_left: float = 0.0
var _jump_cut_available: bool = false
var _jump_hold_left: float = 0.0
var _jump_origin_y: float = INF
var _lift_left: float = 0.0
var air_jumps_used: int = 0
var _air_jump_used: bool:
	get: return air_jumps_used > 0
	set(used): air_jumps_used = 1 if used else 0
var _aerial_hits: int = 0
var _chill_left := 0.0
var _bump_left: float = 0.0
var _wall_lock_left: float = 0.0
var _drop_left: float = 0.0
var _dash_left: float = 0.0
var _dash_phase_left := 0.0
var _phase := Phase.new()
var _body: CollisionShape2D
var _rebound_left: float = 0.0
var _invulnerable_left: float = 0.0
var _dash_vfx_left: float = 0.0
var _parry_left: float = 0.0
var _armed_guard: StringName = &""
var _hurt_left: float = 0.0
var _cast_left: float = 0.0
var _cast_duration: float = 0.0
var _cast_pose: StringName = &"idle"
var _attack: Frames.Attack
var _attack_frame: float = 0.0
var _attack_stage: int = 0
var _queued_stage: int = 1
var _combo_left: float = 0.0
var _attack_crit: bool = false
var _attack_fx: bool = false
var _dive_travel: bool = false
var _meteor: CombatEffect
var _strike: CombatEffect
var _swing_hits: Dictionary[Enemy, bool] = {}
var _dash_hits: Dictionary[Enemy, bool] = {}
var _clock: float = 0.0
var _wall_sliding: bool = false
var _gliding: bool = false
var _flash_left: float = 0.0
var _flash_color: Color = Color.WHITE
var _chain: ClimbChain = null
var _chain_cooldown: float = 0.0
var _climb_phase := 0.0
var _climb: GripMotion
var _chain_regrab_lock: bool = false
var _down_one_way_hold: float = 0.0
var _chain_from_one_way_grace: float = 0.0
var _step_cd: float = 0.0
var _was_grounded: bool = true


func _ready() -> void:
	add_to_group(&"training_player")
	spawn_position = global_position
	collision_layer = Layers.PLAYER
	collision_mask = _MOVEMENT_MASK
	floor_snap_length = 2.0
	z_index = 5
	var collider := CollisionShape2D.new()
	var body := RectangleShape2D.new()
	body.size = Vector2(_FOOT_HALF_WIDTH * 2.0, 28)
	collider.shape = body
	collider.position.y = -14.0
	_body = collider
	add_child(collider)
	_sprite = Sprite2D.new()
	_outfit = Outfits.get_outfit(state.outfit_id)
	_pal_material = Pixel.palette_material(_outfit.palette)
	_raw_material.shader = HitFlash
	add_child(_sprite)
	_climb = GripMotion.new()
	add_child(_climb)
	_flare = PointLight2D.new()
	_flare.texture = Pixel.light_texture()
	_flare.height = 42.0
	_flare.texture_scale = 0.72
	_flare.color = _outfit.palette[6]
	_flare.energy = 0.70
	add_child(_flare)
	_glint = Sprite2D.new()
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glint.texture = Pixel.light_texture()
	_glint.material = glow
	add_child(_glint)
	_bow_draw = Ranged.BowDraw.new()
	add_child(_bow_draw)
	_ghost = Ghost.new()
	_ghost.bind_player(self)
	add_child(_ghost)
	_ghost.set_colors(_outfit.bow_color, _outfit.afterimage_color, _outfit.accessory_id, _outfit.id)
	tactics = Tactics.new()
	tactics.state = state
	add_child(tactics)
	_weapon = Weapons.get_weapon(state.drawn_weapon())
	if DisplayServer.get_name() != "headless":
		_prepare_combat_art()
	_update_visuals()


func _prepare_combat_art() -> void:
	for enhanced: bool in [false, true]:
		var factor: float = C.SKILL_REACH_MULTIPLIER if enhanced else 1.0
		for i: int in _spear.attacks.size():
			CombatEffect.prepare(Armory.arc_style(_spear,i+1), _spear.attacks[i].reach * factor, enhanced)
		CombatEffect.prepare(&"dive", _spear.aerial.reach * factor, enhanced)
		CombatEffect.prepare(&"meteor", _spear.aerial.reach, enhanced)
	CombatEffect.prepare(&"spirit", _ULT_RADIUS)


func reset_training_state() -> void:
	magazine = Ranged.Magazine.new()
	state.reset()
	global_position = spawn_position
	velocity = Vector2.ZERO
	facing = 1.0
	_coyote_left = 0.0
	_jump_buffer_left = 0.0
	_jump_cut_available = false
	_jump_hold_left = 0.0
	_jump_origin_y = INF
	_lift_left = 0.0
	air_jumps_used = 0
	_aerial_hits = 0
	_bump_left = 0.0
	_wall_lock_left = 0.0
	_drop_left = 0.0
	_dash_left = 0.0
	_dash_phase_left = 0.0
	_rebound_left = 0.0
	_invulnerable_left = 0.0
	_chill_left = 0.0
	_dash_vfx_left = 0.0
	_parry_left = 0.0
	_armed_guard = &""
	_parry_whiff_armed = false
	_hurt_left = 0.0
	_cast_left = 0.0
	_wall_sliding = false
	_gliding = false
	_flash_left = 0.0
	_chain = null
	_chain_cooldown = 0.0
	_climb_phase = 0.0
	_climb.release()
	_chain_regrab_lock = false
	_down_one_way_hold = 0.0
	_chain_from_one_way_grace = 0.0
	_step_cd = 0.0
	_was_grounded = true
	_visual_action = &""
	_dash_hits.clear()
	_clear_attack()
	collision_mask = _MOVEMENT_MASK
	_ghost.reset_follow()
	_update_visuals()


func set_outfit(id: StringName) -> void:
	var next_outfit: Outfits.Outfit = Outfits.get_outfit(id)
	if next_outfit.id == state.outfit_id:
		return
	state.outfit_id = next_outfit.id
	_outfit = next_outfit
	if _pal_material != null:
		Pixel.set_palette(_pal_material, _outfit.palette)
		_ghost.set_colors(_outfit.bow_color, _outfit.afterimage_color, _outfit.accessory_id, _outfit.id)
		_flare.color = _outfit.palette[6]
		Accessories.attach(_sprite, _accessories, Pixel.player_clip(_visual_action), _visual_action, _visual_frame, _outfit.id, _clock, state.skill_active())
	GameEvents.outfit_changed.emit(state.outfit_id)


func set_health_fraction(fraction: float) -> void:
	state.hp = clampf(state.max_hp * fraction, 1.0, state.max_hp)
	state.rally = 0.0
	state.rally_left = 0.0
	_hurt_left = 0.0


func fill_ultimate() -> void:
	state.gain_energy(C.ULTIMATE_ENERGY)


func snap_companion() -> void:
	_ghost.reset_follow()


func combat_center() -> Vector2:
	return global_position + Vector2(0.0, -14.0)


func sprite_top_on_screen() -> float:
	return (_sprite.get_global_transform_with_canvas() * _sprite.get_rect().position).y


func ammunition(slot: int) -> int:
	return magazine.count(state.weapon_slots[slot]) if slot in [0, 1] else 0


func _guard_frame() -> Frames.Attack:
	var id := state.guard_id()
	return Weapons.get_weapon(id if not id.is_empty() else Weapons.OFF_ID).guard


func _owns_guard() -> bool:
	return state.guard_slot() >= 0 and (_armed_guard.is_empty() or _armed_guard == state.guard_id())


func parry_active() -> bool:
	if not _owns_guard(): return false
	var recovery_time: float = float(_guard_frame().recovery) / float(C.PHYSICS_HZ)
	return _parry_left > recovery_time + _TIMER_EPSILON


var _parry_whiff_armed: bool = false


func begin_parry() -> bool:
	if not _guard_available():
		return false
	if _attack != null:
		_clear_attack()
	_cast_left = 0.0
	_armed_guard = state.guard_id()
	_parry_left = _guard_frame().duration()
	_parry_whiff_armed = true
	state.parry_cd = C.PARRY_COOLDOWN * (.90 if state.weapon_mods[state.guard_slot()] == Weapons.SWIFT else 1.0)
	return true


func _main_weapon_slot() -> int:
	return state.active_slot()


func begin_primary_attack(drop_command: bool = false) -> bool:
	return use_weapon(_main_weapon_slot(), drop_command)


func use_weapon(slot: int, drop_command: bool = false) -> bool:
	if slot not in [0, 1] or not _action_available():
		return false
	var id: StringName = state.weapon_slots[slot]
	if id in Weapons.GUARDS:
		return begin_parry()
	if id in Weapons.LAUNCHERS and ammunition(slot) == 0 and (not drop_command or is_on_floor()):
		return false
	_detach_chain(true)
	if _weapon.id != id:
		_queued_stage = 1
	_weapon = Weapons.get_weapon(id)
	state.drawn_slot = slot
	# A successful guard may be cancelled into an immediate riposte.
	_cast_left = 0.0
	# Combo four and the original dive share a numeric stage. Only the
	# special aerial action may suspend gravity or ignore enemy collisions.
	_is_dive = drop_command and not is_on_floor() and _weapon.aerial != null
	if _is_dive:
		_end_lift()
		_attack_stage = Frames.DIVE_STAGE
		_attack = _weapon.aerial
		velocity.y = 12.0
		collision_mask &= ~Layers.ENEMY
	else:
		_attack_stage = _queued_stage
		_attack = _weapon.attacks[_attack_stage - 1]
		# Preserve the short dagger follow-up after the longer dash. Start
		# the commanded slide at its authored speed, still via move_and_slide.
		if id == Weapons.BLADES and _attack_stage == 1 and state.dash_cd > 0.0 and _wall_lock_left <= 0.0:
			velocity.x = facing * _attack.advance
	_attack_frame = 0.0
	_attack_fx = false
	_dive_travel = false
	_swing_hits.clear()
	_attack_crit = state.consume_parry_critical()
	_slip_until = -1
	if (slot==0 and InputRouter.active_device==&"touch" and _weapon.category==Weapons.MELEE
		and _attack_stage==1 and not _is_dive and not _attack_crit):
		_slip_until = Engine.get_physics_frames()+2
	if id == Weapons.MAIN_ID:
		_attack_crit = Math.is_spear_critical(_attack_stage, state.is_low_hp(), _attack_crit)
	SfxSynth.play(&"plum_draw" if id==Weapons.LONGBOW and not _is_dive else _weapon.swing_cue)
	return true


func refresh_equipment(pending_purchase: bool = false) -> void:
	_clear_attack()
	_weapon = Weapons.get_weapon(state.drawn_weapon())
	# Keep the live guard intact until both checkpoint and catalog have committed.
	if pending_purchase:
		return
	if not _owns_guard():
		_armed_guard = &""
		_parry_left = 0.0
		_parry_whiff_armed = false
	if not state.weapon_slots.has(Weapons.OFF_ID):
		_gliding = false
	_update_visuals()


func snapshot(foes: Array[Enemy]) -> Dictionary:
	var record: Dictionary = {
		"stage": _attack_stage, "next": _queued_stage, "cast": String(_cast_pose),
		"opened": _attack_fx and _attack != null, "critical": _attack_crit and _attack != null,
		"cut": _jump_cut_available, "dive": _is_dive, "falling": _dive_travel,
		"parry_whiff": _parry_whiff_armed, "aerial_hits": _aerial_hits, "chill": _chill_left,
		"swings": [], "passes": []
	}
	if magazine.serial > 0:
		record.ammo = magazine.snapshot(foes)
	if _dash_phase_left > 0:
		record.phase = _dash_phase_left
		record.phase_side = _phase.side
	for key: String in Snapshot.TIMERS:
		record[key] = get("_"+key)
	# A tentative checkpoint must already describe the proposed loadout.
	if not _owns_guard():
		record.parry_left = 0.0
		record.parry_whiff = false
	if _ghost._ult_age >= 0.0:
		record.sweep = {"origin": Snapshot.pack(_ghost._ult_origin), "age": _ghost._ult_age,
			"side": _ghost._ult_direction, "feast": _ghost._ult_reach > _ULT_RADIUS}
	for i: int in foes.size():
		if _swing_hits.has(foes[i]):
			record.swings.append(i)
		if _dash_left > 0.0 and _dash_hits.has(foes[i]):
			record.passes.append(i)
	return record


func resume_action(record: Dictionary, foes: Array[Enemy]) -> void:
	# Never replay a cast, pay its cost twice or reopen a consumed hitbox.
	_slip_until = -1
	for key: String in Snapshot.TIMERS:
		set("_"+key,float(record[key]))
	_end_lift()
	magazine.restore(record.get("ammo",{}), foes)
	_phase.start(float(record.get("phase_side", facing)))
	_dash_phase_left = float(record.get("phase", Phase.GRACE if _dash_left > 0.0 else 0.0))
	_aerial_hits = int(record.get("aerial_hits",0))
	_chill_left = float(record.get("chill",0))
	if air_jumps_used > 0:
		_coyote_left = 0.0
	_jump_cut_available = record.cut and air_jumps_used == 0
	_attack_stage = int(record.stage)
	_queued_stage = int(record.next)
	_cast_pose = StringName(record.cast)
	_is_dive = record.dive
	_dive_travel = record.falling
	_attack_fx = record.opened
	_attack_crit = record.critical
	_armed_guard = state.guard_id()
	_parry_whiff_armed = bool(record.get("parry_whiff", false))
	for index: int in record.swings:
		_swing_hits[foes[index]] = true
	for index: int in record.passes:
		_dash_hits[foes[index]] = true
	if _attack_stage > 0:
		_attack = _weapon.aerial if _is_dive else _weapon.attacks[_attack_stage-1]
		if _dive_travel:
			_meteor = CombatEffect.new()
			_meteor.play(self, global_position, &"meteor", facing, _outfit.palette[6], _attack.reach, state.skill_active(), false, _outfit.id)
		elif _attack_fx and not _is_dive and _attack_frame < _attack.startup + _attack.active:
			_emit_attack_fx()
			_strike._age = maxf(0,_attack_frame - _attack.startup) / C.PHYSICS_HZ
	if record.has("sweep"):
		var sweep: Dictionary = record.sweep
		var reach: float = _ULT_RADIUS * (C.FEAST_REACH if sweep.feast else 1.0)
		_ghost.sweep(sweep.side,reach,sweep.age,Snapshot.unpack(sweep.origin))
	elif _cast_pose == &"ult_q" and _cast_left > 0.0:
		_ghost.sweep(facing,_ultimate_reach(),minf(0.31,_cast_duration-_cast_left))
	_tick_timers(0.0)
	_update_visuals()


func _use_slot_input(slot: int, action: StringName, down: bool) -> bool:
	var id := state.weapon_slots[slot]
	if id in Weapons.GUARDS and state.parry_cd > 0.0:
		return false
	var fired := InputRouter.consume(action)
	if id in Weapons.LAUNCHERS and not fired and InputRouter.pressed(action):
		return use_weapon(slot)
	return fired and use_weapon(slot, down)


func begin_dash() -> bool:
	if not _can_dash():
		return false
	_detach_chain(true)
	_clear_attack()
	_cast_left = 0.0
	_end_lift()
	_dash_left = C.DASH_DURATION
	_dash_phase_left = Phase.GRACE
	_phase.start(facing)
	_emit_afterimage()
	_butterfly_at(combat_center() + Vector2(-facing*7, -2), Vector2(-facing*58,-52), .28, true)
	_invulnerable_left = maxf(_invulnerable_left, C.DASH_INVINCIBILITY)
	_dash_vfx_left = 0.0
	_dash_hits.clear()
	state.dash_cd = C.DASH_COOLDOWN
	collision_mask &= ~Layers.ENEMY
	velocity = Vector2(facing * C.DASH_SPEED, 0)
	SfxSynth.play(&"dash")
	return true


func begin_skill() -> bool:
	if not _action_available() or not state.activate_skill():
		return false
	if state.armor_left > 0:
		Spirit.new().play(get_parent(),combat_center(),&"frenzy")
	_begin_cast(&"skill_e", 0.22)
	CombatEffect.new().play(get_parent(), combat_center(), &"skill", facing, _outfit.particle_color, 1.0, true, false, _outfit.id)
	SfxSynth.play(&"skill")
	GameEvents.combat_bubble.emit(global_position + Vector2(0.0, -46.0), "蝶火燎原！")
	_butterfly_at(combat_center(), Vector2(-12, -30), 0.35, true)
	_butterfly_at(combat_center() + Vector2(9, 0), Vector2(40, -21), 0.33, false)
	return true


func begin_ultimate() -> bool:
	if not _action_available() or state.energy < C.ULTIMATE_ENERGY:
		return false
	if state.relics.has(Relics.FEAST):
		_invulnerable_left = maxf(_invulnerable_left,CombatEffect.SWEEP_DURATION)
		Spirit.new().play(get_parent(),combat_center(),&"feast",facing,64)
	_begin_cast(&"ult_q", 0.31)
	_ghost.sweep(facing,_ultimate_reach())
	GameEvents.combat_bubble.emit(global_position + Vector2(0.0, -46.0), "一路走好～")
	var origin: Vector2 = combat_center()
	var pre_hp_fraction: float = state.hp / maxf(state.max_hp, 1.0)
	var lower_hp: bool = state.is_low_hp()
	var damage: float = Math.ultimate_damage(C.ULTIMATE_BASE_DAMAGE, lower_hp) * state.ultimate_scroll_scale()
	var hit_targets: Dictionary[Enemy, bool] = {}
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var target := node as Enemy
		if target == null or not target.is_alive():
			continue
		var offset: Vector2 = target.combat_center() - origin
		if offset.length_squared() > _ultimate_reach() * _ultimate_reach():
			continue
		if offset.length_squared() > 324.0 and offset.normalized().x * facing < _ULT_HALF_ANGLE_COS:
			continue
		var actual: float = target.receive_player_hit(damage, Vector2(facing * 219.0, -85.0), false, self, &"normal",18,&"spell")
		if actual > 0.0:
			hit_targets[target] = true
	var hits: int = hit_targets.size()
	var healed: float = state.activate_ultimate(hits)
	if healed > 0.0:
		GameEvents.damage_number.emit(origin, healed, &"heal")
	if hits > 0:
		HitstopManager.impact(&"ultimate", Vector2(facing, 0.0), origin)
	else:
		GameEvents.shockwave_requested.emit(origin, 0.75)
	SfxSynth.play(&"ultimate")
	GameEvents.ultimate_cast_detail.emit({
		"pre_hp_fraction": pre_hp_fraction,
		"unique_hits": hits,
		"in_dungeon": in_dungeon,
	})
	return true


func apply_chill() -> void:
	_chill_left = 1.4
	GameEvents.combat_bubble.emit(combat_center()-Vector2(0,14),"寒意")


func receive_enemy_attack(amount: float, source: Node2D, from_position: Vector2, parryable: bool = true) -> bool:
	if state.hp <= 0.0 or amount <= 0.0:
		return false
	if parryable and parry_active():
		_resolve_perfect_parry(source, from_position)
		return false
	if _invulnerable_left > 0.0:
		return false
	var blocked := _parry_left > 0.0 and _owns_guard() and state.guard_id() == Weapons.WARDEN
	if blocked:
		amount *= .35
		Spirit.new().play(get_parent(),combat_center()+Vector2(facing*14,-3),&"block",facing)
		GameEvents.combat_bubble.emit(global_position+Vector2(0,-41),"镇狱 · 格挡")
		SfxSynth.play(&"clang")
	var paper: bool = state.paper_ready
	var used: bool = state.coupon_used
	var lost: float = state.receive_damage(amount)
	if lost > 0 or (not used and state.coupon_used):
		_end_lift()
	if paper:
		Spirit.new().play(get_parent(),combat_center(),&"paper")
		SfxSynth.play(&"flutter")
		_invulnerable_left = 0.3
		return false
	if not used and state.coupon_used:
		_parry_whiff_armed = false
		_redeem_coupon()
		player_damaged.emit(lost, true)
		GameEvents.coupon_triggered.emit({"player": self, "in_dungeon": in_dungeon})
		return true
	if lost <= 0.0:
		return false
	_parry_whiff_armed = false
	var direction: float = -1.0 if from_position.x >= global_position.x else 1.0
	if (state.armor_left <= 0.0 and not blocked) or state.hp <= 0.0:
		_detach_chain(true)
		_clear_attack()
		_cast_left = 0.0
		_parry_left = 0.0
		_hurt_left = 0.22
		velocity = Vector2(direction * 118.0, -125.0)
	_invulnerable_left = 0.55
	_flash_left = 0.18
	_flash_color = Color("#fff6e8")
	CombatEffect.new().play(get_parent(), combat_center(), &"hurt", direction, Color("#e34450"))
	_update_visuals()
	GameEvents.damage_number.emit(combat_center(), lost, &"hurt")
	player_damaged.emit(lost, false)
	if state.hp <= 0.0:
		GameEvents.player_defeated.emit()
	HitstopManager.impact(&"light", Vector2(direction, 0), combat_center())
	SfxSynth.play(&"light")
	return true


func spread_blossom(origin: Vector2) -> void:
	if not state.relics.has(Relics.PLAGUE):
		return
	const RADIUS: float = 68.0
	Spirit.new().play(get_parent(),origin,&"plague",1,RADIUS)
	var caught: Array[Enemy] = []
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var enemy := node as Enemy
		if enemy and enemy.get_parent() == get_parent() and enemy.is_alive() and enemy.combat_center().distance_to(origin) <= RADIUS:
			enemy.apply_blossom(self)
			enemy.apply_blossom(self)
			caught.append(enemy)
	for target: Enemy in caught:
		target.receive_player_hit(blossom_damage(13),Vector2.ZERO,false,self,&"blossom",6,&"spell")


func _redeem_coupon() -> void:
	_invulnerable_left = 2.0
	_clear_attack()
	_hurt_left = 0
	velocity = Vector2.ZERO
	GameEvents.combat_bubble.emit(global_position+Vector2(0,-47),"往生堂第二碑半价！")
	GameEvents.shockwave_requested.emit(combat_center(),1.44)
	Spirit.new().play(get_parent(),combat_center(),&"rescue",facing,275)
	SfxSynth.play(&"ultimate")
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var enemy := node as Enemy
		if enemy and enemy.is_alive() and enemy.get_parent() == get_parent():
			var p: Vector2 = enemy.get_global_transform_with_canvas().origin
			if get_viewport_rect().grow(32).has_point(p):
				enemy.knock_away(1.0 if enemy.global_position.x>=global_position.x else -1.0)


func _ultimate_reach() -> float:
	return _ULT_RADIUS * (C.FEAST_REACH if state.relics.has(Relics.FEAST) else 1.0)


func _dive_multiplier() -> float:
	return 2.0 if _is_dive and state.relics.has(Relics.RIFT) else 1.0


func _weapon_impact(enemy: Enemy, base: float, push: Vector2, critical: bool, poise: float, weight: StringName,
		rank: int, affix: StringName, approach: float = 0, weapon_id: StringName = &"", synergies: Array[StringName] = [],
		behind_override: int = -1, allow_wisp: bool = false, element: StringName = &"normal") -> float:
	var active_id: StringName = weapon_id if not weapon_id.is_empty() else _weapon.id
	var behind: bool = (behind_override > 0) if behind_override >= 0 else ((enemy.combat_center().x - combat_center().x) * enemy.facing > 0.0)
	if behind and enemy.kind == Enemy.Dungeon.TORCH_BRUTE:
		critical = true
	var damage: float = state.weapon_hit(
		base, critical, enemy.kind == Enemy.SHIELD, rank, affix, active_id, synergies,
		enemy.status.oiled(), enemy.status.burning(), enemy.blossom.stacks > 0,
		enemy.status.frosted(), enemy.stun_left > 0.0, behind
	)
	var applied: float = enemy.receive_player_hit(damage,push,critical,self,element,poise,weight,affix,approach)
	if applied > 0:
		if state.mark_proc(affix) and enemy.is_alive():
			enemy.apply_blossom(self)
			Spirit.new().play(get_parent(),enemy.combat_center(),&"mark",facing,18)
		_apply_synergy_triggers(enemy, synergies, weight, allow_wisp)
	elif weight == &"light" and enemy.block_left > 0 and approach == 0:
		_rebound_left = 0.12
		velocity.x = -facing * 84
	return applied


func apply_parry_synergies(enemy: Enemy, synergies: Array[StringName]) -> void:
	if is_instance_valid(enemy) and not synergies.is_empty():
		_apply_synergy_triggers(enemy, synergies, &"heavy", true)


func _apply_synergy_triggers(enemy: Enemy, synergies: Array[StringName], weight: StringName, allow_wisp: bool = false) -> void:
	for syn: StringName in synergies:
		match syn:
			Synergy.COAT_OIL:
				if enemy.is_alive():
					enemy.apply_oil(self)
			Synergy.INFLICT_BURN:
				if enemy.is_alive():
					enemy.apply_burn(self)
			Synergy.INFLICT_FROST:
				if enemy.is_alive():
					enemy.apply_frost(self)
			Synergy.SPREAD_WISP:
				if allow_wisp or weight == &"heavy" or weight == &"dive" or not enemy.is_alive():
					tactics.release_synergy_wisp(enemy.combat_center(), facing)


func crimson_scroll_scale() -> float:
	return state.scroll_scale_for(Synergy.CRIMSON)


func gadget_scroll_scale(gadget_id: StringName) -> float:
	return state.gadget_scroll_scale(gadget_id)


func _broken_slabs() -> Array[int]:
	var parent: Node = get_parent()
	if in_dungeon and parent != null and "run" in parent and parent.run != null:
		return parent.run.visit().broken_slabs
	return []


func on_chain() -> bool:
	return is_instance_valid(_chain)


func _detach_chain(lock_regrab: bool = false) -> void:
	if is_instance_valid(_chain):
		_climb.release()
		_chain = null
		_coyote_left = 0.0
		_end_lift()
		_chain_cooldown = 0.20
		_chain_from_one_way_grace = 0.0
		if lock_regrab:
			_chain_regrab_lock = true
		if _drop_left <= 0.0:
			collision_mask |= Layers.ONE_WAY


# Integrate in elapsed time so crossing a boundary within one physics tick
# only accelerates the portion that belongs to wind-up or recovery.
func _advance_frame(delta: float) -> void:
	var step: float = delta*C.PHYSICS_HZ*state.attack_speed()
	if state.weapon_mods[state.active_slot()] != Weapons.SWIFT:
		_attack_frame += step
		return
	var first: float = _attack.startup
	var last: float = first + _attack.active
	var scaled: float = _attack_frame - 0.1*(minf(_attack_frame,first)+maxf(0,_attack_frame-last)) + step
	if scaled < first*0.9:
		_attack_frame = scaled/0.9
	elif scaled < last-first*0.1:
		_attack_frame = scaled + first*0.1
	else:
		_attack_frame = last+(scaled-last+first*0.1)/0.9


func confirm_enemy_defeat(killed_enemy: Node2D = null) -> void:
	var before: float = state.hp
	var pre_hp_fraction: float = before / maxf(state.max_hp, 1.0)
	var lifting: bool = state.curse == 1
	state.on_kill()
	if state.streak in [10,20,C.CHAIN_TARGET]:
		SfxSynth.play(&"streak")
		Spirit.new().play(get_parent(),combat_center(),&"frenzy",facing,43)
	if state.relics.has(Relics.DANCE) and state.skill_active():
		_butterfly_at(combat_center(),Vector2(-facing*63,-46),0.48,true)
	if state.relics.has(Relics.LIFE):
		Spirit.new().play(get_parent(),combat_center(),&"crystal")
	if lifting:
		GameEvents.combat_bubble.emit(global_position, "五魂归去，咒解啦！")
		SfxSynth.play(&"loot")
		GameEvents.curse_lifted.emit({"player": self, "in_dungeon": in_dungeon})
	if state.hp > before:
		GameEvents.damage_number.emit(combat_center(), state.hp - before, &"heal")
	var is_boss_target: bool = killed_enemy != null and killed_enemy.has_method(&"is_boss") and bool(killed_enemy.call(&"is_boss"))
	var is_elite_target: bool = killed_enemy != null and not is_boss_target and ("kind" in killed_enemy) and int(killed_enemy.get("kind")) == Enemy.GOLEM
	GameEvents.enemy_killed_detail.emit({
		"enemy": killed_enemy,
		"pre_hp_fraction": pre_hp_fraction,
		"in_dungeon": in_dungeon,
		"is_elite": is_elite_target,
		"is_boss": is_boss_target,
	})


func blossom_outfit() -> StringName:
	return _outfit.id


func blossom_limit() -> int:
	return state.blossom_limit()


func wall_bonus() -> float:
	if state.relics.has(Relics.IMPACT):
		Spirit.new().play(get_parent(),combat_center(),&"poise")
	return state.wall_bonus()


func credit_rally(amount: float) -> void:
	var recovered: float = state.recover_rally(amount)
	if recovered > 0.0:
		if state.relics.has(Relics.RALLY):
			Spirit.new().play(get_parent(),combat_center(),&"coin")
		GameEvents.damage_number.emit(combat_center(), recovered, &"heal")


func blossom_damage(base: float) -> float:
	return Math.fire_damage(base, state.skill_active(), state.is_low_hp()) * state.scroll_scale_for(Synergy.CRIMSON)


func _physics_process(delta: float) -> void:
	if HitstopManager.frozen():
		return
	_clock += delta
	state.tick(delta)
	magazine.tick(delta)
	_tick_timers(delta)
	var direction: Vector2 = InputRouter.axis()
	if absf(direction.y) < 0.25:
		_chain_regrab_lock = false
	var was_on_floor: bool = is_on_floor()
	var wall_normal: float = _solid_wall_normal()
	if was_on_floor:
		_coyote_left = C.COYOTE_TIME
		air_jumps_used = 0
		_aerial_hits = 0
	if was_on_floor or velocity.y > 0 or is_on_ceiling() or _hurt_left > 0.0 or _dash_left > 0.0 or _is_dive or is_instance_valid(_chain):
		_end_lift()
	if was_on_floor and _on_one_way_platform() and _is_intentional_down(direction) and not is_instance_valid(_chain):
		_down_one_way_hold += delta
	else:
		_down_one_way_hold = 0.0
	if state.hp > 0.0:
		if in_dungeon:
			_sample_tactics(delta)
		_sample_input(direction, was_on_floor, wall_normal)
		_try_grab_chain(direction, was_on_floor)
	var before_move: Vector2 = global_position
	if is_instance_valid(_chain):
		collision_mask &= ~Layers.ONE_WAY
		_tick_chain(direction, delta)
	elif _dash_left > 0.0:
		velocity = Vector2(facing * C.DASH_SPEED * minf(1.0, _dash_left / delta), 0)
	else:
		_apply_control(direction, was_on_floor, wall_normal, delta)
		if state.hp > 0 and _hurt_left <= 0 and _drop_left <= 0 and not _is_dive:
			if velocity.y < 0:
				_clear_ceiling_corner(delta)
			if not was_on_floor and velocity.y > -120.0 and velocity.y < 135.0 and _wall_lock_left <= 0.0:
				_assist_ledge(direction,delta)
	if _climb.vault_left > 0:
		if _hurt_left > 0 or _dash_left > 0 or _attack != null or _lift_left > 0 or is_on_ceiling():
			_climb.vault_left = 0
		else:
			var rise := _climb.vault_step(delta)
			if _climb.vault_lane: velocity.y = rise
	if _dash_left <= 0.0 and _dash_phase_left > 0.0:
		velocity.x = _phase.side * Phase.SLIDE * minf(1.0, _dash_phase_left / delta)
	move_and_slide()
	if is_on_floor():
		air_jumps_used = 0
		_aerial_hits = 0
	if is_on_floor() or is_on_ceiling() or velocity.y > 0:
		_end_lift()
	if is_instance_valid(_chain):
		_climb_phase = _climb.travel(_chain,global_position.y - before_move.y,_climb_phase,delta)
		if (direction.y > 0.05 and is_on_floor()) or (direction.y > 0.25 and global_position.y >= _chain.bottom_y):
			_detach_chain(true)
	_nudge_nearby_chains()
	_tick_footsteps(was_on_floor, delta)
	if _dash_left > 0.0:
		_tick_dash(before_move, delta)
		if _dash_left <= 0.0:
			velocity.x = 0.0
		_finish_phase(0.0)
	elif _dash_phase_left > 0.0:
		_finish_phase(delta)
	if _attack != null:
		_tick_attack(delta)
	_was_grounded = is_on_floor()
	_update_visuals()


func _try_grab_chain(direction: Vector2, grounded: bool) -> void:
	if is_instance_valid(_chain) or _chain_cooldown > 0.0 or _chain_regrab_lock or _drop_left > 0.0 or _dash_left > 0.0 or _hurt_left > 0.0 or _attack != null:
		return
	if direction.y >= -0.45 and not _is_intentional_down(direction):
		return
	if grounded and _is_intentional_down(direction):
		if not _on_one_way_platform():
			return
		# Hold-Down-then-Jump on a one-way ledge drops through rather than grabbing the chain.
		if InputRouter.pressed(&"jump") or _jump_buffer_left > 0.0 or _down_one_way_hold < 0.16:
			return
	var broken: Array[int] = _broken_slabs()
	for node: Node in get_tree().get_nodes_in_group(&"climb_chains"):
		var chain := node as ClimbChain
		if chain != null and chain.get_world_2d() == get_world_2d() and chain.can_grab(global_position, broken):
			_chain = chain
			_climb_phase = 0.0
			_climb.start(state.weapon_slots)
			_chain_from_one_way_grace = 0.25 if (grounded and _is_intentional_down(direction) and _on_one_way_platform()) else 0.0
			collision_mask &= ~Layers.ONE_WAY
			air_jumps_used = 0
			_aerial_hits = 0
			_end_lift()
			_coyote_left = 0.0
			velocity = Vector2.ZERO
			_chain.impulse(facing * 32.0)
			SfxSynth.play(&"chain")
			return


func _tick_chain(direction: Vector2, delta: float) -> void:
	if not is_instance_valid(_chain):
		return
	_coyote_left = 0.0
	velocity.x = clampf((_chain.global_position.x-global_position.x)/delta,-220.0,220.0)
	velocity.y = direction.y * (209.0 if direction.y > .65 else 136.0)
	if direction.y < -0.45 and global_position.y <= _chain.top_y + 12.0:
		var crypt := _chain.requires_slab >= 0
		_detach_chain(true)
		_climb.vault(crypt)
		velocity = Vector2(direction.x * C.MOVE_SPEED * 0.65, -210.0)
		return
	if direction.y > 0.25 and global_position.y >= _chain.bottom_y:
		_detach_chain(true)
		return
	velocity.y = maxf(velocity.y, (_chain.top_y + 8.0 - global_position.y)/delta)


func _nudge_nearby_chains() -> void:
	if is_instance_valid(_chain) or absf(velocity.x) < 40.0:
		return
	var broken: Array[int] = _broken_slabs()
	for node: Node in get_tree().get_nodes_in_group(&"climb_chains"):
		var chain := node as ClimbChain
		if chain != null and chain.get_world_2d() == get_world_2d() and chain.can_grab(global_position, broken):
			chain.impulse(velocity.x * 0.045)


func _tick_footsteps(was_on_floor: bool, delta: float) -> void:
	if not in_dungeon:
		return
	var on_floor_now: bool = is_on_floor()
	var cue: StringName = &"step_wood" if _on_one_way_platform() else &"step_stone"
	if not was_on_floor and on_floor_now and not _is_dive and _hurt_left <= 0.0:
		SfxSynth.play(cue)
		_step_cd = 0.22
	elif on_floor_now and absf(velocity.x) > 55.0 and _dash_left <= 0.0 and _attack == null:
		_step_cd -= delta
		if _step_cd <= 0.0:
			_step_cd = 0.24
			SfxSynth.play(cue)
	else:
		_step_cd = minf(_step_cd, 0.08)


func _tick_timers(delta: float) -> void:
	_bump_left = _down(_bump_left, delta)
	_coyote_left = _down(_coyote_left, delta)
	_jump_buffer_left = _down(_jump_buffer_left, delta)
	_jump_hold_left = _down(_jump_hold_left,delta)
	_wall_lock_left = _down(_wall_lock_left, delta)
	_drop_left = _down(_drop_left, delta)
	_rebound_left = _down(_rebound_left,delta)
	_invulnerable_left = _down(_invulnerable_left, delta)
	_chill_left = _down(_chill_left,delta)
	var had_parry: bool = _parry_left > 0.0
	_parry_left = _down(_parry_left, delta)
	if had_parry and _parry_left <= 0.0 and _parry_whiff_armed:
		_parry_whiff_armed = false
		GameEvents.parry_whiffed.emit({"player": self, "in_dungeon": in_dungeon})
	_hurt_left = _down(_hurt_left, delta)
	_cast_left = _down(_cast_left, delta)
	_combo_left = _down(_combo_left, delta)
	_flash_left = _down(_flash_left, delta)
	_chain_cooldown = _down(_chain_cooldown, delta)
	_chain_from_one_way_grace = _down(_chain_from_one_way_grace, delta)
	if _attack == null and _combo_left <= 0.0:
		_queued_stage = 1
	collision_mask = _MOVEMENT_MASK
	if _drop_left > 0.0 or is_instance_valid(_chain):
		collision_mask &= ~Layers.ONE_WAY
	var dive_before_recovery: bool = (
		_is_dive and _attack != null
		and _attack_frame + _FRAME_EPSILON < float(_attack.startup + _attack.active)
	)
	if _dash_left <= 0.0 and _dash_phase_left > 0.0 and _phase.overlaps(_body).is_empty():
		_dash_phase_left = 0.0
	if _dash_left > 0.0 or _dash_phase_left > 0.0 or dive_before_recovery:
		collision_mask &= ~Layers.ENEMY


func _sample_tactics(delta: float) -> void:
	tactics.step(delta, facing)
	if _hurt_left > 0.0:
		return
	if InputRouter.consume(&"gadget_1"):
		tactics.activate(0, facing)
	if InputRouter.consume(&"gadget_2"):
		tactics.activate(1, facing)
	if InputRouter.consume(&"use_flask"):
		var recovered: float = state.use_flask()
		if recovered > 0.0:
			GameEvents.damage_number.emit(combat_center(), recovered, &"heal")
			SfxSynth.play(&"loot")


static func _is_intentional_down(direction: Vector2) -> bool:
	return direction.y > 0.72 and direction.y > absf(direction.x) * 1.15


func _sample_input(direction: Vector2, grounded: bool, wall_normal: float) -> void:
	var down := _is_intentional_down(direction)
	if InputRouter.consume(&"jump"):
		_jump_buffer_left = C.JUMP_BUFFER
	if _jump_cut_available and _jump_hold_left <= 0 and not InputRouter.pressed(&"jump") and velocity.y < 0.0:
		velocity.y *= C.JUMP_CUT
		_jump_cut_available = false
	if _jump_buffer_left > 0.0 and _dash_left <= 0.0 and _hurt_left <= 0.0 and not _is_dive:
		if not grounded and not is_instance_valid(_chain) and down and _action_available():
			_face_axis(direction.x)
			if use_weapon(_main_weapon_slot(), true):
				_jump_buffer_left = 0.0
				_jump_cut_available = false
				return
		_try_jump(direction, grounded, wall_normal)
	if _can_dash() and InputRouter.consume(&"dash"):
		_face_axis(direction.x)
		begin_dash()
		return
	if _attack != null and _guard_available():
		var guard_slot := state.guard_slot()
		if InputRouter.consume(&"attack" if guard_slot==0 else &"parry"):
			begin_parry()
			return
	if not _action_available():
		return
	_face_axis(direction.x)
	if in_dungeon and InputRouter.consume(&"swap_weapons"):
		state.swap_hands()
		refresh_equipment()
		SfxSynth.play(&"loot")
	if _use_slot_input(1, &"parry", down):
		return
	elif state.energy >= C.ULTIMATE_ENERGY and InputRouter.consume(&"ultimate"):
		begin_ultimate()
	elif state.skill_cd <= 0.0 and not state.skill_active() and InputRouter.consume(&"skill"):
		begin_skill()
	else:
		_use_slot_input(0, &"attack", down)


func _end_lift() -> void:
	_jump_origin_y = INF
	_lift_left = 0.0
	_jump_cut_available = false


func _try_jump(direction: Vector2, grounded: bool, wall_normal: float) -> void:
	if is_instance_valid(_chain):
		if _chain_from_one_way_grace > 0.0 and _is_intentional_down(direction):
			_detach_chain(true)
			_drop_left = C.DROP_TIME
			collision_mask &= ~Layers.ONE_WAY
			_coyote_left = 0.0
			velocity.y = 46.0
			_jump_buffer_left = 0.0
			_jump_cut_available = false
			return
		_detach_chain(true)
		velocity = Vector2(direction.x * C.MOVE_SPEED, C.JUMP_VELOCITY)
		_coyote_left = 0.0
		_jump_buffer_left = 0.0
		_jump_cut_available = true
		_jump_hold_left = C.MIN_JUMP_HOLD
		return
	if grounded and _is_intentional_down(direction) and _on_one_way_platform():
		_drop_left = C.DROP_TIME
		_chain_regrab_lock = true
		collision_mask &= ~Layers.ONE_WAY
		_coyote_left = 0.0
		velocity.y = 46.0
		_jump_buffer_left = 0.0
		_jump_cut_available = false
		return
	var air_jump := false
	var wall_jump := not grounded and wall_normal != 0.0 and _wall_lock_left <= 0.0
	# A sliver smaller than the vault minimum still should not kick us away.
	if wall_jump and direction.x * wall_normal < -0.2 and _ledge_rise(-wall_normal, _MAX_LIP, 0.0) != INF:
		wall_jump = false
	if wall_jump:
		velocity = Vector2(wall_normal * C.WALL_JUMP_X, C.WALL_JUMP_Y)
		facing = wall_normal
		_wall_lock_left = 0.12
		_end_lift()
	elif grounded or _coyote_left > 0.0:
		velocity.y = C.JUMP_VELOCITY
		_jump_origin_y = global_position.y if grounded else INF
	elif air_jumps_used < 2:
		air_jump = true
		air_jumps_used += 1
		var third := air_jumps_used == 2
		var impulse := C.TRIPLE_JUMP_VELOCITY if third else C.DOUBLE_JUMP_VELOCITY
		# Measure from takeoff, never from the previous tap. A new impulse
		# replaces any residual lift. Gravity resumes after the bounded delay.
		_lift_left = 0.0
		if is_finite(_jump_origin_y) and velocity.y <= 0.0:
			var rise := maxf(0.0, _jump_origin_y - global_position.y)
			var target := C.TRIPLE_JUMP_RISE if third else C.QUICK_JUMP_RISE
			_lift_left = clampf((target - rise) / -impulse, 0.0, C.TRIPLE_LIFT_LIMIT)
		else:
			_jump_origin_y = INF
		velocity.y = impulse
		if third:
			_jump_origin_y = INF
			for side: int in [-1,0,1]:
				_butterfly_at(global_position+Vector2(5*side,-1),Vector2(105*side,54-abs(side)*52),0.15,side<0)
		else:
			_butterfly_at(global_position, Vector2(-25 * facing, 14), 0.25, true)
	else:
		return
	_coyote_left = 0.0
	_jump_buffer_left = 0.0
	_jump_cut_available = not air_jump
	_jump_hold_left = 0.0 if air_jump else C.MIN_JUMP_HOLD


# Ray-cast only the leading foot. Verify the entire 14x28 body can travel
# up, across and back down onto that exact surface before assisting a step.
func _ledge_rise(side: float, limit: float, minimum: float = 2.0) -> float:
	var foot := global_position + Vector2(side * (_FOOT_HALF_WIDTH + 4.0),0)
	var query := PhysicsRayQueryParameters2D.create(foot - Vector2(0,limit+0.1),
		foot + Vector2.DOWN, Layers.WORLD | Layers.ONE_WAY, [get_rid()])
	var space := get_world_2d().direct_space_state
	var hit := space.intersect_ray(query)
	if hit.is_empty() or hit.collider is BreakableFloor or hit.normal.y > -0.95:
		return INF
	var rise: float = global_position.y - hit.position.y
	if rise < minimum or rise > limit:
		return INF
	# A one-way surface overhead is only a lip if the rear foot is outside.
	if (hit.collider.collision_layer & Layers.ONE_WAY) != 0:
		query.from = Vector2(global_position.x-side*_FOOT_HALF_WIDTH,hit.position.y-1.0)
		query.to = query.from + Vector2(0,2)
		if not space.intersect_ray(query).is_empty():
			return INF
	var lift := Vector2.UP * (rise + _EDGE_GAP)
	var step := Vector2(side * _VAULT_STEP,0)
	if test_move(global_transform,lift) or test_move(global_transform.translated(lift),step):
		return INF
	var landing := KinematicCollision2D.new()
	if not test_move(global_transform.translated(lift+step), Vector2.DOWN, landing):
		return INF
	if landing.get_collider() != hit.collider or landing.get_normal().y > -0.95:
		return INF
	return rise


func _assist_ledge(direction: Vector2, delta: float) -> void:
	if _is_intentional_down(direction) or _attack != null:
		return
	var side := signf(direction.x) if absf(direction.x) > 0.2 else signf(velocity.x)
	if side == 0 or velocity.x * side < 0:
		return
	var rise := _ledge_rise(side,16.0)
	if rise == INF or (velocity.y < 0 and velocity.y * velocity.y >= 2.0*C.UP_GRAVITY*rise):
		return
	# Lift in small swept steps. The last step lets move_and_slide acquire
	# a genuine floor contact, so dropping, jumping and footsteps still work.
	var step := maxf(4.0, 420.0 * delta)
	if rise > step:
		move_and_collide(Vector2.UP * minf(step,rise * 0.5))
		velocity.y = minf(0.0,velocity.y)
		return
	if move_and_collide(Vector2.UP * (rise + _EDGE_GAP)) != null:
		return
	move_and_collide(Vector2(side * _VAULT_STEP,0))
	velocity.y = 40.0
	if not in_dungeon:
		SfxSynth.play(&"step_wood")


func _clear_ceiling_corner(delta: float) -> void:
	var motion := velocity * delta
	var head := KinematicCollision2D.new()
	if not test_move(global_transform,motion,head) or head.get_normal().y < 0.9:
		return
	var tile := head.get_collider() as CollisionObject2D
	if tile is Enemy and (tile as Enemy).kind in [Enemy.LANTERN,Enemy.BAT]:
		_glance_off_flyer(tile as Enemy,motion)
		return
	if tile == null or tile is BreakableFloor or (tile.collision_layer & Layers.WORLD) == 0:
		return
	var side := -signf(head.get_position().x-global_position.x)
	for pixels: int in range(1,7):
		var slip := Vector2(side*(pixels+0.12),0)
		if test_move(global_transform,slip):
			return
		if not test_move(global_transform.translated(slip),motion):
			move_and_collide(slip)
			return


func _glance_off_flyer(enemy: Enemy, motion: Vector2) -> void:
	# Only a shallow overlap can clear in eight pixels. Test both the
	# sideways sweep and the original ascent with the full combat mask.
	if _bump_left <= 0:
		_bump_left = 0.17
		SfxSynth.play(&"flutter")
		_flash_color = Color("#ffd790")
		_flash_left = 0.065
	var away := signf(global_position.x - enemy.global_position.x)
	if away == 0:
		return
	for distance: int in range(1,9):
		var slip := Vector2(distance*away,0)
		if test_move(global_transform,slip):
			return
		if not test_move(global_transform.translated(slip),motion):
			move_and_collide(slip)
			return


func _apply_control(direction: Vector2, grounded: bool, wall_normal: float, delta: float) -> void:
	_wall_sliding = false
	_gliding = false
	if _dive_travel:
		velocity = Vector2(direction.x * 41.0, _DIVE_SPEED)
		return
	var stick: float = 0.0 if state.hp <= 0.0 else direction.x
	var speed: float = C.SKILL_MOVE_SPEED if state.skill_active() else C.MOVE_SPEED
	if _chill_left > 0.0: speed *= .68
	var target_speed: float = stick * speed
	var acceleration: float = C.GROUND_ACCEL if grounded else C.AIR_ACCEL
	if absf(stick) < 0.025:
		acceleration = C.GROUND_DECEL if grounded else C.AIR_DECEL
	if _attack != null:
		var advance: bool = _attack_frame < float(_attack.startup + _attack.active)
		target_speed = facing * _attack.advance if advance else stick * speed * 0.24
		if _weapon.id == Weapons.FAN:
			target_speed = stick * speed * 0.85
		elif _weapon.id in Weapons.LAUNCHERS and not _is_dive:
			target_speed = stick * speed * (.71 if _weapon.id == Weapons.LONGBOW else 1.0)
		acceleration = 2300.0 if advance else 1600.0
	elif _parry_left > 0.0 or _cast_left > 0.0:
		target_speed *= 0.32
	if _wall_lock_left <= 0.0 and _hurt_left <= 0.0:
		velocity.x = move_toward(velocity.x, target_speed, acceleration * delta)
	var gravity: float = C.UP_GRAVITY if velocity.y < 0.0 else C.DOWN_GRAVITY
	if not grounded or _drop_left > 0.0:
		var lift := minf(_lift_left,delta) if velocity.y < 0.0 else 0.0
		_lift_left = _down(_lift_left,delta)
		velocity.y = minf(velocity.y + gravity * (delta - lift), C.MAX_FALL_SPEED)
	elif velocity.y >= 0.0:
		# Keep the contacted floor collider available for intentional platform drop-through.
		velocity.y = C.DOWN_GRAVITY * delta
	if velocity.y >= 0.0 and not grounded and not _is_dive:
		if wall_normal != 0.0 and stick * wall_normal < -0.25:
			velocity.y = minf(velocity.y, C.WALL_SLIDE_SPEED)
			_wall_sliding = true
		elif InputRouter.pressed(&"jump") and _cast_left <= 0.0 and _hurt_left <= 0.0 and state.weapon_slots.has(Weapons.OFF_ID):
			velocity.y = minf(velocity.y, C.GLIDE_MAX_FALL_SPEED)
			_gliding = true


func _finish_phase(delta: float) -> void:
	var foes := _phase.overlaps(_body)
	if foes.is_empty():
		if _phase.touched and not _phase.flashed:
			_phase.flashed = true
			_emit_afterimage()
			for i: int in [-1, 1]:
				_butterfly_at(combat_center() - Vector2(_phase.side * 10, 0), Vector2(-_phase.side * 52, i * 54), .31, i < 0)
			GameEvents.combat_bubble.emit(global_position + Vector2(0, -41), "蝶舞 · 穿背")
		if _dash_left <= 0.0:
			_dash_phase_left = 0.0
	elif delta > 0.0:
		_dash_phase_left = _down(_dash_phase_left, delta)
		_phase.ease_apart(self, foes, delta, _dash_phase_left)
	if delta > 0.0:
		velocity.x = 0.0


func _tick_dash(start: Vector2, delta: float) -> void:
	_dash_left = _down(_dash_left, delta)
	_dash_vfx_left = _down(_dash_vfx_left, delta)
	if _dash_vfx_left <= 0.0:
		_emit_afterimage()
		if state.relics.has(Relics.TRAIL):
			fire_step.emit(global_position)
		_dash_vfx_left = 0.036
	if not state.skill_active():
		return
	var first: Vector2 = start + Vector2(-facing * 4.0, -15.0)
	var last: Vector2 = global_position + Vector2(facing * 12.0, -15.0)
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var target := node as Enemy
		if target == null or not target.is_alive() or _dash_hits.has(target):
			continue
		var center: Vector2 = target.combat_center()
		if Geometry2D.get_closest_point_to_segment(center, first, last).distance_squared_to(center) > 14.0 * 14.0:
			continue
		_dash_hits[target] = true
		target.apply_blossom(self)
		var damage: float = blossom_damage(C.SKILL_DASH_DAMAGE)
		var dealt: float = target.receive_player_hit(damage, Vector2.ZERO, false, self, &"blossom")
		credit_rally(dealt)
		state.gain_energy(3.0)
		_butterfly_at(center, Vector2(facing * 38.0, -29.0), 0.25, facing < 0.0)
		SfxSynth.play(&"fire")


func _tick_attack(delta: float) -> void:
	if _dive_travel and not is_on_floor():
		if _try_shatter_slab():
			return
		return
	if _dive_travel:
		if _try_shatter_slab():
			return
		_dive_travel = false
		_stop_meteor()
		_attack_frame = float(_attack.startup)
		_open_attack_hitbox()
		return
	_advance_frame(delta)
	var activation_frame: float = float(_attack.startup)
	var recovery_frame: float = activation_frame + float(_attack.active)
	var active: bool = _attack_frame + _FRAME_EPSILON >= activation_frame
	if _is_dive and active and not _attack_fx and not is_on_floor():
		_dive_travel = true
		_attack_frame = activation_frame
		_meteor = CombatEffect.new()
		_meteor.play(self, global_position, &"meteor", facing, _outfit.palette[6], _attack.reach, state.skill_active(), false, _outfit.id)
		return
	if active and (_attack_frame + _FRAME_EPSILON < recovery_frame or (_weapon.id in Weapons.LAUNCHERS and not _attack_fx)):
		_open_attack_hitbox()
	if _attack_frame + _FRAME_EPSILON >= float(_attack.total_frames()):
		_finish_attack()


func _try_shatter_slab() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"breakable_floors"):
		var slab := node as BreakableFloor
		if slab != null and slab.covers_slam(global_position):
			if slab.shatter(self):
				_drop_left = maxf(_drop_left, 0.22)
				collision_mask &= ~Layers.ONE_WAY
				global_position.y += 12.0
				velocity.y = 220.0
				return true
	return false


func _open_attack_hitbox() -> void:
	if _weapon.id in Weapons.LAUNCHERS and not _is_dive:
		if not _attack_fx:
			_attack_fx = true
			Ranged.fire(self, state.active_slot(), _attack_crit)
		return
	if not _attack_fx:
		_emit_attack_fx()
		_attack_fx = true
		var reach: float = _attack.reach * (C.SKILL_REACH_MULTIPLIER if state.skill_active() else 1.0) * _dive_multiplier()
		swing_opened.emit(combat_center(), facing, reach, _attack.height)
		if _weapon.id == Weapons.FAN and not _is_dive:
			FanVolley.new().launch(self, combat_center(), facing, reach, _attack_stage, _attack_crit,
				state.weapon_ranks[state.active_slot()],state.weapon_mods[state.active_slot()])
	elif not _is_dive and is_instance_valid(_strike) and not _strike._anchored:
		_strike.global_position = combat_center() - Vector2(0, 1)
	if _weapon.id != Weapons.FAN or _is_dive:
		_hit_attack_targets()


func _hit_attack_targets() -> void:
	var targets_hit: int = 0
	var dive: bool = _is_dive
	var any_critical: bool = false
	var reach: float = _attack.reach * (C.SKILL_REACH_MULTIPLIER if state.skill_active() else 1.0) * _dive_multiplier()
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var target := node as Enemy
		if target == null or _swing_hits.has(target):
			continue
		if not target.is_alive() and not (target.family and target.family.ticking()):
			continue
		var offset: Vector2 = target.combat_center() - combat_center()
		var forward: float = absf(offset.x) if dive else offset.x * facing
		if forward < -8.0 or forward > reach + 7.0 or absf(offset.y) > _attack.height * 0.5 + 9.0:
			continue
		var push_direction: float = signf(offset.x) if dive and absf(offset.x) > 1.0 else facing
		var push := Vector2(_attack.knockback.x * push_direction, _attack.knockback.y)
		if _weapon.id == Weapons.SCYTHE and _attack_stage == 1:
			# Pull only the distance to the inside of the blade. Do not drag
			# a point-blank victim behind the player before the second stroke.
			push.x = -facing * clampf((forward - 27.0) * 3.9, 0.0, 185.0)
		if not target.is_alive():
			target.family.launch_bomb(push)
			_swing_hits[target] = true
			continue
		var context := Weapons.Contact.new()
		context.forced = _attack_crit
		context.marked = target.blossom.stacks > 0
		context.behind = offset.x * target.facing > 0.0
		context.remaining = target.health / target.maximum_hp
		context.stunned = target.stun_left > 0.0
		var critical: bool = Weapons.is_critical(_weapon.id, _attack_stage, context) or (context.behind and target.kind==Enemy.Dungeon.TORCH_BRUTE)
		var weight: StringName = &"dive" if dive else (&"heavy" if _attack_stage >= _weapon.attack_count else &"light")
		_swing_hits[target] = true
		var slot: int = state.active_slot()
		var actual: float = _weapon_impact(target,_weapon.base_damage*_attack.multiplier,push,critical,
			_attack.poise_damage,weight,state.weapon_ranks[slot],state.weapon_mods[slot],0.0,_weapon.id,state.weapon_synergy_list(slot))
		if actual > 0.0:
			if not dive and not is_on_floor() and _aerial_hits < 2:
				_aerial_hits += 1
				velocity.y = minf(velocity.y,45.0)
			any_critical = any_critical or critical
			credit_rally(actual)
			var charge: float = 12.0 if _attack_stage >= _weapon.attack_count else 7.0
			state.gain_energy(charge * 3.0 / _weapon.attack_count)
			targets_hit += 1
	if targets_hit > 0:
		var heavy: bool = any_critical or _attack_stage >= _weapon.attack_count
		HitstopManager.impact(&"heavy" if heavy else &"light", Vector2(facing, 0), combat_center())
		match _weapon.id:
			Weapons.BANE: SfxSynth.play(&"needle")
			Weapons.BLADES: SfxSynth.play(&"slice")
			Weapons.SCYTHE: SfxSynth.play(&"cleave")
			_:
				if not any_critical:
					SfxSynth.play(&"heavy" if heavy else &"light")
		if any_critical:
			SfxSynth.play(&"critical")
			_flash_color = Color("#ffa437")
			_flash_left = 0.085


func fan_contact(enemy: Enemy, stage: int, forced: bool, returning: bool, close: bool, heading: float,
		rank: int = 0, affix: StringName = &"") -> void:
	# The cast can outlive its recovery and a weapon swap.
	var fan := Weapons.get_weapon(Weapons.FAN)
	var strike: Frames.Attack = fan.attacks[stage - 1]
	var context := Weapons.Contact.new()
	context.forced = forced
	context.point_blank = close
	context.returning = returning
	var critical: bool = Weapons.is_critical(Weapons.FAN, stage, context)
	var push := strike.knockback * Vector2(heading * (-1.0 if returning else 1.0), 1.0)
	var fan_slot: int = state.weapon_slots.find(Weapons.FAN)
	var fan_syns: Array[StringName] = state.weapon_synergy_list(fan_slot) if fan_slot >= 0 else ([] as Array[StringName])
	var travel_dir: float = -heading if returning else heading
	var behind_flag: int = 1 if travel_dir * enemy.facing > 0.0 else 0
	critical = critical or (enemy.kind==Enemy.Dungeon.TORCH_BRUTE and behind_flag==1)
	var dealt: float = _weapon_impact(enemy,fan.base_damage*strike.multiplier,push,critical,
		strike.poise_damage,&"light",rank,affix,heading if returning else -heading,Weapons.FAN,fan_syns,behind_flag,stage >= fan.attack_count)
	if dealt > 0.0:
		state.gain_energy(3.0)
		credit_rally(dealt)
		SfxSynth.play(&"petal_hit")
		if critical:
			HitstopManager.impact(&"light", Vector2(heading, 0), enemy.combat_center())


func _finish_attack() -> void:
	var next: int = _attack_stage + 1 if _attack_stage < _weapon.attack_count and not _is_dive else 1
	_clear_attack()
	_queued_stage = next
	_combo_left = _COMBO_CHAIN_TIME


func _stop_meteor() -> void:
	if is_instance_valid(_meteor):
		_meteor.queue_free()
	_meteor = null


func _clear_attack() -> void:
	_slip_until = -1
	_stop_meteor()
	_strike = null
	_attack = null
	_is_dive = false
	_attack_stage = 0
	_attack_frame = 0.0
	_dive_travel = false
	_queued_stage = 1
	_combo_left = 0.0
	_swing_hits.clear()


func _resolve_perfect_parry(source: Node2D, from_position: Vector2) -> void:
	_parry_left = 0.0
	_parry_whiff_armed = false
	var before: float = state.hp
	state.perfect_parry()
	if state.relics.has(Relics.TRINITY):
		tactics.release_wisps(facing)
	if state.relics.has(Relics.MIRROR):
		Spirit.new().play(get_parent(),combat_center(),&"mirror",facing,54)
	if state.relics.has(Relics.GUARD):
		Spirit.new().play(get_parent(),combat_center(),&"crystal")
	if state.hp > before:
		GameEvents.damage_number.emit(combat_center(), state.hp - before, &"heal")
	var is_proj: bool = is_instance_valid(source) and source.has_method(&"parry_reflect")
	# Emit parry events BEFORE reflect/synergy triggers so a parry-ignite killing blow
	# on an oiled Boss still credits run.parries, FIRST_PARRY, and GOLDEN_SHIELD_5 before terminal freeze.
	GameEvents.perfect_parry.emit()
	GameEvents.parry_resolved.emit({
		"source": source,
		"source_id": source.get_instance_id() if is_instance_valid(source) else 0,
		"is_projectile": is_proj,
		"in_dungeon": in_dungeon,
	})
	if is_instance_valid(source):
		if is_proj:
			source.call(&"parry_reflect", self, 3.0 if state.guard_id() == Weapons.MIRROR else C.PARRY_REFLECT_MULTIPLIER)
		elif source.has_method(&"on_parried_melee"):
			source.call(&"on_parried_melee", self)
			var off_slot_b: int = state.guard_slot()
			if off_slot_b >= 0 and source is Enemy:
				_apply_synergy_triggers(source as Enemy, state.weapon_synergy_list(off_slot_b), &"heavy")
		elif source.has_method(&"parry_stun"):
			source.call(&"parry_stun", C.PARRY_STUN)
			var off_slot: int = state.guard_slot()
			if off_slot >= 0 and source is Enemy:
				_apply_synergy_triggers(source as Enemy, state.weapon_synergy_list(off_slot), &"heavy")
	Counter.release(self, source)
	var direction: Vector2 = combat_center().direction_to(from_position)
	if direction.is_zero_approx():
		direction = Vector2(facing, 0)
	_flash_color = Color("#ffc157")
	_flash_left = 0.18
	_ghost.show_parry()
	_begin_cast(&"parry", 0.12)
	_update_visuals()
	var point := combat_center() + direction * 15.0
	var guard := Pixel.player_clip(&"parry")
	if guard != null and not guard.parasol_anchors.is_empty():
		point = global_position + guard.offset_at(guard.parasol_anchors, _visual_frame, facing)
	CombatEffect.new().play(get_parent(), point, &"parry", direction.x, Color("#97ffed"))
	var prompt: String = {Weapons.WARDEN:"镇狱 · 震退",Weapons.MIRROR:"梅心 · 追火"}.get(state.guard_id(),"还给你啦！")
	GameEvents.combat_bubble.emit(global_position + Vector2(0, -46), prompt)
	GameEvents.damage_number.emit(combat_center(), 0.0, &"parry")
	HitstopManager.impact(&"parry", direction, point if guard != null and not guard.parasol_anchors.is_empty() else combat_center() + direction * 18.0)
	SfxSynth.play(&"parry")


func _begin_cast(pose: StringName, duration: float) -> void:
	_visual_action = &""
	_cast_left = duration
	_cast_duration = duration
	_cast_pose = pose


func _can_dash() -> bool:
	if state.hp <= 0.0 or state.dash_cd > 0.0 or _dash_left > 0.0 or _parry_left > 0.0 or _hurt_left > 0.0:
		return false
	if _cast_left > 0.0 and _cast_pose != &"parry":
		return false
	if (Engine.get_physics_frames()<=_slip_until and InputRouter.active_device==&"touch"
		and _attack!=null and not _attack_fx and _attack_frame+_FRAME_EPSILON<_attack.startup):
		return true
	return _attack == null or (
		not _dive_travel and _attack_frame + _FRAME_EPSILON >= float(_attack.startup + _attack.active)
	)


func _guard_available() -> bool:
	if state.parry_cd > 0.0 or state.guard_slot() < 0:
		return false
	if _attack == null:
		return _action_available()
	return (state.hp > 0 and not _is_dive and _hurt_left<=0 and _dash_left<=0 and _parry_left<=0
		and _attack_frame+_FRAME_EPSILON >= float(_attack.startup+_attack.active))


func _action_available() -> bool:
	return (
		state.hp > 0.0 and _dash_left <= 0.0 and _parry_left <= 0.0 and _hurt_left <= 0.0
		and (_cast_left <= 0.0 or _cast_pose == &"parry") and _attack == null
	)


func _face_axis(horizontal: float) -> void:
	if absf(horizontal) > 0.17 and _wall_lock_left <= 0.0:
		facing = signf(horizontal)


func _on_one_way_platform() -> bool:
	for index: int in get_slide_collision_count():
		var slide := get_slide_collision(index)
		var collider := slide.get_collider() as CollisionObject2D
		if collider != null and slide.get_normal().y < -0.6 and (collider.collision_layer & Layers.ONE_WAY) != 0:
			return true
	return false


func _solid_wall_normal() -> float:
	for index: int in get_slide_collision_count():
		var slide := get_slide_collision(index)
		var collider := slide.get_collider() as CollisionObject2D
		if collider != null and (collider.collision_layer & Layers.WORLD) != 0 and absf(slide.get_normal().x) > 0.7:
			return signf(slide.get_normal().x)
	return 0.0


func _update_visuals() -> void:
	var pose: StringName = &"idle"
	var frame: int = _IDLE_SEQUENCE[floori(_clock * 6.0) % _IDLE_SEQUENCE.size()]
	if state.hp <= 0.0 or _hurt_left > 0.0:
		pose = &"hurt"
		frame = 1 if state.hp <= 0.0 else floori((0.22 - _hurt_left) * 15.0)
	elif _dash_left > 0.0:
		pose = &"dash"
		frame = floori((C.DASH_DURATION - _dash_left) * 26.0)
	elif is_instance_valid(_chain):
		pose = &"wall_slide"
		frame = floori(_climb_phase * 2.0 / PI)
	elif _cast_left > 0.0:
		pose = _cast_pose
		frame = _progress_frame(pose, 1.0 - _cast_left / _cast_duration)
		if pose == &"parry":
			frame = maxi(2, frame)
	elif _parry_left > 0.0:
		pose = &"parry"
		frame = _progress_frame(pose, 1.0 - _parry_left / _guard_frame().duration())
	elif _attack != null:
		pose = &"dive_slam" if _is_dive else _weapon.pose(_attack_stage)
		frame = _attack_pose_frame(pose)

	elif not is_on_floor():
		frame = floori(_clock * 8.0)
		if _wall_sliding:
			pose = &"wall_slide"
		elif _gliding:
			pose = &"glide"
		else:
			pose = &"jump" if velocity.y < 0.0 else &"fall"
			frame = _progress_frame(pose, 1.0 - velocity.y / C.JUMP_VELOCITY if velocity.y < 0 else velocity.y / C.MAX_FALL_SPEED)
	elif absf(velocity.x) > 16.0:
		pose = &"run"
		frame = floori(_clock * (16.0 if state.skill_active() else 13.0))
	# Free-running clips keep their own FPS. Authored attack keys can instead
	# follow the existing hit window including hitstop, low HP and dive travel.
	if pose != _visual_action:
		_visual_action = pose
		_visual_since = _clock
	var clip := Pixel.player_clip(pose)
	if is_instance_valid(_chain) and clip != null:
		frame = clip.index_for(frame)
	elif clip != null and (not clip.sync_to_pose or clip.textures.size() != Pixel.FRAME_COUNTS[pose]):
		frame = clip.index_at(_clock - _visual_since)
	elif clip != null and pose == &"dash":
		frame = _progress_frame(pose, (C.DASH_DURATION - _dash_left) / C.DASH_DURATION)
	elif clip != null:
		frame = clip.index_for(frame)
	_visual_frame = frame
	var encoded: bool = Pixel.apply_player_frame(_sprite, pose, frame, facing)
	var held := state.drawn_weapon()
	if pose == &"parry" and state.guard_id() in [Weapons.WARDEN, Weapons.MIRROR]:
		held = state.guard_id()
	var tip := Vector2.ZERO
	_sprite.rotation = 0.0
	if is_instance_valid(_chain):
		for piece: Sprite2D in _weapon_sprites + _gear: piece.hide()
		_climb.pose(_sprite,_chain,_climb_phase,frame,facing,_outfit.palette)
	else:
		if _climb.visible: _climb.release()
		if _climb.vault_left>0:
			_sprite.rotation = facing*.23*sin(PI*_climb.vault_left/GripMotion.VAULT)
		tip = Armory.attach(_sprite, pose, frame, _weapon_sprites, _gear, held)
	if _rebound_left > 0:
		var recoil := Vector2(-facing*roundf(5*sin(_rebound_left/0.12*PI)),0)
		for part: Sprite2D in _weapon_sprites + _gear:
			if part.visible:
				part.global_position += recoil
		tip += recoil
	if (held==Weapons.LONGBOW and _attack!=null and not _attack_fx and not _is_dive
		and String(pose).begins_with("attack_") and not _gear.is_empty()):
		_bow_draw.follow(_gear[0],_attack_frame/_attack.startup)
	else:
		_bow_draw.hide()
	var active_material: ShaderMaterial = _pal_material if encoded else _raw_material
	_sprite.material = active_material
	Accessories.attach(_sprite, _accessories, clip, pose, frame, _outfit.id, _clock, state.skill_active())
	# Preserve facial features during the long parry freeze. Only taking damage
	# uses a full white flash, with gold rim light for a successful counter.
	var flash: float = minf(_flash_left * 4.4, 0.68) if _hurt_left > 0.0 else minf(_flash_left * 1.35, 0.21)
	active_material.set_shader_parameter("hit_flash", flash)
	active_material.set_shader_parameter("flash_color", _flash_color)
	_glint.visible = not on_chain() and (pose not in [&"glide", &"parry"] or (clip != null and not clip.weapon_anchors.is_empty()))
	if _glint.visible:
		_glint.position = tip
		if _attack != null and clip != null and not clip.weapon_anchors.is_empty():
			if _dive_travel and is_instance_valid(_meteor):
				_meteor.bind_tip(_glint.global_position, global_position)
			elif is_instance_valid(_strike) and _attack_frame < _attack.startup + _attack.active:
				_strike.bind_tip(_glint.global_position, global_position)
		_glint.scale = Vector2.ONE * ((0.31 if state.skill_active() else 0.15) + 0.02 * sin(_clock * 8.0))
		var hue: Color = _outfit.palette[6] if state.drawn_weapon() == Weapons.MAIN_ID else Armory.COLORS[state.drawn_weapon()]
		_glint.self_modulate = Color(hue, 0.63 if state.skill_active() else 0.35)
	_flare.position = _glint.position if _glint.visible else Vector2(10.0 * facing, -21.0)
	_flare.energy = (1.82 + 0.24 * sin(_clock * 22.0)) if state.skill_active() else 0.68
	_flare.texture_scale = 1.35 if state.skill_active() else 0.73
	_ghost.set_pose(facing, _dash_left > 0.0, clip != null and not clip.weapon_layers.is_empty())
	if state.hp <= 0.0:
		_sprite.modulate = Color(0.85, 0.70, 0.73)
	else:
		_sprite.modulate = Color.WHITE


func _attack_pose_frame(action: StringName) -> int:
	# Frame three is the fully extended spear. Match it to the first active
	# physics tick so a short hitstop never freezes a wind-up or a retraction.
	if _dive_travel:
		return 2
	if _attack_frame + _FRAME_EPSILON < _attack.startup:
		return floori(3.0 * _attack_frame / _attack.startup)
	var elapsed: float = _attack_frame - _attack.startup
	if elapsed + _FRAME_EPSILON < _attack.active:
		return 3 + int(elapsed >= _attack.active * 0.5)
	var recovery: float = clampf((elapsed - _attack.active) / _attack.recovery, 0.0, 0.999)
	return 5 + floori((Pixel.FRAME_COUNTS[action] - 5) * recovery)


func _progress_frame(action: StringName, progress: float) -> int:
	var count: int = Pixel.FRAME_COUNTS[action]
	return clampi(floori(progress * float(count)), 0, maxi(0, count - 1))


func _emit_afterimage() -> void:
	var effect := Trail.new()
	var progress: float = (C.DASH_DURATION - _dash_left) / C.DASH_DURATION
	var clip := Pixel.player_clip(&"dash")
	var frame: int = _progress_frame(&"dash", progress)
	if clip != null and (not clip.sync_to_pose or clip.textures.size() != Pixel.FRAME_COUNTS[&"dash"]):
		frame = clip.index_at(_clock - _visual_since if _visual_action == &"dash" else 0.0)
	Pixel.apply_player_frame(effect, &"dash", frame, facing)
	var layers: Array[Sprite2D] = []
	var gear: Array[Sprite2D] = []
	Armory.attach(effect, &"dash", frame, layers, gear, state.drawn_weapon())
	var accents: Array[Sprite2D] = []
	Accessories.attach(effect, accents, clip, &"dash", frame, _outfit.id, _clock, state.skill_active())
	effect.position += global_position
	effect.end_scale = effect.scale
	effect.drift = Vector2(-25.0 * facing, 0)
	effect.tint = Color(_outfit.afterimage_color, 0.72)
	effect.fades_as_silhouette = true
	effect.lifetime = 0.21
	_add_effect(effect, 4)
	var flip: bool = floori(_clock * 33.0) % 2 == 0
	var rise: float = -31.0 if flip else 12.0
	_butterfly_at(combat_center(), Vector2(-65 * facing, rise), 0.25, flip)


func _emit_attack_fx() -> void:
	var reach: float = Armory.arc_reach(_weapon,_attack.reach,state.skill_active()) * _dive_multiplier()
	var origin: Vector2 = combat_center() - Vector2(0, 1)
	var style: StringName = &"dive" if _is_dive else Armory.arc_style(_weapon,_attack_stage)
	if _is_dive:
		origin = global_position
		var dive := Pixel.player_clip(&"dive_slam")
		if dive != null and not dive.weapon_anchors.is_empty() and dive.sync_to_pose:
			origin += dive.offset_at(dive.weapon_anchors, _attack_pose_frame(&"dive_slam"), facing)
		GameEvents.shockwave_requested.emit(origin, 0.74 * _dive_multiplier())
	var tint: Color = _outfit.palette[6] * (1.30 if state.skill_active() else 1.0)
	if _weapon.id != Weapons.MAIN_ID:
		tint = Armory.COLORS[_weapon.id] * (1.3 if state.skill_active() else 1.0)
	_strike = CombatEffect.new()
	_strike.play(get_parent(), origin, style, facing, tint, reach, state.skill_active(), state.is_low_hp(), _outfit.id)
	if state.skill_active():
		for i: int in 3:
			var at := origin + Vector2(facing * reach * (0.32 + i * 0.26), -3.0 * i)
			_butterfly_at(at, Vector2(facing * (27.0 + i * 7.0), -30.0 - i * 15.0), 0.35, i == 0)


func _butterfly_at(origin: Vector2, drift: Vector2, lifetime: float, flip: bool) -> void:
	var effect := Trail.new()
	var classic: bool = _outfit.id == Outfits.DEFAULT_ID
	effect.texture = Pixel.asset(&"fx_butterfly") if classic else Accessories.mote(_outfit.id)
	effect.position = origin
	effect.scale = Vector2(0.8, 0.8)
	effect.end_scale = Vector2(0.38, 0.38)
	effect.drift = drift
	effect.tint = Color(_outfit.particle_color * 1.32, 0.85) if classic else Color(1.22, 1.22, 1.22, 0.94)
	effect.flip_h = flip
	effect.turn = -1.1 if flip else 1.1
	effect.lifetime = lifetime
	_add_effect(effect, 7)


func _add_effect(effect: Trail, depth: int) -> void:
	var world_position: Vector2 = effect.position
	effect.z_index = depth
	effect.add_to_group(&"training_transients")
	get_parent().add_child(effect)
	effect.global_position = world_position


func _down(value: float, delta: float) -> float:
	return 0.0 if value <= delta + _TIMER_EPSILON else value - delta
