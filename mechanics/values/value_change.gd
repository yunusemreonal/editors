@tool
class_name ValueChange
extends Resource
## Changes a value of the game: "money: add -50", "has_hammer: set to no".

enum Action { ADD, MULTIPLY, SET }

## A variable of res://game/values.gd ("money").
@export var value := ""
@export var action := Action.ADD
## For numbers. For yes / no: 1 or 0.
@export var amount := 1.0
## For values that are a text.
@export var text := ""


## The value after the change.
func applied(now: Variant) -> Variant:
	if now is String or now is StringName:
		return text
	if now is bool:
		return amount != 0.0
	var number := float(now) if now is int or now is float else 0.0
	match action:
		Action.ADD:
			number += amount
		Action.MULTIPLY:
			number *= amount
		_:
			number = amount
	if now is int:
		return roundi(number)
	return number
