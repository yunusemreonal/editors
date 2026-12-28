@tool
class_name TalkLists
## Lists behind the conversations. They are only the beginning: change, add and delete in Talks > Definitions.

const LOOKS := {
	"file": "talk_looks", "title": "Looks of the window", "least": 1,
	"used_in": [["TalkDef", "look"], ["TalkBlock", "look"], ["CharacterDef", "look"]],
	"about": "The first one is the usual one. A box, a conversation, its kind or a character can ask for another; the first of these that does wins. The window itself is mechanics/dialogue/talk_box.tscn.",
	"first": {
		"usual": {"name": "Usual"},
		"thought": {"name": "Thought", "frame": "InnerPanel", "face": "none", "named": false, "speed": 70.0, "place": "middle", "width": 620.0},
		"sign": {"name": "Sign or letter", "face": "none", "named": false, "speed": 0.0, "place": "middle", "width": 560.0},
		"right": {"name": "Face on the right", "face": "right"},
	},
	"columns": [
		{"key": "place", "title": "Where", "type": "choice", "start": "", "options": {"": "As in the scene of the window", "bottom": "At the bottom", "middle": "In the middle", "top": "At the top"}},
		{"key": "width", "title": "Width", "type": "number", "start": 0.0, "low": 0.0, "high": 4000.0, "step": 10.0, "unit": "pixels", "tip": "0: as in the scene of the window"},
		{"key": "face", "title": "The face", "type": "choice", "start": "left", "options": {"left": "On the left", "right": "On the right", "none": "Not shown"}},
		{"key": "face_size", "title": "Size of the face", "type": "number", "start": 0.0, "low": 0.0, "high": 1000.0, "step": 8.0, "unit": "pixels", "tip": "0: as in the scene of the window"},
		{"key": "named", "title": "Shows the name", "type": "flag", "start": true},
		{"key": "speed", "title": "Speed of the words", "type": "number", "start": 100.0, "low": 0.0, "high": 1000.0, "step": 5.0, "unit": "%", "tip": "0: all at once"},
		{"key": "voice", "title": "The voice is heard", "type": "flag", "start": true},
		{"key": "frame", "title": "Frame", "type": "choice", "start": "", "options": {"": "As in the scene of the window", "WindowPanel": "Window", "InnerPanel": "Inner panel", "none": "None"}},
		{"key": "color", "title": "Tint", "type": "color", "start": Color.WHITE},
		{"key": "scene", "title": "Another window", "type": "scene", "start": null, "tip": "A copy of talk_box.tscn that you changed"},
	],
}

const KINDS := {
	"file": "talk_kinds", "title": "Kinds of conversations", "used_in": [["TalkDef", "kind"]],
	"about": "For order in the list, and for what all conversations of a kind have in common.",
	"first": {
		"small_talk": {"name": "Small talk", "color": Color("#8fb573")}, "story": {"name": "Story", "color": Color("#c48ad0"), "priority": 5}, "quest": {"name": "Quest", "color": Color("#e8c94a"), "priority": 3},
		"shop": {"name": "Shop", "color": Color("#d9a14f"), "mark": ""},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#8d8d8d")},
		{"key": "priority", "title": "Priority added", "type": "number", "start": 0, "low": -100, "high": 100, "step": 1},
		{"key": "mark", "title": "Mark over the character", "type": "text", "start": "!", "tip": "While it was not had yet. Empty: no mark"},
		{"key": "mark_color", "title": "Color of the mark", "type": "color", "start": Color(0.97, 0.81, 0.3)},
		{"key": "look", "title": "Look of the window", "type": "one", "start": "", "list": LOOKS, "none": "The usual one"},
	],
}

const BEGINS := {
	"file": "talk_begins", "title": "How a conversation begins", "used_in": [["TalkDef", "begins"]], "least": 1,
	"about": "Those that begin by themselves come at most once a day.",
	"first": {
		"talk": {"name": "The player talks to them", "when": "talk"},
		"near": {"name": "They speak first when the player comes near", "when": "near"},
		"itself": {"name": "By itself, as soon as it is possible", "when": "itself"},
		"morning": {"name": "In the morning, after sleeping", "when": "morning"},
		"code": {"name": "Only from the code", "when": "code"},
	},
	"columns": [
		{"key": "when", "title": "Begins", "type": "choice", "start": "talk", "again": true,
			"options": {"talk": "When the player talks to them", "near": "When the player is near them", "itself": "As soon as it is possible", "morning": "After sleeping", "code": "From the code"}},
		{"key": "far", "title": "Near is", "type": "number", "start": 90.0, "low": 0.0, "high": 10000.0, "step": 5.0, "unit": "pixels", "only": ["when", ["near"]]},
	],
}

const REPEATS := {
	"file": "talk_repeats", "title": "How often a conversation comes", "used_in": [["TalkDef", "repeat"]], "least": 1,
	"about": "The first one is the usual one.",
	"first": {
		"always": {"name": "Again and again"}, "once": {"name": "Once per game", "times": 1, "sign": "1×"}, "daily": {"name": "Once a day", "days": 1, "sign": "1×/day"},
		"weekly": {"name": "Once in 7 days", "days": 7, "sign": "1×/7"},
	},
	"columns": [
		{"key": "times", "title": "At most", "type": "number", "start": 0, "low": 0, "high": 10000, "step": 1, "unit": "times per game", "tip": "0: no limit"},
		{"key": "days", "title": "Again after", "type": "number", "start": 0, "low": 0, "high": 10000, "step": 1, "unit": "days", "tip": "0: at once"},
		{"key": "sign", "title": "Sign in the list", "type": "text", "start": ""},
	],
}

const BOXES := {
	"file": "talk_boxes", "title": "Kinds of boxes", "used_in": [["TalkBlock", "kind"]], "least": 1,
	"about": "The boxes a conversation is made of. Several kinds can do the same and look different.",
	"first": {
		"talk": {"name": "Talk", "does": "talk", "about": "Something is said"},
		"check": {"name": "Check", "does": "check", "color": Color("#7a6bb0"), "about": "Says nothing; the conversation takes a different way depending on the values of the game"},
		"chance": {"name": "Chance", "does": "chance", "color": Color("#b0786b"), "about": "One of the ways by chance; a way with weight 2 comes twice as often"},
		"turns": {"name": "Turns", "does": "turns", "color": Color("#6b9cb0"), "about": "The first way the first time, the second way the next time..."},
		"change": {"name": "Change", "does": "change", "color": Color("#6bb083"), "about": "Only changes values and goes on"},
		"other": {"name": "Other conversation", "does": "other", "color": Color("#b09a6b"), "about": "Goes on in another conversation, and comes back if it leads somewhere"},
		"narrator": {"name": "Narrator", "does": "talk", "color": Color("#777777"), "silent": true, "look": "thought", "about": "Words that nobody says"},
	},
	"columns": [
		{"key": "does", "title": "Does", "type": "choice", "start": "talk", "again": true,
			"options": {"talk": "Shows words and answers", "check": "Takes the first way that is open", "chance": "Takes a way by chance", "turns": "Takes the ways in turn", "change": "Only changes values", "other": "Goes to another conversation"}},
		{"key": "color", "title": "Color", "type": "color", "start": Color("#777777"), "tip": "Boxes in which somebody speaks have the color of the character."},
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "silent", "title": "New lines are said by nobody", "type": "flag", "start": false, "only": ["does", ["talk"]]},
		{"key": "look", "title": "Look of the window", "type": "one", "start": "", "list": LOOKS, "none": "The usual one", "only": ["does", ["talk"]]},
	],
}

const TONES := {
	"file": "answer_tones", "title": "Kinds of answers", "used_in": [["TalkAnswer", "tone"]],
	"about": "So that the player sees at once what an answer is like.",
	"first": {
		"kind": {"name": "Kind", "color": Color("#7fc46a")}, "rude": {"name": "Rude", "color": Color("#d9705f")}, "shop": {"name": "Buy or sell", "color": Color("#d9a14f")}, "leave": {"name": "Leave", "color": Color("#9a9a9a")},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color.WHITE},
		{"key": "icon", "title": "Picture", "type": "icon", "start": ""},
		{"key": "before", "title": "Written before it", "type": "text", "start": ""},
	],
}

const LOCKS := {
	"file": "answer_locks", "title": "Answers that cannot be chosen", "used_in": [["TalkAnswer", "locked"]], "least": 1,
	"about": "What the player sees of an answer whose conditions do not hold. The first one is the usual one.",
	"first": {
		"hidden": {"name": "hidden", "seen": false}, "grey": {"name": "shown in grey"}, "why": {"name": "shown in grey, with the reason", "text": "{answer}  ({why})"}, "secret": {"name": "shown as ???", "text": "???"},
	},
	"columns": [
		{"key": "seen", "title": "Is seen", "type": "flag", "start": true},
		{"key": "text", "title": "As", "type": "text", "start": "{answer}", "tip": "{answer} the words, {why} the conditions that do not hold"},
	],
}

const EFFECTS := {
	"file": "talk_effects", "title": "Effects in the words", "used_in": [],
	"about": "In the { } menu above a line. They are put around the selected words. [pause=0.5] waits half a second, [speed=0.5] goes on at half the speed; all other marks are those of Godot (BBCode).",
	"first": {
		"bold": {"name": "Bold", "before": "[b]", "after": "[/b]"}, "shaking": {"name": "Shaking", "before": "[shake]", "after": "[/shake]"}, "waving": {"name": "Waving", "before": "[wave]", "after": "[/wave]"},
		"red": {"name": "Red", "before": "[color=#c0392b]", "after": "[/color]"}, "big": {"name": "Big", "before": "[font_size=30]", "after": "[/font_size]"}, "rainbow": {"name": "Rainbow", "before": "[rainbow]", "after": "[/rainbow]"},
		"slow": {"name": "Slow", "before": "[speed=0.35]", "after": "[speed=1]"}, "pause": {"name": "Pause", "before": "[pause=0.6]"},
	},
	"columns": [
		{"key": "before", "title": "Before the words", "type": "text", "start": ""},
		{"key": "after", "title": "After the words", "type": "text", "start": ""},
	],
}

const WORDS := {
	"file": "talk_words", "title": "Own words", "used_in": [],
	"about": "A word that is written in one place and used everywhere: {village} in a line shows its text. Good for names that may still change.",
	"first": {},
	"columns": [{"key": "text", "title": "Text", "type": "text", "start": ""}],
}

const TEXTS := {
	"file": "talk_texts", "title": "Texts of the window", "fixed": true, "used_in": [],
	"about": "In braces: {number}, {answer}, {seconds}.",
	"first": {
		"answer": {"name": "{number}.  {answer}", "about": "One answer"},
		"time": {"name": "{seconds}", "about": "Seconds left to answer"},
	},
	"columns": [{"key": "about", "title": "Where", "type": "text", "start": ""}],
}


static func does(block: Resource) -> String:
	return str(MadeLists.value(BOXES, block.kind, "does"))


static func first_of(list: Dictionary) -> String:
	var all := MadeLists.records(list).keys()
	return all[0] if all else ""
