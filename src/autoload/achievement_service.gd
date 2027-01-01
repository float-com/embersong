extends Node
## Centralized achievement persistence, reward granting, legacy backfill, and
## non-blocking toast queue. Always merges against the latest on-disk meta for
## the target slot and emits notifications ONLY after atomic persistence succeeds.

signal toast_enqueued(entry: Dictionary)
signal queue_cleared

const Catalog = preload("res://src/core/achievement_catalog.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const IN_RUN_SETTLE_IDS: Array[StringName] = [
	Catalog.FIRST_HOMA, Catalog.FIRST_PARRY, Catalog.FIRST_SEAL,
	Catalog.DEFEAT_GOLEM, Catalog.CONQUER_CURSE, Catalog.EDGE_OF_DEATH,
	Catalog.GOLDEN_SHIELD_5, Catalog.HALF_OFF_COFFIN, Catalog.WALL_GHOST_10,
	Catalog.DESPERATE_SOOTHER,
]

var _active_slot: int = 1
var _queue: Array[Dictionary] = []
var _last_error: Error = OK


func set_active_slot(slot: int) -> void:
	if _active_slot != slot:
		_active_slot = slot
		clear_queue()


func clear_queue() -> void:
	_queue.clear()
	queue_cleared.emit()


func pending_toasts() -> Array[Dictionary]:
	return _queue.duplicate(true)


func pop_toast() -> Dictionary:
	if _queue.is_empty():
		return {}
	return _queue.pop_front()


func enqueue_reward_toast(heading: String, title: String, subtitle: String = "", accent: Color = Color("#ffcf83")) -> void:
	var item: Dictionary = {
		"heading": heading,
		"title": title,
		"subtitle": subtitle,
		"color": accent,
	}
	_queue.append(item)
	toast_enqueued.emit(item)


func unlock(slot: int, id: StringName, silent: bool = false) -> Error:
	if not Catalog.has_id(id):
		return ERR_INVALID_PARAMETER
	if SaveManager.is_slot_protected(slot):
		_last_error = ERR_FILE_UNRECOGNIZED
		return ERR_FILE_UNRECOGNIZED
	var meta: Dictionary = SaveManager.load_meta(slot)
	if Catalog.is_unlocked(meta, id):
		return OK
	var entry: Catalog.Entry = Catalog.get_entry(id)
	var unlocked_outfits: Array = (meta.get("unlocked_outfits", [String(Outfits.DEFAULT_ID)]) as Array).duplicate()
	var titles: Array = (meta.get("titles", []) as Array).duplicate()
	var newly_outfit: StringName = &""
	var ach: Dictionary = (meta.get("achievements", {}) as Dictionary).duplicate(true)
	ach[String(id)] = {
		"timestamp": maxf(1.0, Time.get_unix_time_from_system()),
		"progress": entry.target,
	}
	meta["achievements"] = ach
	if entry.reward_outfit != &"" and not unlocked_outfits.has(String(entry.reward_outfit)):
		unlocked_outfits.append(String(entry.reward_outfit))
		newly_outfit = entry.reward_outfit
	meta["unlocked_outfits"] = unlocked_outfits
	if not entry.reward_title.is_empty() and not titles.has(entry.reward_title):
		titles.append(entry.reward_title)
		meta["titles"] = titles
	var err: Error = SaveManager.save_meta(slot, meta)
	_last_error = err
	if err != OK:
		return err
	if not silent:
		GameEvents.achievement_unlocked.emit(id)
		var sub: String = entry.reward_label if not entry.reward_label.is_empty() else entry.description
		enqueue_reward_toast("隐藏成就解锁" if entry.hidden else "成就解锁", entry.title, sub, Color("#ffcf83") if entry.hidden else Color("#abecdc"))
		if newly_outfit != &"":
			var o := Outfits.get_outfit(newly_outfit)
			enqueue_reward_toast("新装束解锁", o.display_name, o.subtitle, o.particle_color)
	return OK


func unlock_outfit(slot: int, outfit_id: StringName, silent: bool = false) -> Error:
	if not Outfits.has_outfit(outfit_id):
		return ERR_INVALID_PARAMETER
	if SaveManager.is_slot_protected(slot):
		_last_error = ERR_FILE_UNRECOGNIZED
		return ERR_FILE_UNRECOGNIZED
	var meta: Dictionary = SaveManager.load_meta(slot)
	var unlocked: Array = (meta.get("unlocked_outfits", [String(Outfits.DEFAULT_ID)]) as Array).duplicate()
	if unlocked.has(String(outfit_id)):
		return OK
	unlocked.append(String(outfit_id))
	meta["unlocked_outfits"] = unlocked
	var err: Error = SaveManager.save_meta(slot, meta)
	_last_error = err
	if err != OK:
		return err
	if not silent:
		var o := Outfits.get_outfit(outfit_id)
		enqueue_reward_toast("新装束解锁", o.display_name, o.subtitle, o.particle_color)
	return OK


func unlock_weapon(slot: int, weapon_id: StringName, silent: bool = false) -> Error:
	if Weapons.get_weapon(weapon_id) == null:
		return ERR_INVALID_PARAMETER
	if SaveManager.is_slot_protected(slot):
		_last_error = ERR_FILE_UNRECOGNIZED
		return ERR_FILE_UNRECOGNIZED
	var meta: Dictionary = SaveManager.load_meta(slot)
	var unlocked: Array = (meta.get("unlocked_weapons", [String(Weapons.MAIN_ID), String(Weapons.OFF_ID)]) as Array).duplicate()
	var added: bool = false
	if not unlocked.has(String(weapon_id)):
		unlocked.append(String(weapon_id))
		meta["unlocked_weapons"] = unlocked
		added = true
	if added:
		var err: Error = SaveManager.save_meta(slot, meta)
		_last_error = err
		if err != OK:
			return err
		if not silent:
			var w := Weapons.get_weapon(weapon_id)
			enqueue_reward_toast("兵器收录", w.display_name, "现可在往生堂前厅兵器架起手装备", Color("#f6c289"))
	# Check all_weapons_collected (5 mains + umbrella = 6 unique)
	var unique_all: Dictionary[String, bool] = {}
	for raw: Variant in unlocked:
		var sid: String = String(raw)
		if StringName(sid) in Weapons.MAINS or StringName(sid) == Weapons.OFF_ID:
			unique_all[sid] = true
	if unique_all.size() >= Weapons.MAINS.size() + 1:
		unlock(slot, Catalog.ALL_WEAPONS, silent)
	return OK


func check_cumulative(slot: int, silent: bool = false, allow_legacy_backfill: bool = false) -> Array[StringName]:
	# Evaluates strictly provable meta cumulative achievements and returns newly unlocked IDs.
	var granted: Array[StringName] = []
	if SaveManager.is_slot_protected(slot):
		return granted
	var meta: Dictionary = SaveManager.load_meta(slot)
	var stats: Dictionary = meta.get("lifetime_stats", {})
	var lore: Array = meta.get("discovered_lore", [])
	var weapons: Array = meta.get("unlocked_weapons", [])
	var checks: Array[Array] = [
		[Catalog.KILLS_100, int(stats.get("kills", 0)) >= 100],
		[Catalog.PARRY_30, int(stats.get("perfect_parries", 0)) >= 30],
		[Catalog.HILICHURL_SICK, lore.has("moon_ferry") and lore.has("bamboo_guest") and lore.has("sea_lights")],
		[Catalog.ALL_WEAPONS, _count_valid_weapons(weapons) >= Weapons.MAINS.size() + 1],
	]
	if allow_legacy_backfill:
		checks.append([Catalog.FIRST_CLEAR, int(stats.get("clears", 0)) >= 1])
	for pair: Array in checks:
		var id: StringName = pair[0]
		if bool(pair[1]) and not Catalog.is_unlocked(meta, id):
			if unlock(slot, id, silent) == OK:
				granted.append(id)
				meta = SaveManager.load_meta(slot)
	return granted


func apply_settlement_unlocks(meta: Dictionary, cleared: bool, heat: int, boss_defeated: bool, no_hit_boss: bool, earned_in_run: Array = []) -> Dictionary:
	# Pure in-memory merge helper called inside SaveManager.settle() so settlement
	# statistics, crystals, highest_heat, outfits, achievements, and settled_run
	# all land in ONE atomic meta write!
	var new_achievements: Array[StringName] = []
	var new_outfits: Array[StringName] = []
	var unlocked_outfits: Array = (meta.get("unlocked_outfits", [String(Outfits.DEFAULT_ID)]) as Array).duplicate()
	var titles: Array = (meta.get("titles", []) as Array).duplicate()
	var ach: Dictionary = (meta.get("achievements", {}) as Dictionary).duplicate(true)
	var stats: Dictionary = meta.get("lifetime_stats", {})
	var lore: Array = meta.get("discovered_lore", [])
	var weapons: Array = meta.get("unlocked_weapons", [])

	var grant_ach := func(id: StringName) -> void:
		if Catalog.is_unlocked(meta, id) or ach.has(String(id)):
			var existing: Variant = ach.get(String(id))
			if existing is Dictionary and float((existing as Dictionary).get("timestamp", 0.0)) > 0.0:
				return
		var entry: Catalog.Entry = Catalog.get_entry(id)
		ach[String(id)] = {"timestamp": maxf(1.0, Time.get_unix_time_from_system()), "progress": entry.target}
		new_achievements.append(id)
		if entry.reward_outfit != &"" and not unlocked_outfits.has(String(entry.reward_outfit)):
			unlocked_outfits.append(String(entry.reward_outfit))
			new_outfits.append(entry.reward_outfit)
		if not entry.reward_title.is_empty() and not titles.has(entry.reward_title):
			titles.append(entry.reward_title)

	for raw_id: Variant in earned_in_run:
		var aid: StringName = StringName(String(raw_id))
		if aid in IN_RUN_SETTLE_IDS and Catalog.has_id(aid):
			grant_ach.call(aid)
	if cleared:
		grant_ach.call(Catalog.FIRST_CLEAR)
		if heat >= 1:
			grant_ach.call(Catalog.HEAT_1_CLEAR)
	if boss_defeated:
		if not unlocked_outfits.has(String(Outfits.ECLIPSE_ID)):
			unlocked_outfits.append(String(Outfits.ECLIPSE_ID))
			new_outfits.append(Outfits.ECLIPSE_ID)
		if no_hit_boss:
			grant_ach.call(Catalog.ZERO_DAMAGE_BUTTERFLY)
	if int(stats.get("kills", 0)) >= 100:
		grant_ach.call(Catalog.KILLS_100)
	if int(stats.get("perfect_parries", 0)) >= 30:
		grant_ach.call(Catalog.PARRY_30)
	if lore.has("moon_ferry") and lore.has("bamboo_guest") and lore.has("sea_lights"):
		grant_ach.call(Catalog.HILICHURL_SICK)
	if _count_valid_weapons(weapons) >= Weapons.MAINS.size() + 1:
		grant_ach.call(Catalog.ALL_WEAPONS)

	meta["achievements"] = ach
	meta["unlocked_outfits"] = unlocked_outfits
	if not titles.is_empty():
		meta["titles"] = titles
	return {
		"achievements": new_achievements,
		"outfits": new_outfits,
	}


static func _count_valid_weapons(raw_list: Array) -> int:
	var unique: Dictionary[String, bool] = {}
	for raw: Variant in raw_list:
		var sid: String = String(raw)
		if StringName(sid) in Weapons.MAINS or StringName(sid) == Weapons.OFF_ID:
			unique[sid] = true
	return unique.size()
