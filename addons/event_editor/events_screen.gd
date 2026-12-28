@tool
extends "res://addons/ui_kit/tabbed_screen.gd"
## The "Events" screen: the events, a map of how they lead to each other, a calendar, and a maker for new ones.

const EventPage = preload("event_page.gd")
const MapPage = preload("map_page.gd")
const CalendarPage = preload("calendar_page.gd")
const MakerPage = preload("maker_page.gd")

var event := EventPage.new()
var map := MapPage.new()
var calendar := CalendarPage.new()
var maker := MakerPage.new()


func _init() -> void:
	super()
	add_page("Events", event)
	add_page("Story map", map)
	add_page("Calendar", calendar)
	add_page("New event", maker)
	event.open_maker = func() -> void: show_page(maker)
	for page: Screen in [map, calendar, maker]:
		page.open = open


## Shows an event in its form.
func open(key: String) -> void:
	show_page(event)
	event.open_thing(key)
