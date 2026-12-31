extends SceneTree
## --resolution WxH --script res://tests/m4c_cover.gd
## Use a fresh directory even when run by hand outside the build harness.

func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var target := OS.get_environment("EMBERSONG_PREVIEW_OUT")
	if target.is_empty() or DirAccess.make_dir_recursive_absolute(target) != OK:
		quit(2)
		return
	var dir := OS.get_temp_dir().path_join("cover-%s-%s" % [OS.get_process_id(),Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(dir)
	var saves := root.get_node("SaveManager")
	saves.configure_directory(dir)
	var title: Control = load("res://src/ui/title_screen.gd").new()
	root.add_child(title)
	var errors := 0
	for id: String in ["wangsheng_director","nether_wisp"]:
		if id != "wangsheng_director":
			var meta: Dictionary = saves.default_meta()
			meta.unlocked_outfits.append(id)
			meta.hub_outfit = id
			meta.equipped_outfit = id
			if saves.save_meta(3,meta) != OK:
				errors += 1
			title.reload_slot(3)
		if title.outfit_id != StringName(id):
			errors += 1
		for i: int in 16:
			await process_frame
		await RenderingServer.frame_post_draw
		var result := root.get_texture().get_image()
		if result.get_format() in [Image.FORMAT_RGBH,Image.FORMAT_RGBAH,Image.FORMAT_RGBAF,Image.FORMAT_RGBF]:
			result.linear_to_srgb()
		result.convert(Image.FORMAT_RGB8)
		var path := target.path_join("cover-%dx%d-%s.png" % [result.get_width(),result.get_height(),id])
		print("Cover ",path," ",title.outfit_id)
		if result.save_png(path) != OK:
			errors += 1
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)
	quit(0 if errors == 0 else 1)
