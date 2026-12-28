@tool
extends PanelContainer
## Common part of the editors that keep one file per thing (technologies, units...):
## file handling, Undo, delete, and the rows of the form. The Tech and Units screens extend it.

const Store = preload("res://addons/ui_kit/scripts/store.gd")
const Icons = preload("res://addons/ui_kit/kit_icons.gd")
const DefinitionSource = preload("res://addons/ui_kit/definition_source.gd")
const DefinitionsWindow = preload("res://addons/ui_kit/definitions_window.gd")
const ACTIONS := ["add", "multiply by", "set to"]
const TITLE_COLOR := Color("#f2d27a")

## The thing being edited.
var def: Resource
var unit := 1.0

var _history: Array[Resource] = []
var _future: Array[Resource] = []
var _undo_button: Button
var _redo_button: Button
var _confirm: ConfirmationDialog
var _icon_maker: Icons
## One window for all screens of the editors.
static var _definitions: DefinitionsWindow


func _ready() -> void:
	unit = EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	_confirm = ConfirmationDialog.new()
	_confirm.ok_button_text = "Delete"
	add_child(_confirm)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, roundi(8 * unit))
	add_child(margin)
	_build(margin)
	refresh()


# --- Written by the screens ---------------------------------------------------


## Folder of the files.
func folder() -> String:
	return ""


## Is this file one of ours?
func is_mine(_file: Resource) -> bool:
	return false


## A new thing with this name; not saved yet.
func make_new(_title: String) -> Resource:
	return null


## Builds the screen once.
func _build(_into: Control) -> void:
	pass


## Shows everything again (another thing was selected, a file was added...).
func refresh() -> void:
	pass


## Something in the selected thing changed. rebuild: rows were added or removed.
func _on_changed(_rebuild: bool) -> void:
	pass


## The name of a thing in lists and questions. Units write their level behind it.
func title_of(thing: Resource) -> String:
	return thing.title() if thing.has_method("title") else str(thing.name)


## Extra text for the delete question.
func _delete_note(_key: String) -> String:
	return ""


## What the Definitions window shows for this editor; null if it has nothing to define.
func source() -> DefinitionSource:
	return null


## Which tab of the Definitions window fits this screen best.
func definitions_tab() -> String:
	return ""


# --- Files --------------------------------------------------------------------


func keys() -> PackedStringArray:
	var result := PackedStringArray()
	if DirAccess.dir_exists_absolute(folder()):
		for file in DirAccess.get_files_at(folder()):
			if file.get_extension() == "tres" and is_mine(load(folder() + file)):
				result.append(file.get_basename())
	return result


func path_of(key: String) -> String:
	return folder() + key + ".tres"


func read(key: String) -> Resource:
	return load(path_of(key)) if ResourceLoader.exists(path_of(key)) else null


static func plain(text: String) -> String:
	var result := ""
	for letter in text.strip_edges().to_lower():
		result += letter if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") else "_"
	while result.contains("__"):
		result = result.replace("__", "_")
	return result.trim_prefix("_").trim_suffix("_")


func select(key: String) -> void:
	def = read(key)
	_history.clear()
	_future.clear()
	refresh()


## Writes a new file and selects it; returns its key.
func add(made: Resource, title: String) -> String:
	var key := write_new(made, title)
	scan()
	select(key)
	return key


## Only writes the file, for several new ones at once.
func write_new(made: Resource, title: String) -> String:
	DirAccess.make_dir_recursive_absolute(folder())
	var base := plain(title) if plain(title) else "new"
	var key := base
	var number := 2
	while FileAccess.file_exists(path_of(key)):
		key = "%s_%d" % [base, number]
		number += 1
	ResourceSaver.save(made, path_of(key))
	made.take_over_path(path_of(key))
	return key


func create(title: String) -> String:
	return add(fresh(make_new(title)), title)


## A new thing starts like the one chosen in Definitions > Form; what was already chosen for it stays.
func fresh(made: Resource) -> Resource:
	var start := MadeLists.form_of(made).start
	if start == null or start.get_script() != made.get_script():
		return made
	var plain_one: Resource = made.get_script().new()
	var copy := start.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	for property in made.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["usage"] & PROPERTY_USAGE_STORAGE:
			var name: String = property["name"]
			if name == "name" or made.get(name) != plain_one.get(name) and not made.get(name) is Array:
				copy.set(name, made.get(name))
	return copy


func duplicate_selected() -> void:
	if def:
		var copy: Resource = def.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		copy.name = def.name + " copy"
		add(copy, copy.name)


func scan() -> void:
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()


func save(thing: Resource) -> void:
	ResourceSaver.save(thing, thing.resource_path)


func ask_delete() -> void:
	if def == null:
		return
	var note := _delete_note(def.id())
	_confirm.dialog_text = "Delete \"%s\"?%s\n\nThe file goes to the recycle bin and can be restored from there." % [title_of(def), "\n\n" + note if note else ""]
	for connection in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(connection["callable"])
	_confirm.confirmed.connect(delete_selected, CONNECT_ONE_SHOT)
	_confirm.popup_centered(Vector2i(roundi(420 * unit), 0))


func delete_selected() -> void:
	var path := def.resource_path
	def = null
	_history.clear()
	OS.move_to_trash(ProjectSettings.globalize_path(path))
	scan()
	refresh()


# --- Changes and Undo ---------------------------------------------------------


## Call before a change; Undo comes back here.
func remember() -> void:
	_history.append(def.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL))
	if _history.size() > 50:
		_history.pop_front()
	_future.clear()
	_show_steps()


func _show_steps() -> void:
	if is_instance_valid(_undo_button):
		_undo_button.disabled = _history.is_empty()
	if is_instance_valid(_redo_button):
		_redo_button.disabled = _future.is_empty()


## Call after a change.
func changed(rebuild := false) -> void:
	_save_soon()
	_on_changed(rebuild)


## While typing or dragging the file is not written at every step.
func _save_soon() -> void:
	var thing := def
	if thing.has_meta("saving"):
		return
	thing.set_meta("saving", true)
	await get_tree().create_timer(0.4).timeout
	thing.remove_meta("saving")
	# It may have been deleted in the meantime.
	if FileAccess.file_exists(thing.resource_path):
		save(thing)


func undo() -> void:
	_step(_history, _future)


func redo() -> void:
	_step(_future, _history)


func _step(from: Array[Resource], to: Array[Resource]) -> void:
	if from.is_empty():
		return
	to.append(def.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL))
	var before: Resource = from.pop_back()
	for property in def.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["usage"] & PROPERTY_USAGE_STORAGE:
			def.set(property["name"], before.get(property["name"]))
	changed(true)
	_show_steps()


# --- Definitions --------------------------------------------------------------


## Opens the Definitions window. tab: the file of a list, the class name of a form, or "" for the first one.
func open_definitions(tab := "", key := "") -> void:
	if not is_instance_valid(_definitions):
		_definitions = DefinitionsWindow.new()
		(EditorInterface.get_base_control() if Engine.is_editor_hint() else get_tree().root).add_child(_definitions)
	for connection in _definitions.changed.get_connections():
		_definitions.changed.disconnect(connection["callable"])
	_definitions.changed.connect(_on_definitions_changed)
	_definitions.open(source(), tab, key)


## The screens show themselves again; more than one change in a frame counts as one.
func _on_definitions_changed() -> void:
	if not has_meta("again"):
		set_meta("again", true)
		_refresh_later.call_deferred()


func _refresh_later() -> void:
	remove_meta("again")
	refresh()


## The rows of a form in the order the maker chose, without those taken out, and with the own fields.
## parts: key -> [name, function that builds it: func(box: Control, name: String)]
func form(parent: Control, thing: Resource, parts: Dictionary) -> void:
	var layout := MadeLists.form_of(thing)
	for key: String in layout.rows(parts.keys()):
		if key in layout.hidden:
			continue
		if parts.has(key):
			parts[key][1].call(parent, layout.titles.get(key, parts[key][0]))
		else:
			own_field(parent, thing, key, layout.fields[key])


func own_field(parent: Control, thing: Resource, key: String, field: Dictionary) -> void:
	if field["type"] == "heading":
		label(parent, field["name"], "title")
		return
	var put := func(to: Variant) -> void:
		remember()
		if typeof(to) == typeof(MadeLists.start_of(field)) and to == MadeLists.start_of(field):
			thing.data.erase(key)
		else:
			thing.data[key] = to
		changed()
	var row := titled(parent, field["name"], _boxes().field_box(field, thing.field(key), put))
	row.get_child(0).tooltip_text = field.get("tip", "")


## Makes the boxes for own fields without being shown itself.
func _boxes() -> DefinitionsWindow:
	if not is_instance_valid(_definitions):
		_definitions = DefinitionsWindow.new()
		(EditorInterface.get_base_control() if Engine.is_editor_hint() else get_tree().root).add_child(_definitions)
	return _definitions


## One row: the name on the left, the control on the right.
func titled(parent: Control, title: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var name_label := caption(title, 130)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(name_label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	parent.add_child(row)
	return row


## Picks one record of a list; the last entry opens the list to change it. none: name of "no record", "" if one is needed.
func record_picker(list: Dictionary, now: String, picked: Callable, none := "") -> OptionButton:
	const CHANGE := "+change"
	var made := OptionButton.new()
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.clip_text = true
	made.fit_to_longest_item = false
	made.custom_minimum_size.x = 120 * unit
	made.add_theme_constant_override("icon_max_width", roundi(16 * unit))
	made.get_popup().add_theme_constant_override("icon_max_width", roundi(16 * unit))
	if none:
		made.add_item(none)
		made.set_item_metadata(0, "")
	for key: String in MadeLists.records(list):
		made.add_item(MadeLists.title(list, key))
		made.set_item_icon(-1, record_mark(list, key))
		made.set_item_metadata(-1, key)
	if now and not MadeLists.has(list, now):
		made.add_item("%s (missing)" % now)
		made.set_item_metadata(-1, now)
	var show_now := func() -> void:
		for at in made.item_count:
			if made.get_item_metadata(at) is String and made.get_item_metadata(at) == now:
				made.select(at)
	made.add_separator()
	made.add_item("Change this list...")
	made.set_item_metadata(-1, CHANGE)
	show_now.call()
	made.item_selected.connect(func(at: int) -> void:
		if made.get_item_metadata(at) == CHANGE:
			show_now.call()
			open_definitions(list["file"], now)
		else:
			picked.call(str(made.get_item_metadata(at))))
	return made


## The picture of a record, or a square of its color; nothing if the list has neither.
func record_mark(list: Dictionary, key: String) -> Texture2D:
	var icon := MadeLists.picture(list, key)
	if icon == null and MadeLists.column_of(list, "color").is_empty():
		return null
	return icon if icon else DefinitionsWindow.swatch(MadeLists.value(list, key, "color") if MadeLists.value(list, key, "color") is Color else Color.GRAY)


# --- Whole rows for forms ---------------------------------------------


func number_row(parent: Control, title: String, target: Resource, key: String, low: float, high: float, step: float, ending := "", tip := "") -> SpinBox:
	var box := number_box(target.get(key), low, high, step, func(value: float) -> void:
		remember()
		target.set(key, value)
		changed())
	box.suffix = ending
	box.tooltip_text = tip
	titled(parent, title, box).get_child(0).tooltip_text = tip
	return box


## A slider with a number next to it. before: called once when a change begins (Undo), put: gets every new value, done: at the end.
func slider_row(parent: Control, title: String, now: float, low: float, high: float, step: float, ending: String, tip: String, before: Callable, put: Callable, done := Callable()) -> HSlider:
	var row := HBoxContainer.new()
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = now
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.x = 70 * unit
	slider.scrollable = false
	row.add_child(slider)
	var box := SpinBox.new()
	slider.share(box)
	box.suffix = ending
	box.get_line_edit().expand_to_text_length = true
	box.select_all_on_focus = true
	row.add_child(box)
	var state := {"fresh": true, "dragged": false}
	slider.drag_started.connect(func() -> void: state["dragged"] = true)
	slider.drag_ended.connect(func(_moved: bool) -> void:
		state["dragged"] = false
		state["fresh"] = true
		if done.is_valid():
			done.call())
	slider.value_changed.connect(func(value: float) -> void:
		if state["fresh"]:
			before.call()
		state["fresh"] = not state["dragged"]
		put.call(value)
		if done.is_valid() and not state["dragged"]:
			done.call())
	titled(parent, title, row).get_child(0).tooltip_text = tip
	return slider


func flag_row(parent: Control, title: String, target: Resource, key: String, text := "yes", tip := "", again := false) -> void:
	var tick := CheckBox.new()
	tick.text = text
	tick.tooltip_text = tip
	tick.button_pressed = target.get(key)
	tick.toggled.connect(func(on: bool) -> void:
		remember()
		target.set(key, on)
		changed(again))
	titled(parent, title, tick).get_child(0).tooltip_text = tip


## A list of amounts: things on chips with a number, and a picker that adds one.
## amounts: thing -> number. things: [{key, title, group, icon, value: what is written as the key (key if missing)}]
func amounts_row(parent: Control, title: String, amounts: Dictionary, things: Array[Dictionary], step := 1.0, tip := "", extra := Callable()) -> void:
	var flow := HFlowContainer.new()
	for thing in things:
		var value: Variant = thing.get("value", thing["key"])
		if not amounts.has(value):
			continue
		var chip := PanelContainer.new()
		var row := HBoxContainer.new()
		chip.add_child(row)
		flow.add_child(chip)
		if thing.get("icon"):
			var picture := TextureRect.new()
			picture.texture = thing["icon"]
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.custom_minimum_size = Vector2(20, 20) * unit
			row.add_child(picture)
		row.add_child(number_box(amounts[value], step, 1000, step, func(to: float) -> void:
			remember()
			amounts[value] = to
			changed()))
		row.add_child(caption(thing["title"]))
		if extra.is_valid():
			extra.call(row, value)
		button(row, "×", func() -> void:
			remember()
			amounts.erase(value)
			changed(true), "Remove")
	var more: Array[Dictionary] = [{"key": "", "title": "+ Add...", "group": ""}]
	more.append_array(things.filter(func(thing: Dictionary) -> bool: return not amounts.has(thing.get("value", thing["key"]))))
	var add_one := picker(more, "", func(key: String) -> void:
		for thing in things:
			if key and thing["key"] == key:
				remember()
				amounts[thing.get("value", key)] = 1.0 if amounts.get_typed_value_builtin() == TYPE_FLOAT else 1
				changed(true))
	add_one.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	flow.add_child(add_one)
	titled(parent, title, flow).get_child(0).tooltip_text = tip


## Name, explanation and picture, as nearly every form begins.
func look_row(parent: Control, title: String, hint: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_child(picture_slot())
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	column.add_child(line(def, "name", title))
	column.add_child(area(def, "about", hint, 40))


func color_row(parent: Control, title: String, target: Resource, key := "color") -> void:
	var pick := ColorPickerButton.new()
	pick.color = target.get(key)
	pick.custom_minimum_size = Vector2(60, 28) * unit
	pick.popup_closed.connect(func() -> void:
		if pick.color != target.get(key):
			remember()
			target.set(key, pick.color)
			changed(true))
	titled(parent, title, pick)


## One condition: value, at least / at most / exactly, amount, ×. conditions: the list it is in.
func condition_row(parent: Control, conditions: Array, at: int, values: Array[Dictionary]) -> void:
	var condition: Resource = conditions[at]
	if condition == null:
		return
	var row := HBoxContainer.new()
	parent.add_child(row)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	flow.add_child(picker(values, condition.value, func(key: String) -> void:
		remember()
		condition.value = key
		changed()))
	flow.add_child(options(condition.NAMES, condition.compare, func(to: int) -> void:
		remember()
		condition.compare = to
		changed()))
	flow.add_child(number_box(condition.amount, -1000000, 1000000, 0.01, func(to: float) -> void:
		remember()
		condition.amount = to
		changed()))
	button(row, "×", func() -> void:
		remember()
		conditions.remove_at(at)
		changed(true), "Remove").size_flags_vertical = Control.SIZE_SHRINK_BEGIN


## Keys of a list on chips, and a picker that adds one. things: [{key, title, group, icon}]
func keys_row(parent: Control, title: String, target: Resource, key: String, things: Array[Dictionary], add_text := "+ Add...", tip := "") -> void:
	var now: Array = target.get(key)
	var put := func(to: Array) -> void:
		remember()
		var list: Array[String] = []
		list.assign(to)
		target.set(key, list)
		changed(true)
	var flow := HFlowContainer.new()
	for each: String in now:
		var found := things.filter(func(thing: Dictionary) -> bool: return thing["key"] == each)
		var chip := PanelContainer.new()
		var row := HBoxContainer.new()
		chip.add_child(row)
		flow.add_child(chip)
		if found and found[0].get("icon"):
			var picture := TextureRect.new()
			picture.texture = found[0]["icon"]
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.custom_minimum_size = Vector2(20, 20) * unit
			row.add_child(picture)
		row.add_child(caption(found[0]["title"] if found else each + " (missing)"))
		button(row, "×", func() -> void: put.call(now.filter(func(other: String) -> bool: return other != each)), "Remove")
	var more: Array[Dictionary] = [{"key": "", "title": add_text, "group": ""}]
	more.append_array(things.filter(func(thing: Dictionary) -> bool: return thing["key"] not in now))
	var pick := picker(more, "", func(each: String) -> void:
		if each:
			put.call(now + [each]))
	pick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	flow.add_child(pick)
	titled(parent, title, flow).get_child(0).tooltip_text = tip


# --- Rows of the form ---------------------------------------------------------


func clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func label(parent: Control, text: String, kind := "") -> Label:
	var made := Label.new()
	made.text = text
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = 100 * unit
	if kind == "dim":
		made.modulate = Color(1, 1, 1, 0.65)
	elif kind == "title":
		made.add_theme_color_override("font_color", TITLE_COLOR)
	elif kind == "warning":
		made.modulate = Color(1, 0.8, 0.4)
	if parent:
		parent.add_child(made)
	return made


func caption(text: String, width := 0.0) -> Label:
	var made := Label.new()
	made.text = text
	made.custom_minimum_size.x = width * unit
	return made


func button(parent: Control, text: String, action: Callable, tip := "") -> Button:
	var made := Button.new()
	made.text = text
	made.tooltip_text = tip
	made.pressed.connect(action)
	parent.add_child(made)
	return made


## Undo, Duplicate, Delete, key.
func head_row(parent: Control) -> void:
	var row := HFlowContainer.new()
	parent.add_child(row)
	_undo_button = button(row, "Undo", undo)
	_redo_button = button(row, "Redo", redo)
	_show_steps()
	button(row, "Duplicate", duplicate_selected)
	button(row, "Delete", ask_delete).modulate = Color(1, 0.6, 0.55)
	var key := caption("Key: %s" % def.id())
	key.modulate = Color(1, 1, 1, 0.65)
	row.add_child(key)


func line(target: Resource, key: String, hint: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = target.get(key)
	edit.placeholder_text = hint
	edit.tooltip_text = hint
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.focus_entered.connect(func() -> void: edit.set_meta("fresh", true))
	edit.text_changed.connect(func(text: String) -> void:
		_remember_once(edit)
		target.set(key, text)
		changed())
	return edit


func area(target: Resource, key: String, hint: String, height: float) -> TextEdit:
	var edit := TextEdit.new()
	edit.text = target.get(key)
	edit.placeholder_text = hint
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.custom_minimum_size.y = height * unit
	edit.scroll_fit_content_height = true
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.focus_entered.connect(func() -> void: edit.set_meta("fresh", true))
	edit.text_changed.connect(func() -> void:
		_remember_once(edit)
		target.set(key, edit.text)
		changed())
	return edit


## One Undo step for everything typed in a field.
func _remember_once(edit: Control) -> void:
	if edit.get_meta("fresh", true):
		edit.set_meta("fresh", false)
		remember()


## A number box that is not tied to a file.
func number_box(value: float, low: float, high: float, step: float, picked: Callable) -> SpinBox:
	var box := SpinBox.new()
	box.min_value = low
	box.max_value = high
	box.step = step
	box.allow_greater = true
	box.value = value
	box.select_all_on_focus = true
	box.value_changed.connect(picked)
	return box


func number(target: Resource, key: String, low: float, high: float, step: float, before := "", after := "", width := 0.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	if before:
		row.add_child(caption(before, width))
	row.add_child(number_box(target.get(key), low, high, step, func(value: float) -> void:
		remember()
		target.set(key, value)
		changed()))
	if after:
		row.add_child(caption(after))
	return row


func options(names: Array, at: int, picked: Callable) -> OptionButton:
	var made := OptionButton.new()
	for text: String in names:
		made.add_item(text)
	if names:
		made.select(maxi(at, 0))
	made.item_selected.connect(picked)
	return made


## Pick list with groups. things: [{key, title, group, icon (may be missing)}]
func picker(things: Array[Dictionary], now: String, picked: Callable) -> OptionButton:
	var made := OptionButton.new()
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.clip_text = true
	made.fit_to_longest_item = false
	made.custom_minimum_size.x = 130 * unit
	made.add_theme_constant_override("icon_max_width", roundi(16 * unit))
	made.get_popup().add_theme_constant_override("icon_max_width", roundi(16 * unit))
	var group := ""
	var found := false
	for thing in things:
		if thing["group"] != group:
			group = thing["group"]
			made.add_separator(group)
		if thing.get("icon"):
			made.add_icon_item(thing["icon"], thing["title"])
		else:
			made.add_item(thing["title"])
		made.set_item_metadata(-1, thing["key"])
		if thing["key"] == now:
			made.select(made.item_count - 1)
			found = true
	if not found:
		made.add_item("%s (missing)" % now if now else "(choose)")
		made.set_item_metadata(-1, now)
		made.select(made.item_count - 1)
	made.item_selected.connect(func(at: int) -> void: picked.call(str(made.get_item_metadata(at))))
	return made


## One row: value, add / multiply / set, amount, days, ×. effects: the list the effect is in.
## "⋯" opens the rest: by chance, between two amounts, once for each of something. counted: what can be counted there.
func effect_row(parent: Control, effects: Array, at: int, values: Array[Dictionary], counted: Array[Dictionary] = []) -> void:
	var effect: Resource = effects[at]
	if effect == null:
		return
	var row := HBoxContainer.new()
	parent.add_child(row)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	flow.add_child(picker(values, effect.value, func(key: String) -> void:
		remember()
		effect.value = key
		changed()))
	flow.add_child(options(ACTIONS, effect.action, func(to: int) -> void:
		remember()
		effect.action = to
		if to == 1 and effect.amount == 0.0:
			effect.amount = 1.0
		changed(true)))
	flow.add_child(number(effect, "amount", -1000000, 1000000, 0.01))
	flow.add_child(number(effect, "days", 0, 365, 1, "for", "days (0 = always)"))
	var special: bool = effect.random or effect.per or effect.loss or effect.chance < 100.0
	if special or effect.has_meta("open"):
		var random := CheckBox.new()
		random.text = "by chance up to"
		random.button_pressed = effect.random
		random.toggled.connect(func(on: bool) -> void:
			remember()
			effect.random = on
			if on and effect.most == 0.0:
				effect.most = effect.amount
			changed(true))
		flow.add_child(random)
		if effect.random:
			flow.add_child(number(effect, "most", -1000000, 1000000, 0.01))
		var things: Array[Dictionary] = [{"key": "", "title": "once", "group": ""}]
		things.append_array(counted if counted else values)
		flow.add_child(caption("for each"))
		flow.add_child(picker(things, effect.per, func(key: String) -> void:
			remember()
			effect.per = key
			changed()))
		flow.add_child(number(effect, "chance", 0, 100, 1, "happens in", "%"))
		if effect.action == 0:
			var loss := CheckBox.new()
			loss.text = "takes only what there is"
			loss.tooltip_text = "On: a loss, the choice can always be picked. Off: a price, there must be enough."
			loss.button_pressed = effect.loss
			loss.toggled.connect(func(on: bool) -> void:
				remember()
				effect.loss = on
				changed(true))
			flow.add_child(loss)
	else:
		button(row, "⋯", func() -> void:
			effect.set_meta("open", true)
			changed(true), "By chance, between two amounts, once for each of something").size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button(row, "×", func() -> void:
		remember()
		effects.remove_at(at)
		changed(true), "Remove").size_flags_vertical = Control.SIZE_SHRINK_BEGIN


# --- Picture ------------------------------------------------------------------


## Picture box: drag a picture in, click to make one, right click to remove.
## target: what it belongs to if it is not the thing itself (a choice of an event...).
func picture_slot(key := "icon", side := 72.0, target: Resource = def) -> Button:
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(side, side) * unit
	slot.icon = target.get(key)
	slot.expand_icon = true
	slot.text = "" if slot.icon else "+" if side < 50.0 else "Drag a\npicture\nhere"
	slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	slot.tooltip_text = "Drag a picture here from the FileSystem.\nClick: make one in the Icon Maker.\nRight click: remove."
	for state in ["icon_pressed_color", "icon_hover_color", "icon_hover_pressed_color", "icon_focus_color"]:
		slot.add_theme_color_override(state, Color.WHITE)
	slot.pressed.connect(func() -> void: _make_picture(key, target))
	slot.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_set_picture(key, null, target))
	slot.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return dropped_picture(data) != null,
		func(_at: Vector2, data: Variant) -> void: _set_picture(key, dropped_picture(data), target))
	return slot


func _set_picture(key: String, picture: Texture2D, target: Resource = def) -> void:
	remember()
	target.set(key, picture)
	changed(true)


## The Icon Maker writes to "icon"; a small stand-in passes the picture on.
class IconTarget extends Resource:
	var name := ""
	var icon: Texture2D


func _make_picture(key: String, target: Resource = def) -> void:
	var stand_in := IconTarget.new()
	stand_in.name = def.name
	stand_in.icon = target.get(key)
	make_picture_for(stand_in, func() -> void: _set_picture(key, stand_in.icon, target))


## Opens the Icon Maker for anything with a name and an icon; done is called after saving.
func make_picture_for(thing: Resource, done: Callable) -> void:
	if _icon_maker == null or not is_instance_valid(_icon_maker):
		_icon_maker = Icons.new()
		(EditorInterface.get_base_control() if Engine.is_editor_hint() else get_tree().root).add_child(_icon_maker)
	var now: Texture2D = thing.icon
	_icon_maker.open(now.resource_path if now else "", thing, done)


static func dropped_picture(data: Variant) -> Texture2D:
	if data is Dictionary and data.get("type", "") == "files":
		for path: String in data["files"]:
			var picture: Resource = load(path) if ResourceLoader.exists(path) else null
			if picture is Texture2D:
				return picture
	if data is Dictionary and data.get("resource") is Texture2D:
		return data["resource"]
	return null


# --- Trying it ----------------------------------------------------------------


## Starts the game; variable is only seen by that game, a normal start later is not affected.
func play_with(variable: String, value: String, scene := "res://scenes/game.tscn") -> void:
	if not Engine.is_editor_hint():
		return
	if def:
		save(def)
	OS.set_environment(variable, value)
	EditorInterface.play_custom_scene(scene)
	await get_tree().create_timer(2.0).timeout
	OS.unset_environment(variable)
