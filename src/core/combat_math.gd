extends RefCounted

const Constants = preload("res://src/core/combat_constants.gd")
const FrameData = preload("res://src/core/frame_data.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const TICK_EPSILON: float = 0.00001


# Elemental / status ecology shared by headless tests and live enemies.
class StatusState extends RefCounted:
	var oil_left: float = 0.0
	var burn_left: float = 0.0
	var burn_tick: float = 0.0
	var frost_left: float = 0.0

	func clear() -> void:
		oil_left = 0.0
		burn_left = 0.0
		burn_tick = 0.0
		frost_left = 0.0

	func oiled() -> bool:
		return oil_left > TICK_EPSILON

	func burning() -> bool:
		return burn_left > TICK_EPSILON

	func frosted() -> bool:
		return frost_left > TICK_EPSILON

	func apply_oil() -> void:
		oil_left = Synergy.OIL_DURATION

	func apply_burn() -> bool:
		var ignited: bool = oiled()
		if burn_left <= TICK_EPSILON:
			burn_tick = Synergy.BURN_INTERVAL
		burn_left = Synergy.BURN_DURATION
		return ignited

	func apply_frost() -> void:
		frost_left = Synergy.FROST_DURATION

	func try_ignite() -> bool:
		if not oiled():
			return false
		oil_left = 0.0
		apply_burn()
		return true

	func consume_shatter() -> float:
		if not frosted():
			return 1.0
		frost_left = 0.0
		return Synergy.SHATTER_BONUS

	func speed_scale() -> float:
		return Synergy.FROST_SLOW if frosted() else 1.0

	func tick(delta: float) -> float:
		if delta <= 0.0:
			return 0.0
		oil_left = maxf(0.0, oil_left - delta)
		frost_left = maxf(0.0, frost_left - delta)
		if burn_left <= TICK_EPSILON:
			burn_left = 0.0
			burn_tick = 0.0
			return 0.0
		var elapsed: float = minf(delta, burn_left)
		var damage: float = 0.0
		burn_tick -= elapsed
		burn_left -= elapsed
		while burn_tick <= TICK_EPSILON:
			damage += Synergy.BURN_TICK_DAMAGE * (1.25 if oiled() else 1.0)
			burn_tick += Synergy.BURN_INTERVAL
		if burn_left <= TICK_EPSILON:
			burn_left = 0.0
			burn_tick = 0.0
		return damage


static func scroll_multiplier(level: int) -> float:
	return Synergy.scroll_multiplier(level)

# Refreshes the mark without delaying an already scheduled pulse.
class Blossom extends RefCounted:
	var stacks: int = 0
	var time_left: float = 0.0
	var until_tick: float = 0.0

	func apply(limit: int = Constants.BLOSSOM_STACK_CAP) -> void:
		if stacks == 0:
			until_tick = Constants.BLOSSOM_INTERVAL
		stacks = mini(stacks + 1, limit)
		time_left = Constants.BLOSSOM_DURATION

	func clear() -> void:
		stacks = 0
		time_left = 0.0
		until_tick = 0.0

	func tick(delta: float) -> float:
		if stacks == 0 or delta <= 0.0:
			return 0.0
		var elapsed: float = minf(delta, time_left)
		var damage: float = 0.0
		until_tick -= elapsed
		time_left -= elapsed
		while until_tick <= TICK_EPSILON:
			damage += float(stacks) * Constants.BLOSSOM_STACK_DAMAGE
			until_tick += Constants.BLOSSOM_INTERVAL
		if time_left <= TICK_EPSILON:
			clear()
		return damage


static func fire_damage(base: float, empowered: bool, low_hp: bool) -> float:
	var bonus: float = 0.0
	if empowered:
		bonus += Constants.SKILL_FIRE_BONUS
	if low_hp:
		bonus += Constants.LOW_HP_FIRE_BONUS
	return maxf(base, 0.0) * (1.0 + bonus)


static func main_damage(base: float, empowered: bool, low_hp: bool, critical: bool) -> float:
	var damage: float = fire_damage(base, empowered, low_hp) if empowered else maxf(base, 0.0)
	return damage * Constants.CRIT_MULTIPLIER if critical else damage


static func is_spear_critical(stage: int, low_hp: bool, parry_critical: bool) -> bool:
	return parry_critical or (low_hp and (stage == 3 or stage == FrameData.DIVE_STAGE))


static func attack_speed(low_hp: bool) -> float:
	return 1.0 + Constants.LOW_HP_SPEED_BONUS if low_hp else 1.0


static func ultimate_damage(base: float, low_hp: bool) -> float:
	if low_hp:
		return maxf(base, 0.0) * (1.0 + Constants.ULTIMATE_LOW_HP_DAMAGE_BONUS)
	return maxf(base, 0.0)


static func ultimate_heal(max_hp: float, targets: int, low_hp: bool) -> float:
	var heal_multiplier: float = Constants.ULTIMATE_LOW_HP_HEAL_MULTIPLIER if low_hp else 1.0
	return (
		maxf(max_hp, 0.0) * float(clampi(targets, 0, Constants.ULTIMATE_HEAL_CAP))
		* Constants.ULTIMATE_HEAL_PER_TARGET * heal_multiplier
	)


static func wall_slam_damage(previous_damage: float, speed: float) -> float:
	if absf(speed) < Constants.WALL_SLAM_SPEED:
		return 0.0
	return maxf(previous_damage, 0.0) * Constants.WALL_SLAM_DAMAGE
