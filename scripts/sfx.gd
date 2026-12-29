extends Node
## Lightweight procedural sound effects (no external audio assets required).

const MIX_RATE := 22050

var muted := false
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _clips: Dictionary = {}


func _ready() -> void:
	if AudioServer.get_driver_name() == "Dummy":
		return
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	_clips["msg"] = _make_tones([[880.0, 0.07], [1174.66, 0.11]], 0.85)
	_clips["alert"] = _make_tones([[660.0, 0.06], [493.88, 0.08], [660.0, 0.09]], 0.9)
	_clips["shutter"] = _make_noise_burst(0.055)
	_clips["success"] = _make_tones([[523.25, 0.07], [659.25, 0.07], [783.99, 0.14]], 0.8)
	_clips["hold"] = _make_tones([[440.0, 0.05], [554.37, 0.06]], 0.6)
	_clips["release"] = _make_tones([[440.0, 0.05], [329.63, 0.07]], 0.6)
	_clips["court"] = _make_tones([[293.66, 0.09], [440.0, 0.12], [587.33, 0.18]], 0.95)
	_clips["heartbeat"] = _make_tones([[82.0, 0.13], [0.0, 0.05], [67.0, 0.18]], 0.45)
	_clips["fail"] = _make_tones([[349.23, 0.10], [293.66, 0.12], [220.0, 0.20]], 0.9)


func play(kind: String) -> void:
	if muted or _players.is_empty() or not _clips.has(kind):
		return
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = _clips[kind]
	player.play()


func toggle_mute() -> bool:
	muted = not muted
	return muted


func _make_tones(notes: Array, amplitude: float) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	var total_samples := 0
	for note in notes:
		total_samples += int(float(note[1]) * MIX_RATE)
	pcm.resize(total_samples * 2)
	var cursor := 0
	for note in notes:
		var freq: float = float(note[0])
		var count: int = int(float(note[1]) * MIX_RATE)
		for i in count:
			var t: float = float(i) / float(MIX_RATE)
			var progress: float = float(i) / float(maxi(1, count))
			var env: float = sin(minf(1.0, progress * 8.0) * PI * 0.5) * pow(1.0 - progress, 0.65)
			var sample: float = (sin(TAU * freq * t) * 0.75 + sin(TAU * freq * 2.0 * t) * 0.25) * env * amplitude
			pcm.encode_s16(cursor * 2, clampi(int(sample * 24000.0), -32767, 32767))
			cursor += 1
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.data = pcm
	return wav


func _make_noise_burst(seconds: float) -> AudioStreamWAV:
	var count := int(seconds * MIX_RATE)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	for i in count:
		var env := pow(1.0 - float(i) / float(maxi(1, count)), 2.2)
		var sample := rng.randf_range(-1.0, 1.0) * env * 0.7
		pcm.encode_s16(i * 2, clampi(int(sample * 22000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.data = pcm
	return wav
