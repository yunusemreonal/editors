@tool
class_name TalkAnswer
extends Resource
## One answer the player can give; in a Check box, one of the ways.

@export var text := ""
## It can only be chosen if all of these hold.
@export var checks: Array[ValueCheck] = []
## Shown in grey when it cannot be chosen. Otherwise it is hidden.
@export var show_locked := false
## Happens when it is chosen.
@export var changes: Array[ValueChange] = []
## The box it leads to. Empty: the conversation ends.
@export var next := ""
