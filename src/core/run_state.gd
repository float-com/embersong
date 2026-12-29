extends RefCounted

const Constants = preload("res://src/core/combat_constants.gd")
const CombatMath = preload("res://src/core/combat_math.gd")
const WeaponCatalog = preload("res://src/core/weapon_catalog.gd")
const OutfitCatalog = preload("res://src/core/outfit_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")

const FLASK_HEAL: float = 0.40
const CURSE_KILLS: int = 5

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
var weapon_ranks: Array[int] = [0, 0]
var weapon_mods: Array[StringName] = [&"", &""]
var proc_roll: int = 1
var streak: int = 0
var best_streak: int = 0
var paper_ready: bool = false
var coupon_used: bool = false
var armor_left: float = 0.0
var drawn_slot: int = 0
var gadget_slots: Array[StringName] = [Gadgets.BOMB, Gadgets.SEAL]
var gadget_cds: Array[float] = [0.0, 0.0]
var lantern_left: float = 0.0
var shot_left: float = 0.0
var relics: Array[StringName] = []
var coins: int = 0
var crystals: int = 0
var curse: int = 0
var flask_limit: int = 1
var flasks_remaining: int = 1

func _init(maximum_hp: float = 100.0) -> void:
	max_hp = maxf(maximum_hp, 1.0)
	hp = max_hp


func reset() -> void:
	hp = max_hp
	streak = 0
	best_streak = 0
	paper_ready = false
	coupon_used = false
	armor_left = 0.0
	energy = 0.0
	rally = 0.0
	rally_left = 0.0
	skill_left = 0.0
	skill_cd = 0.0
	skill_bonus = 0.0
	dash_cd = 0.0
	parry_cd = 0.0
	parry_crit_left = 0.0
	gadget_cds = [0.0, 0.0]
	lantern_left = 0.0
	shot_left = 0.0
	curse = 0
	flasks_remaining = flask_limit


func tick(delta: float) -> void:
	for slot: int in gadget_cds.size():
		gadget_cds[slot] = _count_down(gadget_cds[slot], delta)
	armor_left = _count_down(armor_left, delta)
	lantern_left = _count_down(lantern_left, delta)
	shot_left = _count_down(shot_left, delta)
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
	if relics.has(Relics.FRENZY):
		armor_left = Constants.CHARM_ARMOR
	skill_cd = Constants.SKILL_COOLDOWN
	skill_bonus = 0.0
	return true


func receive_damage(amount: float) -> float:
	if hp <= 0.0 or amount <= 0.0:
		return 0.0
	if paper_ready:
		paper_ready = false
		return 0.0
	streak = 0
	if curse > 0:
		amount = hp
	if amount >= hp and relics.has(Relics.COUPON) and not coupon_used:
		coupon_used = true
		var before: float = hp
		hp = 1.0
		rally = 0.0
		rally_left = 0.0
		return before - hp
	var lost: float = clampf(amount, 0.0, hp)
	if lost <= 0.0:
		return 0.0
	hp -= lost
	rally = minf(rally + lost, max_hp - hp)
	rally_left = 4.5 if relics.has(Relics.RALLY) else Constants.RALLY_DURATION
	return lost


func recover_rally(amount: float) -> float:
	if hp <= 0.0 or rally_left <= 0.0:
		return 0.0
	var rate: float = 0.90 if relics.has(Relics.RALLY) else Constants.RALLY_RECOVERY
	var recovered: float = minf(maxf(amount, 0.0), rally * rate)
	recovered = heal(recovered)
	rally = maxf(rally - recovered / rate, 0.0)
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
	gain_energy(Constants.PARRY_CHARGE * (2.0 if relics.has(Relics.MIRROR) else 1.0))
	if relics.has(Relics.GUARD):
		_sustain(0.06)


func consume_parry_critical() -> bool:
	if parry_crit_left <= 0.0:
		return false
	parry_crit_left = 0.0
	return true


func on_kill() -> void:
	streak += 1
	best_streak = maxi(best_streak, streak)
	curse = maxi(0, curse - 1)
	if hp > 0.0 and relics.has(Relics.LIFE):
		_sustain(0.04)
	if skill_active():
		var bonus: float = Constants.SKILL_KILL_BONUS * (2.0 if relics.has(Relics.DANCE) else 1.0)
		var extension: float = minf(bonus, Constants.SKILL_KILL_CAP - skill_bonus)
		skill_bonus += extension
		skill_left += extension


func _sustain(fraction: float) -> float:
	var recovered: float = heal(max_hp * fraction)
	rally = minf(rally, max_hp - hp)
	return recovered


func use_flask() -> float:
	if hp <= 0.0 or hp >= max_hp or flasks_remaining <= 0:
		return 0.0
	flasks_remaining -= 1
	return _sustain(FLASK_HEAL)


func open_curse() -> void:
	curse = CURSE_KILLS
	coins += 90
	crystals += 7


func can_equip(slot: int, id: StringName, rank: int = 0, affix: StringName = &"") -> bool:
	if slot not in [0, 1] or WeaponCatalog.get_weapon(id) == null or weapon_slots[1 - slot] == id:
		return false
	if not WeaponCatalog.valid_roll(id, rank, affix):
		return false
	return id != weapon_slots[slot] or rank > weapon_ranks[slot] or (
		rank == weapon_ranks[slot] and affix != weapon_mods[slot])


func equip_weapon(slot: int, id: StringName, rank: int = 0, affix: StringName = &"") -> bool:
	if not can_equip(slot, id, rank, affix):
		return false
	weapon_slots[slot] = id
	weapon_ranks[slot] = rank
	weapon_mods[slot] = affix
	drawn_slot = slot if id != WeaponCatalog.OFF_ID else 1 - slot
	return true


func swap_hands() -> void:
	weapon_slots.reverse()
	weapon_ranks.reverse()
	weapon_mods.reverse()
	drawn_slot = 0


func active_slot() -> int:
	return 1 - drawn_slot if weapon_slots[drawn_slot] == WeaponCatalog.OFF_ID else drawn_slot


func attack_speed() -> float:
	return CombatMath.attack_speed(is_low_hp()) * (1.20 if armor_left > 0.0 else 1.0)


func weapon_hit(base: float, critical: bool, vs_shield: bool, rank: int, affix: StringName) -> float:
	return WeaponCatalog.refine(weapon_damage(base, critical), rank, affix, critical, vs_shield)


func mark_proc(affix: StringName) -> bool:
	if affix != WeaponCatalog.BLOSSOM:
		return false
	# One saved stream per run, independent of particles and sound calls.
	proc_roll = (proc_roll * 48271) % 2147483647
	return proc_roll % 4 == 0


func drawn_weapon() -> StringName:
	return weapon_slots[active_slot()]


func equip_gadget(slot: int, id: StringName) -> bool:
	if slot not in [0, 1] or not Gadgets.ALL.has(id) or gadget_slots.has(id):
		return false
	gadget_slots[slot] = id
	# Cooldown belongs to the slot. Swapping at a chest cannot reset it.
	return true


func cooldown(slot: int) -> float:
	return Gadgets.COOLDOWNS[gadget_slots[slot]] * (0.70 if relics.has(Relics.HASTE) else 1.0)


func activate_gadget(slot: int) -> bool:
	if slot not in [0, 1] or gadget_cds[slot] > 0.0 or hp <= 0.0:
		return false
	gadget_cds[slot] = cooldown(slot)
	if gadget_slots[slot] == Gadgets.LANTERN:
		lantern_left = Gadgets.LANTERN_DURATION
		shot_left = 0.0
	return true


func weapon_damage(base: float, critical: bool) -> float:
	var result: float = CombatMath.main_damage(base, skill_active(), is_low_hp(), critical)
	return result * 1.45 if critical and is_low_hp() and relics.has(Relics.RAGE) else result


func blossom_limit() -> int:
	return 5 if relics.has(Relics.BLOOM) else Constants.BLOSSOM_STACK_CAP


func wall_bonus() -> float:
	return 2.0 if relics.has(Relics.IMPACT) else 1.0


func take_relic(id: StringName) -> bool:
	if id not in Relics.IDS or relics.has(id):
		return false
	relics.append(id)
	if id == Relics.HASTE:
		for slot: int in 2:
			gadget_cds[slot] *= 0.70
	return true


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
