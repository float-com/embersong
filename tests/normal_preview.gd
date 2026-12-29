extends RefCounted
## Measure the actual canvas lighting, including Godot's horizontal UV flip.
## Compare reflected light on the same texel under opposing lights.
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")


static func check(root: Window) -> bool:
	var stage := SubViewport.new()
	stage.size = Vector2i(128, 96)
	stage.transparent_bg = true
	stage.use_hdr_2d = true
	stage.world_2d = World2D.new()
	root.add_child(stage)
	var ambient := CanvasModulate.new()
	ambient.color = Color(0.09, 0.09, 0.09)
	stage.add_child(ambient)
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.material = Pixel.palette_material(Outfits.SNOW_COLORS)
	stage.add_child(sprite)
	var lamp := PointLight2D.new()
	lamp.texture = Pixel.light_texture()
	lamp.texture_scale = 9.0
	lamp.height = 12
	lamp.energy = 2.0
	stage.add_child(lamp)
	var pose := Pixel.player_clip(&"parry")
	var ok: bool = true
	if pose == null or pose.weapon_layers.size() != 2:
		stage.queue_free()
		return false
	var pairs: Array[CanvasTexture] = [pose.textures[2], pose.weapon_layers[0].textures[2], pose.weapon_layers[1].textures[2]]
	var checks: int = 0
	for pair: CanvasTexture in pairs:
		sprite.texture = pair
		var normals := pair.normal_texture.get_image()
		for mirror: bool in [false, true]:
			sprite.flip_h = mirror
			var captures: Array[Image] = []
			for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
				lamp.position = Vector2(64, 48) + direction * 190.0
				stage.render_target_update_mode = SubViewport.UPDATE_ONCE
				await RenderingServer.frame_post_draw
				captures.append(stage.get_texture().get_image())
			for axis: int in 2:
				var votes: int = 0
				var aligned: int = 0
				for y: int in 96:
					for x: int in 128:
						var n: Color = normals.get_pixel(127 - x if mirror else x, y)
						var component: float = (n.r if axis == 0 else n.g) * 2.0 - 1.0
						if n.a < 0.9 or absf(component) < 0.34:
							continue
						if mirror and axis == 0:
							component = -component
						var minus: Color = captures[axis * 2].get_pixel(x, y)
						var plus: Color = captures[axis * 2 + 1].get_pixel(x, y)
						var delta: float = plus.get_luminance() - minus.get_luminance()
						if absf(delta) > 0.0005:
							votes += 1
							aligned += int(delta * component > 0.0)
				print("3D normals ", pair.resource_name, " flip=", mirror, " axis=", "XY"[axis], " ", aligned, "/", votes)
				if votes < 8 or aligned * 10 < votes * 9:
					ok = false
				else:
					checks += 1
	stage.queue_free()
	print("Lighting checks ", checks, "/12")
	return ok
