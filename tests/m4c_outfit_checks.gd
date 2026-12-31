extends "res://tests/m2_suite.gd"
## Check rendered pixel data and attach real player, hit, dash, Q and UI nodes.
const O = preload("res://src/core/outfit_catalog.gd")
const A = preload("res://src/art/outfit_accessories.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Effect = preload("res://src/art/combat_effect.gd")
const Wardrobe = preload("res://src/ui/wardrobe_panel.gd")


func exercise() -> bool:
	_catalog()
	_motion()
	_in_game()
	_wardrobe()
	return true


func _mask(texture: Texture2D) -> int:
	var pixels := texture.get_image()
	var alpha := PackedByteArray()
	for y: int in pixels.get_height():
		for x: int in pixels.get_width():
			alpha.append(int(pixels.get_pixel(x, y).a > 0.1))
	return hash(alpha)


func _catalog() -> void:
	var accessories := {}
	var crowns := {}
	var mantles := {}
	var friends := {}
	var giants := {}
	var faces := {}
	var strikes := {}
	var labels := {}
	var marks := {}
	var trails := {}
	for o: O.Outfit in O.all_outfits():
		accessories[o.accessory_id] = true
		var hat := A._layer(o.id, 1, 0, false)
		var cape := A._layer(o.id, 0, 0, false)
		_check(o.accessory_id != &"" and hat.get_image().get_used_rect().has_area()
			and cape.get_image().get_used_rect().has_area(), "M4C both costume layers present " + String(o.id))
		crowns[_mask(hat)] = true
		mantles[_mask(cape)] = true
		friends[_mask(A.companion(o.id, 0))] = true
		marks[hash(A.mote(o.id, true).get_image().get_data())] = true
		trails[_mask(A.mote(o.id))] = true
		var portrait := Pixel.portrait(o.portrait_id).diffuse_texture.get_image()
		var path := "res://assets/sprites/portrait_%s.png" % o.id
		_check(FileAccess.file_exists(path) and portrait.get_size() == Vector2i(256, 256)
			and o.portrait_id == StringName("portrait_" + String(o.id)), "M4C original portrait resolves " + String(o.id))
		faces[hash(portrait.get_data())] = true
		var q := Pixel.ultimate_ghost_frame(1, o.id)
		giants[hash(q.diffuse_texture.get_image().get_data())] = true
		_check(q != Pixel.ultimate_ghost_frame(3, o.id) and q.get_size() == Vector2(112, 84)
			and q.normal_texture.get_size() == q.get_size(), "M4C native animated Q pair " + String(o.id))
		var cut := Effect.new()
		cut.play(self, Vector2.ZERO, &"sweep", 1, o.palette[6], 70.0, true, false, o.id)
		var actual := cut.material as ShaderMaterial
		var configured: bool = actual == null if o.id == O.DEFAULT_ID else (
			actual != null and actual.get_shader_parameter(&"body_ink") == A.colors(o.id)[1])
		_check(cut._outfit_id == o.id and configured, "M4C actual slash ramp " + String(o.id))
		strikes[hash(cut._ink)] = true
		labels[hash(A.details(o.id))] = true
		cut.free()
	_check(accessories.size() == 8 and crowns.size() == 8 and mantles.size() == 8, "M4C distinct front and back silhouettes, not just tints")
	_check(faces.size() == 8, "M4C eight distinct portrait pixel buffers")
	_check(friends.size() == 8 and giants.size() == 8, "M4C eight small and eight large spirit designs")
	_check(strikes.size() == 8 and labels.size() == 8 and trails.size() == 8 and marks.size() == 8,
		"M4C eight slash recipes, preview labels, dash shapes and blossom colors")
	var folded := A._layer(O.ECLIPSE_ID, 0, 0, false).get_image().get_used_rect()
	var open := A._layer(O.ECLIPSE_ID, 0, 0, true).get_image().get_used_rect()
	_check(open.size.x >= folded.size.x + 15, "M4C E opens the crimson wings")


func _motion() -> void:
	var sprite := Sprite2D.new()
	var layers: Array[Sprite2D] = []
	var all_keys: bool = true
	var feet_clear: bool = true
	# The lowest solid row over the whole motion cycle must still clear the
	# foot anchor on the most crouched pose in the authored action set.
	var bottom := 0
	for id: StringName in O.ALL_IDS:
		for enhanced: bool in [false, true]:
			for phase: int in 6:
				for i: int in 2:
					var tex := A._layer(id, i, phase, enhanced)
					bottom = maxi(bottom, tex.get_image().get_used_rect().end.y - tex.get_height() / 2)
	for action: StringName in A.BAND:
		var clip := Pixel.player_clip(action)
		if clip == null:
			all_keys = false
			continue
		for index: int in clip.textures.size():
			Pixel.apply_player_frame(sprite, action, index, 1.0)
			A.attach(sprite, layers, clip, action, index, O.REINDEER_ID, 0.2, true)
			var before := layers[1].position
			feet_clear = feet_clear and sprite.position.y + (before.y + bottom) * sprite.scale.y <= 0.0
			Pixel.apply_player_frame(sprite, action, index, -1.0)
			A.attach(sprite, layers, clip, action, index, O.REINDEER_ID, 0.2, true)
			all_keys = all_keys and layers[0].visible and layers[1].visible and layers[1].flip_h and layers[0].flip_h
			all_keys = all_keys and layers[0].position == before * Vector2(-1, 1) and layers[0].position == layers[1].position
	_check(all_keys, "M4C both layers follow the mirrored band in every authored frame")
	_check(feet_clear, "M4C all headdresses and mantles stay above the foot pivot")
	sprite.free()


func _in_game() -> void:
	var hero := Player.new()
	add_child(hero)
	hero.set_outfit(O.NETHER_ID)
	hero.facing = -1
	hero._hurt_left = 0.18
	hero._flash_left = 0.1
	hero._update_visuals()
	var coat := hero._accessories[0]
	var hat := hero._accessories[1]
	_check(coat.show_behind_parent and not hat.show_behind_parent and coat.flip_h and hat.flip_h,
		"M4C the real player wears front and back layers while hurt")
	_check(coat.use_parent_material and hat.use_parent_material and hero._sprite.material == hero._pal_material
		and hero._pal_material.get_shader_parameter(&"hit_flash") > 0.2, "M4C costume shares hit flash")
	hero._sprite.scale = Vector2(0.76, 0.48)
	hero._sprite.modulate.a = 0.32
	_check(coat.get_parent() == hero._sprite and hat.get_parent() == hero._sprite and hat.global_scale.is_equal_approx(hero._sprite.global_scale)
		and coat.global_scale.is_equal_approx(hero._sprite.global_scale), "M4C squash and opacity inherit from the same body")
	hero._emit_afterimage()
	var dash := false
	for child: Node in get_children():
		if child is Player.Trail and child.fades_as_silhouette:
			dash = child.has_node("Mantle") and child.has_node("Headdress") and child.tint.is_equal_approx(Color(hero._outfit.afterimage_color, 0.72))
	_check(dash, "M4C actual dash captures the worn silhouette")
	var foe := Enemy.new()
	add_child(foe)
	foe.apply_blossom(hero)
	foe._update_visuals()
	_check(foe._mark_sprite.texture == A.mote(O.NETHER_ID, true), "M4C enemy mark uses the caster theme")
	hero._ghost.sweep(-1, 120, 0)
	_check(hero._ghost._sprite.texture == Pixel.ultimate_ghost_frame(0, O.NETHER_ID) and not hero._ghost._hat.visible
		and hero._ghost._wake._outfit_id == O.NETHER_ID, "M4C Q headpiece and wake use the equipped outfit")
	hero._ghost.reset_follow()
	_check(hero._ghost._hat.visible and hero._ghost._hat.texture == A.companion(O.NETHER_ID, 0),
		"M4C companion regains its own silhouette after Q")
	foe.free()
	hero.free()


func _wardrobe() -> void:
	var ui := Wardrobe.new()
	add_child(ui)
	ui.open_for_slot(1)
	ui._click(ui._card_rect(O.ALL_IDS.find(O.ECLIPSE_ID)).get_center())
	ui._click(ui._dance_rect().get_center())
	_check(ui.enhanced and ui._preview_root.layers[0].texture == A._layer(O.ECLIPSE_ID, 0, 0, true)
		and ui._preview_root.hat.texture == A.companion(O.ECLIPSE_ID, 0), "M4C touch previews E with the matching companion")
	ui._click(ui._pose_rect().get_center())
	_check(ui.pose_idx == 1 and ui.enhanced and not ui.try_equip_selected(), "M4C locked preview allows actions but refuses equip")
	ui.dismiss()
	_check(ui.current_equipped == O.DEFAULT_ID and not get_tree().paused, "M4C dismiss keeps the previous outfit")
	ui.free()
