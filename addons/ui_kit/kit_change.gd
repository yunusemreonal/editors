@tool
## Changing the lists of the Definitions window from other places of the editors: right click menus, "Keep as..." buttons.
extends RefCounted


## The file of a list; made from the built-in records at the first change.
static func own(list: Dictionary) -> DefinitionList:
	var kept := MadeLists.file(list["file"]) as DefinitionList
	if kept == null:
		kept = DefinitionList.new()
		kept.records = list["first"].duplicate(true)
		DirAccess.make_dir_recursive_absolute(MadeLists.FOLDER)
		var path := MadeLists.path_of(list["file"])
		ResourceSaver.save(kept, path)
		kept.take_over_path(path)
		MadeLists.keep(list["file"], kept)
		if Engine.is_editor_hint():
			EditorInterface.get_resource_filesystem().scan()
	return kept


static func save(list: Dictionary) -> void:
	ResourceSaver.save(own(list), MadeLists.path_of(list["file"]))


## A key nothing has yet: "Fire icon" -> "fire_icon", "fire_icon_2"...
static func free_key(list: Dictionary, title: String) -> String:
	var plain := ""
	for letter in title.strip_edges().to_lower():
		plain += letter if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") else "_"
	while plain.contains("__"):
		plain = plain.replace("__", "_")
	plain = plain.trim_prefix("_").trim_suffix("_")
	if plain.is_empty():
		plain = "new"
	var key := plain
	var number := 2
	while MadeLists.has(list, key):
		key = "%s_%d" % [plain, number]
		number += 1
	return key


## Adds a record or replaces it; returns its key.
static func put(list: Dictionary, record: Dictionary, key := "") -> String:
	if key.is_empty():
		key = free_key(list, record.get("name", "new"))
	own(list).records[key] = record
	save(list)
	return key


static func set_in(list: Dictionary, key: String, column: String, value: Variant) -> void:
	own(list).records[key][column] = value
	save(list)


static func erase(list: Dictionary, key: String) -> void:
	own(list).records.erase(key)
	save(list)


## Puts a record before another one ("" for the end).
static func move(list: Dictionary, key: String, before: String) -> void:
	var kept := own(list)
	var keys: Array = kept.records.keys()
	keys.erase(key)
	keys.insert(keys.find(before) if before in keys else keys.size(), key)
	kept.records = DefinitionList.in_order(kept.records, keys)
	save(list)
