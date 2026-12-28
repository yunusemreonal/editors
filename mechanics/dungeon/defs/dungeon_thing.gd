@tool
class_name DungeonThing
extends MadeThing
## Something standing in a room: an enemy, a chest, a torch... What it does is decided by its kind (DungeonLists.THINGS).

## Files of the first version kept numbers.
const OLD_KINDS := ["enemy", "chest", "pot", "torch", "start", "stairs", "switch", "gate", "arrows", "sign", "picture"]
const OLD_CIRCUITS := ["dead", "orange", "blue", "purple", "green"]

## Key of DungeonLists.THINGS.
@export_storage var kind: Variant = "enemy":
	set(to):
		kind = OLD_KINDS[clampi(to, 0, OLD_KINDS.size() - 1)] if to is int else str(to)
## Cell of the room.
@export var at := Vector2i.ZERO
## For an enemy: its key.
@export var enemy := ""
## For an enemy: 1 is there from the beginning, 2 comes when all of 1 are dead, and so on.
@export_range(1, 20, 1, "or_greater") var wave := 1
## For a chest: what is in it. For a pot: what always happens when it breaks.
@export var gives: Array[ValueChange] = []
## Coins it costs to open; -1: as its kind says.
@export var costs := -1
## 1: always there, 0.5: in half of the games. The same room is then a little different each time.
@export_range(0.0, 1.0, 0.05) var chance := 1.0

@export_group("Switch, gate, arrows")
## Key of DungeonLists.CIRCUITS: a switch opens the gates of its color.
@export_storage var circuit: Variant = "orange":
	set(to):
		circuit = OLD_CIRCUITS[clampi(to, 0, OLD_CIRCUITS.size() - 1)] if to is int else str(to)
## Switch: goes back after this many seconds; 0: stays down. Arrows: seconds between two of them.
@export_range(0.0, 60.0, 0.1, "or_greater") var seconds := 0.0

@export_group("Sign, picture")
@export_multiline var text := ""
## Instead of the one of its kind.
@export var picture: Texture2D
## Height of the picture, in cells.
@export_range(0.2, 6.0, 0.1, "or_greater") var tall := 1.0
## Nobody can walk through it.
@export var solid := false
## Lies flat on the floor; everybody walks over it.
@export var flat := false
@export var flipped := false
@export var color := Color.WHITE


## The record of its kind.
func rules() -> Dictionary:
	return DungeonLists.thing(kind)


func does() -> String:
	return rules()["does"]


func title() -> String:
	return rules()["name"]


## Does it stand in the way?
func is_solid() -> bool:
	return (solid or rules()["solid"]) and does() != "gate"


func price() -> int:
	return costs if costs >= 0 else int(rules()["costs"])


## Seconds between two shots.
func rest() -> float:
	var usual: float = rules()["seconds"]
	return seconds if seconds > 0.0 else usual if usual > 0.0 else 1.5
