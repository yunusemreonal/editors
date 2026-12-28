@tool
class_name TalkDef
extends MadeThing
## A conversation. The file name is its key: res://dialogue/tom_first.tres -> Talk.start("tom_first").
## Edited in the Talks screen of the editor.

const FOLDER := "res://dialogue/"

@export var name := "New conversation"
@export_multiline var about := ""
## Key of TalkLists.KINDS.
@export var kind := ""
## Key of the character it is had with; Talk.with("tom") picks one of theirs. Empty: only started by code.
@export var who := ""
## Key of TalkLists.BEGINS. Empty: the first one.
@export var begins := ""
## When more than one is possible, the one with the higher number comes.
@export_range(0, 10, 1, "or_greater") var priority := 0
## How often it comes: key of TalkLists.REPEATS. Empty: the first one.
@export var repeat := ""
## Comes only if all of these hold.
@export var checks: Array[ValueCheck] = []
## Look of the window (TalkLists.LOOKS). Empty: that of its kind.
@export var look := ""
## The first box.
@export var start := ""
@export var blocks: Array[TalkBlock] = []

## Files of the first version only knew "once".
var once: bool:
	get:
		return int(MadeLists.value(TalkLists.REPEATS, repeat, "times")) == 1 if repeat else false
	set(on):
		if on != once:
			repeat = "once" if on else ""


func block(key: String) -> TalkBlock:
	for each in blocks:
		if each and each.id == key:
			return each
	return null


func when() -> String:
	return MadeLists.value(TalkLists.BEGINS, begins if begins else TalkLists.first_of(TalkLists.BEGINS), "when")


## The priority with that of its kind.
func worth() -> int:
	return priority + (int(MadeLists.value(TalkLists.KINDS, kind, "priority")) if kind else 0)
