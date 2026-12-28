@tool
class_name ItemDef
extends MadeThing
## An item: iron, steel, musket... The file name is its key (iron.tres -> "iron").
## Item totals are kept in Game under this key.

const FOLDER := "res://mechanics/factory/items/"
const OLD_KINDS := ["raw", "part", "weapon"]

## Name shown on screen.
@export var name := "New item"
@export var icon: Texture2D
## Short description shown to the player.
@export_multiline var about := ""
## Key of its kind (Machines > Definitions > Kinds of items). Older files have a number here, which a String would not take,
## so the type is left open.
@export_storage var kind: Variant = "part":
	set(value):
		kind = OLD_KINDS[clampi(value, 0, OLD_KINDS.size() - 1)] if value is int else str(value)
