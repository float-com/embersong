extends Node2D

const Scenery = preload("res://src/art/courtyard_art.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const PALE_PETAL: Color = Color("#ff9a97")
const RED_PETAL: Color = Color("#ee5067")

var _panorama: Sprite2D
var _layers: Array[Sprite2D] = []
var _clock: float = 0.0
var _wisps: Array[Sprite2D] = []
var _lit: CanvasItemMaterial
var travel_width: float = 0.0
var _drift_x: float = 0.0
var vertical: bool = false
var _drift_y: float = 0.0


func _ready() -> void:
	z_index = -100
	var unlit: CanvasItemMaterial = CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unlit
	var garden: Scenery = Scenery.new()
	_panorama = _sprite(Scenery.panorama(), "MoonPass")
	_panorama.self_modulate = Color("#c2d6e4")
	_layers.append(_sprite(garden.canopy(0), "RiverBamboo"))
	_layers.append(_sprite(garden.canopy(1), "CourtyardBamboo"))
	_layers.append(_sprite(garden.canopy(2), "FloweringPlums"))
	_layers[0].self_modulate.a = 0.70
	_lit = CanvasItemMaterial.new()
	_lit.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	for index: int in 12:
		var wisp: Sprite2D = Sprite2D.new()
		wisp.texture = Pixel.light_texture()
		wisp.material = _lit
		wisp.self_modulate = Color("#50dfcd", 0.48)
		wisp.scale = Vector2.ONE * 0.21
		add_child(wisp)
		_wisps.append(wisp)
	set_view(Vector2(260, 155), 256)


func _sprite(texture: Texture2D, label: String) -> Sprite2D:
	var plane: Sprite2D = Sprite2D.new()
	plane.name = label
	plane.texture = texture
	plane.centered = false
	plane.use_parent_material = true
	plane.z_index = -1
	add_child(plane)
	return plane


func set_view(view: Vector2, half_view: float) -> void:
	var center: Vector2 = view - Vector2(260, 155)
	var scene_scale: float = maxf(1.0, (half_view * 2.0 + 60.0) / 744.0)
	_panorama.scale = Vector2.ONE * scene_scale
	var sky_x: float = -320.0 + (half_view - 256.0) * -0.50 - center.x * 0.135
	_panorama.position = (view + Vector2(clampf(sky_x, half_view - 744.0 * scene_scale + 3.0, -half_view - 3.0), -150.0)).round()
	# High shafts should never reveal the cropped top edge of a bamboo plane.
	_drift_y = minf(center.y+68.0,0.0) if vertical else 0.0
	center.y -= _drift_y
	var base: Vector2 = -Vector2(Scenery.OFFSET)+Vector2(0,_drift_y)
	_layers[0].position = (base + Vector2(center.x * 0.48, center.y * 0.25)).round()
	_layers[1].position = (base + Vector2(center.x * 0.22, center.y * 0.11)).round()
	_layers[2].position = (base + Vector2(center.x * 0.085, 0.0)).round()
	if travel_width >= 900:
		var left: float = view.x-half_view
		var progress: float = clampf(left/maxf(1,travel_width-2*half_view),0,1)
		var margin: float = Scenery.CANOPY_SIZE.x - 2*half_view
		for i: int in 3:
			var distance: float = 0.44+i*0.245
			_layers[i].position.x = roundf(left - margin*(0.5+(progress-0.5)*distance))
		_drift_x = roundf(view.x-420-(progress-0.5)*maxf(0,811-2*half_view))


func _process(delta: float) -> void:
	_clock += delta
	for index: int in _wisps.size():
		var spirit: Sprite2D = _wisps[index]
		var sway: float = sin(_clock * 0.52 + index * 4.33)
		var bob: float = cos(_clock * 0.94 + index * 0.67)
		spirit.position = Vector2(_drift_x + index * 71.0 + 33.0 + 14.0 * sway, 210.0 - index % 3 * 27.0 + 10.0 * bob + _drift_y).round()
		spirit.self_modulate.a = 0.32 + sway * 0.15
	queue_redraw()


func _draw() -> void:
	for spirit: Sprite2D in _wisps:
		var at: Vector2 = spirit.position
		var flicker: float = sin(_clock * 7.2 + at.x)
		draw_rect(Rect2(at - Vector2(1, 0), Vector2(3, 2)), Color("#76dcc6"))
		draw_rect(Rect2(at + Vector2(0, -1), Vector2(1, 2)), Color("#efffea"))
		draw_rect(Rect2(at + Vector2(roundf(flicker), -2), Vector2(1, 1)), Color("#9fffe4"))
	for i: int in 89:
		var cycle: float = _clock * (1.83 + float(i % 5) * 0.24) + i * 3.67
		var x: float = fposmod(i * 71.2 + _clock * (9.0 + i % 6) + sin(cycle * 0.42) * 15.0, 922.0) - 42.0
		var y: float = fposmod(i * 83.6 + _clock * (12.0 + i % 7) + cos(cycle) * 2.5, 330.0) - 82.0
		var at: Vector2 = Vector2(x+_drift_x, y+_drift_y).round()
		var tint: Color = PALE_PETAL if i % 5 == 0 else RED_PETAL
		tint.a = (0.65 + 0.30 * sin(cycle * 0.7)) * (1.0 - smoothstep(230.0, 241.0, y))
		draw_rect(Rect2(at, Vector2(1 if sin(cycle) < 0.0 else 2, 1)), tint)
		if i % 3 == 0:
			draw_rect(Rect2(at + Vector2(signf(cos(cycle)), -1), Vector2(2, 1)), tint.darkened(0.15))
