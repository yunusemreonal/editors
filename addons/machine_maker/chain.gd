@tool
## What follows from all machines, items and buildings together: who makes what, what is missing,
## and how many machines a goal needs.

var items := {}
var machines := {}
var buildings := {}


func _init() -> void:
	items = MadeLists.things("ItemDef")
	machines = MadeLists.things("MachineDef")
	buildings = MadeLists.things("BuildingDef")


## Ways to make an item with machines: [{machine: key, recipe: number}]
func makers(item: String) -> Array[Dictionary]:
	return _with(item, "outputs")


func users(item: String) -> Array[Dictionary]:
	return _with(item, "inputs")


func _with(item: String, side: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: String in machines:
		for at in machines[key].recipes.size():
			var recipe: RecipeDef = machines[key].recipes[at]
			if recipe and recipe.get(side).keys().any(func(each: ItemDef) -> bool: return each and each.id() == item):
				result.append({"machine": key, "recipe": at})
	return result


## Buildings that make the item by themselves.
func sources(item: String) -> Array:
	return buildings.keys().filter(func(key: String) -> bool: return buildings[key].makes.keys().any(func(each: ItemDef) -> bool: return each and each.id() == item))


## Used by machines, needed by buildings, or part of a price.
func is_used(item: String) -> bool:
	if users(item):
		return true
	for key: String in buildings:
		var def: BuildingDef = buildings[key]
		if def.needs.keys().any(func(each: ItemDef) -> bool: return each and each.id() == item) or def.also_costs.has("item:" + item) or def.upkeep.has("item:" + item):
			return true
	return machines.values().any(func(def: MachineDef) -> bool: return def.also_costs.has("item:" + item) or def.running.has("item:" + item))


## Items one machine makes per day with a recipe.
static func per_day(def: MachineDef, recipe: RecipeDef, item: ItemDef) -> float:
	return recipe.average(item) * def.speed / maxf(recipe.days, 0.001)


## What a goal needs. ways: item -> number in makers(), where there is more than one way.
## {machines: {key: {count, recipe}}, flows: {item: per day}, raw: {item: per day}, missing: [item], price, running}
func plan(goal: String, amount: float, ways := {}) -> Dictionary:
	var result := {"machines": {}, "flows": {}, "raw": {}, "missing": [], "price": {}, "running": {}}
	_need(result, goal, amount, ways, [])
	for key: String in result["machines"]:
		var def: MachineDef = machines[key.get_slice("/", 0)]
		var whole := ceili(result["machines"][key]["count"] - 0.0001)
		for value: String in def.price():
			result["price"][value] = result["price"].get(value, 0.0) + def.price()[value] * whole
		for value: String in def.running:
			result["running"][value] = result["running"].get(value, 0.0) + def.running[value] * whole
	return result


func _need(result: Dictionary, item: String, amount: float, ways: Dictionary, above: Array) -> void:
	result["flows"][item] = result["flows"].get(item, 0.0) + amount
	var found := makers(item)
	# Something made out of itself would never end.
	if found.is_empty() or item in above:
		result["raw"][item] = result["raw"].get(item, 0.0) + amount
		if sources(item).is_empty() and item not in result["missing"]:
			result["missing"].append(item)
		return
	var way: Dictionary = found[clampi(ways.get(item, 0), 0, found.size() - 1)]
	var def: MachineDef = machines[way["machine"]]
	var recipe: RecipeDef = def.recipes[way["recipe"]]
	var made := per_day(def, recipe, items[item])
	if made <= 0.0:
		return
	var key := "%s/%d" % [way["machine"], way["recipe"]]
	var count := amount / made
	result["machines"].get_or_add(key, {"count": 0.0, "recipe": recipe})["count"] += count
	for input: ItemDef in recipe.inputs:
		if input:
			_need(result, input.id(), count * recipe.inputs[input] * def.speed / maxf(recipe.days, 0.001), ways, above + [item])


## How far an item is from raw materials: 0 for what no machine makes.
func depth(item: String, above := []) -> int:
	if item in above:
		return 0
	var result := 0
	for way in makers(item):
		for input: ItemDef in machines[way["machine"]].recipes[way["recipe"]].inputs:
			if input:
				result = maxi(result, depth(input.id(), above + [item]) + 1)
		result = maxi(result, 1)
	return result


## A rough value of an item: work and materials in it. Used to suggest costs.
func worth(item: String, above := []) -> float:
	var found := makers(item)
	if found.is_empty() or item in above:
		return 1.0
	var def: MachineDef = machines[found[0]["machine"]]
	var recipe: RecipeDef = def.recipes[found[0]["recipe"]]
	return worth_of(recipe, items[item], func(input: ItemDef) -> float: return worth(input.id(), above + [item]))


static func worth_of(recipe: RecipeDef, item: ItemDef, input_worth: Callable) -> float:
	var total := recipe.days
	for input: ItemDef in recipe.inputs:
		if input:
			total += recipe.inputs[input] * input_worth.call(input)
	return total / maxf(recipe.average(item), 0.01)


## Cost of a new machine, so that it costs about as much for its output as the others do.
func fair_cost(def: MachineDef) -> int:
	var others: Array[float] = []
	for key: String in machines:
		var other: MachineDef = machines[key]
		if other != def and other.cost > 0 and output_worth(other) > 0.0:
			others.append(other.cost / output_worth(other))
	others.sort()
	var rate := others[others.size() / 2] if others else 30.0
	return maxi(roundi(rate * output_worth(def) / 5.0) * 5, 5)


## Value of what the best recipe of a machine makes per day.
func output_worth(def: MachineDef) -> float:
	var best := 0.0
	for recipe in def.recipes:
		if recipe == null:
			continue
		var total := 0.0
		for item: ItemDef in recipe.outputs:
			if item:
				total += per_day(def, recipe, item) * worth_of(recipe, item, func(input: ItemDef) -> float: return worth(input.id()))
		best = maxf(best, total)
	return best


# --- Problems -----------------------------------------------------------------


func item_problems(def: ItemDef) -> PackedStringArray:
	var result := PackedStringArray()
	if not MadeLists.has(FactoryLists.ITEM_KINDS, def.kind):
		result.append("Its kind \"%s\" does not exist any more." % def.kind)
	if makers(def.id()).is_empty() and sources(def.id()).is_empty():
		result.append("Nobody makes it: no recipe and no building.")
	if def.icon == null:
		result.append("It has no picture.")
	return result


func machine_problems(def: MachineDef) -> PackedStringArray:
	var result := PackedStringArray()
	if def.group and not MadeLists.has(FactoryLists.MACHINE_GROUPS, def.group):
		result.append("Its group \"%s\" does not exist any more." % def.group)
	if def.recipes.is_empty():
		result.append("It has no recipe, so it does nothing.")
	for recipe in def.recipes:
		if recipe == null:
			continue
		if recipe.outputs.is_empty():
			result.append("\"%s\" makes nothing." % recipe.name)
		for side: Dictionary in [recipe.inputs, recipe.outputs]:
			if side.keys().any(func(item: ItemDef) -> bool: return item == null):
				result.append("\"%s\" has an item that was deleted." % recipe.name)
		for item: ItemDef in recipe.inputs:
			if item and makers(item.id()).is_empty() and sources(item.id()).is_empty():
				result.append("\"%s\" needs %s, but nobody makes it." % [recipe.name, item.name])
			if item and recipe.outputs.has(item):
				result.append("\"%s\" makes %s out of itself." % [recipe.name, item.name])
	if def.input_ports.is_empty() != def.output_ports.is_empty():
		var takes := def.recipes.any(func(recipe: RecipeDef) -> bool: return recipe and not recipe.inputs.is_empty())
		if def.output_ports.is_empty():
			result.append("It has inputs but no output port: nothing can leave it.")
		elif takes:
			result.append("It has outputs but no input port: nothing can get in.")
	return result


func building_problems(def: BuildingDef) -> PackedStringArray:
	var result := PackedStringArray()
	if def.group and not MadeLists.has(FactoryLists.BUILDING_GROUPS, def.group):
		result.append("Its group \"%s\" does not exist any more." % def.group)
	if not def.interior and def.makes.is_empty() and def.adds_storage <= 0:
		result.append("It does nothing: no interior, makes nothing and adds no storage.")
	if def.makes and def.storage <= 0:
		result.append("It has no storage, so what it makes is lost.")
	for item: ItemDef in def.needs:
		if item and makers(item.id()).is_empty() and sources(item.id()).is_empty():
			result.append("It needs %s, but nobody makes it." % item.name)
	if def.needs and def.makes.is_empty():
		result.append("It needs items but makes nothing.")
	for group: String in def.groups_inside:
		if not MadeLists.has(FactoryLists.MACHINE_GROUPS, group):
			result.append("A group that fits inside does not exist any more: %s" % group)
	return result
