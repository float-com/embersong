extends RefCounted
## Complete catalog of Hu Tao's 8 outfits (8-slot semantic palette, particles,
## afterimage, companion bow & accessories, portrait presentation, unlock rules).

const DEFAULT_ID: StringName = &"wangsheng_director"
const TRIAL_ID: StringName = &"snow_plum"
const NETHER_ID: StringName = &"nether_wisp"
const LANTERN_ID: StringName = &"lantern_gilded"
const ECLIPSE_ID: StringName = &"crimson_eclipse"
const SHRINE_ID: StringName = &"plum_shrine"
const PAJAMAS_ID: StringName = &"cozy_pajamas"
const REINDEER_ID: StringName = &"reindeer_bell"
const SLOT_COUNT: int = 8

const ALL_IDS: Array[StringName] = [
	DEFAULT_ID, TRIAL_ID, NETHER_ID, LANTERN_ID,
	ECLIPSE_ID, SHRINE_ID, PAJAMAS_ID, REINDEER_ID,
]

# Mid-tone semantic mask samples for an external sprite. The green channel
# encodes shade (97 shadow, 159 mid-tone, 222 highlight).
const SOURCE_PALETTE: Array[Color] = [
	Color8(24, 159, 253), Color8(54, 159, 253), Color8(84, 159, 253), Color8(114, 159, 253),
	Color8(144, 159, 253), Color8(174, 159, 253), Color8(204, 159, 253), Color8(234, 159, 253),
]

# Slot mapping:
# 0 = coat/hat primary, 1 = crimson sash/plum accent, 2 = hair/trim shadow,
# 3 = inner robe/lining, 4 = gold emblem/buttons/trim, 5 = tassel/bow/collar,
# 6 = Homa spear flame / primary ember, 7 = highlight flame / secondary flare.
const DIRECTOR_COLORS: Array[Color] = [
	Color8(62, 40, 45), Color8(227, 43, 36), Color8(118, 66, 74), Color8(63, 43, 52),
	Color8(230, 175, 102), Color8(187, 37, 39), Color8(255, 73, 27), Color8(255, 131, 53),
]
const SNOW_COLORS: Array[Color] = [
	Color8(192, 197, 221), Color8(236, 72, 117), Color8(105, 70, 103), Color8(232, 238, 247),
	Color8(255, 217, 153), Color8(167, 72, 107), Color8(255, 170, 185), Color8(248, 137, 184),
]
const NETHER_COLORS: Array[Color] = [
	Color8(36, 62, 82), Color8(64, 214, 206), Color8(72, 95, 118), Color8(48, 76, 98),
	Color8(168, 238, 232), Color8(46, 154, 174), Color8(74, 236, 224), Color8(138, 250, 242),
]
const LANTERN_COLORS: Array[Color] = [
	Color8(38, 36, 52), Color8(244, 178, 64), Color8(94, 78, 92), Color8(56, 50, 74),
	Color8(255, 224, 122), Color8(216, 124, 42), Color8(255, 194, 74), Color8(255, 232, 146),
]
const ECLIPSE_COLORS: Array[Color] = [
	Color8(46, 22, 30), Color8(216, 26, 54), Color8(88, 36, 48), Color8(32, 16, 26),
	Color8(244, 112, 88), Color8(162, 20, 42), Color8(255, 42, 62), Color8(255, 110, 96),
]
const SHRINE_COLORS: Array[Color] = [
	Color8(232, 218, 214), Color8(214, 52, 72), Color8(146, 86, 96), Color8(248, 240, 236),
	Color8(246, 186, 142), Color8(224, 78, 98), Color8(255, 132, 154), Color8(255, 186, 168),
]
const PAJAMAS_COLORS: Array[Color] = [
	Color8(148, 112, 88), Color8(238, 168, 108), Color8(102, 76, 62), Color8(226, 204, 176),
	Color8(248, 218, 154), Color8(198, 114, 82), Color8(255, 176, 108), Color8(255, 216, 148),
]
const REINDEER_COLORS: Array[Color] = [
	Color8(152, 36, 46), Color8(242, 210, 118), Color8(96, 54, 48), Color8(234, 228, 224),
	Color8(255, 222, 104), Color8(62, 132, 86), Color8(255, 96, 78), Color8(255, 220, 146),
]


class Outfit extends RefCounted:
	var id: StringName
	var display_name: String
	var subtitle: String
	var palette: PackedColorArray
	var afterimage_color: Color
	var particle_color: Color
	var bow_color: Color
	var portrait_tint: Color
	var unlock_condition: String
	var training_trial: bool
	var accessory_id: StringName
	var portrait_id: StringName

	func _init(
		outfit_id: StringName, label: String, note: String, colors: Array[Color], afterimage: Color,
		particle: Color, bow: Color, p_tint: Color, condition: String, trial: bool,
		accessory: StringName, portrait: StringName
	) -> void:
		id = outfit_id
		display_name = label
		subtitle = note
		palette = PackedColorArray(colors)
		afterimage_color = afterimage
		particle_color = particle
		bow_color = bow
		portrait_tint = p_tint
		unlock_condition = condition
		training_trial = trial
		accessory_id = accessory
		portrait_id = portrait


static var _catalog: Dictionary[StringName, Outfit] = {}


static func _ensure_catalog() -> void:
	if not _catalog.is_empty():
		return
	var entries: Array[Outfit] = [
		Outfit.new(
			DEFAULT_ID, "往生堂堂主", "黑红金边 · 朱砂赤蝶", DIRECTOR_COLORS,
			Color8(255, 90, 49), Color8(255, 127, 51), Color8(227, 44, 39), Color.WHITE,
			"初始装束", false, &"", &"hu_tao_portrait"
		),
		Outfit.new(
			TRIAL_ID, "宿雪桃红", "素雪白金 · 绯红寒梅", SNOW_COLORS,
			Color8(246, 156, 216), Color8(255, 166, 196), Color8(232, 88, 125), Color.WHITE,
			"首次通关无妄坡（练功庭院可提前试穿）", true, &"", &"hu_tao_snow"
		),
		Outfit.new(
			NETHER_ID, "幽冥青焰", "黛青暗纹 · 幽蓝鬼火", NETHER_COLORS,
			Color8(78, 232, 224), Color8(118, 246, 240), Color8(58, 186, 204), Color("#c2f4ff"),
			"成就「弹反宗师」：累计完成 30 次完美弹反", false, &"wisp_halo", &"hu_tao_portrait"
		),
		Outfit.new(
			LANTERN_ID, "海灯鎏金", "玄墨锦袍 · 暖金灯辉", LANTERN_COLORS,
			Color8(255, 204, 88), Color8(255, 222, 126), Color8(244, 174, 58), Color("#ffefc6"),
			"首次实际踏入「海灯密室」", false, &"lantern_spark", &"hu_tao_portrait"
		),
		Outfit.new(
			ECLIPSE_ID, "血月赤蝶", "血黑战衣 · 猩红熔焰", ECLIPSE_COLORS,
			Color8(255, 48, 72), Color8(255, 96, 84), Color8(204, 24, 52), Color("#ffc4ca"),
			"亲手击败双阶段 Boss「无妄煞影」", false, &"eclipse_crest", &"hu_tao_portrait"
		),
		Outfit.new(
			SHRINE_ID, "绯樱巫女", "赤白巫衣 · 粉金落梅", SHRINE_COLORS,
			Color8(255, 146, 172), Color8(255, 192, 176), Color8(224, 72, 96), Color("#ffe4eb"),
			"隐藏成就「大丘丘病了…」：同槽集齐三块碑文", false, &"shrine_petal", &"hu_tao_snow"
		),
		Outfit.new(
			PAJAMAS_ID, "堂主摸鱼装", "暖茶睡袍 · 睡帽小幽灵", PAJAMAS_COLORS,
			Color8(255, 196, 134), Color8(255, 222, 166), Color8(218, 138, 94), Color("#ffebd4"),
			"隐藏成就「别看我，在摸鱼」：前厅彩蛋解锁", false, &"sleep_cap", &"hu_tao_snow"
		),
		Outfit.new(
			REINDEER_ID, "冬夜铃鹿", "暖红金铃 · 雪花赤焰", REINDEER_COLORS,
			Color8(255, 114, 92), Color8(255, 226, 148), Color8(248, 208, 96), Color("#ffe8d6"),
			"隐藏成就「刀尖上的堂主」：低血斩杀精英或 Boss", false, &"jingle_bell", &"hu_tao_snow"
		),
	]
	for item: Outfit in entries:
		_catalog[item.id] = item


static func has_outfit(id: StringName) -> bool:
	_ensure_catalog()
	return _catalog.has(id)


static func get_outfit(id: StringName) -> Outfit:
	_ensure_catalog()
	return _catalog.get(id, _catalog[DEFAULT_ID])


static func all_outfits() -> Array[Outfit]:
	_ensure_catalog()
	var list: Array[Outfit] = []
	for id: StringName in ALL_IDS:
		list.append(_catalog[id])
	return list


static func valid_id_string(raw: Variant) -> bool:
	if not raw is String:
		return false
	return has_outfit(StringName(raw))


static func cycle(id: StringName, unlocked: Array = []) -> StringName:
	# Always preserve DEFAULT_ID <-> TRIAL_ID first for M1/M3.5.3 courtyard expectations,
	# then allow cycling any additionally unlocked outfits in training!
	var pool: Array[StringName] = [DEFAULT_ID, TRIAL_ID]
	for raw: Variant in unlocked:
		var oid := StringName(raw)
		if has_outfit(oid) and not pool.has(oid):
			pool.append(oid)
	var idx: int = pool.find(id)
	if idx < 0:
		return TRIAL_ID if id != TRIAL_ID else DEFAULT_ID
	return pool[(idx + 1) % pool.size()]
