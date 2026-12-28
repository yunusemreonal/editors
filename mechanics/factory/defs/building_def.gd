@tool
class_name BuildingDef
extends MadeThing
## A building raised in a province (workshop, factory, depot, lumber camp...). It can have an interior, make items
## by itself and add storage to the province, in any combination.

const FOLDER := "res://mechanics/factory/buildings/"

@export var name := "New building"
@export_multiline var about := ""
@export var icon: Texture2D
## Key of its group (Machines > Definitions > Groups of buildings); empty for none.
@export var group := ""
## Can you go inside and place machines?
@export var interior := true
## Interior size in cells.
@export var grid := Vector2i(8, 6)
## Only machines of these groups fit inside; empty: all.
@export var groups_inside: Array[String] = []
## How many items its own storage holds.
@export var storage := 100
## Storage it adds to every building in the province.
@export var adds_storage := 0
## Made by itself every day: item -> how many. More if the province has that resource on the map.
## Items move by themselves to workshops and factories in the state.
@export var makes: Dictionary[ItemDef, float] = {}
## Needed every day to make them: item -> how many, from the storages in the state.
@export var needs: Dictionary[ItemDef, float] = {}
## Can only stand where the map has one of the resources it makes.
@export var only_on_resource := false
## Cost to raise (treasury).
@export var cost := 200
## What it costs besides the treasury: "iron" (a value of game/values.gd) or "item:lumber" -> how many.
@export var also_costs: Dictionary[String, float] = {}
## Paid every day, written like also_costs. It does not work on days when this cannot be paid.
@export var upkeep: Dictionary[String, float] = {}
## Most of this building allowed in one province.
@export var per_province := 1
## Most of it in the whole country; 0 for no limit.
@export var per_country := 0

# Older files: one product, and depots whose storage was the storage they add.
@export_storage var produces: ItemDef:
	set(value):
		if value:
			_product = value
			makes[value] = 3.0
@export_storage var per_day := 0.0:
	set(value):
		if _product and value > 0.0:
			makes[_product] = value
@export_storage var depot := false:
	set(value):
		if value:
			adds_storage = storage
			storage = 0
var _product: ItemDef


func price() -> Dictionary:
	return MachineDef.whole_price(cost, also_costs)
