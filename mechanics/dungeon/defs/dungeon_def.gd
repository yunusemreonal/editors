@tool
class_name DungeonDef
extends MadeThing
## One dungeon: rooms placed by hand, or the rules for putting them together anew in every game.
## The file name is its key: res://dungeons/cellar.tres -> "cellar". Edited in the Dungeon screen.

const FOLDER := "res://dungeons/"

enum Mode { BY_HAND, RANDOM }

@export var name := "New dungeon"
@export var mode := Mode.BY_HAND
## Where the stairs lead; empty: this is the last one.
@export var next := ""
## Written when it begins, instead of its name.
@export var says := ""
## Changes when the player leaves it by the stairs.
@export var gives: Array[ValueChange] = []

## DungeonPlace; only for a dungeon made by hand.
@export var places: Array[Resource] = []

@export_group("Random")
## Room -> how often it is picked: 2 is twice as often as 1.
@export var pool: Dictionary[String, float] = {}
## DungeonStep: what it is put together from. Empty: the usual ones, made of the numbers below.
@export var steps: Array[Resource] = []
## The same room can also stand turned or flipped.
@export var rooms_turn := true
## The same room stands there at most this often; 0: does not matter.
@export var same_room_most := 0
## Rooms with a higher level are more likely far from the start.
@export var harder_later := false
## Files of the first version have these instead of steps.
@export_storage var rooms_from := 6
@export_storage var rooms_to := 9
@export_storage var treasure_rooms := 1
@export_storage var last_room_locked := true
@export_storage var treasure_hidden := false

@export_group("Look")
## Key of DungeonLists.LOOKS.
@export var look := "stone"
@export var floor_color := Color.WHITE
@export var wall_color := Color.WHITE
## Pictures of the cells; empty: the ones of the look.
@export var floor_picture: Texture2D
@export var wall_picture: Texture2D
@export var wall_front_picture: Texture2D
@export var pit_picture: Texture2D


static func read(key: String) -> DungeonDef:
	return MadeLists.thing_at(FOLDER + key + ".tres") as DungeonDef if key else null


## The rooms and where they stand. A random dungeon is the same again with the same number.
func make(number := 0, shelf: RoomShelf = null) -> Array[DungeonPlace]:
	if mode == Mode.RANDOM:
		return DungeonMaker.make(self, number, shelf)
	var result: Array[DungeonPlace] = []
	for place: DungeonPlace in places:
		if place:
			result.append(place)
	return result


## The steps of a random dungeon.
func recipe() -> Array[DungeonStep]:
	var result: Array[DungeonStep] = []
	for step: DungeonStep in steps:
		if step:
			result.append(step)
	if result.is_empty():
		result.append(DungeonStep.from_record({"name": "First room", "kind": "start", "needed": true}))
		result.append(DungeonStep.from_record({"name": "Rooms", "kind": "normal", "from": rooms_from, "to": maxi(rooms_to, rooms_from), "needed": true}))
		result.append(DungeonStep.from_record({"name": "Last room", "kind": "goal", "where": "far", "ends": true, "away": 3, "lock": "gold" if last_room_locked else "", "key_in": "treasure"}))
		if treasure_rooms > 0:
			result.append(DungeonStep.from_record({"name": "Treasure", "kind": "treasure", "from": treasure_rooms, "to": treasure_rooms, "ends": true, "lock": "hidden" if treasure_hidden else ""}))
	return result


## Before the first change: the steps become its own.
func own_steps() -> void:
	if steps.is_empty():
		steps.assign(recipe())
