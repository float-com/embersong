extends Node
## One active world at a time: Title, Wangsheng Hub, Wuwang Dungeon,
## Boss Arena (Wuwang Shadow), or Training Courtyard.
## Choosing practice or browsing Hub never replaces an existing expedition save.

const Title = preload("res://src/ui/title_screen.gd")
const Menu = preload("res://src/ui/field_menu.gd")
const SettingsPanel = preload("res://src/ui/settings_panel.gd")
const SaveSlotMenu = preload("res://src/ui/save_slot_menu.gd")
const AchievementToast = preload("res://src/ui/achievement_toast.gd")
const Generator = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const Dungeon = preload("res://src/world/dungeon_builder.gd")
const HubScript = preload("res://src/world/wangsheng_hub.gd")
const HubScene = preload("res://src/world/wangsheng_hub.tscn")
const BossArenaScript = preload("res://src/world/boss_arena.gd")
const BossArenaScene = preload("res://src/world/boss_arena.tscn")
const Training = preload("res://src/world/training_courtyard.gd")
const Courtyard = preload("res://src/world/training_courtyard.tscn")

var title: Title
var menu: Menu
var settings_panel: SettingsPanel
var save_slots: SaveSlotMenu
var toast_overlay: AchievementToast
var hub: HubScript
var dungeon: Dungeon
var boss_arena: BossArenaScript
var practice: Training

var layout_version: int = Generator.CURRENT
var expedition_version: int = Run.VERSION
var fixed_seed: String = ""

var _dialog: StringName = &""
var _pending_action: int = -1
var _practice_from_hub: bool = false
var _settings_return: StringName = &"title"
var ink := ColorRect.new()
var _fade: Tween


func _ready() -> void:
	var slot: int = 1
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--slot="):
			var value: String = arg.trim_prefix("--slot=")
			if value not in ["1", "2", "3"]:
				printerr("Embersong requires --slot=1, --slot=2 or --slot=3.")
				get_tree().quit(2)
				return
			slot = value.to_int()
		elif arg.begins_with("--seed="):
			fixed_seed = arg.trim_prefix("--seed=")
			if not fixed_seed.is_valid_int() or str(fixed_seed.to_int()) != fixed_seed:
				printerr("Embersong requires a signed 64-bit integer for --seed.")
				get_tree().quit(2)
				return
	var overlay := CanvasLayer.new()
	overlay.layer = 40
	add_child(overlay)
	title = Title.new()
	title.slot = slot
	overlay.add_child(title)
	title.selected.connect(_select)
	menu = Menu.new()
	overlay.add_child(menu)
	menu.chosen.connect(_respond)
	settings_panel = SettingsPanel.new()
	overlay.add_child(settings_panel)
	settings_panel.closed.connect(_on_settings_closed)
	save_slots = SaveSlotMenu.new()
	overlay.add_child(save_slots)
	save_slots.closed.connect(_on_slots_closed)

	var toast_layer := CanvasLayer.new()
	toast_layer.layer = 55
	add_child(toast_layer)
	toast_overlay = AchievementToast.new()
	toast_layer.add_child(toast_overlay)
	var transition := CanvasLayer.new()
	transition.layer = 80
	add_child(transition)
	ink.name = "InkTransition"
	ink.color = Color("#0a0811")
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition.add_child(ink)
	ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ink.hide()
	SfxSynth.play_bgm(&"title_hub")


func _reveal() -> void:
	if _fade:
		_fade.kill()
	ink.modulate.a = 1.0
	ink.show()
	_fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	_fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fade.tween_property(ink,"modulate:a",0.0,0.18)
	_fade.tween_callback(ink.hide)


func _uses_hub_flow() -> bool:
	return expedition_version >= Run.VERSION and layout_version >= Generator.CURRENT


func _select(index: int) -> void:
	if not title.visible or menu.visible or settings_panel.visible or save_slots.visible:
		return
	if index in [0, 1] and SaveManager.has_newer_save(title.slot):
		_problem("本槽位含有新版存档，已保持只读保护，请切换槽位或使用新版游戏。")
		return
	if index in [0, 1] and SaveManager.has_unreadable_save(title.slot):
		_pending_action = index
		_corrupted_dialog()
		return
	match index:
		0:
			if not title.can_continue():
				return
			var live_data: Dictionary = SaveManager.playable_run(title.slot)
			if live_data.is_empty():
				title.reload_slot(title.slot)
				_problem("读取失败，已保留原断点。")
				return
			if live_data.get("mode") == Run.MODE:
				var run := Run.new()
				if run.restore(live_data):
					run.has_persisted_checkpoint = true
					if run.stage == "boss_arena":
						_enter_boss_arena(run)
					else:
						_play(run)
				else:
					_problem("读取失败，已保留原断点。")
			else:
				_practice(false)
		1:
			if title.data.is_empty():
				if _uses_hub_flow():
					_enter_hub()
				else:
					_start(0)
			else:
				_dialog = &"overwrite"
				menu.present("重新启程？", "无妄坡    /    存档 %d" % title.slot,
					"本槽位的断点将被替换，未结算的魂晶会丢失。\n永久装束、魂晶和碑文都会保留。", [
						Menu.Option.new("保留断点"),
						Menu.Option.new("新开一局", "前往前厅重新出发" if _uses_hub_flow() else "替换当前断点", null, Menu.RED)])
		2:
			_practice(false)
		3:
			title.reload_slot(1 + title.slot % 3)
		4:
			# Direct browse of Wangsheng Hub NEVER clears an active run!
			_enter_hub()
		5:
			save_slots.open_for_slot(title.slot)
		6:
			_settings_return = &"title"
			settings_panel.open_panel()


func _corrupted_dialog() -> void:
	_dialog = &"corrupted"
	var keeps_valid_run: bool = (
		SaveManager.has_unreadable_layer(title.slot, SaveManager.META)
		and not SaveManager.has_unreadable_layer(title.slot, SaveManager.RUN)
		and SaveManager.has_run(title.slot)
	)
	if keeps_valid_run:
		menu.present("永久存档不可读", "存档 %d    /    已保留原文件" % title.slot,
			"检测到本槽位永久档损坏，但局内断点仍然完好。\n仅清除损坏的永久档可保留有效断点，原文件目前未被改动。", [
				Menu.Option.new("切换其他存档槽", "切至槽位 %d" % (1 + title.slot % 3), null, Menu.JADE),
				Menu.Option.new("保留原文件返回"),
				Menu.Option.new("仅清除损坏永久档", "保留当前有效断点", null, Menu.RED)
			])
		return
	menu.present("存档文件不可读", "存档 %d    /    已保留原文件" % title.slot,
		"检测到本槽位存在损坏或无法校验的存档，未覆盖任何文件。\n建议先切换其他槽位，或在确认放弃原文件后再清除重开。", [
			Menu.Option.new("切换其他存档槽", "切至槽位 %d" % (1 + title.slot % 3), null, Menu.JADE),
			Menu.Option.new("保留原文件返回"),
			Menu.Option.new("清除损坏文件并新开", "永久删除此槽损坏文件", null, Menu.RED)
		])


func _problem(message: String) -> void:
	_dialog = &"notice"
	menu.present("未能启程", "存档 %d" % title.slot, message, [Menu.Option.new("返回标题")])


func _clear_active_world() -> void:
	toast_overlay.boss_active = false
	if is_instance_valid(practice):
		practice.free()
		practice = null
	if is_instance_valid(dungeon):
		dungeon.free()
		dungeon = null
	if is_instance_valid(boss_arena):
		boss_arena.free()
		boss_arena = null
	if is_instance_valid(hub):
		hub.free()
		hub = null
	HitstopManager.clear()
	InputRouter.clear()


func _leave_title() -> void:
	title.hide()
	_reveal()
	title.set_process(false)
	InputRouter.clear()
	HitstopManager.clear()


func _enter_hub() -> void:
	_clear_active_world()
	_leave_title()
	# Perform one-time legacy cumulative achievement backfill (only provable stats!)
	if not SaveManager.is_slot_protected(title.slot):
		AchievementService.check_cumulative(title.slot, true, true)
	hub = HubScene.instantiate() as HubScript
	hub.save_slot = title.slot
	hub.expedition_requested.connect(_on_hub_depart, CONNECT_DEFERRED)
	hub.training_requested.connect(_on_hub_training, CONNECT_DEFERRED)
	hub.title_requested.connect(_home, CONNECT_DEFERRED)
	hub.settings_requested.connect(_on_hub_settings)
	add_child(hub)
	SfxSynth.play_bgm(&"title_hub")


func _on_hub_depart(heat: int) -> void:
	var meta: Dictionary = SaveManager.load_meta(title.slot)
	var max_heat: int = clampi(int(meta.get("highest_heat", 0)), 0, MetaUpgrades.MAX_HEAT)
	if heat < 0 or heat > max_heat:
		if is_instance_valid(hub):
			hub.hud.notice("该劫数尚未解锁，请先通关 %d 劫" % max_heat)
		return
	if SaveManager.is_slot_protected(title.slot):
		if is_instance_valid(hub):
			hub.hud.notice("受保护槽位无法新开局，请先切换槽位")
		return
	_start(heat)


func _on_hub_training() -> void:
	_practice(true)


func _on_hub_settings() -> void:
	_settings_return = &"hub"
	settings_panel.open_panel()


func _start(heat: int = 0) -> void:
	var meta: Dictionary = SaveManager.load_meta(title.slot)
	var max_heat: int = clampi(int(meta.get("highest_heat", 0)), 0, MetaUpgrades.MAX_HEAT)
	if expedition_version >= Run.VERSION and (heat < 0 or heat > max_heat):
		_problem("所选劫数尚未解锁。")
		return
	var run := Run.new()
	run.start(randi() if fixed_seed.is_empty() else fixed_seed.to_int(), meta, layout_version, heat, expedition_version)
	if not run.map.valid() or SaveManager.save_run(title.slot, run.serialize()) != OK:
		_problem("无法写入新断点，请检查存储空间和存档版本。")
		return
	run.has_persisted_checkpoint = true
	_play(run)


func _play(run: Run) -> void:
	_clear_active_world()
	_leave_title()
	dungeon = Dungeon.new()
	dungeon.save_slot = title.slot
	dungeon.run = run
	dungeon.returned_to_title.connect(_home, CONNECT_DEFERRED)
	dungeon.returned_to_hub.connect(_enter_hub, CONNECT_DEFERRED)
	dungeon.boss_arena_requested.connect(_enter_boss_arena, CONNECT_DEFERRED)
	dungeon.settings_requested.connect(_on_dungeon_settings)
	add_child(dungeon)


func _on_dungeon_settings() -> void:
	_settings_return = &"dungeon"
	settings_panel.open_panel()


func _enter_boss_arena(run: Run) -> void:
	_clear_active_world()
	toast_overlay.boss_active = true
	_leave_title()
	boss_arena = BossArenaScene.instantiate() as BossArenaScript
	boss_arena.save_slot = title.slot
	boss_arena.run = run
	boss_arena.returned_to_hub.connect(_enter_hub, CONNECT_DEFERRED)
	boss_arena.returned_to_title.connect(_home, CONNECT_DEFERRED)
	boss_arena.settings_requested.connect(_on_boss_settings)
	add_child(boss_arena)


func _on_boss_settings() -> void:
	_settings_return = &"boss"
	settings_panel.open_panel()


func _practice(from_hub: bool = false) -> void:
	_practice_from_hub = from_hub
	_clear_active_world()
	_leave_title()
	practice = Courtyard.instantiate() as Training
	practice.save_slot = title.slot
	add_child(practice)
	SfxSynth.play_bgm(&"title_hub")
	practice.hud.back_requested.connect(_pause_practice)


func _input(event: InputEvent) -> void:
	if practice == null or event.is_echo() or not event.is_pressed() or settings_panel.visible:
		return
	if (event is InputEventKey and event.is_action_pressed(&"pause")) or (
			event is InputEventJoypadButton and event.is_action_pressed(&"map")):
		get_viewport().set_input_as_handled()
		_pause_practice()


func _pause_practice() -> void:
	_dialog = &"practice"
	practice.touch.set_modal(true)
	var hint := "按 F 可保存练功断点，返回时保留上次保存的进度。"
	if InputRouter.touch_prompts():
		hint = "轻触「记录」可保存练功断点，返回时保留上次保存的进度。"
	elif InputRouter.active_device == &"gamepad":
		hint = "按下左摇杆可保存练功断点，返回时保留上次保存的进度。"
	var active_run: Dictionary = SaveManager.peek_run(title.slot)
	if SaveManager.is_slot_protected(title.slot):
		hint = "本槽位为受保护存档，练功期间仅临时试穿，不会写入原文件。"
	elif not active_run.is_empty() and active_run.get("room_id") != Training.ROOM:
		hint = "已为你保留闯关断点，练功不会覆盖它。"
	var opts: Array[Menu.Option] = [
		Menu.Option.new("继续练功"),
		Menu.Option.new("返回往生堂前厅" if _practice_from_hub else "返回标题"),
	]
	if _practice_from_hub:
		opts.append(Menu.Option.new("返回标题"))
	menu.present("练功庭院", "无妄坡    /    存档 %d" % title.slot, hint, opts)


func _respond(index: int) -> void:
	menu.dismiss()
	match _dialog:
		&"overwrite":
			if index == 1:
				if _uses_hub_flow():
					_enter_hub()
				else:
					_start(0)
		&"corrupted":
			if index == 0:
				title.reload_slot(1 + title.slot % 3)
			elif index == 2:
				if SaveManager.clear_unreadable_slot(title.slot) == OK:
					title.reload_slot(title.slot)
					if not title.data.is_empty():
						if _pending_action == 1:
							_dialog = &"overwrite"
							menu.present("保留还是替换断点？", "无妄坡    /    存档 %d" % title.slot,
								"已清除损坏的永久档，本槽位仍有完好的局内断点。\n选择保留断点可返回标题继续，新开一局将替换它。", [
									Menu.Option.new("保留有效断点", "返回标题继续", null, Menu.JADE),
									Menu.Option.new("新开一局", "替换当前断点", null, Menu.RED)
								])
						else:
							_dialog = &"keep_run"
							menu.present("已保留有效断点", "无妄坡    /    存档 %d" % title.slot,
								"损坏的永久档已清除，原有局内断点完好保留。\n可以直接继续原断点，或先返回标题。", [
									Menu.Option.new("继续有效断点", "保留当前进度", null, Menu.JADE),
									Menu.Option.new("返回标题")
								])
					else:
						if _uses_hub_flow():
							_enter_hub()
						else:
							_start(0)
				else:
					_problem("无法清理损坏文件，原文件已保留。")
		&"keep_run":
			if index == 0:
				_select(0)
		&"practice":
			if index == 1:
				if _practice_from_hub:
					_enter_hub.call_deferred()
				else:
					_home.call_deferred()
			elif index == 2:
				_home.call_deferred()
			else:
				practice.touch.set_modal(false)


func _on_settings_closed() -> void:
	match _settings_return:
		&"hub":
			if is_instance_valid(hub):
				hub.resume_from_settings()
		&"dungeon":
			if is_instance_valid(dungeon):
				dungeon.resume_from_settings()
		&"boss":
			if is_instance_valid(boss_arena):
				boss_arena.resume_from_settings()
		_:
			if is_instance_valid(title):
				title.queue_redraw()


func _on_slots_closed(chosen_slot: int) -> void:
	title.reload_slot(chosen_slot)


func _home() -> void:
	_clear_active_world()
	_reveal()
	SfxSynth.play_bgm(&"title_hub")
	title.reload_slot(title.slot)
	title.set_process(true)
	title.show()
	title._process(0.0)
