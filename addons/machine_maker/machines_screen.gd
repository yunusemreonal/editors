@tool
extends "res://addons/ui_kit/tabbed_screen.gd"
## The "Machines" screen: Machines, Items, Buildings, Rooms and the production chain.

const MachinePage = preload("machine_page.gd")
const ItemPage = preload("item_page.gd")
const BuildingPage = preload("building_page.gd")
const RoomPage = preload("room_page.gd")
const ChainPage = preload("chain_page.gd")

var machine := MachinePage.new()
var item := ItemPage.new()
var building := BuildingPage.new()
var room := RoomPage.new()
var chain := ChainPage.new()


func _init() -> void:
	super()
	add_page("Machines", machine)
	add_page("Items", item)
	add_page("Buildings", building)
	add_page("Rooms", room)
	add_page("Production chain", chain)
	for page in pages:
		page.go = go


## kind: "machine", "item", "building", "room", "chain" (key: the goal), "make" (key: item the new machine makes)
func go(kind: String, key: String) -> void:
	match kind:
		"chain":
			if key:
				chain.goal = key
			show_page(chain)
		"make":
			show_page(machine)
			machine.open_maker()
			machine.maker.begin(key)
		_:
			show_page(get(kind))
			get(kind).open_thing(key)
