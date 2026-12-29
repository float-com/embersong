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
const TRAIL: StringName = &"ember_path"
const FRENZY: StringName = &"blood_dance"
const RIFT: StringName = &"sunder"
const PLAGUE: StringName = &"plum_plague"
const TRINITY: StringName = &"three_wisps"
const EROSION: StringName = &"soul_erosion"
const COUPON: StringName = &"last_voucher"
const PAPER: StringName = &"paper_ward"
const FEAST: StringName = &"spirit_feast"
const SCHOOLS: Array[String] = ["赤炎", "幽冥", "往生"]
# The seed stream for old saves depends on both this order and three draws.
const LEGACY_IDS: Array[StringName] = [RAGE, DANCE, IMPACT, BLOOM, HASTE, MIRROR, LIFE, RALLY, GUARD]
const IDS: Array[StringName] = [
	RAGE, DANCE, IMPACT, TRAIL, FRENZY, RIFT,
	BLOOM, HASTE, MIRROR, PLAGUE, TRINITY, EROSION,
	LIFE, RALLY, GUARD, COUPON, PAPER, FEAST
]
const NAMES: Dictionary[StringName, String] = {
	RAGE: "朱砂心", DANCE: "长明蝶", IMPACT: "碎碑钉",
	BLOOM: "五瓣梅", HASTE: "走马灯", MIRROR: "照魂镜",
	LIFE: "回春结", RALLY: "续命契", GUARD: "听雨铃",
	TRAIL: "赤蝶火径", FRENZY: "燃血狂舞", RIFT: "裂地枪魂",
	PLAGUE: "红梅瘟疫", TRINITY: "三途鬼火", EROSION: "蚀魂印",
	COUPON: "往生堂七折券", PAPER: "替身纸人", FEAST: "幽冥大盛"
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
	GUARD: "完美弹反回复 6% 最大生命",
	TRAIL: "化蝶留下 2.5 秒灼烧火径",
	FRENZY: "蝶舞前 2 秒霸体，攻速 +20%",
	RIFT: "赤炎落枪地裂与冲击波范围翻倍",
	PLAGUE: "带印敌人阵亡时爆破，传染两层血梅香",
	TRINITY: "完美弹反引出三枚追魂鬼火",
	EROSION: "引爆符使目标 3 秒内承伤 +25%",
	COUPON: "每局一次免死，保留 1 血并无敌 2 秒",
	PAPER: "初入战斗房获得一张挡伤纸人",
	FEAST: "安神秘法全程无敌，范围 +35%"
}


static func school_of(id: StringName) -> int:
	return IDS.find(id) / 6


static func draw(rng: RandomNumberGenerator, owned: Array[StringName] = [], legacy: bool = false) -> Array[StringName]:
	var catalog: Array[StringName] = LEGACY_IDS if legacy else IDS
	var per_school: int = 3 if legacy else 6
	var result: Array[StringName] = []
	for school: int in SCHOOLS.size():
		var pool: Array[StringName] = []
		for index: int in per_school:
			var id: StringName = catalog[school * per_school + index]
			if not owned.has(id):
				pool.append(id)
		if not pool.is_empty():
			result.append(pool[rng.randi_range(0, pool.size() - 1)])
	return result
