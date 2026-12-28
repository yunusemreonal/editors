@tool
class_name FormLayout
extends Resource
## How the form of one kind of thing (items, machines...) looks in the editors, and the fields the maker added to it.
## Edited in the Definitions window of an editor.

## Rows from top to bottom. A row that is not listed stays at its usual place.
@export var order: Array[String] = []
## Rows taken out of the form. What the files say about them stays.
@export var hidden: Array[String] = []
## Row -> another name for it.
@export var titles := {}
## Own fields: key -> {name, type, start, tip, unit, low, high, step, options, of, shown}
@export var fields := {}
## See DefinitionList.order.
@export_storage var fields_order: Array:
	get:
		return DefinitionList.order_of_fields(fields)
	set(value):
		fields = DefinitionList.fields_in_order(fields, value)
## New things start as a copy of this one.
@export var start: Resource


## All rows in the order chosen. built_in: rows the editor brings, in their usual order.
func rows(built_in: Array) -> Array:
	var result: Array = order.filter(func(key: String) -> bool: return key in built_in or fields.has(key))
	for at in built_in.size():
		if built_in[at] not in result:
			result.insert(result.find(built_in[at - 1]) + 1 if at > 0 else 0, built_in[at])
	for key: String in fields:
		if key not in result:
			result.append(key)
	return result
