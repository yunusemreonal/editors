@tool
extends VBoxContainer
## All things of an editor below each other, like a spreadsheet: sort, search, change one cell or many at once,
## send it to a spreadsheet program and back. Own fields of the maker are columns too.

## Something was changed in these things.
signal edited(things: Array)
## A name was double clicked.
signal picked(key: String)

const Screen = preload("editor_screen.gd")
const ACTIONS := ["set to", "add", "multiply by"]

## Gives the things: func() -> Dictionary (key -> resource)
var things := Callable()
## [{key, title, type: number / whole / text / flag / choice, options: {key: title} or list, get: func(thing), set: func(thing, value), fixed}]
var columns: Array[Dictionary] = []

var _tree: Tree
var _search := ""
var _sort := 0
var _down := false
var _shown: Array[Dictionary] = []
var _action: OptionButton
var _amount: LineEdit
var _columns_menu: PopupMenu
var _out := {}
var _count: Label
var _history: Array[Array] = []
var _undo: Button
var _files: FileDialog


func _ready() -> void:
	var unit := EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var top := HFlowContainer.new()
	add_child(top)
	var search := LineEdit.new()
	search.placeholder_text = "Search"
	search.custom_minimum_size.x = 140 * unit
	search.text_changed.connect(func(text: String) -> void:
		_search = text.strip_edges().to_lower()
		refresh())
	top.add_child(search)
	var menu := MenuButton.new()
	menu.text = "Columns"
	menu.flat = false
	_columns_menu = menu.get_popup()
	_columns_menu.hide_on_checkable_item_selection = false
	_columns_menu.index_pressed.connect(func(at: int) -> void:
		var key: String = _columns_menu.get_item_metadata(at)
		_out[key] = not _out.get(key, false)
		refresh())
	top.add_child(menu)
	_undo = Button.new()
	_undo.text = "Undo"
	_undo.disabled = true
	_undo.pressed.connect(undo)
	top.add_child(_undo)
	top.add_child(VSeparator.new())
	var words := Label.new()
	words.text = "Selected cells:"
	words.tooltip_text = "Ctrl or Shift and click selects several cells."
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(words)
	_action = OptionButton.new()
	for action: String in ACTIONS:
		_action.add_item(action)
	top.add_child(_action)
	_amount = LineEdit.new()
	_amount.placeholder_text = "10"
	_amount.custom_minimum_size.x = 80 * unit
	_amount.text_submitted.connect(func(_text: String) -> void: change_selected())
	top.add_child(_amount)
	var go := Button.new()
	go.text = "Change"
	go.pressed.connect(change_selected)
	top.add_child(go)
	top.add_child(VSeparator.new())
	for pair: Array in [["To a file...", true], ["From a file...", false]]:
		var file := Button.new()
		file.text = pair[0]
		file.tooltip_text = "A CSV file opens in Excel, LibreOffice and Google Sheets."
		file.pressed.connect(_ask_file.bind(pair[1]))
		top.add_child(file)
	_tree = Tree.new()
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.hide_root = true
	_tree.column_titles_visible = true
	_tree.select_mode = Tree.SELECT_MULTI
	_tree.add_theme_constant_override("icon_max_width", roundi(20 * unit))
	_tree.item_edited.connect(_on_edited)
	_tree.column_title_clicked.connect(func(column: int, _button: int) -> void:
		_down = not _down if column == _sort else false
		_sort = column
		refresh())
	_tree.item_activated.connect(func() -> void:
		if _tree.get_selected_column() == 0 and _tree.get_selected():
			picked.emit(_tree.get_selected().get_metadata(0)))
	add_child(_tree)
	_count = Label.new()
	_count.modulate.a = 0.65
	add_child(_count)
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			refresh())


## The columns of the editor and one for every own field.
func all_columns() -> Array[Dictionary]:
	var result := columns.duplicate()
	var found: Dictionary = things.call()
	if found.is_empty():
		return result
	var fields := MadeLists.form_of(found.values()[0]).fields
	for key: String in fields:
		var field: Dictionary = fields[key]
		var type: String = {"number": "number", "text": "text", "long": "text", "flag": "flag", "choice": "choice"}.get(field["type"], "")
		if type:
			result.append({"key": "own:" + key, "title": field["name"], "type": type, "options": field.get("options", {}),
				"get": func(thing: Resource) -> Variant: return thing.field(key),
				"set": func(thing: Resource, value: Variant) -> void: thing.data[key] = value})
	return result


static func value_of(thing: Resource, column: Dictionary) -> Variant:
	return column["get"].call(thing) if column.has("get") else thing.get(column["key"])


static func options_of(column: Dictionary) -> Dictionary:
	if not column.has("list"):
		return column.get("options", {})
	var result := {}
	for key: String in MadeLists.records(column["list"]):
		result[key] = MadeLists.title(column["list"], key)
	return result


static func text_of(thing: Resource, column: Dictionary) -> String:
	var now: Variant = value_of(thing, column)
	match column["type"]:
		"number", "whole":
			return String.num(now, 3).trim_suffix(".0")
		"flag":
			return "yes" if now else "no"
		"choice":
			return str(options_of(column).get(now, now))
	return str(now)


func refresh() -> void:
	if not is_visible_in_tree():
		return
	var all := all_columns()
	_columns_menu.clear()
	for column in all.slice(1):
		_columns_menu.add_check_item(column["title"])
		_columns_menu.set_item_checked(-1, not _out.get(column["key"], false))
		_columns_menu.set_item_metadata(-1, column["key"])
	_shown.assign(all.filter(func(column: Dictionary) -> bool: return not _out.get(column["key"], false)))
	_sort = mini(_sort, _shown.size() - 1)
	var unit := EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	_tree.clear()
	_tree.columns = maxi(_shown.size(), 1)
	for i in _shown.size():
		_tree.set_column_title(i, _shown[i]["title"] + ((" ▼" if _down else " ▲") if i == _sort else ""))
		_tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		_tree.set_column_expand_ratio(i, 3 if i == 0 else 2)
		_tree.set_column_custom_minimum_width(i, roundi((130 if i == 0 else 80) * unit))
		_tree.set_column_clip_content(i, true)
	var found: Dictionary = things.call()
	var keys := found.keys().filter(func(key: String) -> bool: return _search == "" or _shown.any(func(column: Dictionary) -> bool: return text_of(found[key], column).to_lower().contains(_search)))
	if _shown:
		keys.sort_custom(func(a: String, b: String) -> bool:
			var first: Variant = _sort_value(found[a])
			var second: Variant = _sort_value(found[b])
			return (first > second if _down else first < second) if first != second else a < b)
	var root := _tree.create_item()
	for key: String in keys:
		_fill_row(_tree.create_item(root), key, found[key])
	_count.text = "%d of %d. Double click a cell to change it, a name to open it." % [keys.size(), found.size()]
	_undo.disabled = _history.is_empty()


func _sort_value(thing: Resource) -> Variant:
	var column := _shown[_sort]
	return float(value_of(thing, column)) if column["type"] in ["number", "whole"] else text_of(thing, column).to_lower()


func _fill_row(row: TreeItem, key: String, thing: Resource) -> void:
	row.set_metadata(0, key)
	for i in _shown.size():
		var column := _shown[i]
		row.set_editable(i, not column.get("fixed", false))
		var picture: Variant = thing.get("icon") if thing.get("icon") else thing.get("picture")
		if i == 0 and picture is Texture2D:
			row.set_icon(0, picture)
		match column["type"]:
			"flag":
				row.set_cell_mode(i, TreeItem.CELL_MODE_CHECK)
				row.set_checked(i, bool(value_of(thing, column)))
			"choice":
				var options := options_of(column)
				row.set_cell_mode(i, TreeItem.CELL_MODE_RANGE)
				row.set_text(i, ",".join(PackedStringArray(["(none)"] + options.values().map(func(title: String) -> String: return title.replace(",", " ")))))
				row.set_range(i, options.keys().find(value_of(thing, column)) + 1)
			_:
				row.set_text(i, text_of(thing, column))


# --- Changing -----------------------------------------------------------------


func _on_edited() -> void:
	var row := _tree.get_edited()
	var at := _tree.get_edited_column()
	var thing: Resource = things.call()[row.get_metadata(0)]
	var column := _shown[at]
	var typed := row.get_text(at)
	match column["type"]:
		"flag":
			typed = "yes" if row.is_checked(at) else "no"
		"choice":
			typed = str(([""] + options_of(column).keys())[int(row.get_range(at))])
	change([[thing, column, typed]])


## The same for all selected cells.
func change_selected() -> void:
	var found: Dictionary = things.call()
	var changes := []
	var row := _tree.get_next_selected(null)
	while row:
		for i in _shown.size():
			if row.is_selected(i) and not _shown[i].get("fixed", false):
				var thing: Resource = found[row.get_metadata(0)]
				var typed := _amount.text
				if _shown[i]["type"] in ["number", "whole"] and _action.selected > 0:
					var now := float(value_of(thing, _shown[i]))
					typed = str(now + typed.to_float() if _action.selected == 1 else now * typed.to_float())
				changes.append([thing, _shown[i], typed])
		row = _tree.get_next_selected(row)
	if changes:
		change(changes)


## changes: [[thing, column, what was typed], ...]
func change(changes: Array) -> void:
	var before := []
	var touched := []
	for each: Array in changes:
		var thing: Resource = each[0]
		var column: Dictionary = each[1]
		var value: Variant = _read(column, each[2])
		if value == null:
			continue
		before.append([thing, column, value_of(thing, column)])
		_put(thing, column, value)
		if thing not in touched:
			touched.append(thing)
	if touched.is_empty():
		refresh.call_deferred()
		return
	_history.append(before)
	_finish(touched)


## What was typed as a value of the column; null if it cannot be one.
static func _read(column: Dictionary, typed: String) -> Variant:
	match column["type"]:
		"number":
			return typed.replace(",", ".").to_float() if typed.replace(",", ".").is_valid_float() else null
		"whole":
			return roundi(typed.replace(",", ".").to_float()) if typed.replace(",", ".").is_valid_float() else null
		"flag":
			return typed.to_lower() in ["yes", "true", "1", "x"]
		"choice":
			var options := options_of(column)
			if typed == "" or options.has(typed):
				return typed
			for key: String in options:
				if str(options[key]).to_lower() == typed.to_lower():
					return key
			return null
	return typed


static func _put(thing: Resource, column: Dictionary, value: Variant) -> void:
	if column.has("set"):
		column["set"].call(thing, value)
	else:
		thing.set(column["key"], value)


func undo() -> void:
	if _history.is_empty():
		return
	var touched := []
	for each: Array in _history.pop_back():
		_put(each[0], each[1], each[2])
		if each[0] not in touched:
			touched.append(each[0])
	_finish(touched)


func _finish(touched: Array) -> void:
	for thing: Resource in touched:
		ResourceSaver.save(thing, thing.resource_path)
	edited.emit(touched)
	refresh.call_deferred()


# --- Spreadsheet programs -----------------------------------------------------


func _ask_file(write: bool) -> void:
	if _files == null:
		_files = FileDialog.new()
		_files.access = FileDialog.ACCESS_FILESYSTEM
		_files.filters = PackedStringArray(["*.csv ; Table (CSV)"])
		add_child(_files)
	for connection in _files.file_selected.get_connections():
		_files.file_selected.disconnect(connection["callable"])
	_files.file_mode = FileDialog.FILE_MODE_SAVE_FILE if write else FileDialog.FILE_MODE_OPEN_FILE
	_files.file_selected.connect(func(path: String) -> void:
		var problem := write_csv(path) if write else read_csv(path)
		_count.text = problem)
	_files.popup_centered_ratio(0.6)


func write_csv(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "The file cannot be written; is it open in another program?"
	var all := all_columns()
	file.store_csv_line(PackedStringArray(["key"] + all.map(func(column: Dictionary) -> String: return column["title"])))
	var found: Dictionary = things.call()
	for key: String in found:
		file.store_csv_line(PackedStringArray([key] + all.map(func(column: Dictionary) -> String: return text_of(found[key], column))))
	return "%d written to %s" % [found.size(), path.get_file()]


## Rows are found by their key; columns by their title. What is not in the file stays as it is.
func read_csv(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "The file cannot be read."
	# Some programs put ; between the cells.
	var first := file.get_line()
	var between := ";" if first.count(";") > first.count(",") else ","
	file.seek(0)
	var titles := file.get_csv_line(between)
	var all := all_columns()
	var found: Dictionary = things.call()
	var changes := []
	while not file.eof_reached():
		var cells := file.get_csv_line(between)
		if cells.size() < 2 or not found.has(cells[0]):
			continue
		for i in range(1, mini(cells.size(), titles.size())):
			for column in all:
				if column["title"] == titles[i] and not column.get("fixed", false) and text_of(found[cells[0]], column) != cells[i]:
					changes.append([found[cells[0]], column, cells[i]])
	if changes:
		change(changes)
	return "%d cells changed. Undo brings them back." % changes.size()
