@tool
class_name DungeonLook
extends RefCounted
## How a room is drawn: the look of its dungeon (DungeonLists.LOOKS), or its own, with what the dungeon changes for itself.

var floors: Array[Texture2D] = []
## One of the other floors is on every ... cell.
var often := 9
var wall: Texture2D
var wall_front: Texture2D
var pit: Texture2D
var door: Texture2D
var bars: Texture2D
var floor_color := Color.WHITE
var wall_color := Color.WHITE
var pit_color := Color.WHITE
var door_color := Color.WHITE
var light := Color.WHITE
var shadow := Color(0, 0, 0, 0.28)
var shadow_high := 0.22
## Transparent: the one of the game.
var darkness := Color(0, 0, 0, 0)
var music: AudioStream


static func of(dungeon: DungeonDef, room: DungeonRoom = null) -> DungeonLook:
	var own := room != null and room.look != ""
	var key: String = room.look if own else dungeon.look if dungeon else "stone"
	var record := DungeonLists.whole(DungeonLists.LOOKS, key)
	var made := DungeonLook.new()
	for each: String in ["floor", "floor_2", "floor_3"]:
		if record[each]:
			made.floors.append(record[each])
	made.often = maxi(int(record["often"]), 1)
	for each: String in ["wall", "wall_front", "pit", "door", "bars", "floor_color", "wall_color", "pit_color", "door_color", "light", "darkness", "music"]:
		made.set(each, record[each])
	made.shadow = Color(0, 0, 0, record["shadow"] / 100.0)
	made.shadow_high = record["shadow_high"] / 100.0
	# A room with a look of its own does not care about the rest of the dungeon.
	if dungeon and not own:
		if dungeon.floor_picture:
			made.floors = [dungeon.floor_picture]
		for pair: Array in [["wall", dungeon.wall_picture], ["wall_front", dungeon.wall_front_picture], ["pit", dungeon.pit_picture]]:
			if pair[1]:
				made.set(pair[0], pair[1])
		made.floor_color *= dungeon.floor_color
		made.pit_color *= dungeon.floor_color
		made.wall_color *= dungeon.wall_color
	return made


## Mostly the first one, here and there another.
func floor_at(at: Vector2i) -> Texture2D:
	if floors.is_empty():
		return null
	var number := absi((at.x * 73856093) ^ (at.y * 19349663)) / 8 % often
	return floors[number if number < floors.size() else 0]
