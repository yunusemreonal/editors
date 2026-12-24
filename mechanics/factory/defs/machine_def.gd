@tool
class_name MachineDef
extends Resource
## A machine type. Every machine in the mechanics/factory/machines/ folder shows up in the game by itself.
## Size, ports and icon are set by dragging in the Machine Maker panel of the editor.

@export var name := "New machine"
@export_multiline var about := ""
@export var icon: Texture2D
@export var color := Color("#7a6a52")
## Cells it covers (not rotated).
@export var size := Vector2i(2, 2)
## Cost to place (treasury).
@export var cost := 100
@export var recipes: Array[RecipeDef] = []
## Input ports: cell inside the machine (x, y) and outward direction (z: 0 right, 1 down, 2 left, 3 up).
## If empty, the machine takes from every conveyor flowing towards it.
@export var input_ports: Array[Vector3i] = []
## Output ports. If empty, the machine drops on every adjacent conveyor flowing away from it.
@export var output_ports: Array[Vector3i] = []


func id() -> String:
	return resource_path.get_file().get_basename()
