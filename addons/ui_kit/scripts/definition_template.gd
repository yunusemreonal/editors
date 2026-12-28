@tool
class_name DefinitionTemplate
extends Resource
## Definitions kept under a name, to be added again later or in another project (copy the file to res://definitions/templates/).

@export var title := ""
@export_multiline var note := ""
## Which editor it belongs to.
@export var editor := ""
## List file -> records
@export var lists := {}
## Kind of thing -> own fields
@export var fields := {}
## See DefinitionList.order.
@export_storage var orders: Dictionary:
	get:
		var result := {"lists": {}, "fields": {}}
		for list: String in lists:
			result["lists"][list] = lists[list].keys()
		for kind: String in fields:
			result["fields"][kind] = DefinitionList.order_of_fields(fields[kind])
		return result
	set(value):
		for list: String in value.get("lists", {}):
			if lists.has(list):
				lists[list] = DefinitionList.in_order(lists[list], value["lists"][list])
		for kind: String in value.get("fields", {}):
			if fields.has(kind):
				fields[kind] = DefinitionList.fields_in_order(fields[kind], value["fields"][kind])
