extends RefCounted
## Only an entire, validated action can replace a procedural pose sequence.
## All anchors are in source pixels, measured from the upper left edge.

const FILE_NAME: String = "player_manifest.json"
const SCHEMA_VERSION: int = 1


class WeaponLayer extends RefCounted:
	var id: StringName
	var textures: Array[CanvasTexture] = []


class Clip extends RefCounted:
	var frame_size: Vector2i
	var foot_anchor: Vector2
	var world_scale: float
	var palette_encoded: bool
	var fps: float
	var loop: bool
	var sync_to_pose: bool = false
	var textures: Array[CanvasTexture] = []
	var weapon_layers: Array[WeaponLayer] = []
	var weapon_anchors: PackedVector2Array = PackedVector2Array()
	var grip_anchors: PackedVector2Array = PackedVector2Array()
	var wrist_anchors: PackedVector2Array = PackedVector2Array()
	var offhand_anchors: PackedVector2Array = PackedVector2Array()
	var offhand_wrist_anchors: PackedVector2Array = PackedVector2Array()
	var parasol_anchors: PackedVector2Array = PackedVector2Array()

	func index_at(seconds: float) -> int:
		var frame: int = floori(maxf(seconds, 0.0) * fps + 0.00001)
		return index_for(frame)

	func index_for(frame: int) -> int:
		return posmod(frame, textures.size()) if loop else clampi(frame, 0, textures.size() - 1)

	func offset_at(points: PackedVector2Array, frame: int, facing: float = 1.0) -> Vector2:
		return (points[index_for(frame)] - foot_anchor) * world_scale * Vector2(facing, 1.0)


var directory: String
var present: bool = false
var clips: Dictionary[StringName, Clip] = {}
var issues: PackedStringArray = PackedStringArray()
var _source: String = ""
var _watched: Dictionary[String, Vector2i] = {}
var _pairs: Dictionary[String, CanvasTexture] = {}


func refresh(folder: String, actions: Array[StringName], load_pair: Callable, force: bool = false) -> bool:
	# The small JSON is compared by content. Many editors can save multiple
	# revisions in a single second, below the granularity of filesystem mtimes.
	var path: String = folder.path_join(FILE_NAME)
	var exists: bool = FileAccess.file_exists(path)
	var source: String = FileAccess.get_file_as_string(path) if exists else ""
	var changed: bool = exists != present or source != _source
	if exists:
		if force or directory != folder:
			_pairs.clear()
			changed = true
		else:
			for file: String in _watched:
				if _stamp(file, _watched[file]) != _watched[file]:
					# Editing one normal should invalidate only its source pair.
					_pairs.erase(file)
					if file.ends_with("_n.png"):
						_pairs.erase(file.trim_suffix("_n.png") + ".png")
					changed = true
	directory = folder
	if not changed:
		return false
	present = exists
	_source = source
	_watched.clear()
	issues.clear()
	var next: Dictionary[StringName, Clip] = {}
	if present:
		var json := JSON.new()
		if json.parse(source) == OK and _valid_header(json.data):
			var header: Dictionary = json.data
			var entries: Dictionary = header["actions"]
			for action: StringName in actions:
				if not entries.has(action):
					continue
				var clip: Clip = _read_clip(header, entries[action], load_pair)
				if clip != null:
					next[action] = clip
				else:
					issues.append("Incomplete or invalid action: " + String(action))
		else:
			issues.append("Invalid player_manifest.json or unsupported schema")
	clips = next
	for file: String in _pairs.keys():
		if not _watched.has(file):
			_pairs.erase(file)
	return true


static func _stamp(path: String, previous: Vector2i = Vector2i.ZERO) -> Vector2i:
	var modified: int = FileAccess.get_modified_time(path)
	if modified == 0:
		return Vector2i.ZERO
	# Check content for same-second saves. Old files only need a timestamp
	# check, so a 100-frame export is not read into memory on each poll.
	if Time.get_unix_time_from_system() - modified > 3.0:
		return previous if modified == previous.x else Vector2i(modified, 0)
	return Vector2i(modified, hash(FileAccess.get_file_as_bytes(path)) & 0x7fffffff)


func _read_clip(header: Dictionary, spec: Variant, load_pair: Callable) -> Clip:
	if not spec is Dictionary or not _positive_int(spec.get("frames")):
		return null
	if not _number(spec.get("fps")) or spec["fps"] <= 0.0 or not spec.get("loop") is bool:
		return null
	var count: int = int(spec["frames"])
	if not spec.get("sync_to_pose", false) is bool or not spec.get("weapon_layers", {}) is Dictionary:
		return null
	var clip := Clip.new()
	clip.frame_size = Vector2i(int(header.frame_size[0]), int(header.frame_size[1]))
	clip.foot_anchor = Vector2(header.foot_anchor[0], header.foot_anchor[1])
	clip.world_scale = float(header.world_scale)
	clip.palette_encoded = header.palette_encoded
	clip.fps = float(spec["fps"])
	clip.loop = spec["loop"]
	clip.sync_to_pose = spec.get("sync_to_pose", false)
	for field: String in ["weapon_anchors", "grip_anchors", "wrist_anchors", "offhand_anchors", "offhand_wrist_anchors", "parasol_anchors"]:
		if not spec.has(field):
			continue
		var anchors: Variant = spec[field]
		if not anchors is Array or anchors.size() != count:
			return null
		var points := PackedVector2Array()
		for point: Variant in anchors:
			if not _pair(point):
				return null
			points.append(Vector2(point[0], point[1]))
		clip.set(field, points)
	if not _read_sequence(spec.get("pattern"), count, clip.frame_size, load_pair, clip.textures):
		return null
	# Body and authored layers form a single clip. A half-written export
	# cannot leave yesterday's weapon over today's procedural silhouette.
	var layers: Dictionary = spec.get("weapon_layers", {})
	for id: String in layers:
		var layer := WeaponLayer.new()
		if id.strip_edges().is_empty() or not _read_sequence(layers[id], count, clip.frame_size, load_pair, layer.textures):
			return null
		layer.id = StringName(id)
		clip.weapon_layers.append(layer)
	return clip


func _read_sequence(pattern: Variant, count: int, size: Vector2i, load_pair: Callable, frames: Array[CanvasTexture]) -> bool:
	if not pattern is String or not _valid_pattern(pattern, count):
		return false
	for i: int in count:
		var path: String = directory.path_join(pattern.replace("{i}", str(i)))
		var normal_path: String = path.get_basename() + "_n.png"
		# Watch even the first missing file so completing an export activates it.
		_watched[path] = _stamp(path)
		_watched[normal_path] = _stamp(normal_path)
		var pair: CanvasTexture = _pairs.get(path)
		if pair == null:
			pair = load_pair.call(path, size)
		if pair == null or pair.get_size() != Vector2(size):
			return false
		_pairs[path] = pair
		frames.append(pair)
	return true


static func _valid_header(data: Variant) -> bool:
	if not data is Dictionary or data.get("schema_version") != SCHEMA_VERSION:
		return false
	if not data.get("actions") is Dictionary or not data.get("palette_encoded") is bool:
		return false
	var size: Variant = data.get("frame_size")
	var foot: Variant = data.get("foot_anchor")
	if not _pair(size) or not _positive_int(size[0]) or not _positive_int(size[1]) or not _pair(foot):
		return false
	return (
		foot[0] >= 0 and foot[0] <= size[0] and foot[1] >= 0 and foot[1] <= size[1]
		and _number(data.get("world_scale")) and data["world_scale"] > 0.0
	)


static func _valid_pattern(pattern: String, count: int) -> bool:
	if pattern.is_absolute_path() or ":" in pattern or "\\" in pattern or not pattern.ends_with(".png"):
		return false
	if ".." in pattern.split("/") or (count > 1 and not "{i}" in pattern):
		return false
	return true


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _positive_int(value: Variant) -> bool:
	return _number(value) and value >= 1 and value <= 2147483647 and value == floorf(value)


static func _pair(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _number(value[0]) and _number(value[1])
