@tool
extends "res://addons/ui_kit/definition_source.gd"
## What Talks > Definitions shows: the lists of the conversations, the rows of the forms, numbers, templates.

const Starters = preload("starters.gd")


func editor() -> String:
	return "Talks"


func lists() -> Array[Dictionary]:
	return [TalkLists.KINDS, TalkLists.BOXES, TalkLists.BEGINS, TalkLists.REPEATS, TalkLists.TONES, TalkLists.LOCKS, TalkLists.LOOKS, TalkLists.EFFECTS, TalkLists.WORDS,
		CharacterLists.MOODS, ValueLists.COMPARES, ValueLists.ACTIONS, ValueLists.PLACES, TalkLists.TEXTS]


func forms() -> Dictionary:
	return {
		"TalkDef": {"title": "Conversations", "rows": {"name": "Name", "about": "Note", "kind": "Kind", "who": "Had with", "begins": "Begins", "repeat": "How often", "priority": "Priority", "look": "Look of the window", "checks": "Only if"}},
		"TalkBlock": {"title": "Boxes", "rows": {"changes": "When this box is reached", "answers": "Answers of the player", "seconds": "Time to answer", "look": "Look of the window", "note": "Note for you"}},
		"TalkLine": {"title": "Lines", "rows": {"checks": "Said only if", "recording": "Spoken by an actor", "sound": "Sound"}},
		"TalkAnswer": {"title": "Answers", "rows": {"checks": "Only if", "changes": "Changes", "tone": "Kind", "weight": "Weight", "once": "Once"}},
	}


func numbers() -> PackedStringArray:
	return []


func templates() -> Array[Dictionary]:
	return Starters.all()
