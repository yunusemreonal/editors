@tool
extends RefCounted
## Shared themes of the project and the default theme of new maps. Each map also carries its themes
## inside itself; this file is not needed in the game.

const MapData = preload("map_data.gd")

var file := "res://maps/themes.cfg"
var default_theme := "classic"
## Themes defined or changed in the project.
var themes := {}
## Last known themes of the map; to find the difference and write it to the shared file.
var _known := {}


func _init(where := "") -> void:
	if where:
		file = where
	var config := ConfigFile.new()
	if config.load(file) == OK:
		default_theme = config.get_value("setting", "default", "classic")
		themes = config.get_value("setting", "themes", {})


func _save() -> void:
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	var config := ConfigFile.new()
	config.set_value("setting", "default", default_theme)
	config.set_value("setting", "themes", themes)
	config.save(file)


## Adds the shared themes to the opened map. The map's own themes and choice are kept;
## a map that never had a theme chosen gets the default.
func join(map: MapData) -> void:
	var fresh := map.theme.is_empty()
	for key: String in themes:
		if fresh or not map.themes.has(key):
			map.themes[key] = themes[key].duplicate(true)
	if fresh:
		map.theme = default_theme if map.themes.has(default_theme) else map.themes.keys()[0]
	_known = map.themes.duplicate(true)


## Writes themes added, changed or deleted in the map to the shared file.
func follow(map: MapData) -> void:
	if map.themes == _known:
		return
	for key: String in map.themes:
		if map.themes[key] != _known.get(key):
			themes[key] = map.themes[key].duplicate(true)
	for key: String in _known:
		if not map.themes.has(key):
			themes.erase(key)
	_known = map.themes.duplicate(true)
	_save()


func set_default(key: String, record: Dictionary) -> void:
	default_theme = key
	themes[key] = record.duplicate(true)
	_save()
