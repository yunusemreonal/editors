## The kit side of the game's store: binding to the interface, notices, save / load.
## The values themselves are not here; they are @export variables in the project's res://game/values.gd.
## That file extends this script and is reachable everywhere as "Game":
##     Game.gold += 50               → the interface updates by itself
##     if Game.spend("gold", 100):   → spends and returns true if there is enough
##     Game.notify("Building done", "The market is ready.")
##     Game.save_game(1) / Game.load_game(1)
##     Game.reset()                  → every value returns to its start (new game)
## For values whose name is only known while playing: Game.get_value(name), Game.set_value(name, 300), Game.add(name, 50)
extends Node

## A value changed.
signal changed(key: String, value: Variant)
## A save was loaded.
signal loaded(slot: int)

const SCRIPT := "res://game/values.gd"
const SCENE := "res://game/values.tscn"
const THEME := "res://ui/theme.tres"
const ICONS := "res://addons/ui_kit/icons/"
const NOTICE := "res://addons/ui_kit/parts/notice.tscn"
## Windows join this group; whether they are open or closed is kept in the save.
const WINDOWS := "game_window"

## Names of the values written as variables.
var _names := PackedStringArray()
## How they were when the game started.
var _start := {}
## Last announced state; direct changes such as "Game.money = 5" are noticed with this.
var _seen := {}
## Values without a variable, added while playing (for example the total of each item).
var _values := {}
var _notices: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for property: Dictionary in get_property_list():
		if _is_value(property):
			var key: String = property["name"]
			_names.append(key)
			_start[key] = _copy(get(key))
			_seen[key] = _copy(get(key))


func _process(_delta: float) -> void:
	for key in _names:
		_announce(key)


static func _is_value(property: Dictionary) -> bool:
	return property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not property["name"].begins_with("_")


static func _copy(value: Variant) -> Variant:
	return value.duplicate(true) if value is Array or value is Dictionary else value


static func _same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b


## Emits changed if the variable has changed since the last announcement.
func _announce(key: String) -> void:
	var now: Variant = get(key)
	if _same(now, _seen[key]):
		return
	_seen[key] = _copy(now)
	changed.emit(key, now)


## For the editor: the values in the values file and their starts (as changed in the scene, if they were).
## [{name, title, icon, value, computed}]; computed: not @export, the game fills it in.
static func list() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not ResourceLoader.exists(SCRIPT):
		return result
	var script := load(SCRIPT) as Script
	if script == null:
		return result
	var overrides := {}
	if ResourceLoader.exists(SCENE):
		var state := (ResourceLoader.load(SCENE, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).get_state()
		for i in state.get_node_property_count(0):
			overrides[str(state.get_node_property_name(0, i))] = state.get_node_property_value(0, i)
	var looks: Dictionary = script.get_script_constant_map().get("LOOKS", {})
	for property: Dictionary in script.get_script_property_list():
		if not _is_value(property):
			continue
		var key: String = property["name"]
		var value: Variant = overrides.get(key, script.get_property_default_value(key))
		var look: Dictionary = looks.get(key, {})
		result.append({"name": key, "title": look.get("title", key.capitalize()), "icon": look.get("icon", ""),
			"value": 0 if value == null else value, "computed": not property["usage"] & PROPERTY_USAGE_EDITOR})
	return result


## For the editor: the start of a single value.
static func start_value(key: String, default: Variant = 0) -> Variant:
	for item in list():
		if item["name"] == key:
			return item["value"]
	return default


## Value names separated by commas; for the pick list in the Inspector.
static func names_hint() -> String:
	var names := PackedStringArray([""])
	for item in list():
		names.append(item["name"])
	return ",".join(names)


## Icon name ("money") or file path → picture.
static func load_icon(key: Variant) -> Texture2D:
	if key is Texture2D:
		return key
	if not key is String or key == "":
		return null
	var file: String = key if key.begins_with("res://") else ICONS + key + ".svg"
	return load(file) as Texture2D if ResourceLoader.exists(file) else null


func get_value(key: String, default: Variant = 0) -> Variant:
	return get(key) if _names.has(key) else _values.get(key, default)


func has_value(key: String) -> bool:
	return _names.has(key) or _values.has(key)


## A name without a variable creates a new value.
func set_value(key: String, new_value: Variant) -> void:
	if _names.has(key):
		set(key, new_value)
		_announce(key)
		return
	if _values.has(key) and _same(_values[key], new_value):
		return
	_values[key] = new_value
	changed.emit(key, new_value)


## A negative amount lowers it.
func add(key: String, amount: float) -> void:
	if not _check(key):
		return
	var now: Variant = get_value(key)
	var sum: float = float(now) + amount
	set_value(key, int(sum) if now is int and is_equal_approx(sum, roundf(sum)) else sum)


func can_afford(key: String, amount: float) -> bool:
	return _check(key) and float(get_value(key)) >= amount


## Spends and returns true if there is enough; otherwise does nothing.
func spend(key: String, amount: float) -> bool:
	if not can_afford(key, amount):
		return false
	add(key, -amount)
	return true


## Does not let a misspelled name pass silently, gives an error.
func _check(key: String) -> bool:
	if has_value(key):
		return true
	push_error("Game: there is no value named \"%s\". Check the name or add it to %s." % [key, SCRIPT])
	return false


## Returns every value to how it was when the game started. Call it when a new game begins.
func reset() -> void:
	_values.clear()
	for key in _names:
		set_value(key, _copy(_start[key]))


## Shown names and icons (values.gd > LOOKS).
func _looks() -> Dictionary:
	return get_script().get_script_constant_map().get("LOOKS", {})


## Name of the value on screen ("gold" → "Gold").
func title_of(key: String) -> String:
	return _looks().get(key, {}).get("title", key.capitalize() if _names.has(key) else key)


func icon_of(key: String) -> Texture2D:
	return load_icon(_looks().get(key, {}).get("icon", ""))


## All values (a copy).
func all_values() -> Dictionary:
	var all := _values.duplicate(true)
	for key in _names:
		all[key] = _copy(get(key))
	return all


# --- Notices ------------------------------------------------------------------


## Shows a short message at the bottom right; it disappears after a few seconds.
func notify(title_text: String, text := "", icon_name: Variant = "", duration := 4.0) -> Control:
	if _notices == null or not is_instance_valid(_notices):
		var layer := CanvasLayer.new()
		layer.layer = 90
		layer.name = "Notices"
		add_child(layer)
		var screen := Control.new()
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(THEME):
			screen.theme = load(THEME)
		layer.add_child(screen)
		_notices = VBoxContainer.new()
		_notices.alignment = BoxContainer.ALIGNMENT_END
		_notices.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_notices.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
		_notices.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_notices.grow_vertical = Control.GROW_DIRECTION_BEGIN
		screen.add_child(_notices)
	var card := (load(NOTICE) as PackedScene).instantiate() as Control
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.position = Vector2.ZERO
	card.size_flags_horizontal = Control.SIZE_SHRINK_END
	var title := card.find_child("Title", true, false) as Label
	if title:
		title.text = title_text
	var words := card.find_child("Text", true, false) as Label
	if words:
		words.text = text
		words.visible = text != ""
	var picture := card.find_child("Icon", true, false) as TextureRect
	if picture and icon_name:
		picture.texture = load_icon(icon_name)
	# In a game drawn at a low resolution (640×360) the usual size would cover half of the screen.
	if get_viewport().get_visible_rect().size.x < 900.0:
		for part: Label in [title, words]:
			if part:
				part.add_theme_font_size_override("font_size", 10 if part == title else 8)
		if words:
			words.custom_minimum_size.x = 96
		if picture:
			picture.custom_minimum_size = Vector2(16, 16)
	_notices.add_child(card)
	card.modulate.a = 0.0
	var tween := card.create_tween()
	tween.tween_property(card, "modulate:a", 1.0, 0.2)
	tween.tween_interval(duration)
	tween.tween_property(card, "modulate:a", 0.0, 0.4)
	tween.tween_callback(card.queue_free)
	return card


# --- Save / load --------------------------------------------------------------


static func save_file(slot: int) -> String:
	return "user://save_%d.json" % slot


func has_save(slot := 1) -> bool:
	return FileAccess.file_exists(save_file(slot))


## What is saved: values listed in LOOKS and values changed since the game started. Settings that never changed are left out;
## so if you change a cost later, the new one also applies to old saves.
func _saved_values() -> Dictionary:
	var result := _values.duplicate(true)
	for key in _names:
		if _looks().has(key) or not _same(get(key), _start[key]):
			result[key] = _copy(get(key))
	return result


## Stores the values and which windows are open. extra: your own data (a dictionary).
func save_game(slot := 1, extra := {}) -> bool:
	var windows := {}
	for window in get_tree().get_nodes_in_group(WINDOWS):
		if window is CanvasItem and window.is_inside_tree():
			windows[str(window.get_path())] = window.visible
	var data := {"values": _saved_values(), "windows": windows, "extra": extra, "time": Time.get_datetime_string_from_system()}
	var file := FileAccess.open(save_file(slot), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	return true


## Loads a save. Returns the "extra" dictionary you gave when saving; null if there is no save.
func load_game(slot := 1) -> Variant:
	if not has_save(slot):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_file(slot)))
	if not data is Dictionary:
		return null
	var saved: Dictionary = data.get("values", {})
	# A value missing from the save returns to its start.
	for key in _names:
		if not saved.has(key):
			set_value(key, _copy(_start[key]))
	for key: String in saved:
		var value: Variant = saved[key]
		# JSON reads every number as a decimal; turn whole ones back into integers.
		if value is float and is_equal_approx(value, roundf(value)) and (get_value(key) is int or not has_value(key)):
			value = int(value)
		set_value(key, value)
	var windows: Dictionary = data.get("windows", {})
	for path: String in windows:
		var window := get_node_or_null(path)
		if window is CanvasItem:
			window.visible = windows[path]
	loaded.emit(slot)
	return data.get("extra", {})


## Time of the save ("2026-12-18T16:20:00"); "" if there is none.
func save_time(slot := 1) -> String:
	if not has_save(slot):
		return ""
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_file(slot)))
	return data.get("time", "") if data is Dictionary else ""
