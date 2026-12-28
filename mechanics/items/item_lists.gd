@tool
class_name ItemLists
## Lists behind the items: where they are worn, what kinds there are, how rare they can be, what the bag shows.
## They are only the beginning: change, add and delete in Items > Definitions
## (the kinds in Characters > Definitions, too).
## Read them with MadeLists: MadeLists.value(ItemLists.PLACES, "Ring", "count")

## Not worn: what such an item does.
const USED_UP := "used_up"
const USED := "used"
const CARRIED := "carried"

const PLACES := {
	"file": "gear_places", "title": "Places to wear", "used_in": [["GearItem", "slot"]], "least": 1,
	"about": "Where the player can wear something. The bag shows them in this order. More of a place during the game: Game.more_places[\"Ring\"] = 1",
	"first": {
		"Weapon": {"name": "Weapon", "fights": true},
		"Helmet": {"name": "Helmet"},
		"Armor": {"name": "Armor"},
		"Boots": {"name": "Boots"},
		"Ring": {"name": "Ring", "count": 2},
	},
	"columns": [
		{"key": "count", "title": "How many at once", "type": "number", "start": 1, "low": 0, "high": 20, "step": 1, "tip": "0: nobody can wear it until the game gives the player such a place"},
		{"key": "fights", "title": "The player strikes with it", "type": "flag", "start": false, "tip": "Its items have moves and a picture in the hand, and the New weapon page makes them"},
		{"key": "shuts", "title": "Then these stay empty", "type": "several", "records": "gear_places", "start": [], "tip": "A place \"Both hands\" that shuts \"Weapon\" and \"Shield\": putting one on takes the others off"},
		{"key": "icon", "title": "Picture of the empty place", "type": "icon", "start": null},
		{"key": "sound", "title": "Sound when worn", "type": "choice", "start": "wear", "none": "None", "sounds": true},
	],
}

const KINDS := {
	"file": "bag_kinds", "title": "Kinds of items", "used_in": [["GearItem", "kind"], ["BagItem", "kind"], ["CharacterDef", "gifts", "kind:"]], "least": 1,
	"about": "Everything that is not worn: potions, food, flowers, keys, treasure... A character can like or dislike a whole kind.",
	"first": {
		"potion": {"name": "Potion", "does": USED_UP, "quick": true},
		"carried": {"name": "Just carried", "does": CARRIED},
		"flowers": {"name": "Flowers", "does": CARRIED, "color": Color("#e87aa8")},
		"food": {"name": "Food", "does": USED_UP, "word": "Eat", "color": Color("#e0a24f")},
		"minerals": {"name": "Minerals", "does": CARRIED, "color": Color("#8fa3b8")},
		"tools": {"name": "Tools", "does": CARRIED, "color": Color("#a08060")},
		"treasures": {"name": "Treasures", "does": CARRIED, "color": Color("#e8c94a")},
	},
	"columns": [
		{"key": "does", "title": "Such an item", "type": "choice", "start": USED_UP, "again": true, "options": {USED_UP: "is used and then gone", USED: "is used and stays", CARRIED: "is only carried"}},
		{"key": "word", "title": "The button says", "type": "text", "start": "Use", "only": ["does", [USED_UP, USED]], "tip": "Drink, eat, read..."},
		{"key": "rest", "title": "Not again for", "type": "number", "start": 0.0, "low": 0, "high": 3600, "step": 0.5, "unit": "s", "only": ["does", [USED_UP, USED]], "tip": "For all items of this kind together. 0: no waiting"},
		{"key": "quick", "title": "The quick key takes it", "type": "flag", "start": false, "only": ["does", [USED_UP, USED]], "tip": "Q uses the first one in the bag"},
		{"key": "sound", "title": "Sound when used", "type": "choice", "start": "potion", "none": "None", "sounds": true, "only": ["does", [USED_UP, USED]]},
		{"key": "color", "title": "Color", "type": "color", "start": Color("#8d8d8d"), "tip": "Only for the lists of the editor"},
		{"key": "icon", "title": "Picture", "type": "icon", "start": null, "tip": "Only for the lists of the editor"},
	],
}

const RARITIES := {
	"file": "rarities", "title": "How rare items are", "used_in": [["GearItem", "rarity"]], "least": 1,
	"about": "From the most common to the rarest. The game only uses the name and the color; everything else is for the makers of the Items screen.",
	"first": {
		"Common": {"name": "Common", "color": Color("#d9d4e3"), "often": 45.0, "materials": ["Wood", "Rust", "Bone", "Bronze", "Iron"],
			"guards": ["guard_none", "guard_bar", "guard_disc"], "pommels": ["pommel_none", "pommel_ball"], "marks": ["mark_none", "mark_groove"],
			"light_often": 50.0, "hold_often": 25.0, "damage_often": 30.0, "effect_often": 20.0},
		"Uncommon": {"name": "Uncommon", "others": 1.4, "color": Color("#8fd07a"), "often": 25.0, "materials": ["Iron", "Bronze", "Steel", "Bone"],
			"guards": ["guard_bar", "guard_disc", "guard_curved"], "pommels": ["pommel_ball", "pommel_ring"], "marks": ["mark_groove", "mark_edge"],
			"light_often": 100.0, "hold_often": 50.0, "damage_often": 45.0, "effect_often": 25.0},
		"Rare": {"name": "Rare", "others": 1.9, "color": Color("#5cb8e8"), "often": 14.0, "materials": ["Steel", "Silver", "Crystal", "Obsidian"],
			"guards": ["guard_curved", "guard_wings", "guard_bar"], "pommels": ["pommel_ball", "pommel_gem", "pommel_ring"], "marks": ["mark_edge", "mark_runes", "mark_groove"],
			"light_often": 100.0, "hold_often": 75.0, "damage_often": 60.0, "effect_often": 35.0, "extras": 1, "title_often": 30.0},
		"Legendary": {"name": "Legendary", "others": 2.6, "color": Color("#f0a04b"), "often": 16.0, "materials": ["Gold", "Crystal", "Obsidian", "Blood", "Silver"],
			"guards": ["guard_wings", "guard_curved"], "pommels": ["pommel_gem"], "marks": ["mark_runes", "mark_cracks", "mark_edge"],
			"light_often": 100.0, "glow_often": 60.0, "hold_often": 100.0, "damage_often": 75.0, "effect_often": 50.0, "extras": 2, "grand_often": 60.0, "improves": false},
	},
	"columns": [
		{"key": "color", "title": "Color of the name", "type": "color", "start": Color("#d9d4e3")},
		{"key": "often", "title": "Surprise me picks it", "type": "number", "start": 10.0, "low": 0, "high": 1000, "step": 1, "tip": "Compared with the others: 20 comes twice as often as 10"},
		{"key": "stronger", "title": "At least this much stronger", "type": "number", "start": 1.15, "low": 0.1, "high": 20, "step": 0.05, "unit": "×", "tip": "Than the one before it in this list, as long as there are no items to go by"},
		{"key": "dearer", "title": "This much more expensive", "type": "number", "start": 2.0, "low": 0.1, "high": 100, "step": 0.1, "unit": "×", "tip": "Than the one before it in this list, as long as there are no items to go by"},
		{"key": "others", "title": "Other items: this strong", "type": "number", "start": 1.0, "low": 0.1, "high": 100, "step": 0.05, "unit": "×", "tip": "Compared with how such an item begins, for the New other item page"},
		{"key": "materials", "title": "Made of", "type": "several", "records": "weapon_materials", "start": [], "tip": "None ticked: anything"},
		{"key": "guards", "title": "Their guards", "type": "several", "records": "weapon_parts", "part": "guard", "start": [], "tip": "None ticked: any"},
		{"key": "pommels", "title": "End of their grips", "type": "several", "records": "weapon_parts", "part": "pommel", "start": [], "tip": "None ticked: any"},
		{"key": "marks", "title": "On them", "type": "several", "records": "weapon_parts", "part": "mark", "start": [], "tip": "None ticked: any"},
		{"key": "light_often", "title": "Fire, ice... is seen", "type": "number", "start": 100.0, "low": 0, "high": 100, "step": 5, "unit": "%", "tip": "The light of their damage"},
		{"key": "glow_often", "title": "Others glow", "type": "number", "start": 0.0, "low": 0, "high": 100, "step": 5, "unit": "%"},
		{"key": "damage_often", "title": "Has a kind of damage", "type": "number", "start": 50.0, "low": 0, "high": 100, "step": 5, "unit": "%"},
		{"key": "effect_often", "title": "Its hits give an effect", "type": "number", "start": 25.0, "low": 0, "high": 100, "step": 5, "unit": "%"},
		{"key": "hold_often", "title": "Has a charged move", "type": "number", "start": 50.0, "low": 0, "high": 100, "step": 5, "unit": "%"},
		{"key": "extras", "title": "Extras", "type": "number", "start": 0, "low": 0, "high": 10, "step": 1},
		{"key": "improves", "title": "Can be improved", "type": "flag", "start": true},
		{"key": "grand_often", "title": "One word as a name", "type": "number", "start": 0.0, "low": 0, "high": 100, "step": 5, "unit": "%", "tip": "\"Dawnbreaker\" instead of \"Iron Sword\""},
		{"key": "title_often", "title": "Name \"of the ...\"", "type": "number", "start": 0.0, "low": 0, "high": 100, "step": 5, "unit": "%"},
	],
}

const VALUES := {
	"file": "item_values", "title": "Special values",
	"about": "Most values are better when they are higher, and anything worn can change them. Here are the others. To add one, type its name as in game/values.gd.",
	"first": {
		"sword_time": {"name": "Sword Time", "less": true}, "sword_rest": {"name": "Sword Rest", "less": true}, "dodge_rest": {"name": "Dodge Rest", "less": true},
		"spike_damage": {"name": "Spike Damage", "less": true}, "spikes_up": {"name": "Spikes Up", "less": true},
		"arrow_damage": {"name": "Arrow Damage", "less": true}, "arrow_speed": {"name": "Arrow Speed", "less": true},
		"health": {"name": "Health", "spent": true}, "coins": {"name": "Coins", "spent": true},
		"bag_columns": {"name": "Bag Columns", "offered": false}, "bag_slot_size": {"name": "Bag Slot Size", "offered": false},
		"bag_keys": {"name": "Bag Keys", "offered": false}, "bag_quick_key": {"name": "Bag Quick Key", "offered": false},
	},
	"columns": [
		{"key": "less", "title": "Less is better", "type": "flag", "start": false, "tip": "Shown green when it goes down"},
		{"key": "spent", "title": "Used up while playing", "type": "flag", "start": false, "tip": "Like health and coins: something worn cannot change it"},
		{"key": "offered", "title": "Items can change it", "type": "flag", "start": true, "tip": "Off: it is not in the lists of values an item can change"},
	],
}

const CHECKS := {
	"file": "item_checks", "title": "Warnings", "fixed": true,
	"about": "What the Items screen warns about. Take out what your game does on purpose.",
	"first": {
		"picture": {"name": "It has no picture"},
		"nothing": {"name": "It changes nothing"},
		"too_small": {"name": "A change is too small for a whole number"},
		"nowhere": {"name": "It is found nowhere"},
		"beaten": {"name": "Another item is better and not more expensive"},
		"cheaper": {"name": "An improvement is cheaper than the one before"},
		"no_damage": {"name": "A move does no damage"},
		"slow_start": {"name": "A move comes too late after the click", "limit": 0.6},
		"slow_shot": {"name": "A shot is slower than", "limit": 60.0},
		"long_stop": {"name": "An effect stops somebody longer than", "limit": 3.0},
		"weak_effect": {"name": "An effect does nothing"},
		"set_size": {"name": "A set needs more pieces than can be worn"},
	},
	"columns": [
		{"key": "on", "title": "Warn about it", "type": "flag", "start": true},
		{"key": "limit", "title": "Limit", "type": "number", "start": 0.0, "low": 0, "high": 100000, "step": 0.05, "tip": "Seconds, pixels per second... where the warning needs one"},
	],
}

const BAG_ROWS := {
	"file": "bag_rows", "title": "Bag: about an item", "fixed": true,
	"about": "What the bag of the game tells about an item, from top to bottom. Drag them, or take some out.",
	"first": {
		"name": {"name": "Its name"},
		"rarity": {"name": "How rare it is, and where it is worn"},
		"text": {"name": "Its text"},
		"changes": {"name": "What would be different"},
		"damage": {"name": "Its kind of damage", "text": "%s damage"},
		"resists": {"name": "What it protects from", "text": "%d%% less %s damage"},
		"immune": {"name": "Effects it keeps away", "text": "Never %s"},
		"powers": {"name": "Its powers"},
		"charged": {"name": "The move after holding the button", "text": "Hold to charge: %s"},
		"set": {"name": "Its set"},
		"fields": {"name": "Own fields the player may see"},
		"price": {"name": "What it is worth", "text": "Worth %d coins", "shown": false},
		"needs": {"name": "What it needs", "text": "Needs: %s"},
		"use": {"name": "Button: wear or use"},
		"improve": {"name": "Button: improve", "text": "Improve: %s"},
	},
	"columns": [
		{"key": "shown", "title": "Shown", "type": "flag", "start": true},
		{"key": "text", "title": "Words", "type": "text", "start": "", "tip": "%s and %d stand for what the item says. Empty where there is nothing to say."},
	],
}

const BAG_WORDS := {
	"file": "bag_words", "title": "Bag: words", "fixed": true,
	"about": "The words of the bag of the game. Its size, colors and keys are on the page Numbers and in the group \"Bag\" of game/values.tscn.",
	"first": {
		"worn": {"name": "Above what is worn", "text": "Worn"},
		"bag": {"name": "Above the bag", "text": "Bag"},
		"help": {"name": "Below the bag", "text": "Click: look    Double click: wear or use    %s: close"},
		"empty": {"name": "Nothing in it", "text": "The bag is empty."},
		"wear": {"name": "Button: put on", "text": "Wear"},
		"take_off": {"name": "Button: take off", "text": "Take off"},
		"without": {"name": "Above the numbers, when it is worn", "text": "Without it:"},
		"instead": {"name": "Above the numbers, when it is not", "text": "Instead of %s:"},
		"sums": {"name": "Below what is worn", "text": "Health %d    Armor %d\nDamage per second %s"},
		"ends": {"name": "Message: a potion is over", "text": "%s wears off"},
		"useless": {"name": "Message: it would do nothing", "text": "You do not need it now"},
		"wait": {"name": "Message: not yet again", "text": "Not yet: %d s"},
	},
	"columns": [
		{"key": "text", "title": "Text", "type": "long", "start": ""},
	],
}


# --- Places -------------------------------------------------------------------


## Place -> how many of them the player has. more: what the game gave them besides (Game.more_places).
static func places(more := {}) -> Dictionary:
	var result := {}
	for key: String in MadeLists.records(PLACES):
		result[key] = int(MadeLists.value(PLACES, key, "count")) + int(more.get(key, 0))
	return result


## The first place the player strikes with; "" if there is none.
static func weapon_place() -> String:
	var found := MadeLists.keys_with(PLACES, "fights")
	return found[0] if found else ""


static func fights(place: String) -> bool:
	return MadeLists.has(PLACES, place) and MadeLists.value(PLACES, place, "fights")


## Places that have to be empty when something is worn at this one.
static func shut_by(place: String) -> Array:
	var result: Array = MadeLists.value(PLACES, place, "shuts").duplicate() if MadeLists.has(PLACES, place) else []
	for other: String in MadeLists.records(PLACES):
		if place in MadeLists.value(PLACES, other, "shuts") and other not in result:
			result.append(other)
	return result


# --- Kinds and rarities -------------------------------------------------------


## The first kind that does this; "" if there is none.
static func kind_that(does: Array) -> String:
	for key: String in MadeLists.records(KINDS):
		if MadeLists.value(KINDS, key, "does") in does:
			return key
	return ""


static func color_of(rarity: String) -> Color:
	return MadeLists.value(RARITIES, rarity, "color") if MadeLists.has(RARITIES, rarity) else Color.WHITE


static func is_less_better(value: String) -> bool:
	return MadeLists.has(VALUES, value) and MadeLists.value(VALUES, value, "less")


static func is_offered(value: String) -> bool:
	return not MadeLists.has(VALUES, value) or MadeLists.value(VALUES, value, "offered")


static func is_spent(value: String) -> bool:
	return MadeLists.has(VALUES, value) and MadeLists.value(VALUES, value, "spent")


# --- Warnings, words ----------------------------------------------------------


static func warns(key: String) -> bool:
	return MadeLists.value(CHECKS, key, "on")


static func limit(key: String) -> float:
	return MadeLists.value(CHECKS, key, "limit")


static func word(key: String) -> String:
	return MadeLists.value(BAG_WORDS, key, "text")
