@tool
class_name DungeonPlace
extends MadeThing
## A room standing somewhere in a dungeon.

## Files of the first version kept numbers.
const OLD_LOCKS := ["", "gold", "red", "blue", "green", "hidden"]

## Key of the room: res://rooms/hall.tres -> "hall".
@export var room := ""
## Its top left cell in the dungeon.
@export var at := Vector2i.ZERO
## Quarters to the right it is turned; before that it may be flipped.
@export_range(0, 3, 1) var turns := 0
@export var flipped := false
## The key lying in this room, from DungeonLists.LOCKS; "": none.
@export_storage var key: Variant = "":
	set(to):
		key = _name(to)
## Cell of a door (of the turned room) -> its lock, from DungeonLists.LOCKS.
@export_storage var locks: Dictionary = {}:
	set(to):
		locks = {}
		for door: Vector2i in to:
			if _name(to[door]):
				locks[door] = _name(to[door])


static func _name(from: Variant) -> String:
	return OLD_LOCKS[clampi(from, 0, OLD_LOCKS.size() - 1)] if from is int else str(from)
