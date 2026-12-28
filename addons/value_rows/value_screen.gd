@tool
extends "res://addons/ui_kit/list_screen.gd"
## Rows for conditions and changes on the values of the game (res://game/values.gd), used by several editors:
## conditions can be joined with "or" and look at other values, changes can happen by chance.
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
	var flow := _row(parent, checks, at, check.than == "" and _kind(check.value) == "number")
	if at > 0:
		var joined := options(["and", "or"], 1 if check.either else 0, func(to: int) -> void:
			remember()
			check.either = to == 1
			changed(true))
		joined.tooltip_text = "or: it is enough if this one or the one above holds"
		flow.add_child(joined)
	flow.add_child(value_picker(check, false))
	match _kind(check.value):
		"yes_no":
			flow.add_child(_yes_no(check, false))
		"text":
			flow.add_child(options(["is", "is not"], 1 if check.is_not() else 0, func(to: int) -> void:
				remember()
				check.compare = how_key(ValueLists.COMPARES, "other" if to == 1 else "equal")
				changed()))
			flow.add_child(_text_of(check))
		_:
			flow.add_child(_short_picker(ValueLists.COMPARES, check.compare, func(to: String) -> void:
				remember()
				check.compare = to
				changed(true)))
			if check.than or check.has_meta("open"):
				flow.add_child(_other_value(check, "than", "this number:"))
			if check.than == "":
				flow.add_child(number(check, "amount", -1000000, 1000000, _step_of(check.value)))
			if check.how() == "between":
				flow.add_child(number(check, "most", -1000000, 1000000, _step_of(check.value), "and"))


func _change_row(parent: Control, changes: Array[ValueChange], at: int) -> void:
	var change := changes[at]
	var opened := change.from != "" or change.chance < 100.0 or change.has_meta("open")
	var flow := _row(parent, changes, at, not opened)
	flow.add_child(value_picker(change, true))
	match _kind(change.value):
		"yes_no":
			flow.add_child(_yes_no(change, true))
		"text":
			flow.add_child(_text_of(change))
		_:
			flow.add_child(_short_picker(ValueLists.ACTIONS, change.action, func(to: String) -> void:
				remember()
				change.action = to
				changed(true)))
			if opened:
				flow.add_child(_other_value(change, "from", "this number:"))
			if change.from == "":
				flow.add_child(number(change, "amount", -1000000, 1000000, 0.01 if change.how() in ["multiply", "divide"] else _step_of(change.value)))
				if change.how() == "chance":
					flow.add_child(number(change, "most", -1000000, 1000000, _step_of(change.value), "to"))
	if opened:
		flow.add_child(number(change, "chance", 0, 100, 1, "happens in", "%"))


## A line for one row. more: there is something to open with "⋯".
func _row(parent: Control, list: Array, at: int, more := false) -> HFlowContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	if more and not list[at].has_meta("open"):
		button(row, "⋯", func() -> void:
			list[at].set_meta("open", true)
			changed(true), "Use another value instead of a number" + (", by chance" if list[at] is ValueChange else "")).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button(row, "×", func() -> void:
		remember()
		list.remove_at(at)
		changed(true), "Remove").size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return flow


## The first record of a list that does this: how_key(ValueLists.COMPARES, "equal")
static func how_key(list: Dictionary, how: String) -> String:
	for key: String in MadeLists.records(list):
		if MadeLists.value(list, key, "how") == how:
			return key
	return list["first"].keys()[0]


## A record picker without marks, as wide as its words.
func _short_picker(list: Dictionary, now: String, picked: Callable) -> OptionButton:
	var made := record_picker(list, now, picked)
	for i in made.item_count:
		made.set_item_icon(i, null)
	made.clip_text = false
	made.fit_to_longest_item = false
	made.custom_minimum_size.x = 0
	made.size_flags_horizontal = Control.SIZE_FILL
	return made


## What a change does, for narrow places: + × = and the names of the others. Nothing by chance.
func action_picker(now: String, picked: Callable) -> OptionButton:
	var keys := MadeLists.records(ValueLists.ACTIONS).keys().filter(func(key: String) -> bool: return key == now or ValueLists.does(key) != "chance")
	var signs := {"add": "+", "multiply": "×", "set": "="}
	var made := options(keys.map(func(key: String) -> String: return signs.get(key, MadeLists.title(ValueLists.ACTIONS, key))), keys.find(now), func(at: int) -> void: picked.call(keys[at]))
	made.tooltip_text = "+ add, × multiply by, = set to. More of them: Definitions > Changes"
	return made


func _other_value(row: Resource, key: String, none: String) -> OptionButton:
	var things: Array[Dictionary] = [{"key": "", "title": none, "group": ""}]
	things.append_array(values.filter(func(value: Dictionary) -> bool: return value["kind"] == "number"))
	return picker(things, row.get(key), func(to: String) -> void:
		remember()
		row.set(key, to)
		row.set_meta("open", true)
		changed(true))


func _kind(key: String) -> String:
	return ValueList.find(key, values).get("kind", "number")


## Whole numbers for a value that is a whole number.
func _step_of(key: String) -> float:
	return 1.0 if ValueList.find(key, values).get("start", 0.0) is int else 0.01


func _yes_no(row: Resource, turns: bool) -> OptionButton:
	return options(["yes", "no"] + (["the other way round"] if turns else []), 2 if turns and row.amount < 0.0 else 0 if row.amount != 0.0 else 1, func(to: int) -> void:
		remember()
		row.amount = [1.0, 0.0, -1.0][to]
		if turns:
			row.action = how_key(ValueLists.ACTIONS, "set")
		changed())


func _text_of(row: Resource) -> Control:
	var its := ValueList.find(row.value, values)
	if its.has("options"):
		var things: Array[Dictionary] = []
		for key: String in its["options"]:
			things.append({"key": key, "title": its["options"][key], "group": ""})
		return picker(things, row.text, func(to: String) -> void:
			remember()
			row.text = to
			changed())
	var edit := line(row, "text", "text")
	edit.custom_minimum_size.x = 90 * unit
	return edit


## row: a ValueCheck or ValueChange.
func value_picker(row: Resource, for_changes: bool) -> OptionButton:
	var typed: Array[Dictionary] = ValueList.list(true) if for_changes else values.duplicate()
	typed.append({"key": NEW, "title": "+ New value...", "group": " "})
	var take := func(key: String) -> void:
		remember()
		row.value = key
		# A number and a yes / no need different things next to them.
		if _kind(key) != "number":
			row.amount = 1.0
			if row is ValueCheck:
				row.compare = how_key(ValueLists.COMPARES, "equal")
				row.text = ValueList.find(key, values).get("options", {"": ""}).keys()[0]
			else:
				row.action = how_key(ValueLists.ACTIONS, "set")
		changed(true)
	return picker(typed, row.value, func(key: String) -> void:
		if key == NEW:
			ask_new_value(take)
			changed(true)
		else:
			take.call(key))


## A picture, sound or scene of the project.
func file_row(parent: Control, title: String, target: Resource, key: String, type: String, tip := "") -> void:
	var put := func(to: Resource) -> void:
		remember()
		target.set(key, to)
		changed(true)
	titled(parent, title, DefinitionsWindow.resource_box(type, target.get(key), put) if Engine.is_editor_hint() else Control.new()).get_child(0).tooltip_text = tip


## Key of a record in a property: kind, look...
func record_row(parent: Control, title: String, target: Resource, key: String, list: Dictionary, none := "", tip := "", again := true) -> void:
	titled(parent, title, record_picker(list, target.get(key), func(to: String) -> void:
		remember()
		target.set(key, to)
		changed(again), none)).get_child(0).tooltip_text = tip


## Records of a list as switches next to each other: the days of the week...
func switches_row(parent: Control, title: String, target: Resource, key: String, list: Dictionary, none: String, tip := "") -> void:
	var flow := HFlowContainer.new()
	var now: Array = target.get(key)
	var every := button(flow, none, func() -> void:
		remember()
		target.get(key).clear()
		changed(true))
	every.toggle_mode = true
	every.button_pressed = now.is_empty()
	for each: String in MadeLists.records(list):
		var one := button(flow, MadeLists.title(list, each), func() -> void:
			remember()
			if each in target.get(key):
				target.get(key).erase(each)
			else:
				target.get(key).append(each)
			changed(true))
		one.toggle_mode = true
		one.button_pressed = each in now
	button(flow, "...", func() -> void: open_definitions(list["file"]), "Change this list")
	titled(parent, title, flow).get_child(0).tooltip_text = tip


## The editor paints the pictures of pressed buttons blue.
func plain_icon(item: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		item.add_theme_color_override("icon_%s_color" % state, Color.WHITE)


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


## Picks a mood; the faces of the character next to the names. who can be null.
func mood_picker(target: Resource, key: String, who: Resource) -> OptionButton:
	var moods: Array[Dictionary] = []
	var list := ValueList.other_list(ValueList.PEOPLE_LISTS, "MOODS")
	for mood: String in MadeLists.records(list):
		moods.append({"key": mood, "title": MadeLists.title(list, mood), "group": "", "icon": who.get("faces").get(mood) if who else null})
	var made := picker(moods, target.get(key), func(mood: String) -> void:
		remember()
		target.set(key, mood)
		changed(true))
	made.custom_minimum_size.x = 0
	made.clip_text = false
	made.fit_to_longest_item = false
	made.size_flags_horizontal = Control.SIZE_FILL
	return made
