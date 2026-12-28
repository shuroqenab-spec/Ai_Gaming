extends Node
## Sfx.gd (autoload) - every sound is synthesized at startup, so the project ships with zero audio files.

const RATE := 22050
const MUSIC_RATE := 11025

var sounds := {}
var pool: Array[AudioStreamPlayer] = []
var music_player: AudioStreamPlayer


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	sounds["click"] = _stream(_tone(880, 880, 0.05, 0.35, "square", 6.0), RATE)
	sounds["break"] = _stream(_tone(300, 100, 0.14, 0.7, "noise", 7.0), RATE)
	sounds["place"] = _stream(_tone(200, 90, 0.11, 0.8, "sine", 5.0) + _tone(120, 80, 0.05, 0.3, "noise", 9.0), RATE)
	sounds["jump"] = _stream(_tone(300, 620, 0.13, 0.35, "sine", 3.0), RATE)
	sounds["hurt"] = _stream(_tone(260, 70, 0.28, 0.5, "square", 3.5), RATE)
	sounds["tick"] = _stream(_tone(160, 120, 0.04, 0.3, "noise", 8.0), RATE)
	sounds["craft"] = _stream(_tone(520, 520, 0.09, 0.4, "sine", 3.0) + _tone(780, 780, 0.16, 0.4, "sine", 3.0), RATE)
	sounds["death"] = _stream(_tone(330, 60, 0.7, 0.5, "square", 2.0), RATE)
	sounds["msg"] = _stream(_tone(660, 990, 0.08, 0.25, "sine", 4.0), RATE)
	sounds["error"] = _stream(_tone(150, 130, 0.14, 0.4, "square", 4.0), RATE)
	_load_ashlar_sounds()
	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	apply_volumes()


func _load_ashlar_sounds() -> void:
	## Role 1 recorded sounds (assets/sounds) replace the synthesized versions when they load.
	## Anything that fails to load simply keeps its synthesized sound.
	var map := {
		"break": "MineSound", "place": "PlaceSound", "jump": "JumpSound",
		"land": "LandSound", "step": "FootstepSound",
	}
	for key in map:
		var path := "res://assets/sounds/%s.ogg" % map[key]
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				sounds[key] = stream


func apply_volumes() -> void:
	var m := float(Save.get_s("master"))
	for p in pool:
		p.volume_db = linear_to_db(maxf(m * float(Save.get_s("sfx")), 0.0001))
	if music_player:
		music_player.volume_db = linear_to_db(maxf(m * float(Save.get_s("music")) * 0.6, 0.0001))


func play(sound: String, vary := true) -> void:
	if not sounds.has(sound) or DisplayServer.get_name() == "headless":
		return
	for p in pool:
		if not p.playing:
			p.stream = sounds[sound]
			p.pitch_scale = randf_range(0.92, 1.08) if vary else 1.0
			p.play()
			return


func start_music() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if music_player.stream == null:
		music_player.stream = _make_music()
	if not music_player.playing:
		music_player.play()


func stop_music() -> void:
	music_player.stop()


# ---- synthesis -----------------------------------------------------------------
func _tone(f0: float, f1: float, dur: float, vol: float, kind: String, decay: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += lerpf(f0, f1, t) / RATE
		var v := 0.0
		match kind:
			"sine":
				v = sin(phase * TAU)
			"square":
				v = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
				v *= 0.6
			_:
				v = randf_range(-1.0, 1.0)
		out[i] = v * vol * exp(-t * decay) * minf(1.0, float(i) / 40.0)
	return out


func _stream(samples: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = bytes
	return s


func _make_music() -> AudioStreamWAV:
	# Slow ambient arpeggio in A minor pentatonic over 4 chords. 16 notes x 0.75 s.
	var roots := [220.0, 174.61, 196.0, 164.81]      # A3, F3, G3, E3
	var ratios := [1.0, 1.5, 2.0, 2.25, 3.0, 2.25, 2.0, 1.5]
	var step := 0.75
	var total := int(step * 32 * MUSIC_RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)
	for ni in 32:
		var f: float = roots[(ni / 8) % 4] * ratios[ni % 8] * 0.5
		var start := int(ni * step * MUSIC_RATE)
		var nlen := int(step * 1.6 * MUSIC_RATE)
		for i in nlen:
			var idx := start + i
			if idx >= total:
				idx -= total
			var t := float(i) / MUSIC_RATE
			var env := exp(-t * 2.2) * minf(1.0, t * 40.0)
			buf[idx] += (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t)) * env * 0.22
	var s := _stream(buf, MUSIC_RATE)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = total
	return s
