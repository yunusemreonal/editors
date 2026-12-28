@tool
extends "res://addons/ui_kit/tabbed_screen.gd"
## The "Characters" screen: the characters, who is where on a day, items, and a page that makes characters.

const CharacterPage = preload("character_page.gd")
const OverviewPage = preload("overview_page.gd")
const ItemPage = preload("item_page.gd")
const MakerPage = preload("maker_page.gd")

var characters := CharacterPage.new()
var overview := OverviewPage.new()
var items := ItemPage.new()
var maker := MakerPage.new()


func _init() -> void:
	super()
	add_page("Characters", characters)
	add_page("Who is where", overview)
	add_page("Items", items)
	add_page("Character Maker", maker)
	characters.open_maker = show_page.bind(maker)
	overview.open = open.bind("Day")
	maker.open = open


## Shows a character in its form, or in another of its tabs.
func open(key: String, tab := "Edit") -> void:
	show_page(characters)
	characters.open_thing(key)
	characters.show_tab(tab)
