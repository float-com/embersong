extends Node
## Persistent user settings stored in user://settings.cfg (independent of the 3 save slots).
## Supports injectable path via configure_path() or EMBERSONG_SETTINGS_PATH before first read.

signal settings_changed

const DEFAULT_PATH: String = "user://settings.cfg"
const DEFAULT_BGM_VOLUME: float = 0.78
const TOUCH_MODES: Array[String] = ["auto", "on", "off"]
const TOUCH_PRESETS: Array[String] = ["phone", "tablet"]
const CAMERA_FRAMINGS: Array[String] = ["auto", "mobile_close", "standard"]
const JOYSTICK_MODES: Array[String] = ["fixed", "floating"]

var master_volume: float = 1.0
var sfx_volume: float = 1.0
var bgm_volume: float = DEFAULT_BGM_VOLUME
var shake_scale: float = 1.0
var combat_bubbles: bool = true
var touch_mode: String = "auto"
var touch_scale: float = 1.0
var touch_opacity: float = 0.80
var touch_preset: String = "phone"
var joystick_mode: String = "fixed"
var camera_framing: String = "auto"
var show_fps: bool = false

var last_save_error: Error = OK
var last_load_recovered: bool = false

var _path: String = DEFAULT_PATH
var _loaded: bool = false


func _ready() -> void:
	var env_path: String = OS.get_environment("EMBERSONG_SETTINGS_PATH")
	if not env_path.is_empty():
		_path = env_path
	ensure_loaded()


func get_settings_path() -> String:
	return _path


func configure_path(path: String) -> void:
	_path = path if not path.is_empty() else DEFAULT_PATH
	_loaded = false
	ensure_loaded()


func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_reset_in_memory()
	last_load_recovered = false
	if not FileAccess.file_exists(_path):
		_apply_audio_bus()
		return
	var raw: String = FileAccess.get_file_as_string(_path)
	if raw.is_empty():
		last_load_recovered = true
		_apply_audio_bus()
		return
	var parsed: Dictionary = _parse_ini(raw)
	if not bool(parsed.ok):
		last_load_recovered = true
		_apply_audio_bus()
		return
	var data: Dictionary = parsed.data
	master_volume = _dict_clamped(data, "audio", "master_volume", 1.0, 0.0, 1.0)
	sfx_volume = _dict_clamped(data, "audio", "sfx_volume", 1.0, 0.0, 1.0)
	bgm_volume = _dict_clamped(data, "audio", "bgm_volume", DEFAULT_BGM_VOLUME, 0.0, 1.0)
	shake_scale = _dict_clamped(data, "display", "shake_scale", 1.0, 0.0, 1.0)
	combat_bubbles = _dict_bool(data, "display", "combat_bubbles", true)
	show_fps = _dict_bool(data, "display", "show_fps", false)
	var raw_mode: String = _dict_str(data, "touch", "mode", "auto")
	touch_mode = raw_mode if raw_mode in TOUCH_MODES else "auto"
	touch_scale = _dict_clamped(data, "touch", "scale", 1.0, 0.80, 1.30)
	touch_opacity = _dict_clamped(data, "touch", "opacity", 0.80, 0.20, 1.0)
	var raw_preset: String = _dict_str(data, "touch", "preset", "phone")
	touch_preset = raw_preset if raw_preset in TOUCH_PRESETS else "phone"
	var frame := _dict_str(data, "display", "camera_framing", "auto")
	camera_framing = frame if frame in CAMERA_FRAMINGS else "auto"
	var stick := _dict_str(data, "touch", "joystick_mode", "fixed")
	joystick_mode = stick if stick in JOYSTICK_MODES else "fixed"
	_apply_audio_bus()


static func _parse_ini(text: String) -> Dictionary:
	var out: Dictionary = {}
	var section: String = ""
	var valid_lines: int = 0
	for raw_line: String in text.split("\n"):
		var line: String = raw_line.strip_edges()
		if line.is_empty() or line.begins_with(";") or line.begins_with("#"):
			continue
		if line.begins_with("["):
			if not line.ends_with("]") or line.length() < 3:
				return {"ok": false, "data": {}}
			section = line.substr(1, line.length() - 2).strip_edges()
			if section.is_empty() or "[" in section or "]" in section:
				return {"ok": false, "data": {}}
			if not out.has(section):
				out[section] = {}
			valid_lines += 1
			continue
		var eq: int = line.find("=")
		if eq <= 0 or section.is_empty():
			return {"ok": false, "data": {}}
		var k: String = line.substr(0, eq).strip_edges()
		var v: String = line.substr(eq + 1).strip_edges()
		if k.is_empty():
			return {"ok": false, "data": {}}
		if v.length() >= 2 and v.begins_with("\"") and v.ends_with("\""):
			v = v.substr(1, v.length() - 2)
		(out[section] as Dictionary)[k] = v
		valid_lines += 1
	return {"ok": valid_lines > 0, "data": out}


static func _dict_clamped(data: Dictionary, section: String, key: String, fallback: float, lo: float, hi: float) -> float:
	if not data.has(section) or not (data[section] as Dictionary).has(key):
		return fallback
	var s: String = String((data[section] as Dictionary)[key])
	if not s.is_valid_float() and not s.is_valid_int():
		return fallback
	return clampf(s.to_float(), lo, hi)


static func _dict_bool(data: Dictionary, section: String, key: String, fallback: bool) -> bool:
	if not data.has(section) or not (data[section] as Dictionary).has(key):
		return fallback
	var s: String = String((data[section] as Dictionary)[key]).to_lower()
	if s == "true" or s == "1":
		return true
	if s == "false" or s == "0":
		return false
	return fallback


static func _dict_str(data: Dictionary, section: String, key: String, fallback: String) -> String:
	if not data.has(section) or not (data[section] as Dictionary).has(key):
		return fallback
	return String((data[section] as Dictionary)[key])


func _reset_in_memory() -> void:
	master_volume = 1.0
	sfx_volume = 1.0
	bgm_volume = DEFAULT_BGM_VOLUME
	shake_scale = 1.0
	combat_bubbles = true
	touch_mode = "auto"
	touch_scale = 1.0
	touch_opacity = 0.80
	touch_preset = "phone"
	joystick_mode = "fixed"
	camera_framing = "auto"
	show_fps = false


func reset_defaults() -> Error:
	_reset_in_memory()
	_loaded = true
	_apply_audio_bus()
	var err: Error = save()
	settings_changed.emit()
	return err


func set_value(key: StringName, value: Variant, persist: bool = true) -> Error:
	ensure_loaded()
	match key:
		&"master_volume":
			master_volume = clampf(float(value), 0.0, 1.0)
		&"sfx_volume":
			sfx_volume = clampf(float(value), 0.0, 1.0)
		&"bgm_volume":
			bgm_volume = clampf(float(value), 0.0, 1.0) if is_finite(float(value)) else DEFAULT_BGM_VOLUME
		&"shake_scale":
			shake_scale = clampf(float(value), 0.0, 1.0)
		&"combat_bubbles":
			combat_bubbles = bool(value)
		&"touch_mode":
			var m: String = String(value)
			touch_mode = m if m in TOUCH_MODES else "auto"
		&"touch_scale":
			touch_scale = clampf(float(value), 0.80, 1.30)
		&"touch_opacity":
			touch_opacity = clampf(float(value), 0.20, 1.0)
		&"touch_preset":
			var p: String = String(value)
			touch_preset = p if p in TOUCH_PRESETS else "phone"
		&"camera_framing":
			camera_framing = String(value) if String(value) in CAMERA_FRAMINGS else "auto"
		&"joystick_mode":
			var stick := String(value)
			joystick_mode = stick if stick in JOYSTICK_MODES else "fixed"
		&"show_fps":
			show_fps = bool(value)
		_:
			return ERR_INVALID_PARAMETER
	_apply_audio_bus()
	var err: Error = save() if persist else OK
	settings_changed.emit()
	return err


func default_touch_visible() -> bool:
	ensure_loaded()
	if touch_mode == "on":
		return true
	if touch_mode == "off":
		return false
	return OS.has_feature("mobile")


func effective_sfx_gain() -> float:
	ensure_loaded()
	return clampf(master_volume * sfx_volume, 0.0, 1.0)


func sfx_player_gain() -> float:
	# Master bus already scales audio by master_volume; AudioStreamPlayers apply
	# ONLY sfx_volume (muted when master_volume == 0) so master_volume is NEVER multiplied twice!
	ensure_loaded()
	if master_volume <= 0.001:
		return 0.0
	return clampf(sfx_volume, 0.0, 1.0)


func effective_bgm_gain() -> float:
	ensure_loaded()
	return clampf(master_volume * bgm_volume, 0.0, 1.0)


func bgm_player_gain() -> float:
	# Master gain is already applied on the bus. Preserve the loop while muted.
	ensure_loaded()
	return clampf(bgm_volume, 0.0, 1.0) if master_volume > 0.001 else 0.0


func save() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("display", "shake_scale", shake_scale)
	cfg.set_value("display", "combat_bubbles", combat_bubbles)
	cfg.set_value("display", "show_fps", show_fps)
	cfg.set_value("touch", "mode", touch_mode)
	cfg.set_value("touch", "scale", touch_scale)
	cfg.set_value("touch", "opacity", touch_opacity)
	cfg.set_value("touch", "preset", touch_preset)
	cfg.set_value("display", "camera_framing", camera_framing)
	cfg.set_value("touch", "joystick_mode", joystick_mode)
	var payload: String = cfg.encode_to_text()
	var dir_path: String = _path.get_base_dir()
	if not dir_path.is_empty():
		var mk_err: Error = DirAccess.make_dir_recursive_absolute(dir_path)
		if mk_err != OK:
			last_save_error = mk_err
			return mk_err
	var tmp: String = "%s.%d.%d.tmp" % [_path, OS.get_process_id(), Time.get_ticks_usec()]
	var file: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		last_save_error = FileAccess.get_open_error()
		return last_save_error
	file.store_string(payload)
	file.flush()
	var err: Error = file.get_error()
	file.close()
	if err == OK:
		err = DirAccess.rename_absolute(tmp, _path)
	if err != OK and FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp)
	last_save_error = err
	return err


func _apply_audio_bus() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, master_volume <= 0.001)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(master_volume, 0.0001)))


static func _read_clamped(cfg: ConfigFile, section: String, key: String, fallback: float, lo: float, hi: float) -> float:
	var val: Variant = cfg.get_value(section, key, fallback)
	if val is float or val is int:
		var f: float = float(val)
		if is_finite(f):
			return clampf(f, lo, hi)
	return fallback


static func _read_bool(cfg: ConfigFile, section: String, key: String, fallback: bool) -> bool:
	var val: Variant = cfg.get_value(section, key, fallback)
	return bool(val) if val is bool else fallback
