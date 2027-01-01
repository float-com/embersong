extends RefCounted

const Constants = preload("res://src/core/combat_constants.gd")
const CombatMath = preload("res://src/core/combat_math.gd")
const WeaponCatalog = preload("res://src/core/weapon_catalog.gd")
const OutfitCatalog = preload("res://src/core/outfit_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")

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
var weapon_synergies: Array = [[], []]
var proc_roll: int = 1
var scrolls: Array[int] = [1, 1, 1]
var reforge_count: int = 0
var streak: int = 0
var best_streak: int = 0
var paper_ready: bool = false
var coupon_used: bool = false
var armor_left: float = 0.0
var drawn_slot: int = 0
var gadget_slots: Array[StringName] = [Gadgets.BOMB, Gadgets.SEAL]
var gadget_synergies: Array = [[], []]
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


func can_equip(slot: int, id: StringName, rank: int = 0, affix: StringName = &"", synergies: Array[StringName] = []) -> bool:
	if slot not in [0, 1] or WeaponCatalog.get_weapon(id) == null or weapon_slots[1 - slot] == id:
		return false
	if id in WeaponCatalog.GUARDS and weapon_slots[1 - slot] in WeaponCatalog.GUARDS:
		return false
	if not WeaponCatalog.valid_roll(id, rank, affix) or not Synergy.valid_item_synergies(id, synergies, 2):
		return false
	if id != weapon_slots[slot] or rank > weapon_ranks[slot]:
		return true
	return rank == weapon_ranks[slot] and (affix != weapon_mods[slot] or synergies != _synergy_list(weapon_synergies[slot]))


func can_equip_gadget(slot: int, id: StringName, synergies: Array[StringName] = []) -> bool:
	if slot not in [0, 1] or not Gadgets.ALL.has(id) or not Synergy.valid_item_synergies(id, synergies, 2):
		return false
	if gadget_slots[1 - slot] == id:
		return false
	if gadget_slots[slot] == id and synergies == gadget_synergy_list(slot):
		return false
	return true


func equip_weapon(slot: int, id: StringName, rank: int = 0, affix: StringName = &"", synergies: Array[StringName] = []) -> bool:
	if not can_equip(slot, id, rank, affix, synergies):
		return false
	weapon_slots[slot] = id
	weapon_ranks[slot] = rank
	weapon_mods[slot] = affix
	weapon_synergies[slot] = synergies.duplicate()
	drawn_slot = slot if id not in WeaponCatalog.GUARDS else 1 - slot
	return true


func swap_hands() -> void:
	weapon_slots.reverse()
	weapon_ranks.reverse()
	weapon_mods.reverse()
	weapon_synergies.reverse()
	drawn_slot = 0


func guard_slot() -> int:
	for slot: int in weapon_slots.size():
		if weapon_slots[slot] in WeaponCatalog.GUARDS:
			return slot
	return -1


func guard_id() -> StringName:
	var slot := guard_slot()
	return weapon_slots[slot] if slot >= 0 else &""


func active_slot() -> int:
	return 1 - drawn_slot if weapon_slots[drawn_slot] in WeaponCatalog.GUARDS else drawn_slot


func attack_speed() -> float:
	return CombatMath.attack_speed(is_low_hp()) * (1.20 if armor_left > 0.0 else 1.0)


func take_scroll(school: int) -> float:
	if school < 0 or school >= Synergy.SCHOOL_COUNT:
		return 0.0
	scrolls[school] += 1
	var bonus_hp: float = Synergy.hp_gain(school, scrolls[school])
	max_hp += bonus_hp
	if hp > 0.0:
		hp = minf(max_hp, hp + bonus_hp)
	return bonus_hp


func weapon_scroll_scale(id: StringName) -> float:
	return Synergy.scroll_multiplier(Synergy.best_level(scrolls, Synergy.weapon_schools(id)))


func scroll_scale_for(school: int) -> float:
	if school < 0 or school >= scrolls.size():
		return 1.0
	return Synergy.scroll_multiplier(scrolls[school])


func gadget_scroll_scale(id: StringName) -> float:
	return Synergy.scroll_multiplier(Synergy.best_level(scrolls, Synergy.gadget_schools(id)))


func ultimate_scroll_scale() -> float:
	return Synergy.scroll_multiplier(maxi(scrolls[0], maxi(scrolls[1], scrolls[2])))


func weapon_synergy_list(slot: int) -> Array[StringName]:
	if slot not in [0, 1]:
		return []
	return _synergy_list(weapon_synergies[slot])


func gadget_synergy_list(slot: int) -> Array[StringName]:
	if slot not in [0, 1]:
		return []
	return _synergy_list(gadget_synergies[slot])


func next_roll() -> int:
	proc_roll = (proc_roll * 48271) % 2147483647
	return proc_roll


func reforge_price() -> int:
	return Synergy.reforge_cost(reforge_count)


func can_reforge_weapon(slot: int) -> bool:
	if slot not in [0, 1] or coins < reforge_price():
		return false
	var id: StringName = weapon_slots[slot]
	var count: int = 2 if weapon_ranks[slot] >= 2 else 1
	return not _synergy_candidates_for_item(id, count, weapon_synergy_list(slot)).is_empty()


func can_reforge_gadget(slot: int) -> bool:
	if slot not in [0, 1] or coins < reforge_price():
		return false
	return not _synergy_candidates_for_item(gadget_slots[slot], 1, gadget_synergy_list(slot)).is_empty()


func reforge_weapon(slot: int) -> bool:
	var cost: int = reforge_price()
	if slot not in [0, 1] or coins < cost:
		return false
	var id: StringName = weapon_slots[slot]
	var count: int = 2 if weapon_ranks[slot] >= 2 else 1
	var previous: Array[StringName] = weapon_synergy_list(slot)
	var picked: Array[StringName] = _roll_synergy_for_item(id, count, previous)
	if picked.is_empty() or picked == previous:
		return false
	coins -= cost
	reforge_count += 1
	weapon_synergies[slot] = picked
	return true


func reforge_gadget(slot: int) -> bool:
	var cost: int = reforge_price()
	if slot not in [0, 1] or coins < cost:
		return false
	var id: StringName = gadget_slots[slot]
	var previous: Array[StringName] = gadget_synergy_list(slot)
	var picked: Array[StringName] = _roll_synergy_for_item(id, 1, previous)
	if picked.is_empty() or picked == previous:
		return false
	coins -= cost
	reforge_count += 1
	gadget_synergies[slot] = picked
	return true


func _synergy_candidates_for_item(item_id: StringName, count: int, avoid: Array[StringName]) -> Array:
	var pool: Array[StringName] = Synergy.eligible_synergies(item_id)
	if pool.is_empty():
		return []
	var candidates: Array = []
	if count >= 2:
		var trigs: Array[StringName] = []
		var bons: Array[StringName] = []
		for s: StringName in pool:
			if s in Synergy.TRIGGERS:
				trigs.append(s)
			elif s in Synergy.BONUSES:
				bons.append(s)
		for t: StringName in trigs:
			for b: StringName in bons:
				var pair: Array[StringName] = [t, b]
				if pair != avoid:
					candidates.append(pair)
	if candidates.is_empty():
		for s: StringName in pool:
			var single: Array[StringName] = [s]
			if single != avoid:
				candidates.append(single)
	return candidates


func _roll_synergy_for_item(item_id: StringName, count: int, avoid: Array[StringName]) -> Array[StringName]:
	var candidates: Array = _synergy_candidates_for_item(item_id, count, avoid)
	if candidates.is_empty():
		return []
	var chosen: Array[StringName] = []
	chosen.assign(candidates[next_roll() % candidates.size()])
	return chosen


static func _synergy_list(raw: Variant) -> Array[StringName]:
	var result: Array[StringName] = []
	if raw is Array:
		for item: Variant in raw:
			var id := StringName(item)
			if id in Synergy.ALL and not result.has(id):
				result.append(id)
	return result


func weapon_hit(
	base: float, critical: bool, vs_shield: bool, rank: int, affix: StringName,
	weapon_id: StringName = &"", synergies: Array[StringName] = [],
	oiled: bool = false, burning: bool = false, marked: bool = false,
	frosted: bool = false, stunned: bool = false, behind: bool = false
) -> float:
	var amount: float = WeaponCatalog.refine(weapon_damage(base, critical), rank, affix, critical, vs_shield)
	if not weapon_id.is_empty():
		amount *= weapon_scroll_scale(weapon_id)
	if not synergies.is_empty():
		amount *= Synergy.synergy_multiplier(synergies, oiled, burning, marked, frosted, stunned, behind)
	return amount


func mark_proc(affix: StringName) -> bool:
	if affix != WeaponCatalog.BLOSSOM:
		return false
	# One saved stream per run, independent of particles and sound calls.
	return next_roll() % 4 == 0


func drawn_weapon() -> StringName:
	return weapon_slots[active_slot()]


func equip_gadget(slot: int, id: StringName, synergies: Array[StringName] = []) -> bool:
	if not can_equip_gadget(slot, id, synergies):
		return false
	gadget_slots[slot] = id
	gadget_synergies[slot] = synergies.duplicate()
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
