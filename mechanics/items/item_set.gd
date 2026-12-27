@tool
class_name ItemSet
extends Resource
## Items that belong together: the more of them are worn, the more they give.
## The file name is its key: res://sets/iron.tres -> "iron". Which items belong to it is written in the items.

const FOLDER := "res://sets/"

@export var name := "New set"
@export var color := Color("#e8c05c")
## SetStep
@export var steps: Array[Resource] = []


func id() -> String:
	return resource_path.get_file().get_basename()


static func read(key: String) -> ItemSet:
	var path := FOLDER + key + ".tres"
	return load(path) as ItemSet if key and ResourceLoader.exists(path) else null


static func all() -> Dictionary[String, ItemSet]:
	var result: Dictionary[String, ItemSet] = {}
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in ResourceLoader.list_directory(FOLDER):
			var def := load(FOLDER + file) as ItemSet if file.ends_with(".tres") else null
			if def:
				result[file.get_basename()] = def
	return result


## The items that belong to it: keys.
func pieces() -> PackedStringArray:
	var result := PackedStringArray()
	var items := GearItem.everything()
	for key in items:
		if items[key].set_key == id():
			result.append(key)
	return result
