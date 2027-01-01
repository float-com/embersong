extends Node2D
## Projectiles are swept against masonry before resolving live enemy hurtboxes.
## A ticket follows one trigger pull, including both darts or a piercing arrow.
const W := preload("res://src/core/weapon_catalog.gd")
const Layers := preload("res://src/core/collision_layers.gd")
const Enemy := preload("res://src/entities/enemies/training_enemy.gd")
const SPEED := {W.CROSSBOW: 535.0, W.LONGBOW: 825.0, W.KUNAI: 406.0, W.MIRROR: 302.0}
const RESERVE := {W.CROSSBOW: .48, W.LONGBOW: .74, W.KUNAI: .52}
const INTERVAL := {W.CROSSBOW: .105, W.LONGBOW: .19, W.KUNAI: .13}
const REACH := {W.CROSSBOW: 330.0, W.LONGBOW: 524.0, W.KUNAI: 275.0, W.MIRROR: 366.0}

## Visual only. Follow the drawn sprite so left-hand shots, moving attacks
## and a resumed windup share the same string anchors without a second sound.
class BowDraw extends Node2D:
	var tension := 0.0

	func _init() -> void:
		name = "BowDraw"
		hide()
		var light := CanvasItemMaterial.new()
		light.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = light

	func follow(bow: Sprite2D, fraction: float) -> void:
		tension = clampf(fraction,0,1)
		global_transform = bow.global_transform.scaled_local(Vector2(-1 if bow.flip_h else 1,1))
		show()
		queue_redraw()

	func _draw() -> void:
		var nock := Vector2(-24,0)
		var red := Color("#ff5732")
		var gold := Color("#ffdc7f")
		for sign_y: int in [-1,1]:
			var limb := Vector2(-12,31*sign_y)
			var spark := limb.lerp(nock,tension)
			draw_line(limb,nock,Color(red,.52),3)
			draw_line(spark,nock,gold,1.5)
			draw_circle(spark,2.4,Color.WHITE)
		draw_circle(nock,10+4*tension,Color(red,.18))
		draw_circle(nock,6+2*tension,Color(red,.45))
		draw_circle(nock,2+2*tension,gold)
		var glint := nock.lerp(Vector2(33,0),smoothstep(.25,1,tension))
		draw_line(nock,glint,gold,2)
		var h := Vector2(0,5+5*tension)
		draw_line(glint-h,glint+h,Color("#fffadf"),2)


class Magazine extends RefCounted:
	var serial := 0
	var debts: Dictionary = {}
	var waits: Dictionary = {}
	var last_target: Enemy
	var streak := 0

	func count(id: StringName) -> int:
		return int(W.CAPACITY.get(id, 0)) - (debts.get(id, []) as Array).size()

	func spend(id: StringName) -> int:
		if count(id) <= 0: return -1
		if not debts.has(id):
			debts[id] = []
		serial += 1
		debts[id].append({"ticket":serial,"foes":[],"marked":false})
		waits[id] = RESERVE[id]
		return serial

	func tick(delta: float) -> void:
		for id: StringName in debts:
			var due: Array = debts[id]
			if due.is_empty(): continue
			waits[id] -= delta
			if waits[id] <= 0.0:
				due.pop_front()
				waits[id] = INTERVAL[id]

	func _recover(victim: Enemy) -> void:
		for id: StringName in debts:
			var due: Array = debts[id]
			for i: int in range(due.size()-1,-1,-1):
				if due[i].foes.has(victim): due.remove_at(i)

	func _watch(foe: Enemy) -> void:
		var release := _recover.bind(foe)
		if not foe.defeated.is_connected(release):
			foe.defeated.connect(release, CONNECT_ONE_SHOT)

	func embed(id: StringName, ticket: int, victim: Enemy, mark: bool) -> bool:
		for row: Dictionary in debts.get(id, []):
			if row.ticket != ticket: continue
			if not row.foes.has(victim): row.foes.append(victim)
			if not victim.is_alive():
				_recover(victim)
				return false
			_watch(victim)
			if mark and not row.marked:
				row.marked = true
				return true
			return false
		# A long throw can outlast its reload. Ammo and on-hit effects have
		# separate lifetimes, so the projectile still carries its original roll.
		return mark and victim.is_alive()

	func dart_critical(foe: Enemy) -> bool:
		return is_instance_valid(last_target) and last_target == foe and streak == 2

	func credit_dart(foe: Enemy) -> void:
		streak = (streak + 1) % 3 if is_instance_valid(last_target) and foe == last_target else 1
		last_target = foe

	func snapshot(foes: Array[Enemy]) -> Dictionary:
		var entries := {}
		for id: StringName in debts:
			if debts[id].is_empty(): continue
			var rows := []
			for row: Dictionary in debts[id]:
				var victims: Array[int] = []
				for victim: Variant in row.foes:
					if is_instance_valid(victim) and foes.has(victim): victims.append(foes.find(victim))
				rows.append({"ticket":row.ticket,"marked":row.marked,"foes":victims})
			entries[String(id)] = {"rows":rows,"delay":waits[id]}
		var last := foes.find(last_target) if is_instance_valid(last_target) else -1
		return {"serial":serial, "last":last, "streak":streak if last >= 0 else 0, "debts":entries}

	func restore(data: Dictionary, foes: Array[Enemy]) -> void:
		serial = int(data.get("serial",0))
		streak = int(data.get("streak",0))
		last_target = foes[int(data.last)] if data.get("last",-1) >= 0 else null
		debts.clear()
		waits.clear()
		for name: String in data.get("debts",{}):
			var id := StringName(name)
			debts[id] = []
			waits[id] = float(data.debts[name].delay)
			for row: Dictionary in data.debts[name].rows:
				var victims := []
				for i: Variant in row.foes:
					var enemy := foes[int(i)]
					victims.append(enemy)
					_watch(enemy)
				debts[id].append({"ticket":int(row.ticket),"marked":row.marked,"foes":victims})


var caster: Node2D
var weapon: StringName
var heading := Vector2.RIGHT
var travelled := 0.0
var origin: Vector2
var rank := 0
var mod_id: StringName
var synergies: Array[StringName] = []
var ticket := 0
var forced := false
var blossom := false
var target: Enemy
var impacts: Array[Enemy] = []
var _tail := PackedVector2Array()


static func fire(user: Node2D, slot: int, guaranteed: bool, source: Enemy = null) -> void:
	var id: StringName = user.state.weapon_slots[slot]
	var number: int = 0 if id == W.MIRROR else user.magazine.spend(id)
	if number < 0: return
	var mark: bool = id == W.KUNAI and user.state.next_roll() % 3 == 0
	var count := 3 if id == W.MIRROR else (2 if id == W.KUNAI else 1)
	for i: int in count:
		var shot := new()
		shot.caster = user
		shot.weapon = id
		shot.ticket = number
		shot.rank = user.state.weapon_ranks[slot]
		shot.mod_id = user.state.weapon_mods[slot]
		shot.synergies = user.state.weapon_synergy_list(slot)
		shot.forced = guaranteed
		shot.blossom = mark
		shot.origin = user.combat_center()
		shot.heading = Vector2(user.facing,0)
		shot._mount(shot.origin - Vector2(0, 4) if id != W.MIRROR else shot.origin)
		shot.target = source if is_instance_valid(source) and source.is_alive() else shot._aim()
		if shot.target:
			shot.heading = shot._toward(shot.target)
		var spread := (float(i) - (count - 1) * .5)
		if id == W.MIRROR:
			# Fan up from the raised mirror. The low ember clears the floor even
			# against a low slinging slime instead of colliding at the user's feet.
			shot.global_position.y -= 10.0
			shot.heading = shot.heading.rotated((spread * .48 - .25) * signf(shot.heading.x))
		else:
			shot.heading = shot.heading.rotated(spread * .38)
		shot.global_position.y += spread * 5
		shot._tail.append(shot.global_position)
	SfxSynth.play(&"flutter" if id == W.KUNAI else (&"fire" if id in [W.LONGBOW,W.MIRROR] else &"sting"))


func _mount(at: Vector2) -> void:
	caster.get_parent().add_child(self)
	add_to_group(&"training_transients")
	add_to_group(&"ranged_shots")
	z_index = 9
	global_position = at


func _toward(enemy: Enemy) -> Vector2:
	if weapon == W.LONGBOW and absf(global_position.y-enemy.combat_center().y)<=12 and absf(global_position.x-enemy.global_position.x)>2:
		# Do not extrapolate a downward slope from the nearest short enemy
		# into the floor behind it. Level ground shots stay parallel to the floor.
		return Vector2(signf(enemy.global_position.x-global_position.x),0)
	var aim := global_position.direction_to(enemy.combat_center())
	return aim if aim.length_squared() > .5 else heading


func _candidates() -> Array[Enemy]:
	var foes: Array[Enemy] = []
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var foe := node as Enemy
		if foe != null and foe.get_world_2d() == get_world_2d() and foe.is_alive() and not foe.is_queued_for_deletion() and foe.process_mode != Node.PROCESS_MODE_DISABLED:
			foes.append(foe)
	return foes


func _aim() -> Enemy:
	var chosen: Enemy
	var best := INF
	for foe: Enemy in _candidates():
		var v := foe.combat_center() - global_position
		if v.length() > REACH[weapon]: continue
		if weapon != W.MIRROR:
			if v.x * heading.x < -3 or absf(v.y) > 18.0 + absf(v.x) * (.92 if weapon == W.LONGBOW else .65):
				continue
		var score := v.length() + absf(v.y) * .55
		if score < best and _wall(global_position,foe.combat_center()).is_empty():
			chosen = foe
			best = score
	return chosen


func _wall(a: Vector2, b: Vector2) -> Dictionary:
	var ray := PhysicsRayQueryParameters2D.create(a,b,Layers.WORLD)
	ray.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(ray)


func _physics_process(delta: float) -> void:
	if HitstopManager.frozen(): return
	if not is_instance_valid(caster) or caster.state.hp <= 0.0:
		queue_free()
		return
	if weapon in [W.KUNAI, W.MIRROR]:
		if not is_instance_valid(target) or not target.is_alive():
			target = _aim()
		if target:
			var turn := delta * (10.5 if weapon == W.MIRROR else 7.0)
			if travelled < 20.0: turn *= .16
			heading = heading.rotated(clampf(heading.angle_to(_toward(target)), -turn, turn))
	var from := global_position
	var step := minf(SPEED[weapon] * delta, REACH[weapon] - travelled)
	var goal := from + heading * step
	var wall := _wall(from,goal)
	if not wall.is_empty(): goal = wall.position
	travelled += step
	global_position = goal
	_tail.append(goal)
	if _tail.size() > 8: _tail.remove_at(0)
	queue_redraw()
	# Resolve by distance, irrespective of enemy creation order or frame rate.
	var contacts := []
	for foe: Enemy in _candidates():
		if impacts.has(foe): continue
		var collider := foe.get_child(0) as CollisionShape2D
		if collider == null or collider.disabled: continue
		var rect := (collider.global_transform * collider.shape.get_rect()).grow(2.0)
		var time := _entry(rect,from,goal-from)
		if time >= 0.0: contacts.append([time,foe])
	contacts.sort_custom(func(a:Array,b:Array)->bool: return a[0] < b[0])
	for hit: Array in contacts:
		var foe: Enemy = hit[1]
		if not foe.is_alive(): continue
		impacts.append(foe)
		_strike(foe)
		if weapon != W.LONGBOW:
			queue_free()
			return
	if travelled >= REACH[weapon] - .001 or not wall.is_empty():
		queue_free()


# Slab entry time in [0,1]. A zero axis is common on level shots.
static func _entry(box: Rect2, start: Vector2, motion: Vector2) -> float:
	var low := 0.0
	var high := 1.0
	for axis: int in 2:
		if is_zero_approx(motion[axis]):
			if start[axis] < box.position[axis] or start[axis] > box.end[axis]:
				return -1.0
			continue
		var a := (box.position[axis] - start[axis]) / motion[axis]
		var b := (box.end[axis] - start[axis]) / motion[axis]
		low = maxf(low, minf(a,b))
		high = minf(high, maxf(a,b))
		if high < low: return -1.0
	return low


func _strike(foe: Enemy) -> void:
	var critical := forced
	var heavy := weapon in [W.LONGBOW, W.MIRROR]
	var side := -1.0 if heading.x < 0.0 else 1.0
	var damage := 10.0
	var push := Vector2(44,-26)
	var poise := 11.0
	if weapon != W.MIRROR:
		var item := W.get_weapon(weapon)
		push = item.attacks[0].knockback
		poise = item.attacks[0].poise_damage
		damage = item.base_damage
	match weapon:
		W.CROSSBOW:
			critical = critical or foe.blossom.stacks > 0 or foe.status.oiled() or foe.status.burning()
		W.LONGBOW:
			critical = critical or impacts.size() >= 2 or origin.distance_to(foe.combat_center()) >= 96.0
		W.KUNAI:
			critical = caster.magazine.dart_critical(foe) or critical
	push.x *= side
	var amount: float = caster._weapon_impact(foe,damage,push,critical,poise,&"heavy" if heavy else &"light",
		rank,mod_id,-side,weapon,synergies,-1,true,&"fire" if heavy else &"normal")
	if amount <= 0: return
	if weapon == W.KUNAI: caster.magazine.credit_dart(foe)
	if weapon != W.MIRROR:
		if caster.magazine.embed(weapon,ticket,foe,blossom):
			# Consume the pair's single mark on the first surviving victim.
			# The sibling's snapshot must also retain that consumption.
			for other: Node in get_tree().get_nodes_in_group(&"ranged_shots"):
				if other.get_script() == get_script() and other.caster == caster and other.ticket == ticket:
					other.blossom = false
			foe.apply_blossom(caster)
		caster.state.gain_energy(6.0 if heavy else 2.0)
	caster.credit_rally(amount)
	HitstopManager.impact(&"heavy" if heavy else &"light",heading,foe.combat_center())
	SfxSynth.play(&"heavy" if heavy else &"needle")


func snapshot(foes: Array[Enemy]) -> Dictionary:
	var hits: Array[int] = []
	for foe: Enemy in impacts:
		if is_instance_valid(foe) and foes.has(foe): hits.append(foes.find(foe))
	var effects: Array[String] = []
	for syn: StringName in synergies: effects.append(String(syn))
	return {"kind":"volley","weapon":String(weapon),"rank":rank,"affix":String(mod_id),"syns":effects,
		"start":[global_position.x,global_position.y],"vector":[heading.x,heading.y],"origin":[origin.x,origin.y],
		"distance":travelled,"ticket":ticket,"forced":forced,"mark":blossom,"hits":hits,
		"target":foes.find(target) if is_instance_valid(target) else -1}


func resume(data: Dictionary, user: Node2D, foes: Array[Enemy]) -> void:
	caster = user
	weapon = StringName(data.weapon)
	heading = Vector2(data.vector[0],data.vector[1])
	origin = Vector2(data.origin[0],data.origin[1])
	rank = int(data.rank)
	mod_id = StringName(data.affix)
	synergies.assign(data.syns)
	travelled = float(data.distance)
	ticket = int(data.ticket)
	forced = data.forced
	blossom = data.mark
	for i: int in data.hits: impacts.append(foes[i])
	if data.target >= 0: target = foes[data.target]
	_mount(Vector2(data.start[0],data.start[1]))
	_tail.append(global_position)


func _draw() -> void:
	var tint := Color("#77ffda") if weapon == W.CROSSBOW else Color("#ff4a48")
	var flame := Color("#e72b47") if weapon != W.MIRROR else Color("#68ffdc")
	var gold := Color("#ffe391")
	for i: int in range(1,_tail.size()):
		var p := float(i) / _tail.size()
		var a := (_tail[i-1] - global_position).round()
		var b := (_tail[i] - global_position).round()
		draw_line(a,b,Color(flame,p*.47),1+4*p)
		draw_line(a,b,Color(tint,p),1+1.5*p)
		if i % 2 == 0:
			draw_rect(Rect2(a+Vector2(0,sin(i*7+travelled*.13)*5),Vector2(2,2)),Color(gold,p))
	draw_set_transform(Vector2.ZERO,heading.angle())
	if weapon == W.KUNAI:
		for side: int in [-1,1]:
			draw_colored_polygon(PackedVector2Array([Vector2(-2,0),Vector2(-10,side*7),Vector2(-4,side*7),Vector2(3,0)]),tint)
			draw_line(Vector2(-7,side*6),Vector2(2,0),gold,1.3)
	if weapon == W.MIRROR:
		draw_circle(Vector2.ZERO,6,Color(tint,.42))
		draw_circle(Vector2.ZERO,4,gold)
		draw_circle(Vector2.ZERO,2,Color.WHITE)
		draw_line(Vector2(-10,-4),Vector2(4,0),Color("#fff6d0"),1.5)
		draw_line(Vector2(-10,4),Vector2(4,0),Color("#fff6d0"),1.5)
		draw_line(Vector2(0,-7),Vector2(0,7),Color(1,1,.68,.68),1)
	else:
		var length := 31 if weapon == W.LONGBOW else (19 if weapon == W.CROSSBOW else 9)
		draw_rect(Rect2(-length,-1,length,3),tint)
		draw_rect(Rect2(-length,0,length,1),Color.WHITE)
		draw_colored_polygon(PackedVector2Array([Vector2(7,0),Vector2(-2,-4),Vector2(0,-1),Vector2(-5,-1),Vector2(-5,1),Vector2(0,1),Vector2(-2,4)]),gold)
		draw_line(Vector2(-8,0),Vector2(6,0),Color.WHITE,1.2)
		if weapon == W.CROSSBOW:
			for wing: int in [-1,1]:
				draw_line(Vector2(-14,0),Vector2(-21,wing*3),flame,2)
				draw_line(Vector2(-12,0),Vector2(-18,wing*3),gold,1)
		if weapon == W.KUNAI:
			draw_line(Vector2(-6,-4),Vector2(1,0),Color("#791533"),1)
			draw_line(Vector2(-6,4),Vector2(1,0),Color("#791533"),1)
			draw_rect(Rect2(-3,-1,3,2),Color.WHITE)
		if weapon == W.LONGBOW:
			for i: int in 5:
				draw_circle(Vector2(-21,0)+Vector2.from_angle(i*TAU/5.0)*4,2.4,flame)
			draw_circle(Vector2(-21,0),2,gold)
			for i: int in [-1,1]:
				draw_line(Vector2(-6,i*6),Vector2(1,0),Color.WHITE,1.3)
