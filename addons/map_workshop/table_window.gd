@tool
extends Window
## A table of all provinces that can be searched, sorted and edited in bulk.

const MapData = preload("map_data.gd")
const MapTools = preload("map_tools.gd")
const Canvas = preload("editor_canvas.gd")
enum Column { NUMBER, NAME, TERRAIN }
enum Bulk { TERRAIN, GROUP, DATA }

var canvas: Canvas

var _search: LineEdit
var _tree: Tree
var _count: Label
var _bulk_field: OptionButton
var _bulk_choice: OptionButton
var _bulk_text: LineEdit
var _keys: Array[String] = []
var _group_ids: Array = []
## Number of columns before the data fields; the last one is the area. Changes with the number of layers.
var _fixed := 6
var _sort_column := 0
var _descending := false
var _own_edit := false
var _export_dialog: FileDialog
var _import_dialog: FileDialog


func _init() -> void:
	title = "Table"
	visible = false
	close_requested.connect(hide)


func _ready() -> void:
	var background := PanelContainer.new()
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var root := VBoxContainer.new()
	background.add_child(root)
	var top := HBoxContainer.new()
	root.add_child(top)
	_search = LineEdit.new()
	_search.placeholder_text = "Name, terrain, number... whatever you look for"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: refresh())
	top.add_child(_search)
	_button(top, "Export to CSV...", func() -> void: _export_dialog.popup_centered_ratio(0.8))
	_button(top, "Import from CSV...", func() -> void: _import_dialog.popup_centered_ratio(0.8))

	_tree = Tree.new()
	_tree.hide_root = true
	_tree.column_titles_visible = true
	_tree.select_mode = Tree.SELECT_MULTI
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.item_edited.connect(_on_item_edited)
	_tree.column_title_clicked.connect(_on_title_clicked)
	root.add_child(_tree)

	var bottom := HFlowContainer.new()
	root.add_child(bottom)
	_button(bottom, "Show the selection on the map", _show_on_map)
	bottom.add_child(VSeparator.new())
	_bulk_field = OptionButton.new()
	for text in ["Terrain", "Upper layer", "Game data"]:
		_bulk_field.add_item(text)
	_bulk_field.item_selected.connect(func(_index: int) -> void: _update_bulk())
	bottom.add_child(_bulk_field)
	_bulk_choice = OptionButton.new()
	_bulk_choice.fit_to_longest_item = false
	_bulk_choice.custom_minimum_size.x = 170
	bottom.add_child(_bulk_choice)
	_bulk_text = LineEdit.new()
	_bulk_text.placeholder_text = "population = 50000"
	_bulk_text.custom_minimum_size.x = 170
	bottom.add_child(_bulk_text)
	_button(bottom, "Apply to selection", apply_bulk)
	_count = Label.new()
	bottom.add_child(_count)

	_export_dialog = _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, _export)
	_export_dialog.current_file = "table.csv"
	_import_dialog = _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, _import)
	canvas.committed.connect(func() -> void:
		if visible and not _own_edit:
			refresh())


func open() -> void:
	title = canvas.map.layer("province", true)
	refresh()
	popup_centered_ratio(0.7)


func _button(parent: Control, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)


func _file_dialog(mode: FileDialog.FileMode, action: Callable) -> FileDialog:
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = mode
	dialog.filters = PackedStringArray(["*.csv ; Table"])
	dialog.file_selected.connect(action)
	add_child(dialog)
	return dialog


func refresh() -> void:
	var map := canvas.map
	var titles := ["ID", "Name", "Terrain"] + map.upper_layers().map(func(kind: String) -> String: return map.layer(kind)) + ["Area (km²)"]
	_fixed = titles.size()
	var group := map.layer_above("province")
	_bulk_field.set_item_text(Bulk.GROUP, map.layer(group) if group else "Upper layer")
	_bulk_field.set_item_disabled(Bulk.GROUP, group.is_empty())
	if group.is_empty() and _bulk_field.selected == Bulk.GROUP:
		_bulk_field.select(Bulk.TERRAIN)
	_keys = MapTools.data_keys(map)
	_group_ids = [0] + (map.records_of(group).keys() if group else [])
	_tree.clear()
	_tree.columns = _fixed + _keys.size()
	for i in _tree.columns:
		var key := "" if i < _fixed else _keys[i - _fixed]
		_tree.set_column_title(i, titles[i] if key.is_empty() else map.resources.get(key, map.fields.get(key, {})).get("name", key))
		_tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		_tree.set_column_custom_minimum_width(i, 60 if i == 0 else 130)
		_tree.set_column_expand(i, i > 0)
	var needle := _search.text.strip_edges().to_lower()
	var ids: Array[int] = []
	var sort_values := {}
	for id: int in map.provinces:
		var texts := _texts(id)
		if needle.is_empty() or " ".join(texts).to_lower().contains(needle):
			ids.append(id)
			sort_values[id] = _sort_value(id, texts)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var first: Variant = sort_values[a]
		var second: Variant = sort_values[b]
		if typeof(first) != typeof(second):
			first = str(first)
			second = str(second)
		if first == second:
			return a < b
		return first > second if _descending else first < second)
	var root := _tree.create_item()
	for id in ids:
		_fill_row(_tree.create_item(root), id)
	_count.text = "%d rows" % ids.size()
	_update_bulk()


func _texts(id: int) -> PackedStringArray:
	var map := canvas.map
	var province: Dictionary = map.provinces[id]
	var texts := PackedStringArray([str(id), province["name"], map.terrains[province["terrain"]]["name"]])
	for kind: String in map.upper_layers():
		texts.append(map.records_of(kind).get(map.id_of(kind, id), {}).get("name", ""))
	return texts


func _sort_value(id: int, texts: PackedStringArray) -> Variant:
	if _sort_column == Column.NUMBER:
		return id
	if _sort_column == _fixed - 1:
		return canvas.map.area_km2(id)
	if _sort_column < texts.size():
		return texts[_sort_column].to_lower()
	var value: Variant = canvas.map.provinces[id]["data"].get(_keys[_sort_column - _fixed], "") if _sort_column - _fixed < _keys.size() else ""
	return float(value) if value is int or value is float else str(value)


func _fill_row(item: TreeItem, id: int) -> void:
	var map := canvas.map
	var texts := _texts(id)
	item.set_metadata(0, id)
	item.set_text(Column.NUMBER, texts[0])
	item.set_text(Column.NAME, texts[1])
	item.set_editable(Column.NAME, true)
	item.set_cell_mode(Column.TERRAIN, TreeItem.CELL_MODE_RANGE)
	var labels := PackedStringArray()
	for terrain: Dictionary in canvas.map.terrains.values():
		labels.append(terrain["name"])
	item.set_text(Column.TERRAIN, ",".join(labels))
	item.set_range(Column.TERRAIN, canvas.map.terrains.keys().find(map.provinces[id]["terrain"]))
	item.set_editable(Column.TERRAIN, true)
	# To avoid a long list in every row, the upper layer is changed with the bulk tool.
	for i in range(Column.TERRAIN + 1, texts.size()):
		item.set_text(i, texts[i])
	item.set_text(_fixed - 1, String.num(map.area_km2(id), 0))
	for i in _keys.size():
		var data: Dictionary = map.provinces[id]["data"]
		item.set_text(_fixed + i, MapTools.cell_text(map, _keys[i], data))
		item.set_editable(_fixed + i, true)


func _on_title_clicked(column: int, button: int) -> void:
	if button != MOUSE_BUTTON_LEFT:
		return
	_descending = not _descending if column == _sort_column else false
	_sort_column = column
	refresh()


func _on_item_edited() -> void:
	var item := _tree.get_edited()
	var column := _tree.get_edited_column()
	var id: int = item.get_metadata(0)
	if not canvas.map.provinces.has(id):
		return
	var province: Dictionary = canvas.map.provinces[id]
	if column == Column.NAME:
		var text := item.get_text(column).strip_edges()
		if not text.is_empty():
			province["name"] = text
	elif column == Column.TERRAIN:
		province["terrain"] = canvas.map.terrains.keys()[int(item.get_range(column))]
	elif column >= _fixed:
		var key := _keys[column - _fixed]
		MapTools.set_cell(canvas.map, key, province["data"], item.get_text(column).strip_edges())
	_own_edit = true
	canvas.commit("Changed from the table")
	_own_edit = false
	_fill_row(item, id)


func selected_ids() -> Array[int]:
	var ids: Array[int] = []
	var item := _tree.get_next_selected(null)
	while item:
		if item.get_metadata(0) not in ids:
			ids.append(item.get_metadata(0))
		item = _tree.get_next_selected(item)
	return ids


func _show_on_map() -> void:
	var ids := selected_ids()
	if not ids.is_empty():
		canvas.select(ids)
		canvas.focus_on(ids)
		hide()


func _update_bulk() -> void:
	var field := _bulk_field.selected
	_bulk_choice.visible = field != Bulk.DATA
	_bulk_text.visible = field == Bulk.DATA
	var previous := _bulk_choice.selected
	_bulk_choice.clear()
	if field == Bulk.TERRAIN:
		for terrain: Dictionary in canvas.map.terrains.values():
			_bulk_choice.add_item(terrain["name"])
	elif field == Bulk.GROUP:
		var records := canvas.map.records_of(canvas.map.layer_above("province"))
		for id: int in _group_ids:
			_bulk_choice.add_item(records[id]["name"] if id > 0 else "None")
	if previous >= 0 and previous < _bulk_choice.item_count:
		_bulk_choice.select(previous)


func apply_bulk() -> void:
	var ids := selected_ids()
	if ids.is_empty():
		_count.text = "Select rows in the table first (more than one with Shift or Ctrl)."
		return
	var map := canvas.map
	var data := MapData.parse_data(_bulk_text.text)
	if _bulk_field.selected == Bulk.DATA and data.is_empty():
		_count.text = "Write it as \"key = value\"."
		return
	for id in ids:
		match _bulk_field.selected:
			Bulk.TERRAIN:
				map.provinces[id]["terrain"] = map.terrains.keys()[_bulk_choice.selected]
			Bulk.GROUP:
				if not map.is_water(id):
					map.assign(map.layer_above("province"), id, _group_ids[_bulk_choice.selected])
			Bulk.DATA:
				for key: String in data:
					MapTools.set_cell(map, key, map.provinces[id]["data"], MapData.value_text(data[key]))
	canvas.commit("%d rows changed" % ids.size())


func _export(path: String) -> void:
	var error := MapTools.write_csv(canvas.map, path)
	_count.text = "Exported · %s" % path.get_file() if error == OK else "Could not write: %s. Close the file if it is open in Excel." % error_string(error)


func _import(path: String) -> void:
	var result := MapTools.read_csv(canvas.map, path)
	if not result["error"].is_empty():
		_count.text = result["error"]
		return
	canvas.commit("CSV applied")
	_count.text = "%d rows changed%s" % [result["changed"], ", %d rows were not found on the map" % result["skipped"] if result["skipped"] > 0 else ""]
