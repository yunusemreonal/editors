@tool
class_name TalkBlock
extends Resource
## One box of a conversation.

const OLD_KINDS := ["talk", "check"]

@export var id := ""
## Key of TalkLists.BOXES.
@export_storage var kind: Variant = "talk":
	set(to):
		kind = OLD_KINDS[to] if to is int else str(to)
## Where the box is in the Talks screen.
@export var place := Vector2.ZERO
## Only for you, shown in the box.
@export var note := ""
@export var lines: Array[TalkLine] = []
## Look of the window (TalkLists.LOOKS). Empty: that of the kind of box.
@export var look := ""
## Happens when the box is reached.
@export var changes: Array[ValueChange] = []
@export var answers: Array[TalkAnswer] = []
## Seconds the player has to answer; then "next" comes. 0: as long as it takes.
@export_range(0.0, 600.0, 0.5, "or_greater") var seconds := 0.0
## For a box that goes to another conversation: its key.
@export var other := ""
## The next box if there is nothing to choose; in a Check box: if no way is open. Empty: the conversation ends.
@export var next := ""
## Own fields: only what differs from their start.
@export var data := {}


func does() -> String:
	return MadeLists.value(TalkLists.BOXES, kind, "does")


## The value of an own field (Definitions > Form).
func field(key: String) -> Variant:
	return data[key] if data.has(key) else MadeLists.start_of(MadeLists.form_of(self).fields.get(key, {}))


## Has it ways instead of answers?
func has_ways() -> bool:
	return does() in ["check", "chance", "turns"]
