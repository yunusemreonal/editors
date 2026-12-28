@tool
class_name MadeThing
extends Resource
## Something made in an editor: an item, a machine, an enemy... It can have fields the maker added
## (Definitions > Form); in code: item.field("weight")

@export_group("Own fields")
## Only what differs from the start of the field.
@export var data := {}


## The file name is its key: iron.tres -> "iron"
func id() -> String:
	return resource_path.get_file().get_basename()


## The value of an own field; its start if nothing was chosen for this thing.
func field(key: String) -> Variant:
	return data[key] if data.has(key) else MadeLists.start_of(MadeLists.form_of(self).fields.get(key, {}))


## Own fields the player may see: "Weight: 5 kg", one after the other.
func shown_fields() -> PackedStringArray:
	var result := PackedStringArray()
	var fields := MadeLists.form_of(self).fields
	for key: String in fields:
		if fields[key].get("shown", false):
			var text := MadeLists.field_text(fields[key], field(key))
			if text:
				result.append("%s: %s" % [fields[key]["name"], text])
	return result
