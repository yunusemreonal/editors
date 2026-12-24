@tool
class_name EventCondition
extends Resource
## The event only comes if this is true.

enum Compare { AT_LEAST, AT_MOST, EQUAL }

## A variable ("money"), an item ("item:wood"), number of a building ("building:factory") or "days_passed".
@export var value := "money"
@export var compare := Compare.AT_LEAST
@export var amount := 0.0


func holds(now: float) -> bool:
	match compare:
		Compare.AT_LEAST:
			return now >= amount
		Compare.AT_MOST:
			return now <= amount
	return is_equal_approx(now, amount)
