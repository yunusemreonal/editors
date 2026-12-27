@tool
class_name GearRules
## How items change the numbers of the player. The game and the editor both use these rules.

## Stands where the key of an item would be, for what a set gives.
const SET := "(set)"
## Of these, less is better for the player.
const LESS_IS_BETTER := ["sword_time", "sword_rest", "dodge_rest", "spike_damage", "spikes_up", "arrow_damage", "arrow_speed"]


## A value as it is with these items. First "set to", then "add", then "multiply by", in whichever order they are worn.
static func value(key: String, plain: Variant, items: Array) -> Variant:
	var found: Array[ValueChange] = []
	for item: GearItem in items:
		if item:
			for change in item.changes:
				if change and change.value == key:
					found.append(change)
	if found.is_empty():
		return plain
	if not (plain is int or plain is float):
		var other: Variant = plain
		for change in found:
			other = change.applied(other)
		return other
	var number := float(plain)
	for action: ValueChange.Action in [ValueChange.Action.SET, ValueChange.Action.ADD, ValueChange.Action.MULTIPLY]:
		for change in found:
			if change.action == action:
				number = change.applied(number)
	if plain is int:
		return roundi(number)
	return number


## All values with these items: name -> value.
static func numbers(plain: Dictionary, items: Array) -> Dictionary:
	var result := plain.duplicate()
	var all := with_sets(items)
	for key: String in plain:
		result[key] = value(key, plain[key], all)
	result["kit"] = kit(all)
	return result


## The items and what their sets give. Set bonuses look like further items here.
static func with_sets(items: Array) -> Array:
	var worn := {}
	for item: GearItem in items:
		if item and item.set_key:
			if item.made_from == SET:
				return items
			if not worn.has(item.set_key):
				worn[item.set_key] = {}
			worn[item.set_key][item.id()] = true
	var result := items.duplicate()
	for key: String in worn:
		var whole := ItemSet.read(key)
		if whole == null:
			continue
		for step: SetStep in whole.steps:
			if step and worn[key].size() >= step.pieces:
				var bonus := GearItem.new()
				bonus.name = whole.name
				bonus.set_key = key
				bonus.made_from = SET
				bonus.changes = step.changes
				bonus.powers = step.powers
				result.append(bonus)
	return result


## Moves, powers and protection of everything that is worn.
static func kit(items: Array) -> GearKit:
	var result := GearKit.new()
	for item: GearItem in with_sets(items):
		if item == null:
			continue
		for power: FightPower in item.powers:
			if power and power.when != FightPower.When.USED:
				result.powers.append(power)
		for kind: String in item.resists:
			# Two halves are three quarters, never everything.
			result.resists[kind] = 1.0 - (1.0 - result.resists.get(kind, 0.0)) * (1.0 - item.resists[kind])
		for effect in item.immune:
			if not result.immune.has(effect):
				result.immune.append(effect)
		if item.damage_kind:
			result.damage_kind = item.damage_kind
		if item.held:
			result.held = item.held
		if item.moves or item.charged:
			result.moves.assign(item.moves.filter(func(one: Resource) -> bool: return one is WeaponMove))
			result.charged = item.charged
			result.charge_time = item.charge_time
			result.combo_time = item.combo_time
	return result


## The numbers of a weapon over one round of all its moves: damage of a round, seconds, damage in a second.
static func round_of(with: Dictionary) -> Dictionary:
	var brain := HeroBrain.new(func(key: String) -> Variant: return with.get(key, HeroBrain.USUAL.get(key, 1)))
	var moves: Array = brain.kit.moves if brain.kit.moves else [brain.move]
	var times := 1.0 + clampf(with.get("critical_chance", 0.0), 0.0, 1.0) * (maxf(with.get("critical_times", 1.0), 1.0) - 1.0)
	var done := 0.0
	var seconds := 0.0
	for move: WeaponMove in moves:
		done += float(with.get("sword_damage", 0)) * move.damage * times * (move.shots if move.kind == WeaponMove.Kind.SHOT else 1)
		seconds += move.ready + brain.swing_time(move) + brain.rest_time(move)
	return {"damage": done, "seconds": seconds, "per_second": done / maxf(seconds, 0.02), "hits": moves.size()}


## Is this value of the game a whole number?
static func is_whole(key: String) -> bool:
	return ValueList.find(key, ValueList.list()).get("start", 0.0) is int


## Damage of a hit on average, with the critical ones.
static func damage(with: Dictionary) -> float:
	return float(with.get("sword_damage", 0)) * (1.0 + clampf(with.get("critical_chance", 0.0), 0.0, 1.0) * (maxf(with.get("critical_times", 1.0), 1.0) - 1.0))


static func hits_per_second(with: Dictionary) -> float:
	return 1.0 / maxf(float(with.get("sword_time", 0.1)) + float(with.get("sword_rest", 0.1)), 0.02)


## What is left of a hit after the armor; it always does at least 1.
static func after_armor(hit: int, armor: float) -> int:
	return maxi(hit - roundi(armor), 1) if hit > 0 else 0


## 1: better for the player, -1: worse, 0: the same.
static func better(key: String, before: float, after: float) -> int:
	if is_equal_approx(before, after):
		return 0
	return (1 if after > before else -1) * (-1 if LESS_IS_BETTER.has(key) else 1)
