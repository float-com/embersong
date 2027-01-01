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
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Achievements = preload("res://src/core/achievement_catalog.gd")
const MetaUpgrades = preload("res://src/core/meta_upgrades.gd")
const POEMS: Dictionary[StringName, String] = {
	&"moon_ferry": "月亮掉进渡头湾，捞来捞去缺一弯。\n谁把小船拴树上？原来竹影也贪玩。",
	&"bamboo_guest": "竹节空空住了谁？半夜敲门问几回。\n小鬼探头说借宿，还把秋风当棉被。",
	&"sea_lights": "借盏海灯送客归，东飘西荡不肯飞。\n原来灯下藏张纸，写着明年等我回。"
}
const POEM_TITLES: Dictionary[StringName, String] = {
	&"moon_ferry": "捞月", &"bamboo_guest": "借宿", &"sea_lights": "归灯"
}

signal returned_to_title
signal returned_to_hub
signal boss_arena_requested(run: Run)
signal settings_requested
var run: Run
var save_slot: int = 1
var level: Stage
var hud: Hud
var menu: Menu
var touch_enabled: bool = false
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
var _slot_had_checkpoint: bool = false
var _last_parry_sig: String = ""
var _last_touch_mode: String = ""


func _ready() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	SfxSynth.play_bgm(&"wuwang")
	SettingsManager.ensure_loaded()
	_last_touch_mode = SettingsManager.touch_mode
	touch_enabled = SettingsManager.default_touch_visible()
	if run == null:
		run = Run.new()
		run.start(randi(), SaveManager.load_meta(save_slot))
	AchievementService.set_active_slot(save_slot)
	var existing_disk: Dictionary = SaveManager.peek_run(save_slot)
	if run.has_persisted_checkpoint or (not existing_disk.is_empty() and String(existing_disk.get("run_id", "")) == run.run_id):
		_slot_had_checkpoint = true
		run.has_persisted_checkpoint = true
	var overlay := CanvasLayer.new()
	overlay.layer = 25
	add_child(overlay)
	menu = Menu.new()
	overlay.add_child(menu)
	menu.chosen.connect(_choice)
	_enter()
	GameEvents.player_defeated.connect(_defeat)
	GameEvents.perfect_parry.connect(_parry)
	GameEvents.parry_resolved.connect(_on_parry_resolved)
	GameEvents.parry_whiffed.connect(_on_parry_whiffed)
	GameEvents.enemy_killed_detail.connect(_on_enemy_killed_detail)
	GameEvents.seal_detonated.connect(_on_seal_detonated)
	GameEvents.ultimate_cast_detail.connect(_on_ultimate_cast_detail)
	GameEvents.wall_slam_triggered.connect(_on_wall_slam_triggered)
	GameEvents.coupon_triggered.connect(_on_coupon_triggered)
	GameEvents.curse_lifted.connect(_on_curse_lifted)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	if run.expedition_version >= 3 and run.state.weapon_slots.has(Weapons.MAIN_ID):
		_unlock_if_slot_owned(Achievements.FIRST_HOMA)


func _on_settings_changed() -> void:
	if SettingsManager.touch_mode != _last_touch_mode:
		_last_touch_mode = SettingsManager.touch_mode
		if is_instance_valid(level) and is_instance_valid(level.touch) and is_instance_valid(hud):
			_show_touch(SettingsManager.default_touch_visible())


func _enter(stick: Touch.Stick = null) -> void:
	HitstopManager.clear()
	if is_instance_valid(level):
		level.free()
	InputRouter.clear()
	level = RoomScene.instantiate() as Stage
	level.run = run
	add_child(level)
	level.reward_received.connect(_reward)
	level.enemy_fallen.connect(_enemy_fallen)
	level.wave_changed.connect(_wave)
	level.pickups_settled.connect(_after_pickup)
	level.passage_opened.connect(_passage)
	level.player.player_damaged.connect(_on_player_damaged)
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
	level.touch.set_context(&"dungeon")
	level.touch.player = level.player
	layer.add_child(level.touch)
	_show_touch(touch_enabled)
	level.touch.continue_stick(stick)
	match run.room().kind:
		Gen.AMBUSH:
			if level.locked():
				hud.notice("伏兵现身，清除守卫后开门")
		Gen.ELITE:
			if level.enemies_left() > 0:
				var elite_msg: String = "赤面石魁    红砸化蝶穿背    金扫开伞破韧"
				if run.expedition_version >= 3 and run.heat >= 2:
					elite_msg = "2 劫双精英 · 双赤面石魁齐至！"
				elif run.expedition_version >= 3 and run.heat >= 1:
					elite_msg = "1 劫精英 · 附带词缀，留意光环！"
				hud.notice(elite_msg)
		Gen.SHAFT, Gen.PAGODA_TOWER:
			hud.notice("跳上悬灯木栈，从高处的门离开")
		Gen.SECRET:
			hud.notice("发现海灯密室")
			if run.expedition_version >= 3 and _can_write_slot_meta():
				AchievementService.unlock_outfit(save_slot, Outfits.LANTERN_ID)
		Gen.BAMBOO_HALL:
			if run.map.rooms[run.current].spawns.size() > 0:
				hud.notice("跳过地刺    ·    化蝶穿盾    ·    先斩术士")
		Gen.BOSS_GATE:
			if run.uses_boss_arena():
				hud.notice("金门应约而开，整备后直面「无妄煞影」")
			elif run.map.layout >= Gen.M3A:
				hud.notice("金门应约而开，穿过朱门结算本局")
		Gen.START: hud.notice("靠近宝匣和石门，轻触「互动」查看" if touch_enabled else "靠近宝匣和石门，按互动键查看")
	_transitioning = false


func _show_touch(enabled: bool) -> void:
	touch_enabled = enabled
	level.touch.set_overlay(enabled)
	hud.set_touch_shown(enabled)
	_sync_interaction()


func _sync_interaction() -> void:
	if touch_enabled and is_instance_valid(level.touch):
		level.touch.set_interact_prompt(level.nearest() != null)


func _physics_process(delta: float) -> void:
	if _transitioning or ended:
		return
	_sync_interaction()
	run.elapsed += delta
	if run.coupon_window > 0.0:
		run.coupon_window = maxf(0.0, run.coupon_window - delta)
	if InputRouter.consume(&"toggle_touch"):
		_show_touch(not touch_enabled)
	if InputRouter.consume(&"toggle_bubbles"):
		hud.toggle_bubbles()
	if InputRouter.consume(&"pause"):
		pause_run()
	elif InputRouter.consume(&"map"):
		_prepare(&"map")
		menu.atlas(run,level.player.position.x)
	elif InputRouter.consume(&"interact"):
		interact()


func _prepare(mode: StringName) -> void:
	_mode = mode
	level.touch.set_modal(true)


func _clear_offer() -> void:
	_offer = &""
	_cost = 0
	_rank = 0
	_affix = &""
	_synergies.clear()


func _resume() -> void:
	_mode = &""
	_selected = null
	_clear_offer()
	menu.dismiss()
	level.touch.set_modal(false)


func _can_write_slot_meta() -> bool:
	return SaveManager.verify_run_slot(save_slot, run.run_id, _slot_had_checkpoint or run.has_persisted_checkpoint) == OK


func _unlock_if_slot_owned(id: StringName) -> void:
	run.record_achievement(id)
	if not _can_write_slot_meta():
		return
	AchievementService.unlock(save_slot, id)


func checkpoint() -> Error:
	if ended or run.state.hp <= 0.0:
		return ERR_UNAVAILABLE
	if _slot_had_checkpoint or run.has_persisted_checkpoint:
		var owner_err: Error = SaveManager.verify_run_slot(save_slot, run.run_id, true)
		if owner_err != OK:
			last_save = owner_err
			hud.notice("存档槽位状态异常，暂停后请确认")
			return owner_err
	level.capture()
	last_save = SaveManager.save_run(save_slot, run.serialize())
	if last_save == OK:
		_slot_had_checkpoint = true
		run.has_persisted_checkpoint = true
	else:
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


func _on_parry_resolved(payload: Dictionary) -> void:
	if ended or not bool(payload.get("in_dungeon", false)):
		return
	var sig: String = "%d:%d" % [int(payload.get("source_id", 0)), Engine.get_physics_frames()]
	if sig == _last_parry_sig:
		return
	_last_parry_sig = sig
	run.parry_streak += 1
	if run.expedition_version >= 3:
		_unlock_if_slot_owned(Achievements.FIRST_PARRY)
		if run.parry_streak >= 5:
			_unlock_if_slot_owned(Achievements.GOLDEN_SHIELD_5)


func _on_parry_whiffed(payload: Dictionary) -> void:
	if not ended and bool(payload.get("in_dungeon", false)):
		run.parry_streak = 0


func _on_player_damaged(_lost: float, _coupon_saved: bool) -> void:
	run.parry_streak = 0


func _on_coupon_triggered(payload: Dictionary) -> void:
	if not ended and bool(payload.get("in_dungeon", false)):
		run.coupon_window = 10.0


func _on_curse_lifted(payload: Dictionary) -> void:
	if not ended and bool(payload.get("in_dungeon", false)) and run.expedition_version >= 3:
		_unlock_if_slot_owned(Achievements.CONQUER_CURSE)


func _on_seal_detonated(payload: Dictionary) -> void:
	if not ended and bool(payload.get("in_dungeon", false)) and int(payload.get("carriers", 0)) >= 1 and run.expedition_version >= 3:
		_unlock_if_slot_owned(Achievements.FIRST_SEAL)


func _on_wall_slam_triggered(_payload: Dictionary) -> void:
	if ended:
		return
	run.wall_slams += 1
	if run.expedition_version >= 3 and run.wall_slams >= 10:
		_unlock_if_slot_owned(Achievements.WALL_GHOST_10)


func _on_ultimate_cast_detail(payload: Dictionary) -> void:
	if ended or not bool(payload.get("in_dungeon", false)) or run.expedition_version < 3:
		return
	if float(payload.get("pre_hp_fraction", 1.0)) <= 0.5001 and int(payload.get("unique_hits", 0)) >= 4:
		_unlock_if_slot_owned(Achievements.DESPERATE_SOOTHER)


func _on_enemy_killed_detail(payload: Dictionary) -> void:
	if ended or not bool(payload.get("in_dungeon", false)) or run.expedition_version < 3:
		return
	var is_elite: bool = bool(payload.get("is_elite", false))
	var is_boss: bool = bool(payload.get("is_boss", false))
	var pre_hp: float = float(payload.get("pre_hp_fraction", 1.0))
	if is_elite:
		_unlock_if_slot_owned(Achievements.DEFEAT_GOLEM)
	if (is_elite or is_boss) and pre_hp > 0.0 and pre_hp <= 0.15 + 0.000001:
		_unlock_if_slot_owned(Achievements.EDGE_OF_DEATH)
	if run.coupon_window > 0.0:
		_unlock_if_slot_owned(Achievements.HALF_OFF_COFFIN)
		run.coupon_window = 0.0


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
			if run.uses_boss_arena():
				menu.present("无妄关 · 煞影门","无妄坡    /    %s" % MetaUpgrades.HEAT_NAMES[run.heat],
					"跨过朱门将直面双阶段 Boss「无妄煞影」，击败后结算本局。\n入场前仍可回头领取金门宝库或探索余下房间。",[
						Menu.Option.new("踏入竞技场","直面无妄煞影", Decor.prop(&"crystal"), Menu.RED),
						Menu.Option.new("再整备片刻")])
			else:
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
	_enter(level.touch.active_stick() if not menu.visible and not get_tree().paused else null)
	checkpoint()
	SfxSynth.play(&"gate")


func pause_run() -> void:
	_prepare(&"pause")
	var heat_tag: String = ("   ·   " + MetaUpgrades.HEAT_NAMES[run.heat]) if run.expedition_version >= 3 else ""
	var summary: String = "%s%s   ·   已探 %d 间   ·   击杀 %d   ·   %02d:%02d" % [
		Gen.NAMES[run.room().kind], heat_tag, run.visits.size(), run.kills, int(run.elapsed)/60, int(run.elapsed)%60]
	var relics: PackedStringArray = []
	for id: StringName in run.state.relics:
		relics.append("%s · %s" % [Relics.NAMES[id], Relics.DETAILS[id]])
	if not relics.is_empty():
		summary += "\n" + "\n".join(relics)
	var opts: Array[Menu.Option] = [
		Menu.Option.new("继续闯关","返回 " + Gen.NAMES[run.room().kind]),
		Menu.Option.new("查看舆图","已探 %d 间" % run.visits.size()),
		Menu.Option.new("保存并返回标题","保留断点 · 槽位 %d" % save_slot, null, Menu.JADE),
	]
	if run.expedition_version >= 3:
		opts.append(Menu.Option.new("系统设置", "音量 / 震屏 / 触控 / FPS"))
		opts.append(Menu.Option.new("放弃本局", "清除当前断点 · 不结算魂晶", null, Menu.RED))
	menu.present("夜行小憩", "无妄坡    /    存档 %d" % save_slot, summary, opts)


func _shop() -> void:
	_prepare(&"shop")
	var rerolls_used: int = run.visit().shop_reroll_count
	_stock = Gen.shop_stock_for(_selected.item, run.run_seed, run.current, rerolls_used, run.map.expanded_arsenal)
	var rows: Array[Menu.Option] = []
	for id: StringName in _stock:
		var weapon := Weapons.get_weapon(id)
		var price: int = _price(id)
		var owned: bool = run.state.weapon_slots.has(id) or run.state.gadget_slots.has(id)
		var sold: bool = "sold_" + String(id) in run.visit().taken
		var roll_info: Dictionary = Gen.shop_item_roll(id, run.run_seed, run.current, rerolls_used)
		var rank_tag: String = (" +%d" % int(roll_info.rank)) if int(roll_info.rank) > 0 else ""
		var detail: String = "已售" if sold else ("已装备" if owned else "%d 魂币" % price)
		var label: String = (weapon.display_name + rank_tag) if weapon != null else Gadgets.NAMES[id]
		rows.append(Menu.Option.new(label,detail,Gear.icon(id),Gear.COLORS[id],not sold and not owned))
	if run.expedition_version >= 3 and run.shop_rerolls_left > 0:
		rows.append(Menu.Option.new("刷新货架", "消耗刷新券（余 %d 次）" % run.shop_rerolls_left, Decor.prop(&"crystal"), Menu.JADE, true))
	var sub: String = "夜行市    /    持有 %d 魂币" % run.state.coins
	if rerolls_used > 0:
		sub += "    /    已刷新 %d 次" % rerolls_used
	menu.present("往生行商", sub, "先比一比兵器，选定槽位后才付钱。", rows)


func _price(id: StringName) -> int:
	return _selected.price if id == _selected.item else (18 if Weapons.get_weapon(id) != null else 15)


func _weapon_stats(id: StringName) -> String:
	var weapon := Weapons.get_weapon(id)
	if weapon.guard != null:
		return "招架 %d 帧    反弹 %.1f 倍" % [weapon.guard.active, 3.0 if id == Weapons.MIRROR else 2.5]
	if id in Weapons.LAUNCHERS:
		return "远程 %d 发   射程 %d" % [Weapons.CAPACITY[id], roundi(weapon.max_reach())]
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
		var scope: String = " · 招架/反弹" if id in Weapons.GUARDS else ""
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
		"重铸会替换所选装备的合法联动词缀。\n纸伞仅在" + Synergy.UMBRELLA_RULE_HINT + "。",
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
			action += "   ·   失去滑翔" if id in Weapons.GUARDS else "   ·   失去招架与滑翔"
		elif old in Weapons.GUARDS and id not in Weapons.GUARDS:
			action += "   ·   失去招架"
		rows.append(Menu.Option.new(name,first+"\n"+action,Gear.icon(old),Gear.COLORS[old],available))
	var detail: String = Gadgets.DETAILS.get(id,"")
	var title: String = Gadgets.NAMES.get(id,"")
	var school_tag: String = _school_tag(Synergy.weapon_schools(id) if is_gear else Synergy.gadget_schools(id))
	var context: String = "%s    /    冷却 %.1f 秒" % [school_tag, Gadgets.COOLDOWNS.get(id,0.0)]
	if is_gear:
		title = weapon.display_name
		detail = weapon.description + "\n" + weapon.critical_rule
		if id in Weapons.GUARDS:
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
	if any_available and is_gear and id not in Weapons.LAUNCHERS and not weapon.effect.is_empty() and DisplayServer.get_name() != "headless":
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
	var can_write: bool = _can_write_slot_meta()
	var meta: Dictionary = SaveManager.load_meta(save_slot) if can_write else SaveManager.peek_meta(save_slot)
	var message: String = "旧碑重读"
	if not String(id) in meta.discovered_lore:
		if not can_write:
			message = "槽位已变更，未写入碑文"
		else:
			meta.discovered_lore.append(String(id))
			var saved: Error = SaveManager.save_meta(save_slot, meta)
			message = "碑文已收录" if saved == OK else "写入失败，请重读"
			if saved == OK and run.expedition_version >= 3:
				AchievementService.check_cumulative(save_slot)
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


func _rollback_offer(
	prev_coins: int,
	prev_weapons: Array[StringName],
	prev_ranks: Array[int],
	prev_mods: Array[StringName],
	prev_w_syns: Array[Array],
	prev_drawn: int,
	prev_gadgets: Array[StringName],
	prev_g_cds: Array[float],
	prev_g_syns: Array[Array],
	prev_taken: Array[String],
	prev_earned_ach: Array[String],
	is_gadget: bool
) -> void:
	run.state.coins = prev_coins
	run.state.weapon_slots.assign(prev_weapons)
	run.state.weapon_ranks.assign(prev_ranks)
	run.state.weapon_mods.assign(prev_mods)
	run.state.weapon_synergies = [prev_w_syns[0].duplicate(), prev_w_syns[1].duplicate()]
	run.state.drawn_slot = prev_drawn
	run.state.gadget_slots.assign(prev_gadgets)
	run.state.gadget_cds.assign(prev_g_cds)
	run.state.gadget_synergies = [prev_g_syns[0].duplicate(), prev_g_syns[1].duplicate()]
	run.visit().taken.assign(prev_taken)
	run.earned_achievements.assign(prev_earned_ach)
	if not is_gadget:
		level.player.refresh_equipment()
	level.refresh_points()
	level.capture()


func _choice(index: int) -> void:
	if index < 0:
		if _mode == &"offer" and _cost > 0:
			_clear_offer()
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
				menu.atlas(run,level.player.position.x)
			elif index == 3:
				_mode = &"settings_wait"
				menu.dismiss()
				settings_requested.emit()
			elif index == 4:
				_mode = &"abandon_confirm"
				menu.present("放弃本局？", "无妄坡    /    存档 %d" % save_slot,
					"将直接清除当前局内断点，不会发放本局魂晶与遗财留存。\n确定要放弃并回到前厅吗？", [
						Menu.Option.new("取消，继续闯关"),
						Menu.Option.new("确认放弃本局", "不发放结算奖励", null, Menu.RED),
					])
			else:
				_resume()
		&"abandon_confirm":
			if index == 1:
				var own_err: Error = SaveManager.verify_run_slot(save_slot, run.run_id, _slot_had_checkpoint or run.has_persisted_checkpoint)
				if own_err != OK:
					last_save = own_err
					_mode = &"pause"
					menu.present("存档槽已被占用", "槽位 %d" % save_slot, "检测到槽位已保存另一局进度，已保留该槽存档未做改动。", [Menu.Option.new("返回游戏")])
					return
				last_save = SaveManager.clear_run(save_slot)
				if last_save != OK:
					_mode = &"pause"
					menu.present("清除断点失败", "槽位 %d" % save_slot, "原断点仍完好保留，请检查存储权限后重试。", [Menu.Option.new("返回游戏")])
				else:
					ended = true
					menu.dismiss()
					HitstopManager.clear()
					returned_to_hub.emit()
			else:
				_resume()
		&"gate_conflict":
			if index == 0:
				_resume()
		&"finish":
			if index == 0:
				if run.uses_boss_arena():
					if _slot_had_checkpoint or run.has_persisted_checkpoint:
						var gate_owner: Error = SaveManager.verify_run_slot(save_slot, run.run_id, true)
						if gate_owner != OK:
							last_save = gate_owner
							_transitioning = false
							_mode = &"gate_conflict"
							menu.present("存档槽已被占用", "无妄关 · 煞影门",
								"检测到槽位 %d 已保存另一局进度，未能写入入场断点，已保留该槽存档。" % save_slot, [
									Menu.Option.new("留在无妄关"),
								])
							return
					level.capture()
					var prev_stage: String = run.stage
					var prev_pos: Vector2 = run.position
					var prev_vel: Vector2 = run.velocity
					var prev_facing: float = run.facing
					var prev_boss: Dictionary = run.boss_snapshot.duplicate(true)
					var prev_combat: Dictionary = run.combat.duplicate(true)
					if not run.enter_boss_arena():
						_resume()
						return
					last_save = SaveManager.save_run(save_slot, run.serialize())
					if last_save != OK:
						# Fail closed: roll back in-memory transition and stay in Wuwang Gate for retry!
						run.stage = prev_stage
						run.position = prev_pos
						run.velocity = prev_vel
						run.facing = prev_facing
						run.boss_snapshot = prev_boss
						run.combat = prev_combat
						_transitioning = false
						menu.present("存档写入失败", "无妄关 · 煞影门",
							"未能写入竞技场入场断点，已留在无妄关。\n请检查存储空间后重试进入。", [
								Menu.Option.new("重试踏入竞技场", "重新写入并直面无妄煞影", null, Menu.RED),
								Menu.Option.new("留在无妄关"),
							])
						return
					_slot_had_checkpoint = true
					run.has_persisted_checkpoint = true
					_transitioning = true
					menu.dismiss()
					HitstopManager.clear()
					boss_arena_requested.emit(run)
				else:
					_settle(true)
			else:
				_resume()
		&"shop":
			if index == _stock.size() and run.expedition_version >= 3 and run.shop_rerolls_left > 0:
				run.shop_rerolls_left -= 1
				run.visit().shop_reroll_count += 1
				var kept: Array[String] = []
				for key: String in run.visit().taken:
					if not key.begins_with("sold_"):
						kept.append(key)
				run.visit().taken = kept
				SfxSynth.play(&"reforge")
				checkpoint()
				_shop()
			elif index < _stock.size():
				var picked: StringName = _stock[index]
				var roll_info: Dictionary = Gen.shop_item_roll(picked, run.run_seed, run.current, run.visit().shop_reroll_count)
				_offer_item(picked, _price(picked), int(roll_info.rank), StringName(roll_info.affix), roll_info.synergies)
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
			if _offer == &"" or index not in [0, 1] or run.state.coins < _cost:
				return
			var is_gadget: bool = _offer in Gadgets.ALL
			var can_apply: bool = run.state.can_equip_gadget(index, _offer, _synergies) if is_gadget else run.state.can_equip(index, _offer, _rank, _affix, _synergies)
			if not can_apply:
				return
			if _cost <= 0 and _selected == null:
				return
			var claim_key: String = "sold_" + String(_offer) if _cost > 0 else _selected.key
			var needs_catalog_unlock: bool = not is_gadget and run.expedition_version >= 3
			# Pre-flight slot protection & ownership check BEFORE touching RAM, run, or meta.
			if SaveManager.is_slot_protected(save_slot):
				last_save = ERR_FILE_UNRECOGNIZED
				_clear_offer()
				_prepare(&"offer_error")
				hud.notice("永久收录写入失败，未扣除魂币，请检查存储后重试")
				menu.present("收录写入失败", "夜行市 / 兵器匣",
					"永久存档当前不可写，本次交易已取消且未扣除魂币。\n请检查存储权限后重试。", [
						Menu.Option.new("返回"),
					])
				return
			if _slot_had_checkpoint or run.has_persisted_checkpoint:
				var own_err: Error = SaveManager.verify_run_slot(save_slot, run.run_id, true)
				if own_err != OK:
					last_save = own_err
					_clear_offer()
					_prepare(&"offer_error")
					hud.notice("存档槽位已被其他对局占用，未扣除魂币")
					menu.present("存档写入失败", "夜行市 / 兵器匣",
						"当前存档槽位不可写入，本次交易已取消且未扣除魂币。", [
							Menu.Option.new("返回"),
						])
					return
			var prev_coins: int = run.state.coins
			var prev_weapons: Array[StringName] = run.state.weapon_slots.duplicate()
			var prev_ranks: Array[int] = run.state.weapon_ranks.duplicate()
			var prev_mods: Array[StringName] = run.state.weapon_mods.duplicate()
			var prev_w_syns: Array[Array] = [run.state.weapon_synergy_list(0).duplicate(), run.state.weapon_synergy_list(1).duplicate()]
			var prev_drawn: int = run.state.drawn_slot
			var prev_gadgets: Array[StringName] = run.state.gadget_slots.duplicate()
			var prev_g_cds: Array[float] = run.state.gadget_cds.duplicate()
			var prev_g_syns: Array[Array] = [run.state.gadget_synergy_list(0).duplicate(), run.state.gadget_synergy_list(1).duplicate()]
			var prev_taken: Array[String] = run.visit().taken.duplicate()
			var prev_earned_ach: Array[String] = run.earned_achievements.duplicate()
			level.capture()
			var prev_serialized: Dictionary = run.serialize()
			var success: bool = run.state.equip_gadget(index, _offer, _synergies) if is_gadget else run.state.equip_weapon(index, _offer, _rank, _affix, _synergies)
			if not success:
				return
			run.state.coins -= _cost
			run.visit().taken.append(claim_key)
			if needs_catalog_unlock and _offer == Weapons.MAIN_ID:
				run.record_achievement(Achievements.FIRST_HOMA)
			if not is_gadget:
				level.player.refresh_equipment(true)
			level.refresh_points()
			# Persist run checkpoint FIRST so a run-only write failure NEVER grants an unpaid permanent weapon!
			level.capture()
			var run_err: Error = SaveManager.save_run(save_slot, run.serialize())
			if run_err != OK:
				_rollback_offer(prev_coins, prev_weapons, prev_ranks, prev_mods, prev_w_syns, prev_drawn, prev_gadgets, prev_g_cds, prev_g_syns, prev_taken, prev_earned_ach, is_gadget)
				last_save = run_err
				_clear_offer()
				_prepare(&"offer_error")
				hud.notice("存档写入失败，未扣除魂币也未收录兵器，请检查存储后重试")
				menu.present("存档写入失败", "夜行市 / 兵器匣",
					"局内存档当前不可写，本次交易已取消，未扣除魂币也未收录兵器。\n请检查存储权限后重试。", [
						Menu.Option.new("返回"),
					])
				return
			_slot_had_checkpoint = true
			run.has_persisted_checkpoint = true
			if needs_catalog_unlock:
				var unlock_err: Error = AchievementService.unlock_weapon(save_slot, _offer)
				if unlock_err != OK:
					# Meta-only failure after run write succeeded: atomically restore main run
					# WITHOUT rotating the aborted transaction into .bak!
					var rb_err: Error = SaveManager.rollback_run(save_slot, prev_serialized)
					if rb_err == OK:
						_rollback_offer(prev_coins, prev_weapons, prev_ranks, prev_mods, prev_w_syns, prev_drawn, prev_gadgets, prev_g_cds, prev_g_syns, prev_taken, prev_earned_ach, is_gadget)
					elif not is_gadget:
						# The new checkpoint is durable even if the catalog failed.
						level.player.refresh_equipment()
					last_save = unlock_err
					_clear_offer()
					_prepare(&"offer_error")
					hud.notice("永久收录写入失败，未扣除魂币，请检查存储后重试" if rb_err == OK else "永久收录写入失败，请检查存储状态")
					menu.present("收录写入失败", "夜行市 / 兵器匣",
						"永久存档当前不可写，本次交易已取消且未扣除魂币。\n请检查存储权限后重试。" if rb_err == OK else "永久存档当前不可写且回滚主档失败，请检查存储空间。", [
							Menu.Option.new("返回"),
						])
					return
				if _offer == Weapons.MAIN_ID:
					AchievementService.unlock(save_slot, Achievements.FIRST_HOMA)
			if not is_gadget:
				level.player.refresh_equipment()
			last_save = OK
			SfxSynth.play(&"loot")
			_resume()
		&"offer_error":
			_resume()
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
		&"result":
			if index == 0 and run.expedition_version >= 3 and returned_to_hub.get_connections().size() > 0:
				menu.dismiss()
				HitstopManager.clear()
				returned_to_hub.emit()
			else:
				_return()
		&"slot_conflict":
			if index == 0 and run.expedition_version >= 3 and returned_to_hub.get_connections().size() > 0:
				menu.dismiss()
				HitstopManager.clear()
				returned_to_hub.emit()
			else:
				_return()
		&"retry": _settle(cleared)
		_: _resume()


func resume_from_settings() -> void:
	if _mode == &"settings_wait":
		_resume()


func _defeat() -> void:
	if not ended:
		_settle(false)


func _settle(won: bool) -> void:
	SfxSynth.play_bgm(&"title_hub")
	ended = true
	cleared = won
	_prepare(&"result")
	last_save = SaveManager.settle(save_slot,run,won)
	if last_save == ERR_ALREADY_IN_USE:
		_mode = &"slot_conflict"
		menu.present("存档槽已被其他对局占用", "无妄坡    /    存档 %d" % save_slot,
			"检测到槽位 %d 当前保存着另一局进度，已中止结算并保留原槽存档。" % save_slot, [
				Menu.Option.new("返回往生堂前厅", "不改动槽位现有存档", null, Menu.JADE),
				Menu.Option.new("返回标题", "不改动槽位现有存档"),
			], false, false)
		return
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
		var summary: Dictionary = SaveManager.last_settlement_result
		if run.expedition_version >= 3 and not summary.is_empty():
			menu.show_m3b_report(run, won, note, "  ".join(lore) if not lore.is_empty() else "未拾碑文", summary)
		else:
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
