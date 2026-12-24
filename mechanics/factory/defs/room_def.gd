@tool
class_name RoomDef
extends Resource
## Room: a ready-made template. Once placed in a building its benches, gates and conveyors become separate parts
## and work on their own. Built-in rooms are in mechanics/factory/rooms/, the ones saved by the player
## are in user://rooms/.

## For old files; no longer used.
enum Mode { MACHINE, LAYOUT }

@export var name := "New room"
@export_multiline var about := ""
@export var icon: Texture2D
@export var color := Color("#6b5a44")
@export var mode := Mode.LAYOUT
## Area the room covers.
@export var size := Vector2i(4, 3)
## Parts inside: {"type": machine or gate key, "pos": Vector2i, "rot": 0..3,
## "recipe": selected recipe (-1 none), "item": item pulled by the supply gate}
@export var benches: Array[Dictionary] = []
## Conveyors: x, y and direction (z: 0 right, 1 down, 2 left, 3 up).
@export var belts: Array[Vector3i] = []


func id() -> String:
	return resource_path.get_file().get_basename()
