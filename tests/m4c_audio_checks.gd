extends "res://tests/m2_suite.gd"
## Directly decode each stream even when the headless audio service is idle.

const SettingsPanel = preload("res://src/ui/settings_panel.gd")


func exercise() -> bool:
	var previous: String = SettingsManager.get_settings_path()
	var cfg_path: String = temp.path_join("audio.cfg")
	var legacy := ConfigFile.new()
	legacy.set_value("audio", "master_volume", 0.5)
	legacy.set_value("audio", "sfx_volume", 0.25)
	_check(legacy.save(cfg_path) == OK, "M4C old settings fixture")
	SettingsManager.configure_path(cfg_path)
	_check(not SettingsManager.last_load_recovered and is_equal_approx(SettingsManager.bgm_volume, 0.78)
		and is_equal_approx(SettingsManager.master_volume, 0.5) and is_equal_approx(SettingsManager.sfx_volume, 0.25),
		"M4C legacy audio settings silently adopt music default")
	SettingsManager.set_value(&"bgm_volume", -2.0)
	_check(SettingsManager.bgm_volume == 0.0 and is_equal_approx(SettingsManager.effective_sfx_gain(), 0.125),
		"M4C music clamps low independently of SFX")
	SettingsManager.set_value(&"bgm_volume", 1.2)
	SettingsManager.configure_path(cfg_path)
	_check(SettingsManager.bgm_volume == 1.0 and SettingsManager.bgm_player_gain() == 1.0
		and is_equal_approx(SettingsManager.effective_bgm_gain(), 0.5), "M4C music clamps high, master applied once")
	_check(SettingsPanel.ROWS[0].key == &"master_volume" and SettingsPanel.ROWS[1].key == &"sfx_volume"
		and SettingsPanel.ROWS[2].key == &"bgm_volume", "M4C audio rows in master, SFX, music order")
	var panel := SettingsPanel.new()
	add_child(panel)
	panel.open_panel()
	panel._move_choice(1)
	panel._move_choice(1)
	panel._click(panel._value_regions(2).left_rect.get_center())
	var saved := ConfigFile.new()
	_check(panel.choice == 2 and panel.value_text(2) == "90%" and saved.load(cfg_path) == OK
		and is_equal_approx(float(saved.get_value("audio", "bgm_volume", 0.0)), 0.90),
		"M4C music adjustment saves to audio section")
	panel.dismiss()
	SettingsManager.reset_defaults()
	_check(is_equal_approx(SettingsManager.bgm_volume, 0.78), "M4C reset restores music default")

	var durations: Array[int] = []
	for id: StringName in [&"title_hub", &"wuwang", &"boss_p1", &"boss_p2"]:
		var path: String = "res://assets/audio/bgm_%s.ogg" % id
		var music := SfxSynth._load_bgm(id)
		_check((FileAccess.file_exists(path) or ResourceLoader.exists(path, "AudioStream"))
			and music != null and music.loop and music.loop_offset == 0.0 and music.get_length() > 20.0,
			"M4C decodable, looping music " + String(id))
		if music != null:
			durations.append(roundi(music.get_length() * 1000.0))
		SfxSynth.play_bgm(id)
		SfxSynth.set_bgm_ducked(true)
		SfxSynth.set_bgm_ducked(false)
	_check(durations.size() == 4 and durations.count(durations[0]) == 1 and durations[2] > durations[3],
		"M4C title and area loops distinct, same-length Boss score accelerates in phase 2")
	SfxSynth.stop_bgm()
	_check(DisplayServer.get_name() != "headless" or SfxSynth.get_child_count() == 0,
		"M4C headless scene transitions and ducking allocate no voices")
	SettingsManager.configure_path(previous)
	SettingsManager.settings_changed.emit()
	return true
