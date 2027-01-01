extends Node2D
## Vertical climbable iron/silk temple chain with subtle pass-by sway physics.

const BiomeArt = preload("res://src/art/biome_art.gd")
const Props = preload("res://src/art/courtyard_props.gd")

var top_y: float = 112.0
var bottom_y: float = 236.0
var requires_slab: int = -1
var _sway: float = 0.0
var _sway_vel: float = 0.0
var swing_angle := 0.0
var _links: Array[Sprite2D] = []
var _tassel: Sprite2D
var _clock: float = 0.0


func setup(x: float, top: float, bottom: float, slab_gate: int = -1) -> void:
	position = Vector2(x, top)
	top_y = top
	bottom_y = maxf(top + 32.0, bottom)
	requires_slab = slab_gate
	z_index = 1
	add_to_group(&"climb_chains")


func _ready() -> void:
	# Crypt return chains (requires_slab >= 0) anchor visually at the stone opening rim
	# (below Y=240) instead of floating a timber bracket above the unbroken floor, while
	# keeping top_y = 204 so climbing out vaults effortlessly onto the main lane.
	var visual_top_offset: float = maxf(0.0, 240.0 - top_y) if requires_slab >= 0 else 0.0
	if requires_slab < 0:
		var bracket := Sprite2D.new()
		bracket.texture = BiomeArt.chain_anchor()
		bracket.position = Vector2(0.0, 2.0)
		add_child(bracket)
	var link_tex: CanvasTexture = BiomeArt.chain_link()
	var span: float = bottom_y - (top_y + visual_top_offset)
	var count: int = maxi(2, floori((span - 8.0) / 14.0))
	for i: int in count:
		var link := Sprite2D.new()
		link.texture = link_tex
		link.position = Vector2(0.0, visual_top_offset + 12.0 + float(i) * 14.0)
		add_child(link)
		_links.append(link)
	_tassel = Sprite2D.new()
	_tassel.texture = Props.tassel()
	_tassel.position = Vector2(0.0, visual_top_offset + 12.0 + float(count) * 14.0)
	add_child(_tassel)


func _physics_process(delta: float) -> void:
	_clock += delta
	var spring: float = -28.0 * _sway - 4.8 * _sway_vel
	_sway_vel += spring * delta
	_sway = clampf(_sway + _sway_vel * delta, -0.32, 0.32)
	var idle_wind: float = sin(_clock * 1.4 + position.x * 0.03) * 0.024
	swing_angle = _sway + idle_wind
	var angle := swing_angle
	var count: int = maxi(1, _links.size())
	for i: int in _links.size():
		var frac: float = float(i + 1) / float(count)
		var bend: float = sin(angle) * frac * frac * 22.0
		_links[i].position.x = roundf(bend)
		_links[i].rotation = angle * frac * 0.65
	if is_instance_valid(_tassel):
		_tassel.position.x = roundf(sin(angle) * 23.0)
		_tassel.rotation = angle * 0.85


func local_bend(world_y: float) -> float:
	var start := maxf(top_y,240.0) if requires_slab >= 0 else top_y
	var f := clampf((world_y-start+2.0)/(14.0*maxi(1,_links.size())),0.0,1.0)
	return sin(swing_angle)*f*f*22.0


func impulse(vx: float) -> void:
	_sway_vel = clampf(_sway_vel + vx * 0.008, -2.6, 2.6)


func can_grab(feet_pos: Vector2, broken_slabs: Array[int] = []) -> bool:
	if requires_slab >= 0 and requires_slab not in broken_slabs:
		return false
	var dx: float = absf(feet_pos.x - global_position.x)
	if dx > 14.0:
		return false
	var chest_y: float = feet_pos.y - 14.0
	return chest_y >= top_y - 6.0 and feet_pos.y <= bottom_y + 16.0


func clamp_feet_y(feet_y: float) -> float:
	return clampf(feet_y, top_y + 8.0, bottom_y + 12.0)
