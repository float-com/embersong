extends RefCounted

const BOMB: StringName = &"ghost_bomb"
const LANTERN: StringName = &"wisp_lantern"
const SEAL: StringName = &"blossom_seal"
const ALL: Array[StringName] = [BOMB, LANTERN, SEAL]
const COOLDOWNS: Dictionary[StringName, float] = {BOMB: 7.0, LANTERN: 11.0, SEAL: 8.0}
const NAMES: Dictionary[StringName, String] = {
	BOMB: "蹦跳幽灵爆弹", LANTERN: "往生鬼火灯笼", SEAL: "血梅引爆符"
}
const SHORT: Dictionary[StringName, String] = {BOMB: "幽灵弹", LANTERN: "鬼火灯", SEAL: "引爆符"}
const DETAILS: Dictionary[StringName, String] = {
	BOMB: "落地弹起一次，撞敌或再次落地时爆燃。\n波及的敌人附上一层血梅香。",
	LANTERN: "唤出一盏随行灯笼，持续 9 秒。\n它会自动发射追踪鬼火。",
	SEAL: "引爆全室血梅香，层数越高伤害越高。\n相邻爆炸可叠加，波及的敌人会眩晕。"
}
const LANTERN_DURATION: float = 9.0
const SHOT_INTERVAL: float = 0.78
const BLAST_RADIUS: float = 58.0
const CHAIN_RADIUS: float = 54.0
const STUN: float = 1.20


static func seal_damage(stacks: int, direct: bool) -> float:
	return float(stacks) * (22.0 if direct else 10.0)
