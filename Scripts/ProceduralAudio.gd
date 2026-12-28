extends RefCounted
## Оригинальные звуки синтезируются в памяти при запуске.

const RATE := 22050


static func effect(kind: String) -> AudioStreamWAV:
	var notes: Array = []
	match kind:
		"coin":
			notes = [1046.5, 1567.98, 2093.0]
		"cash":
			notes = [587.33, 783.99, 1174.66]
		"grow":
			notes = [523.25, 659.25, 783.99, 1046.5]
		"hit":
			notes = [392.0, 293.66, 220.0]
		_:
			notes = [440.0, 587.33]
	var duration := 0.085 if kind != "grow" else 0.12
	var count := int(notes.size() * duration * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / RATE
		var note_index := mini(int(t / duration), notes.size() - 1)
		var local := fmod(t, duration) / duration
		var envelope := sin(PI * local) * exp(-local * 1.5)
		var wave := sin(TAU * notes[note_index] * t) + 0.22 * sin(TAU * notes[note_index] * 2.0 * t)
		data.encode_s16(i * 2, int(wave * envelope * 11000.0))
	return _stream(data, false)


static func music() -> AudioStreamWAV:
	var melody := [523.25, 659.25, 783.99, 659.25, 587.33, 698.46, 880.0, 698.46,
		523.25, 659.25, 783.99, 1046.5, 880.0, 783.99, 659.25, 587.33]
	var bass := [130.81, 146.83, 130.81, 174.61]
	var count := RATE * 8
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / RATE
		var n := mini(int(t / 0.5), 15)
		var local := fmod(t, 0.5) / 0.5
		var env := minf(local * 18.0, 1.0) * exp(-local * 3.5) * minf((1.0 - local) * 12.0, 1.0)
		var f: float = melody[n]
		var b: float = bass[mini(int(t / 2.0), 3)]
		var bass_env := sin(PI * fmod(t, 2.0) / 2.0)
		var wave := (sin(TAU * f * t) + 0.25 * sin(TAU * f * 2.0 * t)) * env * 0.24
		wave += sin(TAU * b * t) * bass_env * 0.13
		data.encode_s16(i * 2, int(wave * 22000.0))
	return _stream(data, true)


static func ambience() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var count := RATE * 4
	var data := PackedByteArray()
	data.resize(count * 2)
	var filtered := 0.0
	for i in range(count):
		var t := float(i) / RATE
		filtered = lerpf(filtered, rng.randf_range(-1, 1), 0.025)
		var fade := sin(PI * t / 4.0)
		var bird := 0.0
		if t > 1.1 and t < 1.5:
			var local := (t - 1.1) / 0.4
			bird = sin(TAU * (1700.0 * t + 450.0 * sin(local * PI))) * sin(PI * local) * 0.035
		var wave := filtered * fade * 0.7 + bird
		data.encode_s16(i * 2, int(clampf(wave, -1, 1) * 26000.0))
	return _stream(data, true)


static func _stream(data: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(data.size() / 2.0)
	return stream
