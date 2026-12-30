extends Node2D

const Pixel := preload("res://src/art/procedural_pixel_factory.gd")
const Trail := preload("res://src/entities/player/pixel_trail.gd")
const Outfits := preload("res://src/core/outfit_catalog.gd")
const CombatEffect := preload("res://src/art/combat_effect.gd")

var bow_color: Color = Color.WHITE
var wake_color: Color = Color("#ffc9a0")
var accessory_id: StringName = &""
var _slacking: bool = false
var _player: Node2D
var _sprite: Sprite2D
var _ribbon: ShaderMaterial
var _light: PointLight2D
var _facing: float = 1.0
var _dash: bool = false
var _clock: float = 0.0
var _ult_age: float = -1.0
var _parry_left: float = 0.0
var _trail_left: float = 0.0
var _ult_origin: Vector2 = Vector2.ZERO
var _ult_direction: float = 1.0
var _ult_reach: float
var _wake: CombatEffect
var _follow := Vector2(-27, -33)


func bind_player(player: Node2D) -> void:
	_player = player


func _ready() -> void:
	top_level = true
	z_index = 3
	z_as_relative = false
	# Cache every native normal pair before combat so Q never rasterizes on hit.
	for index: int in Pixel.UltimateGhost.FRAMES:
		Pixel.ultimate_ghost_frame(index)
	_sprite = Sprite2D.new()
	_sprite.texture = Pixel.ghost_frame(0)
	_sprite.light_mask = 2
	_sprite.self_modulate = Color(1.24, 1.25, 1.21)
	_ribbon = Pixel.palette_material(Outfits.get_outfit(Outfits.DEFAULT_ID).palette)
	_sprite.material = _ribbon
	add_child(_sprite)
	_light = PointLight2D.new()
	_light.texture = Pixel.light_texture()
	_light.height = 21.0
	_light.texture_scale = 0.45
	_light.color = Color("#ffc19e")
	_light.energy = 0.38
	add_child(_light)
	reset_follow()


func reset_follow() -> void:
	_end_sweep()
	_parry_left = 0.0
	_dash = false
	_trail_left = 0.0
	if _player != null:
		global_position = _player.global_position + _follow + Vector2.UP


func set_pose(facing: float, dashing: bool, long_hair: bool = false) -> void:
	_facing = facing
	_dash = dashing
	# Leave the companion's eyes clear of the long airborne locks.
	_follow = Vector2(-34, -43) if long_hair else Vector2(-27, -33)


func set_colors(bow: Color, wake: Color, accessory: StringName = &"") -> void:
	bow_color = bow
	wake_color = wake
	accessory_id = accessory
	if _ribbon != null:
		_ribbon.set_shader_parameter(&"slot_5", bow)
		_ribbon.set_shader_parameter(&"slot_1", bow.lightened(0.25))
		if _ult_age < 0.0:
			_light.color = wake.lerp(Color.WHITE, 0.32)
	queue_redraw()


func set_slacking(active: bool) -> void:
	_slacking = active
	queue_redraw()


func show_parry() -> void:
	_parry_left = 0.55
	if _ult_age < 0.0:
		_sprite.texture = Pixel.ghost_frame(0, &"parry")


func sweep(direction: float, reach: float, age: float = 0.0, origin: Vector2 = Vector2.INF) -> void:
	_end_sweep()
	_ult_origin = _player.global_position + Vector2(-14.0 * direction, -38.0) if origin == Vector2.INF else origin
	_ult_reach = reach
	_facing = direction
	_ult_direction = direction
	_ult_age = age
	_trail_left = 0.0
	_light.color = Color("#ff8042")
	_light.height = 40.0
	_sweep_pose(age / CombatEffect.SWEEP_DURATION)
	_wake = CombatEffect.new()
	_wake.play(self, global_position, &"spirit", direction, Color("#ff5422"), reach)
	_wake._age = age


func _sweep_pose(progress: float) -> void:
	var rise: float = sin(progress * PI)
	var distance: float = _ult_reach * smoothstep(0.0, 0.94, progress)
	global_position = _ult_origin + Vector2(distance * _ult_direction, -17.0 * rise)
	var frame: int = floori(progress * Pixel.UltimateGhost.FRAMES)
	_sprite.texture = Pixel.ultimate_ghost_frame(frame)
	_sprite.flip_h = _ult_direction < 0.0
	# Reveal with light and opacity. Its pixel pitch stays exactly 1:1.
	_sprite.modulate.a = (0.38 + 0.62 * smoothstep(0.0, 0.14, progress)) * (1.0 - smoothstep(0.79, 1.0, progress))
	_light.energy = 0.72 + 1.98 * rise
	_light.texture_scale = 0.91 + 0.96 * rise


func _end_sweep() -> void:
	if is_instance_valid(_wake):
		_wake.queue_free()
	_wake = null
	_ult_age = -1.0
	_sprite.texture = Pixel.ghost_frame(0)
	_sprite.modulate = Color.WHITE
	_sprite.flip_h = _facing < 0.0
	_light.color = wake_color.lerp(Color.WHITE, 0.32)
	_light.height = 21.0
	_light.energy = 0.38
	_light.texture_scale = 0.45


func _process(delta: float) -> void:
	if not is_instance_valid(_player) or (HitstopManager.frozen() and _ult_age < 0.0):
		return
	_clock += delta
	_parry_left = maxf(0.0, _parry_left - delta)
	_trail_left = maxf(0.0, _trail_left - delta)
	var mood: StringName = &"idle"
	if _ult_age >= 0.0:
		_ult_age += delta
		if _ult_age < CombatEffect.SWEEP_DURATION:
			_sweep_pose(_ult_age / CombatEffect.SWEEP_DURATION)
			return
		_end_sweep()
	if _dash:
		mood = &"dash"
		var dash_target := _player.global_position + Vector2(-29 * _facing, -22)
		global_position = global_position.lerp(dash_target, 1.0 - exp(-17.0 * delta))
	else:
		var target := _player.global_position + _follow * Vector2(_facing, 1.0) + Vector2.DOWN * sin(_clock * 4.5) * 2.5
		global_position = global_position.lerp(target, 1.0 - exp(-8.0 * delta))
		if _parry_left > 0.0:
			mood = &"parry"
	_sprite.texture = Pixel.ghost_frame(floori(_clock * 7.5), mood)
	_sprite.flip_h = _facing < 0
	if _dash and _trail_left <= 0.0:
		_leave_wake()
		_trail_left = 0.048
	if accessory_id != &"" or _slacking:
		queue_redraw()


func _draw() -> void:
	if _ult_age >= 0.0:
		return
	var dir: float = -1.0 if _facing < 0.0 else 1.0
	match accessory_id:
		&"sleep_cap":
			# Cozy nightcap + dangling pom-pom on top of the little ghost!
			draw_colored_polygon(PackedVector2Array([
				Vector2(-5.0 * dir, -7.0), Vector2(5.0 * dir, -7.0),
				Vector2(7.0 * dir, -12.0), Vector2(-2.0 * dir, -13.0)
			]), Color("#8c5e44"))
			draw_rect(Rect2(-6.0, -8.0, 12.0, 2.0), Color("#f6e0bc"))
			draw_circle(Vector2(8.0 * dir, -11.0 + sin(_clock * 5.0) * 0.8), 2.2, Color("#fff2d6"))
		&"jingle_bell":
			# Golden winter bell beneath chin + warm holly dot
			draw_circle(Vector2(2.0 * dir, 3.0), 2.4, Color("#ffd868"))
			draw_rect(Rect2(1.0 * dir, 2.5, 2.0, 1.0), Color("#7a4618"))
			draw_circle(Vector2(-3.0 * dir, -8.0), 1.8, Color("#e8424c"))
			draw_circle(Vector2(0.0, -9.0), 1.8, Color("#4ea468"))
		&"wisp_halo":
			var pulse: float = 0.65 + 0.35 * sin(_clock * 6.0)
			draw_arc(Vector2(0, -10), 5.0, 0.0, TAU, 16, Color(wake_color, 0.85 * pulse), 1.2)
		&"lantern_spark":
			draw_colored_polygon(PackedVector2Array([
				Vector2(0, -13), Vector2(2.5, -10.5), Vector2(0, -8), Vector2(-2.5, -10.5)
			]), Color("#ffe07a"))
		&"eclipse_crest":
			draw_arc(Vector2(0, -10), 4.0, -PI * 0.7, PI * 0.7, 12, Color("#ff3b52"), 1.6)
		&"shrine_petal":
			draw_rect(Rect2(-4.0, -9.0, 3.0, 2.0), Color("#ff9eb6"))
			draw_rect(Rect2(2.0, -10.0, 3.0, 2.0), Color("#ffd6df"))
	if _slacking:
		var bob: float = sin(_clock * 3.0) * 2.0
		draw_circle(Vector2(9.0 * dir, -12.0 + bob), 1.6, Color("#fff3d9", 0.85))
		draw_circle(Vector2(13.0 * dir, -16.0 + bob * 1.2), 2.2, Color("#ffcf83", 0.75))


func _leave_wake() -> void:
	var trail := Trail.new()
	trail.texture = _sprite.texture
	trail.flip_h = _sprite.flip_h
	trail.end_scale = Vector2.ONE * 0.80
	trail.tint = Color(wake_color, 0.50)
	trail.lifetime = 0.22
	trail.fades_as_silhouette = true
	trail.z_index = 2
	trail.add_to_group(&"training_transients")
	_player.get_parent().add_child(trail)
	trail.global_position = global_position
