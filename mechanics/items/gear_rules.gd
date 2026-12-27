@tool
class_name GearRules
## How items change the numbers of the player. The game and the editor both use these rules.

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
	for key: String in plain:
		result[key] = value(key, plain[key], items)
	return result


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
