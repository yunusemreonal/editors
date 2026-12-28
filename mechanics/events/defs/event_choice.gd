@tool
class_name EventChoice
extends Resource
## One button of an event.

@export var text := "OK"
@export var icon: Texture2D
## What the player reads under the button besides the changes.
@export var hint := ""
## The changes are written on the button.
@export var shows_effects := true
## It can only be picked if these are true.
@export var conditions: Array[EventCondition] = []
## Not shown at all when they are not true; otherwise it is grey and says why.
@export var hidden_if_not := false
@export var effects: Array[EventEffect] = []
## Shown after the choice. Empty: the window simply closes.
@export_multiline var result := ""
## Key of the event this choice leads to. Empty: none.
@export var next_event := ""
## Days until that event; 0: at once.
@export_range(0, 365, 1, "or_greater") var next_days := 10
## Different ways it can end: one of them comes on top of the changes above.
@export var outcomes: Array[EventOutcome] = []


## Every event it can lead to: [[key, days], ...]
func leads_to() -> Array:
	var result := []
	for from: Resource in [self] + outcomes:
		if from and from.next_event:
			result.append([from.next_event, from.next_days])
	return result


## One of the outcomes by chance; null if there are none.
func pick_outcome() -> EventOutcome:
	var all := outcomes.filter(func(outcome: EventOutcome) -> bool: return outcome != null and outcome.weight > 0.0)
	var left := 0.0
	for outcome: EventOutcome in all:
		left += outcome.weight
	left *= randf() if all else 0.0
	for outcome: EventOutcome in all:
		left -= outcome.weight
		if left <= 0.0:
			return outcome
	return all.back() if all else null
