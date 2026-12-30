extends "res://src/ui/hud.gd"

const Vault = preload("res://src/art/vault_art.gd")
const StageConstants = preload("res://src/core/combat_constants.gd")
const Atlas = preload("res://src/ui/dungeon_map.gd")
const Level = preload("res://src/world/dungeon_room.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const BiomeArt = preload("res://src/art/biome_art.gd")
const Charms = preload("res://src/art/relic_art.gd")
const Gear = preload("res://src/art/armory_art.gd")
const Decor = preload("res://src/art/dungeon_art.gd")

var level: Level
var run: Run
var _pulse_left: float = 0.0
var _last_streak: int = -1
var _coins: int = 0
var _crystals: int = 0
var _reward: String
var _reward_left: float = 0.0


func _process(delta: float) -> void:
	super._process(delta)
	if _last_streak != run.state.streak:
		if _last_streak >= 0:
			for step: int in [10,20,StageConstants.CHAIN_TARGET]:
				if _last_streak < step and run.state.streak >= step:
					_pulse_left = 1
		if run.state.streak == 0:
			_pulse_left = 0
		_last_streak = run.state.streak
	_pulse_left = maxf(0,_pulse_left-delta)
	_reward_left = maxf(0.0, _reward_left - delta)


func loot(coins: int, crystals: int, elite: bool) -> void:
	if _reward_left < 0.55:
		_coins = 0
		_crystals = 0
	_coins += coins
	_crystals += crystals
	_reward = "+%d 魂币" % _coins if _coins > 0 else ""
	if _crystals > 0:
		_reward += "    +%d 魂晶" % _crystals
	_reward_left = 1.6
	if elite:
		notice("赤面石魁倒下了，石魁宝匣已掉落")


func map_box() -> Rect2:
	var safe := UiType.safe_rect(get_viewport())
	return Rect2(safe.end.x - 252, safe.position.y + 18, 228, 126)


func pause_box() -> Rect2:
	var map := map_box()
	return Rect2(map.position - Vector2(56,0),Vector2(44,44))


func _input(event: InputEvent) -> void:
	var at: Vector2
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		at = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and event.pressed:
		at = (event as InputEventScreenTouch).position
	else:
		return
	if map_box().has_point(at) or pause_box().has_point(at):
		InputRouter.buffer_action(&"map" if map_box().has_point(at) else &"pause")
		get_viewport().set_input_as_handled()


func _draw_title(_at: Vector2) -> void:
	var box: Rect2 = map_box()
	var pos: Vector2 = box.position
	var safe := UiType.safe_rect(get_viewport())
	var pad: bool = InputRouter.active_device == &"gamepad"
	var touch: bool = _touch_shown and not pad
	_panel(box,GOLD)
	_label("无妄坡·" + Gen.NAMES[level.room.kind],pos+Vector2(14,26),18,TEXT,HORIZONTAL_ALIGNMENT_LEFT,_display)
	_label("舆图" if touch else ("View" if pad else "M"),pos+Vector2(box.size.x-14,25),14,JADE,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(pos+Vector2(12,36),pos+Vector2(box.size.x-12,36),Color("#7c5043"))
	Atlas.paint(self,run,Rect2(pos+Vector2(7,39),Vector2(box.size.x-14,box.size.y-45)),false,
		int(level.foes.size() == level.room.spawns.size() and level.enemies_left() == 0))
	if run.map.layout >= Gen.M3A:
		_badge(box)
	var pause := pause_box()
	_panel(pause,BORDER)
	for x: int in [-5,4]:
		draw_rect(Rect2(pause.get_center()+Vector2(x-1,-7),Vector2(3,14)),GOLD)
	var ribbon := safe.position + Vector2(36,128)
	if run.map.layout >= Gen.M3A:
		draw_rect(Rect2(ribbon-Vector2(10,22),Vector2(283 if _reward_left <= 0 else 435,28)),Color("#111827b0"))
	var flask: String = "饮药" if touch else ("↑" if pad else "R")
	_label("%s  血瓶 %d/%d" % [flask,run.state.flasks_remaining,run.state.flask_limit], ribbon,16,JADE)
	draw_texture_rect(Decor.prop(&"coin"),Rect2(ribbon+Vector2(122,-18),Vector2(21,21)),false)
	_label(str(run.state.coins),ribbon+Vector2(149,0),17,GOLD,HORIZONTAL_ALIGNMENT_LEFT,_numbers)
	draw_texture_rect(Decor.prop(&"crystal"),Rect2(ribbon+Vector2(207,-18),Vector2(21,21)),false)
	_label(str(run.state.crystals),ribbon+Vector2(234,0),17,JADE,HORIZONTAL_ALIGNMENT_LEFT,_numbers)
	if _reward_left > 0.0:
		_label(_reward,ribbon+Vector2(280,0),15,Color(GOLD,minf(1.0,_reward_left*2)))
	var status := ribbon + Vector2(0,26)
	if level.room.has_craft():
		_draw_scroll_badges(ribbon + Vector2(-10, 12))
		status.y += 34
	if run.state.curse > 0:
		_label("诅咒  ·  受击即死    还需击杀 %d 名敌人" % run.state.curse,status,17,Atlas.THREAT)
		status.y += 24
	if level.locked():
		var threat := "封门伏击    余敌 %d" % level.enemies_left()
		if not level.room.waves.is_empty():
			threat = "伏魂阵    %d / %d 波    " % [run.visit().wave+1, level.room.waves.size()]
			threat += ("鬼火将落  %.1f" % run.visit().wave_left if run.visit().wave_left > 0.0 else "余敌 %d" % level.enemies_left())
		if level.room.is_expanded():
			_wave_edges(safe)
		_label(threat,status,16,Atlas.THREAT)
		status.y += 24
	for id: StringName in run.state.relics:
		draw_texture_rect(Charms.icon(id),Rect2(status-Vector2(2,19),Vector2(23,23)),false)
		_label(Relics.NAMES[id],status+Vector2(25,0),15,GOLD)
		status.x += 42+_measure(Relics.NAMES[id],15)
	_draw_points(safe)


# A wave can span two and a half screens. Point to off-screen opponents
# even during the warning so players never have to hunt a hidden last bat.
func ambush_sides(safe: Rect2) -> Vector2i:
	var counts := Vector2i.ZERO
	if not level.locked() or level.room.waves.is_empty():
		return counts
	var view := player.get_canvas_transform()
	if run.visit().wave_left>0:
		var first: int = level.room.wave_end(run.visit().wave-1)
		for i: int in range(first,level.room.wave_end(run.visit().wave)):
			var p := level.room.spawns[i]
			var x: float = (view * Vector2(p.x,p.y)).x
			counts.x += int(x < safe.position.x)
			counts.y += int(x > safe.end.x)
	else:
		for enemy: Level.Enemy in level.foes:
			if enemy.is_alive():
				var x: float = (view * enemy.combat_center()).x
				counts.x += int(x < safe.position.x)
				counts.y += int(x > safe.end.x)
	return counts


func _wave_edges(safe: Rect2) -> void:
	var counts := ambush_sides(safe)
	var tint: Color = JADE if run.visit().wave_left>0 else Atlas.THREAT
	for side: int in [-1,1]:
		var count: int = counts.x if side<0 else counts.y
		if count==0:
			continue
		var x: float = safe.position.x+35 if side<0 else safe.end.x-35
		var at := Vector2(x,safe.position.y+safe.size.y*0.42).round()
		_panel(Rect2(at-Vector2(26,16),Vector2(52,32)),tint)
		var arrow := at+Vector2(side*14,0)
		draw_polyline(PackedVector2Array([arrow-Vector2(side*6,6),arrow,arrow-Vector2(side*6,-6)]),tint,3)
		_label(str(count),at+Vector2(-7*side,6),17,TEXT,HORIZONTAL_ALIGNMENT_CENTER,_numbers)


func _badge(box: Rect2) -> void:
	var count: int = run.state.streak
	var target: int = StageConstants.CHAIN_TARGET
	var gold: bool = count >= target or _pulse_left > 0
	var ink: Color = GOLD if gold else JADE
	var pulse: float = _pulse_left * (0.5+0.5*cos(_pulse_left*19))
	var tag := Rect2(box.position+Vector2(0,box.size.y+9),Vector2(box.size.x,43))
	if pulse > 0:
		draw_rect(tag.grow(pulse*6),Color(GOLD,pulse*0.32))
	_panel(tag,ink)
	var start := tag.position
	_label(str(count),start+Vector2(38,27),22+roundi(pulse*5),ink,HORIZONTAL_ALIGNMENT_RIGHT,_numbers)
	_label("连杀无伤",start+Vector2(45,25),15,TEXT)
	var clock: int = int(run.elapsed)
	_label("%02d:%02d" % [clock/60,clock%60],start+Vector2(211,26),16,GOLD if run.speed_open() or run.elapsed<=StageConstants.SPEED_TARGET else MUTED,HORIZONTAL_ALIGNMENT_RIGHT,_numbers)
	for i: int in target:
		var mark: Color = ink if i < count else Color("#604248")
		var h: int = 5 if i in [9,19,24] else 3
		draw_rect(Rect2(start+Vector2(15+i*7.96,37-h),Vector2(6,h)),mark)


func vault_progress(speed: bool) -> String:
	if not speed:
		return "%d / %d  连杀无伤" % [run.state.best_streak, StageConstants.CHAIN_TARGET]
	# Retain the first arrival, even after backtracking. Keep a fractional
	# near-miss distinguishable from an exact 05:00.00 qualification.
	var target := int(StageConstants.SPEED_TARGET)
	var centis := roundi(maxf(0.0, run.arrival) * 100.0)
	if run.arrival > StageConstants.SPEED_TARGET:
		centis = maxi(centis, target * 100 + 1)
	return "%02d:%02d.%02d / %02d:%02d" % [centis / 6000, centis / 100 % 60, centis % 100, target / 60, target % 60]


func _vault_label(p: Level.Point, at: Vector2, selected: bool, key: String, safe: Rect2) -> void:
	var speed: bool = p.type == &"vault_speed"
	var lit: bool = run.speed_open() if speed else run.chain_open()
	var name: String = p.name
	var progress := vault_progress(speed)
	var taken: bool = String(p.type) in run.visit().taken
	var status: String = "已领取" if p.used else ("兵器待取" if taken else ("已开启" if lit else "已封印"))
	var box := Rect2(Vector2(clampf(at.x-113,safe.position.x+12,safe.end.x-238),maxf(at.y-74,safe.position.y+163)),Vector2(226,68))
	var tint: Color = GOLD if lit and not p.used else MUTED
	_panel(box,tint)
	var start := box.position
	draw_texture_rect(Vault.icon(not speed),Rect2(start+Vector2(11,13),Vector2(41,41)),false)
	_label(name,start+Vector2(56,26),18,tint,HORIZONTAL_ALIGNMENT_LEFT,_display)
	_label(status,start+Vector2(214,26),13,JADE if lit else Atlas.THREAT,HORIZONTAL_ALIGNMENT_RIGHT)
	_label(progress,start+Vector2(56,49),14,TEXT)
	if selected and lit and not p.used:
		var label: String = key + ("   选择 +2 兵器" if taken else ("   补满生命  ·  +15 魂晶  ·  +2 兵器" if speed else "   选遗物  ·  +20 魂晶  ·  +2 兵器"))
		var width: float = _measure(label,16)+38
		var pos := Vector2(clampf(at.x,safe.position.x+width*0.5+10,safe.end.x-width*0.5-10),at.y+90)
		_panel(Rect2(pos-Vector2(width*0.5,22),Vector2(width,33)),GOLD)
		_label(label,pos,16,GOLD,HORIZONTAL_ALIGNMENT_CENTER)


func _draw_points(safe: Rect2) -> void:
	var near := level.nearest()
	var hero: Vector2 = player.get_global_transform_with_canvas().origin
	var above_hat: float = minf(hero.y-142,player.sprite_top_on_screen()-21)
	var axis: String = "F"
	if InputRouter.active_device == &"gamepad":
		axis = _gamepad(&"record")
	elif _touch_shown:
		axis = "互动"
	for point: Level.Point in level.points:
		var vault: bool = point.type in [&"vault_speed",&"vault_chain"]
		if not point.image.visible or (point.used and not vault):
			continue
		var door: bool = point.type == &"arch"
		var at: Vector2 = player.get_canvas_transform() * (point.at - Vector2(0, point.image.texture.get_height()+7))
		if vault:
			_vault_label(point,at,point==near,axis,safe)
			continue
		if point == near:
			at.y = minf(at.y,above_hat)
		if at.x < safe.position.x-8 or at.x > safe.end.x+8 or at.y < safe.position.y+26 or at.y > safe.end.y-100:
			continue
		if point != near and (map_box().grow(24).has_point(at) or (at.y < safe.position.y + 150 and at.x < safe.position.x + 425)):
			continue
		var tint: Color = GOLD if not door else Atlas.tint(run.map.rooms[point.dest].kind)
		if point.type == &"curse":
			tint = Atlas.THREAT
		elif point.type == &"scroll":
			tint = Color("#d9a8ff")
		elif point.type == &"scroll_dual":
			tint = JADE
		elif point.type == &"reforge":
			tint = Color("#ff9d57")
		var label: String = point.name
		if door and level.locked():
			label = "封锁"
			tint = Atlas.THREAT
		if point == near:
			if door:
				label = "前往 " + label if not level.locked() else "先消灭伏兵"
			elif point.type in [&"weapon",&"spoils",&"cache",&"cursed_cache"]:
				label = "查看 " + Weapons.get_weapon(point.item).display_name
				if point.rank > 0:
					label += "  +%d  %s" % [point.rank,Weapons.MOD_NAMES[point.affix]]
			elif point.type == &"gadget":
				label = "查看 " + Gadgets.NAMES[point.item]
			elif point.type in [&"scroll", &"scroll_dual"]:
				label = "研读 " + point.name
			elif point.type == &"reforge":
				label = "重铸词缀（%d 魂币）" % run.state.reforge_price()
			label = axis + "   " + label
			var width := _measure(label,17) + 36.0
			at.x = clampf(at.x,safe.position.x+width*0.5+12,safe.end.x-width*0.5-12)
			_panel(Rect2(at.x-width*0.5,at.y-30,width,35),tint)
			_label(label,at-Vector2(0,6),17,tint,HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var distance: float = absf(hero.x-at.x)
			if distance > 65.0:
				at.x = clampf(at.x,safe.position.x+47,safe.end.x-47)
				_label(label,at-Vector2(0,6),16,tint,HORIZONTAL_ALIGNMENT_CENTER,_display)
				_diamond(at,2.6,tint)
	if not level.room.hidden_exit.is_empty() and not run.visit().broken() and absf(player.position.x - level.room.wall_x()) < 48.0 and player.position.y > 165.0:
		_label("敲击裂纹", Vector2(clampf(hero.x,safe.position.x+60,safe.end.x-60),above_hat-3),17,JADE,HORIZONTAL_ALIGNMENT_CENTER)


func _draw_abilities(at: Vector2) -> void:
	var compact: bool = _touch_shown and InputRouter.active_device != &"gamepad"
	var cell: float = 125.0 if compact else 148.0
	var count: int = 4 if compact else 6
	var start: Vector2 = at - Vector2(cell*count*0.5,61)
	_panel(Rect2(start - Vector2(10,0),Vector2(cell*count+20,61)),BORDER)
	for i: int in count:
		var pos := start + Vector2(i*cell,0)
		if i > 0:
			draw_line(pos+Vector2(0,11),pos+Vector2(0,50),Color("#694445"))
		if i < 2:
			var id: StringName = run.state.weapon_slots[i]
			var cd: float = run.state.parry_cd if id == Weapons.OFF_ID else 0.0
			_ability(pos,&"",Weapons.get_weapon(id).display_name,&"attack" if i == 0 else &"parry",cd,Constants.PARRY_COOLDOWN,Gear.icon(id))
			var rank: int = run.state.weapon_ranks[i]
			if rank > 0:
				var accent := GOLD if rank == 2 else JADE
				var badge := pos+Vector2(10,9)
				draw_rect(Rect2(badge-Vector2(4,5),Vector2(25,17)),Color("#3d1822"))
				_label("+%d" % rank,badge+Vector2(0,8),14,accent)
				_label(Weapons.MOD_NAMES[run.state.weapon_mods[i]],pos+Vector2(cell-5,46),12,accent,HORIZONTAL_ALIGNMENT_RIGHT)
			if id == run.state.drawn_weapon():
				draw_line(pos+Vector2(9,59),pos+Vector2(cell-9,59),GOLD,2)
			_draw_school_pips(pos + Vector2(cell - 10, 12), Synergy.weapon_schools(id))
			if not run.state.weapon_synergy_list(i).is_empty():
				draw_rect(Rect2(pos + Vector2(10, 48), Vector2(5, 5)), Color("#78f2dc"))
		elif i < 4:
			var slot: int = i-2
			var id: StringName = run.state.gadget_slots[slot]
			var cd: float = run.state.gadget_cds[slot]
			_ability(pos,&"",Gadgets.SHORT[id],&"gadget_1" if slot == 0 else &"gadget_2",cd,maxf(cd,run.state.cooldown(slot)),Gear.icon(id))
			_draw_school_pips(pos + Vector2(cell - 10, 12), Synergy.gadget_schools(id))
			if not run.state.gadget_synergy_list(slot).is_empty():
				draw_rect(Rect2(pos + Vector2(10, 48), Vector2(5, 5)), Color("#78f2dc"))
		elif i == 4:
			_ability(pos,&"dash_icon","化蝶",&"dash",run.state.dash_cd,Constants.DASH_COOLDOWN)
		else:
			_ability(pos,&"flame_icon","彼岸蝶舞",&"skill",run.state.skill_cd,Constants.SKILL_COOLDOWN)
	if not compact:
		var keys: String = "F  互动      X  换手      空格  跳跃      Tab  舆图      Esc  暂停      F9  触控"
		if InputRouter.active_device == &"gamepad":
			keys = "左摇杆按下  互动     右摇杆按下  换手     View  舆图     Menu  暂停"
		_label(keys, Vector2(at.x,start.y+79 if run.map.layout >= Gen.M3A else start.y-12),14,TEXT,HORIZONTAL_ALIGNMENT_CENTER)


func _draw_scroll_badges(origin: Vector2) -> void:
	for s: int in Synergy.SCHOOL_COUNT:
		var pill := Rect2(origin + Vector2(s * 96.0, 0.0), Vector2(88.0, 26.0))
		var tint: Color = Synergy.SCHOOL_COLORS[s]
		draw_rect(pill, Color("#111727d8"))
		draw_rect(pill, Color(tint, 0.72), false, 1.0)
		draw_rect(Rect2(pill.position, Vector2(3.0, pill.size.y)), tint)
		draw_texture_rect(BiomeArt.school_icon(s), Rect2(pill.position + Vector2(7.0, 3.0), Vector2(20.0, 20.0)), false)
		_label(Synergy.SCHOOL_NAMES[s], pill.position + Vector2(31.0, 18.0), 13, tint)
		_label(str(run.state.scrolls[s]), pill.position + Vector2(80.0, 19.0), 16, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, _numbers)


func _draw_school_pips(right_top: Vector2, schools: Array[int]) -> void:
	for idx: int in schools.size():
		var pip := Rect2(right_top - Vector2(float(idx) * 9.0 + 6.0, 0.0), Vector2(6.0, 6.0))
		draw_rect(pip, Synergy.SCHOOL_COLORS[schools[idx]])
