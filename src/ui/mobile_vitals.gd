extends RefCounted
## One silhouette, two stacked gauges and a single 26 px inventory line.
const Biome = preload("res://src/art/biome_art.gd")
const Loot = preload("res://src/art/dungeon_art.gd")
const Synergy = preload("res://src/core/synergy_catalog.gd")
const Limits = preload("res://src/core/combat_constants.gd")
const State = preload("res://src/core/run_state.gd")
const PAPER := Color("#fff1db")
const GOLD := Color("#f4c380")
const MINT := Color("#8cf6dc")
const INK := Color("#100f1ee0")


static func draw(h, safe: Rect2, state: State, combat: bool) -> void:
	var a := safe.position+Vector2(16,11)
	var c := a+Vector2(34,34)
	h.draw_colored_polygon(PackedVector2Array([a+Vector2(30,1),a+Vector2(285,1),a+Vector2(302,17),
		a+Vector2(295,56),a+Vector2(276,64),a+Vector2(30,64)]),INK)
	h.draw_line(a+Vector2(54,1),a+Vector2(284,1),Color("#e5aa7196"))
	h.draw_circle(c,36.0,Color("#2f1622"))
	h.draw_arc(c,35.0,-1.6,4.68,56,GOLD,1.35,true)
	h.draw_arc(c,37.0,-1.16,.94,32,Color("#fb7346"),1.0,true)
	var name_tag := "胡桃"
	if state.is_low_hp(): name_tag += "　血之灶火"
	elif state.skill_active(): name_tag += "　蝶舞 %.1f" % state.skill_left
	elif state.parry_crit_left>0: name_tag += "　必暴"
	h._label(name_tag,a+Vector2(80,21),17,GOLD,HORIZONTAL_ALIGNMENT_LEFT,h._display)
	h._label("%d / %d"%[ceili(state.hp),ceili(state.max_hp)],a+Vector2(284,21),15,PAPER,HORIZONTAL_ALIGNMENT_RIGHT,h._numbers)
	var hp := clampf(state.hp/maxf(1,state.max_hp),0,1)
	var rally := clampf(state.rally/maxf(1,state.max_hp),0,1-hp)
	var power := clampf(state.energy/Limits.ULTIMATE_ENERGY,0,1)
	_gauge(h,Rect2(a+Vector2(79,28),Vector2(206,10)),hp,Color("#ff5f47" if state.is_low_hp() else "#db3547"),rally)
	_gauge(h,Rect2(a+Vector2(79,48),Vector2(163,6)),power,MINT if power<1 else GOLD)
	h._label("%d%%"%roundi(power*100.0),a+Vector2(286,57),13,MINT if power<1 else GOLD,HORIZONTAL_ALIGNMENT_RIGHT,h._numbers)
	if not combat: return
	var row := a+Vector2(4,76)
	h.draw_rect(Rect2(row,Vector2(303,27)),Color("#101623aa"))
	var vial := row+Vector2(15,13)
	h.draw_circle(vial+Vector2(0,2),7,INK)
	h.draw_circle(vial+Vector2(0,2),6,Color("#c33838"))
	h.draw_rect(Rect2(vial-Vector2(3,9),Vector2(6,7)),GOLD)
	h.draw_line(vial-Vector2(5,3),vial+Vector2(5,-3),PAPER,2)
	h.draw_circle(vial+Vector2(-2,1),1.5,PAPER)
	h._label("%d/%d"%[state.flasks_remaining,state.flask_limit],row+Vector2(27,19),16,PAPER,HORIZONTAL_ALIGNMENT_LEFT,h._numbers)
	for x: int in [64,222]: h.draw_line(row+Vector2(x,5),row+Vector2(x,22),Color("#ad926979"))
	for i: int in 3:
		var p := row+Vector2(71+51*i,4)
		h.draw_texture_rect(Biome.school_icon(i),Rect2(p,Vector2(19,19)),false)
		h._label(str(state.scrolls[i]),p+Vector2(22,15),16,Synergy.SCHOOL_COLORS[i],HORIZONTAL_ALIGNMENT_LEFT,h._numbers)
	h.draw_texture_rect(Loot.prop(&"coin"),Rect2(row+Vector2(227,3),Vector2(20,20)),false)
	h._label(str(state.coins),row+Vector2(250,19),16 if state.coins<10000 else 12,GOLD,HORIZONTAL_ALIGNMENT_LEFT,h._numbers)


static func _gauge(h: Control, box: Rect2, ratio: float, color: Color, reserve:=0.0) -> void:
	h.draw_rect(box.grow(2),Color("#896044"))
	h.draw_rect(box.grow(1),Color("#0b0d17"))
	h.draw_rect(box,Color("#382932"))
	if reserve>0: h.draw_rect(Rect2(box.position,Vector2(roundf(box.size.x*(ratio+reserve)),box.size.y)),Color("#ef943c"))
	if ratio<=0: return
	var w := roundf(box.size.x*ratio)
	h.draw_rect(Rect2(box.position,Vector2(w,box.size.y)),color.darkened(.20))
	h.draw_rect(Rect2(box.position,Vector2(w,box.size.y*.62)),color)
	h.draw_rect(Rect2(box.position,Vector2(w,1)),color.lightened(.55))
	h.draw_line(box.position+Vector2(w,0),box.position+Vector2(w,box.size.y),PAPER,1.3)
