extends "res://src/entities/enemies/training_enemy.gd"
## Two-phase Boss "Wuwang Shadow" (无妄煞影).
## Inherits training_enemy.gd so every player weapon, tactic, projectile,
## synergy, DoT, and reflection interacts through the real combat interface.

signal phase2_started
signal poise_broken
signal boss_killed

const Patterns = preload("res://src/core/boss_patterns.gd")
const BossArt = preload("res://src/art/boss_art.gd")
const WispShot = preload("res://src/entities/projectiles/wisp_projectile.gd")

const BOSS_KIND: int = 100 # Boss kills count towards the total, outside the common roster.

var phase: int = 1
var phase2_triggered: bool = false
var move: StringName = &"idle"
var move_stage: int = 0
var move_timer: float = 0.0
var combo_parries: int = 0
var kneel_left: float = 0.0
var invuln_left: float = 0.0
var rng_state: int = 77261
var pillars: Array[Dictionary] = []

var _poise_idle_timer: float = 0.0
var _slash_hit_done: bool = false
var _last_move: StringName = &""
var _teleport_target_x: float = 440.0
var _dissolve_left: float = 0.0
var _parry_break_count: int = 0
var _wall_hit_done: bool = false
var _glint: Node2D
var _arena_ref: Node = null


func is_boss() -> bool:
	return true


func enemy_id() -> StringName:
	return &"wuwang_shadow"


func _ready() -> void:
	kind = BOSS_KIND
	in_dungeon = true
	spawn_position = global_position
	maximum_hp = roundf(Patterns.BASE_HP * hp_scale)
	add_to_group(&"training_enemies")
	collision_layer = Layers.ENEMY
	collision_mask = Layers.WORLD
	floor_snap_length = 2.0
	_build_body()
	_reset_boss_state()


func _build_body() -> void:
	var collider := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(30, 56)
	collider.shape = rect
	collider.position.y = _body_center_height()
	add_child(collider)

	_sprite = Sprite2D.new()
	_sprite.position.y = -38.0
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
	_glint = Node2D.new()
	_glint.z_index = 3
	var ink := CanvasItemMaterial.new()
	ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glint.material = ink
	_glint.draw.connect(_draw_glint)
	add_child(_glint)

	_light = PointLight2D.new()
	_light.position.y = _body_center_height()
	_light.texture = Pixel.light_texture()
	_light.height = 48.0
	_light.texture_scale = 1.35
	_light.color = Color("#74dcff")
	_light.energy = 0.95
	add_child(_light)
	z_index = 3


func _reset_boss_state() -> void:
	health = maximum_hp
	poise = Patterns.MAX_POISE
	phase = 1
	phase2_triggered = false
	move = &"idle"
	move_stage = 0
	move_timer = 0.0
	combo_parries = 0
	kneel_left = 0.0
	invuln_left = 0.0
	_attack_cooldown = 0.85
	_poise_idle_timer = 0.0
	_slash_hit_done = false
	_wall_hit_done = false
	_dissolve_left = 0.0
	_parry_break_count = 0
	pillars.clear()
	blossom = Math.Blossom.new()
	status = Math.StatusState.new()
	facing = -1.0
	velocity = Vector2.ZERO
	visible = true
	collision_layer = Layers.ENEMY
	_update_visuals()


func _body_center_height() -> float:
	return -28.0


func is_kneeling() -> bool:
	return kneel_left > 0.0


func is_parryable_strike() -> bool:
	return (move == &"iai_triple" and _lunge_left > 0.0) or (move == &"teleport_backstab" and move_stage == 2)


func receive_player_hit(
	amount: float, knockback: Vector2, critical: bool, owner: Node2D, damage_kind: StringName = &"normal",
	poise_damage: float = 18.0, weight: StringName = &"light", affix: StringName = &"", _side: float = 0.0
) -> float:
	if amount <= 0.0 or not is_alive() or invuln_left > 0.0:
		return 0.0
	# Every valid attack while Boss is kneeling (2.2s stagger) is guaranteed critical!
	var forced_crit: bool = critical
	var final_amount: float = amount
	if kneel_left > 0.0 and not critical:
		forced_crit = true
		final_amount *= C.CRIT_MULTIPLIER
	if status.frosted() and (weight == &"heavy" or weight == &"dive" or damage_kind == &"wall"):
		final_amount *= status.consume_shatter()
		Spirit.new().play(get_parent(), combat_center(), &"shatter", facing, 46.0)
		SfxSynth.play(&"frost_shatter")
	_last_owner = owner
	combo_hits += 1
	_combo_left = _COMBO_WINDOW
	# Boss has knockback/stagger resistance during hyper-armored moves, but takes real poise damage!
	if kneel_left <= 0.0 and move != &"phase2_shift":
		_poise_idle_timer = 0.0
		var poise_floor: float = 1.0 if (move == &"iai_triple" and combo_parries > 0) else 0.0
		poise = maxf(poise_floor, poise - poise_damage * 0.55)
		if poise <= 0.0:
			_enter_kneel(false)
	elif not knockback.is_zero_approx():
		velocity.x = clampf(knockback.x * 0.18, -50.0, 50.0)
	return _record_damage(final_amount, owner, damage_kind, forced_crit, affix == Weapons.REAPER, blossom.stacks > 0)


func parry_stun(_duration: float) -> void:
	# Generic 1.4s stun NEVER interrupts Boss's 3-hit combo!
	# Only explicit poise break or 3-hit combo parry kneels the Boss.
	pass


func knock_away(_direction: float) -> void:
	# Boss resists full knock-away from Coupon / heavy push, takes slight poise chip only.
	if is_alive() and invuln_left <= 0.0 and kneel_left <= 0.0:
		poise = maxf(0.0, poise - 15.0)


func on_parried_melee(_player: Node2D) -> void:
	if not is_alive() or invuln_left > 0.0:
		return
	_poise_idle_timer = 0.0
	_flash_left = 0.12
	_flash_material.set_shader_parameter("flash_color", Color("#ffd86c"))
	if move == &"iai_triple":
		combo_parries += 1
		poise = maxf(1.0, poise - Patterns.IAI_PARRY_POISE)
		_slash_hit_done = true
		velocity.x = -facing * 32.0
		if combo_parries >= 3:
			# Parrying all 3 strikes in ONE combo instantly clears poise -> 2.2s kneel!
			poise = 0.0
			_enter_kneel(true)
			return
		# Advance cleanly to next strike's brief recovery so player can chain parries!
		if move_stage < 2:
			move_stage += 1
			move_timer = Patterns.IAI_BETWEEN
			_windup_left = 0.0
			_lunge_left = 0.0
		else:
			_finish_move(Patterns.IAI_RECOVERY)
		return
	if move == &"teleport_backstab":
		poise = maxf(0.0, poise - 45.0)
		_slash_hit_done = true
		if poise <= 0.0:
			# Single teleport parry draining poise is a standard poise break, NOT a 3-hit Iai combo break!
			_enter_kneel(false)
		else:
			_finish_move(Patterns.TELEPORT_RECOVERY + 0.25)
		return
	poise = maxf(0.0, poise - 25.0)
	if poise <= 0.0:
		_enter_kneel(false)


func _enter_kneel(from_triple_parry: bool) -> void:
	poise = 0.0
	kneel_left = Patterns.KNEEL_DURATION
	move = &"kneel"
	move_stage = 0
	move_timer = Patterns.KNEEL_DURATION
	combo_parries = 0
	_windup_left = 0.0
	_lunge_left = 0.0
	velocity.x = 0.0
	_flash_left = 0.20
	_flash_material.set_shader_parameter("flash_color", Color("#ffe072"))
	if from_triple_parry:
		_parry_break_count += 1
	HitstopManager.impact(&"boss_break", Vector2(facing, 0.0), combat_center())
	SfxSynth.play(&"boss_break")
	GameEvents.combat_bubble.emit(combat_center() + Vector2(0, -32), "架势崩解！" if from_triple_parry else "破韧！")
	poise_broken.emit()
	_update_visuals()


func _record_damage(amount: float, owner: Node2D, damage_kind: StringName, critical: bool, _reaper: bool = false, marked: bool = false) -> float:
	if amount <= 0.0 or not is_alive() or invuln_left > 0.0:
		return 0.0
	if exposed_left > 0.0:
		amount *= C.EROSION_POWER
	squash_left = C.SQUASH_TIME
	last_damage = minf(health, amount)
	health = maxf(0.0, health - amount)
	_recent_damage.append(Vector2(_clock, last_damage))
	_flash_left = 0.11
	_flash_material.set_shader_parameter("flash_color", Color("#ffc65d") if critical else Color("#fff1d7"))
	var label_kind: StringName = &"critical" if critical and damage_kind in [&"normal",&"fire"] else damage_kind
	var tint: Color = Color("#ff4454") if damage_kind == &"blossom" else Color("#ff7230")
	var theme := CombatEffect.blossom_theme(owner if damage_kind == &"blossom" else null)
	CombatEffect.new().play(get_parent(), combat_center(), label_kind if is_alive() else &"death", -facing, tint, 1.0, false, false, theme)
	GameEvents.damage_number.emit(combat_center(), last_damage, label_kind)

	# LETHAL PRIORITY: if HP hits 0 on the same frame it crosses 50%, Boss dies immediately!
	if not is_alive():
		pillars.clear()
		kneel_left = 0.0
		move = &"dissolve"
		_dissolve_left = Patterns.KILL_SEQUENCE_TIME
		collision_layer = 0
		velocity = Vector2.ZERO
		if is_instance_valid(owner) and owner.has_method(&"confirm_enemy_defeat"):
			owner.call(&"confirm_enemy_defeat", self)
		HitstopManager.impact(&"boss_kill", Vector2(facing, 0.0), combat_center())
		Spirit.new().play(get_parent(), combat_center(), &"shatter", facing, 88.0)
		SfxSynth.play(&"boss_kill")
		GameEvents.enemy_defeated.emit(enemy_id())
		GameEvents.boss_defeated.emit({"boss": self, "parry_breaks": _parry_break_count})
		defeated.emit()
		boss_killed.emit()
		if (marked or blossom.stacks > 0) and is_instance_valid(owner) and owner.has_method(&"spread_blossom"):
			owner.call(&"spread_blossom", combat_center())
		_update_visuals()
		return last_damage

	# PHASE 2 BLOOD MOON TRANSITION (triggers ONCE when HP <= 50% and alive!)
	if phase == 1 and not phase2_triggered and health <= maximum_hp * Patterns.PHASE2_THRESHOLD + 0.001:
		_trigger_phase2()
	_update_visuals()
	return last_damage


func _trigger_phase2() -> void:
	phase = 2
	phase2_triggered = true
	move = &"phase2_shift"
	move_stage = 0
	move_timer = Patterns.PHASE2_TRANSITION_TIME
	invuln_left = Patterns.PHASE2_TRANSITION_TIME
	kneel_left = 0.0
	combo_parries = 0
	poise = Patterns.MAX_POISE
	_windup_left = 0.0
	_lunge_left = 0.0
	velocity = Vector2.ZERO
	pillars.clear()
	_clear_enemy_projectiles()
	GameEvents.shockwave_requested.emit(combat_center(), 1.65)
	GameEvents.screen_shake.emit(Vector2.UP, 8.0)
	GameEvents.combat_bubble.emit(combat_center() + Vector2(0, -34), "血月既升……往生路断！")
	SfxSynth.play(&"boss_phase2")
	phase2_started.emit()


func _clear_enemy_projectiles() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	for child: Node in parent.get_children():
		if child is WispShot and not (child as WispShot).reflected:
			child.queue_free()


func _physics_process(delta: float) -> void:
	if HitstopManager.frozen():
		return
	if not is_alive():
		if _dissolve_left > 0.0:
			_dissolve_left = maxf(0.0, _dissolve_left - delta / maxf(Engine.time_scale, 0.001))
			_sprite.modulate.a = clampf(_dissolve_left / Patterns.KILL_SEQUENCE_TIME, 0.0, 1.0)
			queue_redraw()
		return
	_clock += delta
	_flash_left = maxf(0.0, _flash_left - delta)
	squash_left = maxf(0.0, squash_left - delta)
	exposed_left = maxf(0.0, exposed_left - delta)
	invuln_left = maxf(0.0, invuln_left - delta)
	_combo_left = maxf(0.0, _combo_left - delta)
	if _combo_left <= 0.0:
		combo_hits = 0
	while not _recent_damage.is_empty() and _recent_damage[0].x < _clock - _DPS_WINDOW:
		_recent_damage.pop_front()

	# Tick Blossom & Burn DoTs (can legally cross 50% threshold or kill!)
	var marked: bool = blossom.stacks > 0
	var tick_dmg: float = blossom.tick(delta)
	if tick_dmg > 0.0:
		if is_instance_valid(_blossom_owner) and _blossom_owner.has_method(&"blossom_damage"):
			tick_dmg = float(_blossom_owner.call(&"blossom_damage", tick_dmg))
		_record_damage(tick_dmg, _blossom_owner, &"blossom", false, false, marked)
		if not is_alive():
			return
	var burn_dmg: float = status.tick(delta)
	if burn_dmg > 0.0:
		var b_scale: float = 1.0
		if is_instance_valid(_status_owner) and _status_owner.has_method(&"crimson_scroll_scale"):
			b_scale = float(_status_owner.call(&"crimson_scroll_scale"))
		_record_damage(burn_dmg * b_scale, _status_owner, &"burn", false, false, false)
		if not is_alive():
			return

	var hero := _get_player()
	_tick_pillars(delta, hero)
	if not is_alive() or not is_physics_processing():
		return

	# Poise natural recovery after idle delay when not kneeling
	if kneel_left <= 0.0 and poise < Patterns.MAX_POISE:
		_poise_idle_timer += delta
		if _poise_idle_timer >= Patterns.POISE_REGEN_DELAY:
			poise = minf(Patterns.MAX_POISE, poise + Patterns.POISE_REGEN_RATE * delta)

	var ai_delta: float = delta * status.speed_scale()
	match move:
		&"phase2_shift":
			velocity = Vector2.ZERO
			move_timer = maxf(0.0, move_timer - delta)
			if move_timer <= 0.0:
				move = &"idle"
				_attack_cooldown = 0.45
		&"kneel":
			velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
			kneel_left = maxf(0.0, kneel_left - delta)
			move_timer = kneel_left
			if kneel_left <= 0.0:
				poise = Patterns.MAX_POISE
				move = &"idle"
				_attack_cooldown = 0.55
		&"iai_triple":
			_tick_iai_triple(ai_delta, hero)
		&"leap_wisps":
			_tick_leap_wisps(ai_delta, hero)
		&"wall_charge":
			_tick_wall_charge(ai_delta, hero)
		&"teleport_backstab":
			_tick_teleport_backstab(ai_delta, hero)
		&"flame_pillars":
			_tick_flame_pillars_cast(ai_delta, hero)
		_:
			_tick_idle_ai(ai_delta, hero)

	if not is_alive() or not is_physics_processing():
		return
	if move != &"leap_wisps" and not (move == &"teleport_backstab" and move_stage == 0):
		velocity.y = minf(C.MAX_FALL_SPEED, velocity.y + C.DOWN_GRAVITY * delta)
	move_and_slide()
	global_position.x = clampf(global_position.x, Patterns.LEFT_BOUND, Patterns.RIGHT_BOUND)
	if global_position.y > float(Patterns.FLOOR_Y):
		global_position.y = float(Patterns.FLOOR_Y)
	_update_visuals()


func _tick_idle_ai(delta: float, hero: Node2D) -> void:
	velocity.x = 0.0
	if hero == null:
		return
	var dx: float = hero.global_position.x - global_position.x
	if absf(dx) > 6.0:
		facing = 1.0 if dx > 0.0 else -1.0
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if absf(dx) > 175.0:
		velocity.x = facing * (92.0 if phase == 1 else 112.0)
	if _attack_cooldown <= 0.0:
		_choose_next_move(hero)


func _choose_next_move(hero: Node2D) -> void:
	var pool: Array[StringName] = Patterns.P1_MOVES if phase == 1 else Patterns.P2_MOVES
	rng_state = Patterns.next_rng(rng_state)
	var picked: StringName = pool[rng_state % pool.size()]
	if picked == _last_move and pool.size() > 1:
		rng_state = Patterns.next_rng(rng_state)
		picked = pool[(pool.find(picked) + 1 + (rng_state % (pool.size() - 1))) % pool.size()]
	start_move(picked, hero)


func start_move(move_id: StringName, hero: Node2D = null) -> void:
	var h: Node2D = hero if hero != null else _get_player()
	move = move_id
	_last_move = move_id
	move_stage = 0
	combo_parries = 0
	_slash_hit_done = false
	_wall_hit_done = false
	if h != null:
		var dx: float = h.global_position.x - global_position.x
		if absf(dx) > 4.0:
			facing = 1.0 if dx > 0.0 else -1.0
	match move_id:
		&"iai_triple":
			move_timer = Patterns.IAI_WINDUP_P1 if phase == 1 else Patterns.IAI_WINDUP_P2
			_windup_left = move_timer
			SfxSynth.play(&"boss_iai")
		&"leap_wisps":
			move_timer = Patterns.LEAP_WINDUP
			_windup_left = move_timer
			velocity.y = -320.0
			SfxSynth.play(&"dash")
		&"wall_charge":
			move_timer = Patterns.CHARGE_WINDUP
			_windup_left = move_timer
			SfxSynth.play(&"boss_red")
		&"teleport_backstab":
			move_timer = Patterns.TELEPORT_VANISH
			_windup_left = move_timer
			_teleport_target_x = Patterns.safe_teleport_x(h.global_position.x if h != null else 440.0, float(h.get("facing")) if h != null else 1.0)
			aim = Vector2(_teleport_target_x, float(Patterns.FLOOR_Y))
			SfxSynth.play(&"boss_teleport")
		&"flame_pillars":
			move_timer = Patterns.PILLAR_CAST
			_windup_left = move_timer
			SfxSynth.play(&"boss_red")


func _finish_move(recovery_cd: float) -> void:
	move = &"idle"
	move_stage = 0
	move_timer = 0.0
	combo_parries = 0
	_windup_left = 0.0
	_lunge_left = 0.0
	velocity.x = 0.0
	_attack_cooldown = recovery_cd * (0.85 if phase == 2 else 1.0)


func _tick_iai_triple(delta: float, hero: Node2D) -> void:
	# Stage encoding: even sub-state via _windup_left > 0 (windup), _lunge_left > 0 (active dash),
	# or waiting between strikes when both are 0 and move_timer > 0!
	var windup_dur: float = Patterns.IAI_WINDUP_P1 if phase == 1 else Patterns.IAI_WINDUP_P2
	if _windup_left > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
		_windup_left = maxf(0.0, _windup_left - delta)
		move_timer = _windup_left
		if _windup_left <= 0.0:
			_lunge_left = Patterns.IAI_ACTIVE
			move_timer = _lunge_left
			_slash_hit_done = false
			CombatEffect.new().play(get_parent(), combat_center() + Vector2(facing * 18.0, 0.0), &"dragon", facing, Color("#ffdf88"), 58.0)
			SfxSynth.play(&"reap")
		return
	if _lunge_left > 0.0:
		_lunge_left = maxf(0.0, _lunge_left - delta)
		move_timer = _lunge_left
		velocity.x = facing * Patterns.IAI_DASH_SPEED
		if not _slash_hit_done and hero != null:
			var dist: Vector2 = hero.global_position - global_position
			if dist.x * facing >= -14.0 and dist.x * facing <= Patterns.IAI_REACH and absf(dist.y) < 38.0:
				_slash_hit_done = true
				var stage_before: int = move_stage
				var parries_before: int = combo_parries
				hero.call(&"receive_enemy_attack", _scaled_attack(Patterns.IAI_DAMAGE), self, combat_center(), true)
				if not is_alive() or not is_physics_processing():
					return
				# Only exit early if a parry callback ALREADY advanced move_stage, ended move, or broke poise!
				# Do NOT return early on a normal last-frame hit (which would repeat the same stage!).
				if move != &"iai_triple" or move_stage != stage_before or combo_parries != parries_before:
					return
		if _lunge_left <= 0.0 and move == &"iai_triple":
			velocity.x = 0.0
			if move_stage < 2:
				move_stage += 1
				move_timer = Patterns.IAI_BETWEEN
			else:
				_finish_move(Patterns.IAI_RECOVERY)
		return
	# Inter-strike pause before next windup
	velocity.x = move_toward(velocity.x, 0.0, 720.0 * delta)
	move_timer = maxf(0.0, move_timer - delta)
	if move_timer <= 0.0:
		if hero != null:
			var dx: float = hero.global_position.x - global_position.x
			if absf(dx) > 4.0:
				facing = 1.0 if dx > 0.0 else -1.0
		_windup_left = windup_dur
		move_timer = _windup_left
		SfxSynth.play(&"boss_iai")


func _tick_leap_wisps(delta: float, hero: Node2D) -> void:
	if move_stage == 0:
		var target_x: float = clampf(float(Patterns.ARENA_WIDTH) * 0.5 + (140.0 if global_position.x < float(Patterns.ARENA_WIDTH) * 0.5 else -140.0), 180.0, 700.0)
		global_position.x = move_toward(global_position.x, target_x, 220.0 * delta)
		global_position.y = move_toward(global_position.y, Patterns.LEAP_APEX_Y, 340.0 * delta)
		velocity = Vector2.ZERO
		move_timer = maxf(0.0, move_timer - delta)
		_windup_left = move_timer
		if move_timer <= 0.0:
			move_stage = 1
			move_timer = Patterns.LEAP_RECOVERY
			if hero != null:
				facing = 1.0 if hero.global_position.x >= global_position.x else -1.0
				var base_dir: Vector2 = combat_center().direction_to(hero.global_position + Vector2(0.0, -14.0))
				for angle: float in Patterns.WISP_ANGLES:
					var shot := WispShot.new()
					get_parent().add_child(shot)
					shot.global_position = combat_center() + Vector2(facing * 10.0, -4.0)
					shot.launch(base_dir.rotated(angle), self, hero)
					shot.damage = _scaled_attack(Patterns.WISP_DAMAGE)
				SfxSynth.play(&"skill")
		return
	# Descend back to floor cleanly
	velocity.x = 0.0
	velocity.y = minf(C.MAX_FALL_SPEED, velocity.y + C.DOWN_GRAVITY * delta)
	move_timer = maxf(0.0, move_timer - delta)
	if move_timer <= 0.0 and global_position.y >= float(Patterns.FLOOR_Y) - 2.0:
		_finish_move(0.50)


func _tick_wall_charge(delta: float, hero: Node2D) -> void:
	if move_stage == 0:
		velocity.x = 0.0
		var prev: float = move_timer
		move_timer = maxf(0.0, move_timer - delta)
		_windup_left = move_timer
		# Track player ONLY until lock threshold (CHARGE_WINDUP - CHARGE_LOCK_AT remaining)
		if prev > (Patterns.CHARGE_WINDUP - Patterns.CHARGE_LOCK_AT) and hero != null:
			var dx: float = hero.global_position.x - global_position.x
			if absf(dx) > 6.0:
				facing = 1.0 if dx > 0.0 else -1.0
		if move_timer <= 0.0:
			move_stage = 1
			# Time budget covers full 784px arena width (LEFT_BOUND..RIGHT_BOUND) at CHARGE_SPEED=500 px/s (~1.57s)
			move_timer = 1.85
			_lunge_left = move_timer
			_slash_hit_done = false
			SfxSynth.play(&"cleave")
		return
	if move_stage == 1:
		velocity.x = facing * Patterns.CHARGE_SPEED
		move_timer = maxf(0.0, move_timer - delta)
		_lunge_left = move_timer
		if not _slash_hit_done and hero != null:
			var dist: Vector2 = hero.global_position - global_position
			if absf(dist.x) <= Patterns.CHARGE_REACH and absf(dist.y) < 34.0:
				_slash_hit_done = true
				hero.call(&"receive_enemy_attack", _scaled_attack(Patterns.CHARGE_DAMAGE), self, combat_center(), false)
				if not is_alive() or not is_physics_processing():
					return
		var hit_edge: bool = (facing > 0.0 and global_position.x >= Patterns.RIGHT_BOUND - 8.0) or (facing < 0.0 and global_position.x <= Patterns.LEFT_BOUND + 8.0)
		if hit_edge:
			velocity.x = 0.0
			move_stage = 2
			move_timer = Patterns.CHARGE_WALL_STUN
			_lunge_left = 0.0
			GameEvents.screen_shake.emit(Vector2(facing, 0.0), 6.0)
			SfxSynth.play(&"wall")
		elif move_timer <= 0.0:
			# Safety timeout without actually reaching a wall: recover cleanly instead of faking a wall slam!
			_finish_move(0.45)
		return
	velocity.x = 0.0
	move_timer = maxf(0.0, move_timer - delta)
	if move_timer <= 0.0:
		_finish_move(0.45)


func _tick_teleport_backstab(delta: float, hero: Node2D) -> void:
	if move_stage == 0:
		# Vanished: glowing sigil locked at _teleport_target_x
		velocity = Vector2.ZERO
		move_timer = maxf(0.0, move_timer - delta)
		_windup_left = move_timer
		if move_timer <= 0.0:
			var land_x: float = _teleport_target_x
			if hero != null:
				land_x = Patterns.resolve_teleport_landing(_teleport_target_x, hero.global_position.x, float(hero.get("facing")))
				_teleport_target_x = land_x
				aim.x = land_x
			global_position = Vector2(land_x, float(Patterns.FLOOR_Y))
			if hero != null:
				facing = 1.0 if hero.global_position.x >= global_position.x else -1.0
			move_stage = 1
			move_timer = Patterns.TELEPORT_SLASH_DELAY
			_windup_left = move_timer
			SfxSynth.play(&"boss_iai")
		return
	if move_stage == 1:
		# 0.35s blue-white telegraph before parryable backstab slash!
		velocity.x = 0.0
		move_timer = maxf(0.0, move_timer - delta)
		_windup_left = move_timer
		if move_timer <= 0.0:
			move_stage = 2
			move_timer = Patterns.TELEPORT_ACTIVE
			_lunge_left = move_timer
			_slash_hit_done = false
			CombatEffect.new().play(get_parent(), combat_center() + Vector2(facing * 18.0, 0.0), &"dragon", facing, Color("#ff6e82"), 62.0)
			SfxSynth.play(&"reap")
		return
	if move_stage == 2:
		velocity.x = facing * 190.0
		move_timer = maxf(0.0, move_timer - delta)
		_lunge_left = move_timer
		if not _slash_hit_done and hero != null:
			var dist: Vector2 = hero.global_position - global_position
			if dist.x * facing >= -12.0 and dist.x * facing <= Patterns.TELEPORT_REACH and absf(dist.y) < 38.0:
				_slash_hit_done = true
				hero.call(&"receive_enemy_attack", _scaled_attack(Patterns.TELEPORT_DAMAGE), self, combat_center(), true)
				if not is_alive() or not is_physics_processing():
					return
				if move != &"teleport_backstab" or move_stage != 2:
					return
		if move_timer <= 0.0 and move == &"teleport_backstab":
			move_stage = 3
			move_timer = Patterns.TELEPORT_RECOVERY
			_lunge_left = 0.0
			velocity.x = 0.0
		return
	velocity.x = 0.0
	move_timer = maxf(0.0, move_timer - delta)
	if move_timer <= 0.0:
		_finish_move(0.45)


func _tick_flame_pillars_cast(delta: float, hero: Node2D) -> void:
	velocity.x = 0.0
	if move_stage == 0:
		move_timer = maxf(0.0, move_timer - delta)
		_windup_left = move_timer
		if move_timer <= 0.0:
			move_stage = 1
			move_timer = Patterns.PILLAR_RECOVERY
			rng_state = Patterns.next_rng(rng_state)
			var px: float = hero.global_position.x if hero != null else float(Patterns.ARENA_WIDTH) * 0.5
			pillars = Patterns.build_pillar_layout(px, rng_state)
			SfxSynth.play(&"boss_pillar")
		return
	move_timer = maxf(0.0, move_timer - delta)
	if move_timer <= 0.0:
		_finish_move(0.55)


func _tick_pillars(delta: float, hero: Node2D) -> void:
	if pillars.is_empty():
		return
	for i: int in range(pillars.size() - 1, -1, -1):
		if i >= pillars.size():
			continue
		var p: Dictionary = pillars[i]
		p.age = float(p.age) + delta
		var delay: float = float(p.delay)
		var warn: float = float(p.warn)
		var life: float = float(p.life)
		if float(p.age) >= delay + warn + life:
			pillars.remove_at(i)
			continue
		var active_t: float = float(p.age) - (delay + warn)
		if active_t >= 0.0 and active_t < life and not bool(p.hit_done) and hero != null:
			var half_w: float = Patterns.PILLAR_WIDTH * 0.5
			var px: float = float(p.x)
			if absf(hero.global_position.x - px) <= half_w + 5.0 and hero.global_position.y >= float(Patterns.FLOOR_Y) - Patterns.PILLAR_HEIGHT and hero.global_position.y <= float(Patterns.FLOOR_Y) + 4.0:
				p.hit_done = true
				pillars[i] = p
				hero.call(&"receive_enemy_attack", _scaled_attack(Patterns.PILLAR_DAMAGE), self, Vector2(px, float(Patterns.FLOOR_Y) - 24.0), false)
				if pillars.is_empty() or not is_alive() or not is_physics_processing():
					return
				continue
		if i < pillars.size():
			pillars[i] = p


func _update_visuals() -> void:
	var pose: int = BossArt.POSE_IDLE_0 if floori(_clock * 3.0) % 2 == 0 else BossArt.POSE_IDLE_1
	var hidden_vanish: bool = move == &"teleport_backstab" and move_stage == 0
	if not is_alive():
		pose = BossArt.POSE_DISSOLVE
	elif move == &"phase2_shift":
		pose = BossArt.POSE_ENRAGE
	elif kneel_left > 0.0:
		pose = BossArt.POSE_KNEEL
	elif move == &"iai_triple":
		pose = BossArt.POSE_IAI_SLASH if _lunge_left > 0.0 else BossArt.POSE_IAI_WINDUP
	elif move == &"leap_wisps":
		pose = BossArt.POSE_LEAP
	elif move == &"wall_charge":
		pose = BossArt.POSE_CHARGE if move_stage < 2 else BossArt.POSE_KNEEL
	elif move == &"teleport_backstab":
		pose = BossArt.POSE_IAI_SLASH if move_stage == 2 else BossArt.POSE_IAI_WINDUP
	elif move == &"flame_pillars":
		pose = BossArt.POSE_ENRAGE
	_sprite.visible = not hidden_vanish
	_sprite.texture = BossArt.frame(pose, phase)
	_sprite.flip_h = facing < 0.0
	_deform()
	_sprite.modulate = Color("#9ceaff") if status.frosted() else (Color("#c5b3e8") if status.oiled() else Color.WHITE)
	_flash_material.set_shader_parameter("hit_flash", clampf(_flash_left * 4.8, 0.0, 0.65))
	_mark_sprite.visible = is_alive() and not hidden_vanish and blossom.stacks > 0
	if _mark_sprite.visible:
		CombatEffect.dress_blossom(_mark_sprite, _blossom_owner)
	_mark_sprite.position = Vector2(-12, -62.0 + 2.0 * sin(_clock * 5.0))
	_light.color = Color("#ff3c4e") if phase == 2 else (Color("#ff4a38") if move == &"wall_charge" else Color("#72dcff"))
	_light.energy = 0.0 if hidden_vanish else (1.45 if phase == 2 else 1.05) + (0.65 if _windup_left > 0.0 else 0.0)
	_glint.queue_redraw()
	queue_redraw()


func parry_warning() -> bool:
	return is_alive() and _windup_left>0.0 and (move==&"iai_triple" or (move==&"teleport_backstab" and move_stage==1))


func _draw_glint() -> void:
	if not parry_warning(): return
	# A cool, unlit glint always sits above player sprites and the red moon wash.
	# Count the cuts with gold ticks, not a second red hazard icon.
	var strike := move_stage+1 if move==&"iai_triple" else 1
	var accent := Color("#36e5ff")
	var dark := Color("#071528")
	var core := Color("#f7ffff")
	var warm := Color("#ffda78")
	var at := Vector2(0,-89)
	var span := 11+floorf(5*(1-smoothstep(0,.18,_windup_left)))
	for step: int in [-1,1]:
		var turn := Vector2(1,step)
		_glint.draw_line(at-turn*6,at+turn*6,dark,3)
		_glint.draw_line(at-turn*6,at+turn*6,warm,1.5)
	for n: int in 3:
		var r := span+2-n*2
		var w := 5.5-n*2
		_glint.draw_colored_polygon(PackedVector2Array([
			at+Vector2(-r,0),at+Vector2(-w,-w),at+Vector2(0,-r-2),at+Vector2(w,-w),
			at+Vector2(r,0),at+Vector2(w,w),at+Vector2(0,r+2),at+Vector2(-w,w)
		]),[dark,accent,core][n])
	for n: int in strike:
		var tick := at+Vector2((n-(strike-1)*.5)*8,-20)
		_glint.draw_line(tick,tick+Vector2(2,-4),dark,5)
		_glint.draw_line(tick,tick+Vector2(2,-4),warm,2.5)
	var length := Patterns.IAI_REACH if move==&"iai_triple" else Patterns.TELEPORT_REACH
	var base := Vector2(facing*9,-27)
	var tip := Vector2(facing*length,-29)
	_glint.draw_line(base,tip,Color(dark,.8),4)
	_glint.draw_line(base,tip,accent,2)
	var gleam := base.lerp(tip,1-smoothstep(0,.36,_windup_left))
	_glint.draw_line(base,gleam,core,1.2)
	_glint.draw_line(gleam-Vector2(0,5),gleam+Vector2(0,5),core,1.5)


func _draw() -> void:
	if not is_alive():
		return
	var crown: float = -76.0
	# Status icons
	_draw_threat()
	# Teleport backstab target sigil (drawn in local space relative to Boss!)
	if move == &"teleport_backstab" and move_stage == 0:
		var loc := to_local(Vector2(_teleport_target_x, float(Patterns.FLOOR_Y)))
		var frac: float = clampf(1.0 - move_timer / Patterns.TELEPORT_VANISH, 0.0, 1.0)
		draw_circle(loc + Vector2(0, -18), 16.0 + 8.0 * frac, Color("#ff3d5c", 0.25))
		draw_arc(loc + Vector2(0, -18), 14.0 + 6.0 * frac, 0.0, TAU, 24, Color("#ffcf6b", 0.92), 2.0)
		draw_line(loc + Vector2(-18, -2), loc + Vector2(18, -2), Color("#ff4c68"), 2.0)
	# Wall-breaker red unparryable telegraph lane + crimson crest
	if move == &"wall_charge" and move_stage == 0:
		var pulse: float = 0.68 + 0.32 * sin(_clock * 32.0)
		var red_glow := Color(1.8 * pulse, 0.16, 0.12, 0.85)
		var lane_end: float = Patterns.RIGHT_BOUND - global_position.x if facing > 0.0 else Patterns.LEFT_BOUND - global_position.x
		draw_rect(Rect2(minf(0.0, lane_end), -8.0, absf(lane_end), 6.0), Color(1.2, 0.12, 0.10, 0.26))
		draw_line(Vector2(0, -5), Vector2(lane_end, -5), red_glow, 2.0)
		# Red unparryable diamond sigil overhead
		var sig := Vector2(0.0, crown - 16.0)
		draw_colored_polygon(PackedVector2Array([sig + Vector2(0, -9), sig + Vector2(9, 0), sig + Vector2(0, 9), sig + Vector2(-9, 0)]), Color("#2b1018"))
		draw_colored_polygon(PackedVector2Array([sig + Vector2(0, -6), sig + Vector2(6, 0), sig + Vector2(0, 6), sig + Vector2(-6, 0)]), red_glow)
	# Kneel stagger stars
	if kneel_left > 0.0:
		for i: int in 4:
			var a: float = _clock * 7.5 + float(i) * TAU / 4.0
			draw_rect(Rect2(Vector2(cos(a) * 14.0, -56.0 + sin(a) * 3.0).round(), Vector2(3, 3)), Color("#ffe072"))


func snapshot(_foes: Array = []) -> Dictionary:
	return {
		"hp": health,
		"max_hp": maximum_hp,
		"poise": poise,
		"max_poise": Patterns.MAX_POISE,
		"phase": phase,
		"phase2_triggered": phase2_triggered,
		"position": [position.x, position.y],
		"velocity": [velocity.x, velocity.y],
		"facing": facing,
		"move": String(move),
		"move_stage": move_stage,
		"move_timer": move_timer,
		"windup": _windup_left,
		"lunge": _lunge_left,
		"slash_hit_done": _slash_hit_done,
		"combo_parries": combo_parries,
		"kneel_left": kneel_left,
		"invuln_left": invuln_left,
		"cooldown": _attack_cooldown,
		"poise_idle": _poise_idle_timer,
		"aim": [aim.x, aim.y],
		"teleport_x": _teleport_target_x,
		"last_move": String(_last_move),
		"rng_state": rng_state,
		"parry_breaks": _parry_break_count,
		"clock": _clock,
		"marks": blossom.stacks,
		"burn": blossom.time_left,
		"pulse": blossom.until_tick,
		"oil": status.oil_left,
		"ignite": status.burn_left,
		"ignite_tick": status.burn_tick,
		"frost": status.frost_left,
		"exposed": exposed_left,
		"pillars": pillars.duplicate(true),
	}


func restore(data: Dictionary, hero: Node2D) -> void:
	if data.is_empty():
		return
	maximum_hp = float(data.get("max_hp", maximum_hp))
	health = float(data.get("hp", maximum_hp))
	poise = float(data.get("poise", Patterns.MAX_POISE))
	phase = clampi(int(data.get("phase", 1)), 1, 2)
	phase2_triggered = bool(data.get("phase2_triggered", phase >= 2))
	position = Vector2(float(data.position[0]), float(data.position[1]))
	velocity = Vector2(float(data.velocity[0]), float(data.velocity[1]))
	facing = float(data.get("facing", -1.0))
	move = StringName(data.get("move", "idle"))
	move_stage = int(data.get("move_stage", 0))
	move_timer = float(data.get("move_timer", 0.0))
	_windup_left = float(data.get("windup", 0.0))
	_lunge_left = float(data.get("lunge", 0.0))
	_slash_hit_done = bool(data.get("slash_hit_done", false))
	combo_parries = int(data.get("combo_parries", 0))
	kneel_left = float(data.get("kneel_left", 0.0))
	invuln_left = float(data.get("invuln_left", 0.0))
	_attack_cooldown = float(data.get("cooldown", 0.6))
	_poise_idle_timer = float(data.get("poise_idle", 0.0))
	aim = Vector2(float(data.aim[0]), float(data.aim[1]))
	_teleport_target_x = float(data.get("teleport_x", 440.0))
	_last_move = StringName(data.get("last_move", ""))
	rng_state = int(data.get("rng_state", 77261))
	_parry_break_count = int(data.get("parry_breaks", 0))
	_clock = float(data.get("clock", 0.0))
	blossom.stacks = int(data.get("marks", 0))
	blossom.time_left = float(data.get("burn", 0.0))
	blossom.until_tick = float(data.get("pulse", 0.0))
	_blossom_owner = hero
	status = Math.StatusState.new()
	status.oil_left = float(data.get("oil", 0.0))
	status.burn_left = float(data.get("ignite", 0.0))
	status.burn_tick = float(data.get("ignite_tick", 0.0))
	status.frost_left = float(data.get("frost", 0.0))
	_status_owner = hero
	exposed_left = float(data.get("exposed", 0.0))
	pillars.clear()
	for p: Variant in data.get("pillars", []):
		if p is Dictionary:
			pillars.append((p as Dictionary).duplicate(true))
	visible = is_alive()
	collision_layer = Layers.ENEMY if is_alive() else 0
	_update_visuals()
