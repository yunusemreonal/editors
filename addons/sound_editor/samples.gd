@tool
## The inside of a sound file as numbers: for drawing it, measuring how loud it is, and cutting it.

const Synth = preload("sound_synth.gd")
const META := "sound_cutter"
## Longer files are only read this far, and a cut sound can be this long.
const READ := 300.0
const LONGEST := 60.0
## key: [title, low, high, step, start, unit, tip]
const SLIDERS := {
	"fade_in": ["Fade in", 0.0, 5.0, 0.01, 0.0, " s", ""],
	"fade_out": ["Fade out", 0.0, 5.0, 0.01, 0.02, " s", "A very short one hides the click of a hard end"],
	"speed": ["Faster and higher", 0.25, 4.0, 0.01, 1.0, " ×", "2: twice as fast and an octave higher"],
	"muffle": ["Muffled", 0.0, 1.0, 0.01, 0.0, "", "As behind a wall"],
	"echo": ["Echo", 0.0, 0.8, 0.01, 0.0, "", ""],
	"echo_time": ["Echo comes after", 0.02, 1.0, 0.01, 0.2, " s", ""],
}

static var _loud := {}


static func rate() -> int:
	return int(AudioServer.get_mix_rate())


## Left and right of the whole file, whatever kind of file it is.
static func of(stream: AudioStream, seconds := READ) -> PackedVector2Array:
	var length := minf(stream.get_length(), seconds)
	if length <= 0.0:
		return PackedVector2Array()
	var playback := stream.instantiate_playback()
	if playback == null:
		return PackedVector2Array()
	playback.start(0.0)
	return playback.mix_audio(1.0, int(length * rate()))


## The height of the wave in every column, 0 - 1.
static func peaks(samples: PackedVector2Array, columns: int) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(maxi(columns, 1))
	var each := samples.size() / float(result.size())
	var step := maxi(int(each / 60.0), 1)
	for column in result.size():
		var high := 0.0
		for i in range(int(column * each), mini(int((column + 1) * each), samples.size()), step):
			high = maxf(high, maxf(absf(samples[i].x), absf(samples[i].y)))
		result[column] = minf(high, 1.0)
	return result


## How loud a file really is, in decibels: the loudest tenth of a second. -80: silent.
static func loudness(stream: AudioStream) -> float:
	var key := "%s %d" % [stream.resource_path, FileAccess.get_modified_time(stream.resource_path)] if stream.resource_path else ""
	if key and _loud.has(key):
		return _loud[key]
	var samples := of(stream, 30.0)
	var window := maxi(rate() / 10, 1)
	var most := 0.0
	for from in range(0, samples.size(), window):
		var sum := 0.0
		var count := 0
		for i in range(from, mini(from + window, samples.size()), 4):
			sum += (samples[i].x * samples[i].x + samples[i].y * samples[i].y) * 0.5
			count += 1
		most = maxf(most, sum / maxi(count, 1))
	var result := maxf(linear_to_db(sqrt(most)), -80.0)
	if key:
		_loud[key] = result
	return result


## Where the sound begins and ends without the silence around it, in seconds.
static func without_silence(samples: PackedVector2Array) -> Vector2:
	var high := 0.0
	for i in range(0, samples.size(), 8):
		high = maxf(high, absf(samples[i].x) + absf(samples[i].y))
	var from := -1
	var to := 0
	for i in range(0, samples.size(), 8):
		if absf(samples[i].x) + absf(samples[i].y) > high * 0.02:
			from = i if from < 0 else from
			to = i
	return Vector2(maxi(from, 0), mini(to + rate() / 50, samples.size())) / rate()


static func start(file: String, length: float) -> Dictionary:
	var result := {"file": file, "from": 0.0, "to": minf(length, LONGEST), "backwards": false, "loop": false, "as_loud": true}
	for key: String in SLIDERS:
		result[key] = SLIDERS[key][4]
	return result


## A new sound out of a piece of another.
static func cut(samples: PackedVector2Array, how: Dictionary) -> AudioStreamWAV:
	var from := clampi(int(how["from"] * rate()), 0, samples.size())
	var piece := samples.slice(from, clampi(int(how["to"] * rate()), from, samples.size()))
	if how["backwards"]:
		piece.reverse()
	var speed: float = how["speed"]
	var count := mini(int(piece.size() / speed), int(LONGEST * rate()))
	var echo: float = how["echo"]
	var delay := maxi(int(how["echo_time"] * rate()), 1)
	var result := PackedVector2Array()
	result.resize(maxi(count, 1) + (delay * 6 if echo > 0.0 and not how["loop"] else 0))
	var soft := pow(1.0 - float(how["muffle"]) * 0.97, 2.5)
	var smooth := Vector2.ZERO
	var rise := int(how["fade_in"] * rate())
	var fall := int(how["fade_out"] * rate())
	for i in count:
		var at := i * speed
		var here := int(at)
		var sample := piece[here].lerp(piece[mini(here + 1, piece.size() - 1)], at - here)
		smooth += (sample - smooth) * soft
		sample = smooth
		if i < rise:
			sample *= i / float(rise)
		if count - i < fall:
			sample *= (count - i) / float(fall)
		result[i] = sample
	if echo > 0.0:
		for i in range(delay, result.size()):
			result[i] += result[i - delay] * echo
	var high := 0.001
	var wide := false
	for sample in result:
		high = maxf(high, maxf(absf(sample.x), absf(sample.y)))
		wide = wide or absf(sample.x - sample.y) > 0.001
	var gain := 0.85 / high if how["as_loud"] or high > 1.0 else 1.0
	var data := PackedByteArray()
	data.resize(result.size() * (4 if wide else 2))
	for i in result.size():
		if wide:
			data.encode_s16(i * 4, int(result[i].x * gain * 32767.0))
			data.encode_s16(i * 4 + 2, int(result[i].y * gain * 32767.0))
		else:
			data.encode_s16(i * 2, int(result[i].x * gain * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate()
	stream.stereo = wide
	stream.data = data
	if how["loop"]:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = result.size()
	stream.set_meta(META, how.duplicate())
	return stream
