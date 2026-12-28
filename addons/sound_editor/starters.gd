@tool
## Ready-made channels, groups and packs of moments. The sounds are made on the spot, no file is needed.

const Synth = preload("sound_synth.gd")
const Tune = preload("tune.gd")
const Ear = preload("ear.gd")
const When := SoundDef.When
const CHANNELS := {
	"Voices": {"name": "Voices"},
	"Around": {"name": "World around", "room": 0.15},
}
const GROUPS := {
	"interface": {"name": "Interface", "color": Color("#5b87b8")},
	"nature": {"name": "Nature", "color": Color("#6c9a4f")},
	"battle": {"name": "Battle", "color": Color("#b0503c")},
	"money": {"name": "Money", "color": Color("#c9a13c")},
	"music": {"name": "Music", "color": Color("#8d7bb0")},
}
## moment: [group, note, made of ([kind, changes, more layers...] or a tune), properties]
const PACKS := {
	"Buttons that feel alive": {"note": "A soft tick when the mouse comes over a button.", "groups": ["interface"], "moments": {
		"button_hover": ["interface", "The mouse is over a button", ["tick", {"pitch": 1400.0}], {"when": When.HOVER, "volume": 14.0, "variation": 0.05, "rest": 0.04}],
	}},
	"Money": {"note": "Coins when money comes in, a dull sound when it goes, an alarm when it is nearly gone.", "groups": ["money"], "needs": "money", "moments": {
		"money_comes": ["money", "The treasury grows", ["coin", {}], {"when": When.VALUE_UP, "value": "money", "volume": 25.0, "variation": 0.06, "rest": 0.8, "climb": 1.0}],
		"money_goes": ["money", "Something was paid", ["thud", {"pitch": 210.0, "fall": 0.12}], {"when": When.VALUE_DOWN, "value": "money", "volume": 25.0, "rest": 0.5}],
		"money_low": ["money", "Less than 20 left", ["alarm", {"pitch": 430.0, "repeat": 2.0, "muffle": 0.5}], {"when": When.VALUE_UNDER, "value": "money", "limit": 20.0, "volume": 30.0}],
	}},
	"Nature around": {"note": "Birds, drops and gusts of wind, again and again by chance.", "groups": ["nature"], "channels": ["Around"], "moments": {
		"birds": ["nature", "", ["bird", {}, 3], {"when": When.AMBIENT, "every": 8.0, "every_most": 25.0, "volume": 18.0, "variation": 0.15, "channel": "Around"}],
		"wind_gust": ["nature", "", ["swoosh", {"rise": 0.9, "hold": 0.5, "fall": 1.6, "muffle": 0.85, "pitch": 600.0}, 2], {"when": When.AMBIENT, "every": 20.0, "every_most": 60.0, "volume": 16.0, "variation": 0.2, "channel": "Around"}],
		"water_drop": ["nature", "", ["drop", {}, 2], {"when": When.AMBIENT, "every": 25.0, "every_most": 80.0, "volume": 12.0, "variation": 0.2, "channel": "Around"}],
	}},
	"Battle": {"note": "Hits, shots, steps and horns. The code asks for them: Sounds.play(\"battle_hit\").", "groups": ["battle"], "moments": {
		"battle_hit": ["battle", "Metal on metal", ["hammer", {"pitch": 700.0, "repeat": 1.0, "fall": 0.2}, 3], {"volume": 50.0, "variation": 0.12, "most": 4}],
		"battle_shot": ["battle", "", ["explosion", {"fall": 0.35, "hold": 0.01, "pitch": 1400.0}, 2], {"volume": 45.0, "variation": 0.1, "most": 4}],
		"battle_cannon": ["battle", "", ["explosion", {"pitch": 260.0}, 2], {"volume": 60.0, "variation": 0.1, "most": 2}],
		"battle_march": ["battle", "Sounds.loop(\"battle_march\", true)", ["step", {"repeat": 8.0, "fall": 0.35}], {"volume": 30.0, "fade_out": 1.0}],
		"battle_won": ["battle", "", ["success", {"pitch": 392.0, "hold": 0.3, "fall": 0.9}], {"volume": 55.0}],
		"battle_lost": ["battle", "", ["whistle", {"pitch": 220.0, "jump": 0.75, "noise": 0.05, "fall": 1.0}], {"volume": 50.0}],
	}},
	"Music without files": {"note": "Three tunes that play everywhere one after the other. Change them in the Tune Maker, or replace them with recorded music.", "groups": ["music"], "moments": {
		"music_everywhere": ["music", "Plays where no other music does", ["tunes", [[11, "major", 84], [27, "five", 72], [42, "old", 96]]], {"when": When.MUSIC, "volume": 35.0, "in_turn": true, "gap": 6.0}],
	}},
}


static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		{"title": "Groups", "note": "Interface, nature, battle, money, music, each with a color and a volume of its own.", "lists": {"sound_groups": GROUPS}},
		{"title": "Voices and world", "note": "Two more channels: one for voices, one for the world around with a little echo. Each gets a slider in the settings of the game. Music can become quieter while a voice is heard (Definitions > Channels > Music).",
			"lists": {"sound_channels": _some(CHANNELS, ["Voices", "Around"])}},
	]
	for title: String in PACKS:
		var pack: Dictionary = PACKS[title]
		if pack.has("needs") and not _has_value(pack["needs"]):
			continue
		result.append({"title": title, "note": "%s\n%s" % [pack["note"], ", ".join(PackedStringArray(pack["moments"].keys().map(func(key: String) -> String: return key.capitalize())))],
			"lists": {"sound_groups": _some(GROUPS, pack["groups"]), "sound_channels": _some(CHANNELS, pack.get("channels", []))}, "make": make.bind(title)})
	return result


static func _has_value(key: String) -> bool:
	return preload("res://addons/ui_kit/scripts/store.gd").list().any(func(value: Dictionary) -> bool: return value["name"] == key)


static func _some(from: Dictionary, keys: Array) -> Dictionary:
	var result := {}
	for key: String in keys:
		result[key] = from[key]
	return result


## Writes the moments of a pack with their sounds; returns how many are new.
static func make(title: String) -> int:
	var count := 0
	DirAccess.make_dir_recursive_absolute(SoundDef.FOLDER)
	for key: String in PACKS[title]["moments"]:
		var path := SoundDef.FOLDER + key + ".tres"
		if FileAccess.file_exists(path):
			continue
		var from: Array = PACKS[title]["moments"][key]
		var made := SoundDef.new()
		made.name = key.capitalize()
		made.group = from[0]
		made.about = from[1]
		for property: String in from[3]:
			made.set(property, from[3][property])
		for sound in _sounds(from[2]):
			var name := Ear.free_name(key)
			if Ear.write(sound, name) == "":
				made.files.append(sound)
		ResourceSaver.save(made, path)
		made.take_over_path(path)
		count += 1
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	return count


## [kind, changes, how many of it] or ["tunes", [[number, scale, tempo], ...]]
static func _sounds(from: Array) -> Array[AudioStreamWAV]:
	var result: Array[AudioStreamWAV] = []
	if from[0] == "tunes":
		for each: Array in from[1]:
			var tune := Tune.by_chance(each[0], each[1], each[2], 8, false)
			tune["loop"] = false
			result.append(Tune.make(tune))
		return result
	var record: Dictionary = MadeLists.record(SoundLists.KINDS, from[0])
	var settings := Synth.full((record if record else SoundLists.KINDS["first"][from[0]]).merged(from[1], true))
	result.append(Synth.make(settings))
	for i in (from[2] - 1 if from.size() > 2 else 0):
		result.append(Synth.make(Synth.vary(settings)))
	return result
