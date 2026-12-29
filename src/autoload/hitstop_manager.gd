extends Node

const Combat = preload("res://src/core/combat_constants.gd")
const SLOW_USEC: int = int(Combat.PARRY_SLOW_DURATION * 1_000_000.0)

var _freeze_until: int = 0
var _slow_from: int = 0
var _slow_until: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100


func impact(kind: StringName, direction: Vector2 = Vector2.RIGHT, origin: Vector2 = Vector2.ZERO) -> void:
	var now: int = Time.get_ticks_usec()
	var freeze: float
	var shake: float
	match kind:
		&"light":
			freeze = Combat.LIGHT_HITSTOP
			shake = Combat.LIGHT_SHAKE
		&"heavy":
			freeze = Combat.HEAVY_HITSTOP
			shake = Combat.HEAVY_SHAKE
		&"parry":
			freeze = Combat.PARRY_HITSTOP
			shake = Combat.HEAVY_SHAKE
			_slow_from = now + roundi(freeze * 1_000_000.0)
			_slow_until = _slow_from + SLOW_USEC
			GameEvents.shockwave_requested.emit(origin, 1.0)
			if OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
				Input.vibrate_handheld(Combat.PARRY_VIBRATION_MS)
		&"ultimate":
			freeze = Combat.ULTIMATE_HITSTOP
			shake = Combat.ULTIMATE_SHAKE
			GameEvents.shockwave_requested.emit(origin, 1.45)
		_:
			return
	_freeze_until = maxi(_freeze_until, now + roundi(freeze * 1_000_000.0))
	GameEvents.screen_shake.emit(direction.normalized(), shake)


func frozen() -> bool:
	return Time.get_ticks_usec() < _freeze_until


func clear() -> void:
	_freeze_until = 0
	_slow_from = 0
	_slow_until = 0
	Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	if _slow_until == 0:
		return
	var now: int = Time.get_ticks_usec()
	if now >= _slow_until:
		_slow_from = 0
		_slow_until = 0
		Engine.time_scale = 1.0
	elif now >= _slow_from:
		Engine.time_scale = Combat.PARRY_SLOW_SCALE


func _exit_tree() -> void:
	clear()
