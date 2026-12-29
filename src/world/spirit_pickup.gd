extends Node2D
## Independent coin/crystal bodies. They keep their complete ballistic state in
## a Visit when its scene is unloaded. Only crossing the hero grants credit.
const Decor = preload("res://src/art/dungeon_art.gd")
const Spirit = preload("res://src/art/spirit_effect.gd")
const Snapshot = preload("res://src/core/combat_snapshot.gd")
const Layers = preload("res://src/core/collision_layers.gd")
const MAGNET_RADIUS: float = 112.0
const GRAVITY: float = 612.0
const REST: int = 3
const RADIUS: float = 5.0

signal collected
var hero: Node2D
var kind: StringName
var value: int
var elite: bool
var velocity: Vector2
var age: float = 0.0
var bounces: int = 0
var pull: bool = false
var _trail := PackedVector2Array()
var _face: Sprite2D
var _color: Color
var _credited: bool = false


func launch(target: Node2D, origin: Vector2, motion: Vector2, type: StringName, amount: int, rare: bool) -> void:
	hero = target
	kind = type
	value = amount
	elite = rare
	velocity = motion
	position = origin
	z_index = 7
	target.get_parent().add_child(self)
	_color = Spirit.GOLD if kind == &"coin" else Spirit.JADE
	var unlit := CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unlit
	var halo := Sprite2D.new()
	halo.texture = Decor.light_texture()
	halo.use_parent_material = true
	halo.scale = Vector2.ONE*0.25
	halo.self_modulate = Color(_color,0.31)
	add_child(halo)
	_face = Sprite2D.new()
	_face.texture = Decor.prop(kind)
	_face.use_parent_material = true
	_face.modulate = Color(1.43,1.18,1.02) if kind == &"coin" else Color(1,1.51,1.38)
	add_child(_face)
	queue_redraw()


func snapshot() -> Dictionary:
	return {
		"pos":Snapshot.pack(position),"vel":Snapshot.pack(velocity),"value":value,"kind":String(kind),
		"elite":elite,"age":age,"bounces":bounces,"pull":pull
	}


func resume(data: Dictionary, target: Node2D) -> void:
	launch(target,Snapshot.unpack(data.pos),Snapshot.unpack(data.vel),StringName(data.kind),int(data.value),data.elite)
	age = data.age
	bounces = data.bounces
	pull = data.pull


func _physics_process(delta: float) -> void:
	if _credited or HitstopManager.frozen() or not is_instance_valid(hero):
		return
	age += delta
	var destination := hero.position + Vector2(0,-20)
	var gap := destination-position
	var delay: float = 0.35 if kind == &"coin" else 0.61
	if not pull and bounces > 0 and age >= delay and gap.length_squared() <= MAGNET_RADIUS*MAGNET_RADIUS:
		pull = true
	if pull:
		var speed: float = clampf(velocity.length()+delta*1370.0,92.0,548.0)
		var angle: float = rotate_toward(velocity.angle(),gap.angle(),delta*18)
		if gap.dot(velocity) < 0 or gap.length_squared() < 729:
			angle = gap.angle()
		velocity = Vector2.from_angle(angle) * speed
		_trail.append(position)
		if _trail.size() > 8:
			_trail.remove_at(0)
		position += velocity * delta
		if gap.length() < maxf(speed*delta,10.0):
			_credited = true
			Spirit.new().play(get_parent(),destination,kind,velocity.angle())
			SfxSynth.pickup()
			queue_free()
			collected.emit()
			return
	elif bounces < REST:
		_ballistic_step(delta)
	if kind == &"coin":
		_face.scale.x = 0.22 + 0.78*absf(cos(age*7 + value*0.52))
	_face.position.y = roundf(sin(age*5.2)*1.5) if bounces == REST and not pull else 0
	queue_redraw()


func _ballistic_step(delta: float) -> void:
	velocity.y = minf(velocity.y+GRAVITY*delta,461)
	var next := position+velocity*delta
	var mask: int = Layers.WORLD
	var foot := Vector2(0,RADIUS)
	if velocity.y > 0:
		mask |= Layers.ONE_WAY
	var ray := PhysicsRayQueryParameters2D.create(position+foot,next+foot,mask)
	var contact := get_world_2d().direct_space_state.intersect_ray(ray)
	if not contact.is_empty():
		var normal: Vector2 = contact.normal
		next = contact.position + normal*0.34 - foot
		if normal.y < -0.5:
			bounces += 1
			velocity = Vector2(velocity.x*0.68,-absf(velocity.y)*0.45)
			if bounces >= REST:
				velocity = Vector2.ZERO
		else:
			velocity = velocity.bounce(normal)*0.62
	position = next


func _draw() -> void:
	if pull:
		for i: int in _trail.size():
			var p := _trail[i]-position
			var strength: float = (i+1.0)/_trail.size()
			var end := _trail[i+1]-position if i+1 < _trail.size() else Vector2.ZERO
			draw_line(p,end,Color(_color,strength*0.72),1+strength*2)
			Spirit.dot(self,p+Vector2(-4,5*sin(age*14+i)),Color(_color,strength),2)
	elif fmod(age+value*0.12,0.84) < 0.25:
		Spirit.glint(self,Vector2(5,-6),_color,2)
