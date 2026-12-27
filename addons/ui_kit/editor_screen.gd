@tool
extends PanelContainer
## Common part of the editors that keep one file per thing (technologies, units...):
## file handling, Undo, delete, and the rows of the form. The Tech and Units screens extend it.

const Store = preload("res://addons/ui_kit/scripts/store.gd")
const Icons = preload("res://addons/ui_kit/kit_icons.gd")
const ACTIONS := ["add", "multiply by", "set to"]
const TITLE_COLOR := Color("#f2d27a")

## The thing being edited.
var def: Resource
var unit := 1.0

var _history: Array[Resource] = []
var _undo_button: Button
var _confirm: ConfirmationDialog
var _icon_maker: Icons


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


## Extra text for the delete question.
func _delete_note(_key: String) -> String:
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
	return add(make_new(title), title)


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
	_confirm.dialog_text = "Delete \"%s\"?%s\n\nThe file goes to the recycle bin and can be restored from there." % [def.name, "\n\n" + note if note else ""]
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
	if is_instance_valid(_undo_button):
		_undo_button.disabled = false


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
	if _history.is_empty():
		return
	var before: Resource = _history.pop_back()
	for property in def.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["usage"] & PROPERTY_USAGE_STORAGE:
			def.set(property["name"], before.get(property["name"]))
	changed(true)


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
	_undo_button.disabled = _history.is_empty()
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
func effect_row(parent: Control, effects: Array, at: int, values: Array[Dictionary]) -> void:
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
	button(row, "×", func() -> void:
		remember()
		effects.remove_at(at)
		changed(true), "Remove").size_flags_vertical = Control.SIZE_SHRINK_BEGIN


# --- Picture ------------------------------------------------------------------


## Picture box: drag a picture in, click to make one, right click to remove.
func picture_slot(key := "icon", side := 72.0) -> Button:
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(side, side) * unit
	slot.icon = def.get(key)
	slot.expand_icon = true
	slot.text = "" if slot.icon else "Drag a\npicture\nhere"
	slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	slot.tooltip_text = "Drag a picture here from the FileSystem.\nClick: make one in the Icon Maker.\nRight click: remove."
	for state in ["icon_pressed_color", "icon_hover_color", "icon_hover_pressed_color", "icon_focus_color"]:
		slot.add_theme_color_override(state, Color.WHITE)
	slot.pressed.connect(func() -> void: _make_picture(key))
	slot.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_set_picture(key, null))
	slot.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return dropped_picture(data) != null,
		func(_at: Vector2, data: Variant) -> void: _set_picture(key, dropped_picture(data)))
	return slot


func _set_picture(key: String, picture: Texture2D) -> void:
	remember()
	def.set(key, picture)
	changed(true)


## The Icon Maker writes to "icon"; a small stand-in passes the picture on.
class IconTarget extends Resource:
	var name := ""
	var icon: Texture2D


func _make_picture(key: String) -> void:
	var stand_in := IconTarget.new()
	stand_in.name = def.name
	stand_in.icon = def.get(key)
	make_picture_for(stand_in, func() -> void: _set_picture(key, stand_in.icon))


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
