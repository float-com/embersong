extends "res://src/world/night_stage.gd"
## Independent 880px Blood Moon Boss Arena for "Wuwang Shadow" (无妄煞影).
## Supports full mid-fight checkpointing & cold reload, dedicated bottom dark-gold
## Boss HP/poise bar, Blood Moon Phase 2 atmospheric transition, flame pillar
## rendering, 0.5s kill slow-mo + reward wall, and clean return to Hub/Title.

signal returned_to_hub
signal returned_to_title
signal settings_requested

const Run = preload("res://src/core/dungeon_run.gd")
const CombatSnapshot = preload("res://src/core/combat_snapshot.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Patterns = preload("res://src/core/boss_patterns.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const PlumFire = preload("res://src/art/plum_fire.gd")
const BossScript = preload("res://src/entities/enemies/boss_wuwang.gd")
const BossArt = preload("res://src/art/boss_art.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const DungeonBuilder = preload("res://src/world/dungeon_builder.gd")
const WispShot = preload("res://src/entities/projectiles/wisp_projectile.gd")
const GadgetShot = preload("res://src/entities/projectiles/gadget_projectile.gd")
const Ranged = preload("res://src/entities/projectiles/ranged_volley.gd")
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

var _standalone_preview: bool = false
var _last_touch_mode: String = ""
var _mode: StringName = &""
var _pending_outcome_saved: bool = false
var _outcome_frozen: bool = false
var _slot_had_checkpoint: bool = false
var _retry_stage: StringName = &""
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
		# Direct standalone launch (e.g. Godot F6 on boss_arena.tscn): STRICTLY READ-ONLY!
		# Never reads/mutates/overwrites player save slots or backups.
		_standalone_preview = true
		run = Run.new()
		run.start(7726, SaveManager.default_meta())
		run.current = run.map.gate_id
		run.visits[run.current] = Run.Visit.new()
		run.enter_boss_arena()
	if not _standalone_preview:
		AchievementService.set_active_slot(save_slot)
		var existing_disk: Dictionary = SaveManager.peek_run(save_slot)
		if run.has_persisted_checkpoint or (not existing_disk.is_empty() and String(existing_disk.get("run_id", "")) == run.run_id):
			_slot_had_checkpoint = true
			run.has_persisted_checkpoint = true
	SettingsManager.ensure_loaded()
	_last_touch_mode = SettingsManager.touch_mode
	touch_enabled = SettingsManager.default_touch_visible()
	var resuming_pending: bool = not run.pending_settlement.is_empty()
	_build_stage()
	_build_arena()
	_spawn_actors(resuming_pending)
	if not resuming_pending:
		_resume_mid_boss_combat()
	_setup_camera()
	_setup_ui()
	_setup_shadows([player, boss])
	GameEvents.screen_shake.connect(_shake)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	if boss.phase >= 2:
		_blood_moon_blend = 1.0
		_apply_blood_moon_tint()
	# Crash-recovery: if resuming a persisted pending victory/defeat checkpoint,
	# NEVER remount attacks/projectiles or revive Boss — settle idempotently immediately!
	if resuming_pending:
		_outcome_frozen = true
		_pending_outcome_saved = true
		boss.set_physics_process(false)
		player.set_physics_process(false)
		boss.pillars.clear()
		HitstopManager.clear()
		InputRouter.clear()
		if run.pending_settlement == "victory":
			boss.health = 0.0
			boss.visible = false
			boss.collision_layer = 0
		_settle.call_deferred(run.pending_settlement == "victory")
		return
	SfxSynth.play_bgm(&"boss_p2" if boss.phase >= 2 else &"boss_p1")
	GameEvents.player_defeated.connect(_on_player_defeated)
	GameEvents.perfect_parry.connect(_on_parry)
	GameEvents.parry_resolved.connect(_on_parry_resolved)
	GameEvents.parry_whiffed.connect(_on_parry_whiffed)
	GameEvents.enemy_killed_detail.connect(_on_enemy_killed_detail)
	GameEvents.seal_detonated.connect(_on_seal_detonated)
	GameEvents.ultimate_cast_detail.connect(_on_ultimate_cast_detail)
	GameEvents.coupon_triggered.connect(_on_coupon_triggered)
	GameEvents.curse_lifted.connect(_on_curse_lifted)
	hud.notice(entry_notice_text())
	if not _standalone_preview:
		checkpoint.call_deferred()


func entry_notice_text() -> String:
	if _standalone_preview:
		return "血月预览模式（独立运行 · 只读不写存档）"
	if is_instance_valid(player) and player.state.guard_slot() >= 0:
		return "无妄煞影 · 连弹三连居合可破防跪地，红印冲锋请跃起或化蝶！"
	return "无妄煞影 · 善用化蝶闪避与重击削韧破防，红印冲锋请跃起或化蝶！"


func controls_hint() -> String:
	if not is_instance_valid(player) or not is_instance_valid(hud):
		return ""
	var has_umbrella: bool = player.state.weapon_slots.has(Weapons.OFF_ID)
	var jump_desc: String = "跳/滑翔" if has_umbrella else "跳跃"
	var r0: String = hud.slot_role_label(0)
	var r1: String = hud.slot_role_label(1)
	if InputRouter.active_device == &"gamepad":
		return "左摇杆 移动   %s %s   %s %s   %s %s   %s 换手   %s 饮药   %s 安神   %s 断点   %s 暂停" % [
			hud._gamepad(&"jump"), jump_desc,
			hud._gamepad(&"attack"), r0,
			hud._gamepad(&"parry"), r1,
			hud._gamepad(&"swap_weapons"),
			hud._gamepad(&"use_flask"),
			hud._gamepad(&"ultimate"),
			hud._gamepad(&"interact"),
			hud._gamepad(&"pause"),
		]
	if touch_enabled:
		return "左摇杆移动   %s   %s   %s   右上角暂停可保存退出" % [jump_desc,r0,r1]
	return "A D 移动   空格 %s   J %s   K %s   X 换手   R 饮药   Q 安神   F 断点   Esc 暂停" % [jump_desc, r0, r1]


func is_standalone_preview() -> bool:
	return _standalone_preview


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
	# The blood moon turns the actors red. Light the companion's own mask
	# independently so its eyes, bow and Q costume stay readable in both phases.
	var spirit_light := DirectionalLight2D.new()
	spirit_light.name = "SpiritLight"
	spirit_light.range_item_cull_mask = 2
	spirit_light.color = Color("#e2f3ff")
	spirit_light.energy = 0.87
	spirit_light.height = 0.9
	spirit_light.rotation = -0.44
	add_child(spirit_light)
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
	# Extra masonry below the usual crop when the two actors take opposite edges.
	var base := Polygon2D.new()
	base.polygon = PackedVector2Array([Vector2(0,320),Vector2(880,320),Vector2(880,408),Vector2(0,408)])
	base.vertex_colors = PackedColorArray([Color("#161321"),Color("#161321"),Color("#02030b"),Color("#02030b")])
	_terrain.add_child(base)
	_solid(Rect2i(0, -160, 16, 460), &"wall", Layers.WORLD)
	_solid(Rect2i(Patterns.ARENA_WIDTH - 16, -160, 16, 460), &"wall", Layers.WORLD)
	_solid(Rect2i(0, -104, Patterns.ARENA_WIDTH, 16), &"", Layers.WORLD)
	# Two flanking walkable one-way platforms (safe high ground & drop-through!)
	for plat: Rect2i in [Patterns.LEFT_PLATFORM, Patterns.RIGHT_PLATFORM]:
		_solid(plat, &"platform", Layers.ONEWAY, true)
		_picture(_terrain, Props.bracket(), Vector2(plat.position))
		_picture(_terrain, Props.bracket(), Vector2(plat.end.x - 25, plat.position.y), true)
	# Dedicated blood-moon sky backdrop (behind ruined gate & actors) + pillars behind the warning hand
	_backdrop_vfx = _BackdropVfx.new()
	_backdrop_vfx.set(&"arena", self)
	_backdrop_vfx.z_index = -14
	add_child(_backdrop_vfx)
	_pillar_vfx = _ArenaVfx.new()
	_pillar_vfx.set(&"arena", self)
	_pillar_vfx.z_index = 2
	_pillar_vfx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var lit := CanvasItemMaterial.new()
	lit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_pillar_vfx.material = lit
	add_child(_pillar_vfx)
	for i: int in 26:
		_petals.append(Vector3(float((i * 73) % Patterns.ARENA_WIDTH), float(60 + (i * 41) % 170), float(i % 5)))


func _spawn_actors(resuming_pending: bool = false) -> void:
	player = Player.new()
	player.name = "HuTao"
	player.state = run.state
	player.in_dungeon = true
	player.position = run.position
	player.facing = run.facing
	player.velocity = Vector2.ZERO if resuming_pending else run.velocity
	player._invulnerable_left = run.invulnerable
	player.air_jumps_used = run.air_jumps_used
	add_child(player)
	player._sprite.self_modulate = Color(1.25, 1.19, 1.18)
	_add_light(player, Vector2(-7, -32), Color("#ffdbb0"), 0.42, 68)
	player.snap_companion()
	if not resuming_pending:
		player.player_damaged.connect(_on_player_damaged)

	boss = BossScript.new()
	boss.name = "WuwangShadow"
	boss.hp_scale = MetaUpgrades.heat_hp_scale(run.heat)
	boss.atk_scale = MetaUpgrades.heat_atk_scale(run.heat)
	boss.rng_state = posmod(absi(run.run_seed) + 9173, 2147483645) + 1
	boss.position = Vector2(660.0, float(Patterns.FLOOR_Y))
	add_child(boss)
	if resuming_pending:
		boss.pillars.clear()
		boss.phase = clampi(int(run.boss_snapshot.get("phase", 1)), 1, 2)
		boss.phase2_triggered = boss.phase >= 2
		if run.pending_settlement == "victory":
			boss.health = 0.0
			boss.visible = false
			boss.collision_layer = 0
		elif not run.boss_snapshot.is_empty():
			boss.health = float(run.boss_snapshot.get("hp", boss.maximum_hp))
			boss.maximum_hp = float(run.boss_snapshot.get("max_hp", boss.maximum_hp))
	else:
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
			"volley": Ranged.new().resume(data, player, foes_arr)
			"fan": Volley.new().resume(data, player, foes_arr)


# Keep even the widest tablet shot above 2.12x at 720p. The room and
# collision coordinates never change. Grow at once and ease back after a leap.
const MAX_VIEW_H := 339.0
const LANE_PAD := Patterns.PILLAR_WIDTH * .5 + 10.0
const SEAL_EDGE := Patterns.PILLAR_WIDTH * .5 + 4.0
const SAFE_EDGE_PX := 8.0
var _focus_span := Vector2.ZERO
var _view_h := 256.0
var _near_lanes: Array[Dictionary] = []


func _camera_bounds() -> Rect2:
	if not mobile_framing(): return stage_bounds
	var lower := 288.0+maxf(0,_view_h-256)*.20
	return Rect2(0,-552,Patterns.ARENA_WIDTH,lower+552)


func _span_with(span: Vector2, x: float, pad: float) -> Vector2:
	return Vector2(minf(span.x,x-pad),maxf(span.y,x+pad)).clampf(5,Patterns.ARENA_WIDTH-5)


func _framing_height(size: Vector2, instant: bool, delta: float) -> float:
	var here := player.position.x
	var there := boss.position.x if is_instance_valid(boss) else here
	var limit := MAX_VIEW_H * size.x / size.y
	var actors := _span_with(Vector2(here-49,here+49),there,49)
	_near_lanes.clear()
	if is_instance_valid(boss) and not boss.pillars.is_empty():
		_near_lanes.assign(boss.pillars)
		var approach := actors.y-actors.x>limit
		_near_lanes.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			# While the boss is beyond the frame, cover the approach even
			# when the player has just turned to retreat.
			if approach:
				var front_a: bool = (a.x-here)*(there-here)>=0
				var front_b: bool = (b.x-here)*(there-here)>=0
				if front_a!=front_b: return front_a
			var da := absf(a.x-here)
			var db := absf(b.x-here)
			if is_equal_approx(da,db):
				return absf(a.x-there)<absf(b.x-there)
			return da<db)
		if _near_lanes.size()>3: _near_lanes.resize(3)
	var full := actors
	for p: Dictionary in _near_lanes:
		full = _span_with(full,p.x,LANE_PAD)
	_focus_span = full
	if full.y-full.x>limit:
		# Never sacrifice a nearby raised weapon to fit a distant fire lane.
		# In the outer refuge, even player to third seal can exceed 480px.
		_focus_span = Vector2(here-24,here+24).clampf(5,Patterns.ARENA_WIDTH-5)
		if absf(there-here)<=200:
			_focus_span = _span_with(_focus_span,there,32)
		# At the cap, use the actual projected seal and screen margin.
		# The usual extra breathing room can cost a whole lane at a tight fit.
		var tight_pad := SEAL_EDGE + (SAFE_EDGE_PX + .125) * MAX_VIEW_H / size.y
		for p: Dictionary in _near_lanes:
			var next := _span_with(_focus_span,p.x,tight_pad)
			if next.y-next.x<=limit: _focus_span = next
		var with_boss := _span_with(_focus_span,there,32)
		if with_boss.y-with_boss.x<=limit: _focus_span = with_boss
	var width := maxf(384.0,full.y-full.x)
	var target := clampf(width*size.y/size.x,256.0,MAX_VIEW_H)
	_view_h = target if instant or _view_h<target else lerpf(_view_h,target,1.0-exp(-delta*3.0))
	return _view_h


func _frame_targets(center: Vector2, half_view: Vector2) -> Vector2:
	if is_instance_valid(boss):
		var lo := _focus_span.y-half_view.x
		var hi := _focus_span.x+half_view.x
		# At an exact fit the projection can round lo a fraction above hi.
		center.x = clampf(lerpf(center.x,boss.position.x,.16),lo,hi) if lo<hi else (lo+hi)*.5
		if boss.position.y < player.position.y and absf(boss.position.x-center.x)<half_view.x:
			center.y = minf(center.y,boss.position.y+half_view.y-93.0)
	return center


func boss_edge(safe: Rect2) -> int:
	if not is_instance_valid(boss) or not boss.is_alive(): return 0
	var pose := boss.get_global_transform_with_canvas()
	var x := pose.origin.x
	if boss.move == &"teleport_backstab" and boss.move_stage == 0:
		x = (boss.get_canvas_transform()*Vector2(boss._teleport_target_x,Patterns.FLOOR_Y)).x
	var margin := 24.0*pose.x.length()
	if x<safe.position.x+margin: return -1
	if x>safe.end.x-margin: return 1
	return 0


func edge_pillars(safe: Rect2) -> Array[Dictionary]:
	var missing: Array[Dictionary] = []
	if not mobile_framing() or boss.pillars.is_empty(): return missing
	var view := get_canvas_transform()
	var margin := SEAL_EDGE*view.x.length()+SAFE_EDGE_PX
	for p: Dictionary in _near_lanes:
		var sx := (view*Vector2(p.x,Patterns.FLOOR_Y)).x
		if sx<safe.position.x+margin or sx>safe.end.x-margin:
			missing.append(p)
	return missing


func _setup_camera() -> void:
	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_top = -552
	camera.limit_right = Patterns.ARENA_WIDTH
	# Extra bottom margin lifts the FLOOR_Y=240 combat lane well above the bottom ability dock!
	camera.limit_bottom = 408
	add_child(camera)
	camera.make_current()
	_update_camera(0.0, true)
	camera.force_update_scroll()


func boss_bar_rect() -> Rect2:
	if is_instance_valid(_boss_hud) and _boss_hud.has_method(&"bar_rect"):
		return _boss_hud.call(&"bar_rect") as Rect2
	return Rect2()


func _setup_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 5
	add_child(ui_layer)
	hud = Hud.new()
	hud.player = player
	hud.custom_header = "血月终战 · 无妄煞影"
	hud.custom_subline = "%s   ·   %s" % [MetaUpgrades.HEAT_NAMES[run.heat], Outfits.get_outfit(run.state.outfit_id).display_name]
	hud.controls_hint_provider = controls_hint
	hud.back_label = "暂停"
	hud.hide_training_hints = true
	hud.back_requested.connect(pause_boss)
	ui_layer.add_child(hud)
	_boss_hud = _BossBarOverlay.new()
	_boss_hud.set(&"arena", self)
	ui_layer.add_child(_boss_hud)
	touch = Touch.new()
	touch.set_context(&"boss")
	touch.player = player
	touch.boss = boss
	ui_layer.add_child(touch)
	_show_touch(touch_enabled)

	var modal_layer := CanvasLayer.new()
	modal_layer.layer = 25
	add_child(modal_layer)
	menu = Menu.new()
	modal_layer.add_child(menu)
	menu.chosen.connect(_on_menu_choice)


func _on_settings_changed() -> void:
	# Only reset live touch overlay when the user actually changed touch_mode in Settings!
	# Pressing B (combat_bubbles) or adjusting volume must NEVER wipe an active F9 preview.
	if SettingsManager.touch_mode != _last_touch_mode:
		_last_touch_mode = SettingsManager.touch_mode
		if is_instance_valid(touch) and is_instance_valid(hud):
			_show_touch(SettingsManager.default_touch_visible())


func _show_touch(enabled: bool) -> void:
	touch_enabled = enabled
	touch.set_overlay(enabled)
	hud.set_touch_shown(enabled)


func _apply_blood_moon_tint() -> void:
	if _ambient != null:
		_ambient.color = Color("#463956").lerp(Color("#4e3142"), _blood_moon_blend)
	if _moon_light != null:
		_moon_light.color = Color("#a8c2f0").lerp(Color("#f58682"), _blood_moon_blend)
		_moon_light.energy = lerpf(0.52, 0.72, _blood_moon_blend)
	_sky._panorama.self_modulate = Color("#c89fa8").lerp(Color("#d77b84"), _blood_moon_blend)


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
	if ended or _outcome_frozen or _kill_timer >= 0.0 or not run.pending_settlement.is_empty():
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
		if _standalone_preview:
			hud.notice("独立预览模式只读，不写入存档槽")
		else:
			var cp_err: Error = checkpoint()
			if cp_err == OK:
				hud.notice("Boss 战断点已保存")
			elif cp_err == ERR_ALREADY_IN_USE:
				hud.notice("存档槽 %d 已被另一局占用，未覆盖原槽存档" % save_slot)
			else:
				hud.notice("断点保存失败，请检查存储空间")


func capture() -> void:
	run.stage = "boss_arena"
	run.position = player.position
	run.velocity = player.velocity
	run.facing = player.facing
	run.invulnerable = player._invulnerable_left
	run.air_jumps_used = player.air_jumps_used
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
		elif child is Ranged:
			shots.append((child as Ranged).snapshot(foes_arr))
		elif child is Volley:
			shots.append((child as Volley).snapshot(foes_arr))
	run.combat = {"hero": player.snapshot(foes_arr), "shots": shots}


func _capture_terminal_state() -> void:
	run.stage = "boss_arena"
	run.position = Vector2(
		clampf(player.position.x, 16.0, float(Patterns.ARENA_WIDTH - 16)),
		clampf(player.position.y, -200.0, float(Patterns.FLOOR_Y))
	)
	run.velocity = Vector2.ZERO
	run.facing = 1.0 if player.facing >= 0.0 else -1.0
	run.invulnerable = maxf(0.0, player._invulnerable_left)
	run.air_jumps_used = player.air_jumps_used
	run.boss_parry_breaks = boss._parry_break_count
	var b_snap: Dictionary = boss.snapshot()
	b_snap["pillars"] = []
	b_snap["velocity"] = [0.0, 0.0]
	if run.pending_settlement == "victory":
		b_snap["hp"] = 0.0
	run.boss_snapshot = b_snap
	run.combat = CombatSnapshot.terminal_record()


func _freeze_terminal_combat() -> void:
	boss.set_physics_process(false)
	player.set_physics_process(false)
	boss.pillars.clear()
	boss.invuln_left = maxf(boss.invuln_left, 999.0)
	player._invulnerable_left = maxf(player._invulnerable_left, 999.0)
	for child: Node in get_children():
		if child is WispShot or child is GadgetShot or child is Volley:
			child.set_physics_process(false)
	InputRouter.clear()


func checkpoint() -> Error:
	if _standalone_preview or ended or _outcome_frozen or run.state.hp <= 0.0 or run.boss_defeated or not run.pending_settlement.is_empty():
		last_save = ERR_UNAVAILABLE
		return ERR_UNAVAILABLE
	var require_owned: bool = _slot_had_checkpoint or run.has_persisted_checkpoint
	if require_owned:
		var owner_err: Error = SaveManager.verify_run_slot(save_slot, run.run_id, true)
		if owner_err != OK:
			last_save = owner_err
			return owner_err
	capture()
	last_save = SaveManager.save_run(save_slot, run.serialize())
	if last_save == OK:
		_slot_had_checkpoint = true
		run.has_persisted_checkpoint = true
	return last_save


func _save_pending_outcome(recapture: bool = true) -> Error:
	if _standalone_preview:
		_pending_outcome_saved = true
		last_save = OK
		return OK
	if recapture:
		_capture_terminal_state()
	var owner_err: Error = SaveManager.verify_run_slot(save_slot, run.run_id, _slot_had_checkpoint or run.has_persisted_checkpoint)
	if owner_err != OK:
		last_save = owner_err
		return owner_err
	if SaveManager.peek_meta(save_slot).get("settled_run", "") == run.run_id and SaveManager.peek_run(save_slot).is_empty():
		_pending_outcome_saved = true
		last_save = OK
		return OK
	last_save = SaveManager.save_run(save_slot, run.serialize())
	if last_save == OK:
		_slot_had_checkpoint = true
		run.has_persisted_checkpoint = true
		_pending_outcome_saved = true
	return last_save


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready() and not _standalone_preview and not ended and not _outcome_frozen:
		if _kill_timer < 0.0 and run.pending_settlement.is_empty():
			checkpoint()


func pause_boss() -> void:
	if ended or _outcome_frozen or _kill_timer >= 0.0 or not run.pending_settlement.is_empty():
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
	SfxSynth.play_bgm(&"boss_p2", 0.14)
	hud.notice("血月升腾！无妄煞影进入二阶段 · 留意瞬移背刺与红梅火柱")
	if not _standalone_preview:
		checkpoint.call_deferred()


func _on_boss_poise_broken() -> void:
	run.boss_parry_breaks = boss._parry_break_count
	if is_instance_valid(_boss_hud):
		_boss_hud.call(&"shatter")
	hud.notice("架势崩解！2.2 秒必暴窗口，全力输出！")


func _on_boss_killed() -> void:
	# Same-frame kill/death guard: produce strictly ONE terminal outcome.
	if ended or _outcome_frozen or _kill_timer >= 0.0 or not run.pending_settlement.is_empty() or run.state.hp <= 0.0:
		return
	_outcome_frozen = true
	cleared = true
	run.boss_defeated = true
	run.pending_settlement = "victory"
	run.boss_parry_breaks = boss._parry_break_count
	run.count_kill(BossScript.BOSS_KIND)
	# Cancel lingering enemy projectiles, pillars & input bleed immediately!
	boss.pillars.clear()
	for child: Node in get_children():
		if child is WispShot:
			child.set_physics_process(false)
			child.queue_free()
	InputRouter.clear()
	player._invulnerable_left = maxf(player._invulnerable_left, 3.0)
	# Atomically persist terminal pending-victory record BEFORE the 1.15s kill sequence!
	var save_err: Error = _save_pending_outcome(true)
	if save_err != OK:
		_freeze_terminal_combat()
		HitstopManager.clear()
		_kill_timer = -1.0
		touch.set_modal(true)
		if save_err == ERR_ALREADY_IN_USE:
			_present_slot_conflict()
		else:
			_present_terminal_retry(&"pending", true)
		return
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
	if ended or _outcome_frozen or run.boss_defeated or _kill_timer >= 0.0 or not run.pending_settlement.is_empty() or not boss.is_alive():
		return
	_outcome_frozen = true
	cleared = false
	run.pending_settlement = "defeat"
	_freeze_terminal_combat()
	var save_err: Error = _save_pending_outcome(true)
	if save_err != OK:
		HitstopManager.clear()
		touch.set_modal(true)
		if save_err == ERR_ALREADY_IN_USE:
			_present_slot_conflict()
		else:
			_present_terminal_retry(&"pending", false)
		return
	_settle(false)


func _present_terminal_retry(stage: StringName, won: bool) -> void:
	_retry_stage = stage
	cleared = won
	HitstopManager.clear()
	touch.set_modal(true)
	if stage == &"pending":
		_mode = &"retry_pending"
		hud.notice("终局尚未写入，退出可能丢失本次结果")
		menu.present(
			"终局尚未写入",
			"无妄煞影    /    存档 %d" % save_slot,
			"终局尚未写入，退出可能丢失本次结果。\n原断点与本次胜负结果仍保留在内存中，请恢复存储空间后重试写入。",
			[Menu.Option.new("重试写入并结算", "优先补写终局待结算记录，再完成结算", null, Menu.JADE)],
			false,
			false
		)
	elif stage == &"clear":
		_mode = &"retry"
		hud.notice("奖励回执已入账，旧断点清理失败可重试")
		menu.present(
			"旧断点清理未完成",
			"无妄煞影    /    存档 %d" % save_slot,
			"本局奖励与回执已安全写入永久存档（不会重复发奖），但清理旧断点失败。\n请检查存储权限后重试清理断点。",
			[Menu.Option.new("重试清理断点", "不重复发奖，仅补完断点清理", null, Menu.JADE)],
			false,
			false
		)
	else:
		_mode = &"retry"
		hud.notice("永久结算写入失败，待结算记录已保留")
		menu.present(
			"结算未写入",
			"无妄煞影    /    存档 %d" % save_slot,
			"终局待结算记录已保留在磁盘中，永久存档尚未写入。\n请检查存储空间后点击重试结算。",
			[Menu.Option.new("重试结算", "补写永久成长回执并清理断点", null, Menu.JADE)],
			false,
			false
		)


func _present_slot_conflict() -> void:
	_mode = &"slot_conflict"
	_retry_stage = &""
	HitstopManager.clear()
	touch.set_modal(true)
	hud.notice("存档槽 %d 已被另一局占用，原槽存档已完好保留" % save_slot)
	menu.present(
		"存档槽已被其他对局占用",
		"无妄煞影    /    存档 %d" % save_slot,
		"检测到槽位 %d 当前保存着另一局进度（或已变更）。\n为避免覆盖新局主档与备份，已中止本次补写与结算，原槽位存档未做任何修改。" % save_slot,
		[
			Menu.Option.new("返回往生堂前厅", "不改动槽位 %d 现有存档" % save_slot, null, Menu.JADE),
			Menu.Option.new("返回标题", "不改动槽位 %d 现有存档" % save_slot),
		],
		false,
		false
	)


func _on_player_damaged(lost: float, coupon_saved: bool) -> void:
	if lost > 0.0 or coupon_saved:
		run.boss_hit_taken = true
		run.parry_streak = 0


func _on_parry() -> void:
	run.parries += 1


func _unlock_if_slot_owned(id: StringName) -> void:
	run.record_achievement(id)
	if SaveManager.verify_run_slot(save_slot, run.run_id, _slot_had_checkpoint or run.has_persisted_checkpoint) != OK:
		return
	AchievementService.unlock(save_slot, id)


func _on_parry_resolved(payload: Dictionary) -> void:
	if ended or _outcome_frozen or not run.pending_settlement.is_empty():
		return
	var sig: String = "%d:%d" % [int(payload.get("source_id", 0)), Engine.get_physics_frames()]
	if sig == _last_parry_sig:
		return
	_last_parry_sig = sig
	run.parry_streak += 1
	if not _standalone_preview:
		_unlock_if_slot_owned(Achievements.FIRST_PARRY)
		if run.parry_streak >= 5:
			_unlock_if_slot_owned(Achievements.GOLDEN_SHIELD_5)


func _on_parry_whiffed(_payload: Dictionary) -> void:
	run.parry_streak = 0


func _on_coupon_triggered(_payload: Dictionary) -> void:
	run.coupon_window = 10.0


func _on_curse_lifted(_payload: Dictionary) -> void:
	if not ended and not _standalone_preview and run.pending_settlement.is_empty():
		_unlock_if_slot_owned(Achievements.CONQUER_CURSE)


func _on_seal_detonated(payload: Dictionary) -> void:
	if not ended and not _outcome_frozen and not _standalone_preview and run.pending_settlement.is_empty() and int(payload.get("carriers", 0)) >= 1:
		_unlock_if_slot_owned(Achievements.FIRST_SEAL)


func _on_ultimate_cast_detail(payload: Dictionary) -> void:
	if not ended and not _outcome_frozen and not _standalone_preview and run.pending_settlement.is_empty() and float(payload.get("pre_hp_fraction", 1.0)) <= 0.5001 and int(payload.get("unique_hits", 0)) >= 4:
		_unlock_if_slot_owned(Achievements.DESPERATE_SOOTHER)


func _on_enemy_killed_detail(payload: Dictionary) -> void:
	if ended or _standalone_preview:
		return
	if not run.pending_settlement.is_empty() and run.pending_settlement != "victory":
		return
	var pre_hp: float = float(payload.get("pre_hp_fraction", 1.0))
	if bool(payload.get("is_boss", false)) and pre_hp > 0.0 and pre_hp <= 0.15 + 0.000001:
		_unlock_if_slot_owned(Achievements.EDGE_OF_DEATH)
	if run.coupon_window > 0.0:
		_unlock_if_slot_owned(Achievements.HALF_OFF_COFFIN)
		run.coupon_window = 0.0


func _settle(won: bool) -> void:
	if ended:
		return
	SfxSynth.play_bgm(&"title_hub")
	if not _standalone_preview and not _pending_outcome_saved:
		var pend_err: Error = _save_pending_outcome(false)
		if pend_err == ERR_ALREADY_IN_USE:
			_present_slot_conflict()
			return
		if pend_err != OK:
			_present_terminal_retry(&"pending", won)
			return
	cleared = won
	_mode = &"result"
	_retry_stage = &""
	HitstopManager.clear()
	touch.set_modal(true)
	var note: String = "血月散尽，一盏红灯送煞影入往生！" if won else "血月未退，回前厅淬火整备，再来斩它！"
	var lore := PackedStringArray()
	for id: String in run.poems:
		lore.append("《" + DungeonBuilder.POEM_TITLES[StringName(id)] + "》")
	var lore_text: String = "  ".join(lore) if not lore.is_empty() else "未拾碑文"
	if _standalone_preview:
		ended = true
		var preview_bill: Dictionary = MetaUpgrades.settlement_bill(
			run.expedition_version, run.base_crystals(), run.elite_crystals, run.bonus_crystals,
			won, run.boss_defeated, run.heat, run.state.coins, run.starting_coins_granted, run.retained_fraction, 0
		)
		var preview_summary: Dictionary = {
			"run_id": run.run_id, "cleared": won, "boss_defeated": run.boss_defeated,
			"no_hit_boss": won and run.boss_defeated and not run.boss_hit_taken,
			"parry_breaks": run.boss_parry_breaks, "rating": run.rating() if won else "B",
			"title": MetaUpgrades.boss_title(won, run.boss_defeated, not run.boss_hit_taken, run.boss_parry_breaks, run.rating()),
			"bill": preview_bill, "new_achievements": [], "new_outfits": [], "unlocked_heat": -1,
		}
		menu.show_m3b_report(run, won, "独立预览模式（只读，未写入存档） · " + note, lore_text, preview_summary)
		return
	last_save = SaveManager.settle(save_slot, run, won)
	if last_save == ERR_ALREADY_IN_USE:
		_present_slot_conflict()
		return
	if last_save != OK:
		var meta_now: Dictionary = SaveManager.peek_meta(save_slot)
		var receipt_written: bool = String(meta_now.get("settled_run", "")) == run.run_id and not run.run_id.is_empty()
		_present_terminal_retry(&"clear" if receipt_written else &"meta", won)
		return
	ended = true
	menu.show_m3b_report(run, won, note, lore_text, SaveManager.last_settlement_result)


func _on_menu_choice(index: int) -> void:
	if index < 0:
		if not ended and not _outcome_frozen and _mode not in [&"retry", &"retry_pending", &"slot_conflict", &"result"]:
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
				if _standalone_preview:
					ended = true
					menu.dismiss()
					HitstopManager.clear()
					returned_to_hub.emit()
				else:
					var own_err: Error = SaveManager.verify_run_slot(save_slot, run.run_id, _slot_had_checkpoint or run.has_persisted_checkpoint)
					if own_err != OK:
						last_save = own_err
						_present_slot_conflict()
						return
					last_save = SaveManager.clear_run(save_slot)
					if last_save != OK:
						_mode = &"pause"
						menu.present("清除断点失败", "槽位 %d" % save_slot, "原断点仍完好保留，请检查存储权限后重试。", [Menu.Option.new("返回战斗")])
					else:
						ended = true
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
		&"slot_conflict":
			ended = true
			menu.dismiss()
			HitstopManager.clear()
			if index == 0:
				returned_to_hub.emit()
			else:
				returned_to_title.emit()
		&"retry_pending":
			var retry_err: Error = _save_pending_outcome(false)
			if retry_err == OK:
				_settle(cleared)
			elif retry_err == ERR_ALREADY_IN_USE:
				_present_slot_conflict()
			else:
				_present_terminal_retry(&"pending", cleared)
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
			draw_rect(Rect2(0.0, -552.0, float(Patterns.ARENA_WIDTH), 792.0), Color("#66152c", 0.16 * blend))
		for pt: Vector3 in arena.get(&"_petals"):
			var x: float = fposmod(pt.x + clk * (14.0 + pt.z * 3.0), float(Patterns.ARENA_WIDTH))
			var y: float = fposmod(pt.y + clk * (11.0 + pt.z * 2.0), float(Patterns.FLOOR_Y))
			draw_rect(Rect2(Vector2(x, y).round(), Vector2(3, 2)), Color("#ff6278", 0.45 + 0.42 * blend))


class _ArenaVfx extends Node2D:
	var arena: Node
	var _warm := 0

	func _process(_delta: float) -> void:
		PlumFire.frame(_warm)
		_warm += 1
		if _warm >= PlumFire.COUNT:
			set_process(false)

	func _draw() -> void:
		if not is_instance_valid(arena):
			return
		var boss_node: BossScript = arena.get(&"boss")
		var clk: float = float(arena.get(&"_clock"))
		if is_instance_valid(boss_node):
			PlumFire.paint(self,boss_node.pillars,clk)
		# Boss Kill crimson butterfly burst
		for bf: Dictionary in arena.get(&"_kill_butterflies"):
			var bpos: Vector2 = bf.pos
			var a: float = clampf(1.0 - float(bf.age) / 1.1, 0.0, 1.0)
			draw_rect(Rect2(bpos.round() - Vector2(3, 1), Vector2(3, 2)), Color("#ff4757", a))
			draw_rect(Rect2(bpos.round() + Vector2(1, -2), Vector2(3, 2)), Color("#ffbe76", a))


class _BossBarOverlay extends Control:
	var arena: Node
	var _impact_left: float = 0.0
	const BREAK_FLASH := 0.34
	const GOLD := Color("#f3bd71")
	const PALE := Color("#fff1d4")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func shatter() -> void:
		_impact_left = BREAK_FLASH
		queue_redraw()

	func _process(delta: float) -> void:
		if _impact_left > 0.0:
			_impact_left = maxf(0.0, _impact_left - delta / maxf(Engine.time_scale, 0.001))

	func bar_rect() -> Rect2:
		var safe := UiType.safe_rect(get_viewport())
		# Ultimate orb extends to x=24+374+38. Leave space for its border,
		# the pause button and the variable width of the stage title.
		var left := safe.position.x + 446
		var right := safe.end.x - 374
		if is_instance_valid(arena) and is_instance_valid(arena.hud):
			right = minf(right, arena.hud._back_box().position.x - 14)
		var span := right - left
		if span >= 294:
			var w := minf(464, span)
			var x := clampf(safe.get_center().x - w * 0.5, left, right - w)
			return Rect2(roundf(x), roundf(safe.position.y + 10), floorf(w), 68)
		# Very narrow safe areas reserve row two below the portrait and notice.
		var width := minf(420, safe.size.x - 20)
		return Rect2(roundf(safe.get_center().x - width * 0.5), roundf(safe.position.y + 138), width, 68)

	func _diamond(p: Vector2, r: float, c: Color) -> void:
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)
		]), c)

	func _plate(box: Rect2, blood: bool, flash: float) -> void:
		var accent := Color("#ab2843") if blood else Color("#b58960")
		accent = accent.lerp(GOLD, flash)
		var a := box.position
		var b := box.end
		var mid := box.get_center()
		var path := PackedVector2Array([
			Vector2(a.x + 15, a.y), Vector2(b.x - 15, a.y), Vector2(b.x, a.y + 15),
			Vector2(b.x, b.y - 15), Vector2(b.x - 15, b.y), Vector2(a.x + 15, b.y),
			Vector2(a.x, b.y - 15), Vector2(a.x, a.y + 15), Vector2(a.x + 15, a.y)
		])
		draw_colored_polygon(path, Color("#270f1cef") if blood else Color("#100f1def"))
		draw_polyline(path, accent, 1.25, true)
		for d: int in [-1, 1]:
			var p := Vector2(a.x if d < 0 else b.x, mid.y)
			_diamond(p, 4.0, GOLD)
			_diamond(p, 2.0, Color("#bd2640") if blood else Color("#375167"))
			var y := a.y + 3 if d < 0 else b.y - 3
			draw_line(Vector2(a.x + 20, y), Vector2(b.x - 20, y), Color(accent, 0.45))
			if blood:
				# Mirrored traveling highlights on the blood moon filigree.
				var t: float = fposmod(arena._clock * 0.56, 1.0)
				var start := a.x + 20 if d < 0 else b.x - 20
				for j: int in 26:
					var f := fposmod(t - j * 0.009, 1.0)
					var x := start - d * f * (box.size.x - 40)
					var tint := Color("#ff394b").lerp(Color("#ffb887"), 1.0 - j / 26.0)
					draw_rect(Rect2(roundf(x) - 2, y - 1, 4, 2), Color(tint, 1.0 - j / 26.0))
		if flash > 0:
			draw_colored_polygon(path, Color(GOLD, 0.26 * flash))
			draw_polyline(path, Color(PALE, flash), 2.0)

	func _draw() -> void:
		if not is_instance_valid(arena):
			return
		var boss: BossScript = arena.boss
		if not is_instance_valid(boss) or not boss.is_alive():
			return
		var safe := UiType.safe_rect(get_viewport())
		var font := UiType.font()
		var disp := UiType.display_font()
		var digits := UiType.numeric_font()
		var blood := boss.phase >= 2
		var broken := boss.is_kneeling()
		var plate := bar_rect()
		var flash := _impact_left / BREAK_FLASH
		var shake := flash * clampf(SettingsManager.shake_scale, 0.0, 1.0)
		# Keep the entire effect within the reported bounds, even at peak shake.
		var box := plate.grow_individual(-8, -3, -8, -3)
		box.position += Vector2(sin(flash * 30) * 3.0, cos(flash * 42) * 2.0).round() * shake
		box.position = box.position.round()
		_plate(box, blood, flash)
		var at := box.position + Vector2(15, 0)
		var width := box.size.x - 30
		var narrow := width < 320
		var phase_label := "血月狂澜" if blood else "孤影拔刀"
		if not narrow:
			phase_label = ("二阶段 · " if blood else "一阶段 · ") + phase_label
		var hp := "%d / %d" % [ceili(boss.health), ceili(boss.maximum_hp)]
		var number_w := digits.get_string_size(hp, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(disp, at + Vector2(0, 21), "无妄煞影", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PALE)
		draw_string(font, at + Vector2(82, 20), phase_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ff898a") if blood else Color("#a1ecf9"))
		draw_string(digits, at + Vector2(width - number_w, 20), hp, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PALE)
		var bar := Rect2(at + Vector2(0, 27), Vector2(width, 10))
		var fraction := clampf(boss.health / maxf(1, boss.maximum_hp), 0.0, 1.0)
		var fill := roundf(width * fraction)
		draw_rect(bar.grow(1), Color("#795048"))
		draw_rect(bar, Color("#392030"))
		draw_rect(Rect2(bar.position, Vector2(fill, 10)), Color("#8c172f"))
		draw_rect(Rect2(bar.position, Vector2(fill, 7)), Color("#ff2843") if blood else Color("#cf3547"))
		draw_rect(Rect2(bar.position, Vector2(fill, 2)), Color("#ffae8a"))
		var half := bar.position + Vector2(roundf(width * 0.5), 0)
		draw_line(half, half + Vector2(0, 10), PALE, 2.0)
		_diamond(half - Vector2(0, 1), 3.0, GOLD)
		_diamond(half + Vector2(0, 11), 3.0, GOLD)
		var label := "架势"
		if broken:
			label = "破防 · 必暴 %.1fs" % boss.kneel_left
		var offset := ceilf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 8
		draw_string(font, at + Vector2(0, 54), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PALE if broken else GOLD)
		var poise := Rect2(at + Vector2(offset, 46), Vector2(width - offset, 6))
		var ratio := clampf(boss.poise / Patterns.MAX_POISE, 0.0, 1.0)
		draw_rect(poise.grow(1), Color("#755448"))
		draw_rect(poise, Color("#312536"))
		var length := roundf(poise.size.x * ratio)
		draw_rect(Rect2(poise.position, Vector2(length, 6)), Color("#d5934c"))
		draw_rect(Rect2(poise.position, Vector2(length, 3)), Color("#ffdc82"))
		if flash > 0:
			draw_rect(poise.grow(1), Color("#fff5a3", flash))
		_edge_tells(safe,boss)

	func _edge_tells(safe: Rect2, boss: BossScript) -> void:
		var side: int = arena.boss_edge(safe)
		var y := roundf(safe.position.y+safe.size.y*.365)
		if side:
			var label := "煞影"
			var tint := GOLD
			if boss.move==&"wall_charge" and boss.move_stage<2:
				label = "冲锋"
				tint = Color("#ff5260")
			elif boss.parry_warning():
				label = "背刺" if boss.move==&"teleport_backstab" else "居合·"+["一","二","三"][clampi(boss.move_stage,0,2)]
				tint = Color("#91faff")
			elif boss.move==&"teleport_backstab" and boss.move_stage==0:
				label = "移形"
			_marker(safe,y,side,label,tint)
		# Report only the cropped member(s) of the nearest group, never
		# relocate an actual seal or imply damage inside the safe refuge.
		var canvas := boss.get_canvas_transform()
		for p: Dictionary in arena.edge_pillars(safe):
			var lane_side := -1 if (canvas*Vector2(p.x,0)).x<safe.get_center().x else 1
			var elapsed := float(p.age)-float(p.delay)
			var lit := elapsed>=float(p.warn)
			y += 32
			var label := "地火" if lit else "火柱 %.1f"%(ceilf((float(p.warn)-elapsed)*10)*.1)
			_marker(safe,y,lane_side,label,Color("#ff6a52") if lit else Color("#ffbf78"))

	func _marker(safe: Rect2,y: float,side: int,label: String,tint: Color) -> void:
		var font := UiType.font()
		var w := ceilf(font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)
		var tip := Vector2(safe.position.x+8 if side<0 else safe.end.x-8,y)
		var dir := Vector2(side,0)
		var a := tip-dir*14
		var b := tip-dir*(w+26)
		var dy := Vector2(0,14)
		var path := PackedVector2Array([tip,a-dy,b-dy,b+dy,a+dy,tip])
		draw_colored_polygon(path,Color("#0e101eeb"))
		draw_polyline(path,Color(tint,.8),1.5,true)
		draw_colored_polygon(PackedVector2Array([tip-dir*4,a-Vector2(0,7),a+Vector2(0,7)]),tint)
		var start := Vector2(minf(a.x,b.x)+6,y+6)
		draw_string(font,start,label,HORIZONTAL_ALIGNMENT_LEFT,-1,17,tint)
