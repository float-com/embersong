extends RefCounted
## Strict catalog of 18 achievements: exactly 10 visible + 8 hidden.
## Preserves the historical `first_parry` key and maps outfit/title rewards cleanly.

const Weapons = preload("res://src/core/weapon_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")

const FIRST_HOMA: StringName = &"first_homa"
const FIRST_PARRY: StringName = &"first_parry"
const FIRST_SEAL: StringName = &"first_seal_detonate"
const DEFEAT_GOLEM: StringName = &"defeat_red_golem"
const CONQUER_CURSE: StringName = &"conquer_curse"
const FIRST_CLEAR: StringName = &"first_clear_wuwang"
const ALL_WEAPONS: StringName = &"all_weapons_collected"
const KILLS_100: StringName = &"kills_100"
const PARRY_30: StringName = &"parry_master_30"
const HEAT_1_CLEAR: StringName = &"heat_1_clear"

const EDGE_OF_DEATH: StringName = &"edge_of_death"
const GOLDEN_SHIELD_5: StringName = &"golden_shield_5"
const HALF_OFF_COFFIN: StringName = &"half_off_second_coffin"
const WALL_GHOST_10: StringName = &"wall_ghost_10"
const DESPERATE_SOOTHER: StringName = &"desperate_soother"
const HILICHURL_SICK: StringName = &"hilichurl_sick"
const SLACKING_DIRECTOR: StringName = &"slacking_director"
const ZERO_DAMAGE_BUTTERFLY: StringName = &"zero_damage_butterfly"

const VISIBLE_IDS: Array[StringName] = [
	FIRST_HOMA, FIRST_PARRY, FIRST_SEAL, DEFEAT_GOLEM, CONQUER_CURSE,
	FIRST_CLEAR, ALL_WEAPONS, KILLS_100, PARRY_30, HEAT_1_CLEAR,
]
const HIDDEN_IDS: Array[StringName] = [
	EDGE_OF_DEATH, GOLDEN_SHIELD_5, HALF_OFF_COFFIN, WALL_GHOST_10,
	DESPERATE_SOOTHER, HILICHURL_SICK, SLACKING_DIRECTOR, ZERO_DAMAGE_BUTTERFLY,
]
const ALL_IDS: Array[StringName] = [
	FIRST_HOMA, FIRST_PARRY, FIRST_SEAL, DEFEAT_GOLEM, CONQUER_CURSE,
	FIRST_CLEAR, ALL_WEAPONS, KILLS_100, PARRY_30, HEAT_1_CLEAR,
	EDGE_OF_DEATH, GOLDEN_SHIELD_5, HALF_OFF_COFFIN, WALL_GHOST_10,
	DESPERATE_SOOTHER, HILICHURL_SICK, SLACKING_DIRECTOR, ZERO_DAMAGE_BUTTERFLY,
]


class Entry extends RefCounted:
	var id: StringName
	var title: String
	var description: String
	var clue: String
	var hidden: bool
	var target: int
	var reward_outfit: StringName
	var reward_title: String
	var reward_label: String

	func _init(
		aid: StringName, name: String, desc: String, hint: String, is_hidden: bool,
		goal: int, outfit: StringName = &"", honor: String = "", reward: String = ""
	) -> void:
		id = aid
		title = name
		description = desc
		clue = hint
		hidden = is_hidden
		target = goal
		reward_outfit = outfit
		reward_title = honor
		reward_label = reward


static var _entries: Dictionary[StringName, Entry] = {}


static func _ensure() -> void:
	if not _entries.is_empty():
		return
	var rows: Array[Entry] = [
		# 10 Visible Achievements
		Entry.new(FIRST_HOMA, "初握护摩", "正式获得并装备护摩之杖踏入战局。", "", false, 1),
		Entry.new(FIRST_PARRY, "首次完美弹反", "以往生纸伞精准架开敌方攻势。", "", false, 1),
		Entry.new(FIRST_SEAL, "首次引爆血梅香", "使用引爆符消耗至少 1 层血梅香印记。", "", false, 1),
		Entry.new(DEFEAT_GOLEM, "突破精英赤面石魁", "在无妄坡亲手击败精英赤面石魁。", "", false, 1),
		Entry.new(CONQUER_CURSE, "征服诅咒宝箱", "接下诅咒契约并斩尽 5 敌解除诅咒。", "", false, 1),
		Entry.new(FIRST_CLEAR, "无妄坡破局者", "首次完成无妄坡闯关。", "", false, 1, Outfits.TRIAL_ID, "", "装束 · 宿雪桃红"),
		Entry.new(ALL_WEAPONS, "全武器收藏家", "解锁全部 5 把主武器与往生纸伞。", "", false, 6),
		Entry.new(KILLS_100, "百鬼夜行斩", "当前存档槽累计击败 100 名敌人。", "", false, 100),
		Entry.new(PARRY_30, "弹反宗师", "当前存档槽累计完成 30 次完美弹反。", "", false, 30, Outfits.NETHER_ID, "", "装束 · 幽冥青焰"),
		Entry.new(HEAT_1_CLEAR, "初尝业火", "在 1 劫及以上难度真正通关无妄坡。", "", false, 1),
		# 8 Hidden Achievements
		Entry.new(EDGE_OF_DEATH, "刀尖上的堂主", "自身生命 ≤ 15%（击杀回血前）击败精英或 Boss。", "“血线只剩一缕，反手斩大敌。”", true, 1, Outfits.REINDEER_ID, "", "装束 · 冬夜铃鹿"),
		Entry.new(GOLDEN_SHIELD_5, "往生堂金牌挡箭牌", "单场战斗连续完成 5 次完美弹反，未空挥、未受击。", "“伞骨不歪，连架五招。”", true, 5),
		Entry.new(HALF_OFF_COFFIN, "第二碑半价！", "触发「往生七折券」锁 1 HP 后 10 秒内反杀敌人。", "“差点躺进棺材，反手请客半价。”", true, 1),
		Entry.new(WALL_GHOST_10, "墙角有鬼", "单局内实际触发 10 次撞墙眩晕。", "“别往墙上撞——痛得很。”", true, 10),
		Entry.new(DESPERATE_SOOTHER, "绝境安神", "生命 ≤ 50% 时施放一次安神秘法，命中至少 4 名不同敌人。", "“半血开大，送四位客官一起走。”", true, 1),
		Entry.new(HILICHURL_SICK, "大丘丘病了…", "同存档槽集齐无妄坡全部三块碑文。", "“二丘丘瞧，三丘丘采药……”", true, 3, Outfits.SHRINE_ID, "", "装束 · 绯樱巫女"),
		Entry.new(SLACKING_DIRECTOR, "别看我，在摸鱼", "在往生堂前厅可控静止 25 秒，触发堂主摸鱼彩蛋。", "“大堂里歇会儿，别动哦。”", true, 25, Outfits.PAJAMAS_ID, "", "装束 · 堂主摸鱼装"),
		Entry.new(ZERO_DAMAGE_BUTTERFLY, "零伤赤蝶", "Boss 战全程不受敌方与场地有效伤害并击败无妄煞影。", "“血月之下，衣袂未染一尘。”", true, 1, &"", "零伤赤蝶", "金色称号 · 零伤赤蝶"),
	]
	for e: Entry in rows:
		_entries[e.id] = e


static func has_id(id: StringName) -> bool:
	_ensure()
	return _entries.has(id)


static func get_entry(id: StringName) -> Entry:
	_ensure()
	return _entries.get(id)


static func all_entries() -> Array[Entry]:
	_ensure()
	var list: Array[Entry] = []
	for id: StringName in ALL_IDS:
		list.append(_entries[id])
	return list


static func visible_count() -> int:
	return VISIBLE_IDS.size()


static func hidden_count() -> int:
	return HIDDEN_IDS.size()


static func is_unlocked(meta: Dictionary, id: StringName) -> bool:
	var ach: Variant = meta.get("achievements")
	if not ach is Dictionary:
		return false
	var rec: Variant = (ach as Dictionary).get(String(id))
	return rec is Dictionary and float((rec as Dictionary).get("timestamp", 0.0)) > 0.0


static func unlocked_count(meta: Dictionary) -> int:
	var count: int = 0
	for id: StringName in ALL_IDS:
		if is_unlocked(meta, id):
			count += 1
	return count


static func progress_for(meta: Dictionary, id: StringName, live_progress: int = 0) -> int:
	_ensure()
	var entry: Entry = _entries.get(id)
	if entry == null:
		return 0
	if is_unlocked(meta, id):
		return entry.target
	var ach: Dictionary = meta.get("achievements", {})
	var saved: int = 0
	var rec: Variant = ach.get(String(id))
	if rec is Dictionary:
		saved = int((rec as Dictionary).get("progress", 0))
	var stats: Dictionary = meta.get("lifetime_stats", {})
	var inferred: int = saved
	match id:
		ALL_WEAPONS:
			var collected := 0
			for weapon_id: StringName in Weapons.MAINS + [Weapons.OFF_ID]:
				if (meta.get("unlocked_weapons", []) as Array).has(String(weapon_id)):
					collected += 1
			inferred = maxi(inferred, collected)
		KILLS_100:
			inferred = maxi(inferred, int(stats.get("kills", 0)))
		PARRY_30:
			inferred = maxi(inferred, int(stats.get("perfect_parries", 0)))
		HILICHURL_SICK:
			inferred = maxi(inferred, (meta.get("discovered_lore", []) as Array).size())
	return mini(entry.target, maxi(inferred, live_progress))
