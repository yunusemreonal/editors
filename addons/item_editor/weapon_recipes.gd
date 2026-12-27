@tool
extends RefCounted
## How a whole weapon is made out of a few wishes: what kind, how strong, quick or heavy, which damage, what else it does.
## The New weapon page and Make a series use it. Everything it makes can be changed by hand afterwards.

const Drawer = preload("weapon_drawer.gd")
const SWING := WeaponMove.Kind.SWING
const STAB := WeaponMove.Kind.STAB
const SPIN := WeaponMove.Kind.SPIN
const SHOT := WeaponMove.Kind.SHOT
const MOST_STRIKES := 5
const NOTHING := "Nothing"
## A weapon that shoots usually does this share of the damage of one that has to come close.
const FAR := 0.5

## feel: -1 quick, 1 heavy. "moves" come one after the other, "last" ends the round.
const KINDS := {
	"Sword": {"about": "Good at everything.", "family": "Blade", "heads": ["Straight", "Leaf", "Curved", "Wavy", "Saw"], "long": [0.72, 0.95], "wide": [0.85, 1.15],
		"strikes": 3, "feel": 0.0, "reach": 1.0, "hold": "Spin", "nouns": ["Sword", "Blade", "Edge"], "moves": [
		{"name": "Slash"}, {"name": "Back slash", "back": true}],
		"last": {"name": "Thrust", "kind": STAB, "damage": 1.5, "reach": 1.3, "wide": 22.0, "lunge": 26.0, "rest": 1.6}},
	"Greatsword": {"about": "Wide, slow swings that push everybody away.", "family": "Blade", "heads": ["Straight", "Broad", "Saw", "Wavy"], "long": [1.0, 1.0], "wide": [1.3, 1.6],
		"strikes": 2, "feel": 0.6, "reach": 1.3, "hold": "Heavy blow", "nouns": ["Greatsword", "Claymore", "Cleaver"], "moves": [
		{"name": "Wide swing", "damage": 1.4, "push": 1.6, "angle": 1.3, "time": 1.3, "rest": 1.4}, {"name": "Wide back swing", "damage": 1.4, "push": 1.6, "angle": 1.3, "time": 1.3, "rest": 1.4, "back": true}],
		"last": {"name": "Overhead", "damage": 2.2, "push": 2.4, "angle": 0.6, "reach": 1.1, "ready": 0.15, "time": 1.2, "rest": 2.0, "lunge": 16.0}},
	"Dagger": {"about": "Very quick, but the player has to come close.", "family": "Blade", "heads": ["Leaf", "Curved", "Straight", "Wavy"], "long": [0.3, 0.45], "wide": [0.75, 0.95],
		"strikes": 3, "feel": -0.6, "reach": 0.8, "hold": "Leap forward", "nouns": ["Dagger", "Knife", "Fang"], "moves": [
		{"name": "Stab", "kind": STAB, "time": 0.9, "rest": 0.6, "damage": 0.7, "wide": 24.0, "lunge": 10.0}, {"name": "Slit", "damage": 0.75, "angle": 0.85, "time": 0.9, "rest": 0.6, "back": true}],
		"last": {"name": "Deep stab", "kind": STAB, "damage": 1.3, "reach": 1.1, "wide": 24.0, "lunge": 22.0, "rest": 1.5}},
	"Rapier": {"about": "Long, narrow thrusts, one after the other.", "family": "Blade", "heads": ["Thin"], "long": [0.95, 1.0], "wide": [0.8, 1.1],
		"strikes": 4, "feel": -0.4, "reach": 1.2, "hold": "Leap forward", "nouns": ["Rapier", "Needle", "Foil"], "moves": [
		{"name": "Thrust", "kind": STAB, "damage": 0.8, "reach": 1.1, "wide": 14.0, "rest": 0.7, "lunge": 6.0}, {"name": "Thrust again", "kind": STAB, "damage": 0.8, "reach": 1.15, "wide": 14.0, "rest": 0.7, "lunge": 8.0}],
		"last": {"name": "Lunge", "kind": STAB, "damage": 1.7, "reach": 1.3, "wide": 18.0, "lunge": 48.0, "rest": 1.8}},
	"Spear": {"about": "Hits from far away, but only straight ahead.", "family": "Spear", "heads": ["Leaf", "Trident", "Halberd"], "long": [0.95, 1.0], "wide": [0.8, 1.15],
		"strikes": 3, "feel": 0.1, "reach": 1.5, "hold": "Leap forward", "nouns": ["Spear", "Pike", "Lance"], "moves": [
		{"name": "Thrust", "kind": STAB, "reach": 1.05, "wide": 16.0}, {"name": "Thrust again", "kind": STAB, "reach": 1.05, "wide": 16.0}],
		"last": {"name": "Sweep", "angle": 2.0, "reach": 0.85, "damage": 0.8, "push": 1.8, "rest": 1.5}},
	"Axe": {"about": "Strong swings, a little slower than a sword.", "family": "Axe", "heads": ["One side", "Two sides", "Bearded"], "long": [0.8, 0.95], "wide": [0.9, 1.25],
		"strikes": 2, "feel": 0.35, "reach": 1.0, "hold": "Spin", "nouns": ["Axe", "Hatchet", "Splitter"], "moves": [
		{"name": "Chop", "damage": 1.3, "push": 1.3, "angle": 0.9, "rest": 1.2}, {"name": "Back chop", "damage": 1.3, "push": 1.3, "angle": 0.9, "rest": 1.2, "back": true}],
		"last": {"name": "Whirl", "kind": SPIN, "damage": 1.4, "push": 1.5, "time": 1.4, "rest": 1.7}},
	"Hammer": {"about": "Slow, very strong, throws enemies back.", "family": "Hammer", "heads": ["Block", "Spiked ball", "Round"], "long": [0.75, 0.95], "wide": [0.85, 1.1],
		"strikes": 2, "feel": 0.8, "reach": 1.0, "hold": "Heavy blow", "nouns": ["Hammer", "Mace", "Maul"], "moves": [
		{"name": "Heavy swing", "ready": 0.12, "damage": 1.8, "push": 2.0, "time": 1.3, "rest": 1.6}, {"name": "Heavy back swing", "ready": 0.12, "damage": 1.8, "push": 2.0, "time": 1.3, "rest": 1.6, "back": true}],
		"last": {"name": "Slam", "kind": SPIN, "ready": 0.25, "damage": 2.4, "push": 2.5, "time": 1.4, "rest": 2.0}},
	"Scythe": {"about": "Swings around most of the player; made for many enemies.", "family": "Scythe", "heads": ["Long", "Short"], "long": [0.9, 1.0], "wide": [0.85, 1.2],
		"strikes": 3, "feel": 0.4, "reach": 1.25, "hold": "Spin", "nouns": ["Scythe", "Reaper", "Sickle"], "moves": [
		{"name": "Reap", "angle": 1.7, "damage": 1.1, "time": 1.3, "rest": 1.2}, {"name": "Reap back", "angle": 1.7, "damage": 1.1, "time": 1.3, "rest": 1.2, "back": true}],
		"last": {"name": "Harvest", "kind": SPIN, "damage": 1.6, "reach": 1.1, "time": 1.6, "rest": 1.8}},
	"Bow": {"about": "Arrows from far away.", "family": "Bow", "heads": ["Simple", "Recurve"], "long": [1.0, 1.0], "wide": [0.9, 1.2],
		"strikes": 1, "feel": 0.1, "reach": 1.0, "hold": "Piercing shot", "nouns": ["Bow", "Longbow", "Stringer"], "picture": "res://art/arrow.svg", "moves": [
		{"name": "Arrow", "kind": SHOT, "ready": 0.12, "shot_speed": 560.0, "shot_reach": 420.0, "rest": 1.8}],
		"last": {"name": "Two arrows", "kind": SHOT, "ready": 0.14, "shots": 2, "spread": 8.0, "damage": 0.8, "shot_speed": 560.0, "shot_reach": 420.0, "rest": 2.2}},
	"Crossbow": {"about": "One strong bolt, then a long wait.", "family": "Bow", "heads": ["Crossbow"], "long": [1.0, 1.0], "wide": [0.9, 1.3],
		"strikes": 1, "feel": 0.8, "reach": 1.15, "hold": "Exploding shot", "nouns": ["Crossbow", "Arbalest", "Bolt Thrower"], "picture": "res://art/arrow.svg", "moves": [
		{"name": "Bolt", "kind": SHOT, "ready": 0.05, "damage": 2.4, "push": 2.0, "shot_speed": 760.0, "shot_reach": 440.0, "shot_size": 7.0, "pierces": 1, "rest": 3.2}],
		"last": {"name": "Heavy bolt", "kind": SHOT, "ready": 0.1, "damage": 3.0, "push": 2.6, "shot_speed": 760.0, "shot_reach": 440.0, "shot_size": 8.0, "pierces": 3, "rest": 3.6}},
	"Staff": {"about": "Shots that find their way to the enemy.", "family": "Staff", "heads": ["Crystal", "Orb", "Ring", "Star", "Moon"], "long": [0.95, 1.0], "wide": [0.9, 1.25],
		"strikes": 2, "feel": 0.2, "reach": 1.0, "hold": "Ring of shots", "nouns": ["Staff", "Rod", "Scepter"], "moves": [
		{"name": "Bolt", "kind": SHOT, "shot_speed": 330.0, "shot_reach": 360.0, "shot_size": 9.0, "turns": 110.0, "rest": 1.8}],
		"last": {"name": "Big bolt", "kind": SHOT, "ready": 0.1, "damage": 1.8, "shot_speed": 280.0, "shot_reach": 360.0, "shot_size": 13.0, "turns": 110.0, "blast": 45.0, "rest": 2.4}},
	"Wand": {"about": "Many small, quick shots.", "family": "Staff", "heads": ["Star", "Orb", "Crystal", "Moon"], "long": [0.45, 0.6], "wide": [0.75, 0.95],
		"strikes": 3, "feel": -0.6, "reach": 0.75, "hold": "Fan", "nouns": ["Wand", "Twig", "Baton"], "moves": [
		{"name": "Spark", "kind": SHOT, "damage": 0.6, "shot_speed": 420.0, "shot_reach": 340.0, "shot_size": 6.0, "rest": 0.8}],
		"last": {"name": "Three sparks", "kind": SHOT, "damage": 0.5, "shots": 3, "spread": 28.0, "shot_speed": 420.0, "shot_reach": 340.0, "shot_size": 6.0, "rest": 1.5}},
	"Throwing knives": {"about": "Several knives at once; best from nearby.", "family": "Blade", "heads": ["Leaf", "Straight", "Thin"], "long": [0.28, 0.4], "wide": [0.6, 0.8],
		"strikes": 1, "feel": -0.2, "reach": 0.7, "hold": "Ring of shots", "nouns": ["Knives", "Throwing Knives", "Darts"], "moves": [
		{"name": "Knives", "kind": SHOT, "shots": 3, "spread": 28.0, "damage": 0.55, "shot_speed": 520.0, "shot_reach": 340.0, "shot_size": 6.0, "rest": 1.5}],
		"last": {"name": "Five knives", "kind": SHOT, "shots": 5, "spread": 50.0, "damage": 0.5, "shot_speed": 520.0, "shot_reach": 340.0, "shot_size": 6.0, "rest": 2.0}},
}
## What holding the button does.
const HOLDS := {
	"Spin": {"name": "Spin", "kind": SPIN, "damage": 2.2, "push": 1.6, "reach": 1.1, "time": 1.6, "rest": 1.6},
	"Heavy blow": {"name": "Heavy blow", "damage": 3.2, "push": 3.0, "angle": 0.8, "reach": 1.15, "time": 1.3, "rest": 2.2, "lunge": 20.0},
	"Leap forward": {"name": "Leap", "kind": STAB, "damage": 2.6, "reach": 1.2, "wide": 26.0, "lunge": 110.0, "safe": true, "time": 1.4, "rest": 1.8},
	"Fan": {"name": "Fan", "kind": SHOT, "shots": 5, "spread": 60.0, "damage": 0.8, "shot_reach": 260.0, "shot_size": 8.0, "rest": 1.8},
	"Ring of shots": {"name": "Ring of shots", "kind": SHOT, "shots": 12, "spread": 360.0, "damage": 0.7, "shot_reach": 220.0, "shot_size": 8.0, "rest": 2.0},
	"Exploding shot": {"name": "Exploding shot", "kind": SHOT, "damage": 2.4, "blast": 70.0, "shot_speed": 320.0, "shot_size": 11.0, "rest": 2.2},
	"Piercing shot": {"name": "Piercing shot", "kind": SHOT, "damage": 2.6, "pierces": 10, "shot_speed": 760.0, "shot_reach": 520.0, "shot_size": 9.0, "rest": 2.2},
}
## What else it can do, as ready-made powers. "amount": this share of the damage of one hit.
const EXTRAS := {
	"Steals life": {"tip": "15% of the hits give 1 health back", "power": {"when": FightPower.When.HITS, "chance": 0.15, "does": FightPower.Does.HEAL, "amount": 1}},
	"Blast on a kill": {"tip": "Whoever dies explodes and hurts the others", "share": 0.8, "power": {"when": FightPower.When.KILLS, "does": FightPower.Does.BLAST, "radius": 90.0}},
	"Chain lightning": {"tip": "25% of the hits jump to three more enemies", "share": 0.5, "power": {"when": FightPower.When.HITS, "chance": 0.25, "does": FightPower.Does.CHAIN, "count": 3, "radius": 130.0}},
	"Shots all around": {"tip": "Eight shots every 5 seconds", "share": 0.5, "power": {"when": FightPower.When.EVERY, "seconds": 5.0, "does": FightPower.Does.SHOTS, "count": 8, "angle": 360.0, "reach": 220.0}},
	"Strikes back": {"tip": "Whoever hurts the player gets a blast", "share": 0.8, "power": {"when": FightPower.When.HURT, "does": FightPower.Does.BLAST, "radius": 95.0, "push": 90.0}},
	"Rush after a kill": {"tip": "The player is faster for a while", "effect": "haste", "power": {"when": FightPower.When.KILLS, "does": FightPower.Does.EFFECT, "to": FightPower.To.SELF}},
	"Critical hits": {"tip": "15% of the hits are critical", "value": "critical_chance", "amount": 0.15},
	"Light step": {"tip": "The player walks 10% faster", "value": "walk_speed", "amount": 1.1, "action": ValueChange.Action.MULTIPLY},
}
## For kinds of damage that no effect names as its own.
const EFFECTS := {"Fire": ["burning"], "Ice": ["cold", "frozen"], "Poison": ["poisoned"], "Lightning": ["shocked"]}
const LIGHTS := {"Fire": "Flames", "Ice": "Frost", "Poison": "Drops", "Lightning": "Sparks"}
const PICTURES := {"Fire": "res://art/fireball.svg", "Ice": "res://art/frost_bolt.svg"}
const WORDS := {
	"Fire": ["Burning", "Ember", "Blazing", "Cinder", "Scorching"], "Ice": ["Frozen", "Frost", "Winter", "Icy", "Pale"],
	"Poison": ["Venom", "Viper", "Rotten", "Swamp", "Widow's"], "Lightning": ["Storm", "Thunder", "Spark", "Sky", "Crackling"],
}
const QUICK := ["Swift", "Light", "Nimble", "Quick"]
const HEAVY := ["Heavy", "Mighty", "Crushing", "Giant's"]
const FIRST := ["Dawn", "Night", "Storm", "Blood", "Star", "Grave", "Soul", "Raven", "Oath", "Moon"]
const SECOND := ["breaker", "fang", "song", "bringer", "reaver", "whisper", "bane", "thorn", "render"]
## For common ones up to the rarest.
const MATERIALS := [["Wood", "Rust", "Bone", "Bronze", "Iron"], ["Iron", "Bronze", "Steel", "Bone"], ["Steel", "Silver", "Crystal", "Obsidian"], ["Gold", "Crystal", "Obsidian", "Blood", "Silver"]]
const GRIPS := ["#6b4226", "#7d5232", "#4a3b5c", "#3d4a5c", "#5c3540", "#a56d3e", "#40543f"]
const GEMS := ["#e0564b", "#5cb8e8", "#8fd07a", "#b98af0", "#f2cf5b", "#f08ac0"]


static func start() -> Dictionary:
	return {"kind": "Sword", "rarity": "Common", "strength": 7.0, "feel": 0.0, "reach": 1.0, "strikes": 3, "hold": NOTHING,
		"damage": "", "effect": "", "effect_chance": 0.25, "extras": [], "look": {}, "name": "", "levels": false, "rolls": false, "price": 0}


# --- What a weapon does -------------------------------------------------------


static func is_weapon(item: GearItem) -> bool:
	return item != null and item.use == GearItem.Use.WORN and (item.slot == "Weapon" or not item.moves.is_empty())


## Which kind a weapon most likely is, for a picture that fits it: by how it was made, its name, its moves.
static func guess_kind(item: GearItem) -> String:
	if KINDS.has(item.recipe.get("kind", "")):
		return item.recipe["kind"]
	var called := item.name.to_lower()
	var found := ""
	var longest := 0
	for kind: String in KINDS:
		for noun: String in [kind] + KINDS[kind]["nouns"]:
			if called.contains(noun.to_lower()) and noun.length() > longest:
				found = kind
				longest = noun.length()
	if found:
		return found
	var moves := moves_of(item)
	if moves.is_empty():
		return "Sword"
	if moves[0].kind == SHOT:
		return "Staff" if moves[0].turns > 0.0 else "Bow"
	if moves[0].kind == STAB:
		return "Spear" if moves[0].reach > 1.0 else "Dagger"
	return "Hammer" if moves[0].damage > 1.5 else "Sword"


static func moves_of(item: GearItem) -> Array[WeaponMove]:
	var result: Array[WeaponMove] = []
	for one in item.moves:
		if one is WeaponMove:
			result.append(one)
	return result


## Damage in a second against one enemy, with nothing else worn.
static func strength(item: GearItem, plain: Dictionary) -> float:
	return GearRules.round_of(GearRules.numbers(plain, [item]))["per_second"]


## Seconds of a strike on average, reach in pixels: what the map and the lists show.
static func facts(item: GearItem, plain: Dictionary) -> Dictionary:
	var numbers := GearRules.numbers(plain, [item])
	var whole := GearRules.round_of(numbers)
	var brain := HeroBrain.new(func(key: String) -> Variant: return numbers.get(key, HeroBrain.USUAL.get(key, 1)))
	var reach := 0.0
	var moves: Array = brain.kit.moves if brain.kit.moves else [brain.move]
	for one: WeaponMove in moves:
		reach = maxf(reach, brain.reach_of(one))
	return {"strength": whole["per_second"], "seconds": whole["seconds"] / whole["hits"], "reach": reach, "hit": whole["damage"] / whole["hits"]}


static func _change_of(item: GearItem, key: String) -> ValueChange:
	for change in item.changes:
		if change and change.value == key:
			return change
	return null


## Changes the damage until the weapon does this much in a second. Whole damage goes into sword_damage,
## the rest into the moves.
static func tune(item: GearItem, target: float, plain: Dictionary) -> void:
	var now := strength(item, plain)
	if now <= 0.0 or target <= 0.0:
		return
	var moves := moves_of(item)
	var change := _change_of(item, "sword_damage")
	if change == null or change.action == ValueChange.Action.ADD:
		var before := roundi(change.amount) if change else 0
		var base := float(plain.get("sword_damage", 1))
		var more := maxi(roundi((base + before) * target / now - base), mini(before, 0))
		if moves.is_empty():
			more = maxi(more, 1 - roundi(base))
		if change == null and more != 0:
			change = ValueChange.new()
			change.value = "sword_damage"
			item.changes.insert(0, change)
		if change:
			change.amount = more
			if more == 0:
				item.changes.erase(change)
	elif moves.is_empty():
		change.amount = snappedf(change.amount * target / now, 0.05)
	if moves.is_empty():
		return
	var times := target / maxf(strength(item, plain), 0.01)
	for one in moves + ([item.charged] if item.charged else []):
		one.damage = maxf(snappedf(one.damage * times, 0.05), 0.05)


## Does it shoot? Whoever stands far away is safer, so such weapons do less damage.
static func is_far(item: GearItem) -> bool:
	var moves := moves_of(item)
	return not moves.is_empty() and moves[0].kind == SHOT


static func shoots(kind: String) -> bool:
	return KINDS[kind]["moves"][0].get("kind", SWING) == SHOT


## What weapons of this rarity usually do in a second; never less than those of the rarity before.
static func usual_strength(rarity: String, rarities: Array, weapons: Array, plain: Dictionary, far := false) -> float:
	var bare: float = GearRules.round_of(plain.merged({"kit": null}, true))["per_second"] * (FAR if far else 1.0)
	var result := bare * 1.2
	for one: String in rarities:
		var found := PackedFloat32Array()
		for item: GearItem in weapons:
			if item.rarity == one:
				found.append(strength(item, plain) * ((FAR if far else 1.0) / (FAR if is_far(item) else 1.0)))
		result *= 1.15 if one != rarities[0] else 1.0
		if found:
			found.sort()
			result = maxf(result, found[found.size() / 2])
		if one == rarity:
			break
	return snappedf(result, 0.1)


## What a weapon this strong costs, going by the other weapons of its rarity.
static func usual_price(target: float, far: bool, rarity: String, rarities: Array, weapons: Array, plain: Dictionary) -> int:
	var price := 25.0
	for one: String in rarities:
		var found := PackedFloat32Array()
		for item: GearItem in weapons:
			if item.rarity == one and item.price > 0:
				found.append(item.price)
		if one != rarities[0]:
			price *= 2.0
		if found:
			found.sort()
			price = found[found.size() / 2]
		if one == rarity:
			break
	return round_price(price * pow(target / usual_strength(rarity, rarities, weapons, plain, far), 1.5))


static func round_price(price: float) -> int:
	return maxi(roundi(snappedf(price, 1.0 if price < 20.0 else 5.0 if price < 200.0 else 10.0)), 1)


# --- Making it ----------------------------------------------------------------


static func _move(settings: Dictionary) -> WeaponMove:
	var made := WeaponMove.new()
	for key: String in settings:
		made.set(key, settings[key])
	return made


## One of the moves above as it is, for the library of moves.
static func ready_made(settings: Dictionary, reach := 1.0) -> WeaponMove:
	var made := _move(settings)
	if made.kind != SHOT:
		made.reach = snappedf(made.reach * reach, 0.05)
	return made


## The effects that belong to a kind of damage.
static func effects_of(damage: String) -> Array:
	var result := []
	for key: String in EFFECTS.get(damage, []):
		if EffectDef.read(key):
			result.append(key)
	var all := EffectDef.all()
	for key in all:
		if damage and all[key].kind == damage and not result.has(key):
			result.append(key)
	return result


## The strikes, not yet as strong as they should be.
static func moves_for(wish: Dictionary) -> Array[WeaponMove]:
	var kind: Dictionary = KINDS[wish["kind"]]
	var result: Array[WeaponMove] = []
	var count := clampi(wish["strikes"], 1, MOST_STRIKES)
	for i in count:
		var settings: Dictionary = kind["last"] if i == count - 1 and count > 1 else kind["moves"][i % kind["moves"].size()]
		result.append(_shaped(_move(settings), wish))
	return result


## Quicker or heavier than usual, longer or shorter, with its effect and its picture.
static func _shaped(move: WeaponMove, wish: Dictionary, is_charged := false) -> WeaponMove:
	var kind: Dictionary = KINDS[wish["kind"]]
	# The kind has its own feel already; only what differs from it changes the times.
	var slower := pow(1.7, float(wish["feel"]) - float(kind["feel"]))
	var reach: float = float(kind["reach"]) * float(wish["reach"])
	move.time = snappedf(maxf(move.time * sqrt(slower), 0.2), 0.05)
	move.rest = snappedf(move.rest * slower, 0.05)
	move.ready = snappedf(move.ready * slower, 0.01)
	move.damage = move.damage * slower
	move.push = snappedf(move.push * sqrt(slower), 0.05)
	if move.kind == SHOT:
		move.shot_reach = snappedf(move.shot_reach * reach, 10.0)
		var damage: String = wish["damage"]
		var picture: String = PICTURES.get(damage, "") if kind["family"] == "Staff" or not kind.has("picture") else kind["picture"]
		if kind["family"] != "Blade" and picture and ResourceLoader.exists(picture):
			move.shot_picture = load(picture)
	else:
		move.reach = snappedf(move.reach * reach, 0.05)
	if wish["effect"]:
		move.effect = wish["effect"]
		move.effect_chance = 1.0 if is_charged else wish["effect_chance"]
	return move


## plain: the numbers of the player. weapons: the others, for the price.
static func make(wish: Dictionary, plain: Dictionary, weapons: Array) -> GearItem:
	var all := start().merged(wish, true)
	var item := GearItem.new()
	item.name = all["name"]
	item.slot = "Weapon"
	item.rarity = all["rarity"]
	item.damage_kind = all["damage"]
	item.moves.assign(moves_for(all))
	if all["hold"] != NOTHING and HOLDS.has(all["hold"]):
		item.charged = _shaped(_move(HOLDS[all["hold"]]), all, true)
		item.charge_time = snappedf(0.8 * pow(1.4, float(all["feel"])), 0.05)
	for one: String in all["extras"]:
		if EXTRAS.get(one, {}).has("value"):
			var change := ValueChange.new()
			change.value = EXTRAS[one]["value"]
			change.action = EXTRAS[one].get("action", ValueChange.Action.ADD)
			change.amount = EXTRAS[one]["amount"]
			item.changes.append(change)
	tune(item, all["strength"], plain)
	var hit: float = facts(item, plain)["hit"]
	for one: String in all["extras"]:
		var extra: Dictionary = EXTRAS.get(one, {})
		if not extra.has("power"):
			continue
		var power := FightPower.new()
		for key: String in extra["power"]:
			power.set(key, extra["power"][key])
		if extra.has("share"):
			power.amount = maxi(roundi(hit * extra["share"]), 1)
			power.kind = all["damage"]
		if extra.has("effect"):
			if EffectDef.read(extra["effect"]) == null:
				continue
			power.effect = extra["effect"]
		item.powers.append(power)
	item.price = all["price"] if all["price"] > 0 else usual_price(all["strength"], shoots(all["kind"]), all["rarity"], plain["rarities"].keys() if plain.get("rarities") is Dictionary else [all["rarity"]], weapons, plain)
	item.text = text_for(all)
	if all["levels"]:
		for i in 3:
			var level := ItemLevel.new()
			level.price = round_price(item.price * [0.6, 1.0, 1.6][i])
			var change := ValueChange.new()
			change.value = "sword_damage"
			change.amount = 1
			level.changes.append(change)
			item.levels.append(level)
	if all["rolls"]:
		for one: Array in [["of Power", "sword_damage", ValueChange.Action.ADD, 1.0, 2.0], ["of Speed", "sword_rest", ValueChange.Action.MULTIPLY, 0.8, 0.95], ["of the Hawk", "critical_chance", ValueChange.Action.ADD, 0.05, 0.15], ["of Reach", "sword_reach", ValueChange.Action.ADD, 4.0, 12.0]]:
			var roll := ItemRoll.new()
			roll.name = one[0]
			roll.value = one[1]
			roll.action = one[2]
			roll.from = one[3]
			roll.to = one[4]
			item.rolls.append(roll)
		item.rolls_from = 1
		item.rolls_to = 1
	var kept := all.duplicate(true)
	kept.erase("look")
	item.recipe = kept
	return item


## What the player reads: only what is true.
static func text_for(wish: Dictionary) -> String:
	var parts := PackedStringArray([KINDS[wish["kind"]]["about"]])
	var effect := EffectDef.read(wish["effect"]) if wish["effect"] else null
	if effect:
		parts.append("%s enemies %s." % ["Every hit leaves" if wish["effect_chance"] >= 1.0 else "Some hits leave", effect.name.to_lower()])
	elif wish["damage"]:
		parts.append("%s damage." % wish["damage"])
	return " ".join(parts)


# --- Names --------------------------------------------------------------------


static func name_for(wish: Dictionary, used: Array) -> String:
	var kind: Dictionary = KINDS[wish["kind"]]
	var fine: int = wish.get("tier", 0)
	var made := ""
	for again in 30:
		var noun: String = kind["nouns"].pick_random()
		var words := []
		if wish["damage"] and WORDS.has(wish["damage"]):
			words = WORDS[wish["damage"]].duplicate()
		elif wish["damage"]:
			words = [wish["damage"]]
		else:
			words = [wish["look"].get("material", "Iron")]
			if wish["feel"] - kind["feel"] < -0.35:
				words.append_array(QUICK)
			elif wish["feel"] - kind["feel"] > 0.35:
				words.append_array(HEAVY)
		if fine >= 3 and randf() < 0.6:
			made = FIRST.pick_random() + SECOND.pick_random()
		else:
			made = "%s %s" % [words.pick_random(), noun]
			if fine == 2 and randf() < 0.3:
				made += " of the %s" % ["King", "Wolf", "Old Guard", "Deep", "Forgotten"].pick_random()
		if not used.has(made):
			return made
	return made


# --- By chance ----------------------------------------------------------------


## tier: 0 for the most common rarity. glow: color of the kind of damage.
static func look_for(kind: String, damage: String, tier: int, glow: Color, keep := {}) -> Dictionary:
	var of: Dictionary = KINDS[kind]
	tier = clampi(tier, 0, 3)
	var material: String = MATERIALS[tier].pick_random()
	var light := "None"
	if damage and (tier > 0 or randf() < 0.5):
		light = LIGHTS.get(damage, "Glow")
	elif tier == 3 and randf() < 0.6:
		light = "Glow"
	var made := {
		"family": of["family"], "head": of["heads"].pick_random(), "long": snappedf(randf_range(of["long"][0], of["long"][1]), 0.01), "wide": snappedf(randf_range(of["wide"][0], of["wide"][1]), 0.01),
		"guard": [["None", "Bar", "Bar", "Disc"], ["Bar", "Disc", "Curved"], ["Curved", "Wings", "Bar"], ["Wings", "Curved"]][tier].pick_random(),
		"pommel": [["None", "Ball"], ["Ball", "Ring"], ["Ball", "Gem", "Ring"], ["Gem"]][tier].pick_random(),
		"mark": [["None", "Groove"], ["Groove", "Edge"], ["Edge", "Runes", "Groove"], ["Runes", "Cracks", "Edge"]][tier].pick_random(),
		"light": light, "material": material, "metal": Drawer.MATERIALS[material][0], "trim": Drawer.MATERIALS[material][1],
		"grip": GRIPS.pick_random(), "glow": "#" + (glow.to_html(false) if damage else Color(GEMS.pick_random()).to_html(false)),
	}
	return made.merged(keep, true)


## A whole weapon by chance. usual: [rarity, does it shoot] -> strength. colors: kind of damage -> color.
static func surprise(rarities: Array, usual: Dictionary, colors: Dictionary, used: Array, kind := "") -> Dictionary:
	var wish := start()
	wish["kind"] = kind if kind else KINDS.keys().pick_random()
	var of: Dictionary = KINDS[wish["kind"]]
	# The rarest are rare here, too.
	var tier := 0
	while tier < rarities.size() - 1 and randf() < 0.55:
		tier += 1
	wish["tier"] = tier
	wish["rarity"] = rarities[tier]
	wish["strength"] = snappedf(usual[[wish["rarity"], shoots(wish["kind"])]] * randf_range(0.88, 1.15), 0.1)
	wish["feel"] = clampf(snappedf(of["feel"] + randf_range(-0.4, 0.4), 0.1), -1.0, 1.0)
	wish["reach"] = snappedf(randf_range(0.85, 1.2), 0.05)
	wish["strikes"] = clampi(of["strikes"] + randi_range(-1, 1), 1, MOST_STRIKES)
	wish["hold"] = of["hold"] if randf() < 0.25 + tier * 0.25 else NOTHING
	var kinds := colors.keys().filter(func(one: String) -> bool: return one != "Physical")
	if kinds and randf() < 0.3 + tier * 0.15:
		wish["damage"] = kinds.pick_random()
		var fitting := effects_of(wish["damage"])
		if fitting:
			wish["effect"] = fitting[0]
			wish["effect_chance"] = [0.2, 0.25, 0.35, 0.5][mini(tier, 3)]
	var extras := EXTRAS.keys()
	extras.shuffle()
	for i in [0, 0, 1, 2][mini(tier, 3)]:
		wish["extras"].append(extras[i])
	wish["levels"] = tier < 3
	wish["look"] = look_for(wish["kind"], wish["damage"], tier, colors.get(wish["damage"], Color.WHITE))
	wish["name"] = name_for(wish, used)
	return wish
