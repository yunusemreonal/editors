@tool
class_name ItemDrop
extends Resource
## An item an enemy may leave behind.

## Key of the item: res://items/iron_sword.tres -> "iron_sword"
@export var item := ""
@export_range(0.0, 1.0, 0.01) var chance := 0.1
## How many of it, between these two.
@export_range(1, 100, 1, "or_greater") var least := 1
@export_range(1, 100, 1, "or_greater") var most := 1
## Drops with the same letters here: only one of them falls. Empty: it falls or not on its own.
@export var one_of := ""


## What really falls this time: [item, ...], one entry for each piece. drops: ItemDrop
static func fall(drops: Array) -> PackedStringArray:
	var result := PackedStringArray()
	var done := {}
	for drop: ItemDrop in drops:
		if drop == null or drop.one_of and done.has(drop.one_of) or randf() >= drop.chance:
			continue
		done[drop.one_of] = true
		for i in drop.least if drop.most <= drop.least else randi_range(drop.least, drop.most):
			result.append(drop.item)
	return result
