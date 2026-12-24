@tool
class_name TechDef
extends Resource
## A technology. The file name is its key (steam_engine.tres -> "steam_engine").
## Every file in res://mechanics/research/techs/ is in the tree by itself. Edited in the Tech screen of the editor.

@export var name := "New technology"
@export_multiline var about := ""
@export var icon: Texture2D
## Days of research at normal speed (Game.research_speed = 1).
@export_range(1, 1000, 1, "or_greater") var days := 20
## Paid from the treasury when its research begins.
@export_range(0, 100000, 1, "or_greater") var cost := 100
## Keys of the technologies that must be known first.
@export var needs: Array[String] = []
## What becomes available: "machine:...", "building:...", "unit:...". Something no technology unlocks is available from the start.
@export var unlocks: Array[String] = []
## Values that change when it is known.
@export var effects: Array[EventEffect] = []
## Place in the tree: column, row.
@export var cell := Vector2i.ZERO


func id() -> String:
	return resource_path.get_file().get_basename()
