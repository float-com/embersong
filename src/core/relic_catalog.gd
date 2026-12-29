extends RefCounted
## One card from each school. Every effect is evaluated by live combat code.

const RAGE: StringName = &"ember_heart"
const DANCE: StringName = &"long_dance"
const IMPACT: StringName = &"cracked_stone"
const BLOOM: StringName = &"five_petals"
const HASTE: StringName = &"swift_charms"
const MIRROR: StringName = &"twin_reflection"
const LIFE: StringName = &"life_return"
const RALLY: StringName = &"second_wind"
const GUARD: StringName = &"gentle_rain"
const SCHOOLS: Array[String] = ["赤炎", "幽冥", "往生"]
const IDS: Array[StringName] = [RAGE, DANCE, IMPACT, BLOOM, HASTE, MIRROR, LIFE, RALLY, GUARD]
const NAMES: Dictionary[StringName, String] = {
	RAGE: "朱砂心", DANCE: "长明蝶", IMPACT: "碎碑钉",
	BLOOM: "五瓣梅", HASTE: "走马灯", MIRROR: "照魂镜",
	LIFE: "回春结", RALLY: "续命契", GUARD: "听雨铃"
}
const DETAILS: Dictionary[StringName, String] = {
	RAGE: "半血时暴击伤害再加 45%",
	DANCE: "蝶舞每次击杀续时 1.6 秒",
	IMPACT: "敌人撞墙追加伤害翻倍",
	BLOOM: "血梅香上限增至 5 层",
	HASTE: "战术副技能冷却缩短 30%",
	MIRROR: "完美弹反充能翻倍",
	LIFE: "击杀回复 4% 最大生命",
	RALLY: "橙血保留 4.5 秒，可吸回 90%",
	GUARD: "完美弹反回复 6% 最大生命"
}


static func draw(rng: RandomNumberGenerator, owned: Array[StringName] = []) -> Array[StringName]:
	var result: Array[StringName] = []
	for school: int in SCHOOLS.size():
		var pool: Array[StringName] = []
		for index: int in 3:
			var id: StringName = IDS[school * 3 + index]
			if not owned.has(id):
				pool.append(id)
		if not pool.is_empty():
			result.append(pool[rng.randi_range(0, pool.size() - 1)])
	return result
