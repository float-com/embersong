extends Node

const PlayClock = preload("res://src/core/play_clock.gd")

const RATE: int = 24_000
# Fundamental, metal resonance (Hz), impact gain, ring gain.
const IMPACTS: Dictionary[StringName, Vector4] = {
	&"heavy": Vector4(54, 1580, 0.92, 0.59),
	&"critical": Vector4(62, 2160, 0.88, 0.78),
	&"parry": Vector4(71, 2620, 0.74, 0.91),
	&"boss_break": Vector4(47, 1730, 1.04, 0.88),
	&"boss_kill": Vector4(39, 1270, 1.13, 0.77),
	&"ultimate": Vector4(48, 1480, 0.98, 0.72),
	&"cleave": Vector4(51, 1890, 0.93, 0.76),
	&"slab_break": Vector4(40, 1510, 1.04, 1.05),
}
const CUES: Array[StringName] = [
	&"swing", &"light", &"heavy", &"critical", &"parry", &"dash", &"wall",
	&"ultimate", &"outfit", &"achievement", &"skill", &"fire"
]
const DURATIONS: PackedFloat32Array = [
	0.19, 0.15, 0.23, 0.34, 0.53, 0.33, 0.23, 0.79, 0.43, 0.61, 0.48, 0.28
]

const DUNGEON_CUES: Dictionary[StringName, float] = {
	&"sting": 0.13, &"twin": 0.14, &"flutter": 0.26, &"reap": 0.41,
	&"needle": 0.17, &"slice": 0.15, &"petal_hit": 0.20, &"cleave": 0.38,
	&"bomb": 0.37, &"seal": 0.38, &"loot": 0.44, &"gate": 0.53,
	&"clang": 0.29, &"chime": 0.20, &"streak": 0.69, &"screech": 0.29,
	&"draw_bow": 0.50, &"arrow": 0.22, &"rupture": 0.35, &"eruption": 0.58,
	&"step_stone": 0.075, &"step_wood": 0.085, &"chain": 0.12, &"chain_slide": 0.16,
	&"slab_break": 0.44, &"oil_ignite": 0.38, &"frost_shatter": 0.34,
	&"scroll": 0.56, &"reforge": 0.46,
	&"boss_iai": 0.24, &"boss_red": 0.46, &"boss_phase2": 0.85,
	&"boss_teleport": 0.28, &"boss_pillar": 0.52, &"boss_break": 0.62,
	&"boss_kill": 0.96, &"hub_forge": 0.52, &"hub_wardrobe": 0.38,
	&"plum_draw": 0.16
}
signal ui_cue(cue: StringName)

const UI_CUES: Dictionary[StringName,float] = {
	&"ui_hover": 0.075, &"ui_confirm": 0.19, &"ui_cancel": 0.14, &"ui_slot": 0.16
}
var _coins: Array[AudioStreamPlayer] = []
var _last_take: int = -1000000
var _step: int = 0
var _voices: Dictionary[StringName, AudioStreamPlayer] = {}

const BGM_IDS: Array[StringName] = [&"title_hub", &"wuwang", &"boss_p1", &"boss_p2"]
const DUCK_GAIN: float = 0.50118723 # -6 dB
var _bgm_players: Dictionary[StringName, AudioStreamPlayer] = {}
var _bgm_power: Dictionary[StringName, float] = {}
var _bgm_track: StringName = &""
var _fade_remaining: float = 0.0
var _duck_requested: bool = false
var _duck_gain: float = 1.0


func _ready() -> void:
	set_process(false)
	if DisplayServer.get_name() == "headless":
		return
	process_mode = PROCESS_MODE_ALWAYS
	var cues: Array[StringName] = CUES + DUNGEON_CUES.keys() + UI_CUES.keys()
	for index: int in cues.size():
		var cue: StringName = cues[index]
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.process_mode = PROCESS_MODE_ALWAYS if UI_CUES.has(cue) else PROCESS_MODE_PAUSABLE
		voice.name = String(cue).capitalize()
		voice.max_polyphony = 4
		voice.volume_db = -7.0
		voice.stream = _external(cue)
		if voice.stream == null:
			var duration: float = DURATIONS[index] if index < CUES.size() else UI_CUES.get(cue,DUNGEON_CUES.get(cue))
			voice.stream = _synthesize(cue, duration, index)
		add_child(voice)
		_voices[cue] = voice
	for i: int in 8:
		var coin := AudioStreamPlayer.new()
		coin.process_mode = PROCESS_MODE_PAUSABLE
		coin.stream = _voices[&"chime"].stream
		coin.volume_db = -11.0
		coin.pitch_scale = 0.8 * pow(2.0,i/8.0)
		add_child(coin)
		_coins.append(coin)
	GameEvents.achievement_unlocked.connect(_on_achievement)
	SettingsManager.settings_changed.connect(_apply_volumes)
	_apply_volumes()


func _apply_volumes() -> void:
	# Master AudioServer bus handles master_volume; player voices apply ONLY sfx_player_gain()
	# so master=0.5, sfx=1.0 produces true 0.50 linear output instead of 0.25!
	var gain: float = SettingsManager.sfx_player_gain()
	var db_voice: float = -80.0 if gain <= 0.001 else (-7.0 + linear_to_db(gain))
	var db_coin: float = -80.0 if gain <= 0.001 else (-11.0 + linear_to_db(gain))
	for voice: AudioStreamPlayer in _voices.values():
		voice.volume_db = db_voice
	for coin: AudioStreamPlayer in _coins:
		coin.volume_db = db_coin
	_apply_music_gain()


func _load_bgm(id: StringName) -> AudioStreamOggVorbis:
	if id not in BGM_IDS:
		return null
	var path: String = "res://assets/audio/bgm_%s.ogg" % id
	var stream: AudioStreamOggVorbis
	# A source checkout may still have .import sidecars from a cleared editor
	# cache. Exports, in turn, may contain only the imported Vorbis resource.
	if FileAccess.file_exists(path):
		stream = AudioStreamOggVorbis.load_from_file(path)
	elif ResourceLoader.exists(path, "AudioStream"):
		stream = ResourceLoader.load(path, "AudioStream") as AudioStreamOggVorbis
	if stream != null:
		stream.loop = true
		stream.loop_offset = 0.0
	return stream


func play_bgm(track_id: StringName, fade_sec: float = 0.5) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var id := StringName(String(track_id).trim_prefix("bgm_"))
	if id == _bgm_track or id not in BGM_IDS:
		return
	# Retain a stream per visited area. Reversing an unfinished transition can
	# reuse its current playback position and gain without cutting a tail.
	if not _bgm_players.has(id):
		var stream := _load_bgm(id)
		if stream == null:
			return
		var player := AudioStreamPlayer.new()
		player.name = "BGM_" + String(id)
		player.stream = stream
		player.volume_linear = 0.0
		add_child(player)
		_bgm_players[id] = player
		_bgm_power[id] = 0.0
	_bgm_track = id
	_fade_remaining = maxf(0.0, fade_sec)
	if not _bgm_players[id].playing:
		_bgm_players[id].play()
	if _fade_remaining == 0.0:
		_crossfade(1.0)
		_apply_music_gain()
	set_process(true)


func stop_bgm() -> void:
	if _bgm_track.is_empty():
		return
	_bgm_track = &""
	_fade_remaining = 0.36


func set_bgm_ducked(ducked: bool) -> void:
	_duck_requested = ducked


func _process(delta: float) -> void:
	# Music runs on real audio time even during hitstop. All modal panels use
	# SceneTree.paused, including nested settings opened from the pause menu.
	var elapsed: float = delta / maxf(Engine.time_scale, 0.0001)
	var target: float = DUCK_GAIN if _duck_requested or get_tree().paused else 1.0
	if _fade_remaining <= 0.0 and _duck_gain == target:
		return
	_duck_gain = move_toward(_duck_gain, target, elapsed * (2.8 if target < _duck_gain else 1.6))
	if _fade_remaining > 0.0:
		_crossfade(minf(1.0, elapsed / _fade_remaining))
		_fade_remaining = maxf(0.0, _fade_remaining - elapsed)
	_apply_music_gain()
	if _bgm_track.is_empty() and _fade_remaining <= 0.0:
		set_process(false)


func _crossfade(weight: float) -> void:
	for id: StringName in _bgm_players:
		var goal: float = 1.0 if id == _bgm_track else 0.0
		_bgm_power[id] = lerpf(_bgm_power[id], goal, weight)
		if weight >= 1.0 and goal == 0.0:
			_bgm_players[id].stop()


func _apply_music_gain() -> void:
	var gain: float = SettingsManager.bgm_player_gain() * _duck_gain
	for id: StringName in _bgm_players:
		_bgm_players[id].volume_linear = sqrt(_bgm_power[id]) * gain


func pickup() -> void:
	if SettingsManager.effective_sfx_gain() <= 0.001:
		return
	var now: int = PlayClock.usec()
	_step = mini(7,_step + 1) if now - _last_take <= 360000 else 0
	_last_take = now
	if not _coins.is_empty():
		_coins[_step].play()


func play(cue: StringName) -> void:
	if SettingsManager.effective_sfx_gain() <= 0.001:
		return
	if UI_CUES.has(cue):
		ui_cue.emit(cue)
	var voice: AudioStreamPlayer = _voices.get(cue)
	if voice != null:
		voice.play()


func _on_achievement(_id: StringName) -> void:
	play(&"achievement")


func _external(cue: StringName, directory: String = "res://assets/audio") -> AudioStream:
	for extension: String in ["wav", "ogg", "mp3"]:
		var path: String = directory.path_join("%s.%s" % [cue, extension])
		if ResourceLoader.exists(path, "AudioStream"):
			return ResourceLoader.load(path, "AudioStream") as AudioStream
		# Play-Game.cmd can launch a fresh checkout before the editor has imported it.
		if FileAccess.file_exists(path):
			match extension:
				"wav": return AudioStreamWAV.load_from_file(path)
				"ogg": return AudioStreamOggVorbis.load_from_file(path)
				"mp3": return AudioStreamMP3.load_from_file(path)
	return null


func _synthesize(cue: StringName, duration: float, seed_offset: int) -> AudioStreamWAV:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 19229 + seed_offset
	var sample_count: int = roundi(duration * RATE)
	var data: PackedByteArray = PackedByteArray()
	data.resize(sample_count * 2)
	var noise_lp: float = 0.0
	var impact: Vector4 = IMPACTS.get(cue, Vector4.ZERO)
	for index: int in sample_count:
		var t: float = float(index) / RATE
		var x: float = t / duration
		var noise: float = rng.randf_range(-1.0, 1.0)
		noise_lp = lerpf(noise_lp, noise, 0.17)
		var sample: float = _layers(cue, t, x, noise - noise_lp, noise_lp)
		if impact.x > 0.0:
			sample += _impact_layer(impact, t, noise - noise_lp)
		var edge: float = minf(t / 0.003, 1.0) * smoothstep(1.0, 0.81, x)
		data.encode_s16(index * 2, roundi(tanh(sample) * edge * 31_000.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav


func _impact_layer(profile: Vector4, t: float, noise: float) -> float:
	# The sub drops into place after the blade transient. The third and fifth
	# harmonics carry its pitch on small speakers that roll off below 150 Hz.
	var phase: float = TAU * (profile.x * t + 1.36 * (1.0 - exp(-t * 76.0)))
	var body: float = sin(phase) + (sin(phase * 3.0) * 0.39 + sin(phase * 5.0) * 0.24) * exp(-t * 17.0)
	var edge: float = _bell(t, profile.y, 0.042) + _tone(t, profile.y * 1.63, 0.019) * 0.52
	return profile.z * body * exp(-t * 11.0) + profile.w * (edge + noise * exp(-t * 114.0) * 0.59)


func _layers(cue: StringName, t: float, x: float, noise: float, soft: float) -> float:
	match cue:
		&"ui_hover":
			return _tone(t,794,0.014)*0.26 + _tone(t,1630,0.009)*0.13 + soft*exp(-68*t)*0.23
		&"ui_confirm":
			return _bell(t,986,0.068)*0.61 + _tone(t,470,0.025)*0.28 + _bell(t-0.018,2048,0.034)*0.19
		&"ui_cancel":
			return _sweep(t,312,267,0.041)*0.26 + (soft*0.53+noise*0.055)*sin(PI*x)*exp(-11.0*t)
		&"ui_slot":
			return _tone(t,525,0.027)*0.35 + _bell(t-0.032,1324,0.041)*0.39 + soft*exp(-47*t)*0.3
		&"step_stone":
			return (_tone(t, 215.0, 0.016) * 0.26 + noise * exp(-85.0 * t) * 0.34 + soft * exp(-42.0 * t) * 0.22) * 0.72
		&"step_wood":
			return (_tone(t, 142.0, 0.026) * 0.36 + _tone(t, 294.0, 0.018) * 0.18 + soft * exp(-34.0 * t) * 0.32) * 0.78
		&"chain_slide":
			var rasp := .45 + .55 * pow(absf(sin(PI * 26.0 * t)),3.0)
			return (noise*.30 + soft*.32 + _sweep(t,2400,1270,.088)*.17) * rasp * sin(PI*x) + _bell(t-.044,1860,.039)*.24
		&"chain":
			return (_bell(t, 1680.0, 0.042) * 0.34 + _bell(t - 0.028, 2410.0, 0.036) * 0.24 + noise * exp(-72.0 * t) * 0.28) * 0.78
		&"slab_break":
			return _sweep(t, 44.0, 118.0, 0.14) * 0.88 + soft * exp(-10.5 * t) * 0.92 + noise * exp(-18.0 * t) * 0.68 + _tone(t - 0.06, 98.0, 0.09) * 0.34
		&"oil_ignite":
			return _sweep(t, 76.0, 295.0, 0.13) * 0.74 + soft * exp(-7.5 * t) * 1.05 + noise * exp(-14.0 * t) * 0.45
		&"frost_shatter":
			return _bell(t, 1980.0, 0.11) * 0.68 + _bell(t - 0.032, 3120.0, 0.095) * 0.48 + _bell(t - 0.068, 2560.0, 0.08) * 0.34 + noise * exp(-52.0 * t) * 0.42
		&"scroll":
			return _bell(t, 587.3, 0.24) * 0.48 + _bell(t - 0.08, 880.0, 0.22) * 0.46 + _bell(t - 0.16, 1174.7, 0.26) * 0.52
		&"reforge":
			return _bell(t, 920.0, 0.21) * 0.76 + _bell(t, 2145.0, 0.15) * 0.44 + soft * exp(-11.0 * t) * 0.42 + noise * exp(-28.0 * t) * 0.36
		&"boss_iai":
			return _bell(t, 1980.0, 0.11) * 0.78 + _tone(t, 3420.0, 0.055) * 0.46 + noise * exp(-55.0 * t) * 0.42
		&"boss_red":
			return _sweep(t, 42.0, 74.0, 0.24) * 0.92 + soft * exp(-6.5 * t) * 0.88 + _tone(t, 96.0, 0.19) * 0.44
		&"boss_phase2":
			return _sweep(t, 36.0, 128.0, 0.36) * 0.95 + soft * exp(-4.2 * t) * 1.05 + _bell(t - 0.14, 540.0, 0.34) * 0.52 + noise * exp(-9.0 * t) * 0.55
		&"boss_teleport":
			return _bell(t, 1460.0, 0.13) * 0.58 + _sweep(t, 420.0, 1180.0, 0.08) * 0.52 + noise * exp(-38.0 * t) * 0.36
		&"boss_pillar":
			return _sweep(t, 52.0, 210.0, 0.18) * 0.84 + soft * exp(-6.8 * t) * 1.0 + noise * exp(-13.0 * t) * 0.52
		&"boss_break":
			return _bell(t, 1240.0, 0.28) * 0.88 + _bell(t - 0.06, 1860.0, 0.24) * 0.62 + _sweep(t, 64.0, 195.0, 0.15) * 0.74
		&"boss_kill":
			return _sweep(t, 38.0, 92.0, 0.42) * 0.96 + _bell(t - 0.08, 784.0, 0.36) * 0.62 + _bell(t - 0.22, 1174.0, 0.40) * 0.68 + soft * exp(-3.5 * t) * 0.90
		&"hub_forge":
			return _bell(t, 680.0, 0.22) * 0.64 + _bell(t - 0.07, 1020.0, 0.22) * 0.56 + _bell(t - 0.15, 1530.0, 0.24) * 0.50
		&"hub_wardrobe":
			return _bell(t, 740.0, 0.16) * 0.48 + _bell(t - 0.09, 1110.0, 0.18) * 0.52
		&"clang":
			return _bell(t,870,0.107) + _bell(t,2063,0.092)*0.63 + noise*exp(-68.0*t)*0.78
		&"chime":
			return _bell(t,1170,0.080)*0.78 + _tone(t,2350,0.032)*0.19
		&"streak":
			return _bell(t,1457,0.26)*0.78 + _bell(t-0.042,2184,0.22)*0.46
		&"screech":
			return (sin(TAU*(1250*t-750*t*t)+sin(65*t)*3.2)*0.21 + noise*0.17) * pow(sin(PI*x),2)
		&"plum_draw":
			# A short rising string creak and a dry nock click before release.
			var strain := sin(TAU*(215*t+1100*t*t) + .16*sin(TAU*49*t))
			var pull := (.38*strain + .21*soft + .14*noise)*sin(PI*x)
			return pull + (.53*noise + .34*_tone(t,970,.024))*exp(-94*t)
		&"draw_bow":
			return (soft*0.42 + _tone(t,262+73*x,0.4)*0.18) * sin(PI*x)
		&"arrow":
			return _sweep(t,348,620,0.053)*0.38 + noise*exp(-17*t)*0.62
		&"rupture":
			return _sweep(t,62,296,0.108)*0.78 + noise*exp(-26*t)*0.84 + _bell(t,794,0.076)*0.34
		&"eruption":
			return _sweep(t,57,74,0.18)*0.67 + soft*exp(-8.0*t)*0.96 + noise*exp(-13*t)*0.38
		&"sting":
			return (soft * 0.74 + noise * 0.32 + sin(t * TAU * (580.0 - 320.0 * x)) * 0.09) * sin(PI * x)
		&"twin":
			var cuts: float = pow(sin(2.0 * PI * x), 4.0)
			return noise * cuts * 0.51 + _bell(t, 1850.0, 0.046) * 0.24
		&"flutter":
			return noise * 0.38 * sin(PI * x) * pow(sin(PI * 4 * x), 2) + _bell(t, 1190.0, 0.08) * 0.27
		&"reap":
			return (soft * 0.87 + sin(t * TAU * (152.0 - x * 52.0)) * 0.21) * sin(PI * x) + _bell(t, 384, 0.13) * 0.27
		&"needle":
			return noise * 0.5 * exp(-45 * t) + _sweep(t, 191, 380, 0.038) * 0.65
		&"slice":
			return _tone(t, 148, 0.037) * 0.51 + _bell(t, 1391, 0.058) * 0.29 + noise * exp(-29 * t) * 0.66
		&"petal_hit":
			return _bell(t, 989, 0.089) * 0.40 + soft * exp(-18 * t) * 0.63
		&"cleave":
			return _sweep(t, 53, 184, 0.13) * 0.80 + noise * exp(-23 * t) * 0.63 + _bell(t, 485, 0.21) * 0.46
		&"bomb":
			return _sweep(t, 48, 170, 0.12) + soft * exp(-9.0 * t) * 1.1
		&"seal":
			return _sweep(t, 98, 450, 0.14) * 0.81 + _bell(t, 698, 0.23) * 0.46 + noise * exp(-19.0 * t) * 0.54
		&"loot":
			return _bell(t, 1010, 0.19) * 0.48 + _bell(t - 0.043, 1534, 0.15) * 0.36
		&"gate":
			return _sweep(t, 72, 92, 0.20) * 0.6 + soft * sin(PI * x) * 0.7 + _bell(t - 0.12, 565, 0.14) * 0.34
		&"swing":
			return (noise * 0.40 + soft * 0.56 + _tone(t, 145.0, 0.04) * 0.12) * sin(PI * x)
		&"light":
			return _sweep(t, 127.0, 220.0, 0.045) * 0.56 + noise * exp(-56.0 * t) * 0.41
		&"heavy":
			return _sweep(t, 82.0, 125.0, 0.077) * 0.79 + soft * exp(-16.0 * t) * 0.71 + _tone(t, 232.0, 0.024) * 0.24
		&"critical":
			return _sweep(t, 104.0, 245.0, 0.07) * 0.70 + _bell(t, 790.0, 0.17) * 0.60 + noise * exp(-35.0 * t) * 0.34
		&"parry":
			return _bell(t, 1330.0, 0.19) * 0.87 + _tone(t, 2921.0, 0.081) * 0.29 + noise * exp(-93.0 * t) * 0.35
		&"dash":
			return _bell(t, 830.0, 0.082) * 0.34 + _bell(t - 0.058, 1260.0, 0.097) * 0.34 + soft * sin(PI * x) * 0.56
		&"wall":
			return _sweep(t, 56.0, 104.0, 0.10) * 0.9 + soft * exp(-16.0 * t) * 0.69 + noise * exp(-76.0 * t) * 0.16
		&"ultimate":
			return _sweep(t, 48.0, 80.0, 0.29) * 0.86 + _sweep(t, 89.0, 292.0, 0.21) * 0.46 + soft * exp(-4.0 * t) * 0.82
		&"outfit":
			return _bell(t, 620.0, 0.13) * 0.40 + _bell(t - 0.11, 930.0, 0.14) * 0.51
		&"achievement":
			return _bell(t, 523.0, 0.14) * 0.39 + _bell(t - 0.10, 659.0, 0.16) * 0.40 + _bell(t - 0.19, 1046.0, 0.14) * 0.49
		&"skill":
			return _sweep(t, 119.0, 230.0, 0.12) * 0.68 + soft * sin(PI * x) * 0.77 + noise * exp(-11.0 * t) * 0.26
		_:
			return _sweep(t, 158.0, 410.0, 0.08) * 0.54 + soft * exp(-10.0 * t) * 0.71


func _tone(t: float, frequency: float, decay: float) -> float:
	return sin(t * TAU * frequency) * exp(-t / decay)


func _sweep(t: float, base: float, bend: float, decay: float) -> float:
	return sin(TAU * (base * t + bend * 0.018 * (1.0 - exp(-t / 0.018)))) * exp(-t / decay)


func _bell(t: float, frequency: float, decay: float) -> float:
	if t < 0.0:
		return 0.0
	return 0.66 * _tone(t, frequency, decay) + 0.25 * _tone(t, frequency * 2.41, decay * 0.45) + 0.09 * _tone(t, frequency * 3.77, decay * 0.26)
