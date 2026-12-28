@tool
## Makes simple game sounds from numbers, without any file. The kinds, waves and limits are in Sounds > Definitions.
## The settings are kept inside the saved sound, so it can be changed again later. "more" in them: other sounds mixed in.

const RATE := 44100
const META := "sound_maker"
## Older sounds have the number of their wave in this list.
const OLD_WAVES := ["sine", "triangle", "square", "saw", "noise"]
const SHAPES := ["sine", "triangle", "square", "saw", "noise"]


## The number settings with a slider: columns of the list of kinds.
static func sliders() -> Array:
	return SoundLists.KINDS["columns"].filter(func(column: Dictionary) -> bool: return column["type"] == "number")


## All settings of a kind, or of a sound that says only some of them.
static func full(settings: Dictionary) -> Dictionary:
	var result := {}
	for column: Dictionary in SoundLists.KINDS["columns"]:
		if column["key"] != "tunes":
			result[column["key"]] = settings.get(column["key"], column["start"])
	if result["wave"] is int or result["wave"] is float:
		result["wave"] = OLD_WAVES[clampi(int(result["wave"]), 0, OLD_WAVES.size() - 1)]
	if settings.has("more"):
		result["more"] = settings["more"].map(func(layer: Dictionary) -> Dictionary: return full(layer))
	return result


static func kind(key: String) -> Dictionary:
	return full(MadeLists.record(SoundLists.KINDS, key))


## The sound as a stream that can be played and saved.
static func make(settings: Dictionary) -> AudioStreamWAV:
	var all := full(settings)
	var looped: bool = all["loop"]
	var samples := _layer(all, RATE)
	for layer: Dictionary in all.get("more", []):
		layer["loop"] = looped
		var added := _layer(layer, RATE)
		if looped:
			# Layers of a sound that keeps going are as long as the first one.
			for i in samples.size():
				samples[i] += added[i % added.size()]
		else:
			if added.size() > samples.size():
				samples.resize(added.size())
			for i in added.size():
				samples[i] += added[i]
	var stream := to_stream(samples, RATE, looped)
	stream.set_meta(META, all)
	return stream


static func to_stream(samples: PackedFloat32Array, rate: int, looped: bool) -> AudioStreamWAV:
	var loudest := 0.001
	for sample in samples:
		loudest = maxf(loudest, absf(sample))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(samples[i] / loudest * 0.85 * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size()
	return stream


## One sound with its repeats, echo, loudness and the silence before it.
static func _layer(all: Dictionary, rate: int) -> PackedFloat32Array:
	var looped: bool = all["loop"]
	var once := once_of(all, rate)
	var times := 1 if looped else maxi(int(all["repeat"]), 1)
	var before := 0 if looped else int(float(all["wait"]) * rate)
	var gap := once.size()
	var samples := PackedFloat32Array()
	var echo: float = 0.0 if looped else float(all["echo"])
	var delay := maxi(int(rate * float(all["echo_time"])), 1)
	samples.resize(before + gap * times + (delay * 6 if echo > 0.0 else 0))
	for turn in times:
		for i in once.size():
			samples[before + turn * gap + i] += once[i]
	if echo > 0.0:
		for i in range(delay, samples.size()):
			samples[i] += samples[i - delay] * echo
	var loud: float = all["loud"]
	if loud != 1.0:
		for i in samples.size():
			samples[i] *= loud
	return samples


static func _shape(shape: int, phase: float, width: float) -> float:
	match shape:
		0: return sin(phase * TAU)
		1: return absf(phase * 4.0 - 2.0) - 1.0
		2: return 0.7 if phase < width else -0.7
	return phase * 2.0 - 1.0


static func once_of(all: Dictionary, rate: int) -> PackedFloat32Array:
	var rise: float = all["rise"]
	var hold: float = all["hold"]
	var fall: float = all["fall"]
	var looped: bool = all["loop"]
	var length := maxf(hold, 0.3) if looped else rise + hold + fall
	var count := maxi(int(length * rate), 64)
	var result := PackedFloat32Array()
	result.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var phase := 0.0
	var rough := 0.0
	var smooth := 0.0
	var soft := pow(1.0 - float(all["muffle"]) * 0.93, 2.5)
	var shape := SHAPES.find(MadeLists.value(SoundLists.WAVES, all["wave"], "base"))
	var width: float = MadeLists.value(SoundLists.WAVES, all["wave"], "width")
	var over := PackedFloat32Array()
	var whole := 1.0
	for times in range(2, 7):
		over.append(MadeLists.value(SoundLists.WAVES, all["wave"], "over%d" % times))
		whole += over[-1]
	var slide: float = all["slide"]
	var jump: float = all["jump"]
	var jump_at: float = float(all["jump_at"]) * length
	var wobble: float = all["wobble"]
	var noise: float = all["noise"]
	# A looped sound must end where it began: whole numbers of waves and wobbles.
	var base: float = all["pitch"]
	var wobble_speed: float = all["wobble_speed"]
	if looped:
		base = maxf(roundf(base * length), 1.0) / length
		wobble_speed = maxf(roundf(wobble_speed * length), 1.0) / length
	for i in count:
		var time := i / float(rate)
		var pitch := base
		if not looped:
			pitch *= pow(2.0, slide * time)
			if time >= jump_at:
				pitch *= jump
		var wave_pitch := pitch * (1.0 + sin(time * TAU * wobble_speed) * wobble)
		phase = fposmod(phase + wave_pitch / rate, 1.0)
		if random.randf() < clampf(pitch * 8.0 / rate, 0.02, 1.0):
			rough = random.randf_range(-1.0, 1.0)
		var sample := rough
		if shape < 4:
			sample = _shape(shape, phase, width)
			if whole > 1.0:
				for at in 5:
					if over[at] > 0.0:
						sample += _shape(shape, fposmod(phase * (at + 2), 1.0), width) * over[at]
				sample /= whole
		sample = lerpf(sample, rough, noise)
		smooth += (sample - smooth) * soft
		var loud := 1.0
		if not looped:
			if time < rise:
				loud = time / rise
			elif time > rise + hold:
				loud = pow(maxf(1.0 - (time - rise - hold) / fall, 0.0), 2.0)
		result[i] = smooth * loud
	if looped:
		# Blend the end into the beginning so that the seam is not heard.
		var blend := mini(count / 4, 4000)
		var cut := result.slice(0, count - blend)
		for i in blend:
			var at := i / float(blend)
			cut[i] = result[i] * at + result[count - blend + i] * (1.0 - at)
		return cut
	return result


## The same kind of sound with slightly different numbers.
static func vary(settings: Dictionary) -> Dictionary:
	var result := settings.duplicate(true)
	for column: Dictionary in sliders():
		var key: String = column["key"]
		if key not in ["pitch", "slide", "jump", "hold", "fall", "noise", "muffle", "echo", "wobble"]:
			continue
		var value: float = result[key]
		if value != 0.0 and not (key == "jump" and value == 1.0):
			result[key] = clampf(value * (randf_range(0.7, 1.4) if key == "pitch" else randf_range(0.75, 1.3)), column["low"], column["high"])
	if result.has("more"):
		result["more"] = result["more"].map(func(layer: Dictionary) -> Dictionary: return vary(layer))
	return result
