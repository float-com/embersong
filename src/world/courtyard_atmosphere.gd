extends Node2D

const Scenery = preload("res://src/art/courtyard_art.gd")
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Vista = preload("res://src/art/wuwang_silhouettes.gd")
const Landmarks = preload("res://src/art/wing_landmarks.gd")
const BiomeArt = preload("res://src/art/biome_art.gd")
const GroundMistShader = preload("res://assets/shaders/ground_mist.gdshader")
const PALE_PETAL: Color = Color("#ff9a97")
const RED_PETAL: Color = Color("#ee5067")

const BIOME_COURTYARD: int = -1
const BIOME_OUTDOOR: int = 0
const BIOME_INDOOR: int = 1
const BIOME_TOWER: int = 2

var _panorama: Sprite2D
var _layers: Array[Sprite2D] = []
var _clock: float = 0.0
var _wisps: Array[Sprite2D] = []
var _lit: CanvasItemMaterial
var travel_width: float = 0.0
var _drift_x: float = 0.0
var vertical: bool = false
var _drift_y: float = 0.0

var biome: int = BIOME_COURTYARD
var _room_rect := Rect2(0, 0, 832, 288)
var _indoor_root: Node2D
var _god_rays: Node2D
var _ray_polygons: Array[Polygon2D] = []
var _dust_motes: Array[Vector3] = []
var _foreground: Node2D
var _fg_items: Array[Dictionary] = []
var _distance_planes: Array[Dictionary] = []
var _moon_shift := 0.0
var _wing_edges: Array[int] = []
var _wing_gallery := false
var _moon_tint := Color.WHITE
var _mist_rect: ColorRect
var _mist_material: ShaderMaterial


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


func configure_biome(mode: int, bounds: Rect2, room_seed: int = 0) -> void:
	biome = mode
	_room_rect = bounds
	_clear_biome_layers()
	var outdoor_sky: bool = biome != BIOME_INDOOR
	_panorama.visible = outdoor_sky
	for plane: Sprite2D in _layers:
		plane.visible = outdoor_sky
	for wisp: Sprite2D in _wisps:
		wisp.visible = outdoor_sky
	match biome:
		BIOME_INDOOR:
			_build_indoor_crypt(room_seed)
		BIOME_OUTDOOR:
			_build_ground_mist(Color("#4c8ba8", 0.48), Color("#91f0ee", 0.56), 1.15)
			_build_foreground_parallax(true, room_seed)
		BIOME_TOWER:
			_build_ground_mist(Color("#366085", 0.40), Color("#7ad8e0", 0.48), 0.95)
			_build_foreground_parallax(false, room_seed)


func _clear_biome_layers() -> void:
	for layer: Dictionary in _distance_planes:
		var sprite := layer.node as Sprite2D
		sprite.queue_free()
	_distance_planes.clear()
	_moon_shift = 0.0
	if not _wing_edges.is_empty():
		_panorama.self_modulate = _moon_tint
		_layers[2].self_modulate = Color.WHITE
		_wing_edges.clear()
	for node: Node in [_indoor_root, _god_rays, _foreground, _mist_rect]:
		if is_instance_valid(node):
			node.queue_free()
	_indoor_root = null
	_god_rays = null
	_foreground = null
	_mist_rect = null
	_ray_polygons.clear()
	_dust_motes.clear()
	_fg_items.clear()


func _build_indoor_crypt(room_seed: int) -> void:
	# Shaded masonry backdrop (z=-25) so Hu Tao's Homa firelight and wall sconces
	# illuminate real normal-mapped ancient stone blocks and carved temple pillars.
	_indoor_root = Node2D.new()
	_indoor_root.name = "CryptBackdrop"
	_indoor_root.z_as_relative = false
	_indoor_root.z_index = -25
	var shaded := CanvasItemMaterial.new()
	shaded.light_mode = CanvasItemMaterial.LIGHT_MODE_NORMAL
	_indoor_root.material = shaded
	add_child(_indoor_root)

	var wall_tex: CanvasTexture = BiomeArt.crypt_wall()
	var top_y: int = int(_room_rect.position.y) - 16
	var cols: int = ceili(_room_rect.size.x / 64.0) + 1
	var rows: int = ceili((264.0 - top_y) / 64.0) + 1
	for r: int in rows:
		for c: int in cols:
			var tile := Sprite2D.new()
			tile.texture = wall_tex
			tile.centered = false
			tile.use_parent_material = true
			tile.position = Vector2(c * 64, top_y + r * 64)
			tile.modulate = Color("#8f9ab8") if r > 0 else Color("#6e7796")
			_indoor_root.add_child(tile)

	# Heavy timber ceiling rafters spanning the entire shrine top
	var beam_tex: CanvasTexture = BiomeArt.timber_beam()
	var beam_y: float = maxf(_room_rect.position.y + 8.0, -32.0)
	var beam_count: int = ceili(_room_rect.size.x / 128.0) + 1
	for b: int in beam_count:
		var beam := Sprite2D.new()
		beam.texture = beam_tex
		beam.centered = false
		beam.use_parent_material = true
		beam.position = Vector2(b * 128, beam_y)
		beam.z_index = 2
		_indoor_root.add_child(beam)

	# Carved ancient stone pillars rhythmically framing the hall
	var pillar_tex: CanvasTexture = BiomeArt.stone_pillar()
	var spacing: float = 224.0 if _room_rect.size.x >= 900.0 else 192.0
	var px: float = 92.0
	while px < _room_rect.size.x - 84.0:
		var col := Sprite2D.new()
		col.texture = pillar_tex
		col.centered = false
		col.use_parent_material = true
		col.position = Vector2(roundf(px - 18.0), 240.0 - pillar_tex.get_height())
		col.z_index = 1
		col.modulate = Color("#9ea9c6")
		_indoor_root.add_child(col)
		px += spacing

	# Ornate hollow lattice windows letting diagonal shafts of cold moonlight pour in
	_god_rays = Node2D.new()
	_god_rays.name = "MoonGodRays"
	_god_rays.z_as_relative = false
	_god_rays.z_index = -14
	_god_rays.draw.connect(_draw_indoor_motes)
	add_child(_god_rays)

	var win_tex: CanvasTexture = BiomeArt.lattice_window()
	var ray_mat := CanvasItemMaterial.new()
	ray_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ray_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var wx: float = 160.0 if _room_rect.size.x < 900.0 else 204.0
	var w_step: float = 280.0 if _room_rect.size.x >= 900.0 else 316.0
	var win_index: int = 0
	while wx < _room_rect.size.x - 130.0:
		var win := Sprite2D.new()
		win.texture = win_tex
		win.centered = false
		win.material = _lit
		win.self_modulate = Color("#7db3d8", 0.92)
		var wy: float = maxf(beam_y + 24.0, 24.0)
		win.position = Vector2(roundf(wx - 28.0), roundf(wy))
		win.z_as_relative = false
		win.z_index = -22
		_god_rays.add_child(win)

		# Angled volumetric moonlight God-Ray shaft (two nested additive polygons for soft core)
		for layer: int in 2:
			var spread: float = 24.0 if layer == 0 else 13.0
			var beam_poly := Polygon2D.new()
			beam_poly.material = ray_mat
			beam_poly.polygon = PackedVector2Array([
				Vector2(wx - spread * 0.72, wy + 18.0),
				Vector2(wx + spread * 0.72, wy + 18.0),
				Vector2(wx + 86.0 + spread * 1.45, 240.0),
				Vector2(wx + 32.0 - spread * 0.95, 240.0)
			])
			var base_a: float = 0.095 if layer == 0 else 0.135
			beam_poly.vertex_colors = PackedColorArray([
				Color(0.68, 0.88, 1.0, base_a * 1.25),
				Color(0.68, 0.88, 1.0, base_a * 1.25),
				Color(0.45, 0.76, 0.98, 0.015),
				Color(0.45, 0.76, 0.98, 0.015)
			])
			_god_rays.add_child(beam_poly)
			_ray_polygons.append(beam_poly)

		# Cool moonlight floor pool beneath the lattice window
		var pool := PointLight2D.new()
		pool.position = Vector2(wx + 56.0, 212.0)
		pool.texture = Pixel.light_texture()
		pool.color = Color("#86c8ff")
		pool.energy = 0.54
		pool.texture_scale = 1.15
		pool.height = 46.0
		_indoor_root.add_child(pool)

		# Floating dust motes suspended inside the sunbeam/moonbeam
		for m: int in 9:
			var u: float = fposmod(float((room_seed + win_index * 17 + m * 31) % 97) / 97.0, 1.0)
			var mx: float = wx - 8.0 + u * 84.0
			var my: float = wy + 28.0 + fposmod(float(m * 29 + win_index * 13), 156.0)
			_dust_motes.append(Vector3(mx, my, float(m) * 1.37 + float(win_index)))

		win_index += 1
		wx += w_step

	# Subtle dark crypt mist hugging the lower crypt stone floor
	_build_ground_mist(Color("#1f344d", 0.28), Color("#5e95b5", 0.26), 0.78)


func _build_ground_mist(base_tint: Color, hi_tint: Color, strength: float) -> void:
	_mist_rect = ColorRect.new()
	_mist_rect.name = "GroundMist"
	_mist_rect.z_as_relative = false
	_mist_rect.z_index = 12
	_mist_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mist_rect.position = Vector2(12.0, 192.0)
	_mist_rect.size = Vector2(maxf(620.0, _room_rect.size.x - 24.0), 50.0)
	_mist_material = ShaderMaterial.new()
	_mist_material.shader = GroundMistShader
	_mist_material.set_shader_parameter(&"mist_color", base_tint)
	_mist_material.set_shader_parameter(&"highlight_color", hi_tint)
	_mist_material.set_shader_parameter(&"grid_size", Vector2(roundf(_mist_rect.size.x * 0.5), 25.0))
	_mist_material.set_shader_parameter(&"density", strength)
	_mist_rect.material = _mist_material
	add_child(_mist_rect)


func _build_foreground_parallax(include_bamboo: bool, _room_seed: int) -> void:
	# Foreground dark silhouette layer (1.16x parallax) at z=+30: frames the outer
	# edges and upper corners to give Dead Cells 2.5D depth without crossing the moon.
	_foreground = Node2D.new()
	_foreground.name = "ForegroundParallax"
	_foreground.z_as_relative = false
	_foreground.z_index = 30
	var fg_mat := CanvasItemMaterial.new()
	fg_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_foreground.material = fg_mat
	add_child(_foreground)

	var eaves_tex: CanvasTexture = BiomeArt.fg_eaves()
	var top_y: float = _room_rect.position.y - 6.0
	for side: int in 2:
		var eave := Sprite2D.new()
		eave.texture = eaves_tex
		eave.centered = false
		eave.use_parent_material = true
		eave.flip_h = side == 1
		var anchor_x: float = -18.0 if side == 0 else _room_rect.size.x - 126.0
		eave.position = Vector2(anchor_x, top_y)
		eave.self_modulate = Color(1, 1, 1, 0.90)
		_foreground.add_child(eave)
		_fg_items.append({"node": eave, "anchor": Vector2(anchor_x, top_y), "factor": 0.16})

	if not include_bamboo:
		return
	var bamboo_tex: CanvasTexture = BiomeArt.fg_bamboo()
	var span: float = maxf(640.0, _room_rect.size.x)
	var anchors: Array[float] = [-26.0, span - 134.0]
	for idx: int in anchors.size():
		var stalk := Sprite2D.new()
		stalk.texture = bamboo_tex
		stalk.centered = false
		stalk.use_parent_material = true
		stalk.flip_h = idx % 2 == 1
		var anchor := Vector2(anchors[idx], -32.0)
		stalk.position = anchor
		stalk.self_modulate = Color(1.0, 1.0, 1.0, 0.78)
		_foreground.add_child(stalk)
		_fg_items.append({"node": stalk, "anchor": anchor, "factor": 0.16})


func _plane(art: CanvasTexture, anchor: Vector2, factor: float, strength: float, depth: int, mirror: bool) -> void:
	var layer := _sprite(art,"Depth")
	layer.z_as_relative = false
	layer.z_index = depth
	layer.self_modulate.a = strength
	layer.flip_h = mirror
	layer.position = anchor
	_distance_planes.append({"node":layer,"anchor":anchor,"factor":factor})


func frame_room(thresholds: Array, danger: bool, variant: int) -> void:
	for gate: Vector2i in thresholds:
		if gate.y < 150:
			_moon_shift = -92.0 if gate.x > _room_rect.size.x*.5 else 92.0
			break
	var width := int(_room_rect.size.x)
	match biome:
		BIOME_OUTDOOR:
			for x: int in range(-140,width+80,366):
				var n := (x+140)/366
				_plane(Vista.gate_roof(),Vector2(x,103-(n%3)*13),.23,.60 if n%2 else .74,-69,n%2==1)
			for x: int in range(352,width-110,413):
				var index := (x-352)/413+variant
				var stem := Sprite2D.new()
				stem.texture = Vista.high_bamboo(index%2==1)
				stem.centered = false
				stem.use_parent_material = true
				stem.flip_h = index%2==0
				stem.position = Vector2(x,-63)
				stem.self_modulate.a = .56 if index%2==1 else .4
				_foreground.add_child(stem)
				_fg_items.append({"node":stem,"anchor":stem.position,"factor":.16})
		BIOME_TOWER:
			for side: int in [-1,1]:
				var x := 140 if side<0 else width-254
				for y: int in range(int(_room_rect.position.y)-24,209,108):
					_plane(Vista.lattice(),Vector2(x,y),.085,.73,-63,side<0)
				var hang_x := 219 if side<0 else width-270
				for y: int in range(int(_room_rect.position.y)-16,224,384):
					_plane(Vista.rigging(side<0),Vector2(hang_x,y),.042,.9,-30,side<0)
		BIOME_INDOOR:
			if danger:
				for x: int in range(67,width-52,309):
					var i := (x-67)/309
					_plane(Vista.banner(),Vector2(x,46+11*(i%2)),.049,.94,-17,(variant+i)%2==0)
	for entry: Dictionary in _fg_items:
		var item := entry.node as Sprite2D
		entry.base_alpha = item.self_modulate.a


func frame_wing(edges: Array[int], gallery: bool) -> void:
	var interior := biome==BIOME_INDOOR
	var start := Landmarks.Motif.DRUM if interior else (Landmarks.Motif.CHIMES if gallery else Landmarks.Motif.BRIDGE)
	var drift := .064 if interior else .115
	if not interior:
		_wing_edges = edges.duplicate()
		_moon_tint = _panorama.self_modulate
		_wing_gallery = gallery
	for i: int in edges.size():
		var end := edges[i+1] if i+1<edges.size() else int(_room_rect.size.x)
		var center := (edges[i]+end)*.5
		# Anchor at the centre of this beat even on the widest rolled maps.
		var left := center-Landmarks.EXTENT.x*.5-(center-travel_width*.5)*drift
		_plane(Landmarks.picture(start+i),Vector2(left,10),drift,.87 if interior else .82,-16 if interior else -51,false)
		var item := _distance_planes.back().node as Sprite2D
		item.name = "Landmark"+str(i)


func _tint_wing(x: float) -> void:
	# Change gently over 420 world pixels, with no transition or input lock.
	var jade := smoothstep(_wing_edges[1]-210,_wing_edges[1]+210,x)
	var violet := smoothstep(_wing_edges[2]-210,_wing_edges[2]+210,x)
	var lanterns := smoothstep(_wing_edges[3]-210,_wing_edges[3]+210,x)
	var mid := Color("#bc9ec7") if _wing_gallery else Color("#8ad4c1")
	var lake := Color("#afa8ec") if _wing_gallery else Color("#a2c4dc")
	var late := Color("#ffbcaa") if _wing_gallery else Color("#dfa8c5")
	_panorama.self_modulate = _moon_tint.lerp(mid,jade).lerp(lake,violet).lerp(late,lanterns)
	var shade := lerpf(.80 if _wing_gallery else .95,.36,jade)
	_layers[2].self_modulate = Color(1,1,1,lerpf(shade,.56,lanterns))


func protect_actor(at: Vector2, delta: float) -> void:
	for entry: Dictionary in _fg_items:
		var item := entry.node as Sprite2D
		var local := item.to_local(at)
		var distance := local.distance_to(local.clamp(item.get_rect().position,item.get_rect().end))
		var k := smoothstep(14.0,74.0,distance)
		var target := float(entry.get("base_alpha",.75)) * lerpf(.08,1.0,k)
		var speed := 20.0 if target<item.self_modulate.a else 8.0
		item.self_modulate.a = lerpf(item.self_modulate.a,target,1.0-exp(-speed*delta))


func set_view(view: Vector2, half_view: float, half_height := 0.0) -> void:
	if _wing_edges.size()==4:
		_tint_wing(view.x)
	var center: Vector2 = view - Vector2(260, 155)
	var scene_scale: float = maxf(1.0, (half_view * 2.0 + 60.0) / 744.0)
	if _moon_shift!=0.0:
		scene_scale = maxf(scene_scale,1.12)
	# A wide boss opening can pull back beyond the original 310 px sky.
	scene_scale = maxf(scene_scale,(half_height*2.0+8.0)/310.0)
	_panorama.scale = Vector2.ONE * scene_scale
	var sky_x: float = -320.0 + (half_view - 256.0) * -0.50 - center.x * 0.135
	if _moon_shift!=0.0:
		sky_x = -372*scene_scale+_moon_shift - (view.x-travel_width*.5)*.033
	_panorama.position = (view + Vector2(clampf(sky_x, half_view - 744.0 * scene_scale + 3.0, -half_view - 3.0), -maxf(half_height+3.0,150.0+40*(scene_scale-1)))).round()
	for entry: Dictionary in _distance_planes:
		var node := entry.node as Sprite2D
		var drift := Vector2(view.x-travel_width*.5,view.y-_room_rect.get_center().y if vertical else 0.0)
		node.position = (Vector2(entry.anchor)+drift*float(entry.factor)).round()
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
	# Apply 1.16x foreground parallax relative to room midpoint
	if not _fg_items.is_empty():
		var room_mid_x: float = _room_rect.size.x * 0.5
		var delta_x: float = view.x - room_mid_x
		for entry: Dictionary in _fg_items:
			var node: Sprite2D = entry["node"] as Sprite2D
			var anchor: Vector2 = entry["anchor"]
			var factor: float = float(entry["factor"])
			node.position = Vector2(roundf(anchor.x - delta_x * factor), roundf(anchor.y))


func _process(delta: float) -> void:
	_clock += delta
	if biome == BIOME_INDOOR:
		for i: int in _ray_polygons.size():
			var poly: Polygon2D = _ray_polygons[i]
			poly.self_modulate.a = 0.86 + 0.14 * sin(_clock * 1.15 + float(i) * 0.9)
		if is_instance_valid(_god_rays):
			_god_rays.queue_redraw()
		queue_redraw()
		return
	for index: int in _wisps.size():
		var spirit: Sprite2D = _wisps[index]
		var sway: float = sin(_clock * 0.52 + index * 4.33)
		var bob: float = cos(_clock * 0.94 + index * 0.67)
		spirit.position = Vector2(_drift_x + index * 71.0 + 33.0 + 14.0 * sway, 210.0 - index % 3 * 27.0 + 10.0 * bob + _drift_y).round()
		spirit.self_modulate.a = 0.32 + sway * 0.15
	queue_redraw()


func _draw_indoor_motes() -> void:
	if not is_instance_valid(_god_rays):
		return
	for mote: Vector3 in _dust_motes:
		var phase: float = _clock * 0.85 + mote.z
		var dx: float = mote.x + sin(phase * 1.3) * 8.0
		var dy: float = mote.y + cos(phase * 0.9) * 6.0
		var alpha: float = 0.34 + 0.38 * (0.5 + 0.5 * sin(phase * 2.1))
		_god_rays.draw_rect(Rect2(Vector2(dx, dy).round(), Vector2(1, 1)), Color("#d6f3ff", alpha))


func _draw() -> void:
	if biome == BIOME_INDOOR:
		return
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
