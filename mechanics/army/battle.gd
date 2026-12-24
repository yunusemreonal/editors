@tool
class_name Battle
## Works out a battle between two armies. The Units screen of the editor uses it to try battles, the game can use the same one.
##
## An army is {"militia": 10, "cannon_2": 2}. The two sides begin as far apart as the longest attack range. Every round, each
## kind of unit hits the enemies in its range (shared among them by their number) or, if there are none, walks toward them.
## So cannons shoot until the enemy arrives, and fast units arrive sooner.
## The attacker uses the "attacking" strengths of its units, the defender the "defending" ones. A worn-out unit hits less.
## A side that falls below rules["retreat"] of its health runs away and loses.
## Rules are the values in the "Battle" group of res://game/values.gd.

const UNITS := "res://mechanics/army/units/"
const ARMOR := "res://mechanics/army/armor/"
const RULES := {"luck": "battle_luck", "worn": "battle_worn_strength", "retreat": "battle_retreat", "rounds": "battle_rounds", "minutes": "battle_round_minutes"}
const MONEY := "money"


## Key -> UnitDef; the cheapest first, levels of the same unit one after the other
static func units() -> Dictionary:
	var found := _folder(UNITS)
	var place := {}
	for key: String in found:
		var base: UnitDef = found[key].base()
		place[key] = [base.costs.get(MONEY, 0.0), base.id(), found[key].level()]
	var keys := found.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return place[a] < place[b])
	var result := {}
	for key: String in keys:
		result[key] = found[key]
	return result


## Key -> ArmorDef, in the order of the tables
static func armors() -> Dictionary:
	var found := _folder(ARMOR)
	var keys := found.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return [found[a].order, a] < [found[b].order, b])
	var result := {}
	for key: String in keys:
		result[key] = found[key]
	return result


static func _folder(folder: String) -> Dictionary:
	var result := {}
	if DirAccess.dir_exists_absolute(folder):
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with(".tres"):
				result[file.get_basename()] = load(folder + file)
	return result


## read: gives the value with that name. In the game: Battle.rules(Game.get_value)
static func rules(read: Callable) -> Dictionary:
	var result := {}
	for key: String in RULES:
		result[key] = float(read.call(RULES[key]))
	return result


## One battle. Returns {winner: 0 attacker, 1 defender, -1 nobody, rounds, left: [army, army]}
static func fight(attacker: Dictionary, defender: Dictionary, terrain: String, defs: Dictionary, with: Dictionary, random: RandomNumberGenerator) -> Dictionary:
	var sides := [_stacks(attacker, defs, terrain, true), _stacks(defender, defs, terrain, false)]
	var start := [_health(sides[0]), _health(sides[1])]
	# The day of the commander: one roll for the whole battle, smaller ones every round.
	var luck: float = with["luck"]
	var day := [random.randf_range(1.0 - luck, 1.0 + luck), random.randf_range(1.0 - luck, 1.0 + luck)]
	# The attacker comes from 0, the defender stands at the longest range.
	var between := 0.0
	for side: Array in sides:
		for stack: Dictionary in side:
			between = maxf(between, stack["range"])
	for stack: Dictionary in sides[1]:
		stack["at"] = between
	var winner := -1
	var rounds := 0
	if start[0] <= 0.0 or start[1] <= 0.0:
		winner = -1 if start[0] == start[1] else (0 if start[0] > 0.0 else 1)
	while winner < 0 and rounds < int(with["rounds"]) and start[0] > 0.0 and start[1] > 0.0:
		var hits := [_hits(sides[0], sides[1], with["worn"]), _hits(sides[1], sides[0], with["worn"])]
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
			break
		_walk(sides[0], sides[1], 1.0, with["minutes"] / 60.0)
		_walk(sides[1], sides[0], -1.0, with["minutes"] / 60.0)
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


static func _stacks(army: Dictionary, defs: Dictionary, terrain: String, attacks: bool) -> Array:
	var result := []
	for key: String in army:
		var def: UnitDef = defs.get(key)
		if def and army[key] > 0:
			var each := def.hit_points_in(terrain)
			result.append({"key": key, "count": army[key], "each": each, "health": army[key] * each, "full": army[key] * each,
				"armor": def.armor_in(terrain), "speed": def.speed_in(terrain), "range": def.attack_range, "at": 0.0,
				"strength": def.attacking if attacks else def.defending, "bonus": maxf(1.0 + def.strength_in(terrain) / 100.0, 0.0)})
	return result


static func _health(side: Array) -> float:
	var total := 0.0
	for stack: Dictionary in side:
		total += stack["health"]
	return total


static func _reaches(stack: Dictionary, enemy: Dictionary) -> bool:
	return enemy["health"] > 0.0 and absf(enemy["at"] - stack["at"]) <= stack["range"] + 0.001


## Damage one side does to each stack of the other in this round.
static func _hits(side: Array, enemy: Array, worn: float) -> Array:
	var result := []
	result.resize(enemy.size())
	result.fill(0.0)
	for stack: Dictionary in side:
		if stack["health"] <= 0.0:
			continue
		var aims := {}
		var total := 0
		for at in enemy.size():
			if _reaches(stack, enemy[at]) and stack["strength"].get(enemy[at]["armor"], 0.0) > 0.0:
				aims[at] = ceili(enemy[at]["health"] / enemy[at]["each"])
				total += aims[at]
		var damage: float = stack["count"] * stack["bonus"] * lerpf(worn, 1.0, stack["health"] / stack["full"])
		for at: int in aims:
			result[at] += damage * aims[at] / total * stack["strength"][enemy[at]["armor"]]
	return result


## Units with nobody in range walk, but not past the nearest enemy.
static func _walk(side: Array, enemy: Array, direction: float, hours: float) -> void:
	var front := INF
	for other: Dictionary in enemy:
		if other["health"] > 0.0:
			front = minf(front, other["at"] * direction)
	for stack: Dictionary in side:
		if stack["health"] > 0.0 and not enemy.any(func(other: Dictionary) -> bool: return _reaches(stack, other)):
			stack["at"] = minf(stack["at"] * direction + stack["speed"] * hours, front) * direction


static func _army(side: Array) -> Dictionary:
	var result := {}
	for stack: Dictionary in side:
		result[stack["key"]] = ceili(stack["health"] / stack["each"])
	return result
