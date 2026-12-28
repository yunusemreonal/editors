@tool
class_name EventLists
## The lists of the events that can be changed in Events > Definitions. What is written here is only what they start with;
## a changed list is in res://definitions/. Read with MadeLists.value(EventLists.KINDS, "disaster", "between").

## How an event is shown. The starts of the columns are the usual window.
const LOOKS := {
	"file": "event_looks", "title": "Looks", "used_in": [["EventDef", "look"]],
	"about": "Ways to show an event. A look that does not stop the game lets the player answer later. As a message it asks nothing: the first choice happens by itself.",
	"first": {
		"window": {"name": "Window"},
		"poster": {"name": "Big picture", "picture_at": "above", "picture": 110, "width": 300},
		"side": {"name": "At the side", "place": "right", "stops": false, "dark": 0.0, "width": 180, "picture": 32},
		"message": {"name": "Message", "place": "message", "stops": false, "dark": 0.0},
	},
	"columns": [
		{"key": "place", "title": "Where", "type": "choice", "start": "middle", "again": true, "options": {"middle": "In the middle", "left": "Left", "right": "Right", "top": "Top", "bottom": "Bottom", "message": "A short message in the corner"}},
		{"key": "stops", "title": "Stops the game", "type": "flag", "start": true, "only": ["place", ["middle", "left", "right", "top", "bottom"]]},
		{"key": "dark", "title": "Darkness behind it", "type": "number", "start": 0.45, "low": 0.0, "high": 1.0, "step": 0.05, "only": ["place", ["middle", "left", "right", "top", "bottom"]]},
		{"key": "width", "title": "Width", "type": "number", "start": 260, "low": 100, "high": 600, "step": 5, "only": ["place", ["middle", "left", "right", "top", "bottom"]]},
		{"key": "picture_at", "title": "Picture", "type": "choice", "start": "left", "options": {"left": "Left of the text", "right": "Right of the text", "above": "Above the text", "none": "Not shown"}, "only": ["place", ["middle", "left", "right", "top", "bottom"]]},
		{"key": "picture", "title": "Size of the picture", "type": "number", "start": 56, "low": 8, "high": 400, "step": 1, "only": ["place", ["middle", "left", "right", "top", "bottom"]]},
		{"key": "sound", "title": "Sound", "type": "one", "sounds": true, "start": "event_opens"},
	],
}

const KINDS := {
	"file": "event_kinds", "title": "Kinds of events", "used_in": [["EventDef", "kind"]],
	"about": "Disasters, offers, letters... A kind can come more often than others, and can keep a distance of its own between two of them.",
	"first": {},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#9a9a9a")},
		{"key": "icon", "title": "Picture", "type": "icon", "start": null, "tip": "Used for events that have no picture of their own"},
		{"key": "look", "title": "Look", "type": "one", "list": LOOKS, "none": "The usual window", "start": ""},
		{"key": "often", "title": "By chance", "type": "number", "start": 1.0, "low": 0.0, "high": 20.0, "step": 0.05, "unit": "× as often"},
		{"key": "between", "title": "At least this long between two", "type": "number", "start": 0, "low": 0, "high": 5000, "step": 1, "unit": "days"},
		{"key": "sound", "title": "Sound", "type": "one", "sounds": true, "start": ""},
	],
}

const MARKS := {
	"file": "event_marks", "title": "Things to remember",
	"used_in": [["EventEffect", "value", "mark:"], ["EventEffect", "per", "mark:"], ["EventCondition", "value", "mark:"]],
	"about": "Numbers only the story knows: did they help the merchant, how angry are the workers... Choices change them, conditions ask for them. In texts: {mark:key}",
	"first": {},
	"columns": [
		{"key": "start", "title": "At the start", "type": "number", "start": 0.0, "low": -100000, "high": 100000, "step": 1},
		{"key": "low", "title": "Never under", "type": "number", "start": -100000.0, "low": -100000, "high": 100000, "step": 1},
		{"key": "high", "title": "Never over", "type": "number", "start": 100000.0, "low": -100000, "high": 100000, "step": 1},
		{"key": "icon", "title": "Picture", "type": "icon", "start": null},
		{"key": "about", "title": "Note to yourself", "type": "long", "start": ""},
	],
}

const WORDS := {
	"file": "event_words", "title": "Words for texts", "used_in": [],
	"about": "{key} in a text becomes one of these, by chance. Always there: {country}, {days_passed} and every value of the game, like {money} or {item:lumber}.",
	"first": {},
	"columns": [
		{"key": "list", "title": "One per line", "type": "long", "start": ""},
		{"key": "keep", "title": "The same one for the whole game", "type": "flag", "start": false},
	],
}

## Everything conditions can look at and choices can change, apart from the variables in game/values.gd.
const SOURCES := {
	"file": "event_sources", "title": "What events can reach", "used_in": [],
	"about": "Groups of things for conditions and changes. A new group needs a folder of files or a list, a node next to Events in the game, and the functions of that node: how many(key) and change(key, by).",
	"first": {
		"item": {"name": "Items", "folder": "res://mechanics/factory/items/", "node": "Buildings", "read": "total_of", "change": "change_total", "price": true},
		"building": {"name": "Number of buildings", "folder": "res://mechanics/factory/buildings/", "node": "Buildings", "read": "count_of"},
		"tech": {"name": "Technologies", "folder": "res://mechanics/research/techs/", "node": "Research", "read": "level_of", "change": "give"},
		"unit": {"name": "Units", "folder": "res://mechanics/army/units/", "node": "Army", "read": "count_of", "change": "give"},
		"mark": {"name": "Things to remember", "list": "res://mechanics/events/defs/event_lists.gd:MARKS", "node": "Events", "read": "mark_of", "change": "change_mark"},
	},
	"columns": [
		{"key": "folder", "title": "Folder with the files", "type": "text", "start": ""},
		{"key": "list", "title": "or a list", "type": "text", "start": "", "tip": "Script and name of the constant: res://my_lists.gd:SPELLS"},
		{"key": "node", "title": "Node that knows them", "type": "text", "start": "", "tip": "Name of a node next to Events in the game"},
		{"key": "read", "title": "Function: how many", "type": "text", "start": "", "tip": "func count_of(key: String) -> int"},
		{"key": "change", "title": "Function: change", "type": "text", "start": "", "tip": "func give(key: String, by: int) -> int: returns how much really changed. Empty: only for conditions."},
		{"key": "whole", "title": "Whole numbers only", "type": "flag", "start": true},
		{"key": "price", "title": "Things can be paid with it", "type": "flag", "start": false},
	],
}

## Words of the window itself. The keys are fixed.
const TEXTS := {
	"file": "event_texts", "title": "Words of the window", "fixed": true, "used_in": [],
	"about": "What the window of an event says by itself. The name is what the player reads.",
	"first": {
		"ok": {"name": "OK", "about": "The button of an event without choices"},
		"continue": {"name": "Continue", "about": "The button under the text after a choice"},
		"nothing": {"name": "There is nothing we can do", "about": "The button when no choice can be picked"},
		"not_enough": {"name": "Not enough: {what}", "about": "Why a choice cannot be picked"},
		"luck": {"name": "The rest is luck", "about": "On a choice that ends in different ways"},
		"days_left": {"name": "{days} days left to answer", "about": "Under an event that does not wait forever"},
	},
	"columns": [{"key": "about", "title": "Where it is", "type": "text", "start": ""}],
}


static func text(key: String) -> String:
	return MadeLists.title(TEXTS, key)
