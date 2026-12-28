@tool
class_name ValueList
## What conditions can look at and changes can change. The editors and the game both use this list.

const Store = preload("res://addons/ui_kit/scripts/store.gd")
const TALKS := "res://dialogue/"
const CHARACTERS := "res://characters/"
const SEEN := "seen:"
const ITEM := "item:"
## Lists of other mechanics; only used if they are in the game.
const CALENDAR_LISTS := "res://mechanics/time/calendar_lists.gd"
const PEOPLE_LISTS := "res://mechanics/characters/character_lists.gd"
## Parts of the calendar: key -> name
const NOW := {"weekday": "Day of the week", "season": "Season", "part": "Part of the day", "date": "Special date", "season_day": "Day of the season", "year": "Year"}


## [{key, title, group, kind}]; kind: "number", "yes_no" or "text"; a text can have "options" {key: title}.
## for_changes: only what can be changed.
static func list(for_changes := false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _shown("value"):
		for value: Dictionary in Store.list():
			var kind := kind_of(value["value"])
			if kind and not value["computed"]:
				result.append({"key": value["name"], "title": value["title"], "group": _group("value"), "kind": kind, "start": value["value"]})
	if _shown("item"):
		var bag: Variant = Store.start_value("bag", {})
		var items := BagItem.all()
		for key in items:
			result.append({"key": ITEM + key, "title": items[key].name, "group": _group("item"), "kind": "number", "start": int(bag.get(key, 0)) if bag is Dictionary else 0, "icon": items[key].icon})
	if for_changes:
		return result
	var calendar := _script(CALENDAR_LISTS)
	if _shown("now") and calendar:
		var today: Dictionary = calendar.call("about", int(Store.start_value("day", 1)), float(Store.start_value("hour", 8.0)))
		var lists := {"weekday": other_list(CALENDAR_LISTS, "WEEKDAYS"), "season": other_list(CALENDAR_LISTS, "SEASONS"), "part": other_list(CALENDAR_LISTS, "PARTS"), "date": other_list(CALENDAR_LISTS, "DATES")}
		for key: String in NOW:
			var value := {"key": "now:" + key, "title": NOW[key], "group": _group("now"), "kind": "number", "start": today["dates"] if key == "date" else today[key]}
			if lists.has(key):
				value["kind"] = "text"
				value["options"] = _titles(lists[key])
				if value["options"].is_empty():
					continue
			result.append(value)
	var talks := _files(TALKS) if _shown("seen") or _shown("times") else {}
	for key: String in talks if _shown("seen") else {}:
		result.append({"key": SEEN + key, "title": "Talked: " + str(talks[key].get("name")), "group": _group("seen"), "kind": "yes_no", "start": false})
	for key: String in talks if _shown("times") else {}:
		result.append({"key": "times:" + key, "title": "Times: " + str(talks[key].get("name")), "group": _group("times"), "kind": "number", "start": 0})
	var lists_of_people := _script(PEOPLE_LISTS)
	var people := _files(CHARACTERS) if lists_of_people else {}
	for place: Array in [["place", "%s is at"], ["way", "%s"], ["level", "%s: level"], ["talked", "Talked to %s today"], ["gift", "%s had a gift today"]]:
		if not _shown(place[0]):
			continue
		for key: String in people:
			var value := {"key": place[0] + ":" + key, "title": place[1] % people[key].get("name"), "group": _group(place[0]), "kind": "text", "start": ""}
			match place[0]:
				"place":
					value["options"] = {}
					for plan: Resource in people[key].get("plans"):
						for stop: Resource in plan.get("stops") if plan else []:
							value["options"][stop.get("place")] = str(stop.get("place")).get_file().capitalize()
				"way":
					value["options"] = _titles(other_list(PEOPLE_LISTS, "WAYS"))
				"level":
					value["options"] = _titles(other_list(PEOPLE_LISTS, "LEVELS"))
					value["start"] = lists_of_people.call("level_at", float(Store.start_value(people[key].get("feelings").get("friendship", ""), 0)))
					if people[key].get("feelings").is_empty():
						continue
				_:
					value["kind"] = "yes_no"
					value["start"] = false
			if place[0] in ["place", "way"] and people[key].get("plans").is_empty():
				continue
			result.append(value)
	return result


static func _script(path: String) -> Script:
	return load(path) if ResourceLoader.exists(path) else null


## A list of a mechanic that may be missing: other_list(PEOPLE_LISTS, "MOODS")
static func other_list(path: String, name: String) -> Dictionary:
	return _script(path).get_script_constant_map()[name]


static func _shown(place: String) -> bool:
	return MadeLists.value(ValueLists.PLACES, place, "shown")


static func _group(place: String) -> String:
	return MadeLists.title(ValueLists.PLACES, place)


static func _titles(from: Dictionary) -> Dictionary:
	var result := {}
	for key: String in MadeLists.records(from):
		result[key] = MadeLists.title(from, key)
	return result


static func _files(folder: String) -> Dictionary:
	return MadeLists.things_in(folder)


static func kind_of(value: Variant) -> String:
	if value is bool:
		return "yes_no"
	if value is int or value is float:
		return "number"
	return "text" if value is String else ""


static func find(key: String, all: Array[Dictionary]) -> Dictionary:
	for value in all:
		if value["key"] == key:
			return value
	return {}


static func title_of(key: String, all: Array[Dictionary]) -> String:
	return find(key, all).get("title", key if key else "?")


## "Money at least 50", "Has hammer: no"
static func check_text(check: ValueCheck, all: Array[Dictionary]) -> String:
	var value := find(check.value, all)
	var title := title_of(check.value, all)
	match value.get("kind", "number"):
		"yes_no":
			return "%s: %s" % [title, "yes" if check.amount != 0.0 else "no"]
		"text":
			if value.has("options"):
				return "%s %s%s" % [title, "not " if check.is_not() else "" if value["key"].begins_with("place:") else "is ", value["options"].get(check.text, check.text)]
			return "%s is %s\"%s\"" % [title, "not " if check.is_not() else "", check.text]
	return str(MadeLists.value(ValueLists.COMPARES, check.compare, "text")).format({"name": title, "amount": title_of(check.than, all) if check.than else short(check.amount), "most": short(check.most)})


## All conditions in a row: "Money at least 50, Raining: yes or Season is Winter"
static func checks_text(checks: Array, all: Array[Dictionary]) -> String:
	var result := ""
	for check: ValueCheck in checks:
		if check:
			result += ("" if result == "" else " or " if check.either else ", ") + check_text(check, all)
	return result


## "+5 Friendship", "Has hammer: yes"
static func change_text(change: ValueChange, all: Array[Dictionary]) -> String:
	var value := find(change.value, all)
	var title := title_of(change.value, all)
	var often := "  (%s%%)" % short(change.chance) if change.chance < 100.0 else ""
	match value.get("kind", "number"):
		"yes_no":
			return "%s: %s" % [title, "the other way round" if change.amount < 0.0 and change.how() == "set" else "yes" if change.amount != 0.0 else "no"] + often
		"text":
			return "%s = \"%s\"" % [title, change.text] + often
	var amount := title_of(change.from, all) if change.from else short(change.amount)
	var signed := "+" + amount if change.from or change.amount >= 0.0 else "−" + short(absf(change.amount))
	return str(MadeLists.value(ValueLists.ACTIONS, change.action, "text")).format({"name": title, "amount": amount, "signed": signed, "most": short(change.most)}) + often


static func short(number: float) -> String:
	return String.num(number, 2).trim_suffix(".0")
