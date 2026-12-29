extends "res://src/ui/hud.gd"

const Atlas = preload("res://src/ui/dungeon_map.gd")
const Level = preload("res://src/world/dungeon_room.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Gen = preload("res://src/core/dungeon_generator.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Gadgets = preload("res://src/core/gadget_catalog.gd")
const Relics = preload("res://src/core/relic_catalog.gd")
const Charms = preload("res://src/art/relic_art.gd")
const Gear = preload("res://src/art/armory_art.gd")
const Decor = preload("res://src/art/dungeon_art.gd")

var level: Level
var run: Run
var _reward: String
var _reward_left: float = 0.0


func _process(delta: float) -> void:
	super._process(delta)
	_reward_left = maxf(0.0, _reward_left - delta)


func loot(coins: int, crystals: int, elite: bool) -> void:
	_reward = "+%d 魂币     +%d 魂晶" % [coins, crystals]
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
	Atlas.paint(self,run,Rect2(pos+Vector2(7,39),Vector2(box.size.x-14,box.size.y-45)),false)
	var pause := pause_box()
	_panel(pause,BORDER)
	for x: int in [-5,4]:
		draw_rect(Rect2(pause.get_center()+Vector2(x-1,-7),Vector2(3,14)),GOLD)
	var ribbon := safe.position + Vector2(36,128)
	var flask: String = "饮药" if touch else ("↑" if pad else "R")
	_label("%s  血瓶 %d/%d" % [flask,run.state.flasks_remaining,run.state.flask_limit], ribbon,16,JADE)
	draw_texture_rect(Decor.prop(&"coin"),Rect2(ribbon+Vector2(122,-18),Vector2(21,21)),false)
	_label(str(run.state.coins),ribbon+Vector2(149,0),17,GOLD,HORIZONTAL_ALIGNMENT_LEFT,_numbers)
	draw_texture_rect(Decor.prop(&"crystal"),Rect2(ribbon+Vector2(207,-18),Vector2(21,21)),false)
	_label(str(run.state.crystals),ribbon+Vector2(234,0),17,JADE,HORIZONTAL_ALIGNMENT_LEFT,_numbers)
	if _reward_left > 0.0:
		_label(_reward,ribbon+Vector2(280,0),15,Color(GOLD,minf(1.0,_reward_left*2)))
	var status := ribbon + Vector2(0,26)
	if run.state.curse > 0:
		_label("诅咒  ·  受击即死    还需击杀 %d 名敌人" % run.state.curse,status,17,Atlas.THREAT)
		status.y += 24
	elif level.locked():
		_label("封门伏击    余敌 %d" % level.enemies_left(),status,16,Atlas.THREAT)
		status.y += 24
	for id: StringName in run.state.relics:
		draw_texture_rect(Charms.icon(id),Rect2(status-Vector2(2,19),Vector2(23,23)),false)
		_label(Relics.NAMES[id],status+Vector2(25,0),15,GOLD)
		status.x += 95
	_draw_points(safe)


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
		if not point.image.visible or point.used:
			continue
		var door: bool = point.type == &"arch"
		var at: Vector2 = player.get_canvas_transform() * (point.at - Vector2(0, point.image.texture.get_height()+7))
		if point == near:
			at.y = minf(at.y,above_hat)
		if at.x < safe.position.x-8 or at.x > safe.end.x+8 or at.y < safe.position.y+26 or at.y > safe.end.y-100:
			continue
		if point != near and (map_box().grow(24).has_point(at) or (at.y < safe.position.y + 150 and at.x < safe.position.x + 425)):
			continue
		var tint: Color = GOLD if not door else Atlas.tint(run.map.rooms[point.dest].kind)
		if point.type == &"curse":
			tint = Atlas.THREAT
		var label: String = point.name
		if door and level.locked():
			label = "封锁"
			tint = Atlas.THREAT
		if point == near:
			if door:
				label = "前往 " + label if not level.locked() else "先消灭伏兵"
			elif point.type in [&"weapon",&"spoils"]:
				label = "查看 " + Weapons.get_weapon(point.item).display_name
			elif point.type == &"gadget":
				label = "查看 " + Gadgets.NAMES[point.item]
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
	if not level.room.hidden_exit.is_empty() and not run.visit().broken() and absf(player.position.x - Gen.WALL_X) < 48.0 and player.position.y > 165.0:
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
			if id == run.state.drawn_weapon():
				draw_line(pos+Vector2(9,59),pos+Vector2(cell-9,59),GOLD,2)
		elif i < 4:
			var slot: int = i-2
			var id: StringName = run.state.gadget_slots[slot]
			var cd: float = run.state.gadget_cds[slot]
			_ability(pos,&"",Gadgets.SHORT[id],&"gadget_1" if slot == 0 else &"gadget_2",cd,maxf(cd,run.state.cooldown(slot)),Gear.icon(id))
		elif i == 4:
			_ability(pos,&"dash_icon","化蝶",&"dash",run.state.dash_cd,Constants.DASH_COOLDOWN)
		else:
			_ability(pos,&"flame_icon","彼岸蝶舞",&"skill",run.state.skill_cd,Constants.SKILL_COOLDOWN)
	if not compact:
		var keys: String = "F  互动      X  换手      空格  跳跃      Tab  舆图      Esc  暂停      F9  触控"
		if InputRouter.active_device == &"gamepad":
			keys = "左摇杆按下  互动     右摇杆按下  换手     View  舆图     Menu  暂停"
		_label(keys, Vector2(at.x,start.y-12),14,TEXT,HORIZONTAL_ALIGNMENT_CENTER)
