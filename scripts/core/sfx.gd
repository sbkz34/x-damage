extends RefCounted
## Sons d'interface générés par code (aucun fichier audio) : touche, soin, élimination, assistance.
## Chaque son est créé une seule fois puis réutilisé.

const RATE := 22050

static var _cache := {}


static func hit() -> AudioStreamWAV:
	return _cached("hit", func() -> PackedFloat32Array:
		# « Tic » sec et aigu : 2,3 kHz très court + un peu de souffle
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		return _synth(0.06, func(t: float, i: int) -> float:
			var env := pow(1.0 - t / 0.06, 6.0)
			return (sin(TAU * 2300.0 * t) * 0.7 + rng.randf_range(-1, 1) * 0.25) * env))


static func heal() -> AudioStreamWAV:
	return _cached("heal", func() -> PackedFloat32Array:
		# « Bloup » doux qui monte : glissando 650 -> 1150 Hz, attaque douce
		return _synth(0.13, func(t: float, _i: int) -> float:
			var k := t / 0.13
			var f := lerpf(650.0, 1150.0, k)
			var env := sin(PI * k) * (1.0 - 0.4 * k)
			return sin(TAU * f * t) * 0.55 * env))


static func kill() -> AudioStreamWAV:
	return _cached("kill", func() -> PackedFloat32Array:
		# Double « ding » ascendant (mi - la)
		return _synth(0.34, func(t: float, _i: int) -> float:
			var a := _bell(t, 1318.5, 0.0)
			var b := _bell(t, 1760.0, 0.11)
			return (a + b) * 0.5))


static func assist() -> AudioStreamWAV:
	return _cached("assist", func() -> PackedFloat32Array:
		# « Ding » unique, plus grave et plus discret
		return _synth(0.25, func(t: float, _i: int) -> float:
			return _bell(t, 1046.5, 0.0) * 0.4))


static func _bell(t: float, freq: float, start: float) -> float:
	if t < start:
		return 0.0
	var u := t - start
	return (sin(TAU * freq * u) + 0.3 * sin(TAU * freq * 2.0 * u)) * exp(-u * 14.0) * minf(1.0, u * 400.0)


static func _cached(key: String, make: Callable) -> AudioStreamWAV:
	if not _cache.has(key):
		_cache[key] = _to_wav(make.call())
	return _cache[key]


static func _synth(duration: float, sample: Callable) -> PackedFloat32Array:
	var n := int(RATE * duration)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = sample.call(float(i) / RATE, i)
	return out


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
