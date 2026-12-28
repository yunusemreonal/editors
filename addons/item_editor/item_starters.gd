@tool
extends RefCounted
## Ready-made packs for Items > Definitions > Templates: more places to wear, more kinds of items, more weapons.

const SHOT := WeaponMove.Kind.SHOT
const STAB := WeaponMove.Kind.STAB
const SPIN := WeaponMove.Kind.SPIN
const ADD := "add"
const MULTIPLY := "multiply"

const PISTOL := [
	{"points": [[8.5, 50, 0, 0, 0, 0], [16, 50, 0, 0, 0, 0], [21, 64, 0, 0, 0, 0], [14, 67, 0, 0, 0, 0]], "closed": true, "paint": "grip", "edge": true, "wide": 2.0, "mirror": ""},
	{"points": [[8, 26, 0, 0, 0, 0], [14, 26, 0, 0, 0, 0], [15, 54, 0, 0, 0, 0], [7, 54, 0, 0, 0, 0]], "closed": true, "paint": "metal", "edge": true, "wide": 2.0, "mirror": ""},
	{"points": [[7, 41, 0, 0, 0, 0], [15, 41, 0, 0, 0, 0], [15, 46, 0, 0, 0, 0], [7, 46, 0, 0, 0, 0]], "closed": true, "paint": "trim", "edge": true, "wide": 2.0, "mirror": ""},
	{"points": [[9.5, 29, 0, 0, 0, 0], [9.5, 38, 0, 0, 0, 0]], "closed": false, "paint": "bright", "edge": false, "wide": 1.4, "mirror": ""},
]
const RIFLE := [
	{"points": [[8, 46, 0, 0, 0, 0], [15, 46, 0, 0, 0, 0], [18, 68, 0, 0, 0, 0], [9, 69, 0, 0, 0, 0]], "closed": true, "paint": "grip", "edge": true, "wide": 2.0, "mirror": ""},
	{"points": [[9, 4, 0, 0, 0, 0], [13.5, 4, 0, 0, 0, 0], [13.5, 34, 0, 0, 0, 0], [9, 34, 0, 0, 0, 0]], "closed": true, "paint": "metal", "edge": true, "wide": 2.0, "mirror": ""},
	{"points": [[8, 24, 0, 0, 0, 0], [15, 24, 0, 0, 0, 0], [15.5, 50, 0, 0, 0, 0], [7.5, 50, 0, 0, 0, 0]], "closed": true, "paint": "grip", "edge": true, "wide": 2.0, "mirror": ""},
	{"points": [[7.5, 37, 0, 0, 0, 0], [15.5, 37, 0, 0, 0, 0], [15.5, 42, 0, 0, 0, 0], [7.5, 42, 0, 0, 0, 0]], "closed": true, "paint": "trim", "edge": true, "wide": 2.0, "mirror": ""},
]
const FIST := [
	{"points": [[6, 44, 0, 0, 0, 0], [18, 44, 0, 0, 0, 0], [17, 58, 0, 0, 0, 0], [7, 58, 0, 0, 0, 0]], "closed": true, "paint": "grip", "edge": true, "wide": 2.0, "mirror": ""},
	{"points": [[5, 38, 0, 3, 0, -5], [12, 32, -4, 0, 4, 0], [19, 38, 0, -5, 0, 3], [18, 47, 0, 0, 0, 0], [6, 47, 0, 0, 0, 0]], "closed": true, "paint": "metal", "edge": true, "wide": 2.0, "mirror": ""},
	{"points": [[5.5, 42.5, 0, 0, 0, 0], [18.5, 42.5, 0, 0, 0, 0]], "closed": false, "paint": "dark", "edge": false, "wide": 1.6, "mirror": ""},
]
const CLAW := [
	{"points": [[6, 44, 0, 0, 0, 0], [18, 44, 0, 0, 0, 0], [17, 58, 0, 0, 0, 0], [7, 58, 0, 0, 0, 0]], "closed": true, "paint": "grip", "edge": true, "wide": 2.0, "mirror": ""},
	{"points": [[4.5, 18, 0, 0, 1, 8], [9, 46, -1, -8, 0, 0], [5.5, 46, 0, 0, -2, -9]], "closed": true, "paint": "metal", "edge": true, "wide": 2.0, "mirror": "twice"},
	{"points": [[12, 13, 0, 0, 2, 9], [14, 46, 0.5, -8, 0, 0], [10, 46, 0, 0, -0.5, -8]], "closed": true, "paint": "metal", "edge": true, "wide": 2.0, "mirror": ""},
	{"points": [[5, 43, 0, 0, 0, 0], [19, 43, 0, 0, 0, 0], [19, 48, 0, 0, 0, 0], [5, 48, 0, 0, 0, 0]], "closed": true, "paint": "trim", "edge": true, "wide": 2.0, "mirror": ""},
]
const WHIP := [
	{"points": [[12, 50, 0, 0, 2, -9], [19, 32, 0, 8, 0, -8], [7, 21, 4, 0, -7, 0], [4, 10, -3, 4, 3, -4], [15, 6, -4, -2, 0, 0]], "closed": false, "paint": "line", "edge": false, "wide": 5.4, "mirror": ""},
	{"points": [[12, 50, 0, 0, 2, -9], [19, 32, 0, 8, 0, -8], [7, 21, 4, 0, -7, 0], [4, 10, -3, 4, 3, -4], [15, 6, -4, -2, 0, 0]], "closed": false, "paint": "trim", "edge": false, "wide": 2.6, "mirror": ""},
	{"points": [[9.5, 48, 0, 0, 0, 0], [14.5, 48, 0, 0, 0, 0], [14, 68, 0, 0, 0, 0], [10, 68, 0, 0, 0, 0]], "closed": true, "paint": "grip", "edge": true, "wide": 2.0, "mirror": ""},
]

## [title, note, lists]
const PACKS := [
	["Belt, gloves, cape and amulet", "Four more places to wear something, and an item to begin with for each.", {
		"gear_places": {"Gloves": {"name": "Gloves"}, "Belt": {"name": "Belt"}, "Cape": {"name": "Cape"}, "Amulet": {"name": "Amulet"}},
		"item_starts": {
			"gloves": {"name": "Gloves", "about": "The player strikes more often.", "sort": "worn:Gloves", "price": 55, "shape": "gloves", "color": Color("#8a5f3c"), "words": ["Leather", "Quick", "Fighter's"], "nouns": ["Gloves", "Grips"], "values": {"changes": [{"value": "sword_rest", "action": MULTIPLY, "amount": 0.9}]}},
			"belt": {"name": "Belt", "about": "More health.", "sort": "worn:Belt", "price": 50, "shape": "belt", "color": Color("#8a5f3c"), "words": ["Leather", "Broad", "Old"], "nouns": ["Belt", "Girdle"], "values": {"changes": [{"value": "max_health", "amount": 1.0}]}},
			"cape": {"name": "Cape", "about": "The player can dodge more often.", "sort": "worn:Cape", "price": 60, "shape": "cape", "color": Color("#a8404a"), "words": ["Torn", "Red", "Wanderer's"], "nouns": ["Cape", "Cloak"], "values": {"changes": [{"value": "dodge_rest", "action": MULTIPLY, "amount": 0.88}]}},
			"amulet": {"name": "Amulet", "about": "Less harm from one kind of damage.", "sort": "worn:Amulet", "price": 90, "shape": "amulet", "made_of": true, "second": Color("#5cb8e8"), "protects": 0.25, "nouns": ["Amulet", "Charm"], "values": {}}}}],
	["Shield, and weapons for both hands", "A place for a shield, and one for weapons that need both hands: wearing one takes the other off.", {
		"gear_places": {"Shield": {"name": "Shield"}, "Both hands": {"name": "Both hands", "fights": true, "shuts": ["Weapon", "Shield"]}},
		"item_starts": {"shield": {"name": "Shield", "about": "Stops some hits.", "sort": "worn:Shield", "price": 70, "shape": "round_shield", "made_of": true, "second": Color("#c9a24b"), "nouns": ["Shield", "Buckler"], "values": {"changes": [{"value": "block_chance", "amount": 0.1}]}}}}],
	["Food, scrolls and tools", "Food is eaten, a scroll is read and gone, a tool stays and can be used again after a while.", {
		"bag_kinds": {"food": {"name": "Food", "does": "used_up", "word": "Eat", "rest": 2.0}, "scroll": {"name": "Scroll", "does": "used_up", "word": "Read"}, "tool": {"name": "Magic tool", "does": "used", "word": "Use", "rest": 20.0}},
		"item_starts": {
			"bread": {"name": "Apple", "about": "Gives a little health back.", "sort": "kind:food", "price": 6, "shape": "apple", "color": Color("#d0453e"), "second": Color("#6fae4c"), "words": ["Red", "Sweet", "Juicy"], "nouns": ["Apple"], "values": {"changes": [{"value": "health", "amount": 1.0}]}},
			"storm_scroll": {"name": "Scroll of a storm", "about": "Lightning jumps from enemy to enemy.", "sort": "kind:scroll", "price": 45, "shape": "scroll", "color": Color("#e6d3a3"), "second": Color("#a8764a"), "words": ["Old", "Sealed", "Crackling"], "nouns": ["Scroll"], "values": {"powers": [{"when": "used", "does": "chain", "amount": 3, "count": 5, "radius": 180.0}]}},
			"horn": {"name": "Book of sparks", "about": "Shots in all directions, again and again.", "sort": "kind:tool", "price": 160, "shape": "spell_book", "color": Color("#6a5a9c"), "second": Color("#f2cf5b"), "words": ["Heavy", "Whispering", "Old"], "nouns": ["Book", "Tome"], "values": {"powers": [{"when": "used", "does": "shots", "amount": 2, "count": 12, "angle": 360.0, "reach": 260.0}]}}}}],
	["Epic and Mythic", "Two more steps of how rare items are. Drag Epic before Legendary if it should come before it.", {
		"rarities": {
			"Epic": {"name": "Epic", "others": 2.2, "color": Color("#b98af0"), "often": 8.0, "materials": ["Silver", "Crystal", "Obsidian"], "guards": ["guard_wings", "guard_curved"], "pommels": ["pommel_gem", "pommel_ring"], "marks": ["mark_runes", "mark_edge"], "damage_often": 70.0, "effect_often": 40.0, "hold_often": 85.0, "extras": 1, "grand_often": 25.0, "title_often": 30.0},
			"Mythic": {"name": "Mythic", "others": 3.4, "color": Color("#e8505b"), "often": 3.0, "stronger": 1.3, "dearer": 2.5, "materials": ["Blood", "Obsidian", "Gold"], "guards": ["guard_wings"], "pommels": ["pommel_gem"], "marks": ["mark_cracks", "mark_runes"], "glow_often": 100.0, "damage_often": 90.0, "effect_often": 70.0, "hold_often": 100.0, "extras": 3, "grand_often": 100.0, "improves": false}}}],
	["Guns", "A pistol and a rifle, with their own shapes.", {
		"weapon_families": {"Gun": {"name": "Gun", "built": "none", "pommel": false, "mark": false}},
		"weapon_parts": {"gun_pistol": {"name": "Pistol", "layer": "head", "family": "Gun", "pieces": PISTOL, "grows": false}, "gun_rifle": {"name": "Rifle", "layer": "head", "family": "Gun", "pieces": RIFLE, "grows": false}},
		"weapon_kinds": {
			"Pistol": {"name": "Pistol", "about": "Quick shots from the hip.", "family": "Gun", "heads": ["gun_pistol"], "long_from": 1.0, "long_to": 1.0, "strikes": 1, "feel": -0.2, "hold": "Piercing shot", "magic": false, "nouns": ["Pistol", "Flintlock"], "moves": [{"name": "Shot", "kind": SHOT, "ready": 0.02, "shot_speed": 820.0, "shot_reach": 380.0, "shot_size": 5.0, "rest": 1.4}]},
			"Rifle": {"name": "Rifle", "about": "One strong shot that goes through enemies, then a long wait.", "family": "Gun", "heads": ["gun_rifle"], "long_from": 1.0, "long_to": 1.0, "strikes": 1, "feel": 0.7, "hold": "Exploding shot", "magic": false, "nouns": ["Rifle", "Musket"], "moves": [{"name": "Shot", "kind": SHOT, "ready": 0.08, "damage": 2.6, "push": 2.0, "shot_speed": 1000.0, "shot_reach": 560.0, "shot_size": 6.0, "pierces": 2, "rest": 3.4}]}}}],
	["Fists, claws and a whip", "Weapons for coming very close, and one that keeps enemies away.", {
		"weapon_families": {"Hand": {"name": "On the hand", "built": "none", "pommel": false, "mark": false}},
		"weapon_parts": {"hand_fist": {"name": "Fist", "layer": "head", "family": "Hand", "pieces": FIST, "grows": false}, "hand_claw": {"name": "Claws", "layer": "head", "family": "Hand", "pieces": CLAW, "grows": false}, "hand_whip": {"name": "Whip", "layer": "head", "family": "Hand", "pieces": WHIP, "grows": false}},
		"weapon_kinds": {
			"Fists": {"name": "Fists", "about": "Many quick blows, very close.", "family": "Hand", "heads": ["hand_fist"], "long_from": 1.0, "long_to": 1.0, "strikes": 4, "feel": -0.8, "reach": 0.6, "hold": "Leap forward", "magic": false, "nouns": ["Fists", "Knuckles"], "moves": [{"name": "Left", "kind": STAB, "damage": 0.6, "wide": 30.0, "time": 0.8, "rest": 0.4, "lunge": 6.0}, {"name": "Right", "kind": STAB, "damage": 0.6, "wide": 30.0, "time": 0.8, "rest": 0.4, "lunge": 6.0}], "last": {"name": "Uppercut", "kind": STAB, "damage": 1.6, "push": 2.2, "wide": 30.0, "rest": 1.4, "lunge": 14.0}},
			"Claws": {"name": "Claws", "about": "Quick cuts from both sides.", "family": "Hand", "heads": ["hand_claw"], "long_from": 1.0, "long_to": 1.0, "strikes": 3, "feel": -0.6, "reach": 0.75, "hold": "Spin", "magic": false, "nouns": ["Claws", "Talons"], "moves": [{"name": "Cut", "damage": 0.7, "time": 0.9, "rest": 0.5}, {"name": "Back cut", "damage": 0.7, "time": 0.9, "rest": 0.5, "back": true}], "last": {"name": "Tear", "damage": 1.4, "angle": 1.3, "rest": 1.4}},
			"Whip": {"name": "Whip", "about": "Long and thin; pushes enemies away.", "family": "Hand", "heads": ["hand_whip"], "long_from": 1.0, "long_to": 1.0, "strikes": 2, "feel": 0.1, "reach": 1.9, "hold": "Spin", "magic": false, "nouns": ["Whip", "Lash"], "moves": [{"name": "Crack", "kind": STAB, "damage": 0.8, "wide": 14.0, "push": 1.6, "ready": 0.08}, {"name": "Sweep", "angle": 1.4, "damage": 0.7, "push": 1.4, "back": true}]}}}],
	["More extras and properties", "Thorns, frost, a stronger blast; items of Haste, Fortune and the Bear.", {
		"weapon_extras": {
			"Second blow": {"name": "Second blow", "tip": "10% of the hits explode", "share": 1.0, "power": {"when": "hits", "chance": 0.1, "does": "blast", "radius": 70.0}},
			"Critical storm": {"name": "Critical storm", "tip": "A critical hit jumps to two more enemies", "share": 0.7, "power": {"when": "critical", "does": "chain", "count": 2, "radius": 140.0}},
			"Thick skin": {"name": "Thick skin", "tip": "1 armor more", "does": "value", "value": "armor", "amount": 1.0}},
		"roll_starts": {
			"haste": {"name": "of Haste", "value": "dodge_rest", "action": "multiply", "from": 0.8, "to": 0.95, "for": ["others"]},
			"fortune": {"name": "of Fortune", "value": "critical_damage", "action": "add", "from": 0.2, "to": 0.5, "for": ["weapons"]},
			"bear": {"name": "of the Bear", "value": "sword_push", "action": "multiply", "from": 1.2, "to": 1.6, "for": ["weapons"]}}}],
]


static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for each: Array in PACKS:
		result.append({"title": each[0], "note": each[1], "lists": each[2]})
	return result
