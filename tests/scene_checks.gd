extends Node

const Court = preload("res://src/world/training_courtyard.gd")
const Scene = preload("res://src/world/training_courtyard.tscn")
const SaveService = preload("res://src/autoload/save_manager.gd")
const Projectile = preload("res://src/entities/projectiles/wisp_projectile.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const EntityChecks = preload("res://tests/entity_checks.gd")
const ManifestChecks = preload("res://tests/manifest_checks.gd")
const EffectChecks = preload("res://tests/effect_checks.gd")
const LayeredChecks = preload("res://tests/layered_checks.gd")
const Props = preload("res://src/art/courtyard_props.gd")
const UiType = preload("res://src/ui/ui_type.gd")

const ANIMATIONS: Array[StringName] = [
	&"idle", &"run", &"jump", &"fall", &"wall_slide", &"dash", &"attack_1",
	&"attack_2", &"attack_3", &"dive_slam", &"parry", &"skill_e", &"ult_q", &"hurt", &"glide"
]

var _assertions: int = 0
var _failures: Array[String] = []


func run(saves: SaveService) -> Dictionary:
	var original_directory: String = saves.get_save_directory()
	var test_directory: String = OS.get_temp_dir().path_join("embersong-scene-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	saves.configure_directory(test_directory)
	# Keep M1's 48px baseline independent of any developer's current art export.
	Pixel.refresh_external_sprites(test_directory)
	var room: Court = Scene.instantiate() as Court
	add_child(room)
	await get_tree().process_frame
	_check(room.player != null and room.dummy != null and room.sentinel != null and room.wisp != null, "Courtyard has player and all three enemy types")
	_check(get_tree().get_nodes_in_group(&"training_enemies").size() == 3, "Three training targets registered")
	_check(room.get_node("EmberBloom").environment.glow_enabled, "Glow enabled in playable scene")
	_check(room.get_node("NightAmbient").color.is_equal_approx(Color("#4e4664")), "Night ambient tint")
	_check(Engine.physics_ticks_per_second == 60 and ProjectSettings.get_setting("rendering/renderer/rendering_method") == "mobile", "60 Hz and Mobile renderer")
	_check(ProjectSettings.get_setting("display/window/stretch/mode") == "canvas_items" and ProjectSettings.get_setting("display/window/stretch/aspect") == "expand", "Canvas expand stretch settings")
	_check_art()
	_check_live_overrides(test_directory)
	_check_sounds(test_directory)
	await _check_input_and_wardrobe(room, saves)
	await _check_combat(room, saves)
	room.reset_training()
	await get_tree().process_frame
	await EntityChecks.run(get_tree(), room, _check)
	room.reset_training()
	room.player.set_health_fraction(0.45)
	room.player.position.x = 214.0
	room.player.fill_ultimate()
	_check(room.save_checkpoint() == OK, "Courtyard writes a playable checkpoint to the run layer")
	_check(saves.load_meta(1)["equipped_outfit"] == "snow_plum", "Checkpoint preserves saved outfit")
	room.queue_free()
	await get_tree().process_frame
	var resumed: Court = Scene.instantiate() as Court
	resumed.set_process(false)
	add_child(resumed)
	_check(resumed.player.state.outfit_id == Outfits.TRIAL_ID, "New courtyard restores equipped outfit")
	_check(is_equal_approx(resumed.player.state.hp, 45.0) and is_equal_approx(resumed.player.state.energy, 100.0), "New courtyard restores HP and ultimate charge")
	_check(is_equal_approx(resumed.player.position.x, 214.0), "New courtyard restores checkpoint position")
	_check(resumed.player.receive_enemy_attack(400.0, resumed.sentinel, resumed.sentinel.combat_center()), "Lethal damage processed in resumed room")
	_check(not saves.has_run(1) and saves.load_meta(1)["equipped_outfit"] == "snow_plum", "Defeat clears only the training run and keeps the outfit")
	_check(resumed.save_checkpoint() == ERR_UNAVAILABLE, "Cannot save a dead training character")
	HitstopManager.clear()
	resumed.queue_free()
	await get_tree().process_frame
	HitstopManager.clear()
	await _check_room_slots(saves)
	InputRouter.clear()
	var m1_count: int = _assertions
	var preview := Scene.instantiate() as Court
	add_child(preview)
	await _frames(3)
	_check(ManifestChecks.run(preview, test_directory, _check), "Manifest checks completed")
	_check(await EffectChecks.run(preview, _check), "Effect checks completed")
	var m15_count: int = _assertions - m1_count
	_check(await LayeredChecks.run(preview, test_directory, _check), "M1.6 layered export checks completed")
	preview.queue_free()
	await get_tree().process_frame
	HitstopManager.clear()
	Pixel.refresh_external_sprites()
	saves.configure_directory(original_directory)
	var isolated: DirAccess = DirAccess.open(test_directory)
	if isolated != null:
		for file: String in isolated.get_files():
			isolated.remove(file)
		DirAccess.remove_absolute(test_directory)
	return {"assertions": _assertions, "m1_count": m1_count, "m15_count": m15_count, "failures": _failures}


func _check_room_slots(saves: SaveService) -> void:
	var second := Scene.instantiate() as Court
	second.save_slot = 2
	add_child(second)
	_check(second.player.state.outfit_id == Outfits.DEFAULT_ID and second.player.state.hp == 100.0, "Second slot starts independently of first slot")
	second.player.set_health_fraction(0.67)
	second.player.state.weapon_slots.reverse()
	second.cycle_outfit()
	_key(KEY_F, true)
	await _frames(2)
	_key(KEY_F, false)
	_check(saves.has_run(2) and not saves.has_run(1) and not saves.has_run(3), "F writes only to the active slot")
	_check(saves.load_meta(2)["achievements"].is_empty() and not saves.load_meta(1)["achievements"].is_empty(), "First parry remains independent by slot")
	second.queue_free()
	await get_tree().process_frame
	var third := Scene.instantiate() as Court
	third.save_slot = 3
	add_child(third)
	third.player.set_health_fraction(0.29)
	_check(third.save_checkpoint() == OK and saves.load_meta(3)["equipped_outfit"] == "wangsheng_director", "Third courtyard writes its own checkpoint and keeps its own outfit")
	third.queue_free()
	await get_tree().process_frame
	second = Scene.instantiate() as Court
	second.save_slot = 2
	add_child(second)
	_check(second.player.state.hp == 67.0 and second.player.state.outfit_id == Outfits.TRIAL_ID, "Second courtyard resumes its own HP and trial palette")
	_check(second.player.state.weapon_slots[0] == Weapons.OFF_ID and second.player.state.weapon_slots[1] == Weapons.MAIN_ID, "Checkpoint preserves equipped weapon order")
	_check(Weapons.restore_slots(["bad", "bad"]) == Weapons.default_slots(), "Unknown weapon IDs fall back to two valid items")
	second.player.receive_enemy_attack(400.0, second.sentinel, second.sentinel.combat_center())
	_check(not saves.has_run(2) and is_equal_approx(float(saves.load_run(3)["hp"]), 29.0), "Defeat on slot two leaves slot three playable")
	_check(saves.load_meta(2)["equipped_outfit"] == "snow_plum", "Defeat keeps selected slot's permanent wardrobe")
	second.queue_free()
	HitstopManager.clear()
	await get_tree().process_frame
	var foreign: Dictionary = saves.default_run()
	foreign["room_id"] = "other_room"
	_check(saves.save_run(3, foreign) == OK, "Store a non-training run in an isolated slot")
	third = Scene.instantiate() as Court
	third.save_slot = 3
	add_child(third)
	_check(third.save_checkpoint() == ERR_ALREADY_IN_USE, "Training cannot replace another room's active run")
	third.player.receive_enemy_attack(400.0, third.sentinel, third.sentinel.combat_center())
	_check(saves.load_run(3)["room_id"] == "other_room", "Training death cannot remove another room's checkpoint")
	third.queue_free()
	HitstopManager.clear()
	await get_tree().process_frame


func _check_art() -> void:
	var semantic_slots: Dictionary[int, bool] = {}
	var frame_total: int = 0
	for pose: StringName in ANIMATIONS:
		var valid: bool = Pixel.frame_count(pose) >= 2
		var changed: bool = false
		var first: Image = Pixel.player_source(pose, 0)
		for frame: int in Pixel.frame_count(pose):
			frame_total += 1
			var sprite: CanvasTexture = Pixel.player_frame(pose, frame)
			var diffuse: Image = sprite.diffuse_texture.get_image()
			valid = valid and diffuse.get_size() == Vector2i(48, 48)
			valid = valid and sprite.normal_texture.get_size() == Vector2(48, 48)
			changed = changed or first.get_data() != diffuse.get_data()
			for y: int in 48:
				for x: int in 48:
					var color: Color = diffuse.get_pixel(x, y)
					if color.a8 > 0 and color.b8 == 253 and color.r8 >= 24 and (color.r8 - 24) % 30 == 0:
						semantic_slots[(color.r8 - 24) / 30] = true
		_check(valid, "48×48 diffuse and normal animation: " + String(pose))
		_check(changed, "Authored action contains distinct frames: " + String(pose))
	_check(frame_total == 88, "All 88 frame pairs including umbrella glide")
	_check(semantic_slots.size() == 8, "All eight semantic palette slots appear in player sprites")
	for art_id: StringName in [&"stone", &"stone_edge", &"platform", &"wall", &"lantern", &"dummy", &"sentinel", &"wisp", &"fx_arc", &"spear_icon", &"umbrella_icon", &"dash_icon", &"flame_icon", &"blood_blossom", &"stone_edge_crack", &"stone_edge_moss"]:
		var texture: CanvasTexture = Pixel.asset(art_id)
		_check(texture.diffuse_texture.get_width() > 1 and texture.normal_texture.get_size() == texture.diffuse_texture.get_size(), "Paired diffuse/normal: " + String(art_id))
	for prop: CanvasTexture in [Props.railing(), Props.coping(), Props.lamp_post(), Props.tassel(), Props.bushes(), Props.bracket()]:
		_check(prop.normal_texture.get_size() == prop.diffuse_texture.get_size(), "Courtyard normal pair: " + prop.resource_name)
	_check(Pixel.portrait().get_width() >= 192 and Pixel.portrait(&"hu_tao_snow").get_width() >= 192, "Both HD HUD portraits load")
	_check(Pixel.portrait().diffuse_texture.get_image().get_data() != Pixel.portrait(&"hu_tao_snow").diffuse_texture.get_image().get_data(), "Outfits use distinct portrait art")
	var ghost: CanvasTexture = Pixel.ghost_frame(0)
	_check(ghost.normal_texture.get_size() == ghost.diffuse_texture.get_size(), "Companion has a matched normal")
	var tile_normal: Image = Pixel.asset(&"stone_edge").normal_texture.get_image()
	var has_relief: bool = false
	for y: int in tile_normal.get_height():
		for x: int in tile_normal.get_width():
			var c: Color = tile_normal.get_pixel(x, y)
			if absi(c.r8 - 128) > 7 or absi(c.g8 - 128) > 7:
				has_relief = true
	_check(has_relief, "Generated normal has height-field relief")


func _check_live_overrides(directory: String) -> void:
	var art_dir: String = directory.path_join("test_art")
	DirAccess.make_dir_recursive_absolute(art_dir)
	var sprite: CanvasTexture = Pixel.player_frame(&"idle", 0)
	var original: PackedByteArray = sprite.diffuse_texture.get_image().get_data()
	var diffuse: Image = Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
	var normal: Image = Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
	diffuse.fill(Color("#de6850"))
	normal.fill(Color("#7f85ff"))
	var png: String = art_dir.path_join("player_idle_0.png")
	var png_n: String = art_dir.path_join("player_idle_0_n.png")
	_check(diffuse.save_png(png) == OK and normal.save_png(png_n) == OK, "Isolated external PNG and normal fixtures")
	_check(Pixel.refresh_external_sprites(art_dir) == 1 and sprite == Pixel.player_frame(&"idle", 0), "Hot reload updates an existing CanvasTexture in place")
	_check(sprite.diffuse_texture.get_image().get_data() == diffuse.get_data() and sprite.normal_texture.get_image().get_data() == normal.get_data(), "External diffuse and normal take priority together")
	_check(Pixel.refresh_external_sprites(art_dir) == 0, "Unchanged textures are not regenerated")
	DirAccess.remove_absolute(png_n)
	_check(Pixel.refresh_external_sprites(art_dir) == 1 and sprite.normal_texture.get_image().get_data() == Pixel.normal_map(diffuse).get_data(), "Removing custom normal regenerates height-derived normal")
	var wrong_size: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	wrong_size.save_png(png)
	_check(Pixel.refresh_external_sprites(art_dir, true) == 0 and sprite.diffuse_texture.get_image().get_data() == diffuse.get_data(), "Ignore incorrect 16×16 hero without corrupting current frame")
	DirAccess.remove_absolute(png)
	_check(Pixel.refresh_external_sprites(art_dir) == 1 and sprite.diffuse_texture.get_image().get_data() == original, "Removing an override restores the original frame")
	DirAccess.remove_absolute(art_dir)


func _check_sounds(directory: String) -> void:
	if DisplayServer.get_name() == "headless":
		_check(SfxSynth.get_child_count() == 0, "Headless mode starts no audio voices")
	_check(SfxSynth.CUES.size() == 12 and SfxSynth.CUES.size() == SfxSynth.DURATIONS.size(), "All training cues have a duration")
	for i: int in SfxSynth.CUES.size():
		var cue: StringName = SfxSynth.CUES[i]
		var duration: float = SfxSynth.DURATIONS[i]
		var clip: AudioStreamWAV = SfxSynth._synthesize(cue, duration, i)
		var pcm: PackedByteArray = clip.data
		var samples: int = roundi(duration * SfxSynth.RATE)
		var valid: bool = clip.format == AudioStreamWAV.FORMAT_16_BITS and clip.mix_rate == 24000
		valid = valid and not clip.stereo and pcm.size() == samples * 2
		var peak: int = 0
		if valid:
			for index: int in samples:
				peak = maxi(peak, absi(pcm.decode_s16(index * 2)))
			valid = pcm.decode_s16(0) == 0 and absi(pcm.decode_s16(pcm.size() - 2)) <= 1
		_check(valid and peak > 1000 and peak < 32767, "Non-silent PCM, no clipping, fade at both ends: " + String(cue))
		if cue == &"parry":
			var path: String = directory.path_join("parry.wav")
			_check(clip.save_to_wav(path) == OK, "Write an isolated replacement sound")
			var replacement := SfxSynth._external(cue, directory) as AudioStreamWAV
			_check(replacement != null and replacement.data == pcm, "Load unimported external WAV on first launch")
			DirAccess.remove_absolute(path)


func _check_input_and_wardrobe(room: Court, saves: SaveService) -> void:
	var original: Outfits.Outfit = Outfits.get_outfit(Outfits.DEFAULT_ID)
	var winter: Outfits.Outfit = Outfits.get_outfit(Outfits.TRIAL_ID)
	var material: ShaderMaterial = Pixel.palette_material(original.palette)
	material.set_shader_parameter(&"hit_flash", 0.55)
	Pixel.set_palette(material, winter.palette)
	for index: int in 8:
		var parameter: Color = material.get_shader_parameter("slot_%d" % index)
		_check(parameter.is_equal_approx(winter.palette[index]) and not parameter.is_equal_approx(original.palette[index]), "Outfit remaps semantic slot %d" % index)
	_check(is_equal_approx(float(material.get_shader_parameter(&"hit_flash")), 0.55), "Outfit switch preserves hit-flash shader state")
	_key(KEY_C, true)
	await _frames(2)
	_key(KEY_C, false)
	_check(room.player.state.outfit_id == Outfits.TRIAL_ID and saves.load_meta(1)["equipped_outfit"] == "snow_plum", "C switches palette and persists equipped trial outfit")
	_check(room.hud.get_node("HuTaoPortrait").texture == Pixel.portrait(winter.portrait_id), "C also switches portrait")
	_key(KEY_H, true)
	_key(KEY_G, true)
	await _frames(2)
	_key(KEY_H, false)
	_key(KEY_G, false)
	_check(room.player.state.hp == 45.0 and room.player.state.energy == 100.0, "H sets 45% HP and G fills charge")
	var shot := room.wisp.launch_wisp() as Projectile
	shot.position = room.player.combat_center()
	InputRouter.buffer_action(&"skill")
	_key(KEY_R, true)
	await _frames(2)
	_key(KEY_R, false)
	_check(room.player.state.hp == 100.0 and room.player.state.energy == 0.0, "R resets health and charge")
	_check(not room.player.state.skill_active() and not is_instance_valid(shot), "R cancels buffered combat and the incoming projectile")
	GameEvents.combat_bubble.emit(room.player.position, "蝶火燎原！")
	GameEvents.damage_number.emit(room.player.position, 3.0, &"normal")
	_key(KEY_B, true)
	await _frames(2)
	_key(KEY_B, false)
	GameEvents.combat_bubble.emit(room.player.position, "一路走好～")
	_check(room.hud._floaters.size() == 1 and not room.hud._floaters[0].bubble, "B hides current and subsequent dialogue while keeping hit numbers")
	_check(absf(room.hud._floaters[0].at.x - room.player.position.x) > 24.0, "Overlapping hits leave room for an active speech bubble")
	GameEvents.damage_number.emit(room.player.combat_center(), 31.45, &"normal")
	_check(room.hud._floaters.back().at.y <= room.player.position.y - 32.0, "Point-blank dive labels start above the hat")
	room.hud.toggle_bubbles()
	_key(KEY_SHIFT, true)
	await _frames(2)
	_key(KEY_SHIFT, false)
	_check(room.player.state.dash_cd > 0.0, "Shift physical key triggers dash")
	room.reset_training()

	_key(KEY_F9, true)
	await _frames(2)
	_key(KEY_F9, false)
	_check(room.touch.overlay_visible(), "F9 enables desktop touch preview")
	SettingsManager.set_value(&"joystick_mode","floating",false)
	var touch_down: InputEventScreenTouch = InputEventScreenTouch.new()
	touch_down.index = 0
	touch_down.position = Vector2(110, 560)
	touch_down.pressed = true
	get_tree().root.push_input(touch_down, true)
	_check(InputRouter.axis().is_zero_approx(), "Floating joystick is neutral when placed")
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = 0
	drag.position = touch_down.position + Vector2(51, 18)
	get_tree().root.push_input(drag, true)
	_check(InputRouter.axis().x > 0.45 and InputRouter.active_device == &"touch", "Touch drag routes movement and switches hint device")
	var touch_action := InputEventScreenTouch.new()
	touch_action.index = 1
	touch_action.position = _touch_center(room, 0)
	touch_action.pressed = true
	get_tree().root.push_input(touch_action, true)
	_check(InputRouter.axis().x > 0.45 and InputRouter.consume(&"attack"), "Second finger can attack while steering")
	touch_action.pressed = false
	get_tree().root.push_input(touch_action, true)
	_check(InputRouter.axis().x > 0.45 and not InputRouter.pressed(&"attack"), "Releasing attack leaves the stick engaged")
	var release: InputEventScreenTouch = InputEventScreenTouch.new()
	release.index = 0
	release.position = drag.position
	release.pressed = false
	get_tree().root.push_input(release, true)
	_check(InputRouter.axis().is_zero_approx(), "Releasing touch clears movement")
	SettingsManager.set_value(&"joystick_mode","fixed",false)
	_mouse(MOUSE_BUTTON_LEFT, true, _touch_center(room, 3))
	_check(InputRouter.consume(&"parry") and not InputRouter.consume(&"attack"), "F9 mouse press on umbrella is not a weapon strike")
	_mouse(MOUSE_BUTTON_LEFT, false, _touch_center(room, 3))
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	pad.pressed = true
	get_tree().root.push_input(pad, true)
	_check(InputRouter.active_device == &"gamepad" and InputRouter.consume(&"attack"), "Standard gamepad X routes through action buffer")
	_check(not InputRouter.consume(&"attack"), "An input buffer is consumed once")
	InputRouter.buffer_action(&"dash")
	await get_tree().create_timer(0.19, true, false, true).timeout
	_check(not InputRouter.consume(&"dash"), "Buffered action expires after the input window")
	room.touch.set_overlay(false)
	room.hud.set_touch_shown(false)
	_mouse(MOUSE_BUTTON_RIGHT, true, Vector2(500, 500))
	_check(InputRouter.consume(&"parry") and InputRouter.active_device == &"keyboard", "Right mouse parry returns to keyboard prompts")
	_mouse(MOUSE_BUTTON_RIGHT, false, Vector2(500, 500))


func _check_combat(room: Court, saves: SaveService) -> void:
	room.reset_training()
	room.sentinel.set_physics_process(false)
	room.wisp.set_physics_process(false)
	room.player.position.x = 198.0
	await _frames(3)
	var health: float = room.dummy.health
	_key(KEY_J, true)
	await _frames(13)
	_key(KEY_J, false)
	_check(room.dummy.health < health and room.dummy.combo_hits == 1, "J goes through the player frame table and hits the dummy once")
	_check(room.player.state.energy > 0 and room.dummy.damage_per_second() > 0, "Main hand hit charges ultimate and records DPS")
	room.reset_training()
	var shot: Projectile = room.wisp.launch_wisp() as Projectile
	_check(shot != null and not shot.reflected, "Lantern launches an enemy wisp")
	if shot == null:
		return
	shot.position = room.player.combat_center() + Vector2(10, 0)
	var damage: float = shot.damage
	health = room.wisp.health
	_check(room.player.begin_parry() and room.player.parry_active(), "Paper umbrella opens an active parry window")
	var player_damaged: bool = shot.try_impact()
	_check(not player_damaged and shot.reflected and is_equal_approx(shot.damage, damage * 2.5), "Parry blocks incoming HP loss and reflects 2.5× damage")
	_check(room.player.state.energy == 20.0 and room.player.state.parry_cd == 0.0 and room.player.state.parry_crit_left > 1.4, "Parry charges 20, resets cooldown and grants forced crit")
	_check(shot.hit_enemy(room.wisp) and is_equal_approx(health - room.wisp.health, damage * 2.5), "Reflected wisp damages its source")
	var stats: Dictionary = saves.load_meta(1)
	_check(stats["achievements"].has("first_parry") and int(stats["lifetime_stats"]["perfect_parries"]) == 1, "Perfect parry records a permanent achievement and statistic")
	var frozen: bool = HitstopManager.frozen()
	var saw_slow: bool = false
	var watch_until: int = Time.get_ticks_msec() + 340
	while Time.get_ticks_msec() < watch_until:
		await get_tree().process_frame
		saw_slow = saw_slow or is_equal_approx(Engine.time_scale, 0.25)
	_check(frozen and saw_slow and is_equal_approx(Engine.time_scale, 1.0), "Parry freeze flows into quarter-speed slow motion and restores real time")
	room.sentinel.set_physics_process(true)
	room.wisp.set_physics_process(true)


func _frames(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


func _touch_center(room: Court, index: int) -> Vector2:
	var safe: Rect2 = UiType.safe_rect(get_viewport())
	return room.touch._button_center(index, safe, room.touch._layout_scale(safe))


func _mouse(which: MouseButton, held: bool, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = which
	event.pressed = held
	event.position = at
	get_tree().root.push_input(event, true)


func _key(which: Key, held: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = which
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check(condition: bool, description: String) -> void:
	_assertions += 1
	if not condition:
		_failures.append(description)
