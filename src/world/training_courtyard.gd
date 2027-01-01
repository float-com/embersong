extends "res://src/world/night_stage.gd"

const CombatEffect = preload("res://src/art/combat_effect.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")

const ROOM: String = "training_courtyard"
const COURT_WIDTH: float = 832.0
const START: Vector2 = Vector2(179, 239)
const PLATFORM_RECTS: Array[Rect2i] = [
	Rect2i(80, 176, 112, 16), Rect2i(272, 160, 112, 16),
	Rect2i(512, 160, 112, 16), Rect2i(672, 144, 96, 16)
]

@export_range(1, 3, 1) var save_slot: int = 1

var dummy: Enemy
var sentinel: Enemy
var wisp: Enemy

var _checkpoint: Dictionary
var _meta: Dictionary
var _elapsed: float = 0.0
var _last_touch_mode: String = ""


func _ready() -> void:
	if get_tree().current_scene == self:
		for argument: String in OS.get_cmdline_user_args():
			if argument.begins_with("--slot="):
				var number: String = argument.trim_prefix("--slot=")
				if number not in ["1", "2", "3"]:
					printerr("Embersong requires --slot=1, --slot=2 or --slot=3.")
					set_process(false)
					set_physics_process(false)
					get_tree().quit(2)
					return
				save_slot = number.to_int()
	_build_stage()
	_build_courtyard()
	player = Player.new()
	player.name = "HuTao"
	player.position = START
	add_child(player)
	dummy = _spawn_enemy("PracticeDummy", Enemy.DUMMY, Vector2(232, 239))
	sentinel = _spawn_enemy("NightSentinel", Enemy.GUARD, Vector2(370, 239))
	wisp = _spawn_enemy("HollowLantern", Enemy.LANTERN, Vector2(664, 104))
	_setup_shadows([player, dummy, sentinel, wisp])
	camera = Camera2D.new()
	camera.name = "CourtyardCamera"
	camera.zoom = Vector2(2.5, 2.5)
	camera.position = Vector2(260, 155)
	add_child(camera)
	camera.make_current()
	_meta = SaveManager.load_meta(save_slot)
	player.set_outfit(StringName(_meta.get("equipped_outfit", String(Outfits.DEFAULT_ID))))
	_checkpoint = SaveManager.playable_run(save_slot)
	_restore_checkpoint()
	_update_camera(0.0, true)
	camera.force_update_scroll()
	SettingsManager.ensure_loaded()
	var interface: CanvasLayer = CanvasLayer.new()
	interface.name = "PlayerInterface"
	interface.layer = 5
	add_child(interface)
	hud = Hud.new()
	hud.player = player
	hud.dummy = dummy
	interface.add_child(hud)
	touch = Touch.new()
	touch.set_context(&"training")
	touch.player = player
	interface.add_child(touch)
	_last_touch_mode = SettingsManager.touch_mode
	var init_touch: bool = SettingsManager.default_touch_visible()
	touch.set_overlay(init_touch)
	hud.set_touch_shown(init_touch)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	if save_slot != 1:
		hud.notice("练功存档 · 槽位 %d" % save_slot)
	elif init_touch:
		hud.notice("连点三次跳上高台 · 亮弧表示剩余空跳")
	GameEvents.screen_shake.connect(_shake)
	GameEvents.perfect_parry.connect(_record_parry)
	GameEvents.enemy_defeated.connect(_record_kill)
	GameEvents.player_defeated.connect(_clear_training_run)


func _on_settings_changed() -> void:
	if SettingsManager.touch_mode != _last_touch_mode:
		_last_touch_mode = SettingsManager.touch_mode
		if is_instance_valid(touch) and is_instance_valid(hud):
			var desired: bool = SettingsManager.default_touch_visible()
			touch.set_overlay(desired)
			hud.set_touch_shown(desired)


func _process(delta: float) -> void:
	super._process(delta)
	_elapsed += delta


func _physics_process(_delta: float) -> void:
	if InputRouter.consume(&"reset_training"):
		reset_training()
	if InputRouter.consume(&"low_hp_training"):
		player.set_health_fraction(0.45)
	if InputRouter.consume(&"charge_training"):
		player.fill_ultimate()
	if InputRouter.consume(&"cycle_outfit"):
		cycle_outfit()
	if InputRouter.consume(&"toggle_touch"):
		var next_touch: bool = not touch.overlay_visible()
		touch.set_overlay(next_touch)
		hud.set_touch_shown(next_touch)
	if InputRouter.consume(&"toggle_bubbles"):
		hud.toggle_bubbles()
	if InputRouter.consume(&"interact"):
		save_checkpoint()
	_place_shadows()


func reset_training() -> void:
	InputRouter.discard_combat_inputs()
	for effect: Node in get_tree().get_nodes_in_group(&"training_transients"):
		effect.set_physics_process(false)
		effect.queue_free()
	HitstopManager.clear()
	_shake_left = 0.0
	player.reset_training_state()
	for target: Enemy in [dummy, sentinel, wisp]:
		target.reset_training_state()
	hud.reset_feedback()
	_update_camera(0, true)


func cycle_outfit() -> void:
	_meta = SaveManager.load_meta(save_slot)
	var next_outfit: StringName = Outfits.cycle(player.state.outfit_id, _meta.get("unlocked_outfits", []))
	player.set_outfit(next_outfit)
	CombatEffect.new().play(self, player.combat_center(), &"change", player.facing, Outfits.get_outfit(next_outfit).particle_color)
	_meta["equipped_outfit"] = String(next_outfit)
	var result: Error = SaveManager.save_meta(save_slot, _meta)
	if result == ERR_FILE_UNRECOGNIZED:
		hud.notice("本槽位存档受保护，本次仅临时试穿")
	elif result != OK:
		hud.notice("装束存档写入失败")
	SfxSynth.play(&"outfit")


func save_checkpoint() -> Error:
	if player.state.hp <= 0.0:
		return ERR_UNAVAILABLE
	if SaveManager.has_newer_save(save_slot) or SaveManager.has_unreadable_save(save_slot):
		hud.notice("本槽位已有受保护存档，未写入练功断点")
		return ERR_FILE_UNRECOGNIZED
	if not _checkpoint.is_empty() and _checkpoint.get("room_id", "") != ROOM:
		if SaveManager.playable_run(save_slot).is_empty():
			_checkpoint.clear()
		else:
			hud.notice("保留其他房间的断点")
			return ERR_ALREADY_IN_USE
	var run: Dictionary = SaveManager.default_run() if _checkpoint.is_empty() else _checkpoint.duplicate(true)
	run["room_id"] = ROOM
	run["explored_rooms"] = [ROOM]
	run["hp"] = player.state.hp
	run["elapsed_seconds"] = _elapsed
	run["weapons"] = [String(player.state.weapon_slots[0]), String(player.state.weapon_slots[1])]
	run["room_map"] = {
		"x": player.position.x,
		"y": player.position.y,
		"energy": player.state.energy
	}
	var result: Error = SaveManager.save_run(save_slot, run)
	if result == OK:
		_checkpoint = run
	if hud != null:
		hud.notice("练功断点已记录" if result == OK else "断点写入失败")
	return result


func _clear_training_run() -> void:
	if _checkpoint.get("room_id", "") == ROOM:
		if SaveManager.is_slot_protected(save_slot):
			hud.notice("本槽位存档受保护，未清除原文件")
			return
		if SaveManager.clear_run(save_slot) == OK:
			_checkpoint.clear()
		else:
			hud.notice("无法清除本次练功断点")


func _restore_checkpoint() -> void:
	if _checkpoint.get("room_id", "") != ROOM or float(_checkpoint.get("hp", 0.0)) <= 0.0:
		return
	var room_map: Dictionary = _checkpoint.get("room_map", {})
	var saved_x: Variant = room_map.get("x", START.x)
	var saved_y: Variant = room_map.get("y", START.y)
	var saved_energy: Variant = room_map.get("energy", 0.0)
	if (saved_x is float or saved_x is int) and (saved_y is float or saved_y is int):
		player.position = Vector2(clampf(float(saved_x), 27.0, COURT_WIDTH - 27.0), clampf(float(saved_y), -5.0, 239.0))
	if saved_energy is float or saved_energy is int:
		player.state.gain_energy(float(saved_energy))
	player.state.weapon_slots = Weapons.restore_slots(_checkpoint["weapons"])
	player.set_health_fraction(float(_checkpoint["hp"]) / player.state.max_hp)
	player.snap_companion()
	_elapsed = float(_checkpoint.get("elapsed_seconds", 0.0))


func _record_parry() -> void:
	if SaveManager.is_slot_protected(save_slot):
		return
	_meta = SaveManager.load_meta(save_slot)
	var counts: Dictionary = _meta["lifetime_stats"]
	counts["perfect_parries"] = int(counts.get("perfect_parries", 0)) + 1
	var achievements: Dictionary = _meta["achievements"]
	var first: bool = not achievements.has("first_parry")
	if first:
		achievements["first_parry"] = {"timestamp": maxf(1.0, Time.get_unix_time_from_system()), "progress": 1}
	var result: Error = SaveManager.save_meta(save_slot, _meta)
	if result != OK:
		hud.notice("弹反记录写入失败")
	else:
		if first:
			GameEvents.achievement_unlocked.emit(&"first_parry")
		AchievementService.check_cumulative(save_slot)


func _record_kill(_id: StringName) -> void:
	if SaveManager.is_slot_protected(save_slot):
		return
	_meta = SaveManager.load_meta(save_slot)
	var counts: Dictionary = _meta["lifetime_stats"]
	counts["kills"] = int(counts.get("kills", 0)) + 1
	if SaveManager.save_meta(save_slot, _meta) != OK:
		hud.notice("击杀记录写入失败")
	else:
		AchievementService.check_cumulative(save_slot)


func _spawn_enemy(enemy_name: String, kind: int, at: Vector2) -> Enemy:
	var enemy: Enemy = Enemy.new()
	enemy.name = enemy_name
	enemy.kind = kind
	enemy.position = at
	add_child(enemy)
	return enemy


func _build_courtyard() -> void:
	# The rail is broken in places so it reads as a backdrop and never as a ledge.
	for x: int in [26, 74, 266, 314, 362, 410, 479, 527, 576, 608, 684, 732, 780]:
		var y: int = 208 if x >= 732 else (224 if x >= 563 and x < 660 else 240)
		var rail: Sprite2D = _picture(_terrain, Props.railing(), Vector2(x, y - 27))
		rail.self_modulate = Color("#ac98b0")
	for at: Vector2 in [Vector2(28, 240), Vector2(428, 240), Vector2(667, 240), Vector2(799, 208)]:
		var inward: float = 1.0 if at.x < 400 else -1.0
		var corner: Vector2 = at - Vector2(9.0 if inward > 0 else 35.0, 96)
		_picture(_terrain, Props.lamp_post(), corner, inward < 0)
		_hang_lantern(at + Vector2(23 * inward, -78), 7)
	_solid(Rect2i(16, 240, 800, 16), &"stone_edge", Layers.WORLD)
	for row: int in 4:
		for column: int in 52:
			var tile: Sprite2D = _tile(_terrain, &"stone", Vector2(column * 16, 256 + row * 16), (column + row) % 4 == 0)
			var value: float = 0.68 - 0.16 * row
			tile.modulate = Color(value * 0.86, value * 0.96, value)
	_solid(Rect2i(0, 96, 16, 160), &"wall", Layers.WORLD)
	_solid(Rect2i(816, 96, 16, 160), &"wall", Layers.WORLD)
	# Extend the sides past the decorative caps so a wall jump cannot escape.
	_solid(Rect2i(0, -320, 16, 416), &"", Layers.WORLD)
	_solid(Rect2i(816, -320, 16, 416), &"", Layers.WORLD)
	_picture(_terrain, Props.coping(), Vector2(-4, 84))
	_picture(_terrain, Props.coping(), Vector2(812, 84))
	_solid(Rect2i(576, 224, 80, 16), &"stone_edge", Layers.WORLD)
	_solid(Rect2i(720, 208, 96, 16), &"stone_edge", Layers.WORLD)
	_solid(Rect2i(720, 224, 96, 16), &"stone", Layers.WORLD)
	for platform: Rect2i in PLATFORM_RECTS:
		_solid(platform, &"platform", Layers.ONEWAY, true)
		var left: Vector2 = Vector2(platform.position)
		var right: Vector2 = left + Vector2(platform.size.x, 0)
		_picture(_terrain, Props.bracket(), left)
		_picture(_terrain, Props.bracket(), right - Vector2(25, 0), true)
		_picture(_terrain, Props.tassel(), left + Vector2(6, 16))
		if platform.position.x != 80:
			_picture(_terrain, Props.tassel(), right + Vector2(-11, 16))
	for hanger: Vector2 in [Vector2(112, 184), Vector2(345, 168), Vector2(542, 168), Vector2(707, 152)]:
		_hang_lantern(hanger, 5)
	for patch: Vector2 in [Vector2(12, 240), Vector2(51, 240), Vector2(94, 240), Vector2(251, 240), Vector2(349, 240), Vector2(391, 240), Vector2(458, 240), Vector2(498, 240), Vector2(590, 224), Vector2(664, 240), Vector2(734, 208), Vector2(760, 208)]:
		_picture(_terrain, Props.bushes(), patch - Vector2(0, 19), int(patch.x) % 2 == 0)
	_tile(_terrain, &"paper_sign", Vector2(680, 215), true)
	_add_light(_terrain, Vector2(162, 200), Color("#c0cafe"), 0.58, 190)
	_add_light(_terrain, Vector2(535, 207), Color("#68cbbb"), 0.43, 165)
