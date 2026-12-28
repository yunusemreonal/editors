@tool
extends "res://addons/ui_kit/definition_source.gd"
## What Events > Definitions shows: the lists of the events, the rows of the form, ready-made events.

const Starters = preload("starters.gd")


func editor() -> String:
	return "Events"


func lists() -> Array[Dictionary]:
	return [EventLists.KINDS, EventLists.LOOKS, EventLists.MARKS, EventLists.WORDS, EventLists.SOURCES, EventLists.TEXTS]


func forms() -> Dictionary:
	return {"EventDef": {"title": "Events", "rows": {"words": "Title and text", "kind": "Kind", "look": "Look", "sound": "Sound", "when": "When it comes",
		"limits": "How often", "months": "Months", "conditions": "Only if", "effects": "At once", "choices": "Choices", "answer": "No answer"}}}


func numbers() -> PackedStringArray:
	return ["days_between_events"]


func things_for(column: Dictionary) -> Array[Dictionary]:
	return sounds() if column.has("sounds") else super(column)


## All sounds made in the Sounds screen.
static func sounds() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"key": "", "title": "As usual", "group": "", "icon": null}]
	var found := MadeLists.things_in("res://sounds/")
	for key: String in found:
		result.append({"key": key, "title": found[key].name, "group": "Sounds", "icon": null})
	return result


func templates() -> Array[Dictionary]:
	return Starters.all()
