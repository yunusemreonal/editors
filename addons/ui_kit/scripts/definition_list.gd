@tool
class_name DefinitionList
extends Resource
## A list the maker has changed (kinds of items, conveyors...): key -> {name, color...}.
## Edited in the Definitions window of an editor, read with MadeLists.records().

@export var records := {}
## Godot writes dictionaries sorted by key. The order the maker chose is kept here and brought back when the file is read,
## so this has to stay below what it puts in order.
@export_storage var order: Array:
	get:
		return records.keys()
	set(value):
		records = in_order(records, value)


static func in_order(what: Dictionary, keys: Array) -> Dictionary:
	var result := {}
	for key: Variant in keys + what.keys():
		if what.has(key):
			result[key] = what[key]
	return result


## The order of the fields of a form, and of what can be chosen in each: [[key, [options]], ...]
static func order_of_fields(fields: Dictionary) -> Array:
	return fields.keys().map(func(key: String) -> Array: return [key, fields[key].get("options", {}).keys()])


static func fields_in_order(fields: Dictionary, kept: Array) -> Dictionary:
	for each: Array in kept:
		if fields.has(each[0]) and fields[each[0]].has("options"):
			fields[each[0]]["options"] = in_order(fields[each[0]]["options"], each[1])
	return in_order(fields, kept.map(func(each: Array) -> String: return each[0]))
