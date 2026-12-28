@tool
extends "res://addons/ui_kit/tabbed_screen.gd"
## The "Items" screen: items with their makers, effects, sets, and the page that draws shapes for weapons.

const ItemScreen = preload("item_screen.gd")
const EffectScreen = preload("effect_screen.gd")
const SetScreen = preload("set_screen.gd")
const ShapesScreen = preload("shapes_screen.gd")
const ItemSource = preload("item_source.gd")

var items := ItemScreen.new()
var effects := EffectScreen.new()
var sets := SetScreen.new()
var shapes := ShapesScreen.new()


func _init() -> void:
	super()
	add_page("Items", items)
	add_page("Effects", effects)
	add_page("Sets", sets)
	add_page("Weapon Shapes", shapes)
	items.shape_wanted.connect(open_shape)
	ItemSource.open_shape = open_shape


func open_shape(part: String) -> void:
	if part:
		shapes.part = part
	show_page(shapes)
	if Engine.is_editor_hint():
		EditorInterface.set_main_screen_editor("Items")
