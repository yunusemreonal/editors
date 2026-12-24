@tool
extends "res://addons/ui_kit/editor_screen.gd"
## Rows for conditions and changes on the values of the game (res://game/values.gd), used by several editors.
## A value that does not exist yet can be made right in the list; it becomes an ordinary @export variable.

const Dock = preload("res://addons/ui_kit/kit_dock.gd")
const Parts = preload("res://addons/ui_kit/kit_parts.gd")
const NEW := "+new"
const KINDS := ["Number", "Yes / no", "Text"]
const STARTS := [0, false, ""]

## All values, read again at every refresh.
var values: Array[Dictionary] = []

var _new_value: ConfirmationDialog
var _new_value_name: LineEdit
var _new_value_kind: OptionButton
var _new_value_done: Callable


func read_values() -> void:
	values = ValueList.list()


## Conditions, one below the other. An empty list means "always".
func checks_box(parent: Control, checks: Array[ValueCheck], add_text := "+ Condition") -> void:
	for at in checks.size():
		if checks[at]:
			_check_row(parent, checks, at)
	button(parent, add_text, func() -> void:
		remember()
		checks.append(ValueCheck.new())
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func changes_box(parent: Control, changes: Array[ValueChange], add_text := "+ Change a value") -> void:
	for at in changes.size():
		if changes[at]:
			_change_row(parent, changes, at)
	button(parent, add_text, func() -> void:
		remember()
		changes.append(ValueChange.new())
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _check_row(parent: Control, checks: Array[ValueCheck], at: int) -> void:
	var check := checks[at]
	var flow := _row(parent, checks, at)
	flow.add_child(value_picker(check, false))
	match _kind(check.value):
		"yes_no":
			flow.add_child(_yes_no(check))
		"text":
			flow.add_child(options(["is", "is not"], 1 if check.compare == ValueCheck.Compare.NOT_EQUAL else 0, func(to: int) -> void:
				remember()
				check.compare = ValueCheck.Compare.NOT_EQUAL if to == 1 else ValueCheck.Compare.EQUAL
				changed()))
			flow.add_child(_text_of(check))
		_:
			flow.add_child(options(ValueList.COMPARES, check.compare, func(to: int) -> void:
				remember()
				check.compare = to
				changed()))
			flow.add_child(number(check, "amount", -1000000, 1000000, _step(check.value)))


func _change_row(parent: Control, changes: Array[ValueChange], at: int) -> void:
	var change := changes[at]
	var flow := _row(parent, changes, at)
	flow.add_child(value_picker(change, true))
	match _kind(change.value):
		"yes_no":
			flow.add_child(_yes_no(change))
		"text":
			flow.add_child(_text_of(change))
		_:
			flow.add_child(options(ACTIONS, change.action, func(to: int) -> void:
				remember()
				change.action = to
				changed(true)))
			flow.add_child(number(change, "amount", -1000000, 1000000, 0.01 if change.action == ValueChange.Action.MULTIPLY else _step(change.value)))


func _row(parent: Control, list: Array, at: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var flow := HBoxContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	button(row, "×", func() -> void:
		remember()
		list.remove_at(at)
		changed(true), "Remove").size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return flow


func _kind(key: String) -> String:
	return ValueList.find(key, values).get("kind", "number")


## Whole numbers for a value that is a whole number.
func _step(key: String) -> float:
	return 1.0 if ValueList.find(key, values).get("start", 0.0) is int else 0.01


func _yes_no(row: Resource) -> OptionButton:
	return options(["yes", "no"], 0 if row.amount != 0.0 else 1, func(to: int) -> void:
		remember()
		row.amount = 1.0 if to == 0 else 0.0
		changed())


func _text_of(row: Resource) -> LineEdit:
	var edit := line(row, "text", "text")
	edit.custom_minimum_size.x = 90 * unit
	return edit


## row: a ValueCheck or ValueChange.
func value_picker(row: Resource, for_changes: bool) -> OptionButton:
	var things := values.filter(func(value: Dictionary) -> bool: return not for_changes or not value["key"].begins_with(ValueList.SEEN))
	things.append({"key": NEW, "title": "+ New value...", "group": " "})
	var typed: Array[Dictionary] = []
	typed.assign(things)
	var take := func(key: String) -> void:
		remember()
		row.value = key
		# A number and a yes / no need different things next to them.
		if _kind(key) != "number":
			row.amount = 1.0
			if row is ValueCheck:
				row.compare = ValueCheck.Compare.EQUAL
			else:
				row.action = ValueChange.Action.SET
		changed(true)
	return picker(typed, row.value, func(key: String) -> void:
		if key == NEW:
			ask_new_value(take)
			changed(true)
		else:
			take.call(key))


# --- A new value --------------------------------------------------------------


## done is called with the name of the new value.
func ask_new_value(done: Callable) -> void:
	_new_value_done = done
	if _new_value == null:
		_new_value = ConfirmationDialog.new()
		_new_value.title = "New value"
		_new_value.ok_button_text = "Add"
		add_child(_new_value)
		var column := VBoxContainer.new()
		_new_value.add_child(column)
		_new_value_name = LineEdit.new()
		_new_value_name.placeholder_text = "Has met the king"
		column.add_child(_new_value_name)
		_new_value.register_text_enter(_new_value_name)
		_new_value_kind = options(KINDS, 1, func(_at: int) -> void: pass)
		column.add_child(_new_value_kind)
		label(column, "It is written into game/values.gd as an ordinary variable; its start can be changed in the Inspector like the others.", "dim").custom_minimum_size.x = 320 * unit
		_new_value.confirmed.connect(func() -> void:
			var key := add_value(_new_value_name.text.strip_edges(), STARTS[_new_value_kind.selected])
			if key:
				_new_value_done.call(key))
	_new_value_name.text = ""
	_new_value.popup_centered(Vector2i(roundi(360 * unit), 0))
	_new_value_name.grab_focus()


## Adds an @export variable to res://game/values.gd. Returns its name; "" if the name cannot be used.
func add_value(title: String, start: Variant) -> String:
	var key := Parts.key_of(title)
	if title == "" or ValueList.find(key, values):
		return key if title else ""
	Dock.make_values_file()
	var script := load(Store.SCRIPT) as Script
	if not Dock._free_name(script, key):
		OS.alert("\"%s\" cannot be the name of a value; try another one." % title)
		return ""
	const GROUP := "@export_group(\"Added from the editors\")"
	var text := FileAccess.get_file_as_string(Store.SCRIPT).strip_edges(false, true) + "\n"
	if not text.contains(GROUP):
		text += "\n" + GROUP + "\n"
	text += "@export var %s := %s\n" % [key, var_to_str(start)]
	if not Dock._write(Store.SCRIPT, text):
		OS.alert("game/values.gd cannot be written.")
		return ""
	script.source_code = text
	script.reload(true)
	read_values()
	return key
