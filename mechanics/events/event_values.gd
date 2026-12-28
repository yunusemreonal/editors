@tool
class_name EventValues
## Names of everything events can look at or change; the editor and the game both use this list.
##   "money"             a variable in res://game/values.gd
##   "days_passed"       days since the start of the game (conditions only)
##   "item:wood"         a thing of a group; the groups are in Events > Definitions > What events can reach

const Store = preload("res://addons/ui_kit/scripts/store.gd")
const ITEMS := "res://mechanics/factory/items/"
const BUILDINGS := "res://mechanics/factory/buildings/"
const ITEM := "item:"
const BUILDING := "building:"
const DAYS := "days_passed"


## The group a value is in ("item"); "" for a variable.
static func group_of(key: String) -> String:
	var group := key.get_slice(":", 0)
	return group if group != key and MadeLists.has(EventLists.SOURCES, group) else ""


## Things of a group: key without the group -> {title, icon}
static func things_of(group: String) -> Dictionary:
	var result := {}
	var list := MadeLists.list_at(MadeLists.value(EventLists.SOURCES, group, "list"))
	if list:
		for key: String in MadeLists.records(list):
			result[key] = {"title": MadeLists.title(list, key), "icon": MadeLists.picture(list, key)}
		return result
	var files := MadeLists.things_in(MadeLists.value(EventLists.SOURCES, group, "folder"))
	for key: String in files:
		result[key] = _look(files[key])
	return result


static func _look(file: Resource) -> Dictionary:
	return {"title": str(file.title() if file.has_method("title") else file.get("name")), "icon": file.get("icon")}


## One thing of a group; empty if it does not exist.
static func _thing(key: String) -> Dictionary:
	var group := group_of(key)
	var name := key.trim_prefix(group + ":")
	if group == "":
		return {}
	var list := MadeLists.list_at(MadeLists.value(EventLists.SOURCES, group, "list"))
	if list:
		return {"title": MadeLists.title(list, name), "icon": MadeLists.picture(list, name)} if MadeLists.has(list, name) else {}
	var folder: String = MadeLists.value(EventLists.SOURCES, group, "folder")
	var path := folder.path_join(name + ".tres")
	return _look(load(path)) if folder and ResourceLoader.exists(path) else {}


## [{key, title, group}]; only numbers. for_effects: only those an event can change.
static func list(for_effects: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for value: Dictionary in Store.list():
		if not value["computed"] and (value["value"] is int or value["value"] is float):
			result.append({"key": value["name"], "title": value["title"], "group": "Values"})
	for group: String in MadeLists.records(EventLists.SOURCES):
		if for_effects and not MadeLists.value(EventLists.SOURCES, group, "change"):
			continue
		var things := things_of(group)
		for key: String in things:
			result.append({"key": group + ":" + key, "title": things[key]["title"], "group": MadeLists.title(EventLists.SOURCES, group)})
	if not for_effects:
		result.append({"key": DAYS, "title": "Days passed", "group": "Time"})
	return result


static func exists(key: String) -> bool:
	if group_of(key):
		return not _thing(key).is_empty()
	return key == DAYS or Store.list().any(func(value: Dictionary) -> bool: return value["name"] == key)


## What something can cost: the values of the top bar (TOP_BAR in res://game/values.gd) and the groups that can be paid with.
## [{key, title, group, icon}]
static func prices() -> Array[Dictionary]:
	var bar: Array = load(Store.SCRIPT).get_script_constant_map().get("TOP_BAR", [])
	var result: Array[Dictionary] = []
	for value in list(true):
		var group := group_of(value["key"])
		if group and MadeLists.value(EventLists.SOURCES, group, "price") or group == "" and (value["key"] in bar or bar.is_empty()):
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
	if group_of(key):
		return _thing(key).get("icon")
	for value: Dictionary in Store.list():
		if value["name"] == key:
			return Store.load_icon(value["icon"])
	return null


static func title_of(key: String) -> String:
	if group_of(key):
		return _thing(key).get("title", key)
	if key == DAYS:
		return "Days passed"
	for value: Dictionary in Store.list():
		if value["name"] == key and not value["computed"] and (value["value"] is int or value["value"] is float):
			return value["title"]
	return key


## "−50 Treasury", "Belt speed ×0.5 for 10 days", "30%: −5 to −10 Lumber for each Workshop"
static func effect_text(effect: EventEffect) -> String:
	var title := title_of(effect.value)
	var amount := _number(absf(effect.amount))
	if effect.random:
		amount = "%s to %s" % [_number(effect.amount), _number(effect.most)]
	var text := ""
	match effect.action:
		EventEffect.Action.ADD:
			text = "%s%s %s" % ["" if effect.random else "+" if effect.amount >= 0.0 else "−", amount, title]
		EventEffect.Action.MULTIPLY:
			text = "%s ×%s" % [title, amount]
		_:
			text = "%s becomes %s" % [title, amount]
	if group_of(effect.value) == "tech" and not effect.random and not effect.per:
		text = ("Learn %s" if effect.amount > 0.0 else "Forget %s") % title
	if effect.per:
		text += " for each " + title_of(effect.per)
	if effect.days > 0:
		text += " for %d day%s" % [effect.days, "" if effect.days == 1 else "s"]
	return "%s%%: %s" % [_number(effect.chance), text] if effect.chance < 100.0 else text


## "Treasury: at least 100"
static func condition_text(condition: EventCondition) -> String:
	return "%s: %s %s" % [title_of(condition.value), EventCondition.NAMES[condition.compare], _number(condition.amount)]


static func effects_text(effects: Array[EventEffect]) -> String:
	var parts := PackedStringArray()
	for effect in effects:
		if effect:
			parts.append(effect_text(effect))
	return ", ".join(parts)


static func choice_text(choice: EventChoice) -> String:
	var parts := PackedStringArray([choice.hint] if choice.hint else [])
	if choice.shows_effects and effects_text(choice.effects):
		parts.append(effects_text(choice.effects))
	if choice.outcomes:
		parts.append(EventLists.text("luck"))
	return ", ".join(parts)


static func _number(number: float) -> String:
	return String.num(number, 2).trim_suffix(".0")
