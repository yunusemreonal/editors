@tool
class_name BuildingDef
extends Resource
## A building raised in a province (workshop, factory, depot, lumber camp...). They differ in interior size.

@export var name := "New building"
@export_multiline var about := ""
@export var icon: Texture2D
## Can you go inside and place machines? Buildings like depots have no interior.
@export var interior := true
## Interior size in cells.
@export var grid := Vector2i(8, 6)
## How many items its own storage holds. A depot adds this to every building in the province.
@export var storage := 100
## Depot: has no items of its own; adds this much storage to every building in the province.
@export var depot := false
## Production building: makes this item by itself every day (lumber camp -> wood).
## Makes more if the province has that resource on the map. Items move by themselves to workshops and factories in the state.
@export var produces: ItemDef
@export var per_day := 3.0
## Cost to raise (treasury).
@export var cost := 200
## Most of this building allowed in one province.
@export var per_province := 1


func id() -> String:
	return resource_path.get_file().get_basename()
