@tool
class_name EventValues
## Names of everything events can look at or change; the editor and the game both use this list.
##   "money"             a variable in res://game/values.gd
##   "item:wood"         an item, total of all storages
##   "building:factory"  number of that building (conditions only)
##   "days_passed"       days since the start of the game (conditions only)

const Store = preload("res://addons/ui_kit/scripts/store.gd")
const ITEMS := "res://mechanics/factory/items/"
const BUILDINGS := "res://mechanics/factory/buildings/"
const ITEM := "item:"
const BUILDING := "building:"
const DAYS := "days_passed"


## [{key, title, group}]; only numbers. for_effects: only those an event can change.
static func list(for_effects: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for value: Dictionary in Store.list():
		if not value["computed"] and (value["value"] is int or value["value"] is float):
			result.append({"key": value["name"], "title": value["title"], "group": "Values"})
	for info: Array in [[ITEMS, ITEM, "Items"], [BUILDINGS, BUILDING, "Number of buildings"]]:
		if for_effects and info[1] == BUILDING or not DirAccess.dir_exists_absolute(info[0]):
			continue
		for file in ResourceLoader.list_directory(info[0]):
			if file.ends_with(".tres"):
				result.append({"key": info[1] + file.get_basename(), "title": str(load(info[0] + file).get("name")), "group": info[2]})
	if not for_effects:
		result.append({"key": DAYS, "title": "Days passed", "group": "Time"})
	return result


## What something can cost: the values of the top bar (TOP_BAR in res://game/values.gd) and all items.
## [{key, title, group, icon}]
static func prices() -> Array[Dictionary]:
	var bar: Array = load(Store.SCRIPT).get_script_constant_map().get("TOP_BAR", [])
	var result: Array[Dictionary] = []
	for value in list(true):
		if value["key"].begins_with(ITEM) or value["key"] in bar or bar.is_empty():
			value["icon"] = icon_of(value["key"])
			result.append(value)
	return result


## Keys of a price in the order of prices(): money first, items last.
static func in_order(price: Dictionary) -> Array:
	var order := prices().map(func(thing: Dictionary) -> String: return thing["key"])
	var result := order.filter(func(key: String) -> bool: return price.has(key))
	result.append_array(price.keys().filter(func(key: String) -> bool: return not key in order))
	return result


static func icon_of(key: String) -> Texture2D:
	if key.begins_with(ITEM):
		var path := ITEMS + key.trim_prefix(ITEM) + ".tres"
		return load(path).icon if ResourceLoader.exists(path) else null
	for value: Dictionary in Store.list():
		if value["name"] == key:
			return Store.load_icon(value["icon"])
	return null


static func title_of(key: String) -> String:
	for value in list(false):
		if value["key"] == key:
			return value["title"]
	return key


## "−50 Treasury", "Belt speed ×0.5 for 10 days"
static func effect_text(effect: EventEffect) -> String:
	var title := title_of(effect.value)
	var amount := _number(absf(effect.amount))
	var text := ""
	match effect.action:
		EventEffect.Action.ADD:
			text = "%s%s %s" % ["+" if effect.amount >= 0.0 else "−", amount, title]
		EventEffect.Action.MULTIPLY:
			text = "%s ×%s" % [title, amount]
		_:
			text = "%s becomes %s" % [title, amount]
	if effect.days > 0:
		text += " for %d day%s" % [effect.days, "" if effect.days == 1 else "s"]
	return text


## "Treasury: at least 100"
static func condition_text(condition: EventCondition) -> String:
	return "%s: %s %s" % [title_of(condition.value), ["at least", "at most", "exactly"][condition.compare], _number(condition.amount)]


static func choice_text(choice: EventChoice) -> String:
	var parts := PackedStringArray()
	for effect in choice.effects:
		if effect:
			parts.append(effect_text(effect))
	return ", ".join(parts)


static func _number(number: float) -> String:
	return String.num(number, 2).trim_suffix(".0")
