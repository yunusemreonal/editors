@tool
extends "res://addons/ui_kit/tabbed_screen.gd"
## The "Units" screen: units, battles to try them in, armor classes, and a page that makes units.

const UnitPage = preload("unit_page.gd")
const BattlePage = preload("battle_page.gd")
const ArmorPage = preload("armor_page.gd")
const MakerPage = preload("maker_page.gd")

var units := UnitPage.new()
var battles := BattlePage.new()
var armors := ArmorPage.new()
var maker := MakerPage.new()


func _init() -> void:
	super()
	add_page("Units", units)
	add_page("Battles", battles)
	add_page("Armor classes", armors)
	add_page("Unit Maker", maker)
	units.open_maker = show_page.bind(maker)
	battles.open = open
	maker.open = open


## Shows a unit in its form.
func open(key: String) -> void:
	show_page(units)
	units.open_thing(key)
