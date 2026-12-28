@tool
extends "res://addons/ui_kit/tabbed_screen.gd"
## The "Dungeon" screen: rooms, a page that makes rooms, dungeons, a page that makes whole floors, and a table.

const RoomScreen = preload("room_screen.gd")
const MakerPage = preload("maker_page.gd")
const DungeonScreen = preload("dungeon_screen.gd")
const ChainPage = preload("chain_page.gd")
const TablePage = preload("table_page.gd")

var rooms := RoomScreen.new()
var maker := MakerPage.new()
var dungeons := DungeonScreen.new()
var chain := ChainPage.new()
var table := TablePage.new()


func _init() -> void:
	super()
	add_page("Rooms", rooms)
	add_page("Room Maker", maker)
	add_page("Dungeons", dungeons)
	add_page("Dungeon Maker", chain)
	add_page("Table", table)
	rooms.open_maker = _on_maker
	maker.open = open_room
	maker.take = _on_taken
	dungeons.room_wanted.connect(open_room)
	chain.open = open_dungeon
	table.open = open_room


func open_room(key: String) -> void:
	show_page(rooms)
	rooms.select(key)


func open_dungeon(key: String) -> void:
	show_page(dungeons)
	dungeons.select(key)


## key: this room is filled; "": new ones.
func _on_maker(key: String) -> void:
	maker.base = key
	show_page(maker)


## The filled copy goes into the room; Undo there takes it back.
func _on_taken(key: String, filled: DungeonRoom) -> void:
	show_page(rooms)
	if rooms.def == null or rooms.def.id() != key:
		rooms.select(key)
	rooms.take_filled(filled)
