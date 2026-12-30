extends Node
## Session coordinator. The persistent Run owns room progress and hero data,
## the current scene owns physics, and menus only submit explicit choices.

const Run = preload("res://src/core/dungeon_run.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Stage = preload("res://src/world/dungeon_room.gd")
const RoomScene = preload("res://src/world/dungeon_room.tscn")
const Hud = preload("res://src/ui/dungeon_hud.gd")
const Touch = preload("res://src/ui/touch_controls.gd")
const Menu = preload("res://src/ui/field_menu.gd")
const Gear = preload("res://src/art/armory_art.gd")
const Effect = preload("res://src/art/combat_effect.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const BiomeArt = preload("res://src/art/biome_art.gd")
const Charms = preload("res://src/art/relic_art.gd")
const Decor = preload("res://src/art/dungeon_art.gd")
const POEMS: Dictionary[StringName, String] = {
	&"moon_ferry": "月亮掉进渡头湾，捞来捞去缺一弯。\n谁把小船拴树上？原来竹影也贪玩。",
	&"bamboo_guest": "竹节空空住了谁？半夜敲门问几回。\n小鬼探头说借宿，还把秋风当棉被。",
	&"sea_lights": "借盏海灯送客归，东飘西荡不肯飞。\n原来灯下藏张纸，写着明年等我回。"
}
const POEM_TITLES: Dictionary[StringName, String] = {
	&"moon_ferry": "捞月", &"bamboo_guest": "借宿", &"sea_lights": "归灯"
}

signal returned_to_title
var run: Run
var save_slot: int = 1
var level: Stage
var hud: Hud
var menu: Menu
var touch_enabled: bool = OS.has_feature("mobile")
var ended: bool = false
var cleared: bool = false
var last_save: Error = OK
var _mode: StringName
var _selected: Stage.Point
var _offer: StringName
var _rank: int = 0
var _affix: StringName = &""
var _synergies: Array[StringName] = []
var _scroll_schools: Array[int] = []
var _stock: Array[StringName] = []
var _cost: int
var _transitioning: bool = false


func _ready() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	if run == null:
		run = Run.new()
		run.start(randi(), SaveManager.load_meta(save_slot))
	var overlay := CanvasLayer.new()
	overlay.layer = 25
	add_child(overlay)
	menu = Menu.new()
	overlay.add_child(menu)
	menu.chosen.connect(_choice)
	_enter()
	GameEvents.player_defeated.connect(_defeat)
	GameEvents.perfect_parry.connect(_parry)


func _enter() -> void:
	HitstopManager.clear()
	InputRouter.clear()
	if is_instance_valid(level):
		level.free()
	level = RoomScene.instantiate() as Stage
	level.run = run
	add_child(level)
	level.reward_received.connect(_reward)
	level.enemy_fallen.connect(_enemy_fallen)
	level.wave_changed.connect(_wave)
	level.pickups_settled.connect(_after_pickup)
	level.passage_opened.connect(_passage)
	var layer := CanvasLayer.new()
	layer.layer = 5
	level.add_child(layer)
	hud = Hud.new()
	hud.run = run
	hud.level = level
	hud.player = level.player
	level.hud = hud
	layer.add_child(hud)
	level.touch = Touch.new()
	level.touch.player = level.player
	layer.add_child(level.touch)
	_show_touch(touch_enabled)
	match run.room().kind:
		Gen.AMBUSH:
			if level.locked():
				hud.notice("伏兵现身，清除守卫后开门")
		Gen.ELITE:
			if level.enemies_left() > 0:
				hud.notice("赤面石魁    红砸化蝶穿背    金扫开伞破韧")
		Gen.SHAFT, Gen.PAGODA_TOWER:
			hud.notice("跳上悬灯木栈，从高处的门离开")
		Gen.SECRET: hud.notice("发现海灯密室")
		Gen.BAMBOO_HALL:
			if run.map.rooms[run.current].spawns.size() > 0:
				hud.notice("跳过地刺    ·    化蝶穿盾    ·    先斩术士")
		Gen.BOSS_GATE:
			if run.map.layout >= Gen.M3A:
				hud.notice("金门应约而开，穿过朱门结算本局")
		Gen.START: hud.notice("靠近宝匣和石门，按互动键查看")
	_transitioning = false


func _show_touch(enabled: bool) -> void:
	touch_enabled = enabled
	level.touch.set_overlay(enabled)
	hud.set_touch_shown(enabled)


func _physics_process(delta: float) -> void:
	if _transitioning or ended:
		return
	run.elapsed += delta
	if InputRouter.consume(&"toggle_touch"):
		_show_touch(not touch_enabled)
	if InputRouter.consume(&"toggle_bubbles"):
		hud.toggle_bubbles()
	if InputRouter.consume(&"pause"):
		pause_run()
	elif InputRouter.consume(&"map"):
		_prepare(&"map")
		menu.atlas(run)
	elif InputRouter.consume(&"interact"):
		interact()


func _prepare(mode: StringName) -> void:
	_mode = mode
	level.touch.set_modal(true)


func _resume() -> void:
	_mode = &""
	_selected = null
	menu.dismiss()
	level.touch.set_modal(false)


func checkpoint() -> Error:
	if ended or run.state.hp <= 0.0:
		return ERR_UNAVAILABLE
	level.capture()
	last_save = SaveManager.save_run(save_slot, run.serialize())
	if last_save != OK:
		hud.notice("保存失败，暂停后可重试")
	return last_save


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready() and not ended and not _transitioning:
		checkpoint()


func _passage() -> void:
	hud.notice("墙后传来了灯铃声……")
	checkpoint.call_deferred()


func _parry() -> void:
	run.parries += 1


func _reward(coins: int, crystals: int, elite: bool) -> void:
	hud.loot(coins, crystals, elite)


func _after_pickup() -> void:
	checkpoint.call_deferred()


func _wave(number: int) -> void:
	hud.notice("伏魂阵    第 %d / %d 波" % [number,level.room.waves.size()])


func _enemy_fallen(elite: bool) -> void:
	if elite:
		hud.notice("赤面石魁倒下了，石魁宝匣已掉落")
	if level.room.kind == Gen.AMBUSH and not level.locked():
		hud.notice("封印已解，石门开启")
		SfxSynth.play(&"gate")
	if elite or level.enemies_left() == 0:
		checkpoint.call_deferred()


func interact() -> bool:
	if ended or _transitioning or menu.visible or run.state.hp <= 0.0:
		return false
	var point := level.nearest()
	if point == null:
		hud.notice("靠近宝箱、石碑或房门再互动")
		return false
	if point.type == &"arch":
		if level.locked():
			hud.notice("下一波即将降临" if run.visit().wave_left > 0 else "伏魂阵尚有 %d 名守卫" % level.enemies_left())
			return false
		_transitioning = true
		_cross.call_deferred(point.dest)
		return true
	_selected = point
	match point.type:
		&"weapon", &"spoils", &"gadget", &"cache", &"cursed_cache":
			_offer_item(point.item, 0, point.rank, point.affix, point.synergies)
		&"vault_speed", &"vault_chain":
			return _vault(point)
		&"shop": _shop()
		&"reforge": _reforge_modal()
		&"scroll", &"scroll_dual": _scroll_modal(point)
		&"altar": _altar()
		&"curse":
			_prepare(&"curse")
			menu.present("诅咒宝箱","忌火龛    /    封存的契约",
				"获得 90 魂币与 7 幽冥魂晶，同时唤醒五名守卫。\n击杀 5 名敌人前，任何一次受伤都会致命。",
				[Menu.Option.new("接受诅咒","开箱",Decor.prop(&"coin"),Menu.RED), Menu.Option.new("暂不打开")])
		&"heal":
			if run.state.hp >= run.state.max_hp:
				hud.notice("生命已满，灯火可以留待归途")
				return false
			var healing: float = run.state.heal(run.state.max_hp * 0.35)
			run.state.rally = minf(run.state.rally,run.state.max_hp-run.state.hp)
			GameEvents.damage_number.emit(level.player.combat_center(),healing,&"heal")
			_claim(point.key)
		&"poem": _poem(point.item)
		&"finish":
			_prepare(&"finish")
			menu.present("无妄关","无妄坡    /    终点","穿过关门将结算本局，尚有岔路可回头探索。",[
				Menu.Option.new("穿门结算","%d 魂晶" % run.state.crystals, Decor.prop(&"crystal")),
				Menu.Option.new("再逛逛")])
	return true


func _vault(point: Stage.Point) -> bool:
	var swift: bool = point.type == &"vault_speed"
	if (swift and not run.speed_open()) or (not swift and not run.chain_open()):
		hud.notice("疾行门已封，需在 5 分钟内首次抵达" if swift else "赤蝶门尚缺 %d 连杀无伤" % (25-run.state.best_streak))
		return false
	if String(point.type) not in run.visit().taken:
		if not swift:
			_altar(true)
			return true
		if not run.grant_vault(point.type):
			return false
		_vault_received(15)
	_offer_item(point.item,0,point.rank,point.affix,point.synergies)
	return true


func _vault_received(amount: int) -> void:
	hud.loot(0,amount,false)
	level.refresh_points()
	SfxSynth.play(&"streak")
	checkpoint()


func _cross(destination: String) -> void:
	level.capture()
	if ended or not run.travel(destination):
		_transitioning = false
		return
	_selected = null
	_enter()
	checkpoint()
	SfxSynth.play(&"gate")


func pause_run() -> void:
	_prepare(&"pause")
	var summary: String = "%s   ·   已探 %d 间   ·   击杀 %d   ·   %02d:%02d" % [
		Gen.NAMES[run.room().kind], run.visits.size(), run.kills, int(run.elapsed)/60, int(run.elapsed)%60]
	var relics: PackedStringArray = []
	for id: StringName in run.state.relics:
		relics.append("%s · %s" % [Relics.NAMES[id], Relics.DETAILS[id]])
	if not relics.is_empty():
		summary += "\n" + "\n".join(relics)
	menu.present("夜行小憩", "无妄坡    /    存档 %d" % save_slot, summary, [
		Menu.Option.new("继续闯关","返回 " + Gen.NAMES[run.room().kind]),
		Menu.Option.new("查看舆图","已探 %d 间" % run.visits.size()),
		Menu.Option.new("保存并返回标题","槽位 %d" % save_slot, null, Menu.JADE)
	])


func _shop() -> void:
	_prepare(&"shop")
	_stock = Gen.shop_stock(_selected.item)
	var rows: Array[Menu.Option] = []
	for id: StringName in _stock:
		var weapon := Weapons.get_weapon(id)
		var price: int = _price(id)
		var owned: bool = run.state.weapon_slots.has(id) or run.state.gadget_slots.has(id)
		var sold: bool = "sold_" + String(id) in run.visit().taken
		var detail: String = "已售" if sold else ("已装备" if owned else "%d 魂币" % price)
		var label: String = weapon.display_name if weapon != null else Gadgets.NAMES[id]
		rows.append(Menu.Option.new(label,detail,Gear.icon(id),Gear.COLORS[id],not sold and not owned))
	menu.present("往生行商","夜行市    /    持有 %d 魂币" % run.state.coins, "先比一比兵器，选定槽位后才付钱。",rows)


func _price(id: StringName) -> int:
	return _selected.price if id == _selected.item else (18 if Weapons.get_weapon(id) != null else 15)


func _weapon_stats(id: StringName) -> String:
	var weapon := Weapons.get_weapon(id)
	if weapon.guard != null:
		return "招架 11 帧    反弹 2.5 倍"
	return "%d 段   %.2f 秒   射程 %d" % [weapon.attack_count,weapon.combo_seconds(),roundi(weapon.max_reach())]


func _scroll_modal(point: Stage.Point) -> void:
	_prepare(&"scroll")
	_scroll_schools.clear()
	if point.type == &"scroll_dual":
		var parts: PackedStringArray = String(point.item).split("_")
		for p: String in parts:
			if p.is_valid_int():
				var s: int = clampi(p.to_int(), 0, Synergy.SCHOOL_COUNT - 1)
				if not _scroll_schools.has(s):
					_scroll_schools.append(s)
	if _scroll_schools.is_empty():
		_scroll_schools = [Synergy.CRIMSON, Synergy.NETHER, Synergy.WANGSHENG]
	var rows: Array[Menu.Option] = []
	for school: int in _scroll_schools:
		var lv: int = run.state.scrolls[school]
		var now_pct: int = roundi(Synergy.scroll_multiplier(lv) * 100.0)
		var next_pct: int = roundi(Synergy.scroll_multiplier(lv + 1) * 100.0)
		var hp_gain: int = roundi(Synergy.hp_gain(school, lv + 1))
		var info: String = "%s   %d → %d 级\n对应流派伤害 %d%% → %d%%\n最大生命 +%d 并回复等量生命" % [
			Synergy.SCHOOL_SUBTITLES[school], lv, lv + 1, now_pct, next_pct, hp_gain
		]
		rows.append(Menu.Option.new(
			Synergy.SCHOOL_NAMES[school] + "卷轴", info,
			BiomeArt.school_icon(school), Synergy.SCHOOL_COLORS[school], true
		))
	var heading: String = "双色卷轴" if point.type == &"scroll_dual" else "威力卷轴"
	var sub: String = "流派强化    /    当前 赤炎 %d · 幽冥 %d · 往生 %d" % [run.state.scrolls[0], run.state.scrolls[1], run.state.scrolls[2]]
	menu.present(heading, sub, "专精一系将按 1.15 倍指数放大流派伤害，兼修则稳步抬高生命上限。", rows, true)


func _reforge_modal() -> void:
	_prepare(&"reforge")
	var price: int = run.state.reforge_price()
	var rows: Array[Menu.Option] = []
	for slot: int in 2:
		var id: StringName = run.state.weapon_slots[slot]
		var weapon := Weapons.get_weapon(id)
		var can_roll: bool = run.state.can_reforge_weapon(slot)
		var cur: String = Synergy.describe_list(run.state.weapon_synergy_list(slot))
		var scope: String = " · 招架/反弹" if id == Weapons.OFF_ID else ""
		var detail: String = "%s%s   %d 币" % [cur if not cur.is_empty() else "尚无联动词缀", scope, price]
		rows.append(Menu.Option.new(weapon.display_name, detail, Gear.icon(id), Gear.COLORS[id], can_roll))
	for slot: int in 2:
		var id: StringName = run.state.gadget_slots[slot]
		var can_roll: bool = run.state.can_reforge_gadget(slot)
		var cur: String = Synergy.describe_list(run.state.gadget_synergy_list(slot))
		var detail: String = "%s   %d 币" % [cur if not cur.is_empty() else "尚无联动词缀", price]
		rows.append(Menu.Option.new(Gadgets.SHORT[id], detail, Gear.icon(id), Gear.COLORS[id], can_roll))
	menu.present(
		"词缀重铸炉",
		"夜行市    /    持有 %d 魂币    /    本次 %d 魂币" % [run.state.coins, price],
		"重铸合法联动词缀（按兵器/奇术触发方式匹配）。纸伞：" + Synergy.UMBRELLA_RULE_HINT + "。",
		rows
	)


func _offer_item(id: StringName, cost: int, rank: int = 0, affix: StringName = &"", synergies: Array[StringName] = []) -> void:
	_prepare(&"offer")
	_offer = id
	_rank = rank
	_affix = affix
	_synergies = synergies.duplicate()
	_cost = cost
	var weapon := Weapons.get_weapon(id)
	var is_gear: bool = weapon != null
	var slots: Array[StringName] = run.state.weapon_slots if is_gear else run.state.gadget_slots
	var rows: Array[Menu.Option] = []
	var any_available: bool = false
	for i: int in 2:
		var available: bool = run.state.coins >= cost and (run.state.can_equip(i,id,rank,affix,_synergies) if is_gear else run.state.can_equip_gadget(i,id,_synergies))
		any_available = any_available or available
		var old: StringName = slots[i]
		var name: String = Weapons.get_weapon(old).display_name if is_gear else Gadgets.NAMES[old]
		var first: String = _weapon_stats(old) if is_gear else "冷却 %.1f 秒" % run.state.cooldown(i)
		if is_gear and run.state.weapon_ranks[i] > 0:
			name += "  +%d" % run.state.weapon_ranks[i]
			first += "\n" + Weapons.MOD_NAMES[run.state.weapon_mods[i]] + "   ·   " + Weapons.MOD_RULES[run.state.weapon_mods[i]]
		var old_syn: String = Synergy.describe_list(run.state.weapon_synergy_list(i) if is_gear else run.state.gadget_synergy_list(i))
		if not old_syn.is_empty():
			first += "\n联动：" + old_syn
		var action: String = ("替换槽 %d 词缀" % (i + 1)) if (not is_gear and old == id) else ("装入槽 %d" % (i + 1))
		if not available:
			if run.state.coins < cost:
				action = "魂币不足"
			elif is_gear and rank > 0 and slots[1 - i] == id:
				action = "同名兵器只能在原槽升级"
			elif not is_gear and slots[1 - i] == id:
				action = "同名奇术已在另一槽"
			elif old == id:
				action = "配置完全相同"
			else:
				action = "已经携带"
		elif old == Weapons.OFF_ID:
			action += "   ·   失去招架与滑翔"
		rows.append(Menu.Option.new(name,first+"\n"+action,Gear.icon(old),Gear.COLORS[old],available))
	var detail: String = Gadgets.DETAILS.get(id,"")
	var title: String = Gadgets.NAMES.get(id,"")
	var school_tag: String = _school_tag(Synergy.weapon_schools(id) if is_gear else Synergy.gadget_schools(id))
	var context: String = "%s    /    冷却 %.1f 秒" % [school_tag, Gadgets.COOLDOWNS.get(id,0.0)]
	if is_gear:
		title = weapon.display_name
		detail = weapon.description + "\n" + weapon.critical_rule
		if id == Weapons.OFF_ID:
			detail += "\n联动词缀规则：" + Synergy.UMBRELLA_RULE_HINT
		context = "%s    /    %s" % [school_tag, _weapon_stats(id)]
		if rank > 0:
			title += "   " + Weapons.QUALITY[rank]
			context = "%s    /    攻击 +%d%%    /    %s" % [
				school_tag, roundi((Weapons.POWER[rank]-1)*100), Weapons.MOD_NAMES[affix]]
			if _selected and _selected.type in [&"vault_speed",&"vault_chain"]:
				detail = ("疾行宝库    ·    满血补给与 15 魂晶已领取" if _selected.type == &"vault_speed"
					else "无伤赤蝶    ·    遗物与 20 魂晶已领取") + "\n" + weapon.critical_rule
	var syn_text: String = Synergy.describe_list(_synergies)
	if not syn_text.is_empty():
		detail += "\n联动词缀：" + syn_text
	if cost > 0:
		context += "    /    %d 魂币" % cost
	menu.present(title, context, detail, rows, true, true, Gear.icon(id))
	if any_available and is_gear and not weapon.effect.is_empty() and DisplayServer.get_name() != "headless":
		_warm_offer(weapon)


func _school_tag(schools: Array[int]) -> String:
	var tags: PackedStringArray = []
	for s: int in schools:
		tags.append(Synergy.SCHOOL_NAMES[s])
	return "·".join(tags) if not tags.is_empty() else "通用"


func _warm_offer(weapon: Weapons.Weapon) -> void:
	# Opening poses first, one raster per menu frame. A quick confirmation
	# can leave immediately. Unseen frames still render on demand.
	var count: int = 1 if weapon.id == Weapons.FAN else weapon.attack_count
	for frame: int in Effect.STRIKE_FRAMES:
		for enhanced: bool in [false,true]:
			for i: int in count:
				await get_tree().process_frame
				if _mode != &"offer" or weapon.id != _offer:
					return
				var length := Gear.arc_reach(weapon,weapon.attacks[i].reach,enhanced)
				Effect.prepare_arc_frame(Gear.arc_style(weapon,i+1),length,enhanced,frame)


func _altar(bonus: bool = false) -> void:
	_prepare(&"bonus" if bonus else &"altar")
	var rows: Array[Menu.Option] = []
	for id: StringName in level.room.offerings:
		var school: int = Relics.school_of(id)
		var color: Color = [Menu.RED,Menu.JADE,Menu.GOLD][school]
		rows.append(Menu.Option.new(Relics.NAMES[id], Relics.SCHOOLS[school] + "系\n" + Relics.DETAILS[id],Charms.icon(id),color))
	if bonus:
		menu.present("无伤赤蝶门", "无妄关    /    连杀无伤 %d" % run.state.best_streak,
			"选一件遗物，领取 20 魂晶与绝品兵器匣。",rows,true)
		return
	menu.present("三生祭坛", "无妄坡    /    遗物", "取一件随行，余下两件归还山灵。", rows,true)


func _poem(id: StringName) -> void:
	var meta := SaveManager.load_meta(save_slot)
	var message: String = "旧碑重读"
	if not String(id) in meta.discovered_lore:
		meta.discovered_lore.append(String(id))
		message = "碑文已收录" if SaveManager.save_meta(save_slot, meta) == OK else "写入失败，请重读"
	if String(id) not in run.poems:
		run.poems.append(String(id))
		checkpoint()
	_prepare(&"poem")
	menu.present(POEM_TITLES[id], "堂主打油诗    /    %s" % message, POEMS[id],[
		Menu.Option.new("合上碑帖","碑文 %d / 3" % meta.discovered_lore.size())])


func _claim(key: String) -> void:
	run.visit().taken.append(key)
	level.refresh_points()
	SfxSynth.play(&"loot")
	_resume()
	checkpoint()


func _choice(index: int) -> void:
	if index < 0:
		if _mode == &"offer" and _cost > 0:
			_shop()
		elif not ended:
			_resume()
		return
	match _mode:
		&"pause":
			if index == 2:
				if checkpoint() == OK:
					_return()
				else:
					menu.present("存档写入失败","槽位 %d" % save_slot,"本局仍在，请检查存储空间后再试。",[Menu.Option.new("返回游戏")])
			elif index == 1:
				_mode = &"map"
				menu.atlas(run)
			else:
				_resume()
		&"finish":
			if index == 0:
				_settle(true)
			else:
				_resume()
		&"shop":
			_offer_item(_stock[index], _price(_stock[index]))
		&"scroll":
			if index < _scroll_schools.size():
				var school: int = _scroll_schools[index]
				var gained: float = run.state.take_scroll(school)
				GameEvents.damage_number.emit(level.player.combat_center(), gained, &"heal")
				hud.notice("%s卷轴 +1   ·   当前 %d 级（%.0f%% 伤害）" % [
					Synergy.SCHOOL_NAMES[school], run.state.scrolls[school], Synergy.scroll_multiplier(run.state.scrolls[school]) * 100.0
				])
				run.visit().taken.append(_selected.key)
				level.refresh_points()
				SfxSynth.play(&"scroll")
				_resume()
				checkpoint()
		&"reforge":
			var reforged: bool = run.state.reforge_weapon(index) if index < 2 else run.state.reforge_gadget(index - 2)
			if reforged:
				SfxSynth.play(&"reforge")
				var rolled: String = Synergy.describe_list(run.state.weapon_synergy_list(index) if index < 2 else run.state.gadget_synergy_list(index - 2))
				hud.notice("重铸完成   ·   " + rolled)
				checkpoint()
				_reforge_modal()
		&"offer":
			if run.state.coins < _cost:
				return
			var success: bool = run.state.equip_gadget(index,_offer,_synergies) if _offer in Gadgets.ALL else run.state.equip_weapon(index,_offer,_rank,_affix,_synergies)
			if success:
				run.state.coins -= _cost
				if _offer not in Gadgets.ALL:
					level.player.refresh_equipment()
				_claim("sold_" + String(_offer) if _cost > 0 else _selected.key)
		&"bonus":
			if index < level.room.offerings.size() and run.grant_vault(&"vault_chain",level.room.offerings[index]):
				_vault_received(20)
				_offer_item(_selected.item,0,_selected.rank,_selected.affix,_selected.synergies)
		&"altar":
			var id: StringName = level.room.offerings[index]
			if run.state.take_relic(id):
				hud.notice("获得%s   ·   %s" % [Relics.NAMES[id],Relics.DETAILS[id]])
				_claim(_selected.key)
		&"curse":
			if index == 0:
				run.state.open_curse()
				var key: String = _selected.key
				run.visit().taken.append(key)
				level.wake_wardens()
				level.refresh_points()
				_resume()
				SfxSynth.play(&"seal")
				checkpoint()
			else:
				_resume()
		&"result": _return()
		&"retry": _settle(cleared)
		_: _resume()


func _defeat() -> void:
	if not ended:
		_settle(false)


func _settle(won: bool) -> void:
	ended = true
	cleared = won
	_prepare(&"result")
	last_save = SaveManager.settle(save_slot,run,won)
	if last_save != OK:
		_mode = &"retry"
		menu.present("结算未写入","无妄坡","本局仍保留，请检查存档目录后重试。",[Menu.Option.new("重试结算")],false,false)
		return
	var note: String = "一盏灯送一程，今夜的山路走完啦。" if won else "夜路还长。歇一歇，下次再来！"
	if not won and run.state.curse > 0:
		note = "诅咒未解，一击断魂。"
	if run.map.layout >= Gen.M3A:
		var lore := PackedStringArray()
		for id: String in run.poems:
			lore.append("《" + POEM_TITLES[StringName(id)] + "》")
		menu.show_report(run,won,note,"  ".join(lore) if not lore.is_empty() else "未拾碑文")
		return
	var report: String = "已探 %d 间    击杀 %d    魂币 %d    用时 %02d:%02d" % [
		run.visits.size(),run.kills,run.state.coins,int(run.elapsed)/60,int(run.elapsed)%60]
	menu.present("无妄关已至" if won else "灯火暂歇","无妄坡    /    结算",note+"\n"+report,[
		Menu.Option.new("返回标题","幽冥魂晶  +%d" % run.state.crystals,Decor.prop(&"crystal"),Menu.JADE)
	],false,false)


func _return() -> void:
	menu.dismiss()
	HitstopManager.clear()
	returned_to_title.emit()
