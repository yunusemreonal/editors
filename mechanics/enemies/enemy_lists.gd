@tool
class_name EnemyLists
## Lists behind the enemies. They are only the beginning: change, add and delete in Enemies > Definitions.
## Read them with MadeLists: MadeLists.value(EnemyLists.WALKS, "zigzag", "quick")

const RED := Color("#e8493f")
const ICONS := "res://addons/ui_kit/icons/"

const FAMILIES := {
	"file": "enemy_families", "title": "Families", "used_in": [["EnemyDef", "family"]],
	"about": "Enemies are listed under these headings. A family can be weak against a kind of damage; what an enemy says for itself counts more.",
	"first": {
		"beasts": {"name": "Beasts", "color": Color("#b98a5a")},
		"people": {"name": "People", "color": Color("#7f9ad1")},
		"undead": {"name": "Undead", "color": Color("#a9b8a0")},
		"spirits": {"name": "Spirits", "color": Color("#b99af0")},
		"stone": {"name": "Made of stone", "color": Color("#8d93a3")},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#8d8d8d")},
		{"key": "weak", "title": "Weak against", "type": "several", "list": BattleLists.DAMAGE, "start": []},
		{"key": "weak_times", "title": "Then the damage is", "type": "number", "start": 1.5, "low": 0, "high": 10, "step": 0.05, "unit": "×"},
		{"key": "strong", "title": "Strong against", "type": "several", "list": BattleLists.DAMAGE, "start": []},
		{"key": "strong_times", "title": "Then the damage is", "type": "number", "start": 0.5, "low": 0, "high": 10, "step": 0.05, "unit": "×"},
		{"key": "helps", "title": "Notice together", "type": "flag", "start": false, "tip": "When one notices the player, all of its family in the room do"},
	],
}

const RANKS := {
	"file": "enemy_ranks", "title": "Ranks", "used_in": [["EnemyDef", "rank"]], "least": 1,
	"about": "How important an enemy is: where its health is shown, and how much stronger that makes it.",
	"first": {
		"normal": {"name": "Normal"},
		"elite": {"name": "Elite", "health": 2.0, "damage": 1.5, "coins": 3.0, "glow": Color("#f5c542"), "bar": "always"},
		"boss": {"name": "Boss", "bar": "screen"},
	},
	"columns": [
		{"key": "bar", "title": "Its health is shown", "type": "choice", "start": "hurt", "options": {"hurt": "above it, once it was hit", "always": "always above it", "screen": "large, at the top of the screen", "none": "nowhere"}},
		{"key": "health", "title": "Health", "type": "number", "start": 1.0, "low": 0.1, "high": 100, "step": 0.05, "unit": "×"},
		{"key": "damage", "title": "Damage", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"},
		{"key": "speed", "title": "Speed", "type": "number", "start": 1.0, "low": 0, "high": 10, "step": 0.05, "unit": "×"},
		{"key": "size", "title": "Size", "type": "number", "start": 1.0, "low": 0.1, "high": 10, "step": 0.05, "unit": "×", "tip": "Of its picture"},
		{"key": "coins", "title": "Coins", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.1, "unit": "×"},
		{"key": "glow", "title": "Glows", "type": "color", "start": Color(0, 0, 0, 0), "tip": "A light on the floor around it. Transparent: none"},
		{"key": "color", "title": "Color of the health", "type": "color", "start": Color("#e0564b")},
	],
}

const _WAITS := ["wanders", "patrols"]
const IDLES := {
	"file": "enemy_idles", "title": "Until it sees you", "used_in": [["EnemyDef", "before"]], "least": 1,
	"about": "What an enemy does before it notices the player.",
	"first": {
		"stands": {"name": "stands still", "does": "stands"},
		"wanders": {"name": "walks around", "does": "wanders"},
		"hides": {"name": "hides", "does": "hides"},
		"patrols": {"name": "walks to and fro", "does": "patrols", "far": 130.0, "from": 0.5, "to": 1.0},
		"looks": {"name": "stands and looks around", "does": "turns", "view": 110.0, "from": 1.0, "to": 2.5},
		"sleeps": {"name": "sleeps", "does": "stands", "sight": 0.3, "sign": "z"},
	},
	"columns": [
		{"key": "does", "title": "It", "type": "choice", "start": "stands", "again": true, "options": {"stands": "stands still", "wanders": "walks around its place", "patrols": "walks to and fro", "turns": "stands and turns", "hides": "is hidden until the player is near"}},
		{"key": "speed", "title": "Walks at", "type": "number", "start": 0.4, "low": 0, "high": 5, "step": 0.05, "unit": "× speed", "only": ["does", _WAITS]},
		{"key": "far", "title": "This far from its place", "type": "number", "start": 90.0, "low": 0, "high": 2000, "step": 5, "unit": "px", "only": ["does", _WAITS]},
		{"key": "rests", "title": "Stands still instead", "type": "number", "start": 40.0, "low": 0, "high": 100, "step": 1, "unit": "% of the time", "only": ["does", ["wanders"]]},
		{"key": "from", "title": "Something new after", "type": "number", "start": 0.8, "low": 0.05, "high": 60, "step": 0.05, "unit": "s", "only": ["does", ["wanders", "patrols", "turns"]]},
		{"key": "to", "title": "up to", "type": "number", "start": 2.2, "low": 0.05, "high": 60, "step": 0.05, "unit": "s", "only": ["does", ["wanders", "patrols", "turns"]]},
		{"key": "sight", "title": "Sees at", "type": "number", "start": 1.0, "low": 0, "high": 5, "step": 0.05, "unit": "× its sight", "tip": "0.3: somebody who sleeps"},
		{"key": "view", "title": "Sees within", "type": "number", "start": 360.0, "low": 10, "high": 360, "step": 5, "unit": "°", "tip": "360: also behind it. Less: the player can sneak up on it"},
		{"key": "safe", "title": "Nothing can hurt it", "type": "flag", "start": false},
		{"key": "sign", "title": "Shown over it", "type": "text", "start": "", "tip": "\"z\" for somebody who sleeps"},
	],
}

const _FAR := ["around", "behind", "blinks"]
const WALKS := {
	"file": "enemy_walks", "title": "Ways to come closer", "used_in": [["EnemyDef", "walks"]], "least": 1,
	"about": "How an enemy walks once it has noticed the player.",
	"first": {
		"straight": {"name": "straight", "does": "straight"},
		"zigzag": {"name": "in zigzags", "does": "zigzag"},
		"circles": {"name": "in circles around you", "does": "around"},
		"away": {"name": "away from you", "does": "away"},
		"hops": {"name": "in hops", "does": "hops"},
		"behind": {"name": "to your back", "does": "behind", "far": 60.0},
		"watched": {"name": "only while you look away", "does": "watched", "speed": 1.6},
		"blinks": {"name": "appears next to you", "does": "blinks", "far": 110.0},
		"stays": {"name": "not at all", "does": "stays"},
	},
	"columns": [
		{"key": "does", "title": "It", "type": "choice", "start": "straight", "again": true, "options": {"straight": "comes straight", "zigzag": "comes in zigzags", "around": "circles until it can attack", "away": "runs away", "hops": "goes and stops, again and again", "behind": "tries to get behind the player", "watched": "stands still while the player looks at it", "blinks": "disappears and appears near the player", "stays": "stays where it is"}},
		{"key": "speed", "title": "Speed", "type": "number", "start": 1.0, "low": 0, "high": 10, "step": 0.05, "unit": "×"},
		{"key": "wide", "title": "To the side", "type": "number", "start": rad_to_deg(0.95), "low": 0, "high": 90, "step": 0.01, "unit": "°", "only": ["does", ["zigzag"]]},
		{"key": "quick", "title": "How quickly", "type": "number", "start": 5.0, "low": 0.1, "high": 40, "step": 0.1, "only": ["does", ["zigzag"]]},
		{"key": "far", "title": "Distance", "type": "number", "start": 130.0, "low": 0, "high": 2000, "step": 5, "unit": "px", "only": ["does", _FAR], "tip": "Circles: if the enemy itself keeps no distance"},
		{"key": "turns", "title": "Turns around every", "type": "number", "start": 5.0, "low": 0.1, "high": 600, "step": 0.1, "unit": "s", "only": ["does", ["around"]]},
		{"key": "every", "title": "Comes in every", "type": "number", "start": 3.5, "low": 0.1, "high": 600, "step": 0.1, "unit": "s", "only": ["does", ["around", "behind"]], "tip": "Only enemies without an attack: they hurt by touching"},
		{"key": "lasts", "title": "and stays for", "type": "number", "start": 1.2, "low": 0, "high": 600, "step": 0.1, "unit": "s", "only": ["does", ["around", "behind"]]},
		{"key": "goes", "title": "Goes for", "type": "number", "start": 0.35, "low": 0.05, "high": 60, "step": 0.05, "unit": "s", "only": ["does", ["hops"]]},
		{"key": "stops", "title": "Stops for", "type": "number", "start": 0.45, "low": 0, "high": 60, "step": 0.05, "unit": "s", "only": ["does", ["hops"]]},
		{"key": "again", "title": "Every", "type": "number", "start": 3.0, "low": 0.2, "high": 600, "step": 0.1, "unit": "s", "only": ["does", ["blinks"]]},
		{"key": "view", "title": "The player sees", "type": "number", "start": 120.0, "low": 10, "high": 360, "step": 5, "unit": "°", "only": ["does", ["watched"]]},
	],
}

const ATTACKS := {
	"file": "attack_kinds", "title": "Kinds of attacks", "used_in": [["EnemyAttack", "kind"]], "least": 1,
	"about": "What an attack does, and how it is announced on the floor.",
	"first": {
		"swing": {"name": "Swing", "does": "swing"},
		"circle": {"name": "All around", "does": "circle"},
		"dash": {"name": "Dash", "does": "dash"},
		"shot": {"name": "Shot", "does": "shot"},
		"jump": {"name": "Jump", "does": "jump", "safe": true},
		"ground": {"name": "On the ground", "does": "ground"},
		"summon": {"name": "Call enemies", "does": "summon", "color": Color("#b99af0")},
		"beam": {"name": "Beam", "does": "beam"},
		"heal": {"name": "Heal", "does": "heal", "color": Color("#8fe07a")},
		"blink": {"name": "Appear behind you", "does": "blink", "color": Color("#b99af0"), "safe": true},
	},
	"columns": [
		{"key": "does", "title": "What it does", "type": "choice", "start": "swing", "again": true, "options": {"swing": "Hits a piece of a circle in front of it", "circle": "Hits everything around it", "dash": "Throws itself forward", "shot": "Shoots", "jump": "Leaps to where the player is", "ground": "Places on the floor that hurt a moment later", "summon": "Calls other enemies", "beam": "A long line that can turn", "heal": "Heals itself and its friends", "blink": "Disappears and appears near the player"}},
		{"key": "color", "title": "Color of the warning", "type": "color", "start": RED},
		{"key": "warning", "title": "Warning", "type": "choice", "start": "fills", "options": {"fills": "fills up until it hits", "edge": "only the edge", "blinks": "blinks faster and faster", "none": "none"}},
		{"key": "safe", "title": "Nothing can hurt it while it hits", "type": "flag", "start": false},
		{"key": "high", "title": "Jumps this high", "type": "number", "start": 70.0, "low": 0, "high": 1000, "step": 1, "unit": "px", "only": ["does", ["jump"]]},
	],
}

const DEATHS := {
	"file": "enemy_deaths", "title": "How they disappear", "used_in": [["EnemyDef", "dies"]], "least": 1,
	"first": {
		"squash": {"name": "sinks down", "does": "squash"},
		"fades": {"name": "fades away", "does": "fades", "seconds": 0.6},
		"bursts": {"name": "bursts", "does": "bursts", "seconds": 0.3, "color": Color("#f7a63b")},
		"spins": {"name": "spins and shrinks", "does": "spins", "seconds": 0.5},
		"stays": {"name": "stays on the floor for a while", "does": "falls", "seconds": 4.0},
	},
	"columns": [
		{"key": "does", "title": "It", "type": "choice", "start": "squash", "options": {"squash": "sinks down", "fades": "fades away", "bursts": "bursts in a flash", "spins": "spins and shrinks", "falls": "falls over and stays for a while"}},
		{"key": "seconds", "title": "Takes", "type": "number", "start": 0.25, "low": 0.05, "high": 60, "step": 0.05, "unit": "s"},
		{"key": "color", "title": "Flash", "type": "color", "start": Color(0, 0, 0, 0), "tip": "Transparent: none"},
		{"key": "sound", "title": "Sound", "type": "choice", "start": "enemy_dies", "none": "None", "sounds": true, "tip": "If the enemy has none of its own"},
	],
}

const TIMES := {
	"file": "attack_times", "title": "Parts of an attack", "fixed": true,
	"about": "Names and colors of the bar with the times of an attack.",
	"first": {
		"ready_time": {"name": "Gets ready", "color": Color("#d9a441")},
		"hit_time": {"name": "Hits", "color": Color("#d9534a")},
		"recover_time": {"name": "Stands still", "color": Color("#5b86b8")},
		"rest_time": {"name": "Not again for", "color": Color("#4a4756")},
	},
	"columns": [{"key": "color", "title": "Color", "type": "color", "start": Color.GRAY}],
}

const PLAYERS := {
	"file": "trial_players", "title": "Players that try a fight", "least": 1,
	"about": "Who fights on the pages \"Try it\", in the Item screen and in the Dungeon screen. Those that play alone are as good as these numbers.",
	"first": {
		"you": {"name": "You", "plays": "you"},
		"stands": {"name": "Just stands there", "plays": "nobody"},
		"beginner": {"name": "Beginner", "plays": "alone", "notices": 0.5, "care": 45.0, "hesitates": 0.45, "color": Color("#8fbf6a")},
		"average": {"name": "Average", "plays": "alone", "notices": 0.36, "care": 75.0, "hesitates": 0.2, "color": Color("#d9a441")},
		"good": {"name": "Good", "plays": "alone", "notices": 0.25, "care": 95.0, "hesitates": 0.06, "color": Color("#d9534a")},
	},
	"columns": [
		{"key": "plays", "title": "Who plays", "type": "choice", "start": "alone", "again": true, "options": {"you": "You, with keys and mouse", "nobody": "Nobody", "alone": "It plays alone"}},
		{"key": "notices", "title": "Notices an attack after", "type": "number", "start": 0.36, "low": 0, "high": 5, "step": 0.01, "unit": "s", "only": ["plays", ["alone"]]},
		{"key": "care", "title": "Tries to get away", "type": "number", "start": 75.0, "low": 0, "high": 100, "step": 1, "unit": "% of the time", "only": ["plays", ["alone"]]},
		{"key": "hesitates", "title": "Hesitates between two strikes", "type": "number", "start": 0.2, "low": 0, "high": 10, "step": 0.01, "unit": "s", "only": ["plays", ["alone"]]},
		{"key": "color", "title": "Color", "type": "color", "start": Color("#8d8d8d")},
	],
}

const TRIALS := {
	"file": "trial_rules", "title": "Trials", "fixed": true,
	"about": "The empty room where fights are tried, and how often.",
	"first": {"room": {"name": "The room for trials"}},
	"columns": [
		{"key": "wide", "title": "Width", "type": "number", "start": 620.0, "low": 100, "high": 5000, "step": 10, "unit": "px"},
		{"key": "high", "title": "Height", "type": "number", "start": 400.0, "low": 100, "high": 5000, "step": 10, "unit": "px"},
		{"key": "limit", "title": "A fight is over after", "type": "number", "start": 90.0, "low": 5, "high": 3600, "step": 5, "unit": "s", "tip": "It counts as not won"},
		{"key": "fights", "title": "Fights for a result", "type": "number", "start": 100, "low": 1, "high": 2000, "step": 1, "tip": "On the page \"Try it\""},
		{"key": "quick", "title": "Fights for a quick result", "type": "number", "start": 20, "low": 1, "high": 2000, "step": 1, "tip": "Where many enemies, rooms or items are compared"},
		{"key": "judge", "title": "Fair means fair for", "type": "one", "records": "trial_players", "start": "average", "tip": "Rooms, items and the Enemy Maker are measured with this player"},
	],
}

const CHECKS := {
	"file": "enemy_checks", "title": "Warnings", "fixed": true,
	"about": "What the editor warns about. Your game may have other ideas of what is fair: change the numbers or turn a warning off.",
	"first": {
		"picture": {"name": "It has no picture"},
		"fast": {"name": "An attack comes too fast", "limit": 0.25},
		"floor": {"name": "Places on the floor hurt too fast", "limit": 0.5},
		"short": {"name": "An attack starts farther away than it reaches", "limit": 14.0},
		"distance": {"name": "It stays farther away than its attacks start"},
		"harmless": {"name": "It cannot hurt the player"},
		"untouchable": {"name": "Hardly anything hurts it"},
		"blast": {"name": "A blast again and again without a warning", "limit": 0.25},
	},
	"columns": [
		{"key": "on", "title": "Warn about it", "type": "flag", "start": true},
		{"key": "limit", "title": "Limit", "type": "number", "start": 0.0, "low": 0, "high": 1000, "step": 0.01, "tip": "Seconds, or pixels for the distance"},
	],
}

## What an attack begins with. "Keep as a start..." on the page Attacks adds one.
const ATTACK_STARTS := {
	"file": "attack_starts", "title": "Attacks to begin with",
	"about": "Offered below \"+ Attack\" and in the Enemy Maker. To change one: put it on an enemy, change it there, and keep it under the same name.",
	"first": {
		"swing": {"name": "Swing", "about": "A blow in front of it", "values": {"kind": "swing", "reach": 75.0, "to_distance": 70.0, "angle": 110.0}},
		"all_around": {"name": "All around", "about": "Hits everybody close to it", "values": {"kind": "circle", "reach": 95.0, "to_distance": 85.0, "ready_time": 0.7, "push": 60.0}},
		"whirl": {"name": "Whirl", "about": "Turns and walks at the same time", "values": {"kind": "circle", "reach": 60.0, "to_distance": 130.0, "ready_time": 0.6, "hit_time": 1.6, "again": 0.5, "walks": 0.9, "recover_time": 0.9, "rest_time": 4.0}},
		"stab": {"name": "Stab", "about": "Narrow and far", "values": {"kind": "swing", "reach": 115.0, "to_distance": 105.0, "angle": 24.0, "ready_time": 0.45, "hit_time": 0.1}},
		"dash": {"name": "Dash", "about": "Throws itself at the player", "values": {"kind": "dash", "reach": 170.0, "to_distance": 180.0, "from_distance": 40.0, "hit_time": 0.35, "recover_time": 0.7, "rest_time": 2.0}},
		"shot": {"name": "Shot", "about": "One, straight", "values": {"kind": "shot", "reach": 450.0, "to_distance": 330.0, "from_distance": 50.0, "hit_time": 0.05, "angle": 0.0}},
		"three_shots": {"name": "Three shots", "about": "A fan", "values": {"kind": "shot", "reach": 450.0, "to_distance": 330.0, "from_distance": 50.0, "hit_time": 0.05, "angle": 40.0, "shots": 3}},
		"ring": {"name": "Ring of shots", "about": "Ten in all directions", "values": {"kind": "shot", "reach": 400.0, "to_distance": 300.0, "hit_time": 0.05, "angle": 360.0, "shots": 10, "ready_time": 0.8, "shot_speed": 180.0, "rest_time": 3.0}},
		"spiral": {"name": "Spiral of shots", "about": "Rings that turn", "values": {"kind": "shot", "reach": 420.0, "to_distance": 320.0, "angle": 360.0, "shots": 4, "bursts": 12, "burst_gap": 0.12, "burst_turn": 14.0, "ready_time": 0.8, "shot_speed": 170.0, "rest_time": 4.0}},
		"volley": {"name": "Quick volley", "about": "Four, one after the other", "values": {"kind": "shot", "reach": 450.0, "to_distance": 330.0, "angle": 0.0, "bursts": 4, "burst_gap": 0.14, "ready_time": 0.6, "rest_time": 2.5}},
		"follower": {"name": "Shot that follows", "about": "Slow, turns to the player", "values": {"kind": "shot", "reach": 520.0, "to_distance": 340.0, "angle": 0.0, "hit_time": 0.05, "homing": 90.0, "shot_speed": 170.0, "rest_time": 2.0}},
		"bomb": {"name": "Exploding shot", "about": "A blast where it ends", "values": {"kind": "shot", "reach": 380.0, "to_distance": 320.0, "angle": 0.0, "hit_time": 0.05, "blast": 55.0, "shot_speed": 200.0, "shot_size": 11.0, "ready_time": 0.7, "rest_time": 2.5}},
		"bouncer": {"name": "Shot that bounces", "about": "Comes back from the walls", "values": {"kind": "shot", "reach": 900.0, "to_distance": 330.0, "angle": 30.0, "shots": 2, "hit_time": 0.05, "bounces": 3, "shot_speed": 230.0, "rest_time": 2.5}},
		"jump": {"name": "Jump", "about": "Leaps to where the player is", "values": {"kind": "jump", "reach": 70.0, "from_distance": 60.0, "to_distance": 260.0, "ready_time": 0.5, "hit_time": 0.6, "recover_time": 0.8, "rest_time": 3.0, "push": 60.0}},
		"burning_floor": {"name": "Burning floor", "about": "Places that keep hurting", "values": {"kind": "ground", "to_distance": 340.0, "shots": 5, "ready_time": 0.6, "hit_time": 0.1, "rest_time": 5.0, "mark_time": 0.9, "mark_stays": 2.0}},
		"falling_rocks": {"name": "Falling rocks", "about": "Many small places", "values": {"kind": "ground", "to_distance": 500.0, "shots": 8, "ready_time": 0.6, "hit_time": 0.1, "rest_time": 5.0, "mark_time": 1.0, "mark_size": 38.0, "mark_spread": 180.0}},
		"helpers": {"name": "Call helpers", "about": "Two at a time, four at most", "values": {"kind": "summon", "damage": 0, "to_distance": 400.0, "shots": 2, "most": 4, "ready_time": 0.9, "hit_time": 0.1, "rest_time": 8.0}},
		"beam": {"name": "Beam", "about": "A long line that sweeps", "values": {"kind": "beam", "reach": 330.0, "to_distance": 300.0, "shot_size": 11.0, "burst_turn": 45.0, "ready_time": 0.9, "hit_time": 1.0, "recover_time": 0.8, "rest_time": 4.0, "push": 10.0}},
		"heal": {"name": "Heal the others", "about": "Itself and friends close to it", "values": {"kind": "heal", "damage": 3, "reach": 160.0, "to_distance": 500.0, "ready_time": 0.9, "hit_time": 0.1, "rest_time": 6.0, "push": 0.0}},
		"ambush": {"name": "Appear behind you", "about": "Best followed by a swing", "values": {"kind": "blink", "damage": 0, "reach": 60.0, "from_distance": 90.0, "to_distance": 400.0, "ready_time": 0.35, "hit_time": 0.2, "recover_time": 0.15, "rest_time": 4.0}},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
	],
}

## Phases to begin with. "Keep as a start..." on the page Phases adds one.
const PHASE_STARTS := {
	"file": "phase_starts", "title": "Phases to begin with",
	"about": "Offered below \"+ Phase\" and in the Enemy Maker.",
	"first": {
		"furious": {"name": "Furious", "about": "Faster and quicker with its attacks", "values": {"speed": 1.2, "tempo": 1.25, "color": Color("#c65046")}},
		"glass": {"name": "Cracked", "about": "Hits hard, breaks easily", "values": {"damage": 2.0, "takes": 2.0, "color": Color("#8f4bb0")}},
		"tough": {"name": "Hardened", "about": "Slow, hardly anything hurts it", "values": {"speed": 0.7, "takes": 0.5, "color": Color("#5b86b8")}},
		"last": {"name": "Last breath", "about": "Everything at once, for a short time", "values": {"below": 0.15, "speed": 1.5, "tempo": 1.6, "damage": 1.5, "color": Color("#c9973d")}},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
	],
}

const ROLES := {
	"file": "enemy_roles", "title": "Roles for the Enemy Maker",
	"about": "What the Enemy Maker begins with. Health, damage and speed are compared with the enemies that are already there.",
	"first": {
		"fodder": {"name": "Small fry", "about": "Falls after one or two hits. Good in groups.", "health": 0.4, "damage": 0.7, "speed": 1.1, "size": 0.75, "coins": 0.5, "attacks": ["dash"], "tough": 0.35, "hard": 0.4},
		"fighter": {"name": "Fighter", "about": "Comes close and strikes. The usual one.", "attacks": ["swing"]},
		"brute": {"name": "Brute", "about": "Slow, strong, cannot be stopped.", "health": 2.0, "damage": 2.0, "speed": 0.65, "size": 1.35, "coins": 2.0, "stunned": 0.0, "pushed": 0.2, "attacks": ["swing", "all_around"], "tough": 2.0, "hard": 1.6},
		"shooter": {"name": "Shooter", "about": "Stays away and shoots.", "health": 0.7, "speed": 0.9, "keeps": 190.0, "attacks": ["shot", "three_shots"], "tough": 0.8},
		"runner": {"name": "Charger", "about": "Throws itself at the player again and again.", "health": 0.9, "speed": 1.3, "walks": "zigzag", "attacks": ["dash"]},
		"jumper": {"name": "Jumper", "about": "Leaps over everything between.", "health": 0.9, "walks": "hops", "attacks": ["jump"]},
		"ghost": {"name": "Ghost", "about": "Appears behind the player.", "health": 0.7, "flies": true, "walks": "watched", "attacks": ["ambush", "swing"], "chain": true},
		"bomber": {"name": "Bomber", "about": "Runs up and explodes when it dies.", "health": 0.5, "speed": 1.35, "attacks": [], "powers": ["burst"], "touch": 1, "tough": 0.4},
		"splitter": {"name": "Splitter", "about": "Falls apart into small ones.", "health": 1.2, "attacks": ["dash"], "powers": ["splits"]},
		"shield": {"name": "Shield bearer", "about": "Only its back is open, or the moment after it struck.", "health": 1.2, "speed": 0.8, "shield": 140.0, "attacks": ["stab"], "tough": 1.6},
		"healer": {"name": "Healer", "about": "Keeps the others alive. Kill it first.", "health": 0.8, "speed": 0.9, "keeps": 230.0, "attacks": ["heal", "shot"], "tough": 0.9, "hard": 0.6},
		"caller": {"name": "Caller", "about": "Fills the room with others.", "health": 1.0, "speed": 0.7, "keeps": 220.0, "attacks": ["helpers", "follower"], "tough": 1.4},
		"tower": {"name": "Tower", "about": "Stands still and shoots in all directions.", "health": 1.4, "speed": 0.0, "walks": "stays", "pushed": 0.0, "stunned": 0.0, "attacks": ["ring", "beam"], "before": "stands", "tough": 1.2},
		"boss": {"name": "Boss", "about": "Many attacks, two phases, alone in its room.", "health": 6.0, "damage": 1.6, "speed": 0.8, "size": 2.0, "coins": 10.0, "rank": "boss", "stunned": 0.0, "pushed": 0.0, "before": "stands", "attacks": ["swing", "ring", "jump", "falling_rocks"], "phases": ["furious"], "powers": [], "tough": 7.0, "hard": 3.0},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "health", "title": "Health", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"}, {"key": "damage", "title": "Damage", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"}, {"key": "speed", "title": "Speed", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"}, {"key": "size", "title": "Size", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"}, {"key": "coins", "title": "Coins", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"},
		{"key": "tough", "title": "A fight takes", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×", "tip": "Compared with the usual one; used when the Maker tries it"}, {"key": "hard", "title": "It costs the player", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×", "tip": "Health, compared with the usual enemy"},
		{"key": "rank", "title": "Rank", "type": "one", "list": RANKS, "start": "normal"},
		{"key": "before", "title": "Until it sees you", "type": "one", "list": IDLES, "start": "wanders"},
		{"key": "walks", "title": "Then it comes", "type": "one", "list": WALKS, "start": "straight"},
		{"key": "keeps", "title": "Keeps distance", "type": "number", "start": 0.0, "low": 0, "high": 2000, "step": 5, "unit": "px"},
		{"key": "flies", "title": "Flies", "type": "flag", "start": false},
		{"key": "pushed", "title": "Pushed back", "type": "number", "start": 1.0, "low": 0, "high": 5, "step": 0.05, "unit": "×"},
		{"key": "stunned", "title": "A hit stops it for", "type": "number", "start": 0.25, "low": 0, "high": 5, "step": 0.05, "unit": "s"},
		{"key": "touch", "title": "Touching it", "type": "number", "start": 1, "low": 0, "high": 100, "step": 1, "unit": "damage"},
		{"key": "shield", "title": "Shield", "type": "number", "start": 0.0, "low": 0, "high": 360, "step": 5, "unit": "°"},
		{"key": "attacks", "title": "Attacks", "type": "several", "list": ATTACK_STARTS, "start": []},
		{"key": "chain", "title": "One after the other", "type": "flag", "start": false, "tip": "The first attack is followed by the second at once"},
		{"key": "powers", "title": "Powers", "type": "several", "list": BattleLists.POWER_STARTS, "start": []},
		{"key": "phases", "title": "Phases", "type": "several", "list": PHASE_STARTS, "start": []},
	],
}

const VARIANTS := {
	"file": "enemy_variants", "title": "Variants for the Enemy Maker",
	"about": "Makes other versions of an enemy: \"Fire %s\" of a slime is a Fire Slime.",
	"first": {
		"small": {"name": "Small", "called": "Small %s", "health": 0.5, "damage": 0.7, "speed": 1.2, "size": 0.7, "coins": 0.5},
		"big": {"name": "Big", "called": "Big %s", "health": 2.0, "damage": 1.5, "speed": 0.8, "size": 1.4, "coins": 2.0},
		"fire": {"name": "Fire", "called": "Fire %s", "tint": Color("#ff9a6a"), "kind": "Fire", "effect": "burning", "weak": ["Ice"], "strong": ["Fire"], "coins": 1.5},
		"ice": {"name": "Ice", "called": "Ice %s", "tint": Color("#8fd8ff"), "kind": "Ice", "effect": "cold", "weak": ["Fire"], "strong": ["Ice"], "speed": 0.9, "coins": 1.5},
		"poison": {"name": "Poison", "called": "Poisonous %s", "tint": Color("#a4e070"), "kind": "Poison", "effect": "poisoned", "strong": ["Poison"], "coins": 1.5},
		"storm": {"name": "Lightning", "called": "Storm %s", "tint": Color("#ffe88a"), "kind": "Lightning", "effect": "shocked", "strong": ["Lightning"], "speed": 1.15, "coins": 1.5},
		"elite": {"name": "Elite", "called": "Elite %s", "rank": "elite", "size": 1.15},
		"king": {"name": "King", "called": "King %s", "rank": "boss", "health": 8.0, "damage": 1.5, "size": 2.0, "coins": 10.0, "attacks": ["ring", "helpers"], "phases": ["furious"]},
		"bursting": {"name": "Bursting", "called": "Bursting %s", "tint": Color("#ff8080"), "health": 0.7, "powers": ["burst"]},
		"shadow": {"name": "Shadow", "called": "Shadow %s", "tint": Color("#7a6a9a"), "speed": 1.3, "health": 0.8, "attacks": ["ambush"], "coins": 1.5},
	},
	"columns": [
		{"key": "called", "title": "Its name", "type": "text", "start": "%s", "tip": "%s is the name of the enemy it is made of"},
		{"key": "tint", "title": "Colored", "type": "color", "start": Color.WHITE, "tip": "White: as it is"},
		{"key": "health", "title": "Health", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"}, {"key": "damage", "title": "Damage", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"}, {"key": "speed", "title": "Speed", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"}, {"key": "tempo", "title": "Attacks quicker", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"}, {"key": "size", "title": "Size", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"}, {"key": "coins", "title": "Coins", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.05, "unit": "×"},
		{"key": "kind", "title": "Its attacks do", "type": "one", "list": BattleLists.DAMAGE, "none": "(as before)", "start": ""},
		{"key": "effect", "title": "They also give", "type": "one", "things": "EffectDef", "start": ""},
		{"key": "weak", "title": "Weak against", "type": "several", "list": BattleLists.DAMAGE, "start": []},
		{"key": "strong", "title": "Strong against", "type": "several", "list": BattleLists.DAMAGE, "start": []},
		{"key": "rank", "title": "Rank", "type": "one", "list": RANKS, "none": "(as before)", "start": ""},
		{"key": "attacks", "title": "More attacks", "type": "several", "list": ATTACK_STARTS, "start": []},
		{"key": "powers", "title": "More powers", "type": "several", "list": BattleLists.POWER_STARTS, "start": []},
		{"key": "phases", "title": "More phases", "type": "several", "list": PHASE_STARTS, "start": []},
	],
}


## Everything an attack, a power or a phase begins with. Pictures and other resources in it are shared.
static func begin(made: Resource, list: Dictionary, key: String) -> Resource:
	var start: Dictionary = MadeLists.record(list, key).get("values", {})
	for property: String in start:
		var now: Variant = start[property]
		made.set(property, now.duplicate() if now is Array or now is Dictionary else now)
	if made.get("name") != null:
		made.name = MadeLists.title(list, key)
	return made


## What is different from a fresh one: what "Keep as a start..." writes down.
static func values_of(thing: Resource) -> Dictionary:
	var fresh: Resource = thing.get_script().new()
	var result := {}
	for property in thing.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["usage"] & PROPERTY_USAGE_STORAGE:
			var key: String = property["name"]
			if key != "name" and thing.get(key) != fresh.get(key):
				var now: Variant = thing.get(key)
				result[key] = now.duplicate() if now is Array or now is Dictionary else now
	return result


## Is this warning wanted? limit: its number.
static func warns(key: String) -> bool:
	return MadeLists.value(CHECKS, key, "on")


static func limit(key: String) -> float:
	return MadeLists.value(CHECKS, key, "limit")
