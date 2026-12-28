@tool
extends Window
## Everything an editor takes for granted, to be changed: its lists (kinds, groups, conveyors...), the rows of its forms
## with own fields, and templates. What is shown comes from the definition_source.gd of the editor.

## Something was changed; the editor should show itself again.
signal changed

const Source = preload("definition_source.gd")
const Icons = preload("kit_icons.gd")
const TITLE_COLOR := Color("#f2d27a")
const Store = preload("res://addons/ui_kit/scripts/store.gd")
const TEMPLATES := MadeLists.FOLDER + "templates/"
## Kinds of own fields that are picked from the files of the project.
const PICKED := {"picture": "Texture2D", "sound": "AudioStream", "scene": "PackedScene"}

var source: Source

var _unit := 1.0
var _tabs: TabBar
var _about: Label
var _list: ItemList
var _new_name: LineEdit
var _new_type: OptionButton
var _add_button: Button
var _side: VBoxContainer
var _form: VBoxContainer
var _message: Label
var _undo_button: Button
var _redo_button: Button
var _question: ConfirmationDialog
var _icon_maker: Icons
## What each tab shows: ["list", list] / ["form", class name] / ["numbers"] / ["templates"]
var _pages: Array[Array] = []
var _keys: Array = []
var _selected := ""
var _history: Array[Dictionary] = []
var _future: Array[Dictionary] = []


func _init() -> void:
	title = "Definitions"
	visible = false
	min_size = Vector2i(560, 360)
	close_requested.connect(hide)


func _ready() -> void:
	_unit = EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	var back := PanelContainer.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, roundi(8 * _unit))
	back.add_child(margin)
	var root := VBoxContainer.new()
	margin.add_child(root)
	var top := HBoxContainer.new()
	root.add_child(top)
	_tabs = TabBar.new()
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.clip_tabs = true
	_tabs.tab_changed.connect(func(_at: int) -> void:
		_selected = ""
		refresh())
	top.add_child(_tabs)
	_undo_button = _button(top, "Undo", undo)
	_redo_button = _button(top, "Redo", redo)
	_about = _note(root, "")
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", roundi(14 * _unit))
	root.add_child(body)
	_side = VBoxContainer.new()
	_side.custom_minimum_size.x = 250 * _unit
	body.add_child(_side)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.fixed_icon_size = Vector2i(Vector2(18, 18) * _unit)
	_list.item_selected.connect(func(at: int) -> void:
		_selected = _keys[at]
		_build_form())
	_list.set_drag_forwarding(_drag, _can_drop, _drop)
	_side.add_child(_list)
	var add_row := HFlowContainer.new()
	_side.add_child(add_row)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New name"
	_new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_name.custom_minimum_size.x = 120 * _unit
	_new_name.text_submitted.connect(func(_text: String) -> void: add_typed())
	add_row.add_child(_new_name)
	_new_type = OptionButton.new()
	for type: String in MadeLists.FIELD_TYPES:
		_new_type.add_item(MadeLists.FIELD_TYPES[type][0])
	add_row.add_child(_new_type)
	_add_button = _button(add_row, "Add", add_typed)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	body.add_child(scroll)
	_form = VBoxContainer.new()
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_form)
	_message = Label.new()
	_message.add_theme_color_override("font_color", TITLE_COLOR)
	root.add_child(_message)
	_question = ConfirmationDialog.new()
	add_child(_question)


func _shortcut_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.ctrl_pressed and event.keycode in [KEY_Z, KEY_Y]:
		if event.keycode == KEY_Y or event.shift_pressed:
			redo()
		else:
			undo()
		set_input_as_handled()


## tab: the file of a list, the class name of a form, "templates" or "" for the first one.
func open(from: Source, tab := "", key := "") -> void:
	source = from
	title = "Definitions · " + from.editor()
	_pages.clear()
	_tabs.set_block_signals(true)
	_tabs.clear_tabs()
	for list in from.lists():
		_pages.append(["list", list])
		_tabs.add_tab(list["title"])
	var forms := from.forms()
	for kind: String in forms:
		_pages.append(["form", kind])
		_tabs.add_tab("Form: " + forms[kind]["title"])
	if from.numbers():
		_pages.append(["numbers"])
		_tabs.add_tab("Numbers")
	_pages.append(["templates"])
	_tabs.add_tab("Templates")
	for at in _pages.size():
		if tab == (_pages[at][1]["file"] if _pages[at][0] == "list" else _pages[at][-1]):
			_tabs.current_tab = at
	_tabs.set_block_signals(false)
	_selected = key
	refresh()
	popup_centered(Vector2i(Vector2(940, 660) * _unit))


func page() -> Array:
	return _pages[_tabs.current_tab]


func say(text: String) -> void:
	_message.text = text


# --- Left side ----------------------------------------------------------------


func refresh() -> void:
	# Never opened yet: Undo can come from elsewhere.
	if _pages.is_empty():
		return
	_message.text = ""
	_undo_button.disabled = _history.is_empty()
	_redo_button.disabled = _future.is_empty()
	var kind: String = page()[0]
	_new_type.visible = kind == "form"
	_new_name.placeholder_text = {"list": "New name", "form": "New field", "numbers": "", "templates": "Name of a new template"}[kind]
	_side.visible = kind != "numbers"
	(_new_name.get_parent() as Control).visible = not (kind == "list" and page()[1].get("fixed", false))
	_add_button.text = "Save" if kind == "templates" else "Add"
	match kind:
		"list":
			_about.text = page()[1].get("about", "")
		"form":
			_about.text = "Rows of the form, from top to bottom: drag them, rename them, take out what your game does not need, add your own fields."
		"numbers":
			_about.text = "What these variables of game/values.gd start with. The same numbers are in the Inspector when game/values.tscn is open."
		_:
			_about.text = "Ready-made definitions. Adding one never changes what is already there."
	_fill_list()
	_build_form()


func _fill_list() -> void:
	_list.clear()
	_keys = []
	match page()[0]:
		"list":
			var list: Dictionary = page()[1]
			for key: String in MadeLists.records(list):
				_add_item(key, MadeLists.title(list, key), _mark_of(list, key))
		"form":
			var layout := MadeLists.form(page()[1])
			var built_in: Dictionary = source.forms()[page()[1]]["rows"]
			for key: String in layout.rows(built_in.keys()):
				var own := layout.fields.has(key)
				var out := key in layout.hidden
				_add_item(key, ("• " if own else "") + row_title(layout, built_in, key) + ("  (taken out)" if out else ""), null)
				if out:
					_list.set_item_custom_fg_color(-1, Color(1, 1, 1, 0.35))
		"numbers":
			pass
		_:
			for template in _templates():
				_add_item(template["title"], template["title"] + ("" if template.has("built_in") else "  (own)"), null)
	if _selected not in _keys:
		_selected = _keys[0] if _keys else ""
	if _selected:
		_list.select(_keys.find(_selected))


static func row_title(layout: FormLayout, built_in: Dictionary, key: String) -> String:
	return layout.fields[key]["name"] if layout.fields.has(key) else layout.titles.get(key, built_in[key])


func _add_item(key: String, text: String, icon: Texture2D) -> void:
	_keys.append(key)
	_list.add_item(text, icon)


## Its picture, or a square of its color.
func _mark_of(list: Dictionary, key: String) -> Texture2D:
	for column: Dictionary in list.get("columns", []):
		if column["type"] == "icon" and MadeLists.picture(list, key, column["key"]):
			return MadeLists.picture(list, key, column["key"])
	for column: Dictionary in list.get("columns", []):
		if column["type"] == "color":
			return swatch(MadeLists.value(list, key, column["key"]), roundi(14 * _unit))
	return null


static func swatch(color: Color, side := 14) -> Texture2D:
	var image := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


func _drag(at: Vector2) -> Variant:
	var from := _list.get_item_at_position(at, true)
	if from < 0 or page()[0] == "templates":
		return null
	var ghost := Label.new()
	ghost.text = _list.get_item_text(from)
	_list.set_drag_preview(ghost)
	return {"row": from, "of": self}


func _can_drop(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("of") == self


func _drop(at: Vector2, data: Variant) -> void:
	var to := _list.get_item_at_position(at)
	if to >= 0:
		move(_keys[data["row"]], to)


## Puts a record or a row at another place.
func move(key: String, to: int) -> void:
	var order := _keys.duplicate()
	order.erase(key)
	order.insert(clampi(to, 0, order.size()), key)
	if order == _keys:
		return
	remember()
	if page()[0] == "list":
		var kept := own_list(page()[1])
		var sorted := {}
		for each: String in order:
			sorted[each] = kept.records[each]
		kept.records = sorted
		_save(kept)
	else:
		var layout := own_form(page()[1])
		layout.order.assign(order)
		_save(layout)
	_selected = key
	refresh()


# --- Adding and deleting ------------------------------------------------------


## "Fast conveyor" -> "fast_conveyor"
static func key_for(text: String) -> String:
	var result := ""
	for letter in text.strip_edges().to_lower():
		result += letter if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") else "_"
	while result.contains("__"):
		result = result.replace("__", "_")
	return result.trim_prefix("_").trim_suffix("_")


func add_typed() -> void:
	var text := _new_name.text.strip_edges()
	if key_for(text).is_empty():
		say("Type a name first.")
		return
	if page()[0] == "templates":
		save_template(text)
	else:
		add(text)
	_new_name.text = ""


## A new record, or a new own field of the kind chosen.
func add(text: String, type := "") -> void:
	var key := key_for(text)
	if page()[0] == "list":
		var list: Dictionary = page()[1]
		if MadeLists.has(list, key):
			say("\"%s\" already exists." % text)
			return
		remember()
		var record := {"name": text}
		for column: Dictionary in list.get("columns", []):
			if column["type"] == "color":
				record[column["key"]] = Color.from_hsv(fmod(MadeLists.records(list).size() * 0.381966, 1.0), 0.45, 0.8)
		var kept := own_list(list)
		kept.records[key] = record
		_save(kept)
	else:
		var built_in: Dictionary = source.forms()[page()[1]]["rows"]
		if MadeLists.form(page()[1]).fields.has(key) or built_in.has(key):
			say("\"%s\" already exists." % text)
			return
		remember()
		var layout := own_form(page()[1])
		layout.fields[key] = {"name": text, "type": type if type else MadeLists.FIELD_TYPES.keys()[_new_type.selected]}
		_save(layout)
	_selected = key
	refresh()
	say("%s added." % text)


func duplicate_record(key: String) -> void:
	var list: Dictionary = page()[1]
	remember()
	var kept := own_list(list)
	var copy: Dictionary = kept.records[key].duplicate(true)
	copy["name"] = MadeLists.title(list, key) + " copy"
	source.duplicated(list, key, copy)
	var to := key_for(copy["name"])
	while kept.records.has(to):
		to += "_2"
	kept.records[to] = copy
	_save(kept)
	_selected = to
	refresh()


## Things that use it get another one, chosen in the question.
func ask_delete(key: String) -> void:
	var list: Dictionary = page()[1]
	if MadeLists.records(list).size() <= list.get("least", 0):
		say("At least %d must remain." % list["least"])
		return
	var used := source.uses(list, key)
	if used.is_empty():
		delete_record(key)
		return
	for connection in _question.confirmed.get_connections():
		_question.confirmed.disconnect(connection["callable"])
	for child in _question.get_children():
		_question.remove_child(child)
		child.queue_free()
	var column := VBoxContainer.new()
	_question.add_child(column)
	_question.title = "Delete %s" % MadeLists.title(list, key)
	_question.ok_button_text = "Delete"
	var names := Source.names_of(used)
	_note(column, "%d use it: %s." % [names.size(), ", ".join(names.slice(0, 8)) + ("..." if names.size() > 8 else "")]).custom_minimum_size.x = 340 * _unit
	var others := MadeLists.records(list).keys().filter(func(each: String) -> bool: return each != key)
	var pick := OptionButton.new()
	pick.add_item("They get none")
	for other: String in others:
		pick.add_item("They get: " + MadeLists.title(list, other))
	pick.select(1 if others else 0)
	column.add_child(pick)
	_question.confirmed.connect(func() -> void: delete_record(key, others[pick.selected - 1] if pick.selected > 0 else ""), CONNECT_ONE_SHOT)
	_question.popup_centered(Vector2i(roundi(380 * _unit), 0))


func delete_record(key: String, instead := "") -> void:
	var list: Dictionary = page()[1]
	var text := MadeLists.title(list, key)
	remember()
	var kept := own_list(list)
	for use: Array in source.uses(list, key):
		if use[0] is Resource:
			_history[-1]["things"].append([use[0], use[1].trim_suffix("="), use[0].get(use[1].trim_suffix("=")), use[3]])
		else:
			for other in source.lists():
				if MadeLists.records(other).values().any(func(record: Dictionary) -> bool: return is_same(record, use[0])):
					own_list(other)
	# Giving a list its own file copies its records, so look again.
	for use: Array in source.uses(list, key):
		Source.change_use(use[0], use[1], use[2] + key, use[2] + instead if instead else "", use[3])
	kept.records.erase(key)
	for other in source.lists():
		if MadeLists.file(other["file"]):
			_save(MadeLists.file(other["file"]))
	refresh()
	say("%s deleted. Undo brings it back." % text)


# --- Files, Undo --------------------------------------------------------------


## The file of a list; made from the built-in records at the first change.
func own_list(list: Dictionary) -> DefinitionList:
	var kept := MadeLists.file(list["file"]) as DefinitionList
	if kept == null:
		kept = DefinitionList.new()
		kept.records = list["first"].duplicate(true)
		_write_new(kept, list["file"])
	return kept


func own_form(kind: String) -> FormLayout:
	var name := "form_" + kind.to_snake_case()
	var kept := MadeLists.file(name) as FormLayout
	if kept == null:
		kept = FormLayout.new()
		_write_new(kept, name)
	return kept


func _write_new(made: Resource, name: String) -> void:
	DirAccess.make_dir_recursive_absolute(MadeLists.FOLDER)
	ResourceSaver.save(made, MadeLists.path_of(name))
	made.take_over_path(MadeLists.path_of(name))
	MadeLists.keep(name, made)
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()


func _save(kept: Resource) -> void:
	ResourceSaver.save(kept, kept.resource_path)
	changed.emit()


## All lists and forms of this editor as they are now. null: as it came.
func _state() -> Dictionary:
	var now := {"lists": {}, "forms": {}, "things": [], "numbers": _numbers()}
	for list in source.lists():
		var kept := MadeLists.file(list["file"]) as DefinitionList
		now["lists"][list["file"]] = kept.records.duplicate(true) if kept else null
	for kind: String in source.forms():
		var name := "form_" + kind.to_snake_case()
		now["forms"][name] = MadeLists.file(name).duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL) if MadeLists.file(name) else null
	return now


func remember() -> void:
	_history.append(_state())
	if _history.size() > 60:
		_history.pop_front()
	_future.clear()


func undo() -> void:
	_step(_history, _future)


func redo() -> void:
	_step(_future, _history)


func _step(from: Array[Dictionary], to: Array[Dictionary]) -> void:
	if from.is_empty():
		return
	var before: Dictionary = from.pop_back()
	var now := _state()
	for change: Array in before["things"]:
		now["things"].append([change[0], change[1], change[0].get(change[1]), change[3]])
		change[0].set(change[1], change[2])
		if change[3] and change[3].resource_path:
			ResourceSaver.save(change[3], change[3].resource_path)
	to.append(now)
	for list in source.lists():
		var kept := MadeLists.file(list["file"]) as DefinitionList
		if kept:
			var records: Variant = before["lists"][list["file"]]
			kept.records = (records if records != null else list["first"]).duplicate(true)
			ResourceSaver.save(kept, kept.resource_path)
	for name: String in before["forms"]:
		var kept := MadeLists.file(name) as FormLayout
		if kept:
			var old: FormLayout = before["forms"][name] if before["forms"][name] else FormLayout.new()
			for property in ["order", "hidden", "titles", "fields", "start"]:
				kept.set(property, old.get(property))
			ResourceSaver.save(kept, kept.resource_path)
	for name: String in before["numbers"]:
		if before["numbers"][name] != now["numbers"].get(name):
			write_number(name, before["numbers"][name])
	refresh()
	changed.emit()


# --- Numbers ------------------------------------------------------------------


## Name -> start, for the variables of this editor that the game has.
func _numbers() -> Dictionary:
	var result := {}
	for value in Store.list():
		if value["name"] in source.numbers() and not value["computed"]:
			result[value["name"]] = value["value"]
	return result


func _build_numbers() -> void:
	var found := _numbers()
	for value in Store.list():
		var name: String = value["name"]
		if not found.has(name):
			continue
		if value["value"] is bool:
			var tick := CheckBox.new()
			tick.button_pressed = value["value"]
			tick.toggled.connect(func(on: bool) -> void: set_number(name, on))
			_row(_form, value["title"], tick, name)
		elif value["value"] is int or value["value"] is float:
			var whole: bool = value["value"] is int
			_row(_form, value["title"], _number(value["value"], -1000000, 1000000, 1.0 if whole else 0.01, func(to: float) -> void:
				set_number(name, int(to) if whole else to)), name)
		elif value["value"] is Vector2:
			var both := HBoxContainer.new()
			for axis in ["x", "y"]:
				both.add_child(_number(value["value"][axis], 0, 10000, 1.0, func(to: float) -> void:
					var now: Vector2 = _numbers()[name]
					now[axis] = to
					set_number(name, now)))
			_row(_form, value["title"], both, name)
		elif value["value"] is Color:
			var color := ColorPickerButton.new()
			color.color = value["value"]
			color.custom_minimum_size = Vector2(60, 28) * _unit
			color.popup_closed.connect(func() -> void: set_number(name, color.color))
			_row(_form, value["title"], color, name)
		elif value["value"] is String:
			var words := LineEdit.new()
			words.text = value["value"]
			words.text_submitted.connect(func(_to: String) -> void: words.release_focus())
			words.focus_exited.connect(func() -> void:
				if words.text != str(_numbers().get(name, words.text)):
					set_number(name, words.text))
			_row(_form, value["title"], words, name)
	if found.is_empty():
		_note(_form, "game/values.gd has none of the variables this editor uses.")


func set_number(name: String, to: Variant) -> void:
	remember()
	write_number(name, to)
	_undo_button.disabled = false
	_redo_button.disabled = true
	changed.emit()


## Writes the start of a variable into the scene of the values, as the Inspector does.
static func write_number(name: String, to: Variant) -> void:
	var lines := FileAccess.get_file_as_string(Store.SCENE).split("\n")
	var node := -1
	for at in lines.size():
		if lines[at].begins_with("[node ") and node < 0:
			node = at
		elif node >= 0 and lines[at].begins_with("["):
			break
		elif node >= 0 and lines[at].begins_with(name + " = "):
			lines.remove_at(at)
			break
	if node < 0:
		return
	var script := load(Store.SCRIPT) as Script
	if script.get_property_default_value(name) != to:
		var place := node + 1
		while place < lines.size() and lines[place].begins_with("script = "):
			place += 1
		lines.insert(place, "%s = %s" % [name, var_to_str(to)])
	var file := FileAccess.open(Store.SCENE, FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()
	if Engine.is_editor_hint():
		if ResourceLoader.has_cached(Store.SCENE):
			ResourceLoader.load(Store.SCENE, "", ResourceLoader.CACHE_MODE_REPLACE)
		if Store.SCENE in EditorInterface.get_open_scenes():
			EditorInterface.reload_scene_from_path(Store.SCENE)


# --- Right side ---------------------------------------------------------------


func _build_form() -> void:
	for child in _form.get_children():
		_form.remove_child(child)
		child.queue_free()
	match page()[0]:
		"list":
			_build_record(page()[1])
		"form":
			_build_row_form(page()[1])
		"numbers":
			_build_numbers()
		_:
			_build_template()


## Changes one thing without building the form again; the box being typed in keeps its focus.
func _set_in(list: Dictionary, key: String, column: String, value: Variant, again := false) -> void:
	remember()
	var kept := own_list(list)
	kept.records[key][column] = value
	_save(kept)
	_fill_list()
	_undo_button.disabled = false
	_redo_button.disabled = true
	if again:
		_build_form.call_deferred()


func _build_record(list: Dictionary) -> void:
	if _selected.is_empty():
		_note(_form, "Nothing here yet. Type a name on the left and press Add.")
		return
	var key := _selected
	_row(_form, "Name", _text(MadeLists.title(list, key), func(text: String) -> void: _set_in(list, key, "name", text)))
	for column: Dictionary in list.get("columns", []):
		if column.has("only") and not MadeLists.value(list, key, column["only"][0]) in column["only"][1]:
			continue
		var now: Variant = MadeLists.value(list, key, column["key"])
		var put := func(value: Variant) -> void: _set_in(list, key, column["key"], value, column.get("again", false))
		_row(_form, column["title"], _box(column, now, put), column.get("tip", ""))
	var used := source.uses(list, key)
	if used or list.get("used_in", []):
		_note(_form, "Used by: " + ", ".join(Source.names_of(used)) if used else "Nothing uses it yet.")
	_note(_form, "Name in code: \"%s\"" % key)
	var actions := HFlowContainer.new()
	_form.add_child(actions)
	if not list.get("fixed", false):
		_button(actions, "Duplicate", duplicate_record.bind(key))
		_button(actions, "Delete", ask_delete.bind(key)).modulate = Color(1, 0.6, 0.55)
	if MadeLists.file(list["file"]) and list["first"].has(key) and MadeLists.record(list, key) != list["first"][key]:
		_button(actions, "As it came", func() -> void:
			remember()
			own_list(list).records[key] = list["first"][key].duplicate(true)
			_save(own_list(list))
			refresh())
	if MadeLists.file(list["file"]) and list["first"] and MadeLists.records(list) != list["first"]:
		_button(actions, "Bring back what came with the editor", func() -> void:
			remember()
			var kept := own_list(list)
			for first: String in list["first"]:
				if not kept.records.has(first):
					kept.records[first] = list["first"][first].duplicate(true)
			_save(kept)
			refresh())


## The box for one column or field. put is called with the new value.
func _box(column: Dictionary, now: Variant, put: Callable) -> Control:
	var special := source.box(column, now, put, self) if source else null
	if special:
		return special
	match column["type"]:
		"number":
			return _number(now, column.get("low", -1000000.0), column.get("high", 1000000.0), column.get("step", 0.01), put, column.get("unit", ""))
		"flag":
			var tick := CheckBox.new()
			tick.text = "yes"
			tick.button_pressed = bool(now)
			tick.toggled.connect(put)
			return tick
		"color":
			var picker := ColorPickerButton.new()
			picker.color = now
			picker.custom_minimum_size = Vector2(60, 28) * _unit
			picker.popup_closed.connect(func() -> void: put.call(picker.color))
			return picker
		"icon":
			return _picture_slot(MadeLists.as_picture(now), put)
		"choice", "tags", "one", "several":
			return _choices(column, now, put)
		"long":
			return _long_text(str(now), put)
		"picture", "sound", "scene":
			return resource_box(column["type"], now, put)
		"file", "folder":
			return _file_box(column, str(now), put)
		"colors":
			return _colors_box(now if now is Array else [], put)
		"words":
			# Several short texts in one line.
			var words := _text(", ".join(PackedStringArray(now if now is Array else [])), func(text: String) -> void:
				put.call(Array(text.split(",", false)).map(func(one: String) -> String: return one.strip_edges()).filter(func(one: String) -> bool: return one != "")), true)
			words.placeholder_text = "One, two, three"
			return words
	return _text(str(now), put, true)


## A file or a folder of the project, by its path.
func _file_box(column: Dictionary, now: String, put: Callable) -> Control:
	var row := HBoxContainer.new()
	var edit := _text(now, put, true)
	edit.placeholder_text = column.get("none", "")
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	var take := func(path: String) -> void:
		edit.text = path
		edit.text_submitted.emit(path)
	_button(row, "Choose...", func() -> void:
		var dialog := FileDialog.new()
		dialog.access = FileDialog.ACCESS_RESOURCES
		dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR if column["type"] == "folder" else FileDialog.FILE_MODE_OPEN_FILE
		if column.has("filter"):
			dialog.filters = PackedStringArray([column["filter"]])
		add_child(dialog)
		dialog.dir_selected.connect(func(path: String) -> void: take.call(path.trim_suffix("/") + "/"))
		dialog.file_selected.connect(take)
		dialog.visibility_changed.connect(func() -> void:
			if not dialog.visible:
				dialog.queue_free.call_deferred())
		dialog.popup_centered(Vector2i(Vector2(700, 480) * _unit)))
	return row


## A row of colors: click changes one, right click takes it out, + adds one.
func _colors_box(now: Array, put: Callable) -> Control:
	var flow := HFlowContainer.new()
	for at in now.size():
		var picker := ColorPickerButton.new()
		picker.color = now[at]
		picker.custom_minimum_size = Vector2(34, 28) * _unit
		picker.tooltip_text = "Right click: take it out"
		picker.popup_closed.connect(func() -> void:
			if picker.color != now[at]:
				var changed_one := now.duplicate()
				changed_one[at] = picker.color
				put.call(changed_one)
				_build_form.call_deferred())
		picker.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				var less := now.duplicate()
				less.remove_at(at)
				put.call(less)
				_build_form.call_deferred())
		flow.add_child(picker)
	_button(flow, "+", func() -> void:
		put.call(now + [now[-1] if now else Color.WHITE])
		_build_form.call_deferred())
	return flow


## "choice" / "tags": options {key: title}. "one" / "several": records of another list, or things of the source.
func _choices(column: Dictionary, now: Variant, put: Callable) -> Control:
	var titles := {}
	if column.has("options"):
		titles = column["options"].duplicate()
	elif column.has("list"):
		for key: String in MadeLists.records(column["list"]):
			titles[key] = MadeLists.title(column["list"], key)
	else:
		for thing in source.things_for(column):
			titles[thing["key"]] = thing["title"]
	if column["type"] in ["choice", "one"]:
		var pick := OptionButton.new()
		if column.has("none"):
			titles.erase("")
			pick.add_item(column["none"])
			pick.set_item_metadata(0, "")
		for key: String in titles:
			pick.add_item(titles[key])
			pick.set_item_metadata(-1, key)
		for at in pick.item_count:
			if str(pick.get_item_metadata(at)) == str(now):
				pick.select(at)
		pick.item_selected.connect(func(at: int) -> void: put.call(pick.get_item_metadata(at)))
		return pick
	return ticks(titles, now, put)


static func ticks(titles: Dictionary, now: Variant, put: Callable) -> Control:
	var flow := HFlowContainer.new()
	var on: Array = now.duplicate() if now is Array else []
	for key: String in titles:
		var tick := CheckBox.new()
		tick.text = titles[key]
		tick.button_pressed = key in on
		tick.toggled.connect(func(yes: bool) -> void:
			on.erase(key)
			if yes:
				on.append(key)
			put.call(on.duplicate()))
		flow.add_child(tick)
	return flow


## Files of the project: drag one in or use the arrow.
static func resource_box(type: String, now: Variant, put: Callable) -> Control:
	var pick := EditorResourcePicker.new()
	pick.base_type = PICKED[type]
	pick.edited_resource = now as Resource
	pick.resource_changed.connect(func(made: Resource) -> void: put.call(made))
	return pick


# --- Rows of a form -----------------------------------------------------------


func _set_form(kind: String, change: Callable, again := true) -> void:
	remember()
	var layout := own_form(kind)
	change.call(layout)
	_save(layout)
	_fill_list()
	_undo_button.disabled = false
	_redo_button.disabled = true
	if again:
		_build_form.call_deferred()


func _build_row_form(kind: String) -> void:
	var layout := MadeLists.form(kind)
	var about: Dictionary = source.forms()[kind]
	var key := _selected
	if key in about["rows"]:
		_row(_form, "Name of the row", _text(layout.titles.get(key, about["rows"][key]), func(text: String) -> void:
			_set_form(kind, func(to: FormLayout) -> void: to.titles[key] = text, false)))
		_note(_form, "It came with the editor%s." % (" as \"%s\"" % about["rows"][key] if layout.titles.has(key) else ""))
		var actions := HFlowContainer.new()
		_form.add_child(actions)
		if key in layout.hidden:
			_note(_form, "Taken out of the form. The things keep what was set there.")
			_button(actions, "Bring it back", func() -> void: _set_form(kind, func(to: FormLayout) -> void: to.hidden.erase(key)))
		else:
			_button(actions, "Take it out of the form", func() -> void: _set_form(kind, func(to: FormLayout) -> void: to.hidden.append(key)))
		if layout.titles.has(key):
			_button(actions, "Old name", func() -> void: _set_form(kind, func(to: FormLayout) -> void: to.titles.erase(key)))
	elif layout.fields.has(key):
		_build_field(kind, key, layout.fields[key])
	_form.add_child(HSeparator.new())
	_build_start(kind, layout, about)


## One of the things of this kind can be what new ones start as.
func _build_start(kind: String, layout: FormLayout, about: Dictionary) -> void:
	_title("A new %s starts" % str(about["title"]).to_lower())
	var things := MadeLists.things(kind)
	if things.is_empty() and layout.start == null:
		_note(_form, "Make one the way you like; then it can be chosen here as the start of new ones.")
		return
	var row := HFlowContainer.new()
	_form.add_child(row)
	var now := Label.new()
	now.text = "like \"%s\" was when you chose it" % layout.start.get("name") if layout.start else "as it came with the editor"
	row.add_child(now)
	var pick := OptionButton.new()
	pick.add_item("Choose another start...")
	var keys := things.keys()
	for key: String in keys:
		pick.add_item("like " + str(things[key].get("name")))
	pick.item_selected.connect(func(at: int) -> void:
		if at > 0:
			_set_form(kind, func(to: FormLayout) -> void: to.start = things[keys[at - 1]].duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)))
	row.add_child(pick)
	if layout.start:
		_button(row, "As it came", func() -> void: _set_form(kind, func(to: FormLayout) -> void: to.start = null))


func _build_field(kind: String, key: String, field: Dictionary) -> void:
	var put := func(part: String, value: Variant, again := false) -> void:
		_set_form(kind, func(to: FormLayout) -> void: to.fields[key][part] = value, again)
	_row(_form, "Name", _text(field["name"], func(text: String) -> void: put.call("name", text)))
	var types := MadeLists.FIELD_TYPES.keys()
	var pick := OptionButton.new()
	for type: String in types:
		pick.add_item(MadeLists.FIELD_TYPES[type][0])
	pick.select(types.find(field["type"]))
	pick.item_selected.connect(func(at: int) -> void:
		_set_form(kind, func(to: FormLayout) -> void:
			to.fields[key]["type"] = types[at]
			to.fields[key].erase("start")))
	_row(_form, "Kind", pick)
	_row(_form, "Explanation", _text(field.get("tip", ""), func(text: String) -> void: put.call("tip", text), true), "Shown when the mouse rests on the row.")
	match field["type"]:
		"heading":
			pass
		"number":
			_row(_form, "Unit", _text(field.get("unit", ""), func(text: String) -> void: put.call("unit", text), true), "kg, seconds, %...")
			_row(_form, "Lowest", _number(field.get("low", 0.0), -1000000, 1000000, 0.01, func(to: float) -> void: put.call("low", to)))
			_row(_form, "Highest", _number(field.get("high", 100.0), -1000000, 1000000, 0.01, func(to: float) -> void: put.call("high", to)), "A higher number can still be typed.")
			_row(_form, "Step", _number(field.get("step", 1.0), 0.001, 1000000, 0.001, func(to: float) -> void: put.call("step", to, true)), "1: only whole numbers.")
		"choice", "tags":
			_build_options(kind, key, field)
		"thing":
			var folders := MadeLists.folders()
			_row(_form, "Which things", _choices({"type": "choice", "options": _spoken(folders.keys()), "none": "(choose)"}, field.get("of", ""), func(to: String) -> void: put.call("of", to, true)))
	if field["type"] != "heading":
		_row(_form, "Starts as", field_box(field, MadeLists.start_of(field), func(to: Variant) -> void: put.call("start", to)), "What a thing has when nothing was chosen for it.")
		var shown := CheckBox.new()
		shown.text = "The player sees it too"
		shown.button_pressed = field.get("shown", false)
		shown.tooltip_text = "The windows of the game add it to their explanations."
		shown.toggled.connect(func(on: bool) -> void: put.call("shown", on))
		_form.add_child(shown)
		_note(_form, "In code: thing.field(\"%s\")" % key)
	_button(_form, "Delete this field", func() -> void:
		_set_form(kind, func(to: FormLayout) -> void:
			to.fields.erase(key)
			to.order.erase(key))).modulate = Color(1, 0.6, 0.55)


static func _spoken(classes: Array) -> Dictionary:
	var result := {}
	for name: String in classes:
		result[name] = name.trim_suffix("Def").capitalize()
	return result


func _build_options(kind: String, key: String, field: Dictionary) -> void:
	_title("Options")
	var options: Dictionary = field.get("options", {})
	for option: String in options:
		var row := HBoxContainer.new()
		_form.add_child(row)
		var edit := _text(options[option], func(text: String) -> void:
			_set_form(kind, func(to: FormLayout) -> void: to.fields[key]["options"][option] = text, false))
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(edit)
		_button(row, "×", func() -> void: _set_form(kind, func(to: FormLayout) -> void: to.fields[key]["options"].erase(option)))
	var row := HBoxContainer.new()
	_form.add_child(row)
	var fresh := LineEdit.new()
	fresh.placeholder_text = "New option"
	fresh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(fresh)
	var add_it := func(_text := "") -> void:
		var option := key_for(fresh.text)
		if option.is_empty() or options.has(option):
			say("Type another name.")
			return
		var text := fresh.text.strip_edges()
		_set_form(kind, func(to: FormLayout) -> void: to.fields[key].get_or_add("options", {})[option] = text)
	fresh.text_submitted.connect(add_it)
	_button(row, "Add", add_it)


## The box for the value of an own field; the forms of the editors use it too.
func field_box(field: Dictionary, now: Variant, put: Callable) -> Control:
	match field["type"]:
		"number":
			return _number(now if now != null else 0.0, field.get("low", 0.0), field.get("high", 100.0), field.get("step", 1.0), put, field.get("unit", ""))
		"choice":
			return _choices({"type": "choice", "options": field.get("options", {}), "none": "(none)"}, now, put)
		"tags":
			return _choices({"type": "tags", "options": field.get("options", {})}, now, put)
		"thing":
			var titles := {}
			var things := MadeLists.things(field.get("of", ""))
			for key: String in things:
				titles[key] = str(things[key].get("name"))
			return _choices({"type": "choice", "options": titles, "none": "(none)"}, now, put)
	return _box({"type": field["type"]}, now, put)


# --- Templates ----------------------------------------------------------------


func _templates() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for template in source.templates():
		template["built_in"] = true
		result.append(template)
	if DirAccess.dir_exists_absolute(TEMPLATES):
		for name in ResourceLoader.list_directory(TEMPLATES):
			var kept := load(TEMPLATES + name) as DefinitionTemplate if name.get_extension() == "tres" else null
			if kept and kept.editor == source.editor():
				result.append({"title": kept.title, "note": kept.note, "lists": kept.lists, "fields": kept.fields, "file": TEMPLATES + name})
	return result


func _build_template() -> void:
	var found := _templates().filter(func(each: Dictionary) -> bool: return each["title"] == _selected)
	if found.is_empty():
		_note(_form, "Type a name on the left and press Save: all definitions of this editor are kept as your own template.")
		return
	var template: Dictionary = found[0]
	_note(_form, template.get("note", ""))
	for list in source.lists():
		var records: Dictionary = template.get("lists", {}).get(list["file"], {})
		if records:
			_note(_form, "%s: %s" % [list["title"], ", ".join(PackedStringArray(records.values().map(func(record: Dictionary) -> String: return record["name"])))])
	for kind: String in template.get("fields", {}):
		var names := PackedStringArray(template["fields"][kind].values().map(func(field: Dictionary) -> String: return field["name"]))
		if names and source.forms().has(kind):
			_note(_form, "Own fields of %s: %s" % [source.forms()[kind]["title"], ", ".join(names)])
	var actions := HFlowContainer.new()
	_form.add_child(actions)
	_button(actions, "Add to this project", func() -> void:
		var added: int = await apply_template(template)
		say("%d new definitions added." % added))
	if template.has("file"):
		_button(actions, "Delete", func() -> void:
			OS.move_to_trash(ProjectSettings.globalize_path(template["file"]))
			_rescan()
			refresh()).modulate = Color(1, 0.6, 0.55)


## Adds what is missing; returns how many.
func apply_template(template: Dictionary) -> int:
	remember()
	var added := 0
	for list in source.lists():
		for key: String in template.get("lists", {}).get(list["file"], {}):
			if not MadeLists.has(list, key):
				own_list(list).records[key] = template["lists"][list["file"]][key].duplicate(true)
				added += 1
		if MadeLists.file(list["file"]):
			_save(MadeLists.file(list["file"]))
	for kind: String in template.get("fields", {}):
		if not source.forms().has(kind):
			continue
		for key: String in template["fields"][kind]:
			if not MadeLists.form(kind).fields.has(key):
				own_form(kind).fields[key] = template["fields"][kind][key].duplicate(true)
				added += 1
		if MadeLists.file("form_" + kind.to_snake_case()):
			_save(own_form(kind))
	if template.has("make"):
		added += await template["make"].call()
	refresh()
	changed.emit()
	return added


## All definitions of this editor under a name.
func save_template(text: String) -> void:
	var made := DefinitionTemplate.new()
	made.title = text
	made.editor = source.editor()
	for list in source.lists():
		made.lists[list["file"]] = MadeLists.records(list).duplicate(true)
	for kind: String in source.forms():
		made.fields[kind] = MadeLists.form(kind).fields.duplicate(true)
	DirAccess.make_dir_recursive_absolute(TEMPLATES)
	ResourceSaver.save(made, "%s%s_%s.tres" % [TEMPLATES, key_for(source.editor()), key_for(text)])
	_rescan()
	_selected = text
	refresh()
	say("Saved in %s" % TEMPLATES)


func _rescan() -> void:
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()


# --- Small parts --------------------------------------------------------------


func _row(parent: Control, text: String, control: Control, tip := "") -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.tooltip_text = tip
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 170 * _unit
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if tip and not control.tooltip_text:
		control.tooltip_text = tip
	row.add_child(control)
	parent.add_child(row)


func _title(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", TITLE_COLOR)
	_form.add_child(label)


func _note(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 120 * _unit
	label.modulate.a = 0.75
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(func() -> void: action.call())
	parent.add_child(button)
	return button


func _text(value: String, put: Callable, may_be_empty := false) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = value
	var last := [value]
	var apply := func() -> void:
		var text := edit.text.strip_edges()
		if text != last[0] and (text or may_be_empty):
			last[0] = text
			put.call(text)
	edit.text_submitted.connect(func(_text: String) -> void: apply.call())
	edit.focus_exited.connect(apply)
	return edit


func _long_text(value: String, put: Callable) -> TextEdit:
	var edit := TextEdit.new()
	edit.text = value
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.scroll_fit_content_height = true
	edit.custom_minimum_size.y = 56 * _unit
	edit.focus_exited.connect(func() -> void:
		if edit.text != value:
			put.call(edit.text))
	return edit


func _number(value: float, low: float, high: float, step: float, put: Callable, unit := "") -> SpinBox:
	var box := SpinBox.new()
	box.min_value = low
	box.max_value = high
	box.step = step
	box.allow_greater = true
	box.value = value
	box.suffix = unit
	box.select_all_on_focus = true
	box.value_changed.connect(func(to: float) -> void: put.call(int(to) if step >= 1.0 and is_equal_approx(to, roundf(to)) else to))
	return box


func _picture_slot(now: Texture2D, put: Callable) -> Control:
	var row := HBoxContainer.new()
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(48, 48) * _unit
	slot.icon = now
	slot.expand_icon = true
	slot.text = "" if now else "?"
	slot.tooltip_text = "Drag a picture here from the FileSystem.\nClick: make one in the Icon Maker.\nRight click: remove."
	for state in ["icon_pressed_color", "icon_hover_color", "icon_hover_pressed_color", "icon_focus_color"]:
		slot.add_theme_color_override(state, Color.WHITE)
	var take := func(picture: Texture2D) -> void:
		slot.icon = picture
		slot.text = "" if picture else "?"
		put.call(picture)
	slot.pressed.connect(func() -> void: _make_picture(slot.icon, take))
	slot.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			take.call(null))
	slot.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return _dropped(data) != null,
		func(_at: Vector2, data: Variant) -> void: take.call(_dropped(data)))
	row.add_child(slot)
	return row


class IconTarget extends Resource:
	var name := ""
	var icon: Texture2D


func _make_picture(now: Texture2D, take: Callable) -> void:
	if _icon_maker == null:
		_icon_maker = Icons.new()
		add_child(_icon_maker)
	var stand_in := IconTarget.new()
	stand_in.name = _list.get_item_text(_keys.find(_selected)) if _selected in _keys else "icon"
	stand_in.icon = now
	_icon_maker.open(now.resource_path if now else "", stand_in, func() -> void: take.call(stand_in.icon))


static func _dropped(data: Variant) -> Texture2D:
	if data is Dictionary and data.get("type", "") == "files":
		for path: String in data["files"]:
			var picture: Resource = load(path) if ResourceLoader.exists(path) else null
			if picture is Texture2D:
				return picture
	if data is Dictionary and data.get("resource") is Texture2D:
		return data["resource"]
	return null
