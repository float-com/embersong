extends SceneTree
## Optional graphical check. It uses the exact texture cache, HDR canvas and
## palette shader that ship in the courtyard. Invoke without --headless.
const Pixel = preload("res://src/art/procedural_pixel_factory.gd")
const Outfits = preload("res://src/core/outfit_catalog.gd")
const Ui = preload("res://src/ui/ui_type.gd")
const HeroPreview = preload("res://tests/hero_preview.gd")
const NormalPreview = preload("res://tests/normal_preview.gd")
const Armory = preload("res://src/art/armory_art.gd")
const Charms = preload("res://src/art/relic_art.gd")
const Relics = preload("res://src/core/relic_catalog.gd")
const Weapons = preload("res://src/core/weapon_catalog.gd")

const ACTIONS: Array[StringName] = [
	&"idle", &"run", &"jump", &"fall", &"wall_slide", &"glide", &"dash", &"parry",
	&"attack_1", &"attack_2", &"attack_3", &"dive_slam", &"skill_e", &"ult_q", &"hurt"
]
const NAMES: Array[String] = [
	"待机", "奔跑", "起跳", "下落", "滑墙", "纸伞滑翔", "化蝶", "招架",
	"前冲平刺", "挑空回扫", "赤炎贯刺", "赤炎落枪", "彼岸蝶舞", "安神秘法", "受击"
]
const FRAMES: Array[int] = [3, 4, 0, 3, 1, 2, 2, 3, 3, 4, 3, 3, 2, 3, 2]
const PAPER: Color = Color("#fae6c7")
const GOLD: Color = Color("#ecc593")
const MIST: Color = Color("#9fb9c9")
var _layout := Node2D.new()


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		_layout.free()
		printerr("Use the graphical renderer for this optional palette check.")
		quit(2)
		return
	var path: String = OS.get_environment("EMBERSONG_PREVIEW_OUT")
	if path.is_empty():
		path = OS.get_temp_dir().path_join("Embersong")
	DirAccess.make_dir_recursive_absolute(path)
	if "--boards" in OS.get_cmdline_user_args():
		_layout.free()
		quit(0 if await _bestiary_sheet(path) and await _relic_sheet(path) else 1)
		return
	if "--m3b-only" in OS.get_cmdline_user_args():
		_layout.free()
		quit(0 if await _m3b(path) else 1)
		return
	if "--m35-only" in OS.get_cmdline_user_args():
		_layout.free()
		quit(0 if await _craft(path) else 1)
		return
	if "--m3a-only" in OS.get_cmdline_user_args():
		_layout.free()
		quit(0 if await _night(path) else 1)
		return
	if "--m2-only" in OS.get_cmdline_user_args():
		_layout.free()
		quit(0 if await _expedition(path) else 1)
		return
	root.add_child(_layout)
	var normal: Outfits.Outfit = Outfits.get_outfit(Outfits.DEFAULT_ID)
	var snow: Outfits.Outfit = Outfits.get_outfit(Outfits.TRIAL_ID)
	var first: ShaderMaterial = Pixel.palette_material(normal.palette)
	var second: ShaderMaterial = Pixel.palette_material(snow.palette)
	_box(Rect2(0, 0, 1280, 720), Color("#101728"))
	_box(Rect2(30, 64, 1220, 1), Color("#6b4e48"))
	_label("烬火长歌  ·  胡桃", Rect2(37, 8, 454, 51), 29, PAPER, HORIZONTAL_ALIGNMENT_LEFT)
	_label("48 × 48     /     15 组动作     /     88 帧", Rect2(706, 10, 536, 48), 18, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	_pair(30, normal, first)
	_pair(650, snow, second)
	for i: int in 16:
		var x: float = 38 + (i % 8) * 152
		var y: float = 347 + (i / 8) * 179
		_box(Rect2(x, y, 140, 171), Color("#192338") if (i % 8) % 2 == 0 else Color("#151f32"))
		var name: String = NAMES[i] if i < 15 else "小幽灵"
		if i < 15:
			_sprite(Pixel.procedural_frame(ACTIONS[i], FRAMES[i]), first, Vector2(x + 70, y + 74), 3.0)
		else:
			_sprite(Pixel.ghost_frame(2), first, Vector2(x + 70, y + 74), 5.0)
		_label(name, Rect2(x, y + 133, 140, 34), 18, PAPER)
	var result: Image = await _read_frame()
	var written: Error = result.save_png(path.path_join("courtyard-48-sheet.png"))
	var correct: bool = _verify(result, normal, snow)
	if correct:
		# Switch both outfits during a real white flash, as when C is pressed
		# during hurt recovery. Neither material should lose its new palette.
		for shader: ShaderMaterial in [first, second]:
			shader.set_shader_parameter(&"flash_color", Color.WHITE)
			shader.set_shader_parameter(&"hit_flash", 0.68)
		Pixel.set_palette(first, snow.palette)
		Pixel.set_palette(second, normal.palette)
		var flashed: Image = await _read_frame()
		correct = _verify(flashed, snow, normal, true)
		first.set_shader_parameter(&"hit_flash", 0.0)
		second.set_shader_parameter(&"hit_flash", 0.0)
		var restored: Image = await _read_frame()
		correct = _verify(restored, snow, normal) and correct
	if correct:
		correct = await _check_all_poses(path, [second, first])
	print("Palette capture ", path, ", GPU palette comparison ", "OK" if correct else "FAILED")
	if correct:
		_layout.queue_free()
		await process_frame
		var atlas: Image = await HeroPreview.capture(root, path, ACTIONS)
		correct = atlas != null and await _pose_sheet(path, atlas) and await NormalPreview.check(root)
	if correct:
		# Load only after SceneTree has installed the combat autoloads.
		var script := load("res://tests/combat_preview.gd") as Script
		if script == null or not script.can_instantiate():
			quit(1)
			return
		var preview: Node = script.new() as Node
		root.add_child(preview)
		correct = await preview.call(&"capture", path)
		var focus: Dictionary[String, Vector2i] = preview.get(&"focus")
		preview.queue_free()
		await process_frame
		if correct:
			correct = await _combat_sheet(path, focus) and await _layer_sheet(path, focus)
	if correct:
		correct = await _expedition(path)
	if correct:
		correct = await _night(path)
	if correct:
		correct = await _craft(path)
	if correct:
		correct = await _m3b(path)
	quit(0 if written == OK and correct else 1)


func _m3b(path: String) -> bool:
	var script := load("res://tests/m3b_preview.gd") as Script
	if script == null or not script.can_instantiate():
		return false
	var preview := script.new() as Node
	root.add_child(preview)
	var ok: bool = await preview.call(&"capture", path)
	preview.queue_free()
	await process_frame
	return ok


func _craft(path: String) -> bool:
	var script := load("res://tests/m35_preview.gd") as Script
	if script == null or not script.can_instantiate():
		return false
	var preview := script.new() as Node
	root.add_child(preview)
	var ok: bool = await preview.call(&"capture", path)
	preview.queue_free()
	await process_frame
	return ok


func _night(path: String) -> bool:
	var script := load("res://tests/m3a_preview.gd") as Script
	if script == null or not script.can_instantiate():
		return false
	var preview := script.new() as Node
	root.add_child(preview)
	var ok: bool = await preview.call(&"capture",path)
	preview.queue_free()
	await process_frame
	return ok and await _bestiary_sheet(path) and await _relic_sheet(path)


func _board_title(heading: String, note: String) -> void:
	_box(Rect2(32,28,5,42),Color("#f26b55"))
	_label(heading,Rect2(54,4,860,85),39,PAPER,HORIZONTAL_ALIGNMENT_LEFT)
	_label(note,Rect2(900,9,856,78),23,MIST,HORIZONTAL_ALIGNMENT_RIGHT)


func _bestiary_sheet(path: String) -> bool:
	var stage := _new_board(Vector2i(1792,1254))
	_board_title("无妄坡  ·  巡夜图鉴","六种常驻敌人     /     一种重甲精英     /     实机局部  1∶1")
	var shots: Array[String] = ["guard","wisp","archer","bat","shield","mage","golem","behind","magnet"]
	var names: Array[String] = ["巡夜阴兵","幽冥灯灵","荒冢骨弓","赤煞扑翼","缚魂盾卫","冥火咒师","赤面石魁","化蝶穿背","魂晶归身"]
	var hints: Array[String] = [
		"金色叹号亮起，等突进再开伞","三发追踪鬼火可以弹回去","最后 0.15 秒停锁，开伞回射",
		"躲开斜扑，趁回身挑空","落枪震盾，或弹反盾击","蓝罩减伤一半，先切后排",
		"闪过红砸，弹反金扫破韧","双蝶刃背刺必定暴击","靠近后加速吸取，连拾升调"
	]
	var lefts: Array[int] = [287,435,413,325,349,434,425,200,365]
	var tops: Array[int] = [325,326,238,326,327,328,325,326,326]
	var colors: Array[Color] = [
		Color("#f0ad74"),Color("#87edcd"),Color("#ff8978"),
		Color("#ff8b98"),Color("#91dafa"),Color("#c3afff"),
		Color("#ff8669"),Color("#e9a1df"),Color("#ffca7b")
	]
	for i: int in shots.size():
		var shot := Image.load_from_file(path.path_join("m3a-"+shots[i]+".png"))
		if shot==null:
			stage.queue_free()
			return false
		var corner := Vector2(32+i%3*582,96+i/3*384)
		var source := Rect2i(lefts[i],tops[i],564,294)
		_box(Rect2(corner-Vector2.ONE,Vector2(566,368)),Color(colors[i],0.51))
		_blit(shot.get_region(source),corner)
		_box(Rect2(corner+Vector2(0,294),Vector2(564,72)),Color("#1a2435"))
		_box(Rect2(corner+Vector2(0,294),Vector2(4,72)),colors[i])
		_label(names[i],Rect2(corner+Vector2(18,294),Vector2(173,72)),27,PAPER,HORIZONTAL_ALIGNMENT_LEFT)
		_label(hints[i],Rect2(corner+Vector2(149,294),Vector2(399,72)),21,colors[i],HORIZONTAL_ALIGNMENT_RIGHT)
	return await _save_board(stage,path.path_join("m3a-bestiary.png"))


func _relic_sheet(path: String) -> bool:
	var stage := _new_board(Vector2i(1792,1068))
	_board_title("三生祠  ·  十八遗物","赤炎     /     幽冥     /     往生          每次从三系中择一")
	var colors: Array[Color] = [Color("#ff916f"),Color("#81e5df"),Color("#ffcc7e")]
	var captions: Array[String] = [
		"半血时\n暴击伤害再加 45%","蝶舞期间\n每次击杀续时 1.6 秒","击退撞墙时\n追加伤害翻倍",
		"化蝶留下火径\n持续灼烧 2.5 秒","蝶舞前 2 秒获得霸体\n攻速提高 20%","赤炎落枪的地裂\n与冲击波范围翻倍",
		"血梅香上限\n提升至 5 层","两个战术副技能\n冷却缩短 30%","完美弹反时\n安神充能翻倍",
		"带印敌人阵亡时爆破\n向近敌传染两层血梅香","完美弹反时\n放出三枚追魂鬼火","引爆符使目标承伤 +25%\n持续 3 秒",
		"每次击杀\n回复 4% 最大生命","橙血保留 4.5 秒\n反击可吸回 90%","完美弹反时\n回复 6% 最大生命",
		"每局一次免死，保留 1 血\n无敌 2 秒并击退近敌","初次进入战斗房\n获得一张挡伤纸人","安神秘法全程无敌\n横扫范围扩大 35%"
	]
	for school: int in 3:
		var y: int = 96+school*321
		var tint: Color = colors[school]
		_box(Rect2(32,y,1728,1),Color(tint,0.55))
		_label("0%d   /   %s" % [school+1,Relics.SCHOOLS[school]],Rect2(32,y+4,260,48),24,tint,HORIZONTAL_ALIGNMENT_LEFT)
		_label(["压血与爆发","血梅与弹反","回复与保命"][school],Rect2(1444,y+4,314,48),19,MIST,HORIZONTAL_ALIGNMENT_RIGHT)
		for index: int in 6:
			var i: int = 6*school+index
			var id: StringName = Relics.IDS[i]
			var corner := Vector2(32+290*index,y+55)
			_box(Rect2(corner,Vector2(278,242)),Color("#192337").lerp(tint,0.035))
			_box(Rect2(corner,Vector2(278,3)),Color(tint,0.81 if index>=3 else 0.36))
			var middle := corner+Vector2(139,66)
			_sprite(Charms.icon(id),null,middle,3)
			_label(Relics.NAMES[id],Rect2(corner+Vector2(0,115),Vector2(278,46)),26,tint)
			_label(captions[i],Rect2(corner+Vector2(4,162),Vector2(270,65)),19,PAPER)
	return await _save_board(stage,path.path_join("m3a-relics.png"))


func _expedition(path: String) -> bool:
	var script := load("res://tests/dungeon_preview.gd") as Script
	if script == null or not script.can_instantiate():
		return false
	var preview := script.new() as Node
	root.add_child(preview)
	var ok: bool = await preview.call(&"capture",path)
	var focus: Dictionary[String,Vector2i] = preview.get(&"focus")
	preview.queue_free()
	await process_frame
	return ok and await _armory_sheet(path,focus)


func _armory_sheet(path: String, focus: Dictionary[String,Vector2i]) -> bool:
	var stage := _new_board(Vector2i(1792,1012))
	_label("烬火长歌  ·  无妄夜行",Rect2(31,2,860,77),38,PAPER,HORIZONTAL_ALIGNMENT_LEFT)
	_label("M2      /      五把主武器与往生纸伞      /      实机局部  1∶1",Rect2(868,4,894,77),23,MIST,HORIZONTAL_ALIGNMENT_RIGHT)
	var keys: Array[String] = ["homa","bane","blades","fan","scythe","guard"]
	var ids: Array[StringName] = Weapons.MAINS.duplicate()
	ids.append(Weapons.OFF_ID)
	var rules: Array[String] = ["半血贯刺或落枪","血梅香目标","背后突袭","贴身全中或折返","眩晕或生命 ≤ 40%","精准弹反破韧"]
	var hues: Array[Color] = [Color("#ff8963"),GOLD,Color("#82efdd"),Color("#ff9fc5"),Color("#ceaeff"),Color("#8bdeff")]
	for i: int in keys.size():
		var key: String = keys[i]
		var shot := Image.load_from_file(path.path_join("wuwang-" + key + ".png"))
		if shot == null or not focus.has(key):
			stage.queue_free()
			return false
		var corner := Vector2(32 + i%3 * 582, 85 + i/3 * 457)
		var extent := Vector2i(564,358)
		var source: Vector2i = focus[key] + Vector2i([74,60,40,77,67,67][i] - extent.x/2, 31-extent.y)
		source = source.clamp(Vector2i.ZERO,shot.get_size()-extent)
		_box(Rect2(corner-Vector2.ONE,Vector2(566,440)),Color(hues[i],0.46))
		_blit(shot.get_region(Rect2i(source,extent)),corner)
		_box(Rect2(corner+Vector2(0,358),Vector2(564,80)),Color("#1b2438"))
		_box(Rect2(corner+Vector2(0,358),Vector2(4,80)),hues[i])
		var icon := Armory.icon(ids[i]).diffuse_texture.get_image()
		icon.resize(48,48,Image.INTERPOLATE_NEAREST)
		_blit(icon,corner+Vector2(16,374))
		var weapon := Weapons.get_weapon(ids[i])
		var durations := PackedStringArray()
		for attack: Weapons.FrameData.Attack in weapon.attacks:
			durations.append(str(attack.total_frames()))
		var timing := "  /  ".join(durations) + "  帧"
		if weapon.guard != null:
			timing = "招架窗口  %d  帧" % weapon.guard.active
		_label(weapon.display_name,Rect2(corner+Vector2(81,363),Vector2(230,40)),27,PAPER,HORIZONTAL_ALIGNMENT_LEFT)
		_label(timing,Rect2(corner+Vector2(82,402),Vector2(267,28)),16,MIST,HORIZONTAL_ALIGNMENT_LEFT)
		_label(rules[i],Rect2(corner+Vector2(239,358),Vector2(305,80)),22,hues[i],HORIZONTAL_ALIGNMENT_RIGHT)
	return await _save_board(stage,path.path_join("wuwang-armory.png"))


func _new_board(size: Vector2i) -> SubViewport:
	var stage := SubViewport.new()
	stage.world_2d = World2D.new()
	stage.size = size
	stage.use_hdr_2d = true
	root.add_child(stage)
	_layout = Node2D.new()
	stage.add_child(_layout)
	_box(Rect2(Vector2.ZERO, Vector2(size)), Color("#101624"))
	return stage


func _save_board(stage: SubViewport, path: String) -> bool:
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var board: Image = _srgb(stage.get_texture().get_image())
	stage.queue_free()
	print("Review board ", path.get_file(), " ", board.get_size())
	return board.save_png(path) == OK


func _blit(source: Image, corner: Vector2, factor: int = 1) -> void:
	var tile := Sprite2D.new()
	tile.centered = false
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tile.texture = ImageTexture.create_from_image(source)
	tile.position = corner
	tile.scale = Vector2.ONE * factor
	_layout.add_child(tile)


func _pose_sheet(path: String, atlas: Image) -> bool:
	# Two columns per action, with the same integer pixel pitch and baseline.
	var stage := _new_board(Vector2i(2516, 1960))
	_label("烬火长歌   ·   胡桃", Rect2(46, 16, 710, 70), 50, PAPER, HORIZONTAL_ALIGNMENT_LEFT)
	_label("128 × 96     /     15 组动作     /     88 帧     /     3 倍像素", Rect2(48, 80, 920, 42), 24, MIST, HORIZONTAL_ALIGNMENT_LEFT)
	for outfit: int in 2:
		var item := Outfits.get_outfit(Outfits.TRIAL_ID if outfit else Outfits.DEFAULT_ID)
		var x: int = 1586 + outfit * 459
		var tint: Color = Color("#ffb8d3") if outfit else GOLD
		_label(("右    " if outfit else "左    ") + item.display_name, Rect2(x, 21, 395, 53), 31, tint, HORIZONTAL_ALIGNMENT_LEFT)
		for slot: int in 8:
			_box(Rect2(x + 49 * slot, 84, 44, 22), item.palette[slot])
	_box(Rect2(38, 137, 2440, 2), Color("#795343"))
	var order: Array[int] = [0, 1, 6, 2, 3, 4, 8, 9, 10, 5, 7, 11, 12, 13, 14]
	var keys: Array[int] = [0, 0, 1, 2, 1, 0, 2, 2, 3, 4, 3, 2, 3, 5, 0]
	for index: int in order.size():
		var row: int = order[index]
		var frame: int = keys[row]
		var at := Vector2(38 + index % 3 * 820, 160 + (index / 3) * 356)
		_box(Rect2(at, Vector2(800, 336)), Color("#1f2b40"))
		_box(Rect2(at + Vector2(0, 280), Vector2(800, 56)), Color("#182235"))
		_box(Rect2(at + Vector2(21, 278), Vector2(758, 2)), Color("#475069"))
		for outfit: int in 2:
			var cell := Rect2i(Vector2i(frame + outfit * 8, row) * HeroPreview.CELL, HeroPreview.CELL)
			var pose: Image = atlas.get_region(cell)
			var bounds: Rect2i = pose.get_used_rect()
			if bounds.size.x > 128 or bounds.size.y > 93:
				printerr("Pose overflows gallery: ", ACTIONS[row])
				stage.queue_free()
				return false
			var offset := Vector2(200 + outfit * 400 - bounds.size.x * 1.5, 268 - 3 * (88 - bounds.position.y))
			_blit(pose.get_region(bounds), (at + offset).round(), 3)
		_label("%02d" % (index + 1), Rect2(at + Vector2(24, 279), Vector2(55, 54)), 23, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		_label(NAMES[row], Rect2(at + Vector2(91, 278), Vector2(270, 54)), 29, PAPER, HORIZONTAL_ALIGNMENT_LEFT)
		_label("%s    /    %d 帧" % [ACTIONS[row], Pixel.FRAME_COUNTS[ACTIONS[row]]], Rect2(at + Vector2(443, 278), Vector2(333, 54)), 21, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	return await _save_board(stage, path.path_join("courtyard-sheet.png"))


func _combat_sheet(path: String, focus: Dictionary[String, Vector2i]) -> bool:
	# Preserve actual screen pixels. The crop follows the camera kick stored
	# at capture time and includes the full reach of each strike.
	var stage := _new_board(Vector2i(1760, 1140))
	_label("烬火长歌  ·  胡桃", Rect2(32, 4, 660, 72), 36, PAPER, HORIZONTAL_ALIGNMENT_LEFT)
	_label("M1.6      /      无妄坡 · 练功庭院      /      实机局部  1∶1", Rect2(800, 5, 928, 72), 23, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	var labels: Array[String] = ["idle", "snow", "guard", "thrust", "sweep-e", "finisher-e", "parry", "dive", "ultimate"]
	var names: Array[String] = ["往生堂堂主", "宿雪桃红", "往生纸伞", "前冲平刺", "挑空回扫", "赤炎贯刺", "完美弹反", "赤炎落枪", "安神秘法"]
	for i: int in labels.size():
		var key: String = labels[i]
		var shot: Image = Image.load_from_file(path.path_join("courtyard-" + key + ".png"))
		if shot == null or not focus.has(key):
			stage.queue_free()
			return false
		var size := Vector2i(552, 330)
		var corner := Vector2(32 + (i % 3) * 572, 83 + (i / 3) * 348)
		var leader: int = [8, 8, 18, 54, 65, 81, 44, 0, 77][i]
		var margin: int = [32, 32, 32, 32, 29, 30, 31, 22, 30][i]
		var source: Vector2i = focus[key] + Vector2i(leader - size.x / 2, margin - size.y)
		source = source.clamp(Vector2i.ZERO, shot.get_size() - size)
		var tint: Color = Color("#8bddf1") if i in [6, 8] else Color("#ffba72")
		if i == 1:
			tint = Color("#ffa5ca")
		_box(Rect2(corner - Vector2.ONE, Vector2(size) + Vector2(2, 2)), Color(tint, 0.37))
		_blit(shot.get_region(Rect2i(source, size)), corner)
		var tag: Vector2 = corner + Vector2(13, 13)
		var width: float = 24 + 22 * names[i].length()
		_box(Rect2(tag, Vector2(width, 36)), Color("#111425ed"))
		_box(Rect2(tag, Vector2(3, 36)), tint)
		_label(names[i], Rect2(tag + Vector2(3, 0), Vector2(width - 3, 36)), 21, PAPER)
	return await _save_board(stage, path.path_join("courtyard-combat.png"))


func _layer_sheet(path: String, focus: Dictionary[String, Vector2i]) -> bool:
	# The same parry frame is shown with each layer toggled. No relighting
	# for the bottom row: those are crops of the actual two courtyard shots.
	var stage := _new_board(Vector2i(1722, 878))
	_label("胡桃   ·   往生纸伞", Rect2(29, 4, 690, 68), 35, PAPER, HORIZONTAL_ALIGNMENT_LEFT)
	_label("招架第 3 帧      /      128 × 96      /      3 倍像素", Rect2(811, 6, 881, 68), 22, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	var clip := Pixel.player_clip(&"parry")
	var body := clip.textures[2]
	var ink := Pixel.palette_material(Outfits.DIRECTOR_COLORS)
	var snow := Pixel.palette_material(Outfits.SNOW_COLORS)
	var labels: Array[String] = ["胡桃本体", "护摩与纸伞", "视空间法线", "往生堂堂主", "宿雪桃红"]
	var normals: Image = body.normal_texture.get_image()
	for layer: Pixel.PlayerManifest.WeaponLayer in clip.weapon_layers:
		normals.blend_rect(layer.textures[2].normal_texture.get_image(), Rect2i(Vector2i.ZERO, clip.frame_size), Vector2i.ZERO)
	var centre: Vector2i = normals.get_used_rect().get_center()
	for col: int in 5:
		var corner := Vector2(28 + col * 336, 80)
		var at := corner + Vector2(161, 131) + Vector2(clip.frame_size / 2 - centre) * 3
		var shader: ShaderMaterial = snow if col == 4 else ink
		_box(Rect2(corner, Vector2(322, 319)), Color("#202c41"))
		if col == 2:
			_blit(normals, at - Vector2(clip.frame_size) * 1.5, 3)
		if col in [0, 3, 4]:
			_sprite(body, shader, at, 3.0)
		if col in [1, 3, 4]:
			for layer: Pixel.PlayerManifest.WeaponLayer in clip.weapon_layers:
				_sprite(layer.textures[2], shader, at, 3.0)
		_box(Rect2(corner + Vector2(0, 263), Vector2(322, 56)), Color("#182234"))
		_label(labels[col], Rect2(corner + Vector2(0, 263), Vector2(322, 54)), 25, PAPER)
	var size := Vector2i(826, 378)
	for index: int in 2:
		var key: String = "lamp-left" if index == 0 else "lamp-right"
		var shot: Image = Image.load_from_file(path.path_join("courtyard-" + key + ".png"))
		if shot == null or not focus.has(key):
			stage.queue_free()
			return false
		var source: Vector2i = focus[key] - Vector2i(size.x / 2 + (50 if index == 0 else -50), size.y - 4)
		source = source.clamp(Vector2i.ZERO, shot.get_size() - size)
		var corner := Vector2(28 + index * 840, 422)
		_blit(shot.get_region(Rect2i(source, size)), corner)
		var label: String = "灯笼在左" if index == 0 else "灯笼在右"
		_label(label, Rect2(corner + Vector2(0, size.y), Vector2(size.x, 60)), 25, GOLD)
	return await _save_board(stage, path.path_join("courtyard-layers.png"))


func _read_frame() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return _srgb(root.get_texture().get_image())


func _srgb(result: Image) -> Image:
	if result.get_format() in [Image.FORMAT_RGBH, Image.FORMAT_RGBAH, Image.FORMAT_RGBAF, Image.FORMAT_RGBF]:
		result.linear_to_srgb()
	result.convert(Image.FORMAT_RGBA8)
	return result


func _check_all_poses(path: String, costumes: Array[ShaderMaterial]) -> bool:
	# Render at 1:1 into a transparent target. Each row is one action with
	# eight columns per costume, padded with transparent frames on the right.
	var stage := SubViewport.new()
	stage.transparent_bg = true
	stage.use_hdr_2d = true
	stage.size = Vector2i(48 * 8 * costumes.size(), 48 * ACTIONS.size())
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(stage)
	for row: int in ACTIONS.size():
		var action: StringName = ACTIONS[row]
		for frame: int in Pixel.FRAME_COUNTS[action]:
			for outfit: int in costumes.size():
				var sprite := Sprite2D.new()
				sprite.centered = false
				sprite.position = Vector2((frame + 8 * outfit) * 48, row * 48)
				sprite.texture = Pixel.procedural_frame(action, frame)
				sprite.material = costumes[outfit]
				stage.add_child(sprite)
	await RenderingServer.frame_post_draw
	var atlas: Image = _srgb(stage.get_texture().get_image())
	stage.queue_free()
	var checked: int = 0
	for row: int in ACTIONS.size():
		var action: StringName = ACTIONS[row]
		for frame: int in Pixel.FRAME_COUNTS[action]:
			var original: Image = Pixel.procedural_frame(action, frame).diffuse_texture.get_image()
			var swaps: int = 0
			for y: int in 48:
				for x: int in 48:
					var source: Color = original.get_pixel(x, y)
					var a: Color = atlas.get_pixel(48 * frame + x, 48 * row + y)
					var b: Color = atlas.get_pixel(48 * (frame + 8) + x, 48 * row + y)
					if source.a8 != a.a8 or source.a8 != b.a8:
						printerr("Changed silhouette in ", action, " frame ", frame, " at ", Vector2i(x, y))
						return false
					if not _similar(a, b):
						if source.b8 != 253:
							printerr("Recoloured a non-semantic pixel in ", action, " frame ", frame)
							return false
						swaps += 1
			if swaps == 0:
				printerr("No palette changes in ", action, " frame ", frame)
				return false
			checked += 1
	print("Checked GPU silhouettes and fixed colours on ", checked, " pairs of frames.")
	return checked == 88 and atlas.save_png(path.path_join("courtyard-48-frames.png")) == OK


func _pair(x: int, outfit: Outfits.Outfit, shader: ShaderMaterial) -> void:
	var snow: bool = outfit.training_trial
	var tint: Color = Color("#ffb8d3") if snow else GOLD
	_box(Rect2(x, 77, 600, 254), Color("#372e43") if snow else Color("#39212b"))
	_box(Rect2(x, 77, 600, 2), Color(tint, 0.71))
	_sprite(Pixel.portrait(outfit.portrait_id), null, Vector2(x + 112, 210), 0.86)
	_sprite(Pixel.procedural_frame(&"idle", 0), shader, Vector2(x + 337, 207), 5.0)
	_label(outfit.display_name, Rect2(x + 450, 134, 141, 41), 24, tint)
	_label("庭院试穿" if snow else "初始装束", Rect2(x + 450, 178, 141, 30), 16, PAPER)
	for index: int in 8:
		var c: Vector2 = Vector2(x + 472 + index % 4 * 25, 221 + index / 4 * 25)
		_box(Rect2(c - Vector2.ONE, Vector2(22, 22)), Color("#b38967"))
		_box(Rect2(c, Vector2(20, 20)), outfit.palette[index])


func _box(rect: Rect2, tint: Color) -> void:
	var node := ColorRect.new()
	node.position = rect.position
	node.size = rect.size
	node.color = tint
	_layout.add_child(node)


func _sprite(texture: CanvasTexture, shader: ShaderMaterial, at: Vector2, zoom_factor: float) -> void:
	var sprite := Sprite2D.new()
	sprite.position = at
	sprite.texture = texture
	sprite.material = shader
	sprite.scale = Vector2.ONE * zoom_factor
	_layout.add_child(sprite)


func _label(content: String, rect: Rect2, pixels: int, tint: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var label := Label.new()
	label.position = rect.position
	label.text = content
	label.add_theme_font_override("font", Ui.display_font() if pixels >= 18 else Ui.font())
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", tint)
	label.size = rect.size
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_layout.add_child(label)


func _verify(result: Image, left: Outfits.Outfit, right: Outfits.Outfit, flash: bool = false) -> bool:
	# Read back unlit middle tones at the centers of the two 5× copies.
	var pixels: Image = Pixel.procedural_frame(&"idle", 0).diffuse_texture.get_image()
	var slots: Dictionary[int, bool] = {}
	if result.get_size() != Vector2i(1280, 720):
		printerr("Use --resolution 1280x720 for a pixel-exact capture.")
		return false
	for y: int in 48:
		for x: int in 48:
			var raw: Color = pixels.get_pixel(x, y)
			if raw.a8 == 0 or raw.g8 != 159 or raw.b8 != 253:
				continue
			var slot: int = (raw.r8 - 24) / 30
			if slot < 0 or slot >= 8 or raw.r8 != 24 + slot * 30:
				continue
			var sample_x: int = 367 - 120 + x * 5 + 2
			var sample_y: int = 207 - 120 + y * 5 + 2
			var primary: Color = result.get_pixel(sample_x, sample_y)
			var trial: Color = result.get_pixel(sample_x + 620, sample_y)
			if flash:
				for sample: Color in [primary, trial]:
					if mini(mini(sample.r8, sample.g8), sample.b8) < 218:
						printerr("Missing white flash in palette slot ", slot, " at ", Vector2i(x, y))
						return false
			elif not _similar(primary, left.palette[slot]) or not _similar(trial, right.palette[slot]):
				printerr("Decoded colour mismatch for slot ", slot, " at ", Vector2i(x, y), " ", primary, " ", trial)
				return false
			slots[slot] = true
	print("Checked GPU ", "hit flash" if flash else "midtones", " on ", slots.size(), " channels, ", left.id, " / ", right.id)
	return slots.size() == 8


func _similar(a: Color, b: Color) -> bool:
	return absi(a.r8 - b.r8) <= 3 and absi(a.g8 - b.g8) <= 3 and absi(a.b8 - b.b8) <= 3
