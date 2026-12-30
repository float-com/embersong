extends Node

const PlayClock = preload("res://src/core/play_clock.gd")

const Combat = preload("res://src/core/combat_constants.gd")
const SLOW_USEC: int = int(Combat.PARRY_SLOW_DURATION * 1_000_000.0)
const BOSS_KILL_SLOW_DURATION: float = 0.50
const BOSS_KILL_SLOW_SCALE: float = 0.22

var _kill_frame: int = -1
var _freeze_until: int = 0
var _slow_from: int = 0
var _slow_until: int = 0
var _slow_scale: float = Combat.PARRY_SLOW_SCALE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100


func impact(kind: StringName, direction: Vector2 = Vector2.RIGHT, origin: Vector2 = Vector2.ZERO) -> void:
	var now: int = PlayClock.usec()
	var freeze: float
	var shake: float
	match kind:
		&"block":
			freeze = Combat.SHIELD_STOP
			shake = 1.8
		&"light":
			freeze = Combat.LIGHT_HITSTOP
			shake = Combat.LIGHT_SHAKE
		&"slab_break":
			freeze = 0.060
			shake = 4.8
		&"heavy":
			freeze = Combat.HEAVY_HITSTOP
			shake = Combat.HEAVY_SHAKE
		&"parry":
			freeze = Combat.PARRY_HITSTOP
			shake = Combat.HEAVY_SHAKE
			slow_motion(Combat.PARRY_SLOW_SCALE, Combat.PARRY_SLOW_DURATION, freeze)
			GameEvents.shockwave_requested.emit(origin, 1.0)
			if OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
				Input.vibrate_handheld(Combat.PARRY_VIBRATION_MS)
		&"boss_break":
			freeze = 0.135
			shake = 8.5
			slow_motion(0.24, 0.22, freeze)
			GameEvents.shockwave_requested.emit(origin, 1.55)
		&"boss_kill":
			freeze = 0.12
			shake = 10.5
			slow_motion(BOSS_KILL_SLOW_SCALE, BOSS_KILL_SLOW_DURATION, freeze)
			GameEvents.shockwave_requested.emit(origin, 1.85)
		&"ultimate":
			freeze = Combat.ULTIMATE_HITSTOP
			shake = Combat.ULTIMATE_SHAKE
			GameEvents.shockwave_requested.emit(origin, 1.45)
		_:
			return
	if _kill_frame == Engine.get_physics_frames():
		freeze += Combat.KILL_STOP
	_freeze_until = maxi(_freeze_until, now + roundi(freeze * 1_000_000.0))
	GameEvents.screen_shake.emit(direction.normalized(), shake)


func slow_motion(scale: float, duration: float, delay: float = 0.0) -> void:
	var now: int = PlayClock.usec()
	var start: int = now + roundi(maxf(delay, 0.0) * 1_000_000.0)
	var finish: int = start + roundi(maxf(duration, 0.0) * 1_000_000.0)
	var clamped_scale: float = clampf(scale, 0.05, 1.0)
	if _slow_until == 0 or now >= _slow_until:
		_slow_from = start
		_slow_until = finish
		_slow_scale = clamped_scale
	else:
		_slow_from = mini(_slow_from, start)
		_slow_until = maxi(_slow_until, finish)
		_slow_scale = minf(_slow_scale, clamped_scale)


func is_slow_motion() -> bool:
	if _slow_until == 0:
		return false
	var now: int = PlayClock.usec()
	return now >= _slow_from and now < _slow_until


func finisher() -> void:
	# Damage callbacks can precede or follow impact(). Count a multi-kill
	# as one accent on that swing, including kills by poison or a hazard.
	var frame: int = Engine.get_physics_frames()
	if frame != _kill_frame:
		_kill_frame = frame
		_freeze_until = maxi(_freeze_until,PlayClock.usec()) + roundi(Combat.KILL_STOP * 1e6)


func frozen() -> bool:
	return PlayClock.usec() < _freeze_until


func clear() -> void:
	_kill_frame = -1
	_freeze_until = 0
	_slow_from = 0
	_slow_until = 0
	_slow_scale = Combat.PARRY_SLOW_SCALE
	Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	if _slow_until == 0:
		if not is_equal_approx(Engine.time_scale, 1.0):
			Engine.time_scale = 1.0
		return
	var now: int = PlayClock.usec()
	if now >= _slow_until:
		_slow_from = 0
		_slow_until = 0
		_slow_scale = Combat.PARRY_SLOW_SCALE
		Engine.time_scale = 1.0
	elif now >= _slow_from:
		Engine.time_scale = _slow_scale


func _exit_tree() -> void:
	clear()
