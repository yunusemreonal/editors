@tool
class_name ValueCheck
extends Resource
## A condition on a value of the game: "money: at least 50", "has_hammer: yes".

enum Compare { AT_LEAST, AT_MOST, EQUAL, NOT_EQUAL }

## A variable of res://game/values.gd ("money"), or "seen:tom_first" (that conversation has been had).
@export var value := ""
@export var compare := Compare.AT_LEAST
## For numbers. For yes / no: 1 or 0.
@export var amount := 1.0
## For values that are a text.
@export var text := ""


func holds(now: Variant) -> bool:
	if now is String or now is StringName:
		return (str(now) == text) != (compare == Compare.NOT_EQUAL)
	if now is bool:
		return now == (amount != 0.0)
	var number := float(now) if now is int or now is float else 0.0
	match compare:
		Compare.AT_LEAST:
			return number >= amount
		Compare.AT_MOST:
			return number <= amount
		Compare.NOT_EQUAL:
			return not is_equal_approx(number, amount)
	return is_equal_approx(number, amount)


## Do all of them hold? read: key -> value now.
static func all_hold(checks: Array, read: Callable) -> bool:
	return checks.all(func(check: ValueCheck) -> bool: return check == null or check.holds(read.call(check.value)))
