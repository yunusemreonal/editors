@tool
class_name TechLibrary
## Reads the technologies and everything they can unlock from folders. Used by the game and by the Tech screen of the editor.

const TECHS := "res://mechanics/research/techs/"
## What can be unlocked: start of the key -> [folder, group name]. A new kind of thing: add a line here.
const THINGS := {
	"machine:": ["res://mechanics/factory/machines/", "Machines"],
	"building:": ["res://mechanics/factory/buildings/", "Buildings"],
	"unit:": ["res://mechanics/army/units/", "Units"],
}


## Key -> TechDef
static func techs() -> Dictionary:
	return _folder(TECHS)


static func _folder(folder: String) -> Dictionary:
	var result := {}
	if DirAccess.dir_exists_absolute(folder):
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with(".tres"):
				result[file.get_basename()] = load(folder + file)
	return result


## [{key, title, icon, group}]
static func things() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for start: String in THINGS:
		var files := _folder(THINGS[start][0])
		for key: String in files:
			result.append({"key": start + key, "title": name_of(files[key]), "icon": files[key].get("icon"), "group": THINGS[start][1]})
	return result


## File of a thing ("unit:cannon"); null if it was deleted.
static func thing(key: String) -> Resource:
	for start: String in THINGS:
		if key.begins_with(start):
			var path: String = THINGS[start][0] + key.trim_prefix(start) + ".tres"
			return load(path) if ResourceLoader.exists(path) else null
	return null


static func title_of(key: String) -> String:
	var found := thing(key)
	return name_of(found) if found else key


## Units write their level behind the name.
static func name_of(file: Resource) -> String:
	return file.title() if file.has_method("title") else str(file.get("name"))


## Everything that must be known before this one, in an order that can be researched; itself is last.
static func path_to(key: String, all: Dictionary) -> Array[String]:
	var result: Array[String] = []
	_walk(key, all, result, {})
	return result


static func _walk(key: String, all: Dictionary, result: Array[String], seen: Dictionary) -> void:
	if seen.has(key) or not all.has(key):
		return
	seen[key] = true
	for need: String in all[key].needs:
		_walk(need, all, result, seen)
	result.append(key)
