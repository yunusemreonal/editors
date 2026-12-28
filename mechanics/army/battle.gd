@tool
class_name Battle
## Works out a battle between two armies. The Units screen of the editor uses it to try battles, the game can use the same one.
##
## An army is {"militia": 10, "cannon_2": 2}. The two sides begin as far apart as the longest attack range. Every round, each
## kind of unit hits the enemies in its range (shared among them by their number) or, if there are none, walks toward them.
## So cannons shoot until the enemy arrives, and fast units arrive sooner.
## The attacker uses the "attacking" strengths of its units, the defender the "defending" ones. A worn-out unit hits less.
## A side that falls below rules["retreat"] of its health runs away and loses.
## Whom units hit, how they move, their abilities and the circumstances of a battle are lists in Units > Definitions.
## Rules are the values in the "Battle" group of res://game/values.gd.

const RULES := {"luck": "battle_luck", "worn": "battle_worn_strength", "retreat": "battle_retreat", "rounds": "battle_rounds", "minutes": "battle_round_minutes"}
const MONEY := "money"


## Key -> UnitDef; the cheapest first, levels of the same unit one after the other
static func units() -> Dictionary:
	var found := MadeLists.things_in(UnitDef.FOLDER)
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
	var found := MadeLists.things_in(ArmorDef.FOLDER)
	var keys := found.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return [found[a].order, a] < [found[b].order, b])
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


## One battle. Returns {winner: 0 attacker, 1 defender, -1 nobody, rounds, left: [army, army], health: [0 - 1, 0 - 1]}
## with: the rules, and if you like "circumstances": keys from Units > Definitions > Circumstances of a battle.
## story: an array that gets every round, to show the battle: {round, sides: [[{key, count, at, health, away}], [...]]}
static func fight(attacker: Dictionary, defender: Dictionary, terrain: String, defs: Dictionary, with: Dictionary, random: RandomNumberGenerator, story: Variant = null) -> Dictionary:
	var known: Dictionary = with.get("known", {})
	var luck: float = with["luck"]
	var between := 0.0
	var help := [1.0, 1.0, 1.0, 1.0]
	for key: String in with.get("circumstances", []):
		var given := _plain(ArmyLists.CIRCUMSTANCES, key, known)
		luck = clampf(luck + given["luck"] / 100.0, 0.0, 1.0)
		between += given["farther"]
		for at in 4:
			help[at] *= maxf(1.0 + given[["attacker", "defender", "speed", "range"][at]] / 100.0, 0.0)
	var sides := [_stacks(attacker, defs, terrain, 0, help, known), _stacks(defender, defs, terrain, 1, help, known)]
	var battle := {"sides": sides, "round": 0, "terrain": terrain, "special": sides.any(func(side: Array) -> bool:
		return side.any(func(stack: Dictionary) -> bool: return not stack["abilities"].is_empty()))}
	var start := [_health(sides[0]), _health(sides[1])]
	# The day of the commander: one roll for the whole battle, smaller ones every round.
	var day := [random.randf_range(1.0 - luck, 1.0 + luck), random.randf_range(1.0 - luck, 1.0 + luck)]
	# The attacker comes from 0, the defender stands at the longest range.
	var longest := 0.0
	for side: Array in sides:
		for stack: Dictionary in side:
			longest = maxf(longest, stack["range"])
	between += longest
	for stack: Dictionary in sides[1]:
		stack["at"] = between
	var winner := -1
	var rounds := 0
	if start[0] <= 0.0 or start[1] <= 0.0:
		winner = -1 if start[0] == start[1] else (0 if start[0] > 0.0 else 1)
	_tell(story, battle)
	while winner < 0 and rounds < int(with["rounds"]) and start[0] > 0.0 and start[1] > 0.0:
		_get_ready(battle)
		var hits := [_hits(sides[0], sides[1], with["worn"], battle), _hits(sides[1], sides[0], with["worn"], battle)]
		rounds += 1
		for i in 2:
			var strength: float = day[i] * random.randf_range(1.0 - luck, 1.0 + luck)
			var enemy: Array = sides[1 - i]
			for at in enemy.size():
				enemy[at]["health"] = maxf(enemy[at]["health"] - hits[i][at] * strength, 0.0)
		_after(battle)
		battle["round"] = rounds
		_tell(story, battle)
		var left := [_health(sides[0]) / start[0], _health(sides[1]) / start[1]]
		var broken := [left[0] <= with["retreat"] * _fear(battle, 0), left[1] <= with["retreat"] * _fear(battle, 1)]
		if broken[0] and broken[1]:
			winner = -1 if is_equal_approx(left[0], left[1]) else (0 if left[0] > left[1] else 1)
			break
		if broken[0] or broken[1]:
			winner = 1 if broken[0] else 0
			break
		_walk(sides[0], sides[1], 1.0, with["minutes"] / 60.0, rounds)
		_walk(sides[1], sides[0], -1.0, with["minutes"] / 60.0, rounds)
	return {"winner": winner, "rounds": rounds, "left": [_army(sides[0]), _army(sides[1])], "health": [_share(sides[0]), _share(sides[1])]}


## Key of the ending that fits a result (Units > Definitions > How battles end); "" if none does.
static func ending(result: Dictionary) -> String:
	var won: bool = result["winner"] >= 0
	var share: float = result["health"][result["winner"]] * 100.0 if won else 100.0
	var found := ""
	var most := -1.0
	for key: String in MadeLists.records(ArmyLists.ENDINGS):
		var least: float = MadeLists.value(ArmyLists.ENDINGS, key, "least")
		if MadeLists.value(ArmyLists.ENDINGS, key, "won") == won and least <= share and least > most:
			found = key
			most = least
	return found


## The same battle many times. Returns shares and averages:
## {attacker, defender, nobody: 0 - 1, rounds, losses: [{key: average units lost}, ...], endings: {key: 0 - 1}}
static func chances(attacker: Dictionary, defender: Dictionary, terrain: String, defs: Dictionary, with: Dictionary, times := 500) -> Dictionary:
	var random := RandomNumberGenerator.new()
	# The same rolls every time, so that a change in the result comes from what was edited.
	random.seed = 1702
	var wins := [0, 0, 0]
	var rounds := 0
	var losses := [{}, {}]
	var endings := {}
	# The lists are read once, not in every battle.
	with = with.merged({"known": {}})
	for turn in times:
		var result := fight(attacker, defender, terrain, defs, with, random)
		wins[result["winner"]] += 1
		rounds += result["rounds"]
		var end := ending(result)
		endings[end] = endings.get(end, 0.0) + 1.0 / times
		for i in 2:
			var army: Dictionary = [attacker, defender][i]
			for key: String in army:
				losses[i][key] = losses[i].get(key, 0.0) + (army[key] - result["left"][i].get(key, 0)) / float(times)
	return {"attacker": wins[0] / float(times), "defender": wins[1] / float(times), "nobody": wins[-1] / float(times),
		"rounds": rounds / float(times), "losses": losses, "endings": endings}


## A record with every column, also those it says nothing about.
static func _plain(list: Dictionary, key: String, known: Dictionary) -> Dictionary:
	var place: String = list["file"] + "/" + key
	if not known.has(place):
		var record := {}
		for column: Dictionary in list["columns"]:
			record[column["key"]] = MadeLists.value(list, key, column["key"])
		known[place] = record
	return known[place]


## help: strength of the attacker and the defender, speed, range; from the circumstances
static func _stacks(army: Dictionary, defs: Dictionary, terrain: String, side: int, help: Array, known: Dictionary) -> Array:
	var result := []
	for key: String in army:
		var def: UnitDef = defs.get(key)
		if def and army[key] > 0:
			var each := def.hit_points_in(terrain)
			var reach: float = def.range_in(terrain) * help[3]
			result.append({"key": key, "count": army[key], "each": each, "health": army[key] * each, "full": army[key] * each,
				"armor": def.armor_in(terrain), "speed": def.speed_in(terrain) * help[2], "range": reach, "at": 0.0,
				"strength": def.defending if side else def.attacking, "bonus": maxf(1.0 + def.strength_in(terrain) / 100.0, 0.0) * help[side],
				"side": side, "reach": reach, "pace": 1.0, "away": false, "loads": 0, "shots": 0, "reload": maxi(def.reload, 1), "ammo": def.ammo, "nerve": def.nerve,
				"price": def.costs.get(MONEY, 0.0), "kind": def.kind, "aims": _plain(ArmyLists.AIMS, def.aims, known), "manner": _plain(ArmyLists.MANNERS, def.manner, known),
				"abilities": def.abilities.filter(func(ability: String) -> bool: return MadeLists.has(ArmyLists.ABILITIES, ability)).map(func(ability: String) -> Dictionary: return _plain(ArmyLists.ABILITIES, ability, known))})
	return result


static func _stands(stack: Dictionary) -> bool:
	return stack["health"] > 0.0 and not stack["away"]


static func _health(side: Array) -> float:
	var total := 0.0
	for stack: Dictionary in side:
		if not stack["away"]:
			total += stack["health"]
	return total


## Share of the health that is left, with those that ran away.
static func _share(side: Array) -> float:
	var left := 0.0
	var full := 0.0
	for stack: Dictionary in side:
		left += stack["health"]
		full += stack["full"]
	return left / full if full > 0.0 else 0.0


static func _reaches(stack: Dictionary, enemy: Dictionary) -> bool:
	return _stands(enemy) and absf(enemy["at"] - stack["at"]) <= stack["reach"] + 0.001


static func _tell(story: Variant, battle: Dictionary) -> void:
	if story is Array:
		story.append({"round": battle["round"], "sides": battle["sides"].map(func(side: Array) -> Array: return side.map(func(stack: Dictionary) -> Dictionary:
			return {"key": stack["key"], "count": ceili(stack["health"] / stack["each"]), "at": stack["at"], "health": stack["health"] / stack["full"], "away": stack["away"]}))})


# --- Abilities ----------------------------------------------------------------


## Before a round: how far and how fast everyone is now.
static func _get_ready(battle: Dictionary) -> void:
	for side: Array in battle["sides"]:
		for stack: Dictionary in side:
			var empty: bool = stack["ammo"] > 0 and stack["shots"] >= stack["ammo"]
			stack["reach"] = 0.0 if empty else stack["range"]
			if battle["special"]:
				stack["reach"] *= maxf(1.0 + percent("range", stack, {}, battle) / 100.0, 0.0)
				stack["pace"] = maxf(1.0 + percent("speed", stack, {}, battle) / 100.0, 0.0)


## After a round: the wounded come back, the frightened run away.
static func _after(battle: Dictionary) -> void:
	for side: Array in battle["sides"]:
		for stack: Dictionary in side:
			if not _stands(stack):
				continue
			var brave := 1.0
			if battle["special"]:
				stack["health"] = clampf(stack["health"] + stack["full"] * percent("heals", stack, {}, battle) / 100.0, 0.0, stack["full"])
				brave = maxf(1.0 - percent("courage", stack, {}, battle) / 100.0, 0.0)
			if stack["nerve"] > 0.0 and stack["health"] / stack["full"] * 100.0 <= stack["nerve"] * brave:
				stack["away"] = true


## How early an army runs away: 1 = as usual, 0.5 = at half of the health.
static func _fear(battle: Dictionary, side: int) -> float:
	if not battle["special"]:
		return 1.0
	return maxf(1.0 - percent("courage", {"side": side, "at": 0.0, "armor": ""}, {}, battle) / 100.0, 0.0)


## Percent all abilities add to one thing ("strength", "taken", "speed", "range", "heals", "courage") of a stack.
## foe: whom it hits or who hits it; empty if it is not about anyone.
static func percent(what: String, of: Dictionary, foe: Dictionary, battle: Dictionary) -> float:
	var total := 0.0
	var counted := []
	for side: Array in battle["sides"]:
		for owner: Dictionary in side:
			if not _stands(owner):
				continue
			for ability: Dictionary in owner["abilities"]:
				if ability["what"] != what:
					continue
				var ours: bool = owner["side"] == of["side"]
				var fits: bool = {"self": is_same(owner, of), "side": ours, "enemy": not ours}[ability["whom"]]
				if not fits or counted.any(func(other: Dictionary) -> bool: return is_same(other, ability)):
					continue
				if _is_time(ability, owner, of, foe, battle):
					total += ability["amount"]
					if ability["whom"] != "self":
						counted.append(ability)
	return total


## owner: who has the ability, of: whom it changes
static func _is_time(ability: Dictionary, owner: Dictionary, of: Dictionary, foe: Dictionary, battle: Dictionary) -> bool:
	var limit: float = ability["limit"]
	var health: float = owner["health"] / owner["full"] * 100.0
	# For what it does to the enemy, that enemy is the one it is about.
	var other := of if ability["whom"] == "enemy" else foe
	match ability["when"]:
		"attacking":
			return owner["side"] == 0
		"defending":
			return owner["side"] == 1
		"first":
			return battle["round"] < limit
		"late":
			return battle["round"] >= limit
		"worn":
			return health < limit
		"fresh":
			return health >= limit
		"terrain":
			return battle["terrain"] in ability["terrains"]
		"beside":
			return battle["sides"][owner["side"]].any(func(stack: Dictionary) -> bool: return _stands(stack) and ability["kind"] in ["", stack["kind"]] and not is_same(stack, owner))
		"more":
			return _count(battle["sides"][owner["side"]]) > _count(battle["sides"][1 - owner["side"]])
		"against":
			return not other.is_empty() and other["armor"] == ability["armor"]
		"close", "far":
			if other.is_empty():
				return false
			var distance: float = absf(other["at"] - (owner if ability["whom"] == "enemy" else of)["at"])
			return distance <= limit + 0.001 if ability["when"] == "close" else distance > limit + 0.001
	return true


static func _count(side: Array) -> int:
	var total := 0
	for stack: Dictionary in side:
		if _stands(stack):
			total += ceili(stack["health"] / stack["each"])
	return total


# --- A round ------------------------------------------------------------------


## Damage one side does to each stack of the other in this round.
static func _hits(side: Array, enemy: Array, worn: float, battle: Dictionary) -> Array:
	var result := []
	result.resize(enemy.size())
	result.fill(0.0)
	for stack: Dictionary in side:
		if not _stands(stack):
			continue
		if stack["loads"] > 0:
			stack["loads"] -= 1
			continue
		var aims := {}
		for at in enemy.size():
			if _reaches(stack, enemy[at]) and stack["strength"].get(enemy[at]["armor"], 0.0) > 0.0:
				aims[at] = ceili(enemy[at]["health"] / enemy[at]["each"])
		if aims.is_empty():
			continue
		if stack["aims"]["many"] > 0 and aims.size() > stack["aims"]["many"]:
			_choose(stack, enemy, aims)
		var total := 0
		var far := false
		for at: int in aims:
			total += aims[at]
			far = far or absf(enemy[at]["at"] - stack["at"]) > 0.001
		stack["loads"] = stack["reload"] - 1
		if far:
			stack["shots"] += 1
		var damage: float = stack["count"] * stack["bonus"] * lerpf(worn, 1.0, stack["health"] / stack["full"])
		for at: int in aims:
			var done: float = damage * aims[at] / total * stack["strength"][enemy[at]["armor"]]
			if battle["special"]:
				done *= maxf(1.0 + percent("strength", stack, enemy[at], battle) / 100.0, 0.0) * maxf(1.0 + percent("taken", enemy[at], stack, battle) / 100.0, 0.0)
			result[at] += done
	return result


## Leaves only those it prefers. aims: place among the enemies -> how many there are
static func _choose(stack: Dictionary, enemy: Array, aims: Dictionary) -> void:
	var worth := {}
	for at: int in aims:
		var other: Dictionary = enemy[at]
		match stack["aims"]["by"]:
			"distance":
				worth[at] = absf(other["at"] - stack["at"])
			"hit_points":
				worth[at] = other["each"]
			"health":
				worth[at] = other["health"] / other["full"]
			"damage":
				worth[at] = stack["strength"][other["armor"]]
			"danger":
				worth[at] = other["strength"].get(stack["armor"], 0.0) * other["bonus"]
			"price":
				worth[at] = other["price"]
			_:
				worth[at] = float(aims[at])
	var order := aims.keys()
	var highest: bool = stack["aims"]["most"]
	order.sort_custom(func(a: int, b: int) -> bool: return a < b if worth[a] == worth[b] else (worth[a] > worth[b]) == highest)
	for at: int in order.slice(int(stack["aims"]["many"])):
		aims.erase(at)


## Units with nobody in range walk, but not past the nearest enemy.
static func _walk(side: Array, enemy: Array, direction: float, hours: float, rounds: int) -> void:
	var front := INF
	var back := -INF
	for other: Dictionary in enemy:
		if _stands(other):
			front = minf(front, other["at"] * direction)
			back = maxf(back, other["at"] * direction)
	if front == INF:
		return
	for stack: Dictionary in side:
		if not _stands(stack):
			continue
		var manner: Dictionary = stack["manner"]
		var step: float = stack["speed"] * stack["pace"] * hours
		var near: float = front - stack["at"] * direction
		if manner["keeps"] > 0.0 and near < manner["keeps"]:
			stack["at"] -= minf(step, manner["keeps"] - near) * direction
			continue
		if not manner["advance"] or rounds < manner["waits"]:
			continue
		var goal := back if manner["past"] else front
		var there: bool = absf(back - stack["at"] * direction) <= stack["reach"] + 0.001 if manner["past"] else enemy.any(func(other: Dictionary) -> bool: return _reaches(stack, other))
		if not there:
			var now: float = stack["at"] * direction
			# The enemy can also have ridden past.
			stack["at"] = (minf(now + step, goal) if goal >= now else maxf(now - step, goal)) * direction


static func _army(side: Array) -> Dictionary:
	var result := {}
	for stack: Dictionary in side:
		result[stack["key"]] = ceili(stack["health"] / stack["each"])
	return result
