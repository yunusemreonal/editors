@tool
extends "res://addons/ui_kit/definition_source.gd"
## What Characters > Definitions shows: the lists of characters, calendar and items, the rows of the forms, numbers, templates.

const Starters = preload("starters.gd")


func editor() -> String:
	return "Characters"


func lists() -> Array[Dictionary]:
	return [CharacterLists.KINDS, CharacterLists.MOODS, CharacterLists.WAYS, CharacterLists.OUTFITS, CharacterLists.TASTES, CharacterLists.FEELINGS, CharacterLists.LEVELS, CharacterLists.RELATIONS,
		ItemLists.KINDS, CalendarLists.WEEKDAYS, CalendarLists.SEASONS, CalendarLists.PARTS, CalendarLists.DATES, ValueLists.COMPARES, ValueLists.ACTIONS, ValueLists.PLACES, CharacterLists.TEXTS, CalendarLists.TEXTS]


func forms() -> Dictionary:
	return {
		"CharacterDef": {"title": "Characters", "rows": {"look": "Name and figure", "kind": "Kind", "color": "Color", "faces": "Faces", "voice": "Voice", "window": "Look of the window",
			"clothes": "Other clothes", "speed": "Walks", "birthday": "Birthday", "relations": "Family and friends"}},
		"DayPlan": {"title": "Plans of a day", "rows": {"days": "Days of the week", "seasons": "Seasons", "dates": "Special dates", "birthday": "Birthday", "outfit": "Clothes", "checks": "Only if"}},
		"DayStop": {"title": "Stops of a plan", "rows": {"looks": "Looks", "pace": "Walks there at"}},
		"BagItem": {"title": "Items", "rows": {"look": "Name and picture", "kind": "Kind", "price": "Price", "gift": "Gift", "tastes": "Who likes it"}},
	}


func numbers() -> PackedStringArray:
	return ["friendship_max", "friendship_for_talking", "gifts_per_day", "gift_loved", "gift_liked", "gift_neutral", "gift_disliked", "gift_birthday", "minutes_per_second", "wakes_up_at", "clock_step", "day", "hour"]


func things_for(column: Dictionary) -> Array[Dictionary]:
	if column.has("values"):
		return values(column["values"], column.get("none", ""))
	return super(column)


## Variables of game/values.gd of one kind.
static func values(kind: String, none: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if none:
		result.append({"key": "", "title": none, "group": "", "icon": null})
	for value in ValueList.list(true):
		if value["kind"] == kind and not value["key"].contains(":"):
			result.append({"key": value["key"], "title": value["title"], "group": "", "icon": null})
	return result


func templates() -> Array[Dictionary]:
	return Starters.all()
