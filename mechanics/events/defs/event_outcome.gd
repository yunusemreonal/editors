@tool
class_name EventOutcome
extends Resource
## One way a choice can end. Which one comes is luck.

## Compared with the others: 3 comes three times as often as 1.
@export_range(0.0, 100.0, 0.1, "or_greater") var weight := 1.0
## Shown afterwards; empty: the text of the choice.
@export_multiline var result := ""
@export var effects: Array[EventEffect] = []
## Key of the event it leads to. Empty: none.
@export var next_event := ""
## Days until that event; 0: at once.
@export_range(0, 365, 1, "or_greater") var next_days := 10
