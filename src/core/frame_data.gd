extends RefCounted

const Constants = preload("res://src/core/combat_constants.gd")
const DIVE_STAGE: int = 4

class Attack extends RefCounted:
	var startup: int
	var active: int
	var recovery: int
	var multiplier: float
	var reach: float
	var height: float
	var knockback: Vector2
	var advance: float
	var poise_damage: float

	func _init(
		startup_frames: int, active_frames: int, recovery_frames: int, damage_multiplier: float,
		attack_reach: float, attack_height: float, push: Vector2, forward_speed: float,
		break_power: float = 18.0
	) -> void:
		startup = startup_frames
		active = active_frames
		recovery = recovery_frames
		multiplier = damage_multiplier
		reach = attack_reach
		height = attack_height
		knockback = push
		advance = forward_speed
		poise_damage = break_power

	func total_frames() -> int:
		return startup + active + recovery

	func duration() -> float:
		return float(total_frames()) / float(Constants.PHYSICS_HZ)


static func get_attack(stage: int) -> Attack:
	match stage:
		1:
			return Attack.new(5, 3, 10, 1.0, 45.0, 25.0, Vector2(112.0, -25.0), 145.0)
		2:
			return Attack.new(6, 4, 12, 1.15, 46.0, 33.0, Vector2(160.0, -172.0), 102.0)
		3:
			return Attack.new(9, 4, 17, 1.7, 62.0, 29.0, Vector2(335.0, -24.0), 185.0, 36.0)
	return null


static func get_dive() -> Attack:
	return Attack.new(5, 6, 15, 1.85, 51.0, 32.0, Vector2(305.0, -118.0), 0.0, 43.0)


static func get_parry() -> Attack:
	return Attack.new(0, Constants.PARRY_WINDOW_FRAMES, 11, 0.0, 26.0, 30.0, Vector2.ZERO, 0.0)
