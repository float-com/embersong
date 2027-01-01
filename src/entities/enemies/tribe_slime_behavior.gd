extends RefCounted
## Per-enemy encounter state. Existing enemy code still owns health, rewards,
## hitstop, stagger, wall impacts and the common combat snapshot.
const Art = preload("res://src/art/tribe_slime_art.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const G = preload("res://src/core/dungeon_generator.gd")
const Shot = preload("res://src/entities/projectiles/wisp_projectile.gd")
const Spirit = preload("res://src/art/spirit_effect.gd")
const Effects = preload("res://src/art/combat_effect.gd")
const C = preload("res://src/core/combat_constants.gd")
const TRIBE_WARNING := 0.42
const ROCK_WARNING := 0.58
const POUNCE_WARNING := 0.48
const FUSE := 0.55
const BLAST := 74.0
const PANIC := 1.45
const BODY_HP := [83.0,53.0,43.0,67.0]
const IDS := [&"torch_brute",&"stone_slinger",&"pyro_slime",&"cryo_slime"]
const GLOW := [Color("#ff8242"),Color("#e69769"),Color("#ff4b24"),Color("#6bdcfc")]
var actor: Enemy
var index: int
var slime: bool
var ice_shell: bool
var panic := 0.0
var death_left := 0.0
var bounce := 0.0
var _spark := 0.0
var _owner: Node2D


func _init(body: Enemy) -> void:
	actor = body
	index = actor.kind-G.TORCH_BRUTE
	slime = actor.kind >= G.PYRO_SLIME
	actor.maximum_hp = BODY_HP[index]


func reset() -> void:
	ice_shell = actor.kind == G.CRYO_SLIME
	panic = 0.0
	death_left = 0.0
	bounce = 0.0
	_spark = 0.0
	_owner = null


func tick(delta: float, hero: Node2D) -> void:
	if not is_instance_valid(hero) or hero.get_parent()!=actor.get_parent():
		return
	var difference := hero.global_position - actor.global_position
	if panic>0.0:
		actor._windup_left = 0.0
		actor._lunge_left = 0.0
		if actor.is_on_wall() or fmod(panic,.36) < delta:
			actor.facing *= -1
		actor.velocity.x = actor.facing * 121
		_trail(delta)
		return
	if actor._lunge_left>0.0:
		_attack(delta,hero,difference)
		return
	actor.velocity.x = 0.0
	if actor._windup_left>0.0:
		if actor._windup_left > .16 and actor.kind != G.TORCH_BRUTE:
			_aim(hero)
		actor._windup_left = maxf(0.0,actor._windup_left-delta)
		if actor._windup_left<.00001:
			actor._windup_left = 0.0
			_release(hero)
		return
	if not actor.is_on_floor() or actor._attack_cooldown>0:
		return
	_aim(hero)
	var reach := 254 if slime else (315 if actor.kind==G.TORCH_BRUTE else 372)
	if absf(difference.x)>reach or absf(difference.y)>(182 if actor.kind==G.STONE_SLINGER else 104):
		return
	actor._has_swung = false
	match actor.kind:
		G.TORCH_BRUTE:
			actor._windup_left = TRIBE_WARNING
			actor.velocity.y = -188
			SfxSynth.play(&"screech")
		G.STONE_SLINGER:
			actor.smash = absf(difference.x)>61 or absf(difference.y)>36
			actor._windup_left = ROCK_WARNING if actor.smash else .38
			SfxSynth.play(&"step_stone")
		_:
			actor._windup_left = POUNCE_WARNING
			SfxSynth.play(&"flutter")


func _aim(hero: Node2D) -> void:
	actor.aim = hero.global_position + Vector2(0,-14)
	var dx := actor.aim.x-actor.global_position.x
	if absf(dx)>1: actor.facing = signf(dx)


func _release(hero: Node2D) -> void:
	match actor.kind:
		G.TORCH_BRUTE:
			actor._lunge_left = .79
			actor.velocity.x = 382.0 * actor.facing
			SfxSynth.play(&"cleave")
		G.STONE_SLINGER:
			if actor.smash:
				var shot := Shot.new()
				actor.get_parent().add_child(shot)
				shot.global_position = actor.combat_center()+Vector2(actor.facing*9,-7)
				shot.throw_rock(actor.aim,actor,hero,actor._scaled_attack(22.0))
				actor._attack_cooldown = 1.85
				SfxSynth.play(&"arrow")
			else:
				actor.velocity.x = 95.0 * actor.facing
				actor._lunge_left = .19
				SfxSynth.play(&"slice")
		_:
			actor.velocity = Vector2(clampf((actor.aim.x-actor.position.x)/.627,-330,330),-500)
			actor._lunge_left = .82
			SfxSynth.play(&"jump")


func _attack(delta: float, hero: Node2D, difference: Vector2) -> void:
	actor._lunge_left = maxf(0,actor._lunge_left-delta)
	var brute := actor.kind == G.TORCH_BRUTE
	var reach := 30.0 if brute else (23.0 if slime else 43.0)
	if brute: _trail(delta)
	if not actor._has_swung and absf(difference.x)<reach and absf(difference.y)<(24.0 if slime else 32.0):
		actor._has_swung = true
		var damage := actor._scaled_attack(17 if brute else (11 if slime else 12))
		var hurt: bool = hero.receive_enemy_attack(damage,actor,actor.combat_center())
		if hurt and actor.kind==G.CRYO_SLIME:
			hero.apply_chill()
			Spirit.new().play(actor.get_parent(),hero.combat_center(),&"ice_chip",actor.facing,18)
		if actor.stun_left>0: return
	if actor._lunge_left<=0 or actor.is_on_wall() or (slime and actor.is_on_floor()):
		actor._lunge_left = 0
		actor.velocity.x = 0
		actor._attack_cooldown = .95 if slime else 1.23
		if slime:
			bounce = .24
			SfxSynth.play(&"step_wood")


func _trail(delta: float) -> void:
	_spark -= delta
	if _spark<=0:
		_spark = .088
		Spirit.new().play(actor.get_parent(),actor.global_position-Vector2(actor.facing*10,5),&"mark",actor.facing,12)


func parried(hero: Node2D) -> void:
	var rushing := actor.kind==G.TORCH_BRUTE and actor._lunge_left>0
	actor.parry_stun(C.PARRY_STUN)
	if rushing:
		actor.receive_player_hit(24,Vector2(-actor.facing*535,-124),true,hero,&"parry",32,&"heavy")
	elif slime:
		actor.velocity = Vector2(-actor.facing*156,-148)
		actor._knockback_left = .26


func panic_or_shatter(source: Node2D) -> void:
	if ice_shell:
		var extra := shatter()
		actor._record_damage(extra,source,&"burn",true)
	elif actor.kind==G.TORCH_BRUTE and panic<=0:
		panic = PANIC
		actor._windup_left = 0
		actor._lunge_left = 0
		actor._attack_cooldown = PANIC + .25
		GameEvents.combat_bubble.emit(actor.combat_center(),"着火啦！")


func shatter() -> float:
	if not ice_shell:
		return 0.0
	ice_shell = false
	actor.parry_stun(1.05)
	Spirit.new().play(actor.get_parent(),actor.combat_center(),&"ice_chip",actor.facing,39.0)
	SfxSynth.play(&"frost_shatter")
	GameEvents.combat_bubble.emit(actor.combat_center()-Vector2(0,18),"碎冰！")
	return 22.0


func defend(amount: float, source: Node2D, fire: bool, weight: StringName) -> float:
	if ice_shell:
		if fire or weight in [&"heavy",&"dive"]:
			return amount + shatter()
		if weight == &"light":
			return amount*.7
	if fire and actor.kind==G.TORCH_BRUTE:
		panic_or_shatter(source)
	return amount


func die(source: Node2D) -> void:
	_owner = source
	actor._windup_left = 0
	actor._lunge_left = 0
	actor._mark_sprite.visible = false
	death_left = FUSE if actor.kind==G.PYRO_SLIME else .24
	actor.visible = true
	actor.velocity.x = clampf(actor.velocity.x,-265,265)
	actor.velocity.y = clampf(actor.velocity.y,-200,100)
	actor._update_visuals()


func ticking() -> bool:
	return actor.kind==G.PYRO_SLIME and death_left>0


func launch_bomb(push: Vector2) -> void:
	if ticking() and not push.is_zero_approx():
		actor.velocity = Vector2(clampf(push.x*1.25,-300,300),minf(-105,push.y))


func death_step(delta: float) -> void:
	if death_left <= 0: return
	death_left = maxf(0,death_left-delta)
	actor.velocity.y = minf(C.MAX_FALL_SPEED,actor.velocity.y+C.DOWN_GRAVITY*delta)
	actor.velocity.x = move_toward(actor.velocity.x,0,delta*121)
	actor.move_and_slide()
	if death_left < .00001:
		death_left = 0
		actor.visible = false
		actor.velocity = Vector2.ZERO
		if actor.kind==G.PYRO_SLIME:
			_explode()
	else:
		actor._clock += delta
		actor._update_visuals()


func _explode() -> void:
	var center := actor.combat_center()
	var stage := actor.get_parent()
	Effects.new().play(stage,center,&"dive",1,Color("#ff6c2e"),BLAST)
	Spirit.new().play(stage,center,&"cinders",1,BLAST)
	SfxSynth.play(&"bomb")
	var hero := actor._get_player()
	if is_instance_valid(hero) and hero.get_parent()==stage and center.distance_to(hero.combat_center())<=BLAST:
		hero.receive_enemy_attack(actor._scaled_attack(14.0),actor,center,false)
	for node: Node in actor.get_tree().get_nodes_in_group(&"training_enemies"):
		var foe := node as Enemy
		if foe==null or foe==actor or foe.get_parent()!=stage or not foe.is_alive(): continue
		if center.distance_to(foe.combat_center())>BLAST: continue
		# Consume oil before direct damage, even if the blast itself is lethal.
		foe.apply_burn(_owner)
		if foe.is_alive():
			var side := 1 if foe.global_position.x>=center.x else -1
			foe.receive_player_hit(32,Vector2(side*144,-90),true,_owner,&"burn",30,&"spell")


func pose() -> int:
	if not actor.is_alive(): return 6
	if actor._flash_left>.07: return 5
	if actor.stun_left>0: return 4
	if panic>0: return 8 if floori(actor._clock*12)%2==0 else 7
	if actor._windup_left>0:
		return 7 if actor.kind==G.STONE_SLINGER and actor.smash and actor._windup_left<.23 else 2
	if actor._lunge_left>0:
		if slime: return 3 if actor.velocity.y<0 else 7
		if actor.kind==G.TORCH_BRUTE: return 3 if floori(actor._clock*11)%2==0 else 7
		return 3
	if bounce>.13: return 2
	if bounce>.06: return 7
	return floori(actor._clock*4)%2


func animate() -> void:
	var body := actor._sprite
	body.texture = Art.frame(actor.kind,pose(),ice_shell)
	body.self_modulate = Color.WHITE
	if actor.is_alive():
		if slime and actor._windup_left>.0:
			var k := actor._windup_left/POUNCE_WARNING
			body.scale = Vector2(1.0-.16*k,1.0+.31*k)
		elif bounce>0.0:
			var t := bounce/.24
			var spring := .2*t*cos(t*TAU)
			body.scale = Vector2(1+spring,1-spring)
	elif ticking():
		var f := 1.0-death_left/FUSE
		body.scale = Vector2.ONE*(.86+.48*f+.06*sin(f*TAU*4))
		body.self_modulate = Color(1.4,1.0+.5*sin(f*TAU*4),.83)
	else:
		var t := clampf(death_left/.24,0,1)
		body.scale = Vector2(1+.12*(1-t),.45+.55*t)
		body.self_modulate = Color(1.25,1.0,1.0,t)
	body.position.y = roundf(-body.texture.get_height()*.5*body.scale.y)


func draw_threat() -> void:
	if ticking():
		var t := 1.0-death_left/FUSE
		var at := Vector2(0,-9)
		var pulse := Color(1.8,.09,.035,.72+.25*sin(t*TAU*4))
		actor.draw_circle(at,BLAST,Color(1,.08,.018,.12))
		Spirit.rim(actor,at,BLAST,BLAST,pulse,t*PI,84)
		Spirit.rim(actor,at,BLAST*t,BLAST*t,Spirit.GOLD,-t*PI,52,true)
		for i: int in 8:
			var d := Vector2.from_angle(i*TAU/8.0)
			var p := at+d*BLAST
			actor.draw_line(p,p-d*7,pulse,2)
	elif actor._windup_left>0:
		match actor.kind:
			G.STONE_SLINGER:
				if not actor.smash: return
				var start := Vector2(actor.facing*9,-23)
				var v := Shot.rock_velocity(actor.global_position+start,actor.aim)
				var time := clampf(absf(actor.to_local(actor.aim).x-start.x)/264.0,.46,1.05)
				for i: int in range(2,20):
					var t := time*i/20.0
					Spirit.dot(actor,start+v*t+Vector2(0,Shot.ROCK_GRAVITY*.5*t*t),Color(1.65,.91,.3,.76),2,2)
			G.TORCH_BRUTE:
				for i: int in 5:
					var x := actor.facing*(25+i*22+fmod(actor._clock*83,22))
					var p := Vector2(x,-5)
					var tone := Color(1.3,1.02,.32,1-i*.13)
					actor.draw_line(p,p-Vector2(actor.facing*5,3),tone,1.5)
					actor.draw_line(p,p-Vector2(actor.facing*5,-3),tone,1.5)
			_:
				var tint := Spirit.ICE if actor.kind==G.CRYO_SLIME else Spirit.GOLD
				var pulse := 1-actor._windup_left/POUNCE_WARNING
				Spirit.rim(actor,Vector2.ZERO,25-5*pulse,5,tint,actor._clock,36)
	elif actor._lunge_left>0 and actor.kind==G.TORCH_BRUTE:
		for i: int in 6:
			var p := Vector2(-actor.facing*(6+i*4),-2-i%3*2)
			Spirit.flame(actor,p,10-i,actor._clock*19+i)


func save_to(record: Dictionary) -> void:
	match actor.kind:
		G.TORCH_BRUTE: record["panic"] = panic
		G.PYRO_SLIME: record["fuse"] = death_left
		G.CRYO_SLIME: record["ice_shell"] = ice_shell


func restore(record: Dictionary, hero: Node2D) -> void:
	panic = float(record.get("panic",0))
	ice_shell = bool(record.get("ice_shell",false))
	death_left = float(record.get("fuse",0))
	_owner = hero
