@tool
class_name MadeLists
## Lists and forms the maker can change in the "Definitions..." window of an editor.
##
## A list is described by a constant dictionary next to the rules that use it:
##     const ITEM_KINDS := {"file": "item_kinds", "title": "Kinds of items", "first": {...}, "columns": [...]}
##     MadeLists.value(ITEM_KINDS, "raw", "pulled")
## Until something is changed the list is the one in the constant; after that it is res://definitions/<file>.tres.

const FOLDER := "res://definitions/"
## Kinds of own fields: key -> [title, value a new field starts with]
const FIELD_TYPES := {
	"number": ["Number", 0.0], "text": ["Text", ""], "long": ["Long text", ""], "flag": ["Yes / no", false],
	"choice": ["One of a list", ""], "tags": ["Several of a list", []], "color": ["Color", Color.WHITE],
	"picture": ["Picture", null], "sound": ["Sound", null], "scene": ["Scene", null], "thing": ["Another thing", ""],
	"heading": ["Heading (only a line in the form)", null],
}

static var _files := {}


# --- Lists --------------------------------------------------------------------


static func records(list: Dictionary) -> Dictionary:
	var kept := file(list["file"]) as DefinitionList
	return kept.records if kept else list["first"]


static func record(list: Dictionary, key: String) -> Dictionary:
	return records(list).get(key, {})


static func has(list: Dictionary, key: String) -> bool:
	return records(list).has(key)


static func title(list: Dictionary, key: String) -> String:
	return str(record(list, key).get("name", key.capitalize()))


## One column of a record; the start of the column if the record says nothing about it.
static func value(list: Dictionary, key: String, column: String) -> Variant:
	var one := record(list, key)
	return one[column] if one.has(column) else column_of(list, column).get("start")


static func column_of(list: Dictionary, column: String) -> Dictionary:
	for each: Dictionary in list.get("columns", []):
		if each["key"] == column:
			return each
	return {}


## Keys of the records for which this column is on: keys_with(ITEM_KINDS, "pulled")
static func keys_with(list: Dictionary, column: String) -> Array:
	return records(list).keys().filter(func(key: String) -> bool: return true if value(list, key, column) else false)


static func picture(list: Dictionary, key: String, column := "icon") -> Texture2D:
	return as_picture(value(list, key, column))


## A list by the place of its constant ("res://my_lists.gd:SPELLS"); empty if there is none.
static func list_at(place: String) -> Dictionary:
	var at := place.rfind(":")
	if at < 7 or not ResourceLoader.exists(place.left(at)):
		return {}
	var found: Variant = (load(place.left(at)) as Script).get_script_constant_map().get(place.substr(at + 1))
	return found if found is Dictionary and found.has("file") else {}


## A picture can be kept as a file name or as the picture itself.
static func as_picture(from: Variant) -> Texture2D:
	if from is String:
		return load(from) as Texture2D if from and ResourceLoader.exists(from) else null
	return from as Texture2D


# --- Forms and own fields -----------------------------------------------------


static func form(kind: String) -> FormLayout:
	var kept := file("form_" + kind.to_snake_case()) as FormLayout
	return kept if kept else FormLayout.new()


static func form_of(thing: Resource) -> FormLayout:
	return form(kind_of(thing))


## "ItemDef"
static func kind_of(thing: Resource) -> String:
	return thing.get_script().get_global_name()


## The value of an own field when a thing says nothing about it.
static func start_of(field: Dictionary) -> Variant:
	if field.is_empty():
		return null
	return field.get("start", FIELD_TYPES[field["type"]][1])


## The value of an own field in words, for the player.
static func field_text(field: Dictionary, now: Variant) -> String:
	match field["type"]:
		"flag":
			return "yes" if now else "no"
		"number":
			return (String.num(now, 2).trim_suffix(".0") + " " + field.get("unit", "")).strip_edges()
		"choice":
			return str(field.get("options", {}).get(now, now))
		"tags":
			return ", ".join(PackedStringArray(now.map(func(key: String) -> String: return str(field.get("options", {}).get(key, key)))))
		"thing":
			var other := thing(field.get("of", ""), str(now))
			return str(other.get("name")) if other else ""
		"text", "long":
			return str(now)
	return ""


# --- Things made in the editors -----------------------------------------------


## Class name -> folder of its files, for every kind of thing that is made in an editor (its script has a FOLDER).
static func folders() -> Dictionary:
	var result := {}
	for each: Dictionary in ProjectSettings.get_global_class_list():
		if each["language"] == &"GDScript":
			var script := load(each["path"]) as Script
			var folder: Variant = script.get_script_constant_map().get("FOLDER") if script else null
			if folder is String:
				result[str(each["class"])] = folder
	return result


## All things of a kind: key -> resource.
static func things(kind: String) -> Dictionary:
	return things_in(folders().get(kind, ""))


static func things_in(folder: String) -> Dictionary:
	var kept := _kept()
	if kept.has(folder):
		return kept[folder].duplicate()
	var result := {}
	if folder and DirAccess.dir_exists_absolute(folder):
		for name in ResourceLoader.list_directory(folder):
			if name.get_extension() == "tres":
				var made := load(folder.path_join(name))
				if made:
					result[name.get_basename()] = made
	if _is_game():
		kept[folder] = result.duplicate()
	return result


## The thing in a file; null if there is none.
static func thing_at(path: String) -> Resource:
	var kept := _kept()
	if kept.has(path):
		return kept[path]
	var made := load(path) if ResourceLoader.exists(path) else null
	if made and _is_game():
		kept[path] = made
	return made


## While the game runs nobody changes the files, so what was read stays in memory: asking again in every frame costs nothing.
static func _is_game() -> bool:
	return not Engine.is_editor_hint() and Engine.get_main_loop() != null


static func _kept() -> Dictionary:
	if not _is_game():
		return {}
	var tree := Engine.get_main_loop()
	if not tree.has_meta(&"made_things"):
		tree.set_meta(&"made_things", {})
	return tree.get_meta(&"made_things")


## Resources of a class that have no file of their own, wherever they are inside things (a change inside an event...):
## [[resource, the thing it is in], ...]
static func inside(kind: String) -> Array:
	var result := []
	for folder: String in folders().values():
		for made: Resource in things_in(folder).values():
			_look_inside(made, made, kind, result)
	return result


static func _look_inside(from: Resource, owner: Resource, kind: String, result: Array) -> void:
	for property in from.get_property_list():
		if not (property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["usage"] & PROPERTY_USAGE_STORAGE):
			continue
		var now: Variant = from.get(property["name"])
		for each: Variant in now if now is Array else [now]:
			if each is Resource and each.get_script() and (each.resource_path == "" or "::" in each.resource_path):
				if kind_of(each) == kind:
					result.append([each, owner])
				_look_inside(each, owner, kind, result)


static func thing(kind: String, key: String) -> Resource:
	var path := str(folders().get(kind, "")).path_join(key + ".tres")
	return load(path) if key and ResourceLoader.exists(path) else null


# --- Files --------------------------------------------------------------------


static func path_of(name: String) -> String:
	return FOLDER + name + ".tres"


## The changed list or form; null if it still is as it came.
static func file(name: String) -> Resource:
	if not _files.has(name):
		_files[name] = load(path_of(name)) if ResourceLoader.exists(path_of(name)) else null
	return _files[name]


## For the editors: a file that was just made. It is kept here, so changes to it are not lost.
static func keep(name: String, made: Resource) -> void:
	_files[name] = made


## For the editors, after a file was made or taken away.
static func forget() -> void:
	_files.clear()
