@tool
class_name ResearchLists
## The lists of the research that can be changed in Tech > Definitions. What is written here is only what they start with;
## a changed list is in res://definitions/. Read with MadeLists.value(ResearchLists.BRANCHES, "industry", "speed").

const BRANCHES := {
	"file": "tech_branches", "title": "Branches", "used_in": [["TechDef", "branch"]],
	"about": "Parts of the tree: industry, army... The player can look at one of them alone. A branch can be faster or cheaper than the others.",
	"first": {},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#9a9a9a")},
		{"key": "icon", "title": "Picture", "type": "icon", "start": null},
		{"key": "speed", "title": "Speed", "type": "number", "start": 1.0, "low": 0.0, "high": 20.0, "step": 0.05, "unit": "× usual",
			"tip": "research_speed in game/values.gd is the usual speed."},
		{"key": "cost", "title": "Costs", "type": "number", "start": 1.0, "low": 0.0, "high": 20.0, "step": 0.05, "unit": "× written"},
		{"key": "places", "title": "Most at once", "type": "number", "start": 0, "low": 0, "high": 20, "step": 1, "tip": "0: no limit of its own, only research_places."},
		{"key": "about", "title": "Explanation for the player", "type": "long", "start": ""},
	],
}

const ERAS := {
	"file": "tech_eras", "title": "Eras", "used_in": [["TechDef", "era"]],
	"about": "Ages of the game, in this order. Technologies of an era can only begin when the era has. Technologies without an era are never held back.",
	"first": {},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#9a9a9a")},
		{"key": "icon", "title": "Picture", "type": "icon", "start": null},
		{"key": "known", "title": "Begins when this many of the era before are known", "type": "number", "start": 0, "low": 0, "high": 100, "step": 1},
		{"key": "day", "title": "Not before this day of the game", "type": "number", "start": 0, "low": 0, "high": 100000, "step": 1},
		{"key": "event", "title": "Event when it begins", "type": "one", "things": "EventDef", "start": ""},
		{"key": "about", "title": "Explanation for the player", "type": "long", "start": ""},
	],
}

const FEATURES := {
	"file": "tech_features", "title": "Abilities to unlock", "used_in": [["TechDef", "unlocks", "feature:"]],
	"about": "Things to unlock that have no file of their own: night battles, trade, a new screen... Your code asks: research.is_open(\"feature:trade\")",
	"first": {},
	"columns": [
		{"key": "icon", "title": "Picture", "type": "icon", "start": null},
		{"key": "about", "title": "Explanation for the player", "type": "long", "start": ""},
	],
}

const UNLOCKS := {
	"file": "tech_unlocks", "title": "Kinds of things to unlock", "least": 1, "used_in": [],
	"about": "What technologies can unlock. A new kind needs a folder of files, or a list from Definitions; the game asks with its key: research.why_locked(\"unit:cannon\")",
	"first": {
		"machine": {"name": "Machines", "folder": "res://mechanics/factory/machines/"},
		"building": {"name": "Buildings", "folder": "res://mechanics/factory/buildings/"},
		"part": {"name": "Conveyors and gates", "list": "res://mechanics/factory/defs/factory_lists.gd:PARTS"},
		"unit": {"name": "Units", "folder": "res://mechanics/army/units/"},
		"feature": {"name": "Abilities", "list": "res://mechanics/research/defs/research_lists.gd:FEATURES"},
	},
	"columns": [
		{"key": "folder", "title": "Folder with the files", "type": "text", "start": "", "tip": "res://mechanics/ships/"},
		{"key": "list", "title": "or a list", "type": "text", "start": "", "tip": "Script and name of the constant: res://my_lists.gd:SPELLS"},
	],
}

## How a technology looks in the tree. The keys are fixed: Research.state_of() gives them.
const STATES := {
	"file": "tech_states", "title": "Looks of the boxes", "fixed": true, "used_in": [],
	"about": "Colors and words for every state a technology can be in, in the Research window of the game.",
	"first": {
		"known": {"name": "Known", "color": Color("#8fae5d")},
		"current": {"name": "Being researched", "color": Color("#e0a23a")},
		"queued": {"name": "In the queue", "color": Color("#e6cf8a")},
		"open": {"name": "Can begin", "color": Color("#f0e2bd")},
		"later": {"name": "Something is needed first", "color": Color("#c4b18b"), "ink": Color("#7a6547"), "picture": 0.6},
		"blocked": {"name": "Not possible any more", "color": Color("#a88a80"), "ink": Color("#5d4038"), "picture": 0.4},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#f0e2bd")},
		{"key": "ink", "title": "Color of the words", "type": "color", "start": Color("#2e1d10")},
		{"key": "picture", "title": "Strength of the picture", "type": "number", "start": 1.0, "low": 0.0, "high": 1.0, "step": 0.05},
	],
}
