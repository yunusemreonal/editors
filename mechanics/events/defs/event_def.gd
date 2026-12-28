@tool
class_name EventDef
extends MadeThing
## An event with choices: strike, fire, merchant... The file name is its key (strike.tres -> "strike").
## Every file in res://mechanics/events/list/ is in the game by itself. Edited in the Events screen of the editor.

const FOLDER := "res://mechanics/events/list/"

enum When {
	RANDOM, ## Comes by chance.
	ON_DAY, ## Comes on a certain day of the game.
	CHAIN, ## Only when a choice of another event leads to it, or a technology or code brings it.
	REGULAR, ## Comes again and again after the same number of days.
	AS_SOON, ## Comes on the day its conditions become true.
}

@export var name := "New event"
@export_multiline var text := ""
@export var picture: Texture2D
## Keys from Events > Definitions; empty for none.
@export var kind := ""
## Empty: the look of its kind.
@export var look := ""
## Key of a sound; empty: the one of its kind or look.
@export var sound := ""
@export var when := When.RANDOM
## By chance: once in about this many days while its conditions hold. Regular: exactly after this many.
@export_range(1, 1000, 1, "or_greater") var every_days := 60
## Does not come before this day of the game.
@export_range(0, 1000, 1, "or_greater") var first_day := 10
## Does not come after this day; 0: no end.
@export_range(0, 100000, 1, "or_greater") var last_day := 0
## On a certain day: how many days after the start of the game.
@export_range(1, 1000, 1, "or_greater") var day := 30
## Only in these months (1 to 12); empty: in all.
@export var months: Array[int] = []
## Comes only once per game.
@export var once := false
## Comes at most so many times per game; 0: no limit.
@export_range(0, 100, 1, "or_greater") var most_times := 0
## At least this many days before it comes again.
@export_range(0, 1000, 1, "or_greater") var rest := 0
@export var conditions: Array[EventCondition] = []
## So many of the conditions are enough; 0: all of them.
@export_range(0, 20) var needs_count := 0
## What happens as soon as it comes, whatever is chosen.
@export var effects: Array[EventEffect] = []
@export var choices: Array[EventChoice] = []
## For looks that do not stop the game: after so many days a choice is made by itself; 0: it waits.
@export_range(0, 365, 1, "or_greater") var answer_days := 0
## Number of that choice, from 0.
@export_range(0, 20) var answer := 0


func look_key() -> String:
	return look if look else MadeLists.value(EventLists.KINDS, kind, "look")


## One setting of its look.
func look_value(column: String) -> Variant:
	return MadeLists.value(EventLists.LOOKS, look_key(), column)


func is_message() -> bool:
	return look_value("place") == "message"


func shown_picture() -> Texture2D:
	return picture if picture else MadeLists.picture(EventLists.KINDS, kind)


func sound_key() -> String:
	for key: String in [sound, MadeLists.value(EventLists.KINDS, kind, "sound"), look_value("sound")]:
		if key:
			return key
	return ""


## Every change in it, also those of its choices and outcomes.
func all_effects() -> Array[EventEffect]:
	var result := effects.duplicate()
	for choice in choices:
		if choice:
			result.append_array(choice.effects)
			for outcome in choice.outcomes:
				if outcome:
					result.append_array(outcome.effects)
	return result.filter(func(effect: EventEffect) -> bool: return effect != null)


## Do its conditions hold? read: func(value) -> float
func holds(read: Callable) -> bool:
	return hold(conditions, read, needs_count)


static func hold(all: Array[EventCondition], read: Callable, enough := 0) -> bool:
	var asked := all.filter(func(condition: EventCondition) -> bool: return condition != null)
	if enough <= 0 or enough >= asked.size():
		return asked.all(func(condition: EventCondition) -> bool: return condition.holds(read.call(condition.value)))
	return asked.filter(func(condition: EventCondition) -> bool: return condition.holds(read.call(condition.value))).size() >= enough
