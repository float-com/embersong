extends RefCounted

const DEFAULT_ID: StringName = &"wangsheng_director"
const TRIAL_ID: StringName = &"snow_plum"
const SLOT_COUNT: int = 8

# Mid-tone semantic mask samples for an external sprite. The green channel
# encodes shade (97 shadow, 159 mid-tone, 222 highlight).
const SOURCE_PALETTE: Array[Color] = [
	Color8(24, 159, 253), Color8(54, 159, 253), Color8(84, 159, 253), Color8(114, 159, 253),
	Color8(144, 159, 253), Color8(174, 159, 253), Color8(204, 159, 253), Color8(234, 159, 253),
]
const DIRECTOR_COLORS: Array[Color] = [
	Color8(62, 40, 45), Color8(227, 43, 36), Color8(118, 66, 74), Color8(63, 43, 52),
	Color8(230, 175, 102), Color8(187, 37, 39), Color8(255, 73, 27), Color8(255, 131, 53),
]
const SNOW_COLORS: Array[Color] = [
	Color8(192, 197, 221), Color8(236, 72, 117), Color8(105, 70, 103), Color8(232, 238, 247),
	Color8(255, 217, 153), Color8(167, 72, 107), Color8(255, 170, 185), Color8(248, 137, 184),
]

class Outfit extends RefCounted:
	var id: StringName
	var display_name: String
	var palette: PackedColorArray
	var afterimage_color: Color
	var particle_color: Color
	var bow_color: Color
	var unlock_condition: String
	var training_trial: bool
	var accessory_id: StringName
	var portrait_id: StringName

	func _init(
		outfit_id: StringName, label: String, colors: Array[Color], afterimage: Color,
		particle: Color, bow: Color, condition: String, trial: bool, accessory: StringName, portrait: StringName
	) -> void:
		id = outfit_id
		display_name = label
		palette = PackedColorArray(colors)
		afterimage_color = afterimage
		particle_color = particle
		bow_color = bow
		unlock_condition = condition
		training_trial = trial
		accessory_id = accessory
		portrait_id = portrait


static func get_outfit(id: StringName) -> Outfit:
	if id == TRIAL_ID:
		return Outfit.new(
			TRIAL_ID, "宿雪桃红", SNOW_COLORS, Color8(246, 156, 216), Color8(255, 166, 196),
			Color8(232, 88, 125), "练功庭院试穿，后续以首次通关解锁。", true, &"", &"hu_tao_snow"
		)
	return Outfit.new(
		DEFAULT_ID, "往生堂堂主", DIRECTOR_COLORS, Color8(255, 90, 49), Color8(255, 127, 51),
		Color8(227, 44, 39), "初始装束", false, &"", &"hu_tao_portrait"
	)


static func cycle(id: StringName) -> StringName:
	return DEFAULT_ID if id == TRIAL_ID else TRIAL_ID
