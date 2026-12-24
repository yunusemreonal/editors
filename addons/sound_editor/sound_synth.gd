@tool
## Makes simple game sounds from numbers, without any file.
## The settings are kept inside the saved sound, so it can be changed again later.

const RATE := 44100
const META := "sound_maker"
const WAVES := ["Soft (sine)", "Hollow (triangle)", "Retro (square)", "Buzzing (saw)", "Noise"]

## key: [name, low, high, step]
const SLIDERS := {
	"pitch": ["Pitch", 40.0, 3000.0, 1.0],
	"slide": ["Pitch slides", -4.0, 4.0, 0.05],
	"jump": ["Second note", 0.25, 3.0, 0.01],
	"jump_at": ["Second note starts at", 0.0, 1.0, 0.01],
	"wobble": ["Wobble", 0.0, 0.5, 0.01],
	"wobble_speed": ["Wobble speed", 1.0, 40.0, 0.5],
	"rise": ["Fade in", 0.0, 1.0, 0.005],
	"hold": ["Length", 0.0, 2.0, 0.01],
	"fall": ["Fade out", 0.01, 2.0, 0.01],
	"noise": ["Roughness", 0.0, 1.0, 0.01],
	"muffle": ["Muffled", 0.0, 1.0, 0.01],
	"echo": ["Echo", 0.0, 0.8, 0.01],
	"repeat": ["Times", 1.0, 8.0, 1.0],
}
const START := {
	"wave": 0, "pitch": 440.0, "slide": 0.0, "jump": 1.0, "jump_at": 0.0, "wobble": 0.0, "wobble_speed": 8.0,
	"rise": 0.005, "hold": 0.05, "fall": 0.15, "noise": 0.0, "muffle": 0.0, "echo": 0.0, "repeat": 1.0, "loop": false,
}
const PRESETS := {
	"Click": {"wave": 1, "pitch": 900.0, "slide": -2.0, "hold": 0.0, "fall": 0.05, "rise": 0.001},
	"Tick": {"wave": 4, "pitch": 1800.0, "hold": 0.0, "fall": 0.03, "rise": 0.001, "muffle": 0.3},
	"Pop": {"wave": 0, "pitch": 320.0, "slide": 3.5, "hold": 0.02, "fall": 0.07},
	"Coin": {"wave": 1, "pitch": 1050.0, "jump": 1.5, "jump_at": 0.25, "hold": 0.08, "fall": 0.3, "echo": 0.15},
	"Hammer": {"wave": 1, "pitch": 190.0, "slide": -2.0, "hold": 0.0, "fall": 0.14, "noise": 0.45, "muffle": 0.35, "rise": 0.001, "repeat": 2.0},
	"Thud": {"wave": 0, "pitch": 120.0, "slide": -1.5, "hold": 0.02, "fall": 0.2, "noise": 0.25, "muffle": 0.6, "rise": 0.001},
	"Swoosh": {"wave": 4, "pitch": 900.0, "rise": 0.12, "hold": 0.03, "fall": 0.18, "muffle": 0.65},
	"Success": {"wave": 1, "pitch": 523.0, "jump": 1.5, "jump_at": 0.35, "hold": 0.2, "fall": 0.45, "echo": 0.3},
	"Error": {"wave": 2, "pitch": 170.0, "slide": -0.4, "hold": 0.08, "fall": 0.08, "muffle": 0.6, "repeat": 2.0},
	"Alarm": {"wave": 1, "pitch": 620.0, "jump": 1.25, "jump_at": 0.5, "hold": 0.3, "fall": 0.05, "repeat": 3.0},
	"Bell": {"wave": 0, "pitch": 1250.0, "hold": 0.0, "fall": 1.6, "rise": 0.001, "wobble": 0.004, "wobble_speed": 6.0, "echo": 0.25},
	"Whistle": {"wave": 1, "pitch": 620.0, "jump": 1.12, "jump_at": 0.3, "rise": 0.08, "hold": 0.7, "fall": 0.35, "noise": 0.12, "wobble": 0.01, "wobble_speed": 14.0, "echo": 0.3},
	"Machine": {"wave": 3, "pitch": 62.0, "hold": 1.0, "noise": 0.25, "muffle": 0.85, "wobble": 0.05, "wobble_speed": 6.0, "loop": true},
}


## The sound as a stream that can be played and saved.
static func make(settings: Dictionary) -> AudioStreamWAV:
	var all := START.merged(settings, true)
	var looped: bool = all["loop"]
	var once := _once(all)
	var times := 1 if looped else maxi(int(all["repeat"]), 1)
	var gap := once.size()
	var samples := PackedFloat32Array()
	var echo: float = 0.0 if looped else float(all["echo"])
	var delay := int(RATE * 0.13)
	samples.resize(gap * times + (delay * 6 if echo > 0.0 else 0))
	for turn in times:
		for i in once.size():
			samples[turn * gap + i] += once[i]
	if echo > 0.0:
		for i in range(delay, samples.size()):
			samples[i] += samples[i - delay] * echo
	var loudest := 0.001
	for sample in samples:
		loudest = maxf(loudest, absf(sample))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(samples[i] / loudest * 0.85 * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size()
	stream.set_meta(META, all)
	return stream


static func _once(all: Dictionary) -> PackedFloat32Array:
	var rise: float = all["rise"]
	var hold: float = all["hold"]
	var fall: float = all["fall"]
	var looped: bool = all["loop"]
	var length := maxf(hold, 0.3) if looped else rise + hold + fall
	var count := maxi(int(length * RATE), 64)
	var result := PackedFloat32Array()
	result.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var phase := 0.0
	var rough := 0.0
	var smooth := 0.0
	var soft := pow(1.0 - float(all["muffle"]) * 0.93, 2.5)
	# A looped sound must end where it began: whole numbers of waves and wobbles.
	var base: float = all["pitch"]
	var wobble_speed: float = all["wobble_speed"]
	if looped:
		base = maxf(roundf(base * length), 1.0) / length
		wobble_speed = maxf(roundf(wobble_speed * length), 1.0) / length
	for i in count:
		var time := i / float(RATE)
		var pitch := base
		if not looped:
			pitch *= pow(2.0, float(all["slide"]) * time)
			if time >= float(all["jump_at"]) * length:
				pitch *= float(all["jump"])
		var wave_pitch := pitch * (1.0 + sin(time * TAU * wobble_speed) * float(all["wobble"]))
		phase = fposmod(phase + wave_pitch / RATE, 1.0)
		if random.randf() < clampf(pitch * 8.0 / RATE, 0.02, 1.0):
			rough = random.randf_range(-1.0, 1.0)
		var sample := 0.0
		match int(all["wave"]):
			0: sample = sin(phase * TAU)
			1: sample = absf(phase * 4.0 - 2.0) - 1.0
			2: sample = 0.7 if phase < 0.5 else -0.7
			3: sample = phase * 2.0 - 1.0
			_: sample = rough
		sample = lerpf(sample, rough, float(all["noise"]))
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
	var result := settings.duplicate()
	result["pitch"] = clampf(float(result["pitch"]) * randf_range(0.7, 1.4), 40.0, 3000.0)
	for key in ["slide", "jump", "hold", "fall", "noise", "muffle", "echo", "wobble"]:
		var info: Array = SLIDERS[key]
		var value: float = result[key]
		if value != 0.0 and not (key == "jump" and value == 1.0):
			result[key] = clampf(value * randf_range(0.75, 1.3), info[1], info[2])
	return result
