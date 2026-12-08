## Autoload "Sound": synthesized sound effects and a simple procedural music loop (no audio files needed).
extends Node

const RATE := 22050
var enabled_sfx := true
var music_on := true
var _cache := {}
var _players: Array = []
var _music: AudioStreamPlayer
var _mood := ""


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -16
	add_child(_music)


func play(k: String) -> void:
	if not enabled_sfx:
		return
	if not _cache.has(k):
		_cache[k] = _make(k)
	var s: AudioStreamWAV = _cache[k]
	if s == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = s
			p.play()
			return


func set_music_on(on: bool) -> void:
	music_on = on
	if not on:
		_music.stop()
	elif _mood != "":
		var m := _mood
		_mood = ""
		mood(m)


func mood(m: String) -> void:
	if m == _mood:
		return
	_mood = m
	if not music_on:
		return
	if not _cache.has("song_" + m):
		_cache["song_" + m] = _song(m)
	_music.stop()
	_music.stream = _cache["song_" + m]
	_music.play()


# ---- synthesis ----
func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var n := samples.size()
	var data := PackedByteArray()
	# extra silent frames after the sound: the mixer's resampler reads a few frames past the end,
	# and without padding that read crashed the audio thread on Android
	data.resize((n + 512) * 2)
	data.fill(0)
	for i in n:
		data.encode_s16(i * 2, int(clampf(samples[i], -1, 1) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w


## Adds a tone into buf. kind: sine, square, saw, tri, noise. Frequency slides from f to f2.
func _tone(buf: PackedFloat32Array, t0: float, dur: float, f: float, f2: float, vol: float, kind := "sine") -> void:
	var a := int(t0 * RATE)
	var n := int(dur * RATE)
	if buf.size() < a + n:
		buf.resize(a + n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		var fr := lerpf(f, f2, t)
		ph += fr / RATE
		var x := 0.0
		match kind:
			"sine":
				x = sin(TAU * ph)
			"square":
				x = 1.0 if fmod(ph, 1.0) < .5 else -1.0
			"saw":
				x = fmod(ph, 1.0) * 2 - 1
			"tri":
				x = absf(fmod(ph, 1.0) * 4 - 2) - 1
			"noise":
				x = randf() * 2 - 1
		var env := minf(1.0, i / (RATE * .005)) * pow(1.0 - t, 1.6)
		buf[a + i] += x * env * vol


func _make(k: String) -> AudioStreamWAV:
	var b := PackedFloat32Array()
	match k:
		"click":
			_tone(b, 0, .05, 900, 700, .25, "tri")
		"card":
			_tone(b, 0, .12, 500, 900, .25, "tri")
		"swing":
			_tone(b, 0, .15, 300, 1200, .2, "noise")
		"hit":
			_tone(b, 0, .12, 180, 60, .6, "square")
			_tone(b, 0, .1, 2000, 400, .3, "noise")
		"hurt":
			_tone(b, 0, .2, 220, 90, .5, "saw")
		"block":
			_tone(b, 0, .12, 1400, 1100, .3, "tri")
		"shield":
			_tone(b, 0, .18, 600, 1000, .3, "sine")
		"heal":
			_tone(b, 0, .12, 660, 660, .3)
			_tone(b, .1, .2, 990, 990, .3)
		"status":
			_tone(b, 0, .15, 400, 300, .25, "tri")
		"ko":
			_tone(b, 0, .4, 300, 60, .5, "saw")
		"turn":
			_tone(b, 0, .1, 520, 520, .25)
			_tone(b, .09, .14, 780, 780, .25)
		"step":
			_tone(b, 0, .08, 200, 140, .3, "tri")
		"charm", "up":
			for i in 4:
				_tone(b, i * .07, .18, 660 * pow(1.26, i), 660 * pow(1.26, i), .25)
		"win", "fanfare":
			var notes := [523, 659, 784, 1047]
			for i in notes.size():
				_tone(b, i * .12, .35, notes[i], notes[i], .3, "tri")
		"lose":
			for i in 3:
				_tone(b, i * .2, .4, 392 / pow(1.19, i), 380 / pow(1.19, i), .3, "tri")
		"bossin":
			_tone(b, 0, 1.0, 70, 50, .6, "saw")
			_tone(b, 0, .6, 140, 100, .3, "square")
		"elitein":
			_tone(b, 0, .6, 110, 80, .5, "saw")
		_:
			return null
	return _wav(b)


func _song(m: String) -> AudioStreamWAV:
	var b := PackedFloat32Array()
	var bpm: float = {"calm": 84.0, "battle": 120.0, "boss": 132.0}.get(m, 90.0)
	var beat: float = 60.0 / bpm
	var scale := [0, 2, 4, 7, 9, 12] if m == "calm" else [0, 3, 5, 7, 10, 12]
	var root: float = {"calm": 220.0, "battle": 196.0, "boss": 164.8}.get(m, 220.0)
	var rr := RandomNumberGenerator.new()
	rr.seed = hash(m)
	var bars := 8
	for bar in bars:
		var chord_root: float = root * pow(2, [0, 5, 7, 3][bar % 4] / 12.0)
		_tone(b, bar * 4 * beat, 4 * beat, chord_root / 2, chord_root / 2, .18, "tri")
		for i in 8:
			if rr.randf() < (.55 if m == "calm" else .8):
				var st: int = scale[rr.randi_range(0, scale.size() - 1)]
				var f := chord_root * pow(2, st / 12.0)
				_tone(b, bar * 4 * beat + i * beat / 2, beat * .45, f, f, .11, "sine" if m == "calm" else "tri")
		if m != "calm":
			for i in 4:
				_tone(b, bar * 4 * beat + i * beat, .08, 120, 50, .25, "sine")
	b.resize(int(bars * 4 * beat * RATE))
	return _wav(b, true)
