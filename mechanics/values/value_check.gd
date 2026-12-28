@tool
class_name ValueCheck
extends Resource
## A condition on a value of the game: "money: at least 50", "has_hammer: yes".

const OLD_COMPARES := ["at_least", "at_most", "equal", "not_equal"]

## A variable of res://game/values.gd ("money"), or something else conditions can look at: "item:flower", "seen:tom_first",
## "now:season", "level:mira"... (ValueLists.PLACES)
@export var value := ""
## Key of ValueLists.COMPARES.
@export_storage var compare: Variant = "at_least":
	set(to):
		compare = OLD_COMPARES[to] if to is int else str(to)
## For numbers. For yes / no: 1 or 0.
@export var amount := 1.0
## The second amount, for "between".
@export var most := 0.0
## For values that are a text.
@export var text := ""
## Compared with this value instead of the amount.
@export var than := ""
## It is enough if this one or the one before it holds.
@export var either := false


func how() -> String:
	return MadeLists.value(ValueLists.COMPARES, compare, "how")


## Is it the opposite: "is not"?
func is_not() -> bool:
	return how() == "other"


## read: key -> value now; only needed to compare with another value.
func holds(now: Variant, read := Callable()) -> bool:
	if now is String or now is StringName:
		return (str(now) == text) != is_not()
	if now is Array:
		return now.has(text) != is_not()
	if now is bool:
		return now == (amount != 0.0)
	var number := float(now) if now is int or now is float else 0.0
	var other := amount
	if than and read.is_valid():
		var its: Variant = read.call(than)
		other = float(its) if its is int or its is float else 0.0
	match how():
		"most":
			return number <= other
		"equal":
			return is_equal_approx(number, other)
		"other":
			return not is_equal_approx(number, other)
		"more":
			return number > other
		"less":
			return number < other
		"between":
			return number >= other and number <= most
		"every":
			return other != 0.0 and is_zero_approx(fposmod(number + 0.00001, other) - 0.00001)
	return number >= other


## Do all of them hold? One marked "or" counts together with the one before it. read: key -> value now.
static func all_hold(checks: Array, read: Callable) -> bool:
	return closed(checks, read).is_empty()


## The conditions that do not hold.
static func closed(checks: Array, read: Callable) -> Array:
	var result := []
	var group := []
	var open := false
	for check: ValueCheck in checks:
		if check == null:
			continue
		if not check.either and group:
			if not open:
				result.append_array(group)
			group = []
			open = false
		group.append(check)
		open = open or check.holds(read.call(check.value), read)
	if group and not open:
		result.append_array(group)
	return result
