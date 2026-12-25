@tool
class_name ValueList
## What conditions can look at and changes can change. The editors and the game both use this list.

const Store = preload("res://addons/ui_kit/scripts/store.gd")
const TALKS := "res://dialogue/"
const SEEN := "seen:"
const ITEM := "item:"
const COMPARES := ["at least", "at most", "exactly", "not"]


## [{key, title, group, kind}]; kind: "number", "yes_no" or "text". for_changes: only what can be changed.
static func list(for_changes := false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for value: Dictionary in Store.list():
		var kind := kind_of(value["value"])
		if kind and not value["computed"]:
			result.append({"key": value["name"], "title": value["title"], "group": "Values", "kind": kind, "start": value["value"]})
	var bag: Variant = Store.start_value("bag", {})
	var items := BagItem.all()
	for key in items:
		result.append({"key": ITEM + key, "title": items[key].name, "group": "Items the player has", "kind": "number", "start": int(bag.get(key, 0)) if bag is Dictionary else 0, "icon": items[key].icon})
	if not for_changes and DirAccess.dir_exists_absolute(TALKS):
		for file in ResourceLoader.list_directory(TALKS):
			if file.ends_with(".tres"):
				result.append({"key": SEEN + file.get_basename(), "title": "Talked: " + str(load(TALKS + file).get("name")), "group": "Conversations already had", "kind": "yes_no", "start": false})
	return result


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


## "Money at least 50", "Has hammer: no"
static func check_text(check: ValueCheck, all: Array[Dictionary]) -> String:
	var value := find(check.value, all)
	var title: String = value.get("title", check.value if check.value else "?")
	match value.get("kind", "number"):
		"yes_no":
			return "%s: %s" % [title, "yes" if check.amount != 0.0 else "no"]
		"text":
			return "%s is %s\"%s\"" % [title, "not " if check.compare == ValueCheck.Compare.NOT_EQUAL else "", check.text]
	return "%s %s %s" % [title, COMPARES[check.compare], short(check.amount)]


## "+5 Friendship", "Has hammer: yes"
static func change_text(change: ValueChange, all: Array[Dictionary]) -> String:
	var value := find(change.value, all)
	var title: String = value.get("title", change.value if change.value else "?")
	match value.get("kind", "number"):
		"yes_no":
			return "%s: %s" % [title, "yes" if change.amount != 0.0 else "no"]
		"text":
			return "%s = \"%s\"" % [title, change.text]
	match change.action:
		ValueChange.Action.ADD:
			return "%s%s %s" % ["+" if change.amount >= 0.0 else "−", short(absf(change.amount)), title]
		ValueChange.Action.MULTIPLY:
			return "%s ×%s" % [title, short(change.amount)]
	return "%s = %s" % [title, short(change.amount)]


static func short(number: float) -> String:
	return String.num(number, 2).trim_suffix(".0")
