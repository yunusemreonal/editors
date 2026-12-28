@tool
class_name SoundLists
## The lists of the sounds that can be changed in Sounds > Definitions. What is written here is only what they start with;
## a changed list is in res://definitions/.

const CHANNELS := {
	"file": "sound_channels", "title": "Channels", "least": 1, "used_in": [["SoundDef", "channel"]],
	"about": "Every sound goes through a channel. Each has its own volume and room; a slider in the game's settings can belong to it: Sounds.set_volume(\"Music\", 50)",
	"first": {"Sound": {"name": "Sound"}, "Music": {"name": "Music"}},
	"columns": [
		{"key": "volume", "title": "Volume", "type": "number", "start": 100.0, "low": 0, "high": 200, "step": 1, "unit": "%", "tip": "Together with the slider of the player"},
		{"key": "slider", "title": "Slider in the settings of the game", "type": "flag", "start": true},
		{"key": "into", "title": "Goes through", "type": "choice", "records": "sound_channels", "none": "Nothing else", "start": "", "tip": "Another channel; its volume and room count too"},
		{"key": "most", "title": "Sounds at once", "type": "number", "start": 0, "low": 0, "high": 64, "step": 1, "tip": "0: only sounds_at_once in game/values.gd"},
		{"key": "room", "title": "Echo of a big room", "type": "number", "start": 0.0, "low": 0, "high": 1, "step": 0.05},
		{"key": "muffle", "title": "Muffled, as behind a wall", "type": "number", "start": 0.0, "low": 0, "high": 1, "step": 0.05},
		{"key": "quieter", "title": "Becomes quieter by", "type": "number", "start": 0.0, "low": 0, "high": 100, "step": 5, "unit": "%"},
		{"key": "while", "title": "while something plays in", "type": "choice", "records": "sound_channels", "none": "(no channel)", "start": "", "tip": "Music becomes quieter while voices are heard"},
		{"key": "pauses", "title": "Stands still while the game is paused", "type": "flag", "start": false, "tip": "get_tree().paused"},
	],
}

const GROUPS := {
	"file": "sound_groups", "title": "Groups", "used_in": [["SoundDef", "group"]],
	"about": "Only to keep order in the list: interface, factory, battle... The volume counts for all sounds of the group.",
	"first": {},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#9a9a9a")},
		{"key": "volume", "title": "Volume", "type": "number", "start": 100.0, "low": 0, "high": 200, "step": 1, "unit": "%"},
	],
}

## The settings of the Sound Maker are the number columns of this list, with their limits.
const KINDS := {
	"file": "sound_kinds", "title": "Kinds of made sounds", "least": 1, "used_in": [],
	"about": "What the Sound Maker begins with, and the instruments of the Tune Maker. \"Keep as a kind\" in the Sound Maker adds the sound you made.",
	"first": {
		"click": {"name": "Click", "wave": "triangle", "pitch": 900.0, "slide": -2.0, "hold": 0.0, "fall": 0.05, "rise": 0.001},
		"tick": {"name": "Tick", "wave": "noise", "pitch": 1800.0, "hold": 0.0, "fall": 0.03, "rise": 0.001, "muffle": 0.3, "tunes": "drum"},
		"pop": {"name": "Pop", "wave": "sine", "pitch": 320.0, "slide": 3.5, "hold": 0.02, "fall": 0.07},
		"coin": {"name": "Coin", "wave": "triangle", "pitch": 1050.0, "jump": 1.5, "jump_at": 0.25, "hold": 0.08, "fall": 0.3, "echo": 0.15},
		"hammer": {"name": "Hammer", "wave": "triangle", "pitch": 190.0, "slide": -2.0, "hold": 0.0, "fall": 0.14, "noise": 0.45, "muffle": 0.35, "rise": 0.001, "repeat": 2.0},
		"thud": {"name": "Thud", "wave": "sine", "pitch": 120.0, "slide": -1.5, "hold": 0.02, "fall": 0.2, "noise": 0.25, "muffle": 0.6, "rise": 0.001, "tunes": "drum"},
		"swoosh": {"name": "Swoosh", "wave": "noise", "pitch": 900.0, "rise": 0.12, "hold": 0.03, "fall": 0.18, "muffle": 0.65},
		"success": {"name": "Success", "wave": "triangle", "pitch": 523.0, "jump": 1.5, "jump_at": 0.35, "hold": 0.2, "fall": 0.45, "echo": 0.3},
		"error": {"name": "Error", "wave": "square", "pitch": 170.0, "slide": -0.4, "hold": 0.08, "fall": 0.08, "muffle": 0.6, "repeat": 2.0},
		"alarm": {"name": "Alarm", "wave": "triangle", "pitch": 620.0, "jump": 1.25, "jump_at": 0.5, "hold": 0.3, "fall": 0.05, "repeat": 3.0},
		"bell": {"name": "Bell", "wave": "sine", "pitch": 1250.0, "hold": 0.0, "fall": 1.6, "rise": 0.001, "wobble": 0.004, "wobble_speed": 6.0, "echo": 0.25},
		"whistle": {"name": "Whistle", "wave": "triangle", "pitch": 620.0, "jump": 1.12, "jump_at": 0.3, "rise": 0.08, "hold": 0.7, "fall": 0.35, "noise": 0.12, "wobble": 0.01, "wobble_speed": 14.0, "echo": 0.3},
		"machine": {"name": "Machine", "wave": "saw", "pitch": 62.0, "hold": 1.0, "noise": 0.25, "muffle": 0.85, "wobble": 0.05, "wobble_speed": 6.0, "loop": true},
		"explosion": {"name": "Explosion", "wave": "noise", "pitch": 500.0, "slide": -1.2, "rise": 0.001, "hold": 0.08, "fall": 1.1, "muffle": 0.55, "echo": 0.2},
		"drop": {"name": "Drop", "wave": "sine", "pitch": 500.0, "slide": 4.0, "rise": 0.001, "hold": 0.0, "fall": 0.12, "echo": 0.35},
		"step": {"name": "Footstep", "wave": "noise", "pitch": 420.0, "rise": 0.002, "hold": 0.0, "fall": 0.08, "muffle": 0.7},
		"bird": {"name": "Bird", "wave": "sine", "pitch": 2100.0, "slide": 1.5, "jump": 0.8, "jump_at": 0.5, "rise": 0.01, "hold": 0.03, "fall": 0.08, "wobble": 0.06, "wobble_speed": 28.0, "repeat": 3.0},
		"wind": {"name": "Wind", "wave": "noise", "pitch": 700.0, "hold": 2.0, "muffle": 0.92, "loop": true},
		"string": {"name": "Plucked string", "wave": "rich", "pitch": 330.0, "rise": 0.002, "hold": 0.0, "fall": 0.7, "muffle": 0.45, "tunes": "notes"},
		"flute": {"name": "Flute", "wave": "hollow", "pitch": 523.0, "rise": 0.05, "hold": 0.2, "fall": 0.15, "noise": 0.03, "wobble": 0.006, "wobble_speed": 5.5, "tunes": "notes"},
		"organ": {"name": "Organ", "wave": "organ", "pitch": 262.0, "rise": 0.04, "hold": 0.4, "fall": 0.2, "tunes": "notes"},
		"bass": {"name": "Bass", "wave": "triangle", "pitch": 98.0, "rise": 0.005, "hold": 0.1, "fall": 0.35, "muffle": 0.4, "tunes": "notes"},
	},
	"columns": [
		{"key": "wave", "title": "Wave", "type": "choice", "list": WAVES, "start": "sine"},
		{"key": "pitch", "title": "Pitch", "type": "number", "start": 440.0, "low": 40.0, "high": 3000.0, "step": 1.0},
		{"key": "slide", "title": "Pitch slides", "type": "number", "start": 0.0, "low": -4.0, "high": 4.0, "step": 0.05},
		{"key": "jump", "title": "Second note", "type": "number", "start": 1.0, "low": 0.25, "high": 3.0, "step": 0.01},
		{"key": "jump_at", "title": "Second note starts at", "type": "number", "start": 0.0, "low": 0.0, "high": 1.0, "step": 0.01},
		{"key": "wobble", "title": "Wobble", "type": "number", "start": 0.0, "low": 0.0, "high": 0.5, "step": 0.001},
		{"key": "wobble_speed", "title": "Wobble speed", "type": "number", "start": 8.0, "low": 1.0, "high": 40.0, "step": 0.5},
		{"key": "rise", "title": "Fade in", "type": "number", "start": 0.005, "low": 0.0, "high": 1.0, "step": 0.001},
		{"key": "hold", "title": "Length", "type": "number", "start": 0.05, "low": 0.0, "high": 2.0, "step": 0.01},
		{"key": "fall", "title": "Fade out", "type": "number", "start": 0.15, "low": 0.01, "high": 2.0, "step": 0.01},
		{"key": "noise", "title": "Roughness", "type": "number", "start": 0.0, "low": 0.0, "high": 1.0, "step": 0.01},
		{"key": "muffle", "title": "Muffled", "type": "number", "start": 0.0, "low": 0.0, "high": 1.0, "step": 0.01},
		{"key": "echo", "title": "Echo", "type": "number", "start": 0.0, "low": 0.0, "high": 0.8, "step": 0.01},
		{"key": "echo_time", "title": "Echo comes after", "type": "number", "start": 0.13, "low": 0.02, "high": 0.6, "step": 0.01},
		{"key": "repeat", "title": "Times", "type": "number", "start": 1.0, "low": 1.0, "high": 8.0, "step": 1.0},
		{"key": "wait", "title": "Starts after", "type": "number", "start": 0.0, "low": 0.0, "high": 2.0, "step": 0.01},
		{"key": "loud", "title": "Loudness of the layer", "type": "number", "start": 1.0, "low": 0.0, "high": 1.0, "step": 0.01},
		{"key": "loop", "title": "Keeps going (for Sounds.loop)", "type": "flag", "start": false},
		{"key": "tunes", "title": "Instrument for tunes", "type": "choice", "start": "", "options": {"": "No", "notes": "Yes, plays notes", "drum": "Yes, a drum (always the same pitch)"}},
	],
}

const WAVES := {
	"file": "sound_waves", "title": "Waves", "least": 1, "used_in": [],
	"about": "The raw material of made sounds. Overtones are the same wave 2, 3, 4... times as high, mixed in.",
	"first": {
		"sine": {"name": "Soft (sine)", "base": "sine"},
		"triangle": {"name": "Hollow (triangle)", "base": "triangle"},
		"square": {"name": "Retro (square)", "base": "square"},
		"saw": {"name": "Buzzing (saw)", "base": "saw"},
		"noise": {"name": "Noise", "base": "noise"},
		"organ": {"name": "Organ", "base": "sine", "over2": 0.6, "over3": 0.25, "over4": 0.35, "over6": 0.15},
		"rich": {"name": "String", "base": "sine", "over2": 0.5, "over3": 0.35, "over4": 0.22, "over5": 0.15, "over6": 0.1},
		"hollow": {"name": "Reed", "base": "sine", "over3": 0.3, "over5": 0.12},
	},
	"columns": [
		{"key": "base", "title": "Shape", "type": "choice", "start": "sine", "options": {"sine": "Sine", "triangle": "Triangle", "square": "Square", "saw": "Saw", "noise": "Noise"}},
		{"key": "width", "title": "Width of a square", "type": "number", "start": 0.5, "low": 0.05, "high": 0.95, "step": 0.05, "only": ["base", ["square"]]},
		{"key": "over2", "title": "2 × as high", "type": "number", "start": 0.0, "low": 0, "high": 1, "step": 0.05},
		{"key": "over3", "title": "3 ×", "type": "number", "start": 0.0, "low": 0, "high": 1, "step": 0.05},
		{"key": "over4", "title": "4 ×", "type": "number", "start": 0.0, "low": 0, "high": 1, "step": 0.05},
		{"key": "over5", "title": "5 ×", "type": "number", "start": 0.0, "low": 0, "high": 1, "step": 0.05},
		{"key": "over6", "title": "6 ×", "type": "number", "start": 0.0, "low": 0, "high": 1, "step": 0.05},
	],
}

const SCALES := {
	"file": "sound_scales", "title": "Scales", "least": 1, "used_in": [],
	"about": "Notes that fit together, for the Tune Maker: half tones above the first one.",
	"first": {
		"major": {"name": "Bright (major)", "notes": "0 2 4 5 7 9 11"},
		"minor": {"name": "Sad (minor)", "notes": "0 2 3 5 7 8 10"},
		"five": {"name": "Calm (five notes)", "notes": "0 2 4 7 9"},
		"old": {"name": "Old times (dorian)", "notes": "0 2 3 5 7 9 10"},
		"tense": {"name": "Dangerous (harmonic minor)", "notes": "0 2 3 5 7 8 11"},
	},
	"columns": [{"key": "notes", "title": "Notes", "type": "text", "start": "0 2 4 5 7 9 11"}],
}
