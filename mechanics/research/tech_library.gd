@tool
class_name TechLibrary
## Reads the technologies and everything they can unlock. Used by the game and by the Tech screen of the editor.
## Kinds of things to unlock: Tech > Definitions > Kinds of things to unlock.

const TECHS := TechDef.FOLDER


## Key -> TechDef
static func techs() -> Dictionary:
	return MadeLists.things_in(TECHS)


## The list a kind of thing comes from ("res://script.gd:NAME"); empty if it has a folder.
static func _list_of(kind: String) -> Dictionary:
	return MadeLists.list_at(MadeLists.value(ResearchLists.UNLOCKS, kind, "list"))


## [{key, title, icon, group}]
static func things() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for kind: String in MadeLists.records(ResearchLists.UNLOCKS):
		var group := MadeLists.title(ResearchLists.UNLOCKS, kind)
		var list := _list_of(kind)
		if list:
			for key: String in MadeLists.records(list):
				result.append({"key": kind + ":" + key, "title": MadeLists.title(list, key), "icon": MadeLists.picture(list, key), "group": group})
		else:
			var files := MadeLists.things_in(MadeLists.value(ResearchLists.UNLOCKS, kind, "folder"))
			for key: String in files:
				result.append({"key": kind + ":" + key, "title": name_of(files[key]), "icon": files[key].get("icon"), "group": group})
	return result


## {title, icon} of "unit:cannon"; empty if it was deleted.
static func look(thing_key: String) -> Dictionary:
	var kind := thing_key.get_slice(":", 0)
	var key := thing_key.trim_prefix(kind + ":")
	if not MadeLists.has(ResearchLists.UNLOCKS, kind) or key == thing_key:
		return {}
	var list := _list_of(kind)
	if list:
		return {"title": MadeLists.title(list, key), "icon": MadeLists.picture(list, key)} if MadeLists.has(list, key) else {}
	var file := thing(thing_key)
	return {"title": name_of(file), "icon": file.get("icon")} if file else {}


## File of a thing ("unit:cannon"); null if it was deleted or comes from a list.
static func thing(thing_key: String) -> Resource:
	var kind := thing_key.get_slice(":", 0)
	var folder: String = MadeLists.value(ResearchLists.UNLOCKS, kind, "folder")
	var path := folder.path_join(thing_key.trim_prefix(kind + ":") + ".tres")
	return load(path) if folder and ResourceLoader.exists(path) else null


static func title_of(key: String) -> String:
	return look(key).get("title", key)


## Units write their level behind the name.
static func name_of(file: Resource) -> String:
	return file.title() if file.has_method("title") else str(file.get("name"))


## What must be known before this one, in an order that can be researched; itself is last.
## Where only some of its needs are enough, those that are known count first, then those written first.
static func path_to(key: String, all: Dictionary, known := {}) -> Array[String]:
	var result: Array[String] = []
	_walk(key, all, known, result, {})
	return result


static func _walk(key: String, all: Dictionary, known: Dictionary, result: Array[String], seen: Dictionary) -> void:
	if seen.has(key) or not all.has(key):
		return
	seen[key] = true
	for need in needs_of(key, all, known):
		_walk(need, all, known, result, seen)
	result.append(key)


## The needs that count for the way to it.
static func needs_of(key: String, all: Dictionary, known := {}) -> Array:
	var needs: Array = all[key].needs.filter(func(need: String) -> bool: return all.has(need))
	var enough: int = all[key].needs_count
	if enough <= 0 or enough >= needs.size():
		return needs
	var have := needs.filter(func(need: String) -> bool: return known.has(need))
	return (have + needs.filter(func(need: String) -> bool: return not known.has(need))).slice(0, enough)


## Does it need the other one, directly or through others? Every need counts.
static func depends_on(key: String, other: String, all: Dictionary, seen := {}) -> bool:
	if key == other:
		return true
	if seen.has(key) or not all.has(key):
		return false
	seen[key] = true
	return all[key].needs.any(func(need: String) -> bool: return depends_on(need, other, all, seen))
