extends Node

const RATE: int = 24_000
const CUES: Array[StringName] = [
	&"swing", &"light", &"heavy", &"critical", &"parry", &"dash", &"wall",
	&"ultimate", &"outfit", &"achievement", &"skill", &"fire"
]
const DURATIONS: PackedFloat32Array = [
	0.19, 0.15, 0.23, 0.34, 0.53, 0.33, 0.23, 0.79, 0.43, 0.61, 0.48, 0.28
]

var _voices: Dictionary[StringName, AudioStreamPlayer] = {}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for index: int in CUES.size():
		var cue: StringName = CUES[index]
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.name = String(cue).capitalize()
		voice.max_polyphony = 4
		voice.volume_db = -7.0
		voice.stream = _external(cue)
		if voice.stream == null:
			voice.stream = _synthesize(cue, DURATIONS[index], index)
		add_child(voice)
		_voices[cue] = voice
	GameEvents.achievement_unlocked.connect(_on_achievement)


func play(cue: StringName) -> void:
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
	for index: int in sample_count:
		var t: float = float(index) / RATE
		var x: float = t / duration
		var noise: float = rng.randf_range(-1.0, 1.0)
		noise_lp = lerpf(noise_lp, noise, 0.17)
		var sample: float = _layers(cue, t, x, noise - noise_lp, noise_lp)
		var edge: float = minf(t / 0.003, 1.0) * smoothstep(1.0, 0.81, x)
		data.encode_s16(index * 2, roundi(tanh(sample) * edge * 31_000.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav


func _layers(cue: StringName, t: float, x: float, noise: float, soft: float) -> float:
	match cue:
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
