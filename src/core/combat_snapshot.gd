extends RefCounted
## Only the current room can have live projectiles. Target references are
## indices in the immutable spawn order, including already defeated foes.

const Weapons = preload("res://src/core/weapon_catalog.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const C = preload("res://src/core/combat_constants.gd")
const Frame = preload("res://src/core/frame_data.gd")
const TIMERS: Array[String] = ["clock", "dash_left", "parry_left", "hurt_left",
	"cast_left", "cast_duration", "attack_frame", "combo_left", "wall_lock_left",
	"drop_left", "coyote_left", "dash_vfx_left", "jump_buffer_left"]


static func pack(point: Vector2) -> Array[float]:
	return [point.x,point.y]


static func unpack(pair: Array) -> Vector2:
	return Vector2(pair[0],pair[1])


static func terminal_record() -> Dictionary:
	# Stable combat record for terminal pending-settlement saves (victory/defeat).
	# Preserves the readable `hero` + `shots` shape with an empty shots array so
	# dying/final-frame projectiles never block atomic outcome saves, while keeping
	# live mid-fight projectile validation strictly unchanged.
	var hero: Dictionary = {
		"stage": 0, "next": 1, "cast": "idle",
		"opened": false, "critical": false, "cut": false,
		"dive": false, "falling": false, "parry_whiff": false,
		"swings": [], "passes": [],
	}
	for key: String in TIMERS:
		hero[key] = 0.0
	return {"hero": hero, "shots": []}


static func valid(record: Variant, equipped: StringName, count: int) -> bool:
	if not record is Dictionary:
		return false
	# A new room deliberately has no in-progress attack.
	if record.is_empty():
		return true
	var hero: Variant = record.get("hero")
	if not hero is Dictionary or not record.get("shots") is Array or record.shots.size() > 64:
		return false
	for key: String in TIMERS:
		if not _range(hero.get(key),0.0,1.0e9):
			return false
	for key: String in ["dive","falling","opened","critical","cut"]:
		if not hero.get(key) is bool:
			return false
	if not _range(hero.get("phase", 0.0), 0.0, 0.140001) or hero.get("phase_side", 1.0) not in [-1.0, 1.0]:
		return false
	if hero.has("ammo") and not _magazine(hero.ammo, count):
		return false
	if hero.has("chill") and not _range(hero.chill,0,1.4):
		return false
	if hero.has("aerial_hits") and (not _range(hero.aerial_hits,0,2) or hero.aerial_hits != int(hero.aerial_hits)):
		return false
	if hero.has("parry_whiff") and not hero.get("parry_whiff") is bool:
		return false
	if hero.get("cast") not in ["idle","skill_e","ult_q","parry"] or hero.cast_left > hero.cast_duration:
		return false
	# The ghost outlives the casting pose. Legacy saves only contain the pose.
	if hero.has("sweep"):
		var sweep: Variant = hero.sweep
		if not sweep is Dictionary or not _pair(sweep.get("origin")) or sweep.get("side") not in [-1.0,1.0]:
			return false
		if not _range(sweep.get("age"),0.0,C.ULTIMATE_SWEEP_DURATION) or sweep.age >= C.ULTIMATE_SWEEP_DURATION:
			return false
		if not sweep.get("feast") is bool:
			return false
	if not _targets(hero.get("swings"),count) or not _targets(hero.get("passes"),count):
		return false
	var weapon := Weapons.get_weapon(equipped)
	if weapon == null or weapon.attack_count == 0 or not _whole(hero.get("next"),1,weapon.attack_count):
		return false
	if hero.dive:
		if weapon.aerial == null or hero.get("stage") != Frame.DIVE_STAGE or hero.attack_frame > weapon.aerial.total_frames():
			return false
	elif not _whole(hero.get("stage"),0,weapon.attack_count) or hero.falling:
		return false
	elif hero.stage == 0 and (hero.opened or hero.critical or hero.attack_frame != 0 or not hero.swings.is_empty()):
		return false
	elif hero.stage > 0 and hero.attack_frame > weapon.attacks[int(hero.stage)-1].total_frames():
		return false
	for shot: Variant in record.shots:
		if not shot is Dictionary or not _valid_shot(shot,count):
			return false
		if shot.kind == "volley" and shot.ticket > hero.get("ammo",{}).get("serial",0):
			return false
	return true


static func _magazine(data: Variant, count: int) -> bool:
	if not data is Dictionary or not _whole(data.get("serial"),0,1000000000) or not data.get("debts") is Dictionary:
		return false
	if not _whole(data.get("last"),-1,count-1) or not _whole(data.get("streak"),0,2):
		return false
	var issued := {}
	for key: Variant in data.debts:
		if not key is String or StringName(key) not in Weapons.LAUNCHERS: return false
		var entry: Variant = data.debts[key]
		if not entry is Dictionary or not _range(entry.get("delay"),0,1) or not entry.get("rows") is Array:
			return false
		if entry.rows.size() > Weapons.CAPACITY[StringName(key)]: return false
		for row: Variant in entry.rows:
			if not row is Dictionary or not _whole(row.get("ticket"),1,int(data.serial)):
				return false
			if issued.has(int(row.ticket)) or not row.get("marked") is bool or not _targets(row.get("foes"),count):
				return false
			issued[int(row.ticket)] = true
	return true


static func _valid_shot(shot: Dictionary, count: int) -> bool:
	if not _pair(shot.get("start")) or not _pair(shot.get("vector")):
		return false
	match shot.get("kind"):
		"wisp", "arrow", "rock":
			if shot.kind=="rock" and (not shot.has("damage") or shot.get("passed",false) or absf(shot.vector[0])>C.ROCK_MAX_HORIZONTAL or absf(shot.vector[1])>1600):
				return false
			if shot.has("syn_wisp") or not shot.get("passed",false) is bool or not shot.get("reflected") is bool:
				return false
			if not _whole(shot.get("owner"),0,count-1) or not _range(shot.get("life"),0,5.0):
				return false
			if shot.has("damage") and not _range(shot.get("damage"),0.5,500.0):
				return false
			if not shot.get("guard","") is String: return false
			var guard := StringName(shot.get("guard",Weapons.OFF_ID))
			if guard not in Weapons.GUARDS or (not shot.reflected and (shot.has("guard") or shot.has("guard_affix") or shot.has("guard_rank"))):
				return false
			if not _whole(shot.get("guard_rank",0),0,2) or not shot.get("guard_affix","") is String:
				return false
			if not Weapons.valid_roll(guard,int(shot.get("guard_rank",0)),StringName(shot.get("guard_affix",""))):
				return false
			if shot.has("syns"):
				if not shot.reflected or not _valid_parry_syns(shot.get("syns"),guard):
					return false
			return true
		"bomb", "lamp", "trinity":
			if shot.has("syns"):
				return false
			if shot.has("syn_wisp") and (shot.kind != "trinity" or not shot.get("syn_wisp") is bool):
				return false
			if not _whole(shot.get("target"),-1,count-1) or not _range(shot.get("age"),0,3.5):
				return false
			return _whole(shot.get("bounces"),0,1) and (shot.kind == "trinity" or (shot.kind == "bomb") == (shot.target < 0))
		"volley":
			if not shot.get("weapon") is String or not _whole(shot.get("rank"),0,2) or not shot.get("affix") is String:
				return false
			var id := StringName(shot.weapon)
			if id not in Weapons.LAUNCHERS and id != Weapons.MIRROR: return false
			if not Weapons.valid_roll(id,int(shot.rank),StringName(shot.affix)) or not Synergy.valid_item_synergies(id,shot.get("syns"),2):
				return false
			var reach := 366.0 if id == Weapons.MIRROR else Weapons.get_weapon(id).max_reach()
			if not _range(shot.get("distance"),0,reach) or not _pair(shot.get("origin")): return false
			if absf(Vector2(shot.vector[0],shot.vector[1]).length()-1.0) > .001: return false
			if not _whole(shot.get("ticket"),0,1000000000) or (shot.ticket == 0) != (id == Weapons.MIRROR): return false
			return (shot.get("forced") is bool and shot.get("mark") is bool and (not shot.mark or id == Weapons.KUNAI)
				and _targets(shot.get("hits"),count) and _whole(shot.get("target"),-1,count-1))
		"fan":
			if shot.has("syns") or shot.has("syn_wisp"):
				return false
			if not _whole(shot.get("rank",0),0,2) or not shot.get("affix","") is String or not Weapons.valid_roll(Weapons.FAN,int(shot.get("rank",0)),shot.get("affix","")):
				return false
			return (_range(shot.get("duration"),0.01,1.0) and _range(shot.get("age"),0,shot.duration)
				and _whole(shot.get("stage"),1,3) and shot.get("returning") is bool and shot.get("forced") is bool
				and shot.get("side") in [-1.0,1.0] and _targets(shot.get("hits"),count))
	return false


static func _valid_parry_syns(items: Variant, guard := Weapons.OFF_ID) -> bool:
	if not items is Array or items.size() > 2:
		return false
	for item: Variant in items:
		if not item is String:
			return false
	return Synergy.valid_item_synergies(guard, items, 2)


static func _targets(ids: Variant, count: int) -> bool:
	if not ids is Array or ids.size() > count:
		return false
	for value: Variant in ids:
		if not _whole(value,0,count-1) or ids.count(value) != 1:
			return false
	return true


static func _range(value: Variant, lo: float, hi: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= lo and value <= hi


static func _whole(value: Variant, first: int, last: int) -> bool:
	return _range(value,first,last) and value == floorf(value)


static func _pair(pair: Variant) -> bool:
	return pair is Array and pair.size() == 2 and _range(pair[0],-1e5,1e5) and _range(pair[1],-1e5,1e5)


static func restore(record: Dictionary) -> Dictionary:
	var result := record.duplicate(true)
	if result.is_empty():
		return result
	result.hero.stage = int(result.hero.stage)
	result.hero.next = int(result.hero.next)
	if result.hero.has("aerial_hits"):
		result.hero.aerial_hits = int(result.hero.aerial_hits)
	for ids: Array in [result.hero.swings,result.hero.passes]:
		_restore_indices(ids)
	for shot: Dictionary in result.shots:
		for field: String in ["owner","target","stage","bounces","rank"]:
			if shot.has(field):
				shot[field] = int(shot[field])
		if shot.has("hits"):
			_restore_indices(shot.hits)
	return result


static func _restore_indices(ids: Array) -> void:
	for i: int in ids.size():
		ids[i] = int(ids[i])
