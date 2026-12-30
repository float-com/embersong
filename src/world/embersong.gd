extends Node
## One active world at a time. Choosing practice never replaces a dungeon save.

const Title = preload("res://src/ui/title_screen.gd")
const Menu = preload("res://src/ui/field_menu.gd")
const Generator = preload("res://src/core/dungeon_generator.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Dungeon = preload("res://src/world/dungeon_builder.gd")
const Training = preload("res://src/world/training_courtyard.gd")
const Courtyard = preload("res://src/world/training_courtyard.tscn")

var title: Title
var menu: Menu
var dungeon: Dungeon
var practice: Training
var layout_version: int = Generator.CURRENT
var fixed_seed: String = ""
var _dialog: StringName = &""
var _pending_action: int = -1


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


func _select(index: int) -> void:
	if not title.visible or menu.visible:
		return
	if index in [0,1] and SaveManager.has_newer_save(title.slot):
		_problem("本槽位含有新版存档，已保持只读保护，请切换槽位或使用新版游戏。")
		return
	if index in [0,1] and SaveManager.has_unreadable_save(title.slot):
		_pending_action = index
		_corrupted_dialog()
		return
	match index:
		0:
			if not title.can_continue():
				return
			if title.data.get("mode") == Run.MODE:
				var run := Run.new()
				if run.restore(title.data):
					_play(run)
				else:
					_problem("读取失败，已保留原断点。")
			else:
				_practice()
		1:
			if title.data.is_empty():
				_start()
			else:
				_dialog = &"overwrite"
				menu.present("重新启程？", "无妄坡    /    存档 %d" % title.slot,
					"本槽位的断点将被替换，未结算的魂晶会丢失。\n永久装束、魂晶和碑文都会保留。", [
						Menu.Option.new("保留断点"),
						Menu.Option.new("新开一局","替换当前断点",null,Menu.RED)])
		2: _practice()
		3: title.reload_slot(1 + title.slot % 3)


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
	menu.present("未能启程","存档 %d" % title.slot,message,[Menu.Option.new("返回标题")])


func _start() -> void:
	var run := Run.new()
	run.start(randi() if fixed_seed.is_empty() else fixed_seed.to_int(), title.meta, layout_version)
	if not run.map.valid() or SaveManager.save_run(title.slot,run.serialize()) != OK:
		_problem("无法写入新断点，请检查存储空间和存档版本。")
		return
	_play(run)


func _leave_title() -> void:
	title.hide()
	title.set_process(false)
	InputRouter.clear()
	HitstopManager.clear()


func _play(run: Run) -> void:
	_leave_title()
	dungeon = Dungeon.new()
	dungeon.save_slot = title.slot
	dungeon.run = run
	dungeon.returned_to_title.connect(_home, CONNECT_DEFERRED)
	add_child(dungeon)


func _practice() -> void:
	_leave_title()
	practice = Courtyard.instantiate() as Training
	practice.save_slot = title.slot
	add_child(practice)
	practice.hud.back_requested.connect(_pause_practice)


func _input(event: InputEvent) -> void:
	if practice == null or event.is_echo() or not event.is_pressed():
		return
	# Start is still the M1 reset button in practice.
	if (event is InputEventKey and event.is_action_pressed(&"pause")) or (
			event is InputEventJoypadButton and event.is_action_pressed(&"map")):
		get_viewport().set_input_as_handled()
		_pause_practice()


func _pause_practice() -> void:
	_dialog = &"practice"
	practice.touch.set_modal(true)
	var hint := "按 F 可保存练功断点，返回时保留上次保存的进度。"
	if not title.data.is_empty() and title.data.get("room_id") != Training.ROOM:
		hint = "已为你保留闯关断点，可在标题页继续。"
	menu.present("练功庭院","无妄坡    /    存档 %d" % title.slot,hint,[
		Menu.Option.new("继续练功"), Menu.Option.new("返回标题")])


func _respond(index: int) -> void:
	menu.dismiss()
	match _dialog:
		&"overwrite":
			if index == 1:
				_start()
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
						_start()
				else:
					_problem("无法清理损坏文件，原文件已保留。")
		&"keep_run":
			if index == 0:
				_select(0)
		&"practice":
			if index == 1:
				_home.call_deferred()
			else:
				practice.touch.set_modal(false)


func _home() -> void:
	if practice != null:
		practice.free()
	if dungeon != null:
		dungeon.free()
	HitstopManager.clear()
	InputRouter.clear()
	title.reload_slot(title.slot)
	title.set_process(true)
	title.show()
	title._process(0.0)
