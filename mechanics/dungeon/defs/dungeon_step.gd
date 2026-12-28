@tool
class_name DungeonStep
extends MadeThing
## One step of a random dungeon: "6 to 9 ordinary rooms, wherever a door is free". The steps are done one after the other.

@export var name := "Rooms"
## Key of DungeonLists.ROOM_KINDS.
@export var kind := "normal"
@export var from := 1
@export var to := 1
## "anywhere", "far" from the start, "near" it, behind the "last" room, behind a room of the "step" before.
@export var where := "anywhere"
## Without a room of this kind there is no dungeon; otherwise the step is left out.
@export var needed := false
## No other room is joined to these.
@export var ends := false
## At least this many rooms from the start (as far as the dungeon is large enough).
@export var away := 0
## Key of DungeonLists.LOCKS: their doors are locked. The key is put into another room.
@export var lock := ""
## Kind of the room the key lies in, if it can be reached; "": any, far from the start.
@export var key_in := ""


static func from_record(record: Dictionary) -> DungeonStep:
	var made := DungeonStep.new()
	for each: String in record:
		if each in made:
			made.set(each, record[each])
	return made


func as_record() -> Dictionary:
	return {"name": name, "kind": kind, "from": from, "to": to, "where": where, "needed": needed, "ends": ends, "away": away, "lock": lock, "key_in": key_in}
