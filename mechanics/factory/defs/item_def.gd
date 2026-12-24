@tool
class_name ItemDef
extends Resource
## An item: iron, steel, musket... The file name is its key (iron.tres -> "iron").
## Item totals are kept in Game under this key.

enum Kind { RAW, PART, WEAPON }

## Name shown on screen.
@export var name := "New item"
@export var icon: Texture2D
## Short description shown to the player.
@export_multiline var about := ""
## Raw: comes from the supply gate. Part: stays in the factory. Weapon: goes to the arsenal.
@export var kind := Kind.PART


## Key taken from the file name.
func id() -> String:
	return resource_path.get_file().get_basename()
