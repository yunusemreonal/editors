@tool
class_name EventChoice
extends Resource
## One button of an event.

@export var text := "OK"
@export var effects: Array[EventEffect] = []
## Shown after the choice. Empty: the window simply closes.
@export_multiline var result := ""
## Key of the event this choice leads to. Empty: none.
@export var next_event := ""
## Days until that event.
@export_range(0, 365, 1, "or_greater") var next_days := 10
