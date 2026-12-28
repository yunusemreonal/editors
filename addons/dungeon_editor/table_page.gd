@tool
extends "dungeon_page.gd"
## The page "Table": all rooms below each other, with what is in them.


## func(key of a room)
var open := Callable()


func folder() -> String:
	return DungeonRoom.FOLDER


func is_mine(file: Resource) -> bool:
	return file is DungeonRoom


func definitions_tab() -> String:
	return DungeonLists.ROOM_KINDS["file"]


func _build(into: Control) -> void:
	_table = ThingTable.new()
	_table.things = func() -> Dictionary: return DungeonRoom.all()
	_table.picked.connect(func(key: String) -> void: open.call(key))
	_table.columns = [
		{"key": "name", "title": "Name", "type": "text"},
		{"key": "kind", "title": "Kind", "type": "choice", "list": DungeonLists.ROOM_KINDS},
		{"key": "level", "title": "Level", "type": "whole"},
		{"key": "look", "title": "Look", "type": "choice", "list": DungeonLists.LOOKS},
		{"key": "closes", "title": "Doors shut", "type": "flag"},
		{"key": "size", "title": "Size", "type": "text", "fixed": true, "get": func(room: DungeonRoom) -> String: return "%d × %d" % [room.size().x, room.size().y]},
		{"key": "doors", "title": "Doors", "type": "whole", "fixed": true, "get": func(room: DungeonRoom) -> int: return room.doors.size()},
		{"key": "foes", "title": "Enemies", "type": "text", "fixed": true, "get": func(room: DungeonRoom) -> String: return foe_words(room)},
		{"key": "chests", "title": "Chests", "type": "whole", "fixed": true, "get": func(room: DungeonRoom) -> int: return room.count("chest")},
		{"key": "says", "title": "Says", "type": "text"},
		{"key": "wrong", "title": "Warnings", "type": "whole", "fixed": true, "get": func(room: DungeonRoom) -> int: return room.problems().size()},
	] as Array[Dictionary]
	into.add_child(_table)


func refresh() -> void:
	if is_visible_in_tree():
		DungeonLists.forget()
		_table.refresh()
