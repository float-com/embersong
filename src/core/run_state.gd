extends RefCounted

const Constants = preload("res://src/core/combat_constants.gd")
const CombatMath = preload("res://src/core/combat_math.gd")
const WeaponCatalog = preload("res://src/core/weapon_catalog.gd")
const OutfitCatalog = preload("res://src/core/outfit_catalog.gd")

var max_hp: float
var hp: float
var energy: float = 0.0
var rally: float = 0.0
var rally_left: float = 0.0
var skill_left: float = 0.0
var skill_cd: float = 0.0
var skill_bonus: float = 0.0
var dash_cd: float = 0.0
var parry_cd: float = 0.0
var parry_crit_left: float = 0.0
var outfit_id: StringName = OutfitCatalog.DEFAULT_ID
var weapon_slots: Array[StringName] = WeaponCatalog.default_slots()

func _init(maximum_hp: float = 100.0) -> void:
	max_hp = maxf(maximum_hp, 1.0)
	hp = max_hp


func reset() -> void:
	hp = max_hp
	energy = 0.0
	rally = 0.0
	rally_left = 0.0
	skill_left = 0.0
	skill_cd = 0.0
	skill_bonus = 0.0
	dash_cd = 0.0
	parry_cd = 0.0
	parry_crit_left = 0.0


func tick(delta: float) -> void:
	skill_left = _count_down(skill_left, delta)
	skill_cd = _count_down(skill_cd, delta)
	dash_cd = _count_down(dash_cd, delta)
	parry_cd = _count_down(parry_cd, delta)
	parry_crit_left = _count_down(parry_crit_left, delta)
	rally_left = _count_down(rally_left, delta)
	if rally_left == 0.0:
		rally = 0.0


func is_low_hp() -> bool:
	return hp <= max_hp * Constants.LOW_HP_THRESHOLD


func skill_active() -> bool:
	return skill_left > 0.0


func activate_skill() -> bool:
	if skill_cd > 0.0 or skill_active() or hp <= 0.0:
		return false
	hp = maxf(1.0, hp * (1.0 - Constants.SKILL_HP_COST))
	rally = minf(rally, max_hp - hp)
	skill_left = Constants.SKILL_DURATION
	skill_cd = Constants.SKILL_COOLDOWN
	skill_bonus = 0.0
	return true


func receive_damage(amount: float) -> float:
	var lost: float = clampf(amount, 0.0, hp)
	if lost <= 0.0:
		return 0.0
	hp -= lost
	rally = minf(rally + lost, max_hp - hp)
	rally_left = Constants.RALLY_DURATION
	return lost


func recover_rally(amount: float) -> float:
	if hp <= 0.0 or rally_left <= 0.0:
		return 0.0
	var recovered: float = minf(maxf(amount, 0.0), rally * Constants.RALLY_RECOVERY)
	recovered = heal(recovered)
	rally = maxf(rally - recovered / Constants.RALLY_RECOVERY, 0.0)
	return recovered


func heal(amount: float) -> float:
	var healed: float = clampf(amount, 0.0, max_hp - hp)
	hp += healed
	return healed


func gain_energy(amount: float) -> void:
	energy = clampf(energy + amount, 0.0, Constants.ULTIMATE_ENERGY)


func perfect_parry() -> void:
	parry_cd = 0.0
	parry_crit_left = Constants.PARRY_CRIT_TIME
	gain_energy(Constants.PARRY_CHARGE)


func consume_parry_critical() -> bool:
	if parry_crit_left <= 0.0:
		return false
	parry_crit_left = 0.0
	return true


func on_kill() -> void:
	if skill_active():
		var extension: float = minf(Constants.SKILL_KILL_BONUS, Constants.SKILL_KILL_CAP - skill_bonus)
		skill_bonus += extension
		skill_left += extension


func activate_ultimate(targets: int) -> float:
	if energy < Constants.ULTIMATE_ENERGY or hp <= 0.0:
		return -1.0
	energy = 0.0
	var healed: float = heal(CombatMath.ultimate_heal(max_hp, targets, is_low_hp()))
	rally = minf(rally, max_hp - hp)
	return healed


static func _count_down(value: float, delta: float) -> float:
	var remaining: float = value - maxf(delta, 0.0)
	return remaining if remaining > CombatMath.TICK_EPSILON else 0.0
