extends Node
## Gameplay captures use the actual scene and input actions. Only the two
## roaming enemies are held still so a wind-up cannot interrupt the take.

const Scene = preload("res://src/world/training_courtyard.tscn")
const Court = preload("res://src/world/training_courtyard.gd")
const Player = preload("res://src/entities/player/player_controller.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Effect = preload("res://src/art/combat_effect.gd")
const Projectile = preload("res://src/entities/projectiles/wisp_projectile.gd")

var _court: Court
var _player: Player
var _output: String
var _count: int = 0
var focus: Dictionary[String, Vector2i] = {}


func capture(output: String) -> bool:
	_output = output
	var original: String = SaveManager.get_save_directory()
	var temp: String = OS.get_temp_dir().path_join("embersong-captures-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(temp) != OK:
		return false
	SaveManager.configure_directory(temp)
	_court = Scene.instantiate() as Court
	add_child(_court)
	_player = _court.player
	_court.sentinel.set_physics_process(false)
	_court.wisp.set_physics_process(false)
	await _ticks(6)
	var ok: bool = await _check_external_gpu(temp)
	Pixel.refresh_external_sprites()
	_court.set_process(true)
	_player.set_physics_process(true)
	if ok:
		ok = await _wardrobe() and await _deflect() and await _check_lantern()
	if ok:
		ok = await _combo(false) and await _combo(true)
	if ok:
		ok = await _dive() and await _ultimate()
	_court.queue_free()
	await get_tree().process_frame
	HitstopManager.clear()
	InputRouter.clear()
	SaveManager.configure_directory(original)
	var isolated := DirAccess.open(temp)
	for file: String in isolated.get_files():
		isolated.remove(file)
	DirAccess.remove_absolute(temp)
	print("Courtyard captures: ", _count, " -> ", output, " ", "OK" if ok else "FAILED")
	return ok


func _wardrobe() -> bool:
	await _reset(false)
	if not await _snap("idle"):
		return false
	InputRouter.buffer_action(&"cycle_outfit")
	await _ticks(48)
	if _player.state.outfit_id != Outfits.TRIAL_ID or not await _snap("snow"):
		return false
	InputRouter.buffer_action(&"cycle_outfit")
	await _ticks(43)
	return _player.state.outfit_id == Outfits.DEFAULT_ID


func _deflect() -> bool:
	await _reset(false)
	InputRouter.buffer_action(&"parry")
	await _ticks(9)
	if not _player.parry_active() or not await _snap("guard"):
		return false
	# Start a fresh guard window for the projectile test so synchronous PNG disk I/O
	# during _snap("guard") never consumes the final 2 active frames on catch-up ticks.
	await _reset(false)
	InputRouter.buffer_action(&"parry")
	await _ticks(2)
	var shot := _court.wisp.launch_wisp() as Projectile
	shot.global_position = _player.combat_center() + Vector2(14, 0)
	var damage: float = shot.damage
	if not await _until(func() -> bool: return is_instance_valid(shot) and shot.reflected):
		return false
	if not is_equal_approx(shot.damage, damage * 2.5) or _player.state.energy != 20.0:
		return false
	if not await _snap("parry"):
		return false
	await _ticks(30)
	return true


func _check_lantern() -> bool:
	# Two real positions either side of the same hanging lantern, under the
	# courtyard's ambient, moonlight and bloom. Subtract lamp-off reference
	# exposures to remove the static light at the spawn point.
	await _reset(false)
	_court.set_process(false)
	_player.set_physics_process(false)
	var pivot: Node2D = _court._lanterns.front()
	for post: Node2D in _court._lanterns:
		if post.global_position.distance_to(_player.position) < pivot.global_position.distance_to(_player.position):
			pivot = post
	var light: PointLight2D = pivot.get_node("Flame") as PointLight2D
	var sway: float = pivot.rotation
	pivot.rotation = 0.0
	# At the regular 2.5x zoom each texel covers 1.5 screen pixels. Resolve
	# the same scene at 3 pixels per texel to measure the actual texel centre.
	var camera: Camera2D = _court.camera
	camera.position = Vector2(light.global_position.x + 26.0, 192.0)
	camera.zoom = Vector2.ONE * (3.0 / _player._sprite.scale.x)
	camera.force_update_scroll()
	var frames: Array[Image] = []
	var centers: Array[Vector2i] = []
	var ok: bool = true
	for side: float in [-1.0, 1.0]:
		_player.position = Vector2(light.global_position.x - side * 20.0, 240.0)
		_player.snap_companion()
		_player._update_visuals()
		centers.append(Vector2i(_player._sprite.get_global_transform_with_canvas().origin.round()))
		for on: bool in [false, true]:
			light.enabled = on
			await RenderingServer.frame_post_draw
			frames.append(_srgb(get_viewport().get_texture().get_image()))
			if on:
				var label: String = "lamp-left" if side < 0.0 else "lamp-right"
				ok = _write_shot(label, frames.back()) and ok
	var canvas := _player._sprite.texture as CanvasTexture
	var normals := canvas.normal_texture.get_image()
	var weapon := (_player._weapon_sprites[0].texture as CanvasTexture).diffuse_texture.get_image()
	var size: Vector2i = normals.get_size()
	var zoom: Vector2 = _player._sprite.get_global_transform_with_canvas().get_scale()
	var tested := Vector2i.ZERO
	var aligned := Vector2i.ZERO
	for y: int in size.y:
		for x: int in size.x:
			var n: Color = normals.get_pixel(x, y)
			if n.a8 != 255 or absf(n.r - 0.5) < 0.30 or weapon.get_pixel(x,y).a8 > 0:
				continue
			var sample := Vector2i(((Vector2(x, y) + Vector2(0.5, 0.5) - Vector2(size) * 0.5) * zoom).floor())
			var left: Vector2i = centers[0] + sample
			var right: Vector2i = centers[1] + sample
			var bounds := Rect2i(Vector2i.ZERO, frames[0].get_size())
			if not bounds.has_point(left) or not bounds.has_point(right):
				continue
			var red_left: int = frames[1].get_pixelv(left).r8 - frames[0].get_pixelv(left).r8
			var red_right: int = frames[3].get_pixelv(right).r8 - frames[2].get_pixelv(right).r8
			if absi(red_right - red_left) < 4:
				continue
			var axis: int = int(n.r > 0.5)
			tested[axis] += 1
			aligned[axis] += int((red_right > red_left) == (axis > 0))
	print("Live lantern left/right: ", aligned, " correctly lit of ", tested, " samples")
	for axis: int in 2:
		ok = ok and tested[axis] >= 10 and aligned[axis] * 10 >= tested[axis] * 8
	pivot.rotation = sway
	_court._update_camera(0.0, true)
	camera.force_update_scroll()
	_court.set_process(true)
	_player.set_physics_process(true)
	return ok


func _reset(skill: bool) -> void:
	_court.reset_training()
	await _ticks(4)
	if skill:
		_player.set_health_fraction(0.45)
		InputRouter.buffer_action(&"skill")
		await _ticks(76)


func _combo(skill: bool) -> bool:
	await _reset(skill)
	var styles: Array[StringName] = [&"thrust", &"sweep", &"finisher"]
	for stage: int in 3:
		var style: StringName = styles[stage]
		InputRouter.buffer_action(&"attack")
		if not await _strike(style, 0.041 if stage == 1 else 0.022):
			return false
		if _court.dummy.combo_hits != stage + 1 or _player._strike._enhanced != skill:
			printerr("Missing real ", style, " impact on training dummy. Hits=", _court.dummy.combo_hits,
				" distance=", _court.dummy.position - _player.position, " skill=", _player._strike._enhanced)
			return false
		if not await _snap(String(style) + ("-e" if skill else "")):
			return false
		# Walk into the knockback during recovery, like a player maintaining
		# contact. Readback latency must not turn the next blow into a whiff.
		if stage < 2:
			Input.action_press(&"move_right")
		var finished: bool = await _until(func() -> bool: return _player._attack == null)
		Input.action_release(&"move_right")
		if not finished:
			return false
	return true


func _dive() -> bool:
	await _reset(true)
	_player.position = Vector2(210, 118)
	await _ticks(3)
	Input.action_press(&"move_down")
	InputRouter.buffer_action(&"attack")
	var falling: bool = await _until(func() -> bool: return _player._dive_travel)
	Input.action_release(&"move_down")
	if not falling:
		return false
	await _ticks(5)
	if not is_instance_valid(_player._meteor) or not await _snap("meteor"):
		return false
	if not await _strike(&"dive", 0.066):
		return false
	return _player.is_on_floor() and _court.dummy.combo_hits == 1 and await _snap("dive")


func _ultimate() -> bool:
	await _reset(false)
	_player.position.x = 193.0
	_player.set_health_fraction(0.45)
	_player.fill_ultimate()
	InputRouter.buffer_action(&"ultimate")
	if not await _until(func() -> bool: return _player._ghost._ult_age >= 0.295):
		return false
	var spirit: Sprite2D = _player._ghost._sprite
	if spirit.texture.get_size() != Vector2(Pixel.UltimateGhost.SIZE) or spirit.global_scale != Vector2.ONE:
		printerr("Q spirit must use a native texture at 1:1.")
		return false
	if not _court.hud._shockwave.visible or not is_equal_approx(_player.state.hp, 61.0):
		printerr("Missing Q wave or low-HP healing.")
		return false
	if not await _snap("ultimate"):
		return false
	# Let the sweep finish and the mixer release the 790 ms Q playback before
	# tearing down the scene. Also check the live companion's return to 24 px.
	if not await _until(func() -> bool: return _player._ghost._ult_age < 0.0):
		return false
	await _ticks(25)
	return spirit.texture == Pixel.ghost_frame(floori(_player._ghost._clock * 7.5)) and spirit.global_scale == Vector2.ONE


func _strike(style: StringName, age: float) -> bool:
	return await _until(func() -> bool:
		var strike: Effect = _player._strike
		return is_instance_valid(strike) and strike._style == style and strike._age >= age
	)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _until(condition: Callable) -> bool:
	for i: int in 150:
		await get_tree().physics_frame
		if condition.call():
			return true
	printerr("Combat preview timed out after ", _count, " screenshots")
	return false


func _snap(label: String) -> bool:
	await RenderingServer.frame_post_draw
	var result: Image = _srgb(get_viewport().get_texture().get_image())
	return _write_shot(label, result)


func _write_shot(label: String, result: Image) -> bool:
	if result.get_size() != Vector2i(1280, 720) or result.get_used_rect().size != result.get_size():
		printerr("Incomplete capture: ", label)
		return false
	if result.save_png(_output.path_join("courtyard-" + label + ".png")) != OK:
		return false
	focus[label] = Vector2i(_player.get_global_transform_with_canvas().origin.round())
	print("Captured ", label, "  ", result.get_size(), "  dummy damage ", snappedf(_court.dummy.last_damage, 0.01))
	_count += 1
	return true


func _srgb(source: Image) -> Image:
	if source.get_format() in [Image.FORMAT_RGBH, Image.FORMAT_RGBAH, Image.FORMAT_RGBAF, Image.FORMAT_RGBF]:
		source.linear_to_srgb()
	source.convert(Image.FORMAT_RGBA8)
	return source

func _check_external_gpu(directory: String) -> bool:
	# Use a real marker as artwork. The same bytes must stay blue in raw mode,
	# turn into coat silk in encoded mode and flash in either material.
	_court.set_process(false)
	_player.set_physics_process(false)
	var png := Image.create_empty(128, 96, false, Image.FORMAT_RGBA8)
	var marker: Color = Outfits.SOURCE_PALETTE[3]
	png.fill_rect(Rect2i(48, 70, 20, 20), marker)
	if png.save_png(directory.path_join("sample_0.png")) != OK:
		return false
	var action: Dictionary = {"pattern": "sample_{i}.png", "frames": 1, "fps": 8, "loop": false}
	var spec: Dictionary = {
		"schema_version": 1, "frame_size": [128, 96], "foot_anchor": [58, 90], "world_scale": 0.5,
		"actions": {"idle": action, "hurt": action}
	}
	var stage := SubViewport.new()
	stage.transparent_bg = true
	stage.use_hdr_2d = true
	stage.size = Vector2i(96, 72)
	add_child(stage)
	var sprite := Sprite2D.new()
	stage.add_child(sprite)
	for encoded: bool in [false, true]:
		spec["palette_encoded"] = encoded
		var file := FileAccess.open(directory.path_join("player_manifest.json"), FileAccess.WRITE)
		if file == null:
			return false
		file.store_string(JSON.stringify(spec))
		file.close()
		Pixel.refresh_external_sprites(directory)
		for side: float in [1.0, -1.0]:
			for flash: bool in [false, true]:
				_player.facing = side
				_player._hurt_left = 0.2 if flash else 0.0
				_player._flash_left = 0.18 if flash else 0.0
				_player._update_visuals()
				var actual: Sprite2D = _player._sprite
				sprite.texture = actual.texture
				sprite.flip_h = actual.flip_h
				sprite.position = actual.position + Vector2(48, 64)
				sprite.scale = actual.scale
				sprite.material = actual.material
				stage.render_target_update_mode = SubViewport.UPDATE_ONCE
				await RenderingServer.frame_post_draw
				var rendered: Image = _srgb(stage.get_texture().get_image())
				var pixel: Color = rendered.get_pixel(48, 59)
				var expected: Color = Outfits.DIRECTOR_COLORS[3] if encoded else marker
				var valid: bool = mini(pixel.r8, mini(pixel.g8, pixel.b8)) > 211 if flash else (
					absi(pixel.r8 - expected.r8) <= 3 and absi(pixel.g8 - expected.g8) <= 3 and absi(pixel.b8 - expected.b8) <= 3)
				if not valid or rendered.get_used_rect() != Rect2i(43, 54, 10, 10):
					printerr("External GPU check failed. Encoded=", encoded, " flash=", flash, " side=", side, " pixel=", pixel, " bounds=", rendered.get_used_rect())
					return false
	stage.queue_free()
	print("External GPU check OK: foot contact, both facings, raw/encoded colour and hit flash")
	return true
