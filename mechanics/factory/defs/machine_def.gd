@tool
class_name MachineDef
extends MadeThing
## A machine type. Every machine in the mechanics/factory/machines/ folder shows up in the game by itself.
## Edited in the Machines screen of the editor.

const FOLDER := "res://mechanics/factory/machines/"

@export var name := "New machine"
@export_multiline var about := ""
@export var icon: Texture2D
@export var color := Color("#7a6a52")
## Key of its group (Machines > Definitions > Groups of machines); empty for none.
@export var group := ""
## Cells it covers (not rotated).
@export var size := Vector2i(2, 2)
## Cost to place (treasury).
@export var cost := 100
## What it costs besides the treasury: "iron" (a value of game/values.gd) or "item:lumber" -> how many.
@export var also_costs: Dictionary[String, float] = {}
@export var recipes: Array[RecipeDef] = []
## 2 = twice as fast as the days written in its recipes.
@export_range(0.1, 10.0, 0.05, "or_greater") var speed := 1.0
## Used up every day it works, written like also_costs. Items come from the storage of the building.
@export var running: Dictionary[String, float] = {}
## Most of this machine in one building; 0 for no limit.
@export var limit := 0
## How many times its inputs it can hold; 0: Game.input_stock.
@export var holds_in := 0
## Items on its output shelf; 0: Game.output_stock.
@export var holds_out := 0
## Input ports: cell inside the machine (x, y) and outward direction (z: 0 right, 1 down, 2 left, 3 up).
## If empty, the machine takes from every conveyor flowing towards it.
@export var input_ports: Array[Vector3i] = []
## Output ports. If empty, the machine drops on every adjacent conveyor flowing away from it.
@export var output_ports: Array[Vector3i] = []


## What placing one costs: {"money": 100, "item:lumber": 4}
func price() -> Dictionary:
	return whole_price(cost, also_costs)


static func whole_price(money: float, more: Dictionary) -> Dictionary:
	var result := {}
	if money > 0:
		result["money"] = money
	for value: String in more:
		if more[value] > 0.0:
			result[value] = result.get(value, 0.0) + more[value]
	return result
