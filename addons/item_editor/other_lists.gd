@tool
extends RefCounted
## What the New other item page can begin with: armor, rings, potions, bombs, food... Change, add and delete them in
## Items > Definitions, or keep any item with "Keep as a start...".

const MULTIPLY := "multiply"

const STARTS := {
	"file": "item_starts", "title": "Other items to begin with", "least": 1,
	"about": "What the New other item page can make. \"Keep as a start...\" below an item adds one with everything that item does.",
	"first": {
		"helmet": {"name": "Helmet", "about": "Protects a little.", "sort": "worn:Helmet", "price": 40, "shape": "helmet", "made_of": true, "nouns": ["Helmet", "Helm"],
			"values": {"changes": [{"value": "armor", "amount": 1.0}]}},
		"hood": {"name": "Hood", "about": "Light, and good for moving fast.", "sort": "worn:Helmet", "price": 45, "shape": "hood", "color": Color("#4f5f86"), "words": ["Traveler's", "Silent", "Woolen"], "nouns": ["Hood", "Cowl"],
			"values": {"changes": [{"value": "walk_speed", "action": MULTIPLY, "amount": 1.06}]}},
		"crown": {"name": "Crown", "about": "More health for whoever wears it.", "sort": "worn:Helmet", "price": 120, "shape": "crown", "color": Color("#f0c84f"), "second": Color("#d64a5b"), "words": ["Lost", "Old", "Shining"], "nouns": ["Crown", "Circlet"],
			"values": {"changes": [{"value": "max_health", "amount": 2.0}]}},
		"plate": {"name": "Heavy armor", "about": "Protects a lot, but slows down.", "sort": "worn:Armor", "price": 90, "shape": "chestplate", "made_of": true, "nouns": ["Armor", "Plate", "Cuirass"],
			"values": {"changes": [{"value": "armor", "amount": 2.0}, {"value": "walk_speed", "action": MULTIPLY, "amount": 0.93}]}},
		"vest": {"name": "Light armor", "about": "Protects a little and does not slow down.", "sort": "worn:Armor", "price": 60, "shape": "vest", "color": Color("#a8764a"), "words": ["Leather", "Padded", "Traveler's"], "nouns": ["Vest", "Jerkin"],
			"values": {"changes": [{"value": "armor", "amount": 1.0}, {"value": "dodge_rest", "action": MULTIPLY, "amount": 0.92}]}},
		"robe": {"name": "Robe", "about": "More health and less harm from one kind of damage.", "sort": "worn:Armor", "price": 75, "shape": "robe", "color": Color("#6a5a9c"), "words": ["Woven", "Star", "Quiet"], "nouns": ["Robe", "Mantle"],
			"values": {"changes": [{"value": "max_health", "amount": 1.0}]}, "protects": 0.3},
		"boots": {"name": "Boots", "about": "The player walks faster.", "sort": "worn:Boots", "price": 50, "shape": "boots", "color": Color("#8a5f3c"), "words": ["Light", "Traveler's", "Swift"], "nouns": ["Boots", "Shoes"],
			"values": {"changes": [{"value": "walk_speed", "action": MULTIPLY, "amount": 1.1}]}},
		"dodge_boots": {"name": "Boots for dodging", "about": "The player can dodge more often.", "sort": "worn:Boots", "price": 60, "shape": "boots", "color": Color("#4a6a5c"), "words": ["Nimble", "Cat", "Wind"], "nouns": ["Boots", "Slippers"],
			"values": {"changes": [{"value": "dodge_rest", "action": MULTIPLY, "amount": 0.8}]}},
		"power_ring": {"name": "Ring of strength", "about": "Every hit does more damage.", "sort": "worn:Ring", "price": 80, "shape": "ring", "made_of": true, "second": Color("#e0564b"), "nouns": ["Ring", "Band"],
			"values": {"changes": [{"value": "sword_damage", "amount": 1.0}]}},
		"lucky_ring": {"name": "Ring of luck", "about": "More critical hits.", "sort": "worn:Ring", "price": 80, "shape": "ring", "made_of": true, "second": Color("#8fd07a"), "nouns": ["Ring", "Loop"],
			"values": {"changes": [{"value": "critical_chance", "amount": 0.08}]}},
		"blood_ring": {"name": "Ring of life", "about": "Some hits give health back.", "sort": "worn:Ring", "price": 110, "shape": "ring", "made_of": true, "second": Color("#b8304a"), "nouns": ["Ring", "Signet"],
			"values": {"powers": [{"when": "hits", "chance": 0.12, "does": "heal", "amount": 1}]}},
		"healing": {"name": "Healing potion", "about": "Gives health back at once.", "sort": "kind:potion", "price": 25, "shape": "vial", "color": Color("#e0564b"), "second": Color("#a8764a"), "words": ["Healing", "Red", "Mending"], "nouns": ["Potion", "Draught"],
			"values": {"changes": [{"value": "health", "amount": 2.0}]}},
		"strength": {"name": "Potion of strength", "about": "More damage for a while.", "sort": "kind:potion", "price": 40, "shape": "vial", "color": Color("#f0a04b"), "second": Color("#a8764a"), "words": ["Mighty", "Bear's", "Fierce"], "nouns": ["Potion", "Tonic"],
			"values": {"seconds": 12.0, "changes": [{"value": "sword_damage", "action": MULTIPLY, "amount": 1.5}]}},
		"speed": {"name": "Potion of speed", "about": "The player is faster for a while.", "sort": "kind:potion", "price": 35, "shape": "vial", "color": Color("#5cb8e8"), "second": Color("#a8764a"), "words": ["Quick", "Wind", "Hare's"], "nouns": ["Potion", "Tonic"],
			"values": {"seconds": 12.0, "changes": [{"value": "walk_speed", "action": MULTIPLY, "amount": 1.3}]}},
		"bomb": {"name": "Bomb", "about": "Explodes around the player and hurts everybody there.", "sort": "kind:potion", "price": 40, "shape": "bomb", "color": Color("#4a4658"), "second": Color("#b98a5c"), "words": ["Loud", "Round", "Miner's"], "nouns": ["Bomb"],
			"values": {"powers": [{"when": "used", "does": "blast", "amount": 6, "radius": 120.0, "push": 60.0}]}},
		"food": {"name": "Food", "about": "Gives a little health back.", "sort": "kind:potion", "price": 8, "shape": "meat", "color": Color("#c0694a"), "words": ["Smoked", "Fresh", "Salted"], "nouns": ["Ham", "Roast"],
			"values": {"changes": [{"value": "health", "amount": 1.0}]}},
		"treasure": {"name": "Treasure", "about": "Only worth money, or wanted by somebody.", "sort": "kind:carried", "price": 60, "shape": "coins", "color": Color("#f0c84f"), "words": ["Old", "Foreign", "Shining"], "nouns": ["Coins", "Treasure"], "values": {}},
		"key": {"name": "Key", "about": "Something a door, a chest or a talk can ask for.", "sort": "kind:carried", "price": 0, "shape": "key", "made_of": true, "nouns": ["Key"], "values": {}},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": "", "tip": "Also the first sentence the player reads"},
		{"key": "sort", "title": "It is", "type": "one", "sorts": true, "start": "kind:potion"},
		{"key": "values", "title": "What it does", "type": "item", "start": {}, "tip": "As strong as a common one"},
		{"key": "protects", "title": "Protects from its damage", "type": "number", "start": 0.0, "low": 0, "high": 1, "step": 0.05, "tip": "0.3: 30% less of the kind of damage that is chosen for it"},
		{"key": "price", "title": "Price of a common one", "type": "number", "start": 20, "low": 0, "high": 1000000, "step": 1},
		{"key": "shape", "title": "Shape of its picture", "type": "one", "icon_shapes": true, "start": "", "none": "Its own picture below"},
		{"key": "icon", "title": "Own picture", "type": "icon", "start": null, "tip": "Only if no shape is chosen"},
		{"key": "made_of", "title": "Made of a material", "type": "flag", "start": false, "tip": "It is called \"Iron Helmet\" and has the color of iron; the rarity says which materials"},
		{"key": "color", "title": "Color", "type": "color", "start": Color("#aab4be")},
		{"key": "second", "title": "Second color", "type": "color", "start": Color("#c9a24b")},
		{"key": "words", "title": "Words before its name", "type": "words", "start": [], "tip": "If it is not made of a material"},
		{"key": "nouns", "title": "Its names", "type": "words", "start": []},
	],
}


## What a property of an item, of a power... is made of, for the lists.
const PARTS_OF := {"changes": "change", "change": "change", "powers": "power", "needs": "check", "moves": "move", "charged": "move", "levels": "level", "rolls": "roll"}


# --- Things as plain records and back -----------------------------------------


static func _new_part(kind: String) -> Resource:
	match kind:
		"change":
			return ValueChange.new()
		"power":
			return FightPower.new()
		"check":
			return ValueCheck.new()
		"move":
			return WeaponMove.new()
		"level":
			return ItemLevel.new()
	return ItemRoll.new()


## Everything that is different from a new one, without resources inside: lists can be read and changed.
static func pack(thing: Resource) -> Dictionary:
	var result := EnemyLists.values_of(thing)
	if thing.get("name") and not thing is GearItem:
		result["name"] = thing.name
	for property: String in result:
		if PARTS_OF.has(property):
			var now: Variant = result[property]
			if now is Array:
				result[property] = now.filter(func(one: Resource) -> bool: return one != null).map(pack)
			elif now is Resource:
				result[property] = pack(now)
	return result


static func unpack(into: Resource, values: Dictionary) -> Resource:
	for property: String in values:
		var now: Variant = values[property]
		if PARTS_OF.has(property) and now is Array:
			into.get(property).assign(now.map(func(one: Dictionary) -> Resource: return unpack(_new_part(PARTS_OF[property]), one)))
		elif PARTS_OF.has(property) and now is Dictionary:
			into.set(property, unpack(_new_part(PARTS_OF[property]), now))
		elif now is Array:
			into.get(property).assign(now)
		else:
			into.set(property, now.duplicate(true) if now is Dictionary else now)
	return into
