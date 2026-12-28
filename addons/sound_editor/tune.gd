@tool
## Music from notes. A tune: {"tempo": beats per minute, "steps": how many quarter beats, "loop": bool, "root": key note (0 = C),
## "scale": key, "tracks": [{"kind": key of a kind, "loud": 0 - 1, "off": bool, "notes": [[step, note, length], ...]}]}
## Notes are half tones: 60 is the C in the middle, 69 the A of 440. The tune is kept inside the saved file.

const Synth = preload("sound_synth.gd")
const RATE := 22050
const META := "tune_maker"
const NAMES := ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
## Which chords follow each other, as steps of the scale.
const CHORDS := [[0, 5, 3, 4], [0, 4, 5, 3], [0, 3, 0, 4], [0, 3, 4, 0], [5, 3, 0, 4], [0, 2, 3, 4]]


static func empty() -> Dictionary:
	return {"tempo": 90, "steps": 64, "loop": true, "root": 0, "scale": MadeLists.records(SoundLists.SCALES).keys()[0],
		"tracks": [{"kind": instruments().front() if instruments() else "", "loud": 0.8, "off": false, "notes": []}]}


## Kinds of sounds that can play in tunes.
static func instruments() -> Array:
	return MadeLists.keys_with(SoundLists.KINDS, "tunes")


static func name_of(note: int) -> String:
	return "%s%d" % [NAMES[posmod(note, 12)], floori(note / 12.0) - 1]


static func scale_notes(scale: String) -> Array:
	var result := []
	for text in (MadeLists.value(SoundLists.SCALES, scale, "notes") as String).split(" ", false):
		result.append(int(text))
	return result if result else [0, 2, 4, 5, 7, 9, 11]


static func seconds(tune: Dictionary) -> float:
	return tune["steps"] * 15.0 / tune["tempo"]


static func make(tune: Dictionary) -> AudioStreamWAV:
	var step := 15.0 / float(tune["tempo"])
	var looped: bool = tune["loop"]
	var count := maxi(int(tune["steps"] * step * RATE), 64)
	var samples := PackedFloat32Array()
	# At the end of a tune that does not repeat the last notes may ring out.
	samples.resize(count + (0 if looped else RATE * 2))
	var kept := {}
	for track: Dictionary in tune["tracks"]:
		if track.get("off", false) or not MadeLists.has(SoundLists.KINDS, track["kind"]):
			continue
		var drum: bool = MadeLists.value(SoundLists.KINDS, track["kind"], "tunes") == "drum"
		for note: Array in track["notes"]:
			if note[0] >= tune["steps"]:
				continue
			var name := "%s %d %d" % [track["kind"], 0 if drum else note[1], 0 if drum else note[2]]
			if not kept.has(name):
				var settings := Synth.kind(track["kind"])
				settings["loop"] = false
				if not drum:
					settings["pitch"] = 440.0 * pow(2.0, (note[1] - 69) / 12.0)
					if float(settings["hold"]) > 0.0:
						settings["hold"] = maxf(note[2] * step - float(settings["rise"]), 0.02)
				kept[name] = Synth.once_of(settings, RATE)
			var once: PackedFloat32Array = kept[name]
			var from := int(note[0] * step * RATE)
			var loud: float = track["loud"]
			var size := samples.size()
			for i in once.size():
				var at := from + i
				if at >= size:
					if not looped:
						break
					at %= size
				samples[at] += once[i] * loud
	var stream := Synth.to_stream(samples, RATE, looped)
	stream.set_meta(META, tune.duplicate(true))
	return stream


## A tune by chance: chords, a bass, a melody that follows them, and maybe drums. The same number gives the same tune.
static func by_chance(number: int, scale := "", tempo := 0, bars := 4, drums := true) -> Dictionary:
	var luck := RandomNumberGenerator.new()
	luck.seed = number
	var tune := empty()
	var scales := MadeLists.records(SoundLists.SCALES).keys()
	tune["scale"] = scale if scale in scales else scales[luck.randi_range(0, scales.size() - 1)]
	tune["tempo"] = tempo if tempo > 0 else luck.randi_range(70, 120)
	tune["root"] = luck.randi_range(0, 11)
	tune["steps"] = bars * 16
	var notes := scale_notes(tune["scale"])
	var of := func(degree: int, base: int) -> int:
		return base + tune["root"] + notes[posmod(degree, notes.size())] + 12 * floori(degree / float(notes.size()))
	var chords: Array = CHORDS[luck.randi_range(0, CHORDS.size() - 1)]
	var melody := []
	var chord_notes := []
	var bass := []
	var low := []
	var high := []
	var place := luck.randi_range(2, 5)
	# The rhythm of the first bar comes back, so that it sounds like one tune.
	var rhythm := []
	var at := 0
	while at < 16:
		var length: int = [2, 2, 4, 4, 6][luck.randi_range(0, 4)]
		length = mini(length, 16 - at)
		rhythm.append([at, length, luck.randf() < 0.15 and at > 0])
		at += length
	for bar in bars:
		var degree: int = chords[bar % chords.size()]
		for third in [0, 2, 4]:
			chord_notes.append([bar * 16, of.call(degree + third, 48), 16])
		for beat in [0, 8] if luck.randf() < 0.5 else [0, 6, 12]:
			bass.append([bar * 16 + beat, of.call(degree, 36), 4])
		for each: Array in rhythm:
			if each[2]:
				continue
			# On strong beats a note of the chord, otherwise one next to the last.
			place = clampi(place + luck.randi_range(-2, 2), 0, 9)
			if each[0] % 8 == 0:
				var fits: Array = [degree, degree + 2, degree + 4, degree + notes.size()]
				fits.sort_custom(func(a: int, b: int) -> bool: return absi(a - place) < absi(b - place))
				place = fits[0]
			melody.append([bar * 16 + each[0], of.call(place, 60), each[1]])
		for beat in 4:
			(low if beat % 2 == 0 else high).append([bar * 16 + beat * 4, 60, 1])
			high.append([bar * 16 + beat * 4 + 2, 60, 1])
	var use := func(wanted: Array, sound: String) -> String:
		var there := instruments().filter(func(key: String) -> bool: return MadeLists.value(SoundLists.KINDS, key, "tunes") == sound)
		var fitting := wanted.filter(func(key: String) -> bool: return key in there)
		return fitting[luck.randi_range(0, fitting.size() - 1)] if fitting else there[0] if there else ""
	tune["tracks"] = []
	for each: Array in [[["string", "flute"], "notes", 0.75, melody], [["organ"], "notes", 0.25, chord_notes], [["bass"], "notes", 0.6, bass]] + ([[["thud"], "drum", 0.5, low], [["tick"], "drum", 0.12, high]] if drums else []):
		var kind: String = use.call(each[0], each[1])
		if kind:
			tune["tracks"].append({"kind": kind, "loud": each[2], "off": false, "notes": each[3]})
	return tune
