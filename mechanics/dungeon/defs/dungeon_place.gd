@tool
class_name DungeonPlace
extends Resource
## A room standing somewhere in a dungeon.

## Colors of keys and locks. 0: no key, no lock.
const KEY_NAMES := ["None", "Gold", "Red", "Blue", "Green"]
const KEY_COLORS: Array[Color] = [Color.WHITE, Color("#f2c94c"), Color("#e0564b"), Color("#4f9be0"), Color("#5fbf62"), Color("#8c83a3")]
## A lock without a key: it looks like a wall until the sword breaks it.
const HIDDEN := 5
const LOCK_NAMES := ["Open", "Gold lock", "Red lock", "Blue lock", "Green lock", "Hidden: a cracked wall"]

## Key of the room: res://rooms/hall.tres -> "hall".
@export var room := ""
## Its top left cell in the dungeon.
@export var at := Vector2i.ZERO
## Quarters to the right it is turned; before that it may be flipped.
@export_range(0, 3, 1) var turns := 0
@export var flipped := false
## The key lying in this room.
@export var key := 0
## Cell of a door (of the turned room) -> the key that opens it, or HIDDEN.
@export var locks: Dictionary[Vector2i, int] = {}
