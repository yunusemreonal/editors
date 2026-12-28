@tool
class_name ValueChange
extends Resource
## Changes a value of the game: "money: add -50", "has_hammer: set to no".

const OLD_ACTIONS := ["add", "multiply", "set"]

## A variable of res://game/values.gd ("money"), or "item:flower".
@export var value := ""
## Key of ValueLists.ACTIONS.
@export_storage var action: Variant = "add":
	set(to):
		action = OLD_ACTIONS[to] if to is int else str(to)
## For numbers. For yes / no: 1 or 0, -1 turns it around.
@export var amount := 1.0
## The second amount, for "by chance".
@export var most := 0.0
## For values that are a text.
@export var text := ""
## This value is used instead of the amount.
@export var from := ""
## Happens only this often.
@export_range(0.0, 100.0, 1.0) var chance := 100.0


func how() -> String:
	return MadeLists.value(ValueLists.ACTIONS, action, "how")


## The value after the change. read: key -> value now; only needed to use another value as the amount.
func applied(now: Variant, read := Callable()) -> Variant:
	if chance < 100.0 and randf() * 100.0 >= chance:
		return now
	if now is String or now is StringName:
		return text
	if now is bool:
		return not now if amount < 0.0 and how() == "set" else amount != 0.0
	var number := float(now) if now is int or now is float else 0.0
	var by := amount
	if from and read.is_valid():
		var its: Variant = read.call(from)
		by = float(its) if its is int or its is float else 0.0
	match how():
		"add":
			number += by
		"take":
			number -= by
		"multiply":
			number *= by
		"divide":
			number = number / by if by else number
		"raise":
			number = maxf(number, by)
		"lower":
			number = minf(number, by)
		"chance":
			number += randf_range(by, most) if not now is int else float(randi_range(roundi(minf(by, most)), roundi(maxf(by, most))))
		_:
			number = by
	if now is int:
		return roundi(number)
	return number
