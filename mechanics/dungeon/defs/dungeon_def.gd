@tool
class_name DungeonDef
extends Resource
## One dungeon: rooms placed by hand, or the rules for putting them together anew in every game.
## The file name is its key: res://dungeons/cellar.tres -> "cellar". Edited in the Dungeon screen.

const FOLDER := "res://dungeons/"

enum Mode { BY_HAND, RANDOM }

@export var name := "New dungeon"
@export var mode := Mode.BY_HAND
## Where the stairs lead; empty: this is the last one.
@export var next := ""

## DungeonPlace; only for a dungeon made by hand.
@export var places: Array[Resource] = []

@export_group("Random")
## Room -> how often it is picked: 2 is twice as often as 1.
@export var pool: Dictionary[String, float] = {}
## Number of ordinary rooms.
@export var rooms_from := 6
@export var rooms_to := 9
@export var treasure_rooms := 1
## The last room is locked; its key lies in another room.
@export var last_room_locked := true
## The way into a treasure room looks like a wall.
@export var treasure_hidden := false
## The same room can also stand turned or flipped.
@export var rooms_turn := true

@export_group("Look")
@export var floor_color := Color.WHITE
@export var wall_color := Color.WHITE
## Pictures of the cells; empty: the ones of the kit.
@export var floor_picture: Texture2D
@export var wall_picture: Texture2D
@export var wall_front_picture: Texture2D
@export var pit_picture: Texture2D


func id() -> String:
	return resource_path.get_file().get_basename()


static func read(key: String) -> DungeonDef:
	var path := FOLDER + key + ".tres"
	return load(path) as DungeonDef if key and ResourceLoader.exists(path) else null


## The rooms and where they stand. A random dungeon is the same again with the same number.
func make(number := 0, shelf: RoomShelf = null) -> Array[DungeonPlace]:
	if mode == Mode.RANDOM:
		return DungeonMaker.make(self, number, shelf)
	var result: Array[DungeonPlace] = []
	for place: DungeonPlace in places:
		if place:
			result.append(place)
	return result
