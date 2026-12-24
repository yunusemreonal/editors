@tool
class_name ArmorDef
extends Resource
## An armor class: infantry, cavalry, ship... Units say how strong they are against each class.
## The file name is its key. Every file in res://mechanics/army/armor/ is in the game by itself.
## Edited in the "Armor classes" tab of the Units screen.

@export var name := "New class"
@export var icon: Texture2D
## Place in the tables, from left to right.
@export var order := 0


func id() -> String:
	return resource_path.get_file().get_basename()
