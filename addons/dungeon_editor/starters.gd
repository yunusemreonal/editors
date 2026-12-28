@tool
extends RefCounted
## Ready-made packs for Dungeon > Definitions > Templates: more floors, things, locks and looks, and small dungeons that use them.

const M := "res://mechanics/dungeon/pictures/more/"

const _LAVA := {"lava": {"name": "Lava", "about": "Burns everybody who walks through; the light comes with it.", "looks": "nothing", "picture": M + "lava.svg", "picture_2": M + "lava_2.svg", "map": Color("#e2622a"),
	"hurts": 1, "kind": "Fire", "effect": "burning", "who": "both", "every": 0.8, "avoid": 20.0, "speed": 0.75, "light": 0.55, "light_color": Color("#ff8a3d"), "light_size": 0.8, "flickers": 0.04}}
const _ICE := {"ice": {"name": "Ice", "about": "One slides over it.", "looks": "nothing", "picture": M + "ice.svg", "map": Color("#a9d8ee"), "slides": 0.85}}
const _WET := {
	"water": {"name": "Water", "about": "Slows everybody down who walks.", "looks": "nothing", "picture": M + "water.svg", "map": Color("#4f8fc0"), "speed": 0.6, "avoid": 1.5},
	"mud": {"name": "Mud", "about": "Slows everybody down who walks, a lot.", "looks": "nothing", "picture": M + "mud.svg", "map": Color("#6a4c35"), "speed": 0.4, "avoid": 2.5},
}
const _MOVING := {
	"belt_right": {"name": "Moving floor →", "about": "Carries along whoever stands on it.", "looks": "nothing", "picture": M + "belt.svg", "map": Color("#8c7a45"), "moves": 90.0, "way": "right", "after_turn": "belt_down", "after_flip": "belt_left"},
	"belt_down": {"name": "Moving floor ↓", "about": "Carries along whoever stands on it.", "looks": "nothing", "picture": M + "belt.svg", "turned": 90, "map": Color("#8c7a45"), "moves": 90.0, "way": "down", "after_turn": "belt_left"},
	"belt_left": {"name": "Moving floor ←", "about": "Carries along whoever stands on it.", "looks": "nothing", "picture": M + "belt.svg", "turned": 180, "map": Color("#8c7a45"), "moves": 90.0, "way": "left", "after_turn": "belt_up", "after_flip": "belt_right"},
	"belt_up": {"name": "Moving floor ↑", "about": "Carries along whoever stands on it.", "looks": "nothing", "picture": M + "belt.svg", "turned": 270, "map": Color("#8c7a45"), "moves": 90.0, "way": "up", "after_turn": "belt_right"},
}
const _FALLING := {
	"abyss": {"name": "Hole", "about": "Whoever steps in loses health and is back where the ground was firm. A dodge jumps over it.", "picture": M + "hole.svg", "map": Color("#241d2e"), "back": true, "hurts": 1},
	"crumbling": {"name": "Crumbling floor", "about": "Gives way a moment after somebody has stepped on it, and comes back later.", "picture": M + "cracks.svg", "map": Color("#837a96"), "crumbles": 0.6, "becomes": "abyss", "returns": 5.0, "sound": "wall_breaks", "avoid": 4.0},
}
const _WEAK := {"weak_wall": {"name": "Weak wall", "about": "Only an explosion breaks it.", "blocks": "all", "sight": true, "looks": "wall", "picture": M + "cracks.svg", "color": Color("#ff9a6a"), "map": Color("#9a6f62"), "breaks": "blast", "becomes": "floor", "sound": "wall_breaks"}}
const _BARREL := {"bomb_barrel": {"name": "Exploding barrel", "does": "breaks", "about": "Hit it and stand back: it hurts everybody and sets off others.", "picture": M + "bomb_barrel.svg", "solid": true, "by": "both", "sound": "wall_breaks", "blast": 95.0, "damage": 3, "kind": "Fire", "effect": "burning"}}
const _PORTAL := {"portal": {"name": "Portal", "does": "carry", "about": "Two of the same color belong together.", "picture": M + "portal.svg", "flat": true, "near": 18.0, "again": 1.0, "light": 0.5, "light_color": Color("#c9b4ff"), "light_size": 0.7}}
const _SHOP := {"stand": {"name": "For sale", "does": "chest", "about": "Costs coins; what it gives is chosen on the left.", "picture": M + "stand.svg", "picture_done": M + "stand_empty.svg", "solid": true, "costs": 10, "gives": "health", "gives_count": 2, "sound": "coin", "near": 26.0}}

## [title, note, lists]
const LISTS := [
	["Lava, ice, water and mud", "Four floors that are more than floor: one burns, one is slippery, two make slow.", {"dungeon_cells": [_LAVA, _ICE, _WET]}],
	["Moving and falling floors", "Floors that carry along in four directions (they turn with the room), a hole, and a floor that gives way.", {"dungeon_cells": [_MOVING, _FALLING]}],
	["More traps", "A grate with flames, poison gas, a statue that shoots at the player and a head that spits fire.", {
		"dungeon_cells": [{
			"flames": {"name": "Flames", "about": "Fire comes out of the grate now and then.", "picture": M + "grate.svg", "picture_up": M + "flame.svg", "map": Color("#d9743a"), "hurts": 1, "kind": "Fire", "effect": "burning", "who": "both", "rests": 2.2, "works": 1.3, "avoid": 5.0},
			"gas": {"name": "Poison gas", "about": "Poisons whoever walks through.", "picture": M + "gas.svg", "map": Color("#8fc65a"), "effect": "poisoned", "every": 2.0, "avoid": 6.0}}],
		"dungeon_things": [{
			"statue": {"name": "Watching statue", "does": "shoots", "about": "Stands on the floor and shoots at the player.", "picture": M + "statue.svg", "solid": true, "seconds": 2.4, "shot": M + "eye_shot.svg", "damage": 1, "speed": 190.0, "shot_size": 8.0, "sound": "arrow"},
			"fire_head": {"name": "Fire head", "does": "shoots", "about": "Click on a wall: spits three flames at once.", "picture": M + "fire_head.svg", "where": "wall", "seconds": 2.8, "shot": M + "fire_shot.svg", "damage": 1, "speed": 210.0, "shots": 3, "spread": 50.0, "kind": "Fire", "shot_size": 8.0, "sound": "arrow"}}]}],
	["More things to use", "A crate, a barrel that explodes and the wall it breaks, a fountain, a lever, portals, something for sale, crystals for light.", {
		"dungeon_cells": [_WEAK],
		"dungeon_pickups": [{"gem": {"name": "Gem", "picture": M + "gem.svg", "changes": "coins", "count": 5, "sound": "coin"}, "sack": {"name": "Sack of coins", "picture": M + "sack.svg", "changes": "coins", "count": 20, "size": 28.0, "sound": "coin", "says": "A whole sack!"}}],
		"dungeon_things": [_BARREL, _PORTAL, _SHOP, {
			"crate": {"name": "Crate", "does": "breaks", "about": "Stands in the way until it is broken.", "picture": M + "crate.svg", "solid": true, "by": "both", "sound": "pot", "leaves": "gem", "leaves_chance": 15, "or_leaves": "coin", "or_leaves_chance": 40},
			"fountain": {"name": "Fountain", "does": "chest", "about": "Heals once; after two minutes it is full again.", "picture": M + "fountain.svg", "picture_done": M + "fountain_dry.svg", "solid": true, "calm": false, "gives": "health", "gives_count": 3, "again": 120.0, "sound": "heart", "near": 26.0},
			"lever": {"name": "Lever", "does": "switch", "about": "Hit it: the gates of its color open. Hit it again: they shut.", "picture": M + "lever.svg", "picture_done": M + "lever_on.svg", "press": "strike", "toggles": true, "sound": "switch"},
			"crystal": {"name": "Crystal", "does": "stands", "about": "Cold light.", "picture": M + "crystal.svg", "light": 0.7, "light_color": Color("#7fd4ff"), "light_size": 1.0, "flickers": 0.0}}]}],
	["More keys and locks", "A boss key, small keys that are used up, a door that costs coins, bars that rise once the room before is empty, a wall for explosions.", {
		"dungeon_locks": [{
			"boss": {"name": "Boss", "color": Color("#c0483f"), "key_picture": M + "boss_key.svg", "says": "A skull is on the lock."},
			"small": {"name": "Small", "color": Color("#cfd3dd"), "used_up": true},
			"toll": {"name": "Toll door", "opens": "coins", "costs": 20, "color": Color.WHITE, "picture": M + "coin_lock.svg", "says": "It opens for %d coins."},
			"guarded": {"name": "Until all are dead", "opens": "dead", "looks": "bars", "picture": "", "color": Color("#8d93a3")},
			"blocked": {"name": "Weak wall (explosion)", "opens": "blast", "looks": "wall", "picture": M + "cracks.svg", "color": Color("#ff9a6a"), "sound": "wall_breaks"}}]}],
	["Six looks", "A cave, a crypt, a wooden house, a forest, a glacier and a forge.", {
		"dungeon_looks": [{
			"cave": {"name": "Cave", "floor": M + "cave_floor_1.svg", "floor_2": M + "cave_floor_2.svg", "floor_3": M + "cave_floor_3.svg", "often": 4, "wall": M + "cave_wall.svg", "wall_front": M + "cave_wall_front.svg", "door_color": Color("#e0c4a0")},
			"crypt": {"name": "Crypt", "floor_color": Color("#a9c4b4"), "wall_color": Color("#8fb0a4"), "pit_color": Color("#7f9f94"), "darkness": Color("#3c4a52"), "light": Color("#b8ffd0")},
			"house": {"name": "Wooden house", "floor": M + "wood_floor_1.svg", "floor_2": M + "wood_floor_2.svg", "floor_3": M + "wood_floor_1.svg", "often": 3, "wall": M + "wood_wall.svg", "wall_front": M + "wood_wall_front.svg", "darkness": Color("#a08f86")},
			"forest": {"name": "Forest", "floor": M + "grass.svg", "floor_2": M + "grass.svg", "floor_3": M + "grass.svg", "wall": M + "leaf_wall.svg", "wall_front": M + "leaf_wall_front.svg", "darkness": Color("#b9c4a8"), "shadow": 18},
			"glacier": {"name": "Glacier", "floor_color": Color("#bfe6ff"), "wall_color": Color("#9cc8f0"), "pit_color": Color("#8fb8ff"), "darkness": Color("#6f86a8"), "light": Color("#cfeaff")},
			"forge": {"name": "Forge", "floor_color": Color("#e0a890"), "wall_color": Color("#d98a72"), "pit_color": Color("#c06a50"), "darkness": Color("#6b4640"), "light": Color("#ffb080")}}]}],
	["Furniture and decoration", "Twelve pictures the Room Maker and \"Decorate\" can use.", {
		"dungeon_decor": [{
			"table": {"name": "Table", "picture": M + "table.svg", "solid": true, "place": "middle", "often": 0.6}, "chair": {"name": "Chair", "picture": M + "chair.svg", "tall": 0.9, "solid": true, "often": 0.6},
			"rug": {"name": "Rug", "picture": M + "rug.svg", "tall": 1.2, "flat": true, "place": "middle", "often": 0.6}, "web": {"name": "Cobweb", "picture": M + "web.svg", "tall": 1.0, "flat": true, "place": "corner", "looks": ["stone", "cave", "crypt"]},
			"skulls": {"name": "Skulls", "picture": M + "skulls.svg", "tall": 0.8, "place": "edge", "looks": ["stone", "cave", "crypt", "forge"]}, "banner": {"name": "Banner", "picture": M + "banner.svg", "place": "wall"},
			"plant": {"name": "Plant", "picture": M + "plant.svg", "place": "corner", "solid": true, "looks": ["house", "forest"]}, "candles": {"name": "Candles", "picture": M + "candles.svg", "tall": 0.7, "place": "edge"},
			"mushrooms": {"name": "Mushrooms", "picture": M + "mushrooms.svg", "tall": 0.7, "place": "edge", "looks": ["cave", "forest"]}, "column": {"name": "Column", "picture": M + "column.svg", "tall": 1.4, "solid": true, "looks": ["stone", "crypt"]},
			"rubble": {"name": "Rubble", "picture": M + "rubble.svg", "tall": 0.8, "solid": true, "place": "edge"}, "shelf": {"name": "Shelf", "picture": M + "shelf.svg", "place": "wall", "looks": ["house"]}}]}],
	["More shapes", "T, L, U, H, a diamond, two chambers and a crossing.", {
		"dungeon_shapes": [{
			"t": {"name": "T", "rows": ["           ", "           ", "           ", "####   ####", "####   ####", "####   ####"]},
			"u": {"name": "U", "rows": ["   ###   ", "   ###   ", "   ###   ", "         ", "         ", "         "]},
			"h": {"name": "H", "rows": ["   ###   ", "   ###   ", "         ", "         ", "   ###   ", "   ###   "]},
			"diamond": {"name": "Diamond", "rows": ["####   ####", "###     ###", "##       ##", "#         #", "           ", "#         #", "##       ##", "###     ###", "####   ####"]},
			"chambers": {"name": "Two chambers", "rows": ["     #     ", "     #     ", "           ", "     #     ", "     #     "]},
			"crossing": {"name": "Crossing", "rows": ["####  ####", "####  ####", "          ", "          ", "####  ####", "####  ####"]}}]}],
]

## Small dungeons: title -> {note, needs: titles of the packs above, look, rooms: [[file, name, kind, rows, legend, things, closes], ...]}
## things: [kind, x, y, {property: value}]
const PACKS := {
	"The forge (dungeon)": {"note": "Five rooms with lava, moving floors, exploding barrels and a boss key. Shows how the new floors work together.", "key": "the_forge", "look": "forge",
		"needs": ["Lava, ice, water and mud", "Moving and falling floors", "More things to use", "More keys and locks", "Six looks"],
		"legend": {".": "floor", "#": "wall", "L": "lava", "r": "belt_right", "l": "belt_left", "c": "crumbling", "o": "abyss", "w": "weak_wall"},
		"places": [["forge_gate", 0, 0, "", {}], ["forge_belts", 9, 0, "", {}], ["forge_store", 9, 9, "boss", {}], ["forge_bridge", 22, 0, "", {}], ["forge_heart", 33, -1, "", {Vector2i(0, 5): "boss"}]],
		"rooms": [
			["forge_gate", "Gate of the forge", "start", ["#########", "#.......#", "#.LL.LL.#", "#.......#", "#.......#", "#.LL.LL.#", "#.......#", "#########"], [Vector2i(8, 4)], [["start", 4, 4, {}], ["sign", 6, 3, {"text": "Mind your feet."}], ["torch", 2, 0, {}], ["torch", 6, 0, {}]], false],
			["forge_belts", "Moving floors", "normal", ["#############", "#...rrrrr...#", "#...LLLLL...#", "#...lllll...#", "#...........#", "#...rrrrr...#", "#...LLLLL...#", "#...........#", "#############"], [Vector2i(0, 4), Vector2i(12, 4), Vector2i(6, 8)], [["enemy", 10, 2, {}], ["enemy", 10, 6, {}], ["torch", 3, 0, {}], ["torch", 9, 0, {}]], true],
			["forge_store", "Powder store", "treasure", ["#############", "#...........#", "#...........#", "#wwwwwwwwwww#", "#...........#", "#...........#", "#############"], [Vector2i(6, 0)], [["bomb_barrel", 4, 2, {}], ["bomb_barrel", 8, 2, {}], ["crate", 1, 1, {}], ["crate", 11, 1, {}], ["chest", 6, 5, {}], ["fountain", 2, 5, {}], ["torch", 3, 0, {}], ["torch", 9, 0, {}]], false],
			["forge_bridge", "Crumbling bridge", "normal", ["###########", "#..ooooo..#", "#..ooooo..#", "#..ooooo..#", "#..ccccc..#", "#..ooooo..#", "#..ooooo..#", "#..ooooo..#", "###########"], [Vector2i(0, 4), Vector2i(10, 4)], [["pot", 1, 1, {}], ["pot", 1, 7, {}], ["stand", 9, 1, {}], ["torch", 1, 0, {}], ["torch", 9, 0, {}]], false],
			["forge_heart", "Heart of the forge", "goal", ["###############", "#.............#", "#.LL.......LL.#", "#.L.........L.#", "#.............#", "#.............#", "#.............#", "#.L.........L.#", "#.LL.......LL.#", "#.............#", "###############"], [Vector2i(0, 5)], [["enemy", 9, 5, {"boss": true}], ["stairs", 12, 5, {}], ["bomb_barrel", 6, 2, {}], ["bomb_barrel", 6, 8, {}], ["torch", 5, 0, {}], ["torch", 9, 0, {}]], true]]},
	"The frozen cellar (dungeon)": {"note": "Four rooms: sliding over ice between spikes, two portals, a lever, and a door that costs coins.", "key": "the_frozen_cellar", "look": "glacier",
		"needs": ["Lava, ice, water and mud", "More things to use", "More keys and locks", "Six looks"],
		"legend": {".": "floor", "#": "wall", "i": "ice", "~": "pit", "^": "spikes"},
		"places": [["frozen_steps", 0, 0, "", {}], ["frozen_lake", 9, -1, "", {}], ["frozen_vault", 12, 8, "", {Vector2i(3, 0): "toll"}], ["frozen_throne", 22, -1, "", {}]],
		"rooms": [
			["frozen_steps", "Frozen steps", "start", ["#########", "#..iii..#", "#..iii..#", "#..iii..#", "#..iii..#", "#..iii..#", "#########"], [Vector2i(8, 3)], [["start", 1, 3, {}], ["crystal", 1, 1, {}], ["crystal", 1, 5, {}]], false],
			["frozen_lake", "Frozen lake", "normal", ["#############", "#..iiiiiii..#", "#..ii^iiii..#", "#..iiiii^i..#", "#..iiiiiii..#", "#..i^iiiii..#", "#..iiii^ii..#", "#..iiiiiii..#", "#############"], [Vector2i(0, 4), Vector2i(12, 4), Vector2i(6, 8)], [["enemy", 10, 2, {}], ["enemy", 10, 6, {}], ["crystal", 1, 1, {}], ["crystal", 11, 7, {}]], true],
			["frozen_vault", "Vault behind the ice", "treasure", ["#############", "#.....~.....#", "#.....~.....#", "#.....~.....#", "#############"], [Vector2i(3, 0)], [["portal", 1, 2, {"circuit": "blue"}], ["portal", 11, 2, {"circuit": "blue"}], ["chest", 8, 1, {}], ["fountain", 8, 3, {}], ["crystal", 4, 3, {}]], false],
			["frozen_throne", "Frozen throne", "goal", ["#############", "#...........#", "#..ii...ii..#", "#..ii...ii.##", "#...........#", "#..ii...ii.##", "#..ii...ii..#", "#...........#", "#############"], [Vector2i(0, 4)], [["lever", 6, 1, {"circuit": "purple"}], ["enemy", 9, 4, {"boss": true}], ["stairs", 11, 4, {}], ["gate", 10, 4, {"circuit": "purple"}], ["crystal", 1, 1, {}], ["crystal", 1, 7, {}]], true]]},
}


static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for title: String in PACKS:
		var lists := {}
		for needed: String in PACKS[title]["needs"]:
			for each: Array in LISTS:
				if each[0] == needed:
					_join(lists, _flat(each[2]))
		result.append({"title": title, "note": PACKS[title]["note"], "lists": lists, "make": make.bind(title)})
	for each: Array in LISTS:
		result.append({"title": each[0], "note": each[1], "lists": _flat(each[2])})
	return result


## Constants cannot be put together from others, so each list is a row of groups.
static func _flat(lists: Dictionary) -> Dictionary:
	var result := {}
	for file: String in lists:
		result[file] = {}
		for group: Dictionary in lists[file]:
			result[file].merge(group)
	return result


static func _join(into: Dictionary, lists: Dictionary) -> void:
	for file: String in lists:
		into.get_or_add(file, {}).merge(lists[file])


## Writes the rooms and the dungeon that are not there yet; returns how many.
static func make(title: String) -> int:
	var pack: Dictionary = PACKS[title]
	var count := 0
	DungeonLists.forget()
	DirAccess.make_dir_recursive_absolute(DungeonRoom.FOLDER)
	DirAccess.make_dir_recursive_absolute(DungeonDef.FOLDER)
	for row: Array in pack["rooms"]:
		count += int(_write(_room(row, pack["legend"]), DungeonRoom.FOLDER + row[0] + ".tres"))
	var dungeon := DungeonDef.new()
	dungeon.name = title.trim_suffix(" (dungeon)")
	dungeon.look = pack["look"]
	for row: Array in pack["places"]:
		var place := DungeonPlace.new()
		place.room = row[0]
		place.at = Vector2i(row[1], row[2])
		place.key = row[3]
		place.locks = row[4]
		dungeon.places.append(place)
	return count + int(_write(dungeon, DungeonDef.FOLDER + pack["key"] + ".tres"))


static func _write(made: Resource, path: String) -> bool:
	if ResourceLoader.exists(path):
		return false
	ResourceSaver.save(made, path)
	made.take_over_path(path)
	return true


static func _room(row: Array, legend: Dictionary) -> DungeonRoom:
	var room := DungeonRoom.new()
	room.name = row[1]
	room.kind = row[2]
	room.legend = legend
	room.rows = PackedStringArray(row[3])
	room.doors.assign(row[4])
	room.closes = row[6]
	var foes := EnemyDef.all()
	var order := foes.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return foes[a].health < foes[b].health)
	for each: Array in row[5]:
		var thing := DungeonThing.new()
		thing.kind = each[0]
		thing.at = Vector2i(each[1], each[2])
		for property: String in each[3]:
			if property in thing:
				thing.set(property, each[3][property])
		if thing.kind == "enemy":
			if order.is_empty():
				continue
			# The strongest at the end, one of the lighter ones everywhere else.
			thing.enemy = order[-1] if each[3].get("boss", false) else order[(each[1] + each[2]) % maxi(order.size() / 2, 1)]
		start_with(thing)
		room.things.append(thing)
	return room


## What a new one of its kind has in it.
static func start_with(thing: DungeonThing) -> void:
	var rules := thing.rules()
	if rules["does"] == "chest" and rules["gives"] and thing.gives.is_empty() and ValueList.find(rules["gives"], ValueList.list(true)):
		var change := ValueChange.new()
		change.value = rules["gives"]
		change.amount = rules["gives_count"]
		thing.gives.append(change)
	if rules["does"] == "sign" and thing.text == "":
		thing.text = rules["text"]
	if rules["does"] == "shoots" and thing.seconds <= 0.0:
		thing.seconds = thing.rest()
