extends RefCounted
## Three-color Dead Cells style scroll scaling and cross-equipment status synergy matrix.

const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")

const CRIMSON: int = 0
const NETHER: int = 1
const WANGSHENG: int = 2
const SCHOOL_COUNT: int = 3
const SCROLL_BASE_MULT: float = 1.15

const SCHOOL_NAMES: Array[String] = ["赤炎", "幽冥", "往生"]
const SCHOOL_SUBTITLES: Array[String] = ["暴虐压血 · 近战锋芒", "迅捷印记 · 远程奇术", "重击弹反 · 浑厚续航"]
const SCHOOL_COLORS: Array[Color] = [Color("#ff6b52"), Color("#b282ff"), Color("#5ce3ba")]

const OIL_DURATION: float = 6.0
const BURN_DURATION: float = 4.5
const BURN_INTERVAL: float = 0.75
const BURN_TICK_DAMAGE: float = 5.5
const IGNITE_BURST_DAMAGE: float = 18.0
const IGNITE_RADIUS: float = 58.0
const FROST_DURATION: float = 3.5
const FROST_SLOW: float = 0.60
const SHATTER_BONUS: float = 1.35

# Trigger synergy affixes
const COAT_OIL: StringName = &"coat_oil"
const INFLICT_BURN: StringName = &"inflict_burn"
const INFLICT_FROST: StringName = &"inflict_frost"
const SPREAD_WISP: StringName = &"spread_wisp"

# Bonus damage synergy affixes
const VS_OIL: StringName = &"vs_oil"
const VS_BURN: StringName = &"vs_burn"
const VS_BLOSSOM: StringName = &"vs_blossom"
const VS_FROST: StringName = &"vs_frost"
const VS_BEHIND: StringName = &"vs_behind"

const TRIGGERS: Array[StringName] = [COAT_OIL, INFLICT_BURN, INFLICT_FROST, SPREAD_WISP]
const BONUSES: Array[StringName] = [VS_OIL, VS_BURN, VS_BLOSSOM, VS_FROST, VS_BEHIND]
const ALL: Array[StringName] = [
	COAT_OIL, INFLICT_BURN, INFLICT_FROST, SPREAD_WISP,
	VS_OIL, VS_BURN, VS_BLOSSOM, VS_FROST, VS_BEHIND
]

const NAMES: Dictionary[StringName, String] = {
	COAT_OIL: "泼洒冥油",
	INFLICT_BURN: "附着燃焰",
	INFLICT_FROST: "霜华凝滞",
	SPREAD_WISP: "追魂余火",
	VS_OIL: "焚油 +60%",
	VS_BURN: "烈焰追伤 +60%",
	VS_BLOSSOM: "血梅共振 +50%",
	VS_FROST: "碎冰追击 +75%",
	VS_BEHIND: "背刺追伤 +50%",
}

const RULES: Dictionary[StringName, String] = {
	COAT_OIL: "命中或爆燃使目标沾染冥油 6 秒，遇火瞬间爆燃溅射",
	INFLICT_BURN: "命中或爆燃附带灼燃 4.5 秒，可与血梅香双叠跳伤",
	INFLICT_FROST: "命中、爆炸或弹反附带寒霜 3.5 秒，减速 40%",
	SPREAD_WISP: "重击、爆发或击杀自动放出追踪鬼火补刀",
	VS_OIL: "对沾染冥油的目标伤害 +60%",
	VS_BURN: "对处于灼燃状态的目标伤害 +60%",
	VS_BLOSSOM: "对带有血梅香的目标伤害 +50%",
	VS_FROST: "对寒霜或眩晕目标伤害 +75%",
	VS_BEHIND: "从敌人背后命中时伤害 +50%",
}

const UMBRELLA_RULE_HINT: String = "招架近战或反弹弹幕命中时触发"

const HP_CURVES: Array = [
	[20.0, 17.0, 14.0, 11.0, 8.0, 7.0],   # Crimson
	[14.0, 12.0, 10.0, 8.0, 6.0, 5.0],    # Nether
	[28.0, 24.0, 20.0, 16.0, 12.0, 10.0], # Wangsheng
]


static func weapon_schools(id: StringName) -> Array[int]:
	match id:
		Weapons.MAIN_ID:
			return [CRIMSON]
		Weapons.BANE, Weapons.BLADES, Weapons.LONGBOW, Weapons.KUNAI:
			return [CRIMSON, NETHER]
		Weapons.FAN, Weapons.CROSSBOW:
			return [NETHER]
		Weapons.SCYTHE, Weapons.WARDEN:
			return [WANGSHENG]
		Weapons.OFF_ID, Weapons.MIRROR:
			return [WANGSHENG, NETHER]
	return [CRIMSON]


static func gadget_schools(id: StringName) -> Array[int]:
	match id:
		Gadgets.BOMB:
			return [CRIMSON]
		Gadgets.LANTERN, Gadgets.SEAL:
			return [NETHER]
	return [NETHER]


static func school_tag(schools: Array[int]) -> String:
	var labels: PackedStringArray = []
	for s: int in schools:
		if s >= 0 and s < SCHOOL_NAMES.size():
			labels.append(SCHOOL_NAMES[s])
	return " / ".join(labels)


static func scroll_multiplier(level: int) -> float:
	return pow(SCROLL_BASE_MULT, float(maxi(level, 1) - 1))


static func best_level(scrolls: Array[int], schools: Array[int]) -> int:
	var top: int = 1
	for s: int in schools:
		if s >= 0 and s < scrolls.size():
			top = maxi(top, scrolls[s])
	return top


static func hp_gain(school: int, new_level: int) -> float:
	if school < 0 or school >= HP_CURVES.size() or new_level <= 1:
		return 0.0
	var curve: Array = HP_CURVES[school]
	var index: int = clampi(new_level - 2, 0, curve.size() - 1)
	return float(curve[index])


static func synergy_multiplier(
	affixes: Array[StringName], oiled: bool, burning: bool, marked: bool,
	frosted: bool, stunned: bool, behind: bool
) -> float:
	var factor: float = 1.0
	for id: StringName in affixes:
		match id:
			VS_OIL:
				if oiled:
					factor *= 1.60
			VS_BURN:
				if burning:
					factor *= 1.60
			VS_BLOSSOM:
				if marked:
					factor *= 1.50
			VS_FROST:
				if frosted or stunned:
					factor *= 1.75
			VS_BEHIND:
				if behind:
					factor *= 1.50
	return factor


static func eligible_synergies(item_id: StringName) -> Array[StringName]:
	match item_id:
		Weapons.WARDEN, Weapons.MIRROR:
			return [COAT_OIL, INFLICT_BURN, INFLICT_FROST, SPREAD_WISP, VS_OIL, VS_BURN, VS_BLOSSOM, VS_FROST]
		Weapons.OFF_ID:
			return [COAT_OIL, INFLICT_BURN, INFLICT_FROST, SPREAD_WISP]
		Gadgets.BOMB:
			return [COAT_OIL, INFLICT_BURN, INFLICT_FROST, SPREAD_WISP, VS_OIL, VS_BURN, VS_BLOSSOM, VS_FROST]
		Gadgets.LANTERN:
			return [COAT_OIL, INFLICT_BURN, INFLICT_FROST, VS_OIL, VS_BURN, VS_BLOSSOM, VS_FROST, VS_BEHIND]
		Gadgets.SEAL:
			return [COAT_OIL, INFLICT_BURN, INFLICT_FROST, SPREAD_WISP, VS_OIL, VS_BURN, VS_FROST]
	if item_id in Weapons.OFFENSE:
		return ALL.duplicate()
	return []


static func valid_item_synergies(item_id: StringName, items: Variant, max_count: int = 2) -> bool:
	if not valid_synergies(items, max_count):
		return false
	var pool: Array[StringName] = eligible_synergies(item_id)
	for item: Variant in items:
		if StringName(item) not in pool:
			return false
	return true


static func normalize_legacy_synergies(item_id: StringName, items: Array[StringName]) -> Array[StringName]:
	var pool: Array[StringName] = eligible_synergies(item_id)
	if pool.is_empty():
		return []
	var result: Array[StringName] = []
	for id: StringName in items:
		var chosen: StringName = id
		if chosen not in pool:
			match chosen:
				VS_BEHIND, VS_BLOSSOM:
					chosen = VS_BURN if VS_BURN in pool else pool[0]
				SPREAD_WISP:
					chosen = INFLICT_BURN if INFLICT_BURN in pool else pool[0]
				_:
					chosen = pool[0]
		if chosen in pool and not result.has(chosen):
			result.append(chosen)
	return result


static func roll_weapon_synergies(rng: RandomNumberGenerator, rank: int, weapon_id: StringName = Weapons.MAIN_ID) -> Array[StringName]:
	if rank <= 0:
		return []
	var pool: Array[StringName] = eligible_synergies(weapon_id)
	if pool.is_empty():
		return []
	if rank == 1:
		return [pool[rng.randi_range(0, pool.size() - 1)]]
	# +2 superb gear always pairs one eligible trigger with one eligible synergy payoff.
	var trigs: Array[StringName] = []
	var bons: Array[StringName] = []
	for id: StringName in pool:
		if id in TRIGGERS:
			trigs.append(id)
		elif id in BONUSES:
			bons.append(id)
	if trigs.is_empty() or bons.is_empty():
		return [pool[rng.randi_range(0, pool.size() - 1)]]
	return [trigs[rng.randi_range(0, trigs.size() - 1)], bons[rng.randi_range(0, bons.size() - 1)]]


static func roll_gadget_synergy(rng: RandomNumberGenerator, gadget_id: StringName) -> Array[StringName]:
	var pool: Array[StringName] = eligible_synergies(gadget_id)
	if pool.is_empty():
		return []
	var picks: Array[StringName] = []
	match gadget_id:
		Gadgets.BOMB:
			picks = [COAT_OIL, INFLICT_BURN, INFLICT_FROST, SPREAD_WISP]
		Gadgets.SEAL:
			picks = [INFLICT_FROST, INFLICT_BURN, VS_OIL, SPREAD_WISP]
		_:
			picks = [COAT_OIL, VS_BURN, VS_BLOSSOM, INFLICT_FROST, VS_BEHIND]
	var valid_picks: Array[StringName] = []
	for id: StringName in picks:
		if id in pool:
			valid_picks.append(id)
	if valid_picks.is_empty():
		valid_picks = pool
	return [valid_picks[rng.randi_range(0, valid_picks.size() - 1)]]


static func roll_m35_legacy_gadget(rng: RandomNumberGenerator, gadget_id: StringName) -> Array[StringName]:
	if gadget_id == Gadgets.BOMB:
		var picks: Array[StringName] = [COAT_OIL, INFLICT_BURN, INFLICT_FROST]
		return [picks[rng.randi_range(0, picks.size() - 1)]]
	if gadget_id == Gadgets.SEAL:
		var picks: Array[StringName] = [INFLICT_FROST, INFLICT_BURN, VS_OIL]
		return [picks[rng.randi_range(0, picks.size() - 1)]]
	var picks: Array[StringName] = [COAT_OIL, VS_BURN, VS_BLOSSOM, INFLICT_FROST]
	return [picks[rng.randi_range(0, picks.size() - 1)]]


static func valid_synergies(items: Variant, max_count: int = 2) -> bool:
	if not items is Array or items.size() > max_count:
		return false
	var seen: Dictionary[StringName, bool] = {}
	for item: Variant in items:
		if not (item is String or item is StringName):
			return false
		var id := StringName(item)
		if id not in ALL or seen.has(id):
			return false
		seen[id] = true
	return true


static func reforge_cost(count: int) -> int:
	return mini(85, 25 + maxi(count, 0) * 15)


static func describe_list(items: Array[StringName]) -> String:
	if items.is_empty():
		return ""
	var parts: PackedStringArray = []
	for id: StringName in items:
		if NAMES.has(id):
			parts.append(NAMES[id])
	return " · ".join(parts)
