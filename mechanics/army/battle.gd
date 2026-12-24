@tool
class_name Battle
## Works out a battle between two armies. The Units screen of the editor uses it to try battles, the game can use the same one.
##
## An army is {"militia": 10, "cannon": 2}. Every round both sides hit at the same time; the damage is shared among the
## enemy's units by their number. A side that falls below rules["retreat"] of its health runs away and loses.
## Rules are the values in the "Battle" group of res://game/values.gd.

const UNITS := "res://mechanics/army/units/"
const RULES := {"luck": "battle_luck", "defender": "battle_defender_bonus", "retreat": "battle_retreat", "rounds": "battle_rounds"}


## Key -> UnitDef, the cheapest first
static func units() -> Dictionary:
	var found := {}
	if DirAccess.dir_exists_absolute(UNITS):
		for file in ResourceLoader.list_directory(UNITS):
			if file.ends_with(".tres"):
				found[file.get_basename()] = load(UNITS + file)
	var keys := found.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return found[a].cost < found[b].cost)
	var result := {}
	for key: String in keys:
		result[key] = found[key]
	return result


## read: gives the value with that name. In the game: Battle.rules(Game.get_value)
static func rules(read: Callable) -> Dictionary:
	var result := {}
	for key: String in RULES:
		result[key] = float(read.call(RULES[key]))
	return result


## One battle. Returns {winner: 0 attacker, 1 defender, -1 nobody, rounds, left: [army, army]}
static func fight(attacker: Dictionary, defender: Dictionary, terrain: String, defs: Dictionary, with: Dictionary, random: RandomNumberGenerator) -> Dictionary:
	var sides := [_stacks(attacker, defs, terrain), _stacks(defender, defs, terrain)]
	var start := [_health(sides[0]), _health(sides[1])]
	# The day of the commander: one roll for the whole battle, smaller ones every round.
	var luck: float = with["luck"]
	var day := [random.randf_range(1.0 - luck, 1.0 + luck), random.randf_range(1.0 - luck, 1.0 + luck) * float(with["defender"])]
	var approach := 0
	for side: Array in sides:
		for stack: Dictionary in side:
			approach = maxi(approach, stack["reach"])
	var winner := -1
	var rounds := 0
	if start[0] <= 0.0 or start[1] <= 0.0:
		winner = -1 if start[0] == start[1] else (0 if start[0] > 0.0 else 1)
	while winner < 0 and rounds < int(with["rounds"]) and start[0] > 0.0 and start[1] > 0.0:
		var hits := [_hits(sides[0], sides[1], rounds, approach), _hits(sides[1], sides[0], rounds, approach)]
		rounds += 1
		for i in 2:
			var strength: float = day[i] * random.randf_range(1.0 - luck, 1.0 + luck)
			var enemy: Array = sides[1 - i]
			for at in enemy.size():
				enemy[at]["health"] = maxf(enemy[at]["health"] - hits[i][at] * strength, 0.0)
		var left := [_health(sides[0]) / start[0], _health(sides[1]) / start[1]]
		var broken := [left[0] <= with["retreat"], left[1] <= with["retreat"]]
		if broken[0] and broken[1]:
			winner = -1 if is_equal_approx(left[0], left[1]) else (0 if left[0] > left[1] else 1)
			break
		if broken[0] or broken[1]:
			winner = 1 if broken[0] else 0
	return {"winner": winner, "rounds": rounds, "left": [_army(sides[0]), _army(sides[1])]}


## The same battle many times. Returns shares and averages:
## {attacker, defender, nobody: 0 - 1, rounds, losses: [{key: average units lost}, ...]}
static func chances(attacker: Dictionary, defender: Dictionary, terrain: String, defs: Dictionary, with: Dictionary, times := 500) -> Dictionary:
	var random := RandomNumberGenerator.new()
	# The same rolls every time, so that a change in the result comes from what was edited.
	random.seed = 1702
	var wins := [0, 0, 0]
	var rounds := 0
	var losses := [{}, {}]
	for turn in times:
		var result := fight(attacker, defender, terrain, defs, with, random)
		wins[result["winner"]] += 1
		rounds += result["rounds"]
		for i in 2:
			var army: Dictionary = [attacker, defender][i]
			for key: String in army:
				losses[i][key] = losses[i].get(key, 0.0) + (army[key] - result["left"][i].get(key, 0)) / float(times)
	return {"attacker": wins[0] / float(times), "defender": wins[1] / float(times), "nobody": wins[-1] / float(times),
		"rounds": rounds / float(times), "losses": losses}


static func _stacks(army: Dictionary, defs: Dictionary, terrain: String) -> Array:
	var result := []
	for key: String in army:
		var def: UnitDef = defs.get(key)
		if def and army[key] > 0:
			result.append({"key": key, "health": army[key] * def.health, "each": def.health, "kind": def.kind, "reach": def.reach,
				"feels": 1.0 - def.defense, "attack": def.attack * def.terrain.get(terrain, 1.0),
				"against": [def.against_infantry, def.against_cavalry, def.against_artillery]})
	return result


static func _health(side: Array) -> float:
	var total := 0.0
	for stack: Dictionary in side:
		total += stack["health"]
	return total


## Damage one side does to each stack of the other in this round.
static func _hits(side: Array, enemy: Array, turn: int, approach: int) -> Array:
	var result := []
	result.resize(enemy.size())
	result.fill(0.0)
	var alive := []
	var total := 0
	for stack: Dictionary in enemy:
		var count := ceili(stack["health"] / stack["each"])
		alive.append(count)
		total += count
	if total == 0:
		return result
	for stack: Dictionary in side:
		if stack["health"] <= 0.0 or turn < approach - stack["reach"]:
			continue
		var damage: float = ceili(stack["health"] / stack["each"]) * stack["attack"]
		for at in enemy.size():
			result[at] += damage * alive[at] / total * stack["against"][enemy[at]["kind"]] * enemy[at]["feels"]
	return result


static func _army(side: Array) -> Dictionary:
	var result := {}
	for stack: Dictionary in side:
		result[stack["key"]] = ceili(stack["health"] / stack["each"])
	return result
