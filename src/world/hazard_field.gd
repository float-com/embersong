extends Node2D
## The traps, the pyre and the next wave all use the room's integer surfaces.
## Their clocks advance on the same simulation step as damage and dodge.
const Gen = preload("res://src/core/dungeon_generator.gd")
const C = preload("res://src/core/combat_constants.gd")
const Run = preload("res://src/core/dungeon_run.gd")
const Spirit = preload("res://src/art/spirit_effect.gd")
const Player = preload("res://src/entities/player/player_controller.gd")
const Enemy = preload("res://src/entities/enemies/training_enemy.gd")
const PERIOD: float = 3.1
const WARNING: float = 0.69
const BURN: float = 0.73

var room: Gen.Room
var visit: Run.Visit
var hero: Player
var foes: Array[Enemy]


func configure(run: Run, player: Player, actors: Array[Enemy]) -> void:
	room = run.room()
	visit = run.visit()
	hero = player
	foes = actors
	z_index = 1
	var unlit := CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unlit
	hero.fire_step.connect(leave_embers)


func leave_embers(at: Vector2) -> void:
	var p := Vector2(roundf(at.x),room.ground_below(at, visit.broken_slabs))
	if not visit.trails.is_empty():
		var previous: Array = visit.trails.back().pos
		if absf(previous[0]-p.x) < 6 and p.y == previous[1]:
			visit.trails.back().left = C.FIRE_PATH_TIME
			return
	visit.trails.append({"pos":[p.x,p.y],"left":C.FIRE_PATH_TIME})


func _physics_process(delta: float) -> void:
	if HitstopManager.frozen():
		return
	visit.hazard_clock = fposmod(visit.hazard_clock+delta,PERIOD)
	for trap: Vector3i in room.hazards:
		var burning: bool = trap.z == Gen.FIRE
		if burning and not fire_live():
			continue
		var point := Vector2(trap.x,trap.y)
		var h: float = 26 if burning else 11
		if _touches(hero.global_position-point,h):
			hero.receive_enemy_attack(18 if burning else 13,self,point,false)
		for foe: Enemy in foes:
			if not foe.is_alive() or foe.trap_left > 0 or (foe._knockback_left <= 0 and foe.stun_left <= 0 and absf(foe.velocity.x) < 100):
				continue
			if _touches(foe.global_position-point,h):
				foe.trap_left = 0.7
				foe.receive_player_hit(34 if burning else 26,Vector2.ZERO,false,hero,&"blossom",18,&"trap")
				Spirit.new().play(self,foe.combat_center(),&"mark",1,21)
	for i: int in range(visit.trails.size()-1,-1,-1):
		var patch: Dictionary = visit.trails[i]
		patch.left -= delta
		if patch.left <= 0.00001:
			visit.trails.remove_at(i)
			continue
		var point := Vector2(patch.pos[0],patch.pos[1])
		for foe: Enemy in foes:
			if foe.trail_left > 0 or not foe.is_alive():
				continue
			var gap := foe.global_position-point
			if absf(gap.x) < 15 and absf(gap.y) < 24:
				foe.trail_left = 0.36
				foe.receive_player_hit(hero.blossom_damage(8),Vector2.ZERO,false,hero,&"blossom",4,&"spell")
	queue_redraw()


static func _touches(offset: Vector2, height: float) -> bool:
	return absf(offset.x) <= Gen.DANGER_HALF+5 and offset.y <= 3 and offset.y >= -height


func fire_live() -> bool:
	return visit.hazard_clock >= WARNING and visit.hazard_clock < WARNING+BURN


func _draw() -> void:
	for trap: Vector3i in room.hazards:
		var p := Vector2(trap.x,trap.y)
		Spirit.dot(self,p+Vector2(-24,-2),Color("#25192b"),48,5)
		for i: int in 6:
			var nail := p+Vector2(-20+i*8,0)
			Spirit.dot(self,nail-Vector2(3,1),Color("#725059"),7,2)
			Spirit.dot(self,nail,Spirit.GOLD if trap.z == Gen.SPIKES else Spirit.ICE,2)
			if trap.z == Gen.SPIKES:
				for y: int in 11:
					var w: int = (10-y)/3
					Spirit.dot(self,nail-Vector2(w,y+1),Color("#862038"),2*w+1)
					Spirit.dot(self,nail-Vector2(w,y+1),Spirit.GOLD if y > 7 else Spirit.PEACH,1+int(w>1))
				if fposmod(visit.hazard_clock*1.9+i*0.12,1) < 0.17:
					Spirit.glint(self,nail-Vector2(0,10),Spirit.RED,2)
			elif fire_live():
				Spirit.flame(self,nail,24+7*sin(visit.hazard_clock*17+i),visit.hazard_clock*13+i,true)
			else:
				Spirit.flame(self,nail,3+1.5*sin(visit.hazard_clock*7+i),i,true)
		if trap.z == Gen.FIRE and visit.hazard_clock < WARNING:
			Spirit.warning(self,p,Gen.DANGER_HALF,visit.hazard_clock/WARNING)
	for patch: Dictionary in visit.trails:
		var p := Vector2(patch.pos[0],patch.pos[1])
		var strength: float = minf(1.0,patch.left*2)
		var t: float = patch.left*11
		Spirit.dot(self,p-Vector2(8,0),Color(1.62,0.26,0.12,strength),17,2)
		for j: int in 3:
			Spirit.flame(self,p+Vector2((j-1)*5,0),(12+6*sin(t+j*2))*strength,t+j)
		Spirit.dot(self,p+Vector2(6*sin(t),-fposmod(t*4,24)),Spirit.GOLD,1,2)
	if visit.wave_left > 0:
		var u: float = 1-visit.wave_left/C.WAVE_WARNING
		for index: int in range(room.wave_end(visit.wave-1),room.wave_end(visit.wave)):
			var location: Vector3i = room.spawns[index]
			var p := Vector2(location.x,location.y)
			Spirit.rim(self,p,23-7*u,6,Spirit.ICE,u*4.5)
			Spirit.rim(self,p,28-7*u,8,Spirit.INDIGO,-u*5)
			for j: int in 3:
				var x: float = sin(j*2.1+u*8)*(16.0-12*u)
				var y: float = -80.0*(1-u)*(1-u)-j*4
				Spirit.flame(self,p+Vector2(x,y),11+u*9,u*6+j,true)
