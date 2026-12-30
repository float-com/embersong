extends RefCounted

const FrameData = preload("res://src/core/frame_data.gd")

const MAIN_ID: StringName = &"staff_of_homa"
const OFF_ID: StringName = &"wangsheng_umbrella"
const BANE: StringName = &"dragons_bane"
const BLADES: StringName = &"butterfly_blades"
const FAN: StringName = &"plum_fan"
const SCYTHE: StringName = &"soul_scythe"
const MAINS: Array[StringName] = [MAIN_ID, BANE, BLADES, FAN, SCYTHE]
const SLOT_COUNT: int = 2

const BLOSSOM: StringName = &"petal"
const SUNDER: StringName = &"sunder"
const CRUEL: StringName = &"cruel"
const SWIFT: StringName = &"swift"
const REAPER: StringName = &"reaper"
const AFFIXES: Array[StringName] = [BLOSSOM, SUNDER, CRUEL, SWIFT, REAPER]
const MOD_NAMES: Dictionary[StringName, String] = {
	&"": "", BLOSSOM: "血梅延伸", SUNDER: "破盾", CRUEL: "暴伤", SWIFT: "疾锋", REAPER: "引魂"
}
const MOD_RULES: Dictionary[StringName, String] = {
	&"": "", BLOSSOM: "命中有 25% 概率附血梅香", SUNDER: "对盾卫伤害与削韧 +50%",
	CRUEL: "暴击伤害 +30%", SWIFT: "前后摇缩短 10%", REAPER: "击杀多得 2 魂币"
}
const QUALITY: Array[String] = ["", "+1 精炼", "+2 绝品"]
const POWER: Array[float] = [1.0, 1.18, 1.35]


static func valid_roll(id: StringName, rank: int, affix: StringName) -> bool:
	if rank == 0:
		return affix == &""
	return rank in [1,2] and affix in AFFIXES and id in MAINS


static func refine(base: float, rank: int, affix: StringName, critical: bool, vs_shield: bool) -> float:
	var amount: float = base * POWER[rank]
	if critical and affix == CRUEL:
		amount *= 1.30
	if vs_shield and affix == SUNDER:
		amount *= 1.50
	return amount


# Resolved for each victim, not for the entire swing. A single cleave can
# execute an injured enemy and still deal ordinary damage to its neighbour.
class Contact extends RefCounted:
	var low_hp: bool = false
	var forced: bool = false
	var marked: bool = false
	var behind: bool = false
	var point_blank: bool = false
	var returning: bool = false
	var remaining: float = 1.0
	var stunned: bool = false


static func is_critical(id: StringName, stage: int, hit: Contact) -> bool:
	if id not in MAINS:
		return false
	if hit.forced:
		return true
	match id:
		MAIN_ID: return hit.low_hp and stage in [3, FrameData.DIVE_STAGE]
		BANE: return hit.marked
		BLADES: return hit.behind
		FAN: return hit.point_blank or hit.returning
		SCYTHE: return hit.remaining <= 0.40 or hit.stunned
	return false

class Weapon extends RefCounted:
	var id: StringName
	var display_name: String
	var description: String
	var critical_rule: String
	var attack_count: int
	var attacks: Array[FrameData.Attack]
	var aerial: FrameData.Attack
	var guard: FrameData.Attack
	var base_damage: float
	var poses: Array[int]
	var swing_cue: StringName
	var effect: StringName

	func _init(
		weapon_id: StringName, label: String, detail: String, critical: String,
		stages: Array[FrameData.Attack], air_attack: FrameData.Attack,
		parry_attack: FrameData.Attack, damage: float,
		pose_keys: Array[int] = [], cue: StringName = &"swing", arc: StringName = &""
	) -> void:
		id = weapon_id
		display_name = label
		description = detail
		critical_rule = critical
		attacks = stages
		attack_count = attacks.size()
		aerial = air_attack
		guard = parry_attack
		base_damage = damage
		poses = pose_keys
		swing_cue = cue
		effect = arc

	func pose(stage: int) -> StringName:
		return StringName("attack_%d" % (stage if poses.is_empty() else poses[stage - 1]))

	func combo_seconds() -> float:
		var seconds: float = 0.0
		for attack: FrameData.Attack in attacks:
			seconds += attack.duration()
		return seconds

	func max_reach() -> float:
		var reach: float = 0.0
		for attack: FrameData.Attack in attacks:
			reach = maxf(reach, attack.reach)
		return reach


static var _catalog: Dictionary[StringName, Weapon] = {}


static func get_weapon(id: StringName) -> Weapon:
	if not _catalog.has(id):
		var item: Weapon = _create(id)
		if item != null:
			_catalog[id] = item
	return _catalog.get(id)


static func _universal_dive() -> FrameData.Attack:
	return FrameData.Attack.new(6, 5, 11, 1.35, 42.0, 26.0, Vector2(98.0, -90.0), 0.0, 32.0)


static func _create(id: StringName) -> Weapon:
	match id:
		BANE:
			return Weapon.new(BANE, "匣里灭辰", "短柄快枪，四连追刺。", "命中带血梅香的目标必暴。", [
				FrameData.Attack.new(3, 2, 6, 1.00, 37, 22, Vector2(38, -12), 123, 10),
				FrameData.Attack.new(3, 2, 6, 1.05, 39, 24, Vector2(41, -18), 136, 10),
				FrameData.Attack.new(4, 3, 6, 1.16, 42, 30, Vector2(54, -94), 120, 13),
				FrameData.Attack.new(5, 3, 9, 1.52, 48, 28, Vector2(213, -42), 183, 22)
			], _universal_dive(), null, 10.5, [1, 3, 2, 1], &"sting", &"dragon")
		BLADES:
			return Weapon.new(BLADES, "幽冥双蝶刃", "双匕滑步，五段近身乱舞。", "从敌人背后出手必暴。", [
				FrameData.Attack.new(2, 2, 5, 1.00, 25, 29, Vector2(32, -16), 186, 8),
				FrameData.Attack.new(2, 2, 5, 1.00, 26, 30, Vector2(40, -19), 192, 8),
				FrameData.Attack.new(3, 2, 5, 1.08, 27, 32, Vector2(46, -41), 200, 9),
				FrameData.Attack.new(2, 3, 5, 1.10, 29, 35, Vector2(60, -79), 184, 9),
				FrameData.Attack.new(4, 3, 8, 1.64, 34, 36, Vector2(226, -66), 215, 20)
			], _universal_dive(), null, 8.5, [2, 1, 3, 2, 1], &"twin", &"butterfly")
		FAN:
			return Weapon.new(FAN, "赤梅折扇", "三段飞梅，穿敌折返，可边退边打。", "贴身三瓣全中或回程命中必暴。", [
				FrameData.Attack.new(5, 3, 12, 1.00, 114, 26, Vector2(13, -9), 0, 7),
				FrameData.Attack.new(6, 3, 12, 1.10, 126, 31, Vector2(16, -11), 0, 8),
				FrameData.Attack.new(8, 4, 15, 1.40, 150, 38, Vector2(28, -18), 0, 10)
			], _universal_dive(), null, 8.0, [1, 2, 3], &"flutter", &"petal")
		SCYTHE:
			return Weapon.new(SCYTHE, "往生镇魂镰", "横扫收拢，重劈破韧并击飞。", "目标眩晕或生命不高于 40% 时必暴。", [
				FrameData.Attack.new(11, 6, 16, 1.00, 68, 46, Vector2(-185, -58), 65, 32),
				FrameData.Attack.new(16, 6, 23, 1.87, 78, 65, Vector2(398, -138), 94, 90)
			], _universal_dive(), null, 28.0, [2, 3], &"reap", &"harvest")
		MAIN_ID:
			var attacks: Array[FrameData.Attack] = [
				FrameData.get_attack(1), FrameData.get_attack(2), FrameData.get_attack(3),
			]
			return Weapon.new(
				MAIN_ID, "护摩之杖", "平刺、回扫、贯刺三连，空中可施展赤炎落枪。",
				"半血时贯刺与落枪必暴，彼岸蝶舞期间攻击距离延长。",
				attacks, FrameData.get_dive(), null, 17.0
			)
		OFF_ID:
			var no_attacks: Array[FrameData.Attack] = []
			return Weapon.new(
				OFF_ID, "往生纸伞", "开伞招架，反弹鬼火或眩晕近战敌人。空中按住跳跃滑翔。",
				"完美弹反后 1.5 秒内的下一次主手攻击必暴。",
				no_attacks, null, FrameData.get_parry(), 0.0
			)
	return null


static func default_slots() -> Array[StringName]:
	return [MAIN_ID, OFF_ID]


static func restore_slots(ids: Array) -> Array[StringName]:
	# Duplicate weapons would leave a double-parasol loadout unable to attack.
	var restored: Array[StringName] = []
	if ids.size() != SLOT_COUNT:
		return default_slots()
	for item: Variant in ids:
		if not (item is String or item is StringName):
			return default_slots()
		var id := StringName(item)
		if get_weapon(id) == null or restored.has(id):
			return default_slots()
		restored.append(id)
	return restored
