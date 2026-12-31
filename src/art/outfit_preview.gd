extends Node2D
## Isolated preview. No PlayerState, input simulation, combat events or saves.
## The origin is the same foot pivot as the main player.
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Accessories = preload("res://src/art/outfit_accessories.gd")
const O = preload("res://src/core/outfit_catalog.gd")

var body := Sprite2D.new()
var ghost := Sprite2D.new()
var hat := Sprite2D.new()
var layers: Array[Sprite2D] = []
var weapons: Array[Sprite2D] = []
var _palette: ShaderMaterial
var _ribbon: ShaderMaterial
var _id: StringName
var _clock: float
var _dance: bool


func _init() -> void:
	add_child(body)
	add_child(ghost)
	ghost.add_child(hat)
	_palette = Pixel.palette_material(O.DIRECTOR_COLORS)
	_ribbon = Pixel.palette_material(O.DIRECTOR_COLORS)
	ghost.material = _ribbon
	ghost.scale = Vector2.ONE * 0.82
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func show_frame(outfit_id: StringName, pose: StringName, time: float, enhanced: bool = false) -> void:
	if _id != outfit_id:
		_id = outfit_id
		var outfit := O.get_outfit(_id)
		Pixel.set_palette(_palette, outfit.palette)
		Pixel.set_palette(_ribbon, outfit.palette)
		_ribbon.set_shader_parameter(&"slot_5", outfit.bow_color)
		_ribbon.set_shader_parameter(&"slot_1", outfit.bow_color.lightened(0.25))
	_clock = time
	_dance = enhanced
	var clip := Pixel.player_clip(pose)
	var fps: float = clip.fps if clip != null else 6.0
	var frame := posmod(floori(time * fps), maxi(Pixel.frame_count(pose), 1))
	var encoded := Pixel.apply_player_frame(body, pose, frame, 1.0)
	Pixel.apply_weapon_layers(body, clip, frame, weapons)
	body.material = _palette if encoded else null
	Accessories.attach(body, layers, clip, pose, frame, _id, time, enhanced)
	var bob := floori(time * 7.5)
	ghost.texture = Pixel.ghost_frame(bob)
	ghost.position = Vector2(-32, -37 + sin(time * 3.0) * 2.0)
	if enhanced and _id == O.ECLIPSE_ID:
		ghost.position += Vector2(-5, -8)
	hat.texture = Accessories.companion(_id, bob)
	queue_redraw()


func _draw() -> void:
	if _dance:
		var sprite := Accessories.mote(_id)
		for i: int in 6:
			var t := fposmod(_clock * 0.62 + i / 6.0, 1.0)
			var at := Vector2(cos(t * TAU + i) * 28, -5.0 - t * 46.0)
			draw_texture_rect(sprite, Rect2(at.round() - Vector2(4, 4), Vector2(8, 8)), false, Color(Color.WHITE, sin(t * PI)))
