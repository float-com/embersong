extends "res://src/world/night_stage.gd"
## Independent 880px Blood Moon Boss Arena for "Wuwang Shadow" (无妄煞影).
## Supports full mid-fight checkpointing & cold reload, dedicated bottom dark-gold
## Boss HP/poise bar, Blood Moon Phase 2 atmospheric transition, flame pillar
## rendering, 0.5s kill slow-mo + reward wall, and clean return to Hub/Title.

signal returned_to_hub
signal returned_to_title
signal settings_requested

const Run = preload("res://src/core/dungeon_run.gd")
const Patterns = preload("res://src/core/boss_patterns.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const BossScript = preload("res://src/entities/enemies/boss_wuwang.gd")
const BossArt = preload("res://src/art/boss_art.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const DungeonBuilder = preload("res://src/world/dungeon_builder.gd")
const WispShot = preload("res://src/entities/projectiles/wisp_projectile.gd")
const GadgetShot = preload("res://src/entities/projectiles/gadget_projectile.gd")
const Volley = preload("res://src/entities/projectiles/fan_volley.gd")
const Menu = preload("res://src/ui/field_menu.gd")
const UiType = preload("res://src/ui/ui_type.gd")

@export_range(1, 3, 1) var save_slot: int = 1

var run: Run
var boss: BossScript
var menu: Menu
var ended: bool = false
var cleared: bool = false
var last_save: Error = OK
var touch_enabled: bool = false

var _mode: StringName = &""
var _blood_moon_blend: float = 0.0
var _ambient: CanvasModulate
var _moon_light: DirectionalLight2D
var _boss_hud: Control
var _backdrop_vfx: Node2D
var _pillar_vfx: Node2D
var _kill_timer: float = -1.0
var _last_parry_sig: String = ""
var _petals: Array[Vector3] = []
var _kill_butterflies: Array[Dictionary] = []


func _ready() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	stage_width = float(Patterns.ARENA_WIDTH)
	stage_bounds = Rect2(0, -104, Patterns.ARENA_WIDTH, 392)
	if run == null:
		run = Run.new()
		run.start(7726, SaveManager.load_meta(save_slot))
		run.current = run.map.gate_id
		run.visits[run.current] = Run.Visit.new()
		run.enter_boss_arena()
	AchievementService.set_active_slot(save_slot)
	touch_enabled = SettingsManager.default_touch_visible()
	_build_stage()
	_build_arena()
	_spawn_actors()
	_resume_mid_boss_combat()
	_setup_camera()
	_setup_ui()
	_setup_shadows([player, boss])
	GameEvents.screen_shake.connect(_shake)
	GameEvents.player_defeated.connect(_on_player_defeated)
	GameEvents.perfect_parry.connect(_on_parry)
	GameEvents.parry_resolved.connect(_on_parry_resolved)
	GameEvents.parry_whiffed.connect(_on_parry_whiffed)
	GameEvents.enemy_killed_detail.connect(_on_enemy_killed_detail)
	GameEvents.seal_detonated.connect(_on_seal_detonated)
	GameEvents.ultimate_cast_detail.connect(_on_ultimate_cast_detail)
	GameEvents.coupon_triggered.connect(_on_coupon_triggered)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	if boss.phase >= 2:
		_blood_moon_blend = 1.0
		_apply_blood_moon_tint()
	hud.notice("无妄煞影 · 连弹三连居合可破防跪地，红印冲锋请跃起或化蝶！")
	checkpoint.call_deferred()


func _build_arena() -> void:
	_sky._panorama.self_modulate = Color("#c89fa8")
	_sky.travel_width = stage_width
	_ambient = CanvasModulate.new()
	_ambient.name = "BossAmbient"
	_ambient.color = Color("#463956")
	add_child(_ambient)
	_moon_light = DirectionalLight2D.new()
	_moon_light.name = "BossMoonlight"
	_moon_light.color = Color("#a8c2f0")
	_moon_light.energy = 0.52
	_moon_light.rotation_degrees = -30.0
	add_child(_moon_light)
	# Ruined mountain gate center backdrop + tattered banners + spirit braziers
	var gate := _picture(_terrain, BossArt.ruined_gate(), Vector2(368, 112))
	gate.z_index = -8
	gate.modulate = Color("#c8bedc")
	_add_light(_terrain, Vector2(440, 176), Color("#ff8a62"), 1.15, 220.0)
	for bx: int in [148, 296, 556, 704]:
		var ban := _picture(_terrain, BossArt.tattered_banner(), Vector2(bx, 168))
		ban.z_index = -6
		ban.modulate = Color("#d8b6c4")
	# Warm red lanterns flanking the ruined gate
	for lx: int in [96, 344, 536, 784]:
		_hang_lantern(Vector2(lx, 84 if lx in [344, 536] else 112), 10)
	# Solid cracked floor (880px wide) + arena boundary walls + ceiling
	_solid(Rect2i(16, Patterns.FLOOR_Y, Patterns.ARENA_WIDTH - 32, 16), &"stone_edge", Layers.WORLD)
	for row: int in 4:
		for col: int in Patterns.ARENA_WIDTH / 16:
			var tile := _tile(_terrain, &"stone", Vector2(col * 16, 256 + row * 16), (col + row) % 3 == 0)
			var v: float = 0.65 - 0.14 * float(row)
			tile.modulate = Color(v * 0.88, v * 0.84, v)
	_solid(Rect2i(0, -160, 16, 460), &"wall", Layers.WORLD)
	_solid(Rect2i(Patterns.ARENA_WIDTH - 16, -160, 16, 460), &"wall", Layers.WORLD)
	_solid(Rect2i(0, -104, Patterns.ARENA_WIDTH, 16), &"", Layers.WORLD)
	# Two flanking walkable one-way platforms (safe high ground & drop-through!)
	for plat: Rect2i in [Patterns.LEFT_PLATFORM, Patterns.RIGHT_PLATFORM]:
		_solid(plat, &"platform", Layers.ONEWAY, true)
		_picture(_terrain, Props.bracket(), Vector2(plat.position))
		_picture(_terrain, Props.bracket(), Vector2(plat.end.x - 25, plat.position.y), true)
	# Dedicated blood-moon sky backdrop (behind ruined gate & actors) + foreground pillar VFX
	_backdrop_vfx = _BackdropVfx.new()
	_backdrop_vfx.set(&"arena", self)
	_backdrop_vfx.z_index = -14
	add_child(_backdrop_vfx)
	_pillar_vfx = _ArenaVfx.new()
	_pillar_vfx.set(&"arena", self)
	_pillar_vfx.z_index = 6
	add_child(_pillar_vfx)
	for i: int in 26:
		_petals.append(Vector3(float((i * 73) % Patterns.ARENA_WIDTH), float(60 + (i * 41) % 170), float(i % 5)))


func _spawn_actors() -> void:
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
	player._sprite.self_modulate = Color(1.25, 1.19, 1.18)
	_add_light(player, Vector2(-7, -32), Color("#ffdbb0"), 0.42, 68)
	player.snap_companion()
	player.player_damaged.connect(_on_player_damaged)

	boss = BossScript.new()
	boss.name = "WuwangShadow"
	boss.hp_scale = MetaUpgrades.heat_hp_scale(run.heat)
	boss.atk_scale = MetaUpgrades.heat_atk_scale(run.heat)
	boss.rng_state = posmod(absi(run.run_seed) + 9173, 2147483645) + 1
	boss.position = Vector2(660.0, float(Patterns.FLOOR_Y))
	add_child(boss)
	boss.phase2_started.connect(_on_boss_phase2)
	boss.poise_broken.connect(_on_boss_poise_broken)
	boss.boss_killed.connect(_on_boss_killed)
	if not run.boss_snapshot.is_empty():
		boss.restore(run.boss_snapshot, player)


func _resume_mid_boss_combat() -> void:
	if run.combat.is_empty():
		return
	var foes_arr: Array[Enemy] = [boss]
	player.resume_action(run.combat.hero, foes_arr)
	for data: Dictionary in run.combat.shots:
		match data.kind:
			"wisp", "arrow": WispShot.new().resume(data, player, foes_arr)
			"bomb", "lamp", "trinity": GadgetShot.new().resume(data, player, foes_arr)
			"fan": Volley.new().resume(data, player, foes_arr)


func _setup_camera() -> void:
	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_top = -104
	camera.limit_right = Patterns.ARENA_WIDTH
	camera.limit_bottom = 288
	add_child(camera)
	camera.make_current()
	_update_camera(0.0, true)
	camera.force_update_scroll()


func _setup_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 5
	add_child(ui_layer)
	hud = Hud.new()
	hud.player = player
	hud.custom_header = "血月终战 · 无妄煞影"
	hud.custom_subline = "%s   ·   %s" % [MetaUpgrades.HEAT_NAMES[run.heat], Outfits.get_outfit(run.state.outfit_id).display_name]
	hud.hide_training_hints = true
	ui_layer.add_child(hud)
	_boss_hud = _BossBarOverlay.new()
	_boss_hud.set(&"arena", self)
	ui_layer.add_child(_boss_hud)
	touch = Touch.new()
	touch.player = player
	ui_layer.add_child(touch)
	_show_touch(touch_enabled)

	var modal_layer := CanvasLayer.new()
	modal_layer.layer = 25
	add_child(modal_layer)
	menu = Menu.new()
	modal_layer.add_child(menu)
	menu.chosen.connect(_on_menu_choice)


func _on_settings_changed() -> void:
	if is_instance_valid(touch) and is_instance_valid(hud):
		_show_touch(SettingsManager.default_touch_visible())


func _show_touch(enabled: bool) -> void:
	touch_enabled = enabled
	touch.set_overlay(enabled)
	hud.set_touch_shown(enabled)


func _apply_blood_moon_tint() -> void:
	if _ambient != null:
		_ambient.color = Color("#463956").lerp(Color("#54212e"), _blood_moon_blend)
	if _moon_light != null:
		_moon_light.color = Color("#a8c2f0").lerp(Color("#ff5258"), _blood_moon_blend)
		_moon_light.energy = lerpf(0.52, 0.72, _blood_moon_blend)
	_sky._panorama.self_modulate = Color("#c89fa8").lerp(Color("#ff6268"), _blood_moon_blend)


func _process(delta: float) -> void:
	super._process(delta)
	var real_dt: float = delta / maxf(Engine.time_scale, 0.001)
	if boss != null and boss.phase >= 2 and _blood_moon_blend < 1.0:
		_blood_moon_blend = minf(1.0, _blood_moon_blend + real_dt * 1.15)
		_apply_blood_moon_tint()
	if _kill_timer >= 0.0:
		_kill_timer -= real_dt
		for bf: Dictionary in _kill_butterflies:
			bf.pos = (bf.pos as Vector2) + (bf.vel as Vector2) * real_dt
			bf.age = float(bf.age) + real_dt
		if _kill_timer <= 0.0 and not ended:
			_kill_timer = -1.0
			HitstopManager.clear()
			_settle(true)
	if is_instance_valid(_backdrop_vfx):
		_backdrop_vfx.queue_redraw()
	if is_instance_valid(_pillar_vfx):
		_pillar_vfx.queue_redraw()
	if is_instance_valid(_boss_hud):
		_boss_hud.queue_redraw()


func _physics_process(delta: float) -> void:
	_place_shadows()
	if ended or _kill_timer >= 0.0:
		return
	run.elapsed += delta
	if run.coupon_window > 0.0:
		run.coupon_window = maxf(0.0, run.coupon_window - delta)
	if InputRouter.consume(&"toggle_touch"):
		_show_touch(not touch_enabled)
	if InputRouter.consume(&"toggle_bubbles"):
		hud.toggle_bubbles()
	if InputRouter.consume(&"pause"):
		pause_boss()
	elif InputRouter.consume(&"interact"):
		if checkpoint() == OK:
			hud.notice("Boss 战断点已保存")


func capture() -> void:
	run.stage = "boss_arena"
	run.position = player.position
	run.velocity = player.velocity
	run.facing = player.facing
	run.invulnerable = player._invulnerable_left
	run.air_jump_used = player._air_jump_used
	run.boss_snapshot = boss.snapshot()
	run.boss_parry_breaks = boss._parry_break_count
	var foes_arr: Array[Enemy] = [boss]
	var shots: Array[Dictionary] = []
	for child: Node in get_children():
		if child.is_queued_for_deletion():
			continue
		if child is WispShot:
			shots.append((child as WispShot).snapshot(foes_arr))
		elif child is GadgetShot:
			shots.append((child as GadgetShot).snapshot(foes_arr))
		elif child is Volley:
			shots.append((child as Volley).snapshot(foes_arr))
	run.combat = {"hero": player.snapshot(foes_arr), "shots": shots}


func checkpoint() -> Error:
	if ended or run.state.hp <= 0.0 or run.boss_defeated:
		return ERR_UNAVAILABLE
	capture()
	last_save = SaveManager.save_run(save_slot, run.serialize())
	return last_save


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready() and not ended and _kill_timer < 0.0:
		checkpoint()


func pause_boss() -> void:
	if ended or _kill_timer >= 0.0:
		return
	_mode = &"pause"
	touch.set_modal(true)
	var phase_s: String = "二阶段 · 血月狂澜" if boss.phase >= 2 else "一阶段"
	var summary: String = "无妄煞影（%s） · %s · 剩余 HP %d / %d\n用时 %02d:%02d · 破防 %d 次" % [
		phase_s, MetaUpgrades.HEAT_NAMES[run.heat], ceili(boss.health), ceili(boss.maximum_hp),
		int(run.elapsed) / 60, int(run.elapsed) % 60, boss._parry_break_count
	]
	menu.present("血月暂歇", "无妄煞影    /    存档 %d" % save_slot, summary, [
		Menu.Option.new("继续决战"),
		Menu.Option.new("保存战中断点并返回标题", "冷启动可续本招式与血量", null, Menu.JADE),
		Menu.Option.new("系统设置", "音量 / 震屏 / 触控 / FPS"),
		Menu.Option.new("放弃本局", "清除断点返回前厅 · 不结算", null, Menu.RED),
	])


func _on_boss_phase2() -> void:
	hud.notice("血月升腾！无妄煞影进入二阶段 · 留意瞬移背刺与红梅火柱")
	checkpoint.call_deferred()


func _on_boss_poise_broken() -> void:
	run.boss_parry_breaks = boss._parry_break_count
	hud.notice("架势崩解！2.2 秒必暴窗口，全力输出！")


func _on_boss_killed() -> void:
	# Same-frame kill/death guard: kill takes priority only if player is still alive (or settle once).
	if ended or _kill_timer >= 0.0:
		return
	run.boss_defeated = true
	run.boss_parry_breaks = boss._parry_break_count
	run.count_kill(BossScript.BOSS_KIND)
	# Cancel all lingering enemy projectiles, pillars & input bleed immediately!
	boss.pillars.clear()
	for child: Node in get_children():
		if child is WispShot:
			child.queue_free()
	InputRouter.clear()
	player._invulnerable_left = 3.0
	# Spawn crimson butterfly burst for kill celebration!
	_kill_butterflies.clear()
	var origin: Vector2 = boss.combat_center()
	for i: int in 22:
		var ang: float = float(i) * TAU / 22.0 + 0.17
		var spd: float = 55.0 + float((i * 29) % 75)
		_kill_butterflies.append({
			"pos": origin,
			"vel": Vector2.from_angle(ang) * spd + Vector2(0, -28.0),
			"age": 0.0,
		})
	_kill_timer = Patterns.KILL_SEQUENCE_TIME
	hud.notice("无妄煞影已斩！")


func _on_player_defeated() -> void:
	# Same-frame kill/death race guard: produce strictly ONE terminal outcome!
	if ended or run.boss_defeated or _kill_timer >= 0.0:
		return
	_settle(false)


func _on_player_damaged(lost: float, coupon_saved: bool) -> void:
	if lost > 0.0 or coupon_saved:
		run.boss_hit_taken = true
		run.parry_streak = 0


func _on_parry() -> void:
	run.parries += 1


func _on_parry_resolved(payload: Dictionary) -> void:
	if ended:
		return
	var sig: String = "%d:%d" % [int(payload.get("source_id", 0)), Engine.get_physics_frames()]
	if sig == _last_parry_sig:
		return
	_last_parry_sig = sig
	run.parry_streak += 1
	AchievementService.unlock(save_slot, Achievements.FIRST_PARRY)
	if run.parry_streak >= 5:
		AchievementService.unlock(save_slot, Achievements.GOLDEN_SHIELD_5)


func _on_parry_whiffed(_payload: Dictionary) -> void:
	run.parry_streak = 0


func _on_coupon_triggered(_payload: Dictionary) -> void:
	run.coupon_window = 10.0


func _on_seal_detonated(payload: Dictionary) -> void:
	if not ended and int(payload.get("carriers", 0)) >= 1:
		AchievementService.unlock(save_slot, Achievements.FIRST_SEAL)


func _on_ultimate_cast_detail(payload: Dictionary) -> void:
	if not ended and float(payload.get("pre_hp_fraction", 1.0)) <= 0.5001 and int(payload.get("unique_hits", 0)) >= 4:
		AchievementService.unlock(save_slot, Achievements.DESPERATE_SOOTHER)


func _on_enemy_killed_detail(payload: Dictionary) -> void:
	if ended:
		return
	var pre_hp: float = float(payload.get("pre_hp_fraction", 1.0))
	if bool(payload.get("is_boss", false)) and pre_hp > 0.0 and pre_hp <= 0.1501:
		AchievementService.unlock(save_slot, Achievements.EDGE_OF_DEATH)
	if run.coupon_window > 0.0:
		AchievementService.unlock(save_slot, Achievements.HALF_OFF_COFFIN)
		run.coupon_window = 0.0


func _settle(won: bool) -> void:
	if ended:
		return
	ended = true
	cleared = won
	_mode = &"result"
	HitstopManager.clear()
	touch.set_modal(true)
	last_save = SaveManager.settle(save_slot, run, won)
	if last_save != OK:
		_mode = &"retry"
		menu.present("结算未写入", "无妄煞影", "本局断点仍保留，请检查存储空间后重试。", [Menu.Option.new("重试结算")], false, false)
		return
	var note: String = "血月散尽，一盏红灯送煞影入往生！" if won else "血月未退，回前厅淬火整备，再来斩它！"
	var lore := PackedStringArray()
	for id: String in run.poems:
		lore.append("《" + DungeonBuilder.POEM_TITLES[StringName(id)] + "》")
	menu.show_m3b_report(run, won, note, "  ".join(lore) if not lore.is_empty() else "未拾碑文", SaveManager.last_settlement_result)


func _on_menu_choice(index: int) -> void:
	if index < 0:
		if not ended:
			_resume_arena()
		return
	match _mode:
		&"pause":
			if index == 1:
				if checkpoint() == OK:
					menu.dismiss()
					HitstopManager.clear()
					returned_to_title.emit()
				else:
					menu.present("保存失败", "槽位 %d" % save_slot, "请检查磁盘后重试。", [Menu.Option.new("返回战斗")])
			elif index == 2:
				_mode = &"settings_wait"
				menu.dismiss()
				settings_requested.emit()
			elif index == 3:
				_mode = &"abandon_confirm"
				menu.present("放弃本局？", "无妄煞影    /    存档 %d" % save_slot,
					"将直接清除当前断点且不结算任何魂晶与成就，返回往生堂前厅。", [
						Menu.Option.new("取消，继续决战"),
						Menu.Option.new("确认放弃本局", "不发放结算奖励", null, Menu.RED),
					])
			else:
				_resume_arena()
		&"abandon_confirm":
			if index == 1:
				ended = true
				SaveManager.clear_run(save_slot)
				menu.dismiss()
				HitstopManager.clear()
				returned_to_hub.emit()
			else:
				_resume_arena()
		&"result":
			menu.dismiss()
			HitstopManager.clear()
			if index == 0:
				returned_to_hub.emit()
			else:
				returned_to_title.emit()
		&"retry":
			ended = false
			_settle(cleared)
		_:
			_resume_arena()


func _resume_arena() -> void:
	_mode = &""
	menu.dismiss()
	touch.set_modal(false)


func resume_from_settings() -> void:
	if _mode == &"settings_wait":
		_resume_arena()


class _BackdropVfx extends Node2D:
	var arena: Node

	func _draw() -> void:
		if not is_instance_valid(arena):
			return
		var blend: float = float(arena.get(&"_blood_moon_blend"))
		var clk: float = float(arena.get(&"_clock"))
		# Atmospheric crimson sky glow & drifting plum petals (sky panorama provides the true pixel moon!)
		if blend > 0.02:
			draw_rect(Rect2(0.0, -104.0, float(Patterns.ARENA_WIDTH), 344.0), Color("#7a0e22", 0.22 * blend))
		for pt: Vector3 in arena.get(&"_petals"):
			var x: float = fposmod(pt.x + clk * (14.0 + pt.z * 3.0), float(Patterns.ARENA_WIDTH))
			var y: float = fposmod(pt.y + clk * (11.0 + pt.z * 2.0), float(Patterns.FLOOR_Y))
			draw_rect(Rect2(Vector2(x, y).round(), Vector2(3, 2)), Color("#ff6278", 0.45 + 0.42 * blend))


class _ArenaVfx extends Node2D:
	var arena: Node

	func _draw() -> void:
		if not is_instance_valid(arena):
			return
		var boss_node: BossScript = arena.get(&"boss")
		# Phase 2 Crimson Plum Flame Pillars (exact match to hitbox width=48, height=172!)
		if is_instance_valid(boss_node):
			for p: Dictionary in boss_node.pillars:
				var age: float = float(p.age)
				var delay: float = float(p.delay)
				var warn: float = float(p.warn)
				var life: float = float(p.life)
				if age < delay:
					continue
				var px: float = float(p.x)
				var hw: float = Patterns.PILLAR_WIDTH * 0.5
				if age < delay + warn:
					var wf: float = clampf((age - delay) / maxf(warn, 0.01), 0.0, 1.0)
					draw_rect(Rect2(px - hw, float(Patterns.FLOOR_Y) - 6.0, Patterns.PILLAR_WIDTH, 6.0), Color("#ff3b4c", 0.35 + 0.55 * wf))
					draw_line(Vector2(px - hw, float(Patterns.FLOOR_Y) - 10.0 - 24.0 * wf), Vector2(px - hw, float(Patterns.FLOOR_Y)), Color("#ffcf78", 0.75 * wf), 1.5)
					draw_line(Vector2(px + hw, float(Patterns.FLOOR_Y) - 10.0 - 24.0 * wf), Vector2(px + hw, float(Patterns.FLOOR_Y)), Color("#ffcf78", 0.75 * wf), 1.5)
					draw_rect(Rect2(px - hw * wf, float(Patterns.FLOOR_Y) - 3.0, Patterns.PILLAR_WIDTH * wf, 3.0), Color("#ffe282", 0.9))
				elif age < delay + warn + life:
					var af: float = clampf((age - delay - warn) / maxf(life, 0.01), 0.0, 1.0)
					var fade: float = 1.0 - smoothstep(0.65, 1.0, af)
					var h: float = Patterns.PILLAR_HEIGHT * minf(1.0, af * 8.0)
					draw_rect(Rect2(px - hw, float(Patterns.FLOOR_Y) - h, Patterns.PILLAR_WIDTH, h), Color("#c91d34", 0.72 * fade))
					draw_rect(Rect2(px - hw * 0.62, float(Patterns.FLOOR_Y) - h, Patterns.PILLAR_WIDTH * 0.62, h), Color("#ff5e3a", 0.85 * fade))
					draw_rect(Rect2(px - hw * 0.25, float(Patterns.FLOOR_Y) - h, Patterns.PILLAR_WIDTH * 0.25, h), Color("#ffe99a", 0.92 * fade))
		# Boss Kill crimson butterfly burst
		for bf: Dictionary in arena.get(&"_kill_butterflies"):
			var bpos: Vector2 = bf.pos
			var a: float = clampf(1.0 - float(bf.age) / 1.1, 0.0, 1.0)
			draw_rect(Rect2(bpos.round() - Vector2(3, 1), Vector2(3, 2)), Color("#ff4757", a))
			draw_rect(Rect2(bpos.round() + Vector2(1, -2), Vector2(3, 2)), Color("#ffbe76", a))


class _BossBarOverlay extends Control:
	var arena: Node

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if not is_instance_valid(arena):
			return
		var boss_node: BossScript = arena.get(&"boss")
		if not is_instance_valid(boss_node) or not boss_node.is_alive():
			return
		var safe: Rect2 = UiType.safe_rect(get_viewport())
		var font: Font = UiType.font()
		var disp: Font = UiType.display_font()
		var touch_on: bool = bool(arena.get(&"touch_enabled"))
		var bar_w: float = minf(520.0, safe.size.x - (360.0 if touch_on else 120.0))
		var cx: float = safe.get_center().x
		var y: float = safe.end.y - (132.0 if not touch_on else 118.0)
		var plate := Rect2(roundf(cx - bar_w * 0.5 - 16.0), roundf(y - 30.0), bar_w + 32.0, 52.0)
		draw_rect(plate, Color("#110d1ce6"))
		draw_rect(plate, Color("#d49b5c", 0.85), false, 1.5)
		var phase_tag: String = "二阶段 · 血月狂澜" if boss_node.phase >= 2 else "一阶段 · 孤影拔刀"
		var name_str: String = "无妄煞影"
		draw_string(disp, Vector2(plate.position.x + 16.0, plate.position.y + 20.0), name_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#fff1d6"))
		draw_string(font, Vector2(plate.position.x + 104.0, plate.position.y + 19.0), phase_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ff7680") if boss_node.phase >= 2 else Color("#f0bb78"))
		var hp_str: String = "%d / %d" % [ceili(boss_node.health), ceili(boss_node.maximum_hp)]
		var hw: float = UiType.numeric_font().get_string_size(hp_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(UiType.numeric_font(), Vector2(plate.end.x - 16.0 - hw, plate.position.y + 19.0), hp_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#fff1d6"))
		# HP bar + 50% Blood Moon phase threshold tick
		var hp_box := Rect2(plate.position.x + 16.0, plate.position.y + 26.0, bar_w, 10.0)
		draw_rect(hp_box, Color("#2c1926"))
		var hp_f: float = clampf(boss_node.health / maxf(boss_node.maximum_hp, 1.0), 0.0, 1.0)
		draw_rect(Rect2(hp_box.position, Vector2(roundf(bar_w * hp_f), 10.0)), Color("#c8263b") if boss_node.phase == 1 else Color("#ff2e48"))
		draw_rect(Rect2(hp_box.position, Vector2(roundf(bar_w * hp_f), 3.0)), Color("#ff9c7a"))
		var mid_x: float = hp_box.position.x + bar_w * 0.5
		draw_line(Vector2(mid_x, hp_box.position.y - 2.0), Vector2(mid_x, hp_box.end.y + 2.0), Color("#ffe388"), 2.0)
		# Poise bar right underneath
		var p_box := Rect2(plate.position.x + 16.0, plate.position.y + 40.0, bar_w, 5.0)
		draw_rect(p_box, Color("#1f2233"))
		var p_f: float = clampf(boss_node.poise / Patterns.MAX_POISE, 0.0, 1.0)
		draw_rect(Rect2(p_box.position, Vector2(roundf(bar_w * p_f), 5.0)), Color("#ffd570"))
		# Execute prompt when Boss is kneeling (2.2s guaranteed crit window!)
		if boss_node.is_kneeling():
			var banner: String = "★ 架势崩解 · 必暴处决窗口 (%.1fs) ★" % boss_node.kneel_left
			var bw: float = disp.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string_outline(disp, Vector2(roundf(cx - bw * 0.5), plate.position.y - 8.0), banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 3, Color("#240d18"))
			draw_string(disp, Vector2(roundf(cx - bw * 0.5), plate.position.y - 8.0), banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ffe37e"))
		# Edge direction cue if Boss is far off-screen during wall charge!
		var b_screen: Vector2 = boss_node.get_global_transform_with_canvas().origin
		if boss_node.move == &"wall_charge" and (b_screen.x < safe.position.x + 20.0 or b_screen.x > safe.end.x - 20.0):
			var ex: float = safe.position.x + 36.0 if b_screen.x < safe.position.x + 20.0 else safe.end.x - 36.0
			var arrow_s: String = "◀ 煞影冲锋" if b_screen.x < safe.position.x + 20.0 else "煞影冲锋 ▶"
			draw_string(disp, Vector2(ex - 42.0, safe.get_center().y), arrow_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#ff4757"))
