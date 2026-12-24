@tool
class_name TalkBlock
extends Resource
## One box of a conversation.

enum Kind {
	TALK, ## Lines, and then answers or the next box.
	CHECK, ## Says nothing; goes the first way whose conditions hold.
}

@export var id := ""
@export var kind := Kind.TALK
## Where the box is in the Talks screen.
@export var place := Vector2.ZERO
@export var lines: Array[TalkLine] = []
## Happens when the box is reached.
@export var changes: Array[ValueChange] = []
@export var answers: Array[TalkAnswer] = []
## The next box if there is nothing to choose; in a Check box: if no way is open. Empty: the conversation ends.
@export var next := ""
