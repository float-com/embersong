extends RefCounted
## Pure data & math for Soul Furnace permanent upgrades, 0-2 Heat difficulty
## scaling, Elite affixes, and the unified Soul Crystal settlement bill.

const Weapons = preload("res://src/core/weapon_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")

const BOSS_CLEAR_CRYSTALS: int = 18
const RETAINED_COINS_PER_CRYSTAL: float = 10.0
const MAX_HEAT: int = 2

const UPGRADE_IDS: Array[StringName] = [
	&"flask_limit",
	&"starting_coins",
	&"retained_coin_fraction",
	&"shop_rerolls",
	&"homa_temper",
]

const FLASK_VALUES: Array[int] = [1, 2, 3, 4]
const FLASK_COSTS: Array[int] = [20, 45, 80]

const COINS_VALUES: Array[int] = [0, 30, 60, 90]
const COINS_COSTS: Array[int] = [15, 35, 65]

const RETAIN_VALUES: Array[float] = [0.0, 0.10, 0.20, 0.30, 0.40]
const RETAIN_COSTS: Array[int] = [18, 32, 55, 85]

const REROLL_VALUES: Array[int] = [0, 1, 2]
const REROLL_COSTS: Array[int] = [25, 60]

const TEMPER_CHANCES: Array[float] = [0.0, 0.35, 0.70, 1.0]
const TEMPER_COSTS: Array[int] = [30, 55, 95]

const HEAT_NAMES: Array[String] = ["0 劫 · 初入幽境", "1 劫 · 赤蝶燃夜", "2 劫 · 无妄业火"]
const HEAT_DESCS: Array[String] = [
	"无妄坡基准难度 · 魂晶收益 1.00×",
	"敌人生命与攻击 1.25× · 精英附带词缀 · 魂晶 1.40×",
	"敌人生命与攻击 1.50× · 双精英并战 · 魂晶 1.85×",
]
const HEAT_HP_MULT: Array[float] = [1.00, 1.25, 1.50]
const HEAT_ATK_MULT: Array[float] = [1.00, 1.25, 1.50]
const HEAT_CRYSTAL_MULT: Array[float] = [1.00, 1.40, 1.85]

const ELITE_AFFIXES: Array[StringName] = [&"frenzy", &"ember_aura", &"frost_ward"]
const ELITE_AFFIX_NAMES: Dictionary[StringName, String] = {
	&"frenzy": "狂岚",
	&"ember_aura": "业火甲",
	&"frost_ward": "玄冰护体",
}


static func upgrade_name(id: StringName) -> String:
	match id:
		&"flask_limit": return "梅花血瓶"
		&"starting_coins": return "往生盘缠"
		&"retained_coin_fraction": return "遗财留存"
		&"shop_rerolls": return "夜行市刷新券"
		&"homa_temper": return "护摩淬火"
		_: return ""


static func upgrade_desc(id: StringName) -> String:
	match id:
		&"flask_limit": return "每次出发携带的梅花血瓶上限（每瓶回复 40% 最大生命）。"
		&"starting_coins": return "每次新开局携带的初始魂币（不计入阵亡遗财折算）。"
		&"retained_coin_fraction": return "阵亡时将超出起手盘缠的余额按比例折算魂晶（每 10 魂币折 1 魂晶，向下取整）。"
		&"shop_rerolls": return "单局可在夜行市免费刷新货架的次数（不重置重铸炉费用）。"
		&"homa_temper": return "开局主武器获得 +1 精炼与合法词缀的概率（满级必得 +1，不强化纸伞）。"
		_: return ""


static func max_level(id: StringName) -> int:
	match id:
		&"flask_limit": return FLASK_COSTS.size()
		&"starting_coins": return COINS_COSTS.size()
		&"retained_coin_fraction": return RETAIN_COSTS.size()
		&"shop_rerolls": return REROLL_COSTS.size()
		&"homa_temper": return TEMPER_COSTS.size()
		_: return 0


static func current_level(meta: Dictionary, id: StringName) -> int:
	var up: Dictionary = meta.get("meta_upgrades", {})
	match id:
		&"flask_limit":
			return clampi(int(up.get("flask_limit", 1)) - 1, 0, max_level(id))
		&"starting_coins":
			var coins: int = int(up.get("starting_coins", 0))
			for i: int in range(COINS_VALUES.size() - 1, -1, -1):
				if coins >= COINS_VALUES[i]:
					return i
			return 0
		&"retained_coin_fraction":
			var frac: float = float(up.get("retained_coin_fraction", 0.0))
			for i: int in range(RETAIN_VALUES.size() - 1, -1, -1):
				if frac >= RETAIN_VALUES[i] - 0.001:
					return i
			return 0
		&"shop_rerolls":
			return clampi(int(up.get("shop_rerolls", 0)), 0, max_level(id))
		&"homa_temper":
			return clampi(int(up.get("homa_temper", 0)), 0, max_level(id))
		_:
			return 0


static func next_cost(meta: Dictionary, id: StringName) -> int:
	var lv: int = current_level(meta, id)
	var cap: int = max_level(id)
	if lv >= cap:
		return -1
	match id:
		&"flask_limit": return FLASK_COSTS[lv]
		&"starting_coins": return COINS_COSTS[lv]
		&"retained_coin_fraction": return RETAIN_COSTS[lv]
		&"shop_rerolls": return REROLL_COSTS[lv]
		&"homa_temper": return TEMPER_COSTS[lv]
		_: return -1


static func value_label(id: StringName, level: int) -> String:
	var lv: int = clampi(level, 0, max_level(id))
	match id:
		&"flask_limit": return "%d 瓶" % FLASK_VALUES[lv]
		&"starting_coins": return "%d 魂币" % COINS_VALUES[lv]
		&"retained_coin_fraction": return "%d%%" % roundi(RETAIN_VALUES[lv] * 100.0)
		&"shop_rerolls": return "%d 次" % REROLL_VALUES[lv]
		&"homa_temper": return "%d%%" % roundi(TEMPER_CHANCES[lv] * 100.0)
		_: return ""


static func apply_level(meta: Dictionary, id: StringName, level: int) -> void:
	var lv: int = clampi(level, 0, max_level(id))
	var up: Dictionary = meta.get("meta_upgrades", {})
	match id:
		&"flask_limit": up["flask_limit"] = FLASK_VALUES[lv]
		&"starting_coins": up["starting_coins"] = COINS_VALUES[lv]
		&"retained_coin_fraction": up["retained_coin_fraction"] = RETAIN_VALUES[lv]
		&"shop_rerolls": up["shop_rerolls"] = REROLL_VALUES[lv]
		&"homa_temper": up["homa_temper"] = lv
	meta["meta_upgrades"] = up


static func temper_chance(meta: Dictionary) -> float:
	return TEMPER_CHANCES[current_level(meta, &"homa_temper")]


static func total_max_cost() -> int:
	var sum: int = 0
	for arr: Array[int] in [FLASK_COSTS, COINS_COSTS, RETAIN_COSTS, REROLL_COSTS, TEMPER_COSTS]:
		for c: int in arr:
			sum += c
	return sum


static func heat_hp_scale(heat: int) -> float:
	return HEAT_HP_MULT[clampi(heat, 0, MAX_HEAT)]


static func heat_atk_scale(heat: int) -> float:
	return HEAT_ATK_MULT[clampi(heat, 0, MAX_HEAT)]


static func heat_crystal_scale(heat: int) -> float:
	return HEAT_CRYSTAL_MULT[clampi(heat, 0, MAX_HEAT)]


static func elite_affix_for(run_seed: int, heat: int, elite_index: int) -> StringName:
	if heat < 1:
		return &""
	var idx: int = posmod(absi(run_seed) + elite_index * 7 + heat * 3, ELITE_AFFIXES.size())
	return ELITE_AFFIXES[idx]


static func retained_crystals_on_death(coins_at_death: int, starting_coins_granted: int, retained_fraction: float) -> int:
	var eligible_coins: int = maxi(0, coins_at_death - maxi(0, starting_coins_granted))
	var frac: float = clampf(retained_fraction, 0.0, 0.40)
	if eligible_coins <= 0 or frac <= 0.0:
		return 0
	return floori(float(eligible_coins) * frac / RETAINED_COINS_PER_CRYSTAL)


static func valid_hub_weapons(slots: Array, unlocked_weapons: Array) -> bool:
	if slots.size() != 2:
		return false
	var a := StringName(slots[0])
	var b := StringName(slots[1])
	if a == b:
		return false
	if Weapons.get_weapon(a) == null or Weapons.get_weapon(b) == null:
		return false
	# At least one main weapon is required; double Umbrella is forbidden.
	if a == Weapons.OFF_ID and b == Weapons.OFF_ID:
		return false
	if a not in Weapons.MAINS and b not in Weapons.MAINS:
		return false
	if not unlocked_weapons.has(String(a)) or not unlocked_weapons.has(String(b)):
		return false
	return true


static func formal_outfit_for_meta(meta: Dictionary) -> StringName:
	var unlocked: Array = meta.get("unlocked_outfits", [String(Outfits.DEFAULT_ID)])
	var preferred := StringName(meta.get("hub_outfit", ""))
	if not preferred.is_empty() and Outfits.has_outfit(preferred) and unlocked.has(String(preferred)):
		return preferred
	var legacy_eq := StringName(meta.get("equipped_outfit", String(Outfits.DEFAULT_ID)))
	if Outfits.has_outfit(legacy_eq) and unlocked.has(String(legacy_eq)):
		return legacy_eq
	return Outfits.DEFAULT_ID


static func settlement_bill(
	expedition_version: int, base_crystals: int, elite_crystals: int, bonus_crystals: int,
	cleared: bool, boss_defeated: bool, heat: int, coins_at_death: int,
	starting_coins_granted: int, retained_fraction: float, crystals_before: int
) -> Dictionary:
	var boss_award: int = BOSS_CLEAR_CRYSTALS if (expedition_version >= 3 and cleared and boss_defeated) else 0
	var subtotal: int = base_crystals + elite_crystals + bonus_crystals + boss_award
	var mult: float = heat_crystal_scale(heat) if expedition_version >= 3 else 1.0
	var heat_bonus: int = roundi(float(subtotal) * (mult - 1.0)) if expedition_version >= 3 else 0
	var retained: int = 0
	if expedition_version >= 3 and not cleared:
		retained = retained_crystals_on_death(coins_at_death, starting_coins_granted, retained_fraction)
	var total: int = subtotal + heat_bonus + retained
	return {
		"base": base_crystals,
		"elite": elite_crystals,
		"vaults": bonus_crystals,
		"boss": boss_award,
		"subtotal": subtotal,
		"heat": heat,
		"heat_mult": mult,
		"heat_bonus": heat_bonus,
		"retained": retained,
		"total": total,
		"before": crystals_before,
		"after": crystals_before + total,
	}


static func boss_title(cleared: bool, boss_defeated: bool, no_hit_boss: bool, parry_breaks: int, rating: String) -> String:
	if not cleared:
		return "烬火未熄"
	if boss_defeated and no_hit_boss:
		return "零伤赤蝶"
	if boss_defeated and parry_breaks >= 2:
		return "三连破影"
	if boss_defeated and parry_breaks >= 1:
		return "折锋堂主"
	if rating == "S":
		return "无妄速影"
	return "幽冥引路人"
