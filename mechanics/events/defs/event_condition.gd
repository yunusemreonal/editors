@tool
class_name EventCondition
extends Resource
## Something that must be true.

enum Compare { AT_LEAST, AT_MOST, EQUAL, OTHER }
const NAMES := ["at least", "at most", "exactly", "not"]

## A variable ("money"), "days_passed", or a thing of a group: "item:wood", "building:factory", "tech:schools"
## (Events > Definitions > What events can reach).
@export var value := "money"
@export var compare := Compare.AT_LEAST
@export var amount := 0.0


func holds(now: float) -> bool:
	match compare:
		Compare.AT_LEAST:
			return now >= amount
		Compare.AT_MOST:
			return now <= amount
		Compare.OTHER:
			return not is_equal_approx(now, amount)
	return is_equal_approx(now, amount)
