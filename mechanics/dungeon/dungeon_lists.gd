@tool
class_name DungeonLists
## Lists behind the dungeons: what a floor can be made of, what can stand on it, locks, looks, how random dungeons are
## put together. They are only the beginning: change, add and delete in Dungeon > Definitions.
## Read them with MadeLists: MadeLists.value(DungeonLists.LOCKS, "gold", "color")
## Cells and things are asked for all the time; cell("pit") and thing("chest") give a whole record, starts filled in.

const P := "res://mechanics/dungeon/pictures/"
const CLEAR := Color(0, 0, 0, 0)

const _HURTS := {"player": "The player", "enemies": "Enemies", "both": "Everybody"}
const _BY := {"weapon": "A strike of the weapon", "blast": "An explosion", "both": "Both", "never": "Nothing"}
const _LIGHT := [
	{"key": "light", "title": "Gives light", "type": "number", "start": 0.0, "low": 0, "high": 4, "step": 0.05, "tip": "0: none. A torch has 0.75", "again": true},
	{"key": "light_color", "title": "Its light", "type": "color", "start": Color(1.0, 0.72, 0.4)},
	{"key": "light_size", "title": "Size of the light", "type": "number", "start": 1.0, "low": 0.1, "high": 10, "step": 0.05, "unit": "×"},
	{"key": "flickers", "title": "Flickers", "type": "number", "start": 0.05, "low": 0, "high": 1, "step": 0.01},
]

## What a floor plan is drawn with. "wall" is the one that follows the floor by itself.
const CELLS := {
	"file": "dungeon_cells", "title": "Floor, walls, traps", "used_in": [["DungeonRoom", "legend="]], "least": 2,
	"about": "Everything a room can be drawn with. Each of these is a tool in the Rooms screen. \"Wall\" grows around the floor by itself, so it should stay.",
	"first": {
		"floor": {"name": "Floor", "about": "Walls grow around it by themselves.", "map": Color("#a49cb8")},
		"wall": {"name": "Wall", "about": "Walls inside the room.", "blocks": "all", "sight": true, "looks": "wall", "map": Color("#4c4560")},
		"pit": {"name": "Pit", "about": "Nobody can walk here, but shots and flying enemies pass.", "blocks": "walkers", "looks": "pit", "map": Color("#17131f")},
		"spikes": {"name": "Spikes", "about": "Spikes that go up and down.", "picture": P + "spikes_down.svg", "picture_up": P + "spikes_up.svg", "map": Color("#c9785d"),
			"hurts_as": "spike_damage", "rests_as": "spikes_down", "works_as": "spikes_up", "avoid": 5.0},
		"cracked": {"name": "Cracked wall", "about": "Looks like a wall with a crack; the sword breaks it. For secret corners and shortcuts.", "blocks": "all", "sight": true, "looks": "wall", "picture": P + "crack.svg", "map": Color("#7d7494"),
			"breaks": "weapon", "becomes": "floor", "sound": "wall_breaks"},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "blocks", "title": "Stands in the way of", "type": "choice", "start": "nobody", "options": {"nobody": "Nobody", "walkers": "Everybody who walks", "all": "Everybody"}},
		{"key": "sight", "title": "Stops shots and sight", "type": "flag", "start": false},
		{"key": "looks", "title": "Below its picture is", "type": "choice", "start": "floor", "options": {"floor": "the floor of the dungeon", "wall": "the wall of the dungeon", "pit": "the pit of the dungeon", "nothing": "nothing: the picture fills the cell"}, "tip": "The look of a dungeon decides how these are drawn"},
		{"key": "picture", "title": "Picture", "type": "icon", "start": ""},
		{"key": "picture_2", "title": "Another picture", "type": "icon", "start": "", "tip": "Here and there, so that it does not look the same everywhere"},
		{"key": "picture_up", "title": "Picture while it works", "type": "icon", "start": "", "tip": "For a trap that rests in between: spikes that are up, a flame that burns"},
		{"key": "turned", "title": "Turned by", "type": "number", "start": 0, "low": 0, "high": 270, "step": 90, "unit": "°"},
		{"key": "color", "title": "Colored", "type": "color", "start": Color.WHITE},
		{"key": "map", "title": "Color on small maps", "type": "color", "start": Color("#a49cb8")},
		{"key": "hurts", "title": "Damage", "type": "number", "start": 0, "low": 0, "high": 1000, "step": 1},
		{"key": "hurts_as", "title": "... or the game value", "type": "one", "values": true, "none": "(the number above)", "start": "", "tip": "Then items can change it: boots that make spikes harmless"},
		{"key": "kind", "title": "Kind of damage", "type": "one", "list": BattleLists.DAMAGE, "none": "(plain)", "start": ""},
		{"key": "effect", "title": "Also gives", "type": "one", "things": "EffectDef", "start": ""},
		{"key": "who", "title": "It does this to", "type": "choice", "start": "player", "options": _HURTS},
		{"key": "every", "title": "Again every", "type": "number", "start": 0.6, "low": 0.05, "high": 60, "step": 0.05, "unit": "s", "tip": "For enemies and effects. The player is safe for a moment after every hit anyway"},
		{"key": "rests", "title": "Rests for", "type": "number", "start": 0.0, "low": 0, "high": 60, "step": 0.1, "unit": "s", "tip": "0: it always works"},
		{"key": "rests_as", "title": "... or the game value", "type": "one", "values": true, "none": "(the number above)", "start": ""},
		{"key": "works", "title": "Then works for", "type": "number", "start": 1.0, "low": 0.1, "high": 60, "step": 0.1, "unit": "s"},
		{"key": "works_as", "title": "... or the game value", "type": "one", "values": true, "none": "(the number above)", "start": ""},
		{"key": "speed", "title": "One walks here", "type": "number", "start": 1.0, "low": 0, "high": 5, "step": 0.05, "unit": "×", "tip": "0.5: mud. Flying enemies do not care"},
		{"key": "slides", "title": "Slippery", "type": "number", "start": 0.0, "low": 0, "high": 1, "step": 0.05, "tip": "0: not at all, 1: like wet ice"},
		{"key": "moves", "title": "Carries along", "type": "number", "start": 0.0, "low": 0, "high": 1000, "step": 5, "unit": "px/s"},
		{"key": "way", "title": "... to the", "type": "choice", "start": "right", "options": {"up": "top", "right": "right", "down": "bottom", "left": "left"}},
		{"key": "back", "title": "One falls in", "type": "flag", "start": false, "tip": "The player loses the damage above and is back on firm ground. A dodge jumps over it; enemies walk around it"},
		{"key": "breaks", "title": "Broken by", "type": "choice", "start": "never", "options": _BY},
		{"key": "crumbles", "title": "Gives way after", "type": "number", "start": 0.0, "low": 0, "high": 60, "step": 0.1, "unit": "s", "tip": "Once somebody has stepped on it. 0: never"},
		{"key": "becomes", "title": "Then it is", "type": "one", "records": "dungeon_cells", "start": "floor", "tip": "After it was broken or gave way"},
		{"key": "returns", "title": "Comes back after", "type": "number", "start": 0.0, "low": 0, "high": 600, "step": 0.5, "unit": "s", "tip": "0: never"},
		{"key": "sound", "title": "Sound", "type": "one", "sounds": true, "start": "", "tip": "When it breaks, gives way, or hurts"},
		{"key": "avoid", "title": "Enemies go around it", "type": "number", "start": 1.0, "low": 1, "high": 100, "step": 0.5, "unit": "×", "tip": "How long the way around may be, compared with going through. 1: they do not care"},
		{"key": "after_turn", "title": "A quarter to the right it is", "type": "one", "records": "dungeon_cells", "none": "(the same)", "start": "", "tip": "When a room is turned. For everything that points somewhere"},
		{"key": "after_flip", "title": "Left and right swapped it is", "type": "one", "records": "dungeon_cells", "none": "(the same)", "start": ""},
	] + _LIGHT,
}

const _USES := ["chest"]
const _WIRED := ["switch", "gate", "carry"]
## What can stand in a room.
const THINGS := {
	"file": "dungeon_things", "title": "Things in rooms", "used_in": [["DungeonThing", "kind"]], "least": 1,
	"about": "Each of these is a tool in the Rooms screen. What it does decides which settings it has; a barrel does the same as a pot, a fountain the same as a chest.",
	"first": {
		"enemy": {"name": "Enemy", "does": "enemy", "about": "Click on the floor to put the enemy there."},
		"chest": {"name": "Chest", "does": "chest", "about": "What is in it can be chosen on the left.", "picture": P + "chest.svg", "picture_done": P + "chest_open.svg", "sound": "chest"},
		"pot": {"name": "Pot", "does": "breaks", "about": "Breaks when it is hit; there may be a coin or a heart in it.", "picture": P + "pot.svg", "sound": "pot",
			"leaves": "heart", "leaves_as": "pot_heart_chance", "or_leaves": "coin", "or_leaves_as": "pot_coin_chance"},
		"torch": {"name": "Torch", "does": "stands", "about": "Gives light. On a wall it hangs.", "picture": P + "brazier.svg", "picture_wall": P + "torch.svg", "where": "any", "light": 0.75},
		"start": {"name": "Start", "does": "start", "about": "The player begins here.", "picture": P + "start.svg"},
		"stairs": {"name": "Stairs", "does": "stairs", "about": "The way to the next dungeon.", "picture": P + "stairs.svg", "flat": true, "near": 18.0},
		"switch": {"name": "Switch", "does": "switch", "about": "Whoever steps on it opens the gates of its color. With a time it goes back up.", "picture": P + "switch.svg", "picture_done": P + "switch_down.svg", "flat": true, "near": 24.0, "sound": "switch"},
		"gate": {"name": "Gate", "does": "gate", "about": "Opens when all switches of its color are down, or when all enemies are dead.", "picture": P + "gate.svg", "sound": "gate"},
		"arrows": {"name": "Arrows", "does": "shoots", "about": "Click on a wall: a hole that shoots arrows into the room.", "picture": P + "arrows.svg", "where": "wall", "seconds": 1.5, "sound": "arrow",
			"shot": P + "arrow.svg", "damage_as": "arrow_damage", "speed_as": "arrow_speed"},
		"sign": {"name": "Sign", "does": "sign", "about": "Shows a text to whoever comes near.", "picture": P + "sign.svg", "near": 52.0, "text": "Beware!"},
		"picture": {"name": "Picture", "does": "picture", "about": "Any picture of yours: a table, bones, a carpet. You can also drag one in from the FileSystem.", "picture": P + "picture.svg", "where": "any"},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "does", "title": "It", "type": "choice", "start": "stands", "again": true, "options": {"enemy": "is an enemy", "chest": "gives something to whoever touches it", "breaks": "breaks when it is hit", "stands": "only stands there", "picture": "is a picture chosen in the room", "sign": "says something", "switch": "opens gates of its color", "gate": "stands in the way until its color is on", "shoots": "shoots again and again", "carry": "carries the player to the other one of its color", "stairs": "leads out of the dungeon", "start": "is where the player begins"}},
		{"key": "where", "title": "Can be put", "type": "choice", "start": "floor", "options": {"floor": "on the floor", "wall": "in a wall beside the floor", "any": "on the floor and on walls"}},
		{"key": "picture", "title": "Picture", "type": "icon", "start": ""},
		{"key": "picture_done", "title": "Picture afterwards", "type": "icon", "start": "", "tip": "Opened, pressed, open"},
		{"key": "picture_wall", "title": "Picture on a wall", "type": "icon", "start": ""},
		{"key": "color", "title": "Colored", "type": "color", "start": Color.WHITE},
		{"key": "size", "title": "Size", "type": "number", "start": 1.0, "low": 0.1, "high": 10, "step": 0.05, "unit": "cells"},
		{"key": "flat", "title": "Lies on the floor", "type": "flag", "start": false, "tip": "Everybody walks over it"},
		{"key": "solid", "title": "Stands in the way", "type": "flag", "start": false},
		{"key": "near", "title": "Works from", "type": "number", "start": 30.0, "low": 0, "high": 1000, "step": 1, "unit": "px", "tip": "How close the player has to be"},
		{"key": "sound", "title": "Sound", "type": "one", "sounds": true, "start": ""},
		{"key": "text", "title": "Text it begins with", "type": "text", "start": "", "only": ["does", ["sign"]]},
		{"key": "calm", "title": "Only when all enemies are dead", "type": "flag", "start": true, "only": ["does", _USES]},
		{"key": "needs", "title": "Needs a key", "type": "one", "records": "dungeon_locks", "none": "(no)", "start": "", "only": ["does", _USES]},
		{"key": "costs", "title": "Costs", "type": "number", "start": 0, "low": 0, "high": 100000, "step": 1, "unit": "coins", "only": ["does", _USES], "tip": "Can be changed for each one in the room"},
		{"key": "again", "title": "Again after", "type": "number", "start": 0.0, "low": 0, "high": 3600, "step": 0.5, "unit": "s", "only": ["does", ["chest", "carry"]], "tip": "0: a chest gives only once"},
		{"key": "gives", "title": "Begins with", "type": "one", "values": true, "none": "(nothing)", "start": "coins", "only": ["does", _USES], "tip": "What is in a new one; everything else is chosen in the room"},
		{"key": "gives_count", "title": "... this many", "type": "number", "start": 10, "low": -100000, "high": 100000, "step": 1, "only": ["does", _USES]},
		{"key": "by", "title": "Broken by", "type": "choice", "start": "weapon", "options": _BY, "only": ["does", ["breaks"]]},
		{"key": "leaves", "title": "Leaves behind", "type": "one", "records": "dungeon_pickups", "none": "(nothing)", "start": "", "only": ["does", ["breaks"]]},
		{"key": "leaves_chance", "title": "... how often", "type": "number", "start": 100, "low": 0, "high": 100, "step": 1, "unit": "%", "only": ["does", ["breaks"]]},
		{"key": "leaves_as", "title": "... or the game value", "type": "one", "values": true, "none": "(the number above)", "start": "", "only": ["does", ["breaks"]]},
		{"key": "or_leaves", "title": "Otherwise", "type": "one", "records": "dungeon_pickups", "none": "(nothing)", "start": "", "only": ["does", ["breaks"]]},
		{"key": "or_leaves_chance", "title": "... how often", "type": "number", "start": 100, "low": 0, "high": 100, "step": 1, "unit": "%", "only": ["does", ["breaks"]]},
		{"key": "or_leaves_as", "title": "... or the game value", "type": "one", "values": true, "none": "(the number above)", "start": "", "only": ["does", ["breaks"]]},
		{"key": "blast", "title": "Explodes", "type": "number", "start": 0.0, "low": 0, "high": 1000, "step": 5, "unit": "px", "tip": "How far. 0: not at all. It hurts everybody and sets off others", "only": ["does", ["breaks"]]},
		{"key": "press", "title": "Works when", "type": "choice", "start": "player", "options": {"player": "the player stands on it", "anybody": "anybody stands on it", "strike": "the weapon hits it"}, "only": ["does", ["switch"]]},
		{"key": "toggles", "title": "Off again the next time", "type": "flag", "start": false, "tip": "A lever: on, off, on...", "only": ["does", ["switch"]]},
		{"key": "seconds", "title": "Time between two", "type": "number", "start": 0.0, "low": 0, "high": 60, "step": 0.1, "unit": "s", "tip": "What a new one begins with", "only": ["does", ["shoots"]]},
		{"key": "shot", "title": "What it shoots", "type": "icon", "start": "", "only": ["does", ["shoots"]]},
		{"key": "damage", "title": "Damage", "type": "number", "start": 1, "low": 0, "high": 1000, "step": 1, "only": ["does", ["shoots", "breaks"]], "tip": "Of the shot, or of the explosion"},
		{"key": "damage_as", "title": "... or the game value", "type": "one", "values": true, "none": "(the number above)", "start": "", "only": ["does", ["shoots"]]},
		{"key": "speed", "title": "Speed", "type": "number", "start": 300.0, "low": 10, "high": 3000, "step": 10, "unit": "px/s", "only": ["does", ["shoots"]]},
		{"key": "speed_as", "title": "... or the game value", "type": "one", "values": true, "none": "(the number above)", "start": "", "only": ["does", ["shoots"]]},
		{"key": "kind", "title": "Kind of damage", "type": "one", "list": BattleLists.DAMAGE, "none": "(plain)", "start": "", "only": ["does", ["shoots", "breaks"]]},
		{"key": "effect", "title": "Also gives", "type": "one", "things": "EffectDef", "start": "", "only": ["does", ["shoots", "breaks"]]},
		{"key": "shots", "title": "Shots at once", "type": "number", "start": 1, "low": 1, "high": 100, "step": 1, "only": ["does", ["shoots"]]},
		{"key": "spread", "title": "Spread over", "type": "number", "start": 40.0, "low": 0, "high": 360, "step": 5, "unit": "°", "only": ["does", ["shoots"]]},
		{"key": "shot_size", "title": "Size of a shot", "type": "number", "start": 6.0, "low": 1, "high": 100, "step": 0.5, "unit": "px", "only": ["does", ["shoots"]]},
		{"key": "homing", "title": "Follows the player", "type": "number", "start": 0.0, "low": 0, "high": 1000, "step": 5, "unit": "°/s", "only": ["does", ["shoots"]]},
		{"key": "bounces", "title": "Bounces off walls", "type": "number", "start": 0, "low": 0, "high": 20, "step": 1, "unit": "times", "only": ["does", ["shoots"]]},
		{"key": "range", "title": "Flies up to", "type": "number", "start": 3000.0, "low": 10, "high": 10000, "step": 10, "unit": "px", "only": ["does", ["shoots"]]},
	] + _LIGHT,
}

## Switches, gates and everything else that belongs together by its color.
const CIRCUITS := {
	"file": "dungeon_circuits", "title": "Colors of switches and gates", "used_in": [["DungeonThing", "circuit"]], "least": 2,
	"about": "A switch opens the gates of its color. A color can also open by itself, once the room is empty of enemies.",
	"first": {
		"dead": {"name": "When all are dead", "when": "dead", "color": Color.WHITE},
		"orange": {"name": "Orange", "color": Color("#f0a04b")},
		"blue": {"name": "Blue", "color": Color("#5cb8e8")},
		"purple": {"name": "Purple", "color": Color("#b184e0")},
		"green": {"name": "Green", "color": Color("#8fd07a")},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#e8e2d0")},
		{"key": "when", "title": "Its gates open when", "type": "choice", "start": "all", "options": {"all": "all its switches are down", "one": "one of its switches is down", "dead": "all enemies of the room are dead"}},
	],
}

## Between two rooms. A lock that a key opens is also the key that can lie in a room.
const LOCKS := {
	"file": "dungeon_locks", "title": "Keys and locks", "used_in": [["DungeonPlace", "key"], ["DungeonPlace", "locks="], ["DungeonStep", "lock"]], "least": 1,
	"about": "What can be between two rooms. If a key opens it, that key can lie in any room of the dungeon.",
	"first": {
		"gold": {"name": "Gold", "color": Color("#f2c94c")},
		"red": {"name": "Red", "color": Color("#e0564b")},
		"blue": {"name": "Blue", "color": Color("#4f9be0")},
		"green": {"name": "Green", "color": Color("#5fbf62")},
		"hidden": {"name": "Hidden: a cracked wall", "opens": "strike", "looks": "wall", "picture": P + "crack.svg", "color": Color("#8c83a3"), "sound": "wall_breaks"},
	},
	"columns": [
		{"key": "opens", "title": "Opened by", "type": "choice", "start": "key", "again": true, "options": {"key": "its key", "strike": "a strike of the weapon", "blast": "an explosion", "coins": "coins", "dead": "the death of all enemies in the room before it", "value": "a value of the game that is not 0"}},
		{"key": "used_up", "title": "The key is used up", "type": "flag", "start": false, "only": ["opens", ["key"]], "tip": "Off: one key opens all doors of its color"},
		{"key": "costs", "title": "Costs", "type": "number", "start": 10, "low": 0, "high": 100000, "step": 1, "unit": "coins", "only": ["opens", ["coins"]]},
		{"key": "value", "title": "Which value", "type": "one", "values": true, "none": "(choose)", "start": "", "only": ["opens", ["value"]]},
		{"key": "looks", "title": "Looks like", "type": "choice", "start": "door", "options": {"door": "a door with a lock", "wall": "a wall, with the picture on it", "bars": "bars", "picture": "only the picture"}},
		{"key": "color", "title": "Color", "type": "color", "start": Color("#e8e2d0")},
		{"key": "picture", "title": "Picture on the door", "type": "icon", "start": P + "lock.svg"},
		{"key": "key_picture", "title": "Picture of the key", "type": "icon", "start": P + "key.svg", "only": ["opens", ["key"]]},
		{"key": "says", "title": "Says", "type": "text", "start": "", "tip": "Shown to whoever stands before it and cannot open it. %d is the price"},
		{"key": "sound", "title": "Sound", "type": "one", "sounds": true, "start": "doors_open"},
	],
}

const PICKUPS := {
	"file": "dungeon_pickups", "title": "Lying on the floor", "least": 0, "used_in": [],
	"about": "Small things that are picked up by walking over them. Enemies leave \"Coin\" and \"Heart\" behind; pots and barrels any of these.",
	"first": {
		"heart": {"name": "Heart", "picture": P + "heart.svg", "changes": "health", "count_as": "heart_health", "sound": "heart"},
		"coin": {"name": "Coin", "picture": P + "coin.svg", "changes": "coins", "sound": "coin"},
	},
	"columns": [
		{"key": "picture", "title": "Picture", "type": "icon", "start": ""},
		{"key": "size", "title": "Size", "type": "number", "start": 22.0, "low": 4, "high": 200, "step": 1, "unit": "px"},
		{"key": "changes", "title": "Changes", "type": "one", "values": true, "none": "(nothing)", "start": ""},
		{"key": "count", "title": "... by", "type": "number", "start": 1, "low": -100000, "high": 100000, "step": 1},
		{"key": "count_as", "title": "... or by the game value", "type": "one", "values": true, "none": "(the number above)", "start": ""},
		{"key": "says", "title": "Says", "type": "text", "start": ""},
		{"key": "sound", "title": "Sound", "type": "one", "sounds": true, "start": "coin"},
		{"key": "stays", "title": "Gone after", "type": "number", "start": 0.0, "low": 0, "high": 600, "step": 1, "unit": "s", "tip": "0: it stays"},
	],
}

const ROOM_KINDS := {
	"file": "dungeon_room_kinds", "title": "Kinds of rooms", "used_in": [["DungeonRoom", "kind"], ["DungeonStep", "kind"], ["DungeonStep", "key_in"]], "least": 1,
	"about": "What a room is good for. Random dungeons are put together by them, and the list of rooms is sorted by them.",
	"first": {
		"start": {"name": "First room", "color": Color("#8fd07a")},
		"normal": {"name": "Ordinary room", "color": Color("#a49cb8")},
		"treasure": {"name": "Treasure room", "color": Color("#f2c94c")},
		"goal": {"name": "Last room", "color": Color("#e0564b")},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "color", "title": "Color", "type": "color", "start": Color("#a49cb8")},
	],
}

## How the floor and the walls look. A dungeon has one; a single room can have another.
const LOOKS := {
	"file": "dungeon_looks", "title": "Looks", "used_in": [["DungeonDef", "look"], ["DungeonRoom", "look"]], "least": 1,
	"about": "Pictures and colors of a whole dungeon. A dungeon can still change single ones for itself.",
	"first": {
		"stone": {"name": "Stone"},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "floor", "title": "Floor", "type": "icon", "start": P + "floor_1.svg"},
		{"key": "floor_2", "title": "Floor, now and then", "type": "icon", "start": P + "floor_2.svg"},
		{"key": "floor_3", "title": "Floor, now and then", "type": "icon", "start": P + "floor_3.svg"},
		{"key": "often", "title": "... one of", "type": "number", "start": 9, "low": 1, "high": 100, "step": 1, "tip": "Every other picture is on one of this many cells"},
		{"key": "floor_color", "title": "Floor colored", "type": "color", "start": Color.WHITE},
		{"key": "wall", "title": "Wall from above", "type": "icon", "start": P + "wall.svg"},
		{"key": "wall_front", "title": "Wall from the front", "type": "icon", "start": P + "wall_front.svg"},
		{"key": "wall_color", "title": "Walls colored", "type": "color", "start": Color.WHITE},
		{"key": "pit", "title": "Pit", "type": "icon", "start": P + "pit.svg"},
		{"key": "pit_color", "title": "Pits colored", "type": "color", "start": Color.WHITE},
		{"key": "door", "title": "Locked door", "type": "icon", "start": P + "door.svg"},
		{"key": "bars", "title": "Doors in a fight", "type": "icon", "start": P + "gate.svg"},
		{"key": "door_color", "title": "Doors colored", "type": "color", "start": Color.WHITE},
		{"key": "shadow", "title": "Shadow below walls", "type": "number", "start": 28, "low": 0, "high": 100, "step": 1, "unit": "%"},
		{"key": "shadow_high", "title": "... this high", "type": "number", "start": 22, "low": 0, "high": 100, "step": 1, "unit": "% of a cell"},
		{"key": "darkness", "title": "Light in it", "type": "color", "start": CLEAR, "tip": "White: bright day, dark blue: night. Transparent: as in Numbers (darkness)"},
		{"key": "light", "title": "Torches colored", "type": "color", "start": Color.WHITE},
		{"key": "music", "title": "Music", "type": "sound", "start": null},
	],
}

## Shapes a new room can begin with. "Keep as a shape..." in the Rooms screen adds one. " " floor, "#" nothing.
const SHAPES := {
	"file": "dungeon_shapes", "title": "Shapes of rooms",
	"about": "New rooms begin with one of these, and the Room Maker stretches them. To add one: draw a room and choose \"Keep its shape...\".",
	"first": {
		"rectangle": {"name": "Rectangle", "rows": ["       ", "       ", "       ", "       ", "       "]},
		"small": {"name": "Small", "rows": ["     ", "     ", "     "]},
		"large_hall": {"name": "Large hall", "rows": ["             ", "             ", "             ", "             ", "             ", "             ", "             ", "             ", "             "]},
		"corridor": {"name": "Corridor", "rows": ["         ", "         "]},
		"tall_corridor": {"name": "Tall corridor", "rows": ["  ", "  ", "  ", "  ", "  ", "  ", "  "]},
		"cross": {"name": "Cross", "rows": ["###   ###", "###   ###", "         ", "         ", "         ", "###   ###", "###   ###"]},
		"corner": {"name": "Corner", "rows": ["       ", "       ", "       ", "   ####", "   ####", "   ####"]},
		"round": {"name": "Round", "rows": ["##     ##", "#       #", "         ", "         ", "         ", "#       #", "##     ##"]},
		"pillars": {"name": "Pillars", "rows": ["         ", " #  #  # ", "         ", "         ", " #  #  # ", "         "]},
		"ring": {"name": "Ring", "rows": ["         ", "         ", "  #####  ", "  #####  ", "  #####  ", "         ", "         "]},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
	],
}

## Groups of things that belong together. "Keep as a piece..." in the Rooms screen adds one.
const PIECES := {
	"file": "dungeon_pieces", "title": "Pieces",
	"about": "Several things that are put down with one click: a table with chairs, a trap with its switch. To add one: select them in a room and choose \"Keep as a piece...\".",
	"first": {},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
	],
}

## Steps of a random dungeon, as a start. "Keep as a recipe..." in the Dungeons screen adds one.
const RECIPES := {
	"file": "dungeon_recipes", "title": "Recipes for random dungeons",
	"about": "What a random dungeon is put together from, step by step. To add one: change the steps of a dungeon and choose \"Keep as a recipe...\".",
	"first": {
		"usual": {"name": "The usual one", "about": "A locked last room far away, its key in a treasure room.", "steps": [
			{"name": "First room", "kind": "start", "needed": true},
			{"name": "Rooms", "kind": "normal", "from": 6, "to": 9, "needed": true},
			{"name": "Last room", "kind": "goal", "where": "far", "ends": true, "away": 3, "lock": "gold", "key_in": "treasure"},
			{"name": "Treasure", "kind": "treasure", "ends": true}]},
		"line": {"name": "One after the other", "about": "A single way without branches.", "steps": [
			{"name": "First room", "kind": "start", "needed": true},
			{"name": "Rooms", "kind": "normal", "from": 5, "to": 7, "where": "last", "needed": true},
			{"name": "Last room", "kind": "goal", "where": "last", "ends": true}]},
		"two_wings": {"name": "Two wings", "about": "Behind the red door the dungeon goes on; the gold door is at its end.", "steps": [
			{"name": "First room", "kind": "start", "needed": true},
			{"name": "First wing", "kind": "normal", "from": 4, "to": 5, "needed": true},
			{"name": "Door to the second wing", "kind": "normal", "where": "far", "lock": "red", "key_in": "normal", "needed": true},
			{"name": "Second wing", "kind": "normal", "from": 3, "to": 4, "where": "step", "needed": true},
			{"name": "Last room", "kind": "goal", "where": "step", "ends": true, "lock": "gold", "key_in": "treasure"},
			{"name": "Treasure", "kind": "treasure", "ends": true}]},
		"short": {"name": "Short", "about": "Three rooms and the last one, nothing locked.", "steps": [
			{"name": "First room", "kind": "start", "needed": true},
			{"name": "Rooms", "kind": "normal", "from": 3, "to": 3, "needed": true},
			{"name": "Last room", "kind": "goal", "where": "far", "ends": true}]},
		"secrets": {"name": "Many secrets", "about": "Three treasure rooms behind cracked walls.", "steps": [
			{"name": "First room", "kind": "start", "needed": true},
			{"name": "Rooms", "kind": "normal", "from": 7, "to": 10, "needed": true},
			{"name": "Last room", "kind": "goal", "where": "far", "ends": true, "away": 3},
			{"name": "Secrets", "kind": "treasure", "from": 3, "to": 3, "ends": true, "lock": "hidden"}]},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
	],
}

## What the Room Maker begins with.
const ROOM_RECIPES := {
	"file": "dungeon_room_recipes", "title": "Rooms for the Room Maker",
	"about": "What the Room Maker begins with: how large, which shapes, how many enemies, traps and other things.",
	"first": {
		"fight": {"name": "A fight", "about": "Enemies, a few pillars, pots in the corners. The doors shut.", "closes": true, "hard": 1.0, "pillars": 45, "pots_to": 3},
		"crowd": {"name": "Waves", "about": "A large room where they keep coming.", "closes": true, "wide_from": 11, "wide_to": 15, "high_from": 8, "high_to": 11, "hard": 1.8, "waves": 3, "pillars": 60, "shapes": ["rectangle", "large_hall", "round", "cross"], "pots_to": 4},
		"traps": {"name": "Traps", "about": "Spikes and pits to get past, hardly an enemy.", "hard": 0.3, "traps": 22, "holes": 14, "things": ["arrows"], "pots_to": 2},
		"bridge": {"name": "Across the pit", "about": "Narrow ways between deep pits.", "hard": 0.5, "holes": 38, "shapes": ["rectangle", "large_hall"], "pots_to": 1},
		"puzzle": {"name": "Switch and gate", "about": "A chest behind a gate; the switch is at the other end.", "hard": 0.4, "puzzle": true, "holes": 8, "wide_from": 9, "shapes": ["rectangle", "corner", "cross"], "pots_to": 2},
		"corridor": {"name": "Corridor", "about": "Only the way from one room to the next.", "shapes": ["corridor", "tall_corridor", "corner"], "wide_from": 5, "wide_to": 11, "high_from": 3, "high_to": 8, "hard": 0.25, "traps": 6, "pots_to": 1, "decor_to": 2},
		"treasure": {"name": "Treasure room", "about": "Small, with a chest in the middle.", "room_kind": "treasure", "shapes": ["small", "round", "rectangle"], "wide_from": 5, "wide_to": 7, "high_from": 4, "high_to": 6, "hard": 0.0, "things": ["chest"], "pots_to": 4, "doors_to": 1},
		"start": {"name": "First room", "about": "Quiet; the player begins here.", "room_kind": "start", "shapes": ["rectangle", "round"], "wide_to": 9, "hard": 0.0, "things": ["start"], "pots_to": 2, "doors_to": 4},
		"boss": {"name": "Boss room", "about": "A large hall with one strong enemy and the stairs.", "room_kind": "goal", "shapes": ["large_hall", "round", "cross"], "wide_from": 13, "wide_to": 15, "high_from": 9, "high_to": 11, "hard": 2.6, "boss": true, "closes": true, "things": ["stairs"], "pillars": 60, "pots_to": 2, "doors_to": 1},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "room_kind", "title": "Kind of room", "type": "one", "list": ROOM_KINDS, "start": "normal"},
		{"key": "shapes", "title": "Shapes", "type": "several", "list": SHAPES, "start": ["rectangle", "round", "cross", "corner"], "tip": "They are stretched to the size"},
		{"key": "wide_from", "title": "Width from", "type": "number", "start": 7, "low": 2, "high": 60, "step": 1, "unit": "cells"},
		{"key": "wide_to", "title": "... to", "type": "number", "start": 11, "low": 2, "high": 60, "step": 1, "unit": "cells"},
		{"key": "high_from", "title": "Height from", "type": "number", "start": 5, "low": 2, "high": 60, "step": 1, "unit": "cells"},
		{"key": "high_to", "title": "... to", "type": "number", "start": 8, "low": 2, "high": 60, "step": 1, "unit": "cells"},
		{"key": "doors_from", "title": "Doors from", "type": "number", "start": 2, "low": 1, "high": 4, "step": 1},
		{"key": "doors_to", "title": "... to", "type": "number", "start": 4, "low": 1, "high": 4, "step": 1},
		{"key": "hard", "title": "Enemies", "type": "number", "start": 1.0, "low": 0, "high": 20, "step": 0.05, "unit": "×", "tip": "How much health they cost, compared with an ordinary room. 0: no enemies"},
		{"key": "boss", "title": "One strong enemy", "type": "flag", "start": false, "tip": "The strongest there is that fits; others only help it"},
		{"key": "waves", "title": "They come in", "type": "number", "start": 1, "low": 1, "high": 20, "step": 1, "unit": "waves"},
		{"key": "closes", "title": "Doors shut until all are dead", "type": "flag", "start": false},
		{"key": "pillars", "title": "Walls inside", "start": 0, "tip": "How often it has pillars or a wall in the middle", "type": "number", "low": 0, "high": 100, "step": 1, "unit": "%"},
		{"key": "holes", "title": "Pits", "start": 0, "tip": "How much of the floor", "type": "number", "low": 0, "high": 100, "step": 1, "unit": "%"},
		{"key": "hole", "title": "... made of", "type": "one", "list": CELLS, "start": "pit"},
		{"key": "traps", "title": "Traps", "start": 0, "tip": "How much of the floor", "type": "number", "low": 0, "high": 100, "step": 1, "unit": "%"},
		{"key": "trap", "title": "... made of", "type": "several", "list": CELLS, "start": ["spikes"]},
		{"key": "things", "title": "Always has", "type": "several", "list": THINGS, "start": [], "tip": "A chest in the middle, the stairs..."},
		{"key": "puzzle", "title": "A gate with its switch", "type": "flag", "start": false},
		{"key": "pots_from", "title": "Pots from", "type": "number", "start": 0, "low": 0, "high": 40, "step": 1},
		{"key": "pots_to", "title": "... to", "type": "number", "start": 2, "low": 0, "high": 40, "step": 1},
		{"key": "pot", "title": "... which", "type": "several", "list": THINGS, "start": ["pot"]},
		{"key": "torches", "title": "Torches", "type": "number", "start": 5, "low": 0, "high": 40, "step": 1, "unit": "cells apart", "tip": "0: none"},
		{"key": "torch", "title": "... which", "type": "one", "list": THINGS, "start": "torch"},
		{"key": "decor_from", "title": "Decoration from", "type": "number", "start": 0, "low": 0, "high": 40, "step": 1},
		{"key": "decor_to", "title": "... to", "type": "number", "start": 3, "low": 0, "high": 40, "step": 1},
		{"key": "even", "title": "Same on both sides", "start": 60, "tip": "How often", "type": "number", "low": 0, "high": 100, "step": 1, "unit": "%"},
	],
}

const DECOR := {
	"file": "dungeon_decor", "title": "Decoration",
	"about": "Pictures the Room Maker and \"Decorate\" put into rooms.",
	"first": {
		"bones": {"name": "Bones", "picture": "res://art/bones.svg", "tall": 0.6, "flat": true},
		"barrel": {"name": "Barrel", "picture": "res://art/barrel.svg", "tall": 1.0, "solid": true, "place": "corner"},
		"rock": {"name": "Rock", "picture": "res://art/rock.svg", "tall": 0.7, "solid": true, "place": "edge", "often": 0.5},
	},
	"columns": [
		{"key": "picture", "title": "Picture", "type": "icon", "start": ""},
		{"key": "tall", "title": "Height", "type": "number", "start": 1.0, "low": 0.1, "high": 10, "step": 0.1, "unit": "cells"},
		{"key": "place", "title": "Stands", "type": "choice", "start": "any", "options": {"any": "anywhere", "corner": "in corners", "edge": "along the walls", "middle": "in the middle", "wall": "on the wall above"}},
		{"key": "flat", "title": "Lies on the floor", "type": "flag", "start": false},
		{"key": "solid", "title": "Stands in the way", "type": "flag", "start": false},
		{"key": "often", "title": "How often", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.1, "unit": "×"},
		{"key": "looks", "title": "Only in these looks", "type": "several", "list": LOOKS, "start": [], "tip": "None: in all"},
	],
}

const MOMENTS := {
	"file": "dungeon_moments", "title": "Sounds and words", "fixed": true,
	"about": "What is heard and written when something happens in a dungeon. Things, locks and floors have their own sounds.",
	"first": {
		"enters": {"name": "A dungeon begins", "text": "%s"},
		"doors_shut": {"name": "The doors shut", "sound": "doors_shut"},
		"doors_open": {"name": "The doors open again", "sound": "doors_open"},
		"wave": {"name": "The next wave comes"},
		"cleared": {"name": "All enemies of a room are dead"},
		"key": {"name": "A key is found", "text": "%s key", "sound": "key"},
		"item": {"name": "An item is picked up", "text": "%s", "sound": "item"},
		"too_dear": {"name": "Not enough coins", "text": "It costs %d coins."},
		"needs_key": {"name": "The key is missing", "text": "It needs the %s key."},
		"falls": {"name": "The player falls in", "sound": "player_hurt"},
		"carried": {"name": "The player is carried away", "sound": "dodge"},
		"stairs": {"name": "The player goes down the stairs", "sound": "stairs"},
	},
	"columns": [
		{"key": "text", "title": "Writes", "type": "text", "start": "", "tip": "%s and %d stand for a name or a number"},
		{"key": "sound", "title": "Sound", "type": "one", "sounds": true, "start": ""},
	],
}

const CHECKS := {
	"file": "dungeon_checks", "title": "Warnings", "fixed": true,
	"about": "What the Dungeon screens warn about.",
	"first": {
		"door_lost": {"name": "A door is not on an outer wall"},
		"no_door": {"name": "A room has no door"},
		"hole": {"name": "There is a hole in the wall"},
		"missing": {"name": "Something in the room does not exist any more"},
		"empty": {"name": "A chest is empty"},
		"no_text": {"name": "Nothing is written on a sign"},
		"alone": {"name": "A switch, gate or portal has no partner"},
		"place": {"name": "Something stands where it cannot be"},
		"near_door": {"name": "An enemy stands right behind a door", "limit": 1.2},
		"closes": {"name": "Doors shut, but there is no enemy"},
		"reach": {"name": "Something in the room cannot be reached"},
		"too_hard": {"name": "A room costs more than all health", "limit": 1.0},
		"overlap": {"name": "Two rooms stand on top of each other"},
		"start": {"name": "No Start, or several"},
		"stairs": {"name": "The dungeon has no end"},
		"unreached": {"name": "A room of the dungeon cannot be reached"},
		"useless": {"name": "A key or a lock is good for nothing"},
		"random": {"name": "A random dungeon cannot be put together"},
		"next": {"name": "The next dungeon does not exist"},
		"same": {"name": "The same room stands there too often", "on": false, "limit": 3},
	},
	"columns": [
		{"key": "on", "title": "Warn about it", "type": "flag", "start": true},
		{"key": "limit", "title": "Limit", "type": "number", "start": 0.0, "low": 0, "high": 1000, "step": 0.05, "tip": "Cells from the door, times the health of the player, times the same room"},
	],
}

## Characters of the first cells in the files of the rooms; all others are given out room by room.
const SIGNS := {".": "floor", "#": "wall", "~": "pit", "^": "spikes", "%": "cracked"}
const MORE_SIGNS := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

static var _known := {}
static var _frame := -1
## A picture that nobody holds is gone right after it was drawn.
static var _pictures := {}


## A record with everything in it. The game reads it once; in the editor it may have been changed.
static func whole(list: Dictionary, key: String) -> Dictionary:
	if Engine.is_editor_hint() and _frame != Engine.get_process_frames():
		forget()
	var kept: Dictionary = _known.get_or_add(list["file"], {})
	if not kept.has(key):
		var made := {"key": key, "exists": MadeLists.has(list, key), "name": MadeLists.title(list, key)}
		for column: Dictionary in list["columns"]:
			made[column["key"]] = MadeLists.value(list, key, column["key"])
			if column["type"] == "icon":
				made[column["key"]] = MadeLists.as_picture(made[column["key"]])
				_pictures[made[column["key"]]] = true
		kept[key] = made
	return kept[key]


static func forget() -> void:
	_known.clear()
	_frame = Engine.get_process_frames()


## For the editor, when it closes.
static func let_go() -> void:
	_pictures.clear()
	_known.clear()


static func cell(key: String) -> Dictionary:
	var made := whole(CELLS, key)
	if not made.has("walkable"):
		made["walkable"] = made["blocks"] == "nobody" and not made["back"]
		# Nothing happens to somebody who stands here.
		made["safe"] = made["walkable"] and not made["hurts"] and not made["hurts_as"] and not made["effect"] and not made["moves"] and not made["crumbles"]
		var after := MadeLists.record(CELLS, made["becomes"])
		made["opens"] = made["breaks"] != "never" and after.get("blocks", "nobody") == "nobody" and not after.get("back", false)
		# It can turn into something else while the game runs.
		made["loose"] = made["breaks"] != "never" or made["crumbles"] > 0.0
	return made


static func thing(key: String) -> Dictionary:
	return whole(THINGS, key)


static func lock(key: String) -> Dictionary:
	return whole(LOCKS, key)


static func circuit_color(key: String) -> Color:
	return whole(CIRCUITS, key)["color"]


static func is_checked(key: String) -> bool:
	return MadeLists.value(CHECKS, key, "on")


static func limit(key: String) -> float:
	return MadeLists.value(CHECKS, key, "limit")


## Kinds of things that do this: ["pot", "barrel"]
static func things_that(does: String) -> Array:
	return MadeLists.records(THINGS).keys().filter(func(key: String) -> bool: return thing(key)["does"] == does)


## Keys that can lie in a room.
static func keys() -> Array:
	return MadeLists.records(LOCKS).keys().filter(func(key: String) -> bool: return lock(key)["opens"] == "key")


## A number of a record, or the game value named beside it. read: name -> value now.
static func number(record: Dictionary, key: String, read: Callable) -> float:
	var instead: String = record.get(key + "_as", "")
	if instead:
		var now: Variant = read.call(instead)
		if now is int or now is float:
			return float(now)
	return float(record[key])
