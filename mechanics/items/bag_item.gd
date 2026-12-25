@tool
class_name BagItem
extends Resource
## Something the player can carry. The file name is the key: res://items/flower.tres -> "flower".
## How many there are is in Game.bag ({"flower": 2}); conditions and changes call it "item:flower".

const FOLDER := "res://items/"

@export var name := "New item"
@export var icon: Texture2D
@export_range(0, 100000, 1, "or_greater") var price := 10


func id() -> String:
	return resource_path.get_file().get_basename()


static func read(key: String) -> BagItem:
	var path := FOLDER + key + ".tres"
	return load(path) as BagItem if key and ResourceLoader.exists(path) else null


static func all() -> Dictionary[String, BagItem]:
	var result: Dictionary[String, BagItem] = {}
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in ResourceLoader.list_directory(FOLDER):
			var def := load(FOLDER + file) as BagItem if file.ends_with(".tres") else null
			if def:
				result[file.get_basename()] = def
	return result
