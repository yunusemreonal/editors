@tool
class_name CharacterLists
## Lists behind the characters. They are only the beginning: change, add and delete in Characters > Definitions.

const KINDS := {
	"file": "character_kinds", "title": "Kinds of characters", "used_in": [["CharacterDef", "kind"]],
	"about": "Characters are listed under these headings.",
	"first": {
		"villagers": {"name": "Villagers", "color": Color("#8fb573")}, "merchants": {"name": "Merchants", "color": Color("#d9a14f")}, "strangers": {"name": "Strangers", "color": Color("#9a8fc4")},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#8d8d8d")},
		{"key": "icon", "title": "Picture", "type": "icon", "start": ""},
		{"key": "gifts", "title": "Can be given gifts", "type": "flag", "start": true},
		{"key": "mark", "title": "A mark over them when they have news", "type": "flag", "start": true},
	],
}

const MOODS := {
	"file": "moods", "title": "Moods", "used_in": [["TalkLine", "mood"], ["GiftWords", "mood"], ["CharacterDef", "faces"]], "least": 1,
	"about": "Every line of a conversation has one. Each character can have a picture for each mood; the first mood is used where a picture is missing.",
	"first": {
		"normal": {"name": "Normal"}, "happy": {"name": "Happy", "color": Color("#f2c94c")}, "sad": {"name": "Sad", "color": Color("#6a8fb8")},
		"surprised": {"name": "Surprised", "color": Color("#c48ad0")}, "angry": {"name": "Angry", "color": Color("#d0614f")}, "worried": {"name": "Worried", "color": Color("#7fa08a")},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#8d8d8d"), "tip": "Only in the editor"},
		{"key": "instead", "title": "Without a picture show", "type": "one", "start": "", "records": "moods", "none": "The first mood"},
		{"key": "speed", "title": "Speed of the words", "type": "number", "start": 100.0, "low": 5.0, "high": 1000.0, "step": 5.0, "unit": "%"},
		{"key": "pitch", "title": "Height of the voice", "type": "number", "start": 100.0, "low": 20.0, "high": 400.0, "step": 5.0, "unit": "%"},
		{"key": "shake", "title": "The picture shakes", "type": "number", "start": 0.0, "low": 0.0, "high": 40.0, "step": 0.5, "unit": "pixels"},
	],
}

const OUTFITS := {
	"file": "outfits", "title": "Clothes", "used_in": [["CharacterDef", "bodies"], ["DayPlan", "outfit"]],
	"about": "Other figures of the same character, for the scenes. A plan can ask for one; one with a season is worn by itself then.",
	"first": {"winter": {"name": "Winter clothes", "season": "winter"}, "festival": {"name": "Festival clothes"}, "work": {"name": "Work clothes"}},
	"columns": [{"key": "season", "title": "Worn by itself in", "type": "one", "start": "", "list": CalendarLists.SEASONS, "none": "No season"}],
}

const WAYS := {
	"file": "ways_to_be", "title": "Ways to spend a stop", "used_in": [["DayStop", "way"], ["ValueCheck", "text"]], "least": 1,
	"about": "What a character does at a place, as far as the player can notice it. The first one is the usual one.",
	"first": {
		"there": {"name": "stands there"},
		"inside": {"name": "is inside", "seen": false, "talk": false, "gift": false},
		"walks": {"name": "walks around", "wander": 70.0},
		"busy": {"name": "is busy", "talk": false, "gift": false},
	},
	"columns": [
		{"key": "seen", "title": "Can be seen", "type": "flag", "start": true},
		{"key": "talk", "title": "Talks to the player", "type": "flag", "start": true},
		{"key": "gift", "title": "Takes gifts", "type": "flag", "start": true},
		{"key": "wander", "title": "Walks around as far as", "type": "number", "start": 0.0, "low": 0.0, "high": 2000.0, "step": 5.0, "unit": "pixels"},
		{"key": "doing", "title": "Shown to the player", "type": "text", "start": "", "tip": "Only if the stop has no words of its own"},
	],
}

const FEELINGS := {
	"file": "feelings", "title": "What is counted between them and the player", "used_in": [["CharacterDef", "feelings"]],
	"about": "Friendship, and whatever else you want to count: love, trust, fear... Each character counts it in a variable of its own.",
	"first": {"friendship": {"name": "Friendship", "icon": "res://addons/ui_kit/icons/heart.svg", "most_value": "friendship_max", "talk_value": "friendship_for_talking"}},
	"columns": [
		{"key": "icon", "title": "Picture", "type": "icon", "start": ""},
		{"key": "most_value", "title": "Never more than the value", "type": "one", "start": "", "values": "number", "none": "The number below"},
		{"key": "most", "title": "Never more than", "type": "number", "start": 100, "low": 0, "high": 1000000, "step": 1, "tip": "Used if no value is chosen above"},
		{"key": "talk_value", "title": "First talk of a day: the value", "type": "one", "start": "", "values": "number", "none": "The number below"},
		{"key": "talk", "title": "First talk of a day", "type": "number", "start": 0, "low": -1000, "high": 1000, "step": 1, "unit": "points"},
		{"key": "fades", "title": "A day without a word", "type": "number", "start": 0, "low": -1000, "high": 1000, "step": 1, "unit": "points", "tip": "-1: it slowly gets less if the player stays away"},
	],
}

const LEVELS := {
	"file": "friend_levels", "title": "Levels", "used_in": [["ValueCheck", "text"]],
	"about": "Names for the points, from low to high. Conditions can ask for a level.",
	"first": {
		"stranger": {"name": "Stranger", "from": 0}, "acquaintance": {"name": "Acquaintance", "from": 20}, "friend": {"name": "Friend", "from": 50}, "close_friend": {"name": "Close friend", "from": 80},
	},
	"columns": [
		{"key": "from", "title": "From", "type": "number", "start": 0, "low": -1000000, "high": 1000000, "step": 1, "unit": "points"},
		{"key": "of", "title": "Of", "type": "one", "start": "friendship", "list": FEELINGS},
		{"key": "color", "title": "Color", "type": "color", "start": Color("#f2d27a")},
		{"key": "gifts", "title": "More gifts a day", "type": "number", "start": 0, "low": 0, "high": 100, "step": 1},
		{"key": "tell", "title": "The player is told", "type": "flag", "start": true},
	],
}

const TASTES := {
	"file": "tastes", "title": "What they think of a gift", "used_in": [["CharacterDef", "gifts="], ["GiftWords", "taste"]], "least": 1,
	"about": "The points can be a number here, or a variable of game/values.gd, seen in the Inspector.",
	"first": {
		"loves": {"name": "Loves", "color": Color("#e8637a"), "value": "gift_loved", "mood": "happy", "words": "This is wonderful! Thank you!"},
		"likes": {"name": "Likes", "color": Color("#8fd07a"), "value": "gift_liked", "mood": "happy", "words": "Oh, thank you."},
		"neutral": {"name": "Neutral", "color": Color("#b8b8b8"), "value": "gift_neutral", "words": "Thanks.", "usual": true},
		"dislikes": {"name": "Dislikes", "color": Color("#d9a14f"), "value": "gift_disliked", "mood": "sad", "words": "Hmm. Thanks... I think."},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#8d8d8d")},
		{"key": "value", "title": "Points: the value", "type": "one", "start": "", "values": "number", "none": "The number below"},
		{"key": "points", "title": "Points", "type": "number", "start": 0, "low": -1000000, "high": 1000000, "step": 1, "tip": "Used if no value is chosen above"},
		{"key": "of", "title": "Of", "type": "one", "start": "friendship", "list": FEELINGS},
		{"key": "mood", "title": "Mood of the answer", "type": "one", "start": "normal", "list": MOODS},
		{"key": "words", "title": "The usual answer", "type": "text", "start": "Thanks.", "tip": "For characters without words of their own"},
		{"key": "usual", "title": "For everything nobody chose", "type": "flag", "start": false},
		{"key": "refuse", "title": "It is given back", "type": "flag", "start": false, "tip": "The player keeps the item; it still counts as a gift of the day."},
	],
}

const RELATIONS := {
	"file": "relations", "title": "What they are to each other", "used_in": [["CharacterDef", "relations="]],
	"about": "Choosing one also writes the other side. With a share, a gift for one also pleases or annoys the other.",
	"first": {
		"friend": {"name": "Friend", "back": "friend"}, "married": {"name": "Married", "back": "married"}, "parent": {"name": "Parent", "back": "child"},
		"child": {"name": "Child", "back": "parent"}, "sibling": {"name": "Sibling", "back": "sibling"}, "rival": {"name": "Rival", "back": "rival"},
	},
	"columns": [
		{"key": "back", "title": "The other way round", "type": "one", "start": "", "records": "relations", "none": "Nothing"},
		{"key": "share", "title": "Shares the points of gifts", "type": "number", "start": 0.0, "low": -100.0, "high": 100.0, "step": 5.0, "unit": "%", "tip": "-50: half of the points are lost with a rival"},
	],
}

const TEXTS := {
	"file": "character_texts", "title": "Texts of the characters", "fixed": true, "used_in": [],
	"about": "What the game itself writes. In braces: {name} the character, {item}, {count}, {level}.",
	"first": {
		"had_gift": {"name": "{name} has already had a gift today.", "about": "No more gifts today"},
		"no_items": {"name": "You have nothing to give.", "about": "The bag is empty"},
		"which_gift": {"name": "What do you give to {name}?", "about": "Choosing a gift"},
		"one_gift": {"name": "{item}  ({count})", "about": "One item to choose"},
		"no_gift": {"name": "Nothing", "about": "The answer that gives nothing"},
		"new_level": {"name": "{level}", "about": "Notice when a level is reached, under the name"},
		"hint": {"name": "E: talk   G: gift", "about": "Under a character who is near"},
		"hint_talk": {"name": "E: talk", "about": "Under one who takes no gifts"},
		"mark": {"name": "!", "about": "Over a character with news"},
	},
	"columns": [{"key": "about", "title": "Where", "type": "text", "start": ""}],
}


static func text(key: String, words := {}) -> String:
	return MadeLists.title(TEXTS, key).format(words)


## The first mood; used where a picture is missing.
static func usual_mood() -> String:
	var all := MadeLists.records(MOODS).keys()
	return all[0] if all else "normal"


static func usual_way() -> String:
	var all := MadeLists.records(WAYS).keys()
	return all[0] if all else ""


## The taste for everything nobody chose.
static func usual_taste() -> String:
	var found := MadeLists.keys_with(TASTES, "usual")
	return found[0] if found else ""


## The value named in one column, or the number in the other if none is named: number_of(TASTES, "loves", "value", "points", read)
static func number_of(list: Dictionary, key: String, value_column: String, number_column: String, read: Callable) -> float:
	var value: String = MadeLists.value(list, key, value_column)
	var now: Variant = read.call(value) if value else null
	return float(now) if now is int or now is float else float(MadeLists.value(list, key, number_column))


## Levels of a feeling from low to high.
static func levels(feeling := "friendship") -> Array:
	var result := MadeLists.records(LEVELS).keys().filter(func(key: String) -> bool: return MadeLists.value(LEVELS, key, "of") == feeling)
	result.sort_custom(func(a: String, b: String) -> bool: return MadeLists.value(LEVELS, a, "from") < MadeLists.value(LEVELS, b, "from"))
	return result


## The level reached with so many points; "" if there is none.
static func level_at(points: float, feeling := "friendship") -> String:
	var found := ""
	for key: String in levels(feeling):
		if points >= float(MadeLists.value(LEVELS, key, "from")):
			found = key
	return found
