@tool
class_name EventEffect
extends Resource
## One result of a choice: a value changes, for good or for some days.

enum Action { ADD, MULTIPLY, SET }

## A variable in res://game/values.gd ("money"), or an item ("item:wood": from / to the storages).
@export var value := "money"
@export var action := Action.ADD
@export var amount := 0.0
## 0: for good. Otherwise it is undone after this many days.
@export_range(0, 365, 1, "or_greater") var days := 0
