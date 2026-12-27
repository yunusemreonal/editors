@tool
class_name SetStep
extends Resource
## What a set gives once enough of its pieces are worn.

@export_range(1, 12, 1, "or_greater") var pieces := 2
@export var changes: Array[ValueChange] = []
## FightPower
@export var powers: Array[Resource] = []
