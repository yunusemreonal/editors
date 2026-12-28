@tool
class_name ArmyLists
## Lists behind the army and its battles. They are only the beginning: change, add and delete in Units > Definitions.
## Read them with MadeLists: MadeLists.value(ArmyLists.MOVES, "water", "land")

const KINDS := {
	"file": "unit_kinds", "title": "Kinds of units", "used_in": [["UnitDef", "kind"]],
	"about": "Units are listed under these headings, in the editor and in the Army window of the game.",
	"first": {
		"foot": {"name": "On foot", "color": Color("#8d9c5a"), "icon": "res://addons/ui_kit/icons/people.svg"},
		"riders": {"name": "Riders", "color": Color("#c08a4b"), "icon": "res://addons/ui_kit/icons/flag.svg"},
		"guns": {"name": "Guns", "color": Color("#8b8f98"), "icon": "res://addons/ui_kit/icons/iron.svg"},
		"ships": {"name": "Ships", "color": Color("#5f9ad1"), "icon": "res://addons/ui_kit/icons/ship.svg"},
	},
	"columns": [
		{"key": "icon", "title": "Picture", "type": "icon", "start": ""},
		{"key": "color", "title": "Color", "type": "color", "start": Color("#8d8d8d")},
		{"key": "places", "title": "Own training places", "type": "number", "start": 0, "low": 0, "high": 1000, "step": 1,
			"tip": "Units of this kind are trained here and do not take the common places. 0: they use the common ones (training_places on the page Numbers)."},
		{"key": "most", "title": "At most", "type": "number", "start": 0, "low": 0, "high": 100000, "step": 1, "unit": "units", "tip": "Of this kind together, with those in training. 0: no limit."},
	],
}

const MOVES := {
	"file": "unit_moves", "title": "Ways of moving", "used_in": [["UnitDef", "moves"]], "least": 1,
	"about": "Where a unit can go as long as the unit itself does not say something else about a terrain.",
	"first": {
		"land": {"name": "Moves on land", "land": true, "water": false},
		"water": {"name": "Moves on water", "land": false, "water": true},
		"everywhere": {"name": "Moves everywhere", "land": true, "water": true},
	},
	"columns": [
		{"key": "land", "title": "Goes on land", "type": "flag", "start": true},
		{"key": "water", "title": "Goes on water", "type": "flag", "start": false},
		{"key": "but", "title": "But not on", "type": "several", "start": [], "terrains": true},
	],
}

const AIMS := {
	"file": "unit_aims", "title": "Whom units hit", "used_in": [["UnitDef", "aims"]], "least": 1,
	"about": "How a unit chooses among the enemies in its range.",
	"first": {
		"everyone": {"name": "Everyone in range", "by": "number", "many": 0},
		"nearest": {"name": "The nearest", "by": "distance", "most": false, "many": 1},
		"weakest": {"name": "Those that fall fastest", "by": "hit_points", "most": false, "many": 1},
		"best": {"name": "Those it hurts most", "by": "damage", "most": true, "many": 1},
		"dangerous": {"name": "Those that hurt it most", "by": "danger", "most": true, "many": 1},
		"wounded": {"name": "Those that are worn out", "by": "health", "most": false, "many": 1},
		"valuable": {"name": "The most expensive", "by": "price", "most": true, "many": 1},
	},
	"columns": [
		{"key": "by", "title": "Looks at", "type": "choice", "start": "number",
			"options": {"number": "How many there are", "distance": "How far they are", "hit_points": "Hit points of one", "health": "Health they have left", "damage": "How much it hurts them", "danger": "How much they hurt it", "price": "What one costs"}},
		{"key": "most", "title": "Prefers the highest", "type": "flag", "start": true, "tip": "Off: the lowest"},
		{"key": "many", "title": "Hits this many kinds of units at once", "type": "number", "start": 0, "low": 0, "high": 20, "step": 1, "tip": "0: all in range; its blows are shared among them by their number."},
	],
}

const MANNERS := {
	"file": "unit_manners", "title": "How units move in battle", "used_in": [["UnitDef", "manner"]], "least": 1,
	"about": "Units with an enemy in range stand and hit; this is about the others.",
	"first": {
		"advance": {"name": "Advances"},
		"hold": {"name": "Waits for the enemy", "advance": false},
		"skirmish": {"name": "Keeps its distance", "keeps": 0.3},
		"reserve": {"name": "Comes later", "waits": 4},
		"flank": {"name": "Rides around the front", "past": true},
	},
	"columns": [
		{"key": "advance", "title": "Walks to the enemy", "type": "flag", "start": true},
		{"key": "waits", "title": "Only after", "type": "number", "start": 0, "low": 0, "high": 200, "step": 1, "unit": "rounds"},
		{"key": "keeps", "title": "Steps back if the enemy is nearer than", "type": "number", "start": 0.0, "low": 0.0, "high": 1000.0, "step": 0.05, "unit": "km"},
		{"key": "past", "title": "Goes to the units behind the front", "type": "flag", "start": false, "tip": "It walks on until it reaches the enemy that is furthest back."},
	],
}

const ABILITIES := {
	"file": "unit_abilities", "title": "Abilities", "used_in": [["UnitDef", "abilities"]],
	"about": "Something special in battle. One ability changes one thing; a unit can have any number of them.",
	"first": {
		"charge": {"name": "Charge", "about": "Its blows up close are half as strong again.", "what": "strength", "amount": 50.0, "when": "close", "limit": 0.0},
		"square": {"name": "Holds the line", "about": "Takes less damage when it defends.", "what": "taken", "amount": -20.0, "when": "defending"},
		"volley": {"name": "First volley", "about": "Its first two rounds hit harder.", "what": "strength", "amount": 40.0, "when": "first", "limit": 2.0},
		"drums": {"name": "Drums", "about": "The whole army fights better.", "what": "strength", "amount": 10.0, "whom": "side"},
		"surgeon": {"name": "Surgeon", "about": "The wounded of the whole army come back.", "what": "heals", "amount": 2.0, "whom": "side"},
		"fear": {"name": "Spreads fear", "about": "The enemy fights worse.", "what": "strength", "amount": -10.0, "whom": "enemy"},
		"flag": {"name": "Flag bearer", "about": "The army stands longer before it runs away.", "what": "courage", "amount": 30.0, "whom": "side"},
		"last_stand": {"name": "Last stand", "about": "Fights like mad when it is nearly beaten.", "what": "strength", "amount": 60.0, "when": "worn", "limit": 40.0},
	},
	"columns": [
		{"key": "icon", "title": "Picture", "type": "icon", "start": ""},
		{"key": "about", "title": "What the player reads", "type": "text", "start": ""},
		{"key": "what", "title": "Changes", "type": "choice", "start": "strength",
			"options": {"strength": "Damage it does", "taken": "Damage it takes", "speed": "Speed", "range": "Attack range", "heals": "Health that comes back every round", "courage": "Courage: how long it stands"}},
		{"key": "amount", "title": "By", "type": "number", "start": 10.0, "low": -100.0, "high": 1000.0, "step": 1.0, "unit": "%"},
		{"key": "whom", "title": "Of", "type": "choice", "start": "self", "options": {"self": "This unit", "side": "The whole army", "enemy": "All enemies"},
			"tip": "For a whole army it counts once, however many units have it."},
		{"key": "when", "title": "When", "type": "choice", "start": "always", "again": true,
			"options": {"always": "Always", "attacking": "Its army attacks", "defending": "Its army defends", "first": "In the first rounds", "late": "After some rounds",
				"close": "The enemy is near", "far": "The enemy is far", "worn": "It is worn out", "fresh": "It is still fresh", "against": "Against an armor class",
				"terrain": "On a terrain", "beside": "Together with a kind of units", "more": "Its army has more units"}},
		{"key": "limit", "title": "Rounds, km or % of health", "type": "number", "start": 0.0, "low": 0.0, "high": 1000.0, "step": 0.05, "only": ["when", ["first", "late", "close", "far", "worn", "fresh"]],
			"tip": "First rounds, after rounds: number of rounds. Near, far: km. Worn out: below this % of health, fresh: from this % on."},
		{"key": "armor", "title": "Armor class", "type": "one", "start": "", "things": "ArmorDef", "only": ["when", ["against"]]},
		{"key": "terrains", "title": "Terrains", "type": "several", "start": [], "terrains": true, "only": ["when", ["terrain"]]},
		{"key": "kind", "title": "Kind of units", "type": "one", "start": "", "list": KINDS, "only": ["when", ["beside"]]},
	],
}

const CIRCUMSTANCES := {
	"file": "battle_circumstances", "title": "Circumstances of a battle", "used_in": [],
	"about": "What else can decide a battle. The game says which ones there are: army.fight({\"militia\": 5}, \"forest\", true, [\"fort\"])",
	"first": {
		"fort": {"name": "The defender is in a fort", "defender": 50.0},
		"river": {"name": "Across a river", "attacker": -25.0},
		"surprise": {"name": "Surprise attack", "attacker": 30.0},
		"night": {"name": "At night", "range": -60.0, "luck": 10.0},
		"rain": {"name": "In the rain", "range": -30.0, "speed": -25.0},
	},
	"columns": [
		{"key": "attacker", "title": "Strength of the attacker", "type": "number", "start": 0.0, "low": -100.0, "high": 1000.0, "step": 1.0, "unit": "%"},
		{"key": "defender", "title": "Strength of the defender", "type": "number", "start": 0.0, "low": -100.0, "high": 1000.0, "step": 1.0, "unit": "%"},
		{"key": "speed", "title": "Speed", "type": "number", "start": 0.0, "low": -100.0, "high": 1000.0, "step": 1.0, "unit": "%"},
		{"key": "range", "title": "Attack range", "type": "number", "start": 0.0, "low": -100.0, "high": 1000.0, "step": 1.0, "unit": "%"},
		{"key": "luck", "title": "Chance", "type": "number", "start": 0.0, "low": -100.0, "high": 100.0, "step": 1.0, "unit": "%", "tip": "Added to battle_luck: 10 = chance decides up to 10% more"},
		{"key": "farther", "title": "Armies begin farther apart by", "type": "number", "start": 0.0, "low": 0.0, "high": 1000.0, "step": 0.05, "unit": "km"},
	],
}

const ENDINGS := {
	"file": "battle_endings", "title": "How battles end", "used_in": [], "least": 1,
	"about": "Names for the result. The one that asks for the most and still fits is taken: Battle.ending(result)",
	"first": {
		"triumph": {"name": "Triumph", "least": 80.0, "color": Color("#e0b64a")},
		"victory": {"name": "Victory", "least": 45.0, "color": Color("#8fae5d")},
		"costly": {"name": "Costly victory", "least": 0.0, "color": Color("#c98a4e")},
		"draw": {"name": "Nobody wins", "won": false, "least": 0.0, "color": Color("#8d8d8d")},
	},
	"columns": [
		{"key": "won", "title": "One side wins", "type": "flag", "start": true, "tip": "Off: for battles that nobody wins"},
		{"key": "least", "title": "The winner has at least", "type": "number", "start": 0.0, "low": 0.0, "high": 100.0, "step": 1.0, "unit": "% of its health left"},
		{"key": "color", "title": "Color", "type": "color", "start": Color("#8d8d8d")},
	],
}

const SHORTAGES := {
	"file": "army_shortages", "title": "When upkeep is missing", "used_in": [],
	"about": "What happens if a day cannot be paid. Without a line for something nothing happens.",
	"first": {"usual": {"name": "Anything", "value": ""}},
	"columns": [
		{"key": "value", "title": "What is missing", "type": "one", "start": "", "prices": true, "none": "Anything that has no line of its own"},
		{"key": "days", "title": "They wait", "type": "number", "start": 0, "low": 0, "high": 1000, "step": 1, "unit": "days"},
		{"key": "units", "title": "Then go home every day", "type": "number", "start": 1, "low": 0, "high": 1000, "step": 1, "unit": "units"},
		{"key": "who", "title": "Who goes first", "type": "choice", "start": "dearest", "options": {"dearest": "Who needs the most of it", "least": "Who needs the least of it", "many": "Who is there most often"}},
	],
}

const GIVES_BACK := {
	"file": "army_gives_back", "title": "What comes back", "used_in": [],
	"about": "When a unit goes home, a part of what it cost comes back.",
	"first": {"workers": {"name": "Workers", "value": "workers", "share": 100.0}},
	"columns": [
		{"key": "value", "title": "What", "type": "one", "start": "money", "prices": true},
		{"key": "share", "title": "Part of the cost", "type": "number", "start": 50.0, "low": 0.0, "high": 100.0, "step": 1.0, "unit": "%"},
		{"key": "sent", "title": "Only when the player dismisses it", "type": "flag", "start": false, "tip": "Off: also when it leaves because its upkeep is missing"},
	],
}

const SECTIONS := {
	"file": "unit_card", "title": "Parts of the unit card", "fixed": true, "used_in": [],
	"about": "What the Army window tells about a unit, from top to bottom. The name is the title above the part.",
	"first": {
		"production": {"name": "Production"},
		"strength": {"name": "Strength against armor class"},
		"abilities": {"name": "Abilities"},
		"battle": {"name": "In battle"},
		"terrain": {"name": "Terrain properties"},
		"own": {"name": "More"},
	},
	"columns": [{"key": "shown", "title": "Shown", "type": "flag", "start": true}],
}

const MESSAGES := {
	"file": "army_messages", "title": "Messages and sounds", "fixed": true, "used_in": [],
	"about": "What the player sees and hears. {unit}, {what}, {lost} are replaced.",
	"first": {
		"ready": {"name": "{unit}", "about": "Its training is over", "text": "Ready for duty.", "icon": "sword", "sound": "unit_trained"},
		"gone": {"name": "Not enough {what}", "about": "Its upkeep was missing", "text": "{unit} went home.", "icon": "alert"},
		"refused": {"name": "Not possible", "about": "The player asks for something that is not possible", "shown": false, "sound": "not_allowed"},
		"won": {"name": "The battle is won", "about": "After army.fight()", "text": "{lost} units did not come back.", "icon": "flag"},
		"lost": {"name": "The battle is lost", "about": "After army.fight()", "text": "{lost} units did not come back.", "icon": "alert"},
		"draw": {"name": "Nobody wins the battle", "about": "After army.fight()", "text": "{lost} units did not come back.", "icon": "shield"},
	},
	"columns": [
		{"key": "about", "title": "When", "type": "text", "start": ""},
		{"key": "shown", "title": "Message", "type": "flag", "start": true},
		{"key": "text", "title": "Text", "type": "text", "start": ""},
		{"key": "icon", "title": "Picture", "type": "one", "start": "sword", "icons": true},
		{"key": "sound", "title": "Sound", "type": "one", "start": "", "things": "SoundDef"},
	],
}

const COLORS := {
	"file": "unit_colors", "title": "Colors of the card", "fixed": true, "used_in": [], "about": "",
	"first": {"good": {"name": "Good", "color": Color("#3f7a35")}, "bad": {"name": "Bad, not enough", "color": Color("#a3271c")}},
	"columns": [{"key": "color", "title": "Color", "type": "color", "start": Color.WHITE}],
}

const TEXTS := {
	"file": "army_texts", "title": "Words of the Army window", "fixed": true, "used_in": [],
	"about": "What the player reads. What is in {brackets} is replaced.",
	"first": {
		"title": {"name": "Army", "about": "Title of the window"},
		"no_units": {"name": "There are no units yet.", "about": "Instead of an empty list"},
		"totals": {"name": "{count} units · upkeep per day: {upkeep}", "about": "Top line"},
		"nothing": {"name": "nothing", "about": "Upkeep of an army that needs none"},
		"other": {"name": "Others", "about": "Heading of units without a kind, if others have one"},
		"row": {"name": "{name}  ×{count}", "about": "A unit in the list"},
		"level": {"name": "{name} Lvl. {level}", "about": "Name of a level"},
		"level_button": {"name": "Lvl. {level}  ×{count}", "about": "Button of a level"},
		"train": {"name": "Train", "about": "Button"},
		"upgrade": {"name": "Upgrade", "about": "Button"},
		"dismiss": {"name": "Dismiss", "about": "Button"},
		"dismiss_tip": {"name": "One of them goes home; its men become workers again", "about": "Explains the button"},
		"price": {"name": "Costs {price}", "about": "Explains the button Upgrade"},
		"free": {"name": "Free", "about": "An upgrade that costs nothing"},
		"in_training": {"name": "In training: {orders}", "about": "Bottom line"},
		"order": {"name": "{unit} ({days})", "about": "One unit in training"},
		"waiting": {"name": "waiting", "about": "One that has no place yet, instead of its days"},
		"idle": {"name": "Nobody is in training. {places} units can be trained at the same time.", "about": "Bottom line"},
		"days": {"name": "{count} days", "about": ""},
		"one_day": {"name": "1 day", "about": ""},
		"model": {"name": "Type: {model}", "about": "Card"},
		"research": {"name": "• Research: {tech}", "about": "Card"},
		"buildings": {"name": "• In a single province: {buildings}", "about": "Card"},
		"condition": {"name": "• {condition}", "about": "Card"},
		"costs": {"name": "Costs:", "about": "Card"},
		"upkeep": {"name": "Daily upkeep:", "about": "Card"},
		"time": {"name": "Production time: {days}", "about": "Card"},
		"comes": {"name": "{count} come at once", "about": "Card, if more than one is trained together"},
		"attacking": {"name": "Attacking", "about": "Card"},
		"defending": {"name": "Defending", "about": "Card"},
		"range": {"name": "Attack range: {km} km", "about": "Card"},
		"reload": {"name": "Hits every {rounds} rounds", "about": "Card"},
		"ammo": {"name": "Can shoot {shots} times", "about": "Card"},
		"nerve": {"name": "Runs away below {health}% of its health", "about": "Card"},
		"terrain": {"name": "Terrain", "about": "Head of the terrain table"},
		"hit_points": {"name": "HP", "about": "Head of the terrain table"},
		"armor": {"name": "Armor class", "about": "Head of the terrain table"},
		"speed": {"name": "Speed", "about": "Head of the terrain table"},
		"speed_value": {"name": "{speed} km/h", "about": "Terrain table"},
		"strength": {"name": "Strength", "about": "Head of the terrain table"},
		"cannot_enter": {"name": "Cannot enter", "about": "Terrain table"},
		"not_enough": {"name": "Not enough: {what}", "about": "Why something cannot be paid"},
		"instead": {"name": "Lvl. {level} is trained instead", "about": "An old level"},
		"need_buildings": {"name": "Needs in one province: {buildings}", "about": "Why it cannot be trained"},
		"most": {"name": "Not more than {count} of them", "about": "Why it cannot be trained"},
		"full": {"name": "No more orders can wait", "about": "Why it cannot be trained"},
		"none_there": {"name": "There are none", "about": "Why it cannot be upgraded"},
		"no_newer": {"name": "No newer level is known", "about": "Why it cannot be upgraded"},
	},
	"columns": [{"key": "about", "title": "Where it is", "type": "text", "start": ""}],
}


## Words of the window with everything in {brackets} replaced.
static func text(key: String, words := {}) -> String:
	return MadeLists.title(TEXTS, key).format(words)


static func days(count: int) -> String:
	return text("one_day") if count == 1 else text("days", {"count": count})


static func color(key: String) -> Color:
	return MadeLists.value(COLORS, key, "color")
