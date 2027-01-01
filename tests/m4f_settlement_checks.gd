extends "res://tests/m2_suite.gd"
## Inspect the very same measured strings used by the victory / defeat painter.
const Page = preload("res://src/ui/field_menu.gd")
const Layout = preload("res://src/ui/settlement_layout.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const RESULT := {"bill":{"base":44,"elite":10,"vaults":15,"boss":18,"heat_bonus":9,"retained":1,
	"total":97,"before":19,"after":116},"rating":"S","title":"零伤赤蝶","no_hit_boss":true,
	"parry_breaks":3,"unlocked_heat":1,"new_outfits":["snow_plum"],"new_achievements":["first_clear_wuwang"]}
var screen := SubViewport.new()
var page := Page.new()
var data := Run.new()
var picks: Array[int] = []


func exercise() -> bool:
	screen.size = Vector2i(1600,720)
	add_child(screen)
	screen.add_child(page)
	page.chosen.connect(func(i: int) -> void: picks.append(i))
	data.start(7726,SaveManager.default_meta())
	data.elapsed = 3721
	data.state.best_streak = 33
	var portraits := {}
	for id: StringName in Outfits.ALL_IDS:
		data.state.outfit_id = id
		_open(true,1)
		var tex := page.settlement.portrait
		_check(tex!=null and tex.get_width()>=256 and not portraits.has(tex.get_rid()),"independent full size result painting %s"%id)
		if tex: portraits[tex.get_rid()]=true
	for won: bool in [false,true]:
		for w: int in [1600,1680,1280,960,854]:
			screen.size = Vector2i(w,720)
			for n: int in range(12):
				_open(won,n)
				var tag := "%dx720 win=%s count=%d"%[w,won,n]
				var m := page.settlement.layout()
				_check(_bounds(m,n) and page.settlement.warm==won and page.settlement.visible,"cards, chips and theme "+tag)
				var reason := _strings(m,n)
				_check(reason.is_empty(),"label %s %s"%[tag,reason])
	page.dismiss()
	await _actions()
	page.show_report(data,false,"灯火暂歇","未拾碑文")
	_check(page.settlement.layout().buttons.size()==1 and page._panel().encloses(page._item_rect(0)),"classic title-only settlement")
	page.dismiss()
	_check(not page.settlement.visible and not get_tree().paused,"result overlay dismissed and world resumed")
	return true


func _open(won: bool, n: int) -> void:
	data.boss_defeated=won
	data.kills=0
	for i: int in Gen.MONSTERS.size():
		var count := 0 if (i*7+2)%11>=n else 3+i
		data.defeated[i]=count
		data.kills+=count
	var result := RESULT.duplicate(true)
	if not won:
		result.rating="B"
		result.title="夜行客"
		result.no_hit_boss=false
		result.unlocked_heat=-1
		result.new_outfits=[]
	page.show_m3b_report(data,won,"血月散尽，一盏红灯送煞影入往生！" if won else "血月未退，回前厅淬火整备，再来斩它！","捞月　夜客　归灯",result)


func _separate(boxes: Array[Rect2], outer: Rect2) -> bool:
	for i: int in boxes.size():
		if not outer.encloses(boxes[i]) or not boxes[i].has_area(): return false
		for j: int in range(i):
			if boxes[i].intersects(boxes[j]): return false
	return true


func _bounds(m: Layout, n: int) -> bool:
	if not Rect2(Vector2.ZERO,screen.size).encloses(m.frame.grow(7*m.unit)): return false
	if m.roster.size()!=n or m.rows!=(0 if not n else (1 if n<=6 else 2)): return false
	var parts: Array[Rect2] = [m.bill,m.honors,m.portrait,m.hero_title,m.quote]
	parts.append_array(m.stats)
	parts.append_array(m.buttons)
	var rows := {}
	for i: int in Gen.MONSTERS.size():
		var box := page.roster_box(m.frame,i)
		if data.defeated[i]==0:
			if box.has_area(): return false
			continue
		if not box.has_area() or not m.frame.encloses(box): return false
		var b: Rect2 = m.roster[i]
		if b.size.x<76 or b.size.y<72: return false
		parts.append(b)
		rows[b.position.y]=(rows[b.position.y] as Rect2).merge(b) if rows.has(b.position.y) else b
	for row: Rect2 in rows.values():
		if absf(row.get_center().x-(m.x+m.w*.5))>.1: return false
	return rows.size()==m.rows and _separate(parts,Rect2(0,0,m.width,660)) and m.chips.size()==6 and _separate(m.chips,m.bill)


func _strings(m: Layout, n: int) -> String:
	var all_names := PackedStringArray()
	for t: float in [0.0,3.3]:
		page.settlement.clock=t
		var labels := page.settlement.measured_labels()
		var kills := 0
		for i: int in labels.size():
			var a: Dictionary = labels[i]
			all_names.append(a.value)
			if a.value.begins_with("×"): kills+=1
			if a.value=="×0" or not a.box.grow(2).encloses(a.rect) or not Rect2(0,0,m.width,660).encloses(a.rect):
				return "%s exceeded %s at %s"%[a.value,a.box,a.rect]
			for j: int in range(i):
				var b: Dictionary = labels[j]
				if a.rect.intersects(b.rect): return "%s %s / %s %s"%[a.value,a.rect,b.value,b.rect]
		if kills!=n: return "counted %d / %d"%[kills,n]
	if ("此行轻装探路 · 尚未斩敌" in all_names)!=(n==0): return "empty treatment"
	if not "+97" in all_names or not "余额    19  →  116" in all_names: return "bill incomplete"
	if not "碑文  ·  捞月　夜客　归灯" in all_names: return "lore lost"
	return ""


func _actions() -> void:
	for device: int in 4:
		_open(true,4)
		var index := device%2
		var event: InputEvent
		if device==0:
			var touch := InputEventScreenTouch.new()
			touch.position=page._item_rect(index).get_center()
			touch.pressed=true
			event=touch
		elif device==1:
			var click := InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_LEFT
			click.position=page._item_rect(index).get_center()
			click.pressed=true
			event=click
		elif device==2:
			var key := InputEventKey.new()
			key.physical_keycode=KEY_1
			key.pressed=true
			event=key
		else:
			var axis := InputEventJoypadMotion.new()
			axis.axis=JOY_AXIS_LEFT_X
			axis.axis_value=1
			page._input(axis)
			var button := InputEventJoypadButton.new()
			button.pressed=true
			button.button_index=JOY_BUTTON_A
			event=button
		page._input(event)
		page._input(event)
		_check(page.settlement.pressed==index and picks.size()==device,"single immediate pressed state %d"%device)
		for frame: int in 20:
			await get_tree().physics_frame
			if picks.size()>device: break
		_check(picks.size()==device+1 and picks.back()==index,"one confirmation while paused %d"%device)
		page.dismiss()
