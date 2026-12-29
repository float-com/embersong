extends RefCounted

const Room := preload("res://src/world/training_courtyard.gd")
const Guard := preload("res://src/entities/enemies/training_enemy.gd")
const Player := preload("res://src/entities/player/player_controller.gd")
const Wisp := preload("res://src/entities/projectiles/wisp_projectile.gd")
const C := preload("res://src/core/combat_constants.gd")
const Frames := preload("res://src/core/frame_data.gd")
const Weapons := preload("res://src/core/weapon_catalog.gd")


static func run(tree: SceneTree, room: Node2D, check: Callable) -> void:
	var courtyard := room as Room
	courtyard.sentinel.set_physics_process(false)
	courtyard.wisp.set_physics_process(false)
	await _three_hit_combo(tree, courtyard, check)
	await _movement(tree, courtyard, check)
	await _wall_slam_and_dive(tree, courtyard, check)
	await _skill_dash_and_ultimate(tree, courtyard, check)
	await _melee_and_rally(tree, courtyard, check)
	await _reflected_flight(tree, courtyard, check)
	_reset(courtyard)
	courtyard.sentinel.set_physics_process(true)
	courtyard.wisp.set_physics_process(true)


static func _three_hit_combo(tree: SceneTree, room: Room, check: Callable) -> void:
	for low: bool in [false, true]:
		_reset(room)
		var player: Player = room.player
		var dummy: Guard = room.dummy
		if low:
			player.set_health_fraction(0.45)
		await _ticks(tree, 4)
		var boost: float = 1.12 if low else 1.0
		var base: float = Weapons.get_weapon(Weapons.MAIN_ID).base_damage
		for stage: int in [1, 2, 3]:
			var data: Frames.Attack = Frames.get_attack(stage)
			InputRouter.buffer_action(&"attack")
			# Press the next attack four ticks early, within the nine-frame queue.
			var next: int = ceili(data.total_frames() / boost) - (4 if stage == 1 else 0)
			await _active_ticks(tree, next)
			var expected: float = base * data.multiplier * (1.6 if low and stage == 3 else 1.0)
			check.call(dummy.combo_hits == stage and is_equal_approx(dummy.last_damage, expected),
				"出生点连续输入 · 第 %d 段，低血 %s，期望 %.2f，实际 %.2f，间距 %.1f" % [
					stage, str(low), expected, dummy.last_damage, dummy.position.x - player.position.x])
		check.call(is_equal_approx(player.state.energy, 26.0), "三连无重复判定，累计充能 26")
	_reset(room)
	await _ticks(tree, 4)
	InputRouter.buffer_action(&"attack")
	await _active_ticks(tree, 3)
	check.call(not room.player.begin_dash(), "平刺前摇不可提前取消")
	await _active_ticks(tree, 7)
	check.call(room.player.begin_dash(), "平刺后摇可化蝶取消")
	var start: float = room.player.position.x
	await _active_ticks(tree, 13)
	check.call(absf(room.player.position.x - start - C.DASH_SPEED * C.DASH_DURATION) < 0.1, "冲刺末帧裁切到 70.35 像素")
	check.call(not room.player.receive_enemy_attack(20.0, room.dummy, room.dummy.combat_center()), "位移结束后仍有无敌余量")
	await _active_ticks(tree, 6)
	check.call(room.player.receive_enemy_attack(20.0, room.dummy, room.dummy.combat_center()), "无敌帧结束后正常受伤")


static func _active_ticks(tree: SceneTree, count: int) -> void:
	# A 0.25× physics tick advances a quarter of a combat frame.
	var remaining: float = float(count)
	while remaining > 0.0:
		if not HitstopManager.frozen():
			remaining -= Engine.time_scale
		await tree.physics_frame


static func _movement(tree: SceneTree, room: Room, check: Callable) -> void:
	_reset(room)
	var player: Player = room.player
	player.position = Vector2(250.0, 238.0)
	await _ticks(tree, 6)
	check.call(player.is_on_floor(), "玩家以 14×28 碰撞体落到实心地面")
	InputRouter.touch_action(&"jump", true)
	await _ticks(tree, 5)
	var full_jump_speed: float = player.velocity.y
	check.call(full_jump_speed < -240.0 and player.position.y < 230.0, "跳跃输入产生实际向上运动")
	InputRouter.touch_action(&"jump", false)
	await _ticks(tree, 2)
	check.call(player.velocity.y > full_jump_speed * 0.60 and player.velocity.y < 0.0, "松开跳键提前削顶")
	InputRouter.touch_action(&"jump", true)
	await _ticks(tree, 3)
	check.call(player.velocity.y < -250.0, "离地后可重新输入二段跳")
	InputRouter.touch_action(&"jump", false)

	_reset(room)
	player.position = Vector2(128.0, 173.0)
	await _ticks(tree, 8)
	check.call(player.is_on_floor() and absf(player.position.y - 176.0) < 0.5, "由上方落到单向木台")
	InputRouter.touch_move(Vector2.DOWN)
	InputRouter.touch_action(&"jump", true)
	await _ticks(tree, 7)
	check.call(player.position.y > 180.0 and not player.is_on_floor(), "下加跳穿过单向木台")
	InputRouter.touch_action(&"jump", false)
	InputRouter.touch_move(Vector2.ZERO)

	_reset(room)
	player.position = Vector2(25.0, 150.0)
	player.velocity.y = 142.0
	InputRouter.touch_move(Vector2.LEFT)
	await _ticks(tree, 10)
	check.call(player.is_on_wall() and player.velocity.y <= C.WALL_SLIDE_SPEED + 0.05, "贴实心石墙下降时限制滑落速度")
	InputRouter.touch_action(&"jump", true)
	await _ticks(tree, 3)
	check.call(player.velocity.x > 200.0 and player.velocity.y < -260.0, "蹬墙跳推出墙面并上升")
	InputRouter.touch_action(&"jump", false)
	InputRouter.touch_move(Vector2.ZERO)

	_reset(room)
	player.position = Vector2(187.0, 175.0)
	await _ticks(tree, 6)
	InputRouter.touch_move(Vector2.RIGHT)
	for i: int in 20:
		await tree.physics_frame
		if not player.is_on_floor():
			break
	await _ticks(tree, 2)
	InputRouter.touch_action(&"jump", true)
	await _ticks(tree, 1)
	check.call(player.velocity.y < -325.0, "离开木台两帧后消耗土狼跳，保留二段跳")
	InputRouter.touch_action(&"jump", false)
	await _ticks(tree, 3)
	InputRouter.touch_action(&"jump", true)
	await _ticks(tree, 2)
	check.call(player.velocity.y < -270.0, "土狼跳后仍可二段跳")
	await _ticks(tree, 23)
	check.call(is_equal_approx(player.velocity.y, C.GLIDE_MAX_FALL_SPEED), "持续按跳跃进入纸伞滑翔")
	InputRouter.touch_action(&"jump", false)
	await _ticks(tree, 4)
	check.call(player.velocity.y > C.GLIDE_MAX_FALL_SPEED, "松开伞柄恢复下落")


static func _wall_slam_and_dive(tree: SceneTree, room: Room, check: Callable) -> void:
	_reset(room)
	var player: Player = room.player
	var dummy: Guard = room.dummy
	dummy.position = Vector2(45.0, 239.0)
	dummy.receive_player_hit(48.0, Vector2(-335.0, -20.0), true, player)
	await _ticks(tree, 12)
	check.call(is_equal_approx(dummy.last_damage, 12.0) and dummy.stun_left >= 0.87, "强击退碰到实心墙追加 25% 伤害与眩晕")

	_reset(room)
	player.set_health_fraction(0.45)
	player.position = Vector2(250.0, 125.0)
	dummy.position = Vector2(260.0, 239.0)
	await _ticks(tree, 3)
	InputRouter.touch_move(Vector2.DOWN)
	InputRouter.touch_action(&"attack", true)
	await _ticks(tree, 2)
	InputRouter.touch_action(&"attack", false)
	InputRouter.touch_move(Vector2.ZERO)
	await _ticks(tree, 32)
	var expected: float = Weapons.get_weapon(Weapons.MAIN_ID).base_damage * Frames.get_dive().multiplier * C.CRIT_MULTIPLIER
	check.call(
		player.is_on_floor() and is_equal_approx(dummy.last_damage, expected),
		"空中下加主攻落地震击且半血必暴（实际 %.2f，预期 %.2f）" % [dummy.last_damage, expected]
	)


static func _skill_dash_and_ultimate(tree: SceneTree, room: Room, check: Callable) -> void:
	_reset(room)
	var player: Player = room.player
	var dummy: Guard = room.dummy
	player.position = Vector2(160.0, 239.0)
	dummy.position = Vector2(201.0, 239.0)
	InputRouter.touch_action(&"skill", true)
	await _ticks(tree, 2)
	InputRouter.touch_action(&"skill", false)
	check.call(player.state.skill_active() and is_equal_approx(player.state.hp, 75.0), "彼岸蝶舞通过统一输入层自扣当前 25% HP")
	await _ticks(tree, 15)
	InputRouter.touch_action(&"dash", true)
	await _ticks(tree, 6)
	InputRouter.touch_action(&"dash", false)
	var during_dash_damage: bool = player.receive_enemy_attack(40.0, dummy, dummy.combat_center())
	check.call(not during_dash_damage and is_equal_approx(player.state.hp, 75.0), "化蝶闪避穿怪期间拦截真实伤害")
	await _ticks(tree, 10)
	check.call(player.position.x > dummy.position.x and dummy.blossom.stacks == 1, "强化化蝶实际穿过目标并挂一层血梅香")
	var dash_damage: float = dummy.last_damage
	await _ticks(tree, 95)
	check.call(
		is_equal_approx(dash_damage, C.SKILL_DASH_DAMAGE * 1.45) and dummy.last_damage < dash_damage
		and is_equal_approx(dummy.last_damage, C.BLOSSOM_STACK_DAMAGE * 1.45),
		"穿刺赤焰与随后血梅香定时跳伤实际结算"
	)

	_reset(room)
	player.position = Vector2(160.0, 239.0)
	player.set_health_fraction(0.45)
	player.fill_ultimate()
	dummy.position = Vector2(196.0, 239.0)
	room.sentinel.position = Vector2(231.0, 239.0)
	room.wisp.position = Vector2(100.0, 219.0)
	InputRouter.touch_action(&"ultimate", true)
	await _ticks(tree, 3)
	InputRouter.touch_action(&"ultimate", false)
	check.call(
		is_equal_approx(player.state.hp, 77.0) and player.state.energy == 0.0,
		"安神秘法消费满能量并按两名命中目标各 16% 回血"
	)
	check.call(
		is_equal_approx(dummy.last_damage, C.ULTIMATE_BASE_DAMAGE * 1.40)
		and room.sentinel.health < room.sentinel.maximum_hp and room.wisp.health == room.wisp.maximum_hp,
		"低血安神秘法增加 40% 伤害并按朝向扇区判定"
	)


static func _melee_and_rally(tree: SceneTree, room: Room, check: Callable) -> void:
	_reset(room)
	var player: Player = room.player
	var guard: Guard = room.sentinel
	var dummy: Guard = room.dummy
	await _ticks(tree, 6)
	check.call(player.begin_parry(), "近战招架起手")
	await _ticks(tree, 10)
	check.call(player.parry_active(), "招架进入最后一帧仍有判定")
	check.call(not player.receive_enemy_attack(17.0, guard, guard.combat_center()), "伞挡下近战无伤")
	check.call(is_equal_approx(guard.stun_left, C.PARRY_STUN), "近战攻击者中断并硬直 1.4 秒")
	check.call(player.state.energy == 20.0 and is_zero_approx(player.state.parry_cd), "近战弹反也重置冷却并充能")
	check.call(player.begin_primary_attack(), "成功弹反后可立刻出枪")
	await _active_ticks(tree, 8)
	check.call(is_equal_approx(dummy.last_damage, Weapons.get_weapon(Weapons.MAIN_ID).base_damage * C.CRIT_MULTIPLIER), "弹反后的第一枪满血必暴，实际 %.2f" % dummy.last_damage)
	check.call(is_zero_approx(player.state.parry_crit_left), "攻击只消耗一次弹反暴击")
	_reset(room)
	await _ticks(tree, 5)
	player.begin_parry()
	await _ticks(tree, 11)
	check.call(not player.parry_active() and player.state.parry_cd > 0.0, "十一帧后伞进入冷却与收招")
	check.call(player.receive_enemy_attack(20.0, guard, guard.combat_center()), "错过弹反会扣血")
	check.call(is_equal_approx(player.state.rally, 20.0), "受伤建立真实橙血池")
	await _active_ticks(tree, 24)
	dummy.position = player.position + Vector2(35, 0)
	InputRouter.buffer_action(&"attack")
	await _active_ticks(tree, 9)
	check.call(is_equal_approx(player.state.hp, 94.0) and is_zero_approx(player.state.rally), "回身反击只吸回血损的 70%")


static func _reflected_flight(tree: SceneTree, room: Room, check: Callable) -> void:
	_reset(room)
	var player: Player = room.player
	player.position = Vector2(324.0, 239.0)
	room.dummy.position = Vector2(230.0, 239.0)
	room.sentinel.position = Vector2(600.0, 239.0)
	room.wisp.position = Vector2(428.0, 210.0)
	await _ticks(tree, 5)
	var shot := room.wisp.launch_wisp() as Wisp
	check.call(shot != null, "幽冥灯灵实际生成可招架追踪鬼火")
	if shot == null:
		return
	var original_damage: float = shot.damage
	for _frame: int in 82:
		if not is_instance_valid(shot) or shot.global_position.distance_to(player.combat_center()) < 25.0:
			break
		await tree.physics_frame
	InputRouter.touch_action(&"parry", true)
	await _ticks(tree, 9)
	InputRouter.touch_action(&"parry", false)
	check.call(
		is_instance_valid(shot) and shot.reflected and is_equal_approx(shot.damage, original_damage * C.PARRY_REFLECT_MULTIPLIER),
		"真实轨迹进入伞窗后折返并放大到 2.5 倍"
	)
	check.call(
		player.state.hp == player.state.max_hp and is_equal_approx(player.state.energy, C.PARRY_CHARGE),
		"成功招架鬼火时无扣血并增加 20 点能量"
	)
	await _ticks(tree, 67)
	check.call(
		is_equal_approx(room.wisp.health, room.wisp.maximum_hp - original_damage * C.PARRY_REFLECT_MULTIPLIER),
		"折返鬼火完成飞行并对灯灵结算反弹伤害"
	)


static func _reset(room: Room) -> void:
	InputRouter.clear()
	room.reset_training()


static func _ticks(tree: SceneTree, count: int) -> void:
	for _index: int in count:
		await tree.physics_frame
