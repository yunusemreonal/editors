@tool
class_name BattleLists
## Lists behind every fight: kinds of damage, what sets powers off and what they do, numbers and words on the screen.
## They are only the beginning: change, add and delete in Enemies > Definitions.
## Read them with MadeLists: MadeLists.value(BattleLists.DAMAGE, "Fire", "color")

const ICONS := "res://addons/ui_kit/icons/"
## Stands for damage that has no kind of its own.
const PLAIN := "Physical"

const DAMAGE := {
	"file": "damage_kinds", "title": "Kinds of damage",
	"used_in": [["EnemyDef", "takes"], ["EnemyDef", "touch_kind"], ["EnemyAttack", "damage_kind"], ["FightPower", "kind"], ["WeaponMove", "damage_kind"], ["EffectDef", "kind"], ["GearItem", "damage_kind"], ["GearItem", "resists"]],
	"least": 1,
	"about": "Attacks, weapons and effects do one of these. Enemies can be weak against some of them, armor and rings protect from others.",
	"first": {
		"Physical": {"name": "Physical", "color": Color("#ffffff"), "light": "light_none"},
		"Fire": {"name": "Fire", "color": Color("#ff8a3c"), "effects": ["burning"], "light": "light_flames", "shot": "res://art/fireball.svg",
			"words": ["Burning", "Ember", "Blazing", "Cinder", "Scorching", "Flame", "Fire"]},
		"Ice": {"name": "Ice", "color": Color("#7fd4ff"), "effects": ["cold", "frozen"], "light": "light_frost", "shot": "res://art/frost_bolt.svg",
			"words": ["Frozen", "Frost", "Winter", "Icy", "Pale", "Ice"]},
		"Poison": {"name": "Poison", "color": Color("#9be05a"), "effects": ["poisoned"], "light": "light_drops",
			"words": ["Venom", "Viper", "Rotten", "Swamp", "Widow's", "Poison"]},
		"Lightning": {"name": "Lightning", "color": Color("#ffe45c"), "effects": ["shocked"], "light": "light_sparks",
			"words": ["Storm", "Thunder", "Spark", "Sky", "Crackling", "Lightning"]},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#f7a63b"), "tip": "Of its numbers, shots and places on the floor"},
		{"key": "armor", "title": "Armor helps against it", "type": "flag", "start": true, "tip": "The value \"armor\" of the player"},
		{"key": "shield", "title": "Shields stop it", "type": "flag", "start": true, "tip": "Off: it goes through the shields of enemies"},
		{"key": "effect", "title": "Also gives the effect", "type": "one", "things": "EffectDef", "start": "", "tip": "Every hit with it, whoever strikes"},
		{"key": "chance", "title": "How often", "type": "number", "start": 100.0, "low": 0, "high": 100, "step": 1, "unit": "%"},
		{"key": "effects", "title": "Weapons with it give", "type": "several", "things": "EffectDef", "start": [], "tip": "What the makers of the Items screen offer first. Effects that do this damage themselves are offered, too."},
		{"key": "light", "title": "Light around weapons", "type": "one", "records": "weapon_parts", "part": "light", "start": "light_glow"},
		{"key": "shot", "title": "Picture of its shots", "type": "icon", "start": "", "tip": "For staffs and wands"},
		{"key": "words", "title": "Words for names", "type": "words", "start": [], "tip": "\"Burning Sword\". One after the other, with commas"},
	],
}

const _WHO := {"items": "The player and items", "enemies": "Enemies"}

const MOMENTS := {
	"file": "power_moments", "title": "When powers happen", "used_in": [["FightPower", "when"]], "least": 1,
	"about": "What can set a power off. \"Every third hit\" is a hit that counts every 3rd time.",
	"first": {
		"hits": {"name": "it hits", "you": "you hit", "on": "hits", "for": ["items", "enemies"]},
		"critical": {"name": "it lands a critical hit", "you": "you land a critical hit", "on": "critical", "for": ["items"]},
		"kills": {"name": "it kills", "you": "you kill", "on": "kills", "for": ["items"]},
		"hurt": {"name": "it is hurt", "you": "you are hurt", "on": "hurt", "for": ["items", "enemies"]},
		"blocks": {"name": "it blocks a hit", "you": "you block a hit", "on": "blocks", "for": ["items"]},
		"dodges": {"name": "it dodges", "you": "you dodge", "on": "dodges", "for": ["items"]},
		"dies": {"name": "it dies", "you": "you die", "on": "dies", "for": ["enemies"]},
		"sees": {"name": "it notices the player", "you": "somebody sees you", "on": "sees", "for": ["enemies"]},
		"every": {"name": "again and again", "you": "again and again", "on": "every", "for": ["items", "enemies"]},
		"used": {"name": "it is used", "you": "you use it", "on": "used", "for": []},
		"starts": {"name": "it starts an attack", "you": "you strike", "on": "starts", "for": ["items", "enemies"]},
		"shielded": {"name": "its shield stops a hit", "you": "a shield stops your hit", "on": "shielded", "for": ["items", "enemies"]},
		"friend_dies": {"name": "a friend of it dies", "you": "a friend dies", "on": "friend_dies", "for": ["enemies"]},
		"loses_you": {"name": "it gives up", "you": "you get away", "on": "loses_you", "for": ["enemies"]},
		"third_hit": {"name": "it hits for the third time", "you": "you hit for the third time", "on": "hits", "nth": 3, "for": ["items", "enemies"]},
	},
	"columns": [
		{"key": "you", "title": "For the player", "type": "text", "start": "", "tip": "The same words when an item has it: \"you hit\""},
		{"key": "on", "title": "Happens when it", "type": "choice", "start": "hits",
			"options": {"hits": "hits", "critical": "lands a critical hit", "kills": "kills", "hurt": "is hurt", "blocks": "blocks a hit (player)", "dodges": "dodges (player)", "dies": "dies", "sees": "notices the player", "every": "is there: again and again", "used": "is used up (items)", "starts": "starts an attack", "shielded": "meets a shield", "friend_dies": "loses a friend nearby", "loses_you": "gives up", "code": "is told to by code: fight.happens(\"key\", who)"}},
		{"key": "nth", "title": "Only every ... time", "type": "number", "start": 1, "low": 1, "high": 100, "step": 1, "tip": "3: every third time"},
		{"key": "for", "title": "Offered to", "type": "tags", "start": ["items", "enemies"], "options": _WHO},
	],
}

const ACTIONS := {
	"file": "power_actions", "title": "What powers do", "used_in": [["FightPower", "does"]], "least": 1,
	"first": {
		"effect": {"name": "Give an effect", "does": "effect", "for": ["items", "enemies"]},
		"heal": {"name": "Heal itself", "you": "Heal the player", "does": "heal", "for": ["items", "enemies"]},
		"blast": {"name": "Blast", "does": "blast", "for": ["items", "enemies"]},
		"shots": {"name": "Shots", "does": "shots", "for": ["items", "enemies"]},
		"chain": {"name": "Lightning", "does": "chain", "for": ["items"]},
		"summon": {"name": "Call enemies", "does": "summon", "for": ["enemies"]},
		"turn": {"name": "Turn into another enemy", "does": "turn", "for": ["enemies"]},
		"jump_away": {"name": "Appear somewhere else", "does": "jump_away", "for": ["enemies"]},
		"say": {"name": "Say something", "does": "say", "for": ["items", "enemies"]},
		"change": {"name": "Change a value of the game", "does": "change", "for": ["items", "enemies"]},
	},
	"columns": [
		{"key": "you", "title": "Name for items", "type": "text", "start": "", "tip": "Empty: the same name"},
		{"key": "does", "title": "What it does", "type": "choice", "start": "effect",
			"options": {"effect": "Gives an effect", "heal": "Heals", "blast": "A blast", "shots": "Shots", "chain": "Lightning that jumps (player only)", "summon": "Calls enemies (enemies only)", "turn": "Becomes another enemy (enemies only)", "jump_away": "Appears somewhere else (enemies only)", "say": "Shows a text", "change": "Changes a variable of game/values.gd"}},
		{"key": "for", "title": "Offered to", "type": "tags", "start": ["items", "enemies"], "options": _WHO},
	],
}

const TARGETS := {
	"file": "power_targets", "title": "Whom powers are for", "used_in": [["FightPower", "to"]], "least": 1,
	"about": "For powers that give an effect or heal.",
	"first": {
		"other": {"name": "the other one", "you": "the other one", "whom": "other", "for": ["items", "enemies"]},
		"self": {"name": "itself", "you": "the player", "whom": "self", "for": ["items", "enemies"]},
		"around": {"name": "everybody around", "you": "everybody around", "whom": "around", "for": ["items", "enemies"]},
		"friends": {"name": "its friends around", "whom": "friends", "for": ["enemies"]},
	},
	"columns": [
		{"key": "you", "title": "For the player", "type": "text", "start": "", "tip": "The same words when an item has it. Empty: the same"},
		{"key": "whom", "title": "Who that is", "type": "choice", "start": "other", "options": {"other": "The other one", "self": "The one who has the power", "around": "Every enemy of it within the radius", "friends": "Its friends within the radius, not itself", "all_friends": "Its friends within the radius, and itself"}},
		{"key": "for", "title": "Offered to", "type": "tags", "start": ["items", "enemies"], "options": _WHO},
	],
}

const SIGNS := {
	"file": "fight_signs", "title": "Numbers and words over the heads", "fixed": true,
	"about": "What a fight shows in the air. The game and the trials here use the same.",
	"first": {
		"damage": {"name": "An enemy is hurt", "text": "%d", "color": Color("#ffffff")},
		"lost": {"name": "The player is hurt", "text": "−%d", "color": Color("#ff8a80")},
		"healed": {"name": "Somebody is healed", "text": "+%d", "color": Color("#8fe07a")},
		"blocked": {"name": "A shield or the player stops a hit", "text": "Blocked", "color": Color("#c9c4d6"), "sound": "block"},
		"immune": {"name": "It does nothing", "text": "Immune", "color": Color("#c9c4d6")},
		"effect": {"name": "An effect begins", "text": "%s", "color": Color(0, 0, 0, 0)},
		"called": {"name": "An enemy is called", "text": "", "color": Color("#b99af0")},
		"phase": {"name": "A phase begins", "text": "", "color": Color("#ff8a80")},
		"noticed": {"name": "An enemy notices the player", "text": "!", "color": Color("#ffe45c"), "shown": false},
	},
	"columns": [
		{"key": "shown", "title": "Shown", "type": "flag", "start": true},
		{"key": "text", "title": "Text", "type": "text", "start": "", "tip": "%d is the number, %s the name of the effect. \"Enemy is called\" and \"phase begins\" are a flash without a text."},
		{"key": "color", "title": "Color", "type": "color", "start": Color.WHITE, "tip": "Damage of a kind and effects have colors of their own."},
		{"key": "size", "title": "Size", "type": "number", "start": 15, "low": 6, "high": 80, "step": 1, "unit": "px"},
		{"key": "big", "title": "Size of a critical hit", "type": "number", "start": 22, "low": 6, "high": 120, "step": 1, "unit": "px", "tip": "Also when an enemy is hit where it is weak"},
		{"key": "seconds", "title": "Stays", "type": "number", "start": 0.8, "low": 0.1, "high": 10, "step": 0.1, "unit": "s"},
		{"key": "rises", "title": "Rises", "type": "number", "start": 26, "low": -200, "high": 200, "step": 1, "unit": "px"},
		{"key": "sound", "title": "Sound", "type": "choice", "start": "", "none": "None", "sounds": true},
	],
}

## Powers to begin with. "Keep as a start..." below a power adds one.
const POWER_STARTS := {
	"file": "power_starts", "title": "Powers to begin with",
	"about": "Offered below \"+ Power\". To change one: put it on an enemy, change it there, and keep it under the same name.",
	"first": {
		"burst": {"name": "Explodes when it dies", "about": "A blast that is announced", "values": {"when": "dies", "does": "blast", "radius": 80.0, "wait": 0.6, "push": 70.0}},
		"splits": {"name": "Falls apart into small ones", "about": "Calls two enemies when it dies", "values": {"when": "dies", "does": "summon", "count": 2, "most": 8}},
		"heals": {"name": "Heals itself", "about": "1 health every 3 seconds, below half", "values": {"when": "every", "seconds": 3.0, "does": "heal", "to": "self", "amount": 1, "below": 0.5}},
		"healer": {"name": "Heals its friends", "about": "2 health every 4 seconds", "values": {"when": "every", "seconds": 4.0, "does": "heal", "to": "friends", "amount": 2, "radius": 200.0}},
		"revenge": {"name": "Shots when it is hurt", "about": "Six around it, at most every 2 seconds", "values": {"when": "hurt", "does": "shots", "count": 6, "angle": 360.0, "speed": 180.0, "rest": 2.0}},
		"escape": {"name": "Gone when it is hurt", "about": "Appears somewhere else, half of the time", "values": {"when": "hurt", "does": "jump_away", "chance": 0.5, "radius": 170.0, "rest": 2.0}},
		"alarm": {"name": "Calls for help", "about": "Two friends when it notices the player", "values": {"when": "sees", "does": "summon", "count": 2, "most": 3}},
		"rage": {"name": "Angry about dead friends", "about": "Haste when a friend dies nearby", "values": {"when": "friend_dies", "does": "effect", "to": "self", "effect": "haste"}},
		"reborn": {"name": "Turns into another one", "about": "Below a quarter of its health", "values": {"when": "hurt", "does": "turn", "below": 0.25}},
		"shout": {"name": "Shouts", "about": "A text when it notices the player", "values": {"when": "sees", "does": "say", "text": "Who goes there?"}},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
	],
}


## Kind of damage -> color.
static func colors() -> Dictionary:
	var result := {}
	for key: String in MadeLists.records(DAMAGE):
		result[key] = MadeLists.value(DAMAGE, key, "color")
	return result


static func damage_name(kind: String) -> String:
	return MadeLists.title(DAMAGE, kind) if MadeLists.has(DAMAGE, kind) else kind


static func color_of(kind: String) -> Color:
	return MadeLists.value(DAMAGE, kind, "color")


## Keys of the records that are offered to "items" or "enemies".
static func offered(list: Dictionary, to: String) -> Array:
	return MadeLists.records(list).keys().filter(func(key: String) -> bool: return to in MadeLists.value(list, key, "for"))


## The name of a record as it is said about an enemy ("it hits") or about the player ("you hit").
static func words(list: Dictionary, key: String, about_player: bool) -> String:
	var other: Variant = MadeLists.value(list, key, "you") if about_player else ""
	return other if other else MadeLists.title(list, key)
