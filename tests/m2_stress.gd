extends SceneTree
## Optional long checks. Run separately so the usual suite stays quick.

const Gen = preload("res://src/core/dungeon_generator.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")
const Art = preload("res://src/art/armory_art.gd")
const Factory = preload("res://src/art/procedural_pixel_factory.gd")
const Manifest = preload("res://src/art/player_manifest.gd")
const EQUIPMENT: Array[StringName] = [Weapons.BANE, Weapons.BLADES, Weapons.FAN, Weapons.SCYTHE]
const RADIUS: int = 50000

var body := Sprite2D.new()
var layers: Array[Sprite2D] = []
var gear: Array[Sprite2D] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(body)
	var empty: String = OS.get_temp_dir().path_join("embersong-grip-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_absolute(empty) != OK:
		printerr("Could not create an isolated folder for the procedural sprite test.")
		quit(1)
		return
	var layered: int = _check_loadout(Factory.SPRITE_DIRECTORY, false)
	var procedural: int = _check_loadout(empty, true)
	body.free()
	var removed: Error = DirAccess.remove_absolute(empty)
	if layered <= 0 or procedural <= 0 or removed != OK:
		quit(1)
		return
	print("Weapon grips and reflections: %d layered + %d procedural = %d passed" % [
		layered, procedural, layered + procedural])
	quit(0 if _check_maps() else 1)


func _check_loadout(directory: String, fallback: bool) -> int:
	Factory.refresh_external_sprites(directory, true)
	var checked: int = 0
	for action: StringName in Factory.FRAME_COUNTS:
		var clip := Factory.player_clip(action)
		if (clip == null) != fallback:
			printerr("Unexpected frame source for ", action, " at ", directory)
			return -1
		var count: int = Factory.FRAME_COUNTS[action] if fallback else clip.textures.size()
		for i: int in count:
			for id: StringName in EQUIPMENT:
				var right_tip: Vector2
				for direction: float in [1.0, -1.0]:
					Factory.apply_player_frame(body, action, i, direction)
					var mirror := Vector2(direction, 1.0)
					var tip: Vector2 = Art.attach(body, action, i, layers, gear, id) * mirror
					if direction > 0:
						right_tip = tip
					if not tip.is_finite() or not right_tip.is_equal_approx(tip) or not _grip_ok(
							clip, action, i, id, mirror):
						printerr("Grip mismatch: ", [action, i, id, direction, fallback])
						return -1
					checked += 1
	return checked


func _grip_ok(clip: Manifest.Clip, action: StringName, frame: int, id: StringName, mirror: Vector2) -> bool:
	var dual: bool = id == Weapons.BLADES and action not in [&"glide", &"parry"]
	var primary: Vector2
	var secondary: Vector2
	if clip != null:
		for j: int in clip.weapon_layers.size():
			if clip.weapon_layers[j].id == &"homa" and layers[j].visible:
				return false
		if clip.grip_anchors.is_empty() or (dual and clip.offhand_anchors.is_empty()):
			return false
		primary = clip.offset_at(clip.grip_anchors, frame)
		if dual:
			secondary = clip.offset_at(clip.offhand_anchors, frame)
	else:
		var pose := Factory._pose(action, frame)
		primary = Vector2(pose.hand - Factory.PLAYER_FOOT)
		secondary = Vector2(pose.body + Vector2i(14, 28) - Factory.PLAYER_FOOT)
	if gear.is_empty() or (gear.size() > 1 and gear[1].visible) != dual:
		return false
	for hand: int in (2 if dual else 1):
		var sprite: Sprite2D = gear[hand]
		var texture := sprite.texture as CanvasTexture
		if not sprite.visible or texture == null or texture.normal_texture == null or sprite.flip_h != body.flip_h:
			return false
		var expected: Vector2 = primary if hand == 0 else secondary
		if not (sprite.global_position * mirror).is_equal_approx(expected):
			return false
	return true


func _check_maps() -> bool:
	var generator := Gen.new()
	var sizes: Dictionary[int, int] = {}
	var min_population: int = 999
	var max_population: int = 0
	var waves: Dictionary[int, int] = {}
	var slab_states: int = 0
	for value: int in range(-RADIUS, RADIUS):
		generator.generate(value, Gen.M35)
		if not generator.valid():
			printerr("Invalid map at seed ", value, " (", generator.last_error, "): ", generator.serialize())
			return false
		var population: int = 0
		for area: Gen.Room in generator.rooms.values():
			population += area.spawns.size()
			slab_states += 1 + area.slabs.size() + int(area.slabs.size() > 1)
			if area.kind == Gen.AMBUSH:
				var count: int = area.waves.size()
				waves[count] = waves.get(count, 0) + 1
		min_population = mini(min_population, population)
		max_population = maxi(max_population, population)
		var size: int = generator.rooms.size()
		sizes[size] = sizes.get(size, 0) + 1
	print("M3A/M3.5.1 population %d-%d, ambush wave counts %s, room-slab states verified %d" % [min_population, max_population, str(waves), slab_states])
	if min_population < 45 or max_population > 65 or sizes.size() != 5 or waves.size() != 2:
		return false
	print("Graph and jump checks passed for %d seeds [%d, %d], rooms %s" % [
		RADIUS * 2, -RADIUS, RADIUS - 1, str(sizes)])
	return true
