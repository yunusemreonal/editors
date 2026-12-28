@tool
class_name UnitTerrain
extends Resource
## What is different about a unit on one terrain. -1 or empty: as usual.

enum Enter { AS_USUAL, YES, NO }

## As usual: land units go everywhere on land, ships everywhere on water.
@export var enter := Enter.AS_USUAL
@export var hit_points := -1.0
## Another armor class there: a cannon on a boat is a ship.
@export var armor := ""
## km/h
@export var speed := -1.0
## km
@export var attack_range := -1.0
## Percent added to its strength: 50 = half as much again, -25 = a quarter less.
@export var strength := 0.0


func is_usual() -> bool:
	return enter == Enter.AS_USUAL and hit_points < 0.0 and armor == "" and speed < 0.0 and attack_range < 0.0 and strength == 0.0
