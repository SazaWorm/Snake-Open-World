extends RefCounted
## Short nonmusical sound effects, generated once per sound.

const RATE := 22050

static func make(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(kind.hash())
	var duration := 0.42 if kind == "hiss" else 0.48
	var data := PackedByteArray()
	data.resize(int(RATE * duration) * 2)
	var low := 0.0
	for i in range(data.size() / 2):
		var t := float(i) / RATE
		var u := t / duration
		var noise := rng.randf_range(-1, 1)
		low = lerpf(low, noise, 0.12)
		var wave := 0.0
		if kind == "hiss":
			wave = (noise - low) * sin(PI * u) * 0.12
		elif kind == "dizzy":
			wave = sin(TAU * (520.0 * t + 24.0 * sin(19.0 * t))) * sin(PI * u) * 0.13
		else:
			var frequency: float = {"wood": 150.0, "stone": 95.0, "fragile": 1050.0, "metal": 630.0}.get(kind, 180.0)
			var envelope := exp(-u * 7.0) * minf(u * 100.0, 1.0)
			wave = (low * 1.8 + sin(TAU * float(frequency) * t) * 0.35) * envelope
			if kind == "wood" or kind == "fragile":
				wave += noise * exp(-u * 5.0) * maxf(0.0, sin(t * 180.0)) * 0.15
		data.encode_s16(i * 2, int(clampf(wave, -1.0, 1.0) * 26000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
