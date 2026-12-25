@tool
class_name RoomShelf
extends RefCounted
## Hands out rooms the way they stand in a dungeon, turned or flipped, and remembers what it has made.

var _rooms := {}
var _cells := {}
var _ways := {}


## For rooms without a file.
func put(key: String, room: DungeonRoom) -> void:
	_rooms[[key, 0, false]] = room


## null if the file is gone.
func of(place: DungeonPlace) -> DungeonRoom:
	return turned(place.room, place.turns, place.flipped)


func turned(key: String, turns: int, flipped: bool) -> DungeonRoom:
	var id := [key, turns, flipped]
	if not _rooms.has(id):
		var room := DungeonRoom.read(key) if turns == 0 and not flipped else turned(key, 0, false)
		if room and (turns or flipped):
			room = room.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
			if flipped:
				room.flip()
			for i in turns:
				room.turn()
		_rooms[id] = room
	return _rooms[id]


func cells(room: DungeonRoom) -> Array[Vector2i]:
	if not _cells.has(room):
		_cells[room] = room.cells()
	return _cells[room]


## Door -> the way it leads out, only those that can be used.
func ways(room: DungeonRoom) -> Dictionary:
	if not _ways.has(room):
		var found := {}
		for door in room.doors:
			if room.door_way(door):
				found[door] = room.door_way(door)
		_ways[room] = found
	return _ways[room]
