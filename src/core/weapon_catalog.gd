extends RefCounted

const FrameData = preload("res://src/core/frame_data.gd")

const MAIN_ID: StringName = &"staff_of_homa"
const OFF_ID: StringName = &"wangsheng_umbrella"
const SLOT_COUNT: int = 2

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

	func _init(
		weapon_id: StringName, label: String, detail: String, critical: String,
		stages: Array[FrameData.Attack], air_attack: FrameData.Attack,
		parry_attack: FrameData.Attack, damage: float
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


static func get_weapon(id: StringName) -> Weapon:
	match id:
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
	# M1 always equips both items. Retain their saved order, falling back
	# to a complete, playable pair if the equipment list is damaged.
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
