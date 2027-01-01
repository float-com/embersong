extends Node2D
## One short-lived crest per successful counter. Gameplay resolves on frame zero.
const W = preload("res://src/core/weapon_catalog.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const Volley = preload("res://src/entities/projectiles/ranged_volley.gd")
const Layers = preload("res://src/core/collision_layers.gd")
const COPPER := Color("#ff9634")
const GOLD := Color("#ffe4a0")
const JADE := Color("#86ffe0")
var mirror := false
var age := 0.0
var side := 1.0


static func release(user: Node2D, source: Node2D) -> void:
	var slot: int = user.state.guard_slot()
	if slot < 0: return
	var id: StringName = user.state.weapon_slots[slot]
	if id == W.OFF_ID: return
	var crest := new()
	user.get_parent().add_child(crest)
	crest.add_to_group(&"training_transients")
	crest.z_index = 8
	crest.side = user.facing
	crest.global_position = user.combat_center() + Vector2(10*user.facing,-2)
	crest.mirror = id == W.MIRROR
	if crest.mirror:
		var target := source as Enemy
		if is_instance_valid(source) and "_source" in source:
			target = source.get("_source") as Enemy
		if is_instance_valid(target) and target.is_alive():
			target.apply_blossom(user)
			target.apply_blossom(user)
		user.state.gain_energy(18)
		Volley.fire(user,slot,false,target)
	else:
		crest._shock(user,slot)


func _shock(user: Node2D, slot: int) -> void:
	var center: Vector2 = user.combat_center()
	var space := get_world_2d().direct_space_state
	for node: Node in get_tree().get_nodes_in_group(&"training_enemies"):
		var foe := node as Enemy
		if not foe or foe.get_world_2d() != get_world_2d() or not foe.is_alive(): continue
		var v := foe.combat_center() - center
		if side*v.x < -6 or v.length() > 110 or absf(v.y)>52: continue
		var ray := PhysicsRayQueryParameters2D.create(center,foe.combat_center(),Layers.WORLD)
		if not space.intersect_ray(ray).is_empty(): continue
		var hit: float = user._weapon_impact(foe,18.0,Vector2(side*396,-76),false,112.0,&"heavy",
			user.state.weapon_ranks[slot],user.state.weapon_mods[slot],-side,W.WARDEN,
			user.state.weapon_synergy_list(slot),-1,true,&"parry")
		if hit>0: user.credit_rally(hit)
	GameEvents.shockwave_requested.emit(global_position,.67)
	SfxSynth.play(&"clang")


func _process(delta: float) -> void:
	if HitstopManager.frozen(): return
	age += delta
	if age >= .37:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	var t := minf(1,age/.37)
	var f := 1.0 - smoothstep(.27,1,t)
	var flare := 1.0 - pow(1.0-t,3.0)
	var radius := 18.0 + flare * (24.0 if mirror else 31.0)
	var tint := Color("#ff5544") if mirror else COPPER
	draw_set_transform(Vector2.ZERO,0,Vector2(side,1))
	draw_arc(Vector2.ZERO,radius,-PI,PI,48,Color(tint,.27*f),6.0)
	draw_arc(Vector2.ZERO,radius,-PI,PI,48,Color(GOLD,.93*f),1.25)
	draw_arc(Vector2.ZERO,radius-6,-PI,PI,48,Color(tint,.87*f),2)
	draw_arc(Vector2.ZERO,radius+3,-1.1,1.1,24,Color(GOLD,f),2)
	if mirror:
		for i: int in 5:
			var u := Vector2.from_angle(i * TAU/5 - PI/2 + t)
			var petal := u * radius * .51
			draw_arc(petal,radius*.32,0,TAU,20,Color(JADE,f),1.6)
			draw_circle(u*radius,2.5,Color(GOLD,f))
			draw_line(u*(radius+3),u*(radius+10),Color(tint,f),2)
	else:
		for i: int in 8:
			var u := Vector2.from_angle(i*PI/4 + t*.28)
			for j: int in 3:
				var p := u * (radius-10-j*3)
				var w := u.orthogonal() * 4.5
				if (1<<j) & i:
					draw_line(p-w,p+w,Color(GOLD,f),1.65)
				else:
					draw_line(p-w,p-w*.25,Color(GOLD,f),1.65)
					draw_line(p+w,p+w*.25,Color(GOLD,f),1.65)
		for i: int in 2:
			var reach := 22+flare*79-i*11
			draw_arc(Vector2.ZERO,reach,-.49,.49,24,Color(GOLD if i==0 else COPPER,f),2.2)
		for i: int in 15:
			var ray := Vector2.from_angle(sin(2.8*i)*.58)
			var distance := (26.0+fmod(i*13.3,28.0))+flare*62.0
			draw_line(ray*distance,ray*(distance+9.0),Color(tint if i%3 else GOLD,f),1.4)
