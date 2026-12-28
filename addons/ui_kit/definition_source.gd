@tool
extends RefCounted
## What the Definitions window of an editor shows. Every editor extends this and says which lists and forms it has.


## Name of the editor; own templates are kept under it.
func editor() -> String:
	return ""


## Lists that can be changed; constants as described in scripts/made_lists.gd. More keys the window understands:
##   "about"    one or two lines above the list
##   "used_in"  [["ItemDef", "kind"], ...]: which property of which things holds a key of this list;
##              ["TechDef", "unlocks", "feature:"] if something is written before the key there
##              ["CharacterDef", "gifts="] looks at the values of a dictionary instead of its keys
##              A class without files of its own (EventEffect) is looked for inside all things.
##   "fixed"    the game asks for exactly these keys: records can be changed, but not added or deleted
##   "least"    this many records must remain
func lists() -> Array[Dictionary]:
	return []


## Forms whose rows can be changed: class name -> {title, rows: {key: name of the row}}
func forms() -> Dictionary:
	return {}


## Ready-made definitions: [{title, note, lists: {file: records}, fields: {class name: fields}, make: Callable}]
## make (may be missing) adds things as well and returns how many.
func templates() -> Array[Dictionary]:
	return []


## Variables of res://game/values.gd that belong to this editor; their starts can be changed on the page "Numbers".
func numbers() -> PackedStringArray:
	return []


## A list of keys and names for a column that is no plain list: [{key, title, group, icon}]
## "things": "EventDef" in a column gives all things of that kind, "records": "sound_channels" the records of a list of this editor
## (for a list that points to itself), "none" the name of "nothing".
func things_for(column: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if column.has("records"):
		if column.has("none"):
			result.append({"key": "", "title": column["none"], "group": "", "icon": null})
		for list in lists():
			if list["file"] == column["records"]:
				for key: String in MadeLists.records(list):
					result.append({"key": key, "title": MadeLists.title(list, key), "group": "", "icon": null})
	if column.has("things"):
		result.append({"key": "", "title": "None", "group": "", "icon": null})
		var made := MadeLists.things(column["things"])
		for key: String in made:
			result.append({"key": key, "title": made[key].title() if made[key].has_method("title") else str(made[key].get("name") if made[key].get("name") != null else made[key].get("title")), "group": "", "icon": made[key].get("icon") if made[key].get("icon") else made[key].get("picture")})
	return result


## A box for a kind of column only this editor knows; null: the window makes the usual one.
## put is called with the new value, window._build_form.call_deferred() shows the record again.
func box(_column: Dictionary, _now: Variant, _put: Callable, _window: Window) -> Control:
	return null


## A record was duplicated; for what does not go with the record itself.
func duplicated(_list: Dictionary, _from: String, _copy: Dictionary) -> void:
	pass


# --- Who uses a record --------------------------------------------------------


## [[thing, property, what is written before the key, the thing with a file it is in], ...]
func uses(list: Dictionary, key: String) -> Array:
	var result := []
	for place: Array in list.get("used_in", []):
		var found := MadeLists.things(place[0]).values().map(func(made: Resource) -> Array: return [made, made])
		if not MadeLists.folders().has(place[0]):
			found = MadeLists.inside(place[0])
		for pair: Array in found:
			var made: Resource = pair[0]
			var now: Variant = values_in(made, place[1])
			var before: String = place[2] if place.size() > 2 else ""
			if (now is String or now is StringName) and str(now) == before + key or (now is Array or now is Dictionary) and now.has(before + key):
				result.append([made, place[1], before, pair[1]])
	# Other lists can point to it as well.
	for other in lists():
		for column: Dictionary in other.get("columns", []):
			if list["file"] in [column.get("list", {}).get("file", ""), column.get("records", "")]:
				var records := MadeLists.records(other)
				for each: String in records:
					var now: Variant = records[each].get(column["key"])
					if now is String and now == key or now is Array and now.has(key):
						result.append([records[each], column["key"], "", null])
	return result


## "gifts": what the property holds. "gifts=": the values of the dictionary in it.
static func values_in(owner: Variant, property: String) -> Variant:
	var now: Variant = owner.get(property.trim_suffix("="))
	return now.values() if property.ends_with("=") and now is Dictionary else now


## "Strike!, Travelling merchant"
static func names_of(used: Array) -> PackedStringArray:
	var result := PackedStringArray()
	for use: Array in used:
		var by: Variant = use[3] if use[3] else use[0]
		var name := str(by.title() if by is Resource and by.has_method("title") else by.get("name"))
		if name not in result:
			result.append(name)
	return result


## Puts another record in its place; to "" takes it away.
static func change_use(owner: Variant, property: String, key: String, to: String, file: Resource = null) -> void:
	if property.ends_with("="):
		property = property.trim_suffix("=")
		var changed: Dictionary = owner.get(property).duplicate()
		for each: Variant in changed.keys():
			if changed[each] == key:
				if to:
					changed[each] = to
				else:
					changed.erase(each)
		owner.set(property, changed)
		if file and file.resource_path:
			ResourceSaver.save(file, file.resource_path)
		return
	var now: Variant = owner.get(property)
	if now is Array:
		now = now.duplicate()
		if to and not now.has(to):
			now[now.find(key)] = to
		else:
			now.erase(key)
	elif now is Dictionary:
		now = now.duplicate()
		if to and not now.has(to):
			now[to] = now[key]
		now.erase(key)
	else:
		now = to
	if owner is Resource:
		owner.set(property, now)
		if file and file.resource_path:
			ResourceSaver.save(file, file.resource_path)
	else:
		owner[property] = now
