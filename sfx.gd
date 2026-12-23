extends RefCounted

# Preserves original procedural SFX generator AND adds cached 44.1kHz WAV loading.
static var _cache := {}

static func make(sec: float, smooth: float, vol: float, loop := false, tone := 0.0) -> AudioStreamWAV:
	var n := int(sec * 22050)
	var data := PackedByteArray()
	data.resize(n * 2)
	var y := 0.0
	for i in n:
		y = lerpf(y, randf_range(-1.0, 1.0), smooth)
		var s := y
		if tone > 0.0:
			s = sin(TAU * tone * i / 22050.0)
		var fade := 1.0 if loop else pow(1.0 - float(i) / n, 2.0)
		data.encode_s16(i * 2, int(clampf(s * vol * fade, -1.0, 1.0) * 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w

static func load_wav(file_name: String, loop := false) -> AudioStream:
	var key := file_name + ("_L" if loop else "")
	if _cache.has(key):
		return _cache[key]
	var path := "res://assets/audio/" + file_name
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is AudioStreamWAV:
			var wav: AudioStreamWAV = res.duplicate()
			if loop:
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				var bytes_per_sample := 2 * (2 if wav.stereo else 1)
				if bytes_per_sample > 0 and wav.data.size() > 0:
					wav.loop_end = wav.data.size() / bytes_per_sample
			stream = wav
		elif res is AudioStream:
			stream = res
	if stream == null:
		stream = make(0.5, 0.25, 0.2, loop)
	_cache[key] = stream
	return stream

static func load_variations(prefix: String, count := 3) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	for i in range(1, count + 1):
		out.append(load_wav("%s_%d.wav" % [prefix, i], false))
	return out
