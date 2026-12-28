@tool
class_name TalkAnswer
extends MadeThing
## One answer the player can give; in a Check, Chance or Turns box, one of the ways.

@export var text := ""
## Key of TalkLists.TONES.
@export var tone := ""
## It can only be chosen if all of these hold.
@export var checks: Array[ValueCheck] = []
## What is seen of it when it cannot be chosen: key of TalkLists.LOCKS. Empty: the first one.
@export var locked := ""
## Gone after it was chosen.
@export var once := false
## For ways by chance: 2 comes twice as often as 1.
@export_range(0.0, 100.0, 0.1, "or_greater") var weight := 1.0
## Happens when it is chosen.
@export var changes: Array[ValueChange] = []
## The box it leads to. Empty: the conversation ends.
@export var next := ""

## Files of the first version only knew "shown in grey" and "hidden".
var show_locked: bool:
	get:
		return MadeLists.value(TalkLists.LOCKS, locked if locked else TalkLists.first_of(TalkLists.LOCKS), "seen")
	set(on):
		if on != show_locked:
			locked = "grey" if on else "hidden"
