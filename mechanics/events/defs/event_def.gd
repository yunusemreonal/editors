@tool
class_name EventDef
extends Resource
## An event with choices: strike, fire, merchant... The file name is its key (strike.tres -> "strike").
## Every file in res://mechanics/events/list/ is in the game by itself. Edited in the Events screen of the editor.

enum When {
	RANDOM, ## Comes by chance.
	ON_DAY, ## Comes on a certain day of the game.
	CHAIN, ## Only when a choice of another event leads to it.
}

@export var name := "New event"
@export_multiline var text := ""
@export var picture: Texture2D
@export var when := When.RANDOM
## By chance: once in about this many days while its conditions hold.
@export_range(1, 1000, 1, "or_greater") var every_days := 60
## By chance: does not come before this day of the game.
@export_range(0, 1000, 1, "or_greater") var first_day := 10
## On a certain day: how many days after the start of the game.
@export_range(1, 1000, 1, "or_greater") var day := 30
## Comes only once per game.
@export var once := false
@export var conditions: Array[EventCondition] = []
@export var choices: Array[EventChoice] = []


func id() -> String:
	return resource_path.get_file().get_basename()
