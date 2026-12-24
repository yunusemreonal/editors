@tool
class_name TalkDef
extends Resource
## A conversation. The file name is its key: res://dialogue/tom_first.tres -> Talk.start("tom_first").
## Edited in the Talks screen of the editor.

@export var name := "New conversation"
## Key of the character it is had with; Talk.with("tom") picks one of theirs. Empty: only started by code.
@export var who := ""
## When more than one is possible, the one with the higher number comes.
@export_range(0, 10, 1, "or_greater") var priority := 0
## Comes only once per game.
@export var once := false
## Comes only if all of these hold.
@export var checks: Array[ValueCheck] = []
## The first box.
@export var start := ""
@export var blocks: Array[TalkBlock] = []


func id() -> String:
	return resource_path.get_file().get_basename()


func block(key: String) -> TalkBlock:
	for each in blocks:
		if each and each.id == key:
			return each
	return null
