extends Sprite2D

const AfterimageShader := preload("res://assets/shaders/afterimage.gdshader")

var drift: Vector2 = Vector2.ZERO
var lifetime: float = 0.20
var tint: Color = Color.WHITE
var fades_as_silhouette: bool = false
var end_scale: Vector2 = Vector2.ONE
var turn: float = 0.0
var _age: float = 0.0
var _starting_scale: Vector2 = Vector2.ONE
var _effect_material: ShaderMaterial


func _ready() -> void:
	_starting_scale = scale
	if fades_as_silhouette:
		_effect_material = ShaderMaterial.new()
		_effect_material.shader = AfterimageShader
		_effect_material.set_shader_parameter("tint", tint)
		material = _effect_material
	else:
		var unshaded := CanvasItemMaterial.new()
		unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = unshaded
	_apply_opacity(1.0)


func _process(delta: float) -> void:
	if HitstopManager.frozen():
		return
	_age += delta
	var progress: float = minf(_age / lifetime, 1.0)
	position += drift * delta
	rotation += turn * delta
	scale = _starting_scale.lerp(end_scale, progress)
	_apply_opacity((1.0 - progress) * (1.0 - progress))
	if progress >= 1.0:
		queue_free()


func _apply_opacity(alpha: float) -> void:
	if _effect_material != null:
		_effect_material.set_shader_parameter("opacity", alpha * tint.a)
	else:
		self_modulate = Color(tint.r, tint.g, tint.b, tint.a * alpha)
