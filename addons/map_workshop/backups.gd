@tool
extends RefCounted
## Timestamped backups of the map. They live in the user folder so that they do not fill the project
## or get into the game. The original map file is never touched.

const MapData = preload("map_data.gd")
## Number of newest backups kept per map.
const KEEP := 10
const STAMP_LENGTH := 19

## Separated by the project's location so that backups of two projects with the same name do not mix.
var folder := "user://map_backups".path_join(ProjectSettings.globalize_path("res://").md5_text().left(8))
## Minutes. 0: automatic backup is off.
var interval := 3:
	set(value):
		interval = value
		_store("setting", "minutes", value)

var _state := ConfigFile.new()


func _init(where := "") -> void:
	if where:
		folder = where
	_state.load(_state_path())
	interval = _state.get_value("setting", "minutes", 3)


func _state_path() -> String:
	return folder.path_join("state.cfg")


func _store(section: String, key: String, value: Variant) -> void:
	if _state.has_section_key(section, key) and _state.get_value(section, key) == value:
		return
	_state.set_value(section, key, value)
	DirAccess.make_dir_recursive_absolute(folder)
	_state.save(_state_path())


## source: the map's own file (empty if never saved). Returns OK if there is no error.
func write(map: MapData, source: String) -> Error:
	DirAccess.make_dir_recursive_absolute(folder)
	var title := source.get_file().get_basename() if source else "Untitled map"
	var stamp := Time.get_datetime_string_from_system().replace("T", "_").replace(":", "-")
	var file := folder.path_join("%s__%s.res" % [title, stamp])
	# If it crashes while writing, a half file must not pass for a backup: write to a temporary name first.
	var draft := folder.path_join("writing.res")
	map.pack()
	var error := ResourceSaver.save(map, draft, ResourceSaver.FLAG_COMPRESS)
	if error == OK:
		error = DirAccess.rename_absolute(draft, file)
	if error != OK:
		return error
	_state.set_value("source", file.get_file(), source)
	_store("state", "unsaved", file.get_file())
	var siblings := all().filter(func(entry: Dictionary) -> bool: return entry["title"] == title)
	for entry: Dictionary in siblings.slice(KEEP):
		remove(entry["file"])
	return OK


## Newest to oldest: [{file, title, time (text), source}]
func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(folder):
		return result
	for file in DirAccess.get_files_at(folder):
		var base := file.get_basename()
		if file.get_extension() != "res" or base.length() < STAMP_LENGTH + 3 or base[-STAMP_LENGTH - 1] != "_":
			continue
		var stamp := base.right(STAMP_LENGTH)
		result.append({
			"file": file, "title": base.left(-STAMP_LENGTH - 2), "stamp": stamp,
			"time": "%s.%s.%s %s:%s" % [stamp.substr(8, 2), stamp.substr(5, 2), stamp.left(4), stamp.substr(11, 2), stamp.substr(14, 2)],
			"source": _state.get_value("source", file, ""),
		})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["stamp"] > b["stamp"])
	return result


## The map in the backup; null if the file is damaged.
func read(file: String) -> MapData:
	var path := folder.path_join(file)
	if not FileAccess.file_exists(path):
		return null
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as MapData
	return loaded if loaded and loaded.is_valid() else null


func remove(file: String) -> void:
	DirAccess.remove_absolute(folder.path_join(file))
	if _state.has_section_key("source", file):
		_state.erase_section_key("source", file)
		_state.save(_state_path())


## The map was saved or left on purpose: nothing to ask about at startup.
func settle() -> void:
	_store("state", "unsaved", "")


## The unsaved backup left from the last session; an empty dictionary if none.
func unsaved() -> Dictionary:
	var file: String = _state.get_value("state", "unsaved", "")
	for entry in all():
		if entry["file"] == file:
			return entry
	return {}
