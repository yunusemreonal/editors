@tool
class_name ItemRoll
extends Resource
## A property an item may get by chance when it is found: "of the Hawk: +0.05 to +0.15 Critical Chance".

## Added to the name of the item.
@export var name := "of Power"
@export var value := "sword_damage"
## Key of ValueLists.ACTIONS.
@export_storage var action: Variant = "add":
	set(to):
		action = ValueChange.OLD_ACTIONS[to] if to is int else str(to)
@export var from := 1.0
@export var to := 2.0
## Compared with the other properties: 2 comes twice as often as 1.
@export_range(0.0, 10.0, 0.1, "or_greater") var weight := 1.0


## whole: the value is a whole number.
func make(whole: bool) -> ValueChange:
	var made := ValueChange.new()
	made.value = value
	made.action = action
	var number := randf_range(minf(from, to), maxf(from, to))
	made.amount = roundf(number) if whole and ValueLists.does(action) not in ["multiply", "divide"] else snappedf(number, 0.01)
	return made
