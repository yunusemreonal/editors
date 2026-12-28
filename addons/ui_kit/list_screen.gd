@tool
extends "res://addons/ui_kit/editor_screen.gd"
## A screen with all things in a list on the left (search, groups), the selected one in the middle,
## and a table of all of them. The screens of the Machine Maker extend it.

const ThingTable = preload("res://addons/ui_kit/thing_table.gd")

var pages: TabContainer
var _list: ItemList
var _shown_keys := PackedStringArray()
var _search: LineEdit
var _group: OptionButton
var _new_name: LineEdit
var _side: VBoxContainer
var _form: VBoxContainer
var _facts: VBoxContainer
var _warnings: Label
var _table: ThingTable


# --- Written by the screens ---------------------------------------------------


## "machine"
func thing_name() -> String:
	return "thing"


## The definitions list that sorts the things into groups; empty for none.
func groups() -> Dictionary:
	return {}


## Key of the group this thing is in.
func group_of(_thing: Resource) -> String:
	return ""


## The rows for the selected thing.
func build_form(_box: VBoxContainer) -> void:
	pass


## What follows from the settings, next to the form. Shown again after every change.
func build_facts(_box: VBoxContainer) -> void:
	pass


func table_columns() -> Array[Dictionary]:
	return []


func problems_of(_thing: Resource) -> PackedStringArray:
	return []


## More pages next to "Edit" and "Table", and buttons above the list.
func build_more(_above: Container) -> void:
	pass


# --- The screen ---------------------------------------------------------------


func _build(into: Control) -> void:
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	into.add_child(split)
	_side = VBoxContainer.new()
	_side.custom_minimum_size.x = 210 * unit
	split.add_child(_side)
	var above := VBoxContainer.new()
	_side.add_child(above)
	var add_row := HBoxContainer.new()
	_side.add_child(add_row)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New %s" % thing_name()
	_new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	add_row.add_child(_new_name)
	button(add_row, "Add", _create_typed)
	var find_row := HBoxContainer.new()
	_side.add_child(find_row)
	_search = LineEdit.new()
	_search.placeholder_text = "Search"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: _fill_list())
	find_row.add_child(_search)
	_group = OptionButton.new()
	_group.item_selected.connect(func(_at: int) -> void: _fill_list())
	find_row.add_child(_group)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.fixed_icon_size = Vector2i(Vector2(22, 22) * unit)
	_list.item_selected.connect(func(at: int) -> void:
		if _list.get_item_metadata(at):
			select(_list.get_item_metadata(at)))
	_side.add_child(_list)
	pages = TabContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(pages)
	var edit := VBoxContainer.new()
	edit.name = "Edit"
	pages.add_child(edit)
	var columns := HSplitContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	edit.add_child(columns)
	var left := _column(columns, 320)
	_form = VBoxContainer.new()
	_form.add_theme_constant_override("separation", roundi(6 * unit))
	left.add_child(_form)
	var right := _column(columns, 240)
	right.get_parent().size_flags_stretch_ratio = 0.7
	_facts = VBoxContainer.new()
	right.add_child(_facts)
	# In a narrow window what follows from the settings goes below the form.
	# The room there is counts, not the size of the page: a wide form would keep itself wide.
	var fit := func() -> void:
		var wide := get_parent_control().size.x - _side.size.x > 720 * unit
		right.get_parent().visible = wide
		var place := right if wide else left
		if _facts.get_parent() != place:
			_facts.reparent.call_deferred(place, false)
	edit.resized.connect(fit)
	get_parent_control().resized.connect(fit)
	_warnings = label(edit, "", "warning")
	build_more(above)
	if table_columns():
		_table = ThingTable.new()
		_table.name = "Table"
		_table.things = func() -> Dictionary:
			var all := {}
			for key in keys():
				all[key] = read(key)
			return all
		_table.edited.connect(func(_things: Array) -> void:
			_history.clear()
			_future.clear()
			_fill_list()
			_show_selected())
		_table.picked.connect(func(key: String) -> void:
			select(key)
			pages.current_tab = 0)
		pages.add_child(_table)


## A column that scrolls.
func _column(parent: Control, least: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.x = least * unit
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(column)
	return column


func _create_typed() -> void:
	var title := _new_name.text.strip_edges()
	if title:
		_new_name.text = ""
		create(title)


func refresh() -> void:
	if not is_node_ready():
		return
	if def and not FileAccess.file_exists(def.resource_path):
		def = null
	if def == null and keys():
		def = read(keys()[0])
	_fill_groups()
	_fill_list()
	_show_selected()
	if _table:
		_table.columns = table_columns()
		_table.refresh()


func _fill_groups() -> void:
	var now: String = _group.get_selected_metadata() if _group.selected > 0 else ""
	_group.clear()
	_group.add_item("All")
	_group.set_item_metadata(0, "")
	if groups():
		for key: String in MadeLists.records(groups()):
			_group.add_item(MadeLists.title(groups(), key))
			_group.set_item_metadata(-1, key)
			if key == now:
				_group.select(_group.item_count - 1)
	_group.visible = _group.item_count > 1


func _fill_list() -> void:
	_list.clear()
	var wanted: String = _group.get_selected_metadata() if _group.selected > 0 else ""
	var search := _search.text.strip_edges().to_lower()
	var order: Array = [""] + (MadeLists.records(groups()).keys() if groups() else [])
	var by_group := {}
	for key in keys():
		var thing := read(key)
		if search and not title_of(thing).to_lower().contains(search) and not key.contains(search):
			continue
		var group := group_of(thing) if group_of(thing) in order else ""
		if wanted and group != wanted:
			continue
		by_group.get_or_add(group, []).append(key)
	for group: String in order:
		if not by_group.has(group):
			continue
		if group and by_group.size() > 1 or group and wanted == "":
			var at := _list.add_item(MadeLists.title(groups(), group), null, false)
			_list.set_item_custom_fg_color(at, TITLE_COLOR)
		for key: String in by_group[group]:
			var thing := read(key)
			var found := problems_of(thing)
			var at := _list.add_item(title_of(thing) + ("  ⚠" if found else ""), list_icon(thing))
			_list.set_item_metadata(at, key)
			_list.set_item_tooltip(at, "\n".join(found) if found else key)
			if def and key == def.id():
				_list.select(at)


func list_icon(thing: Resource) -> Texture2D:
	return thing.get("icon")


func _show_selected() -> void:
	clear(_form)
	if def == null:
		label(_form, "Nothing here yet. Type a name on the left and press Add.", "dim")
	else:
		head_row(_form)
		build_form(_form)
	_show_facts()


func _show_facts() -> void:
	clear(_facts)
	_warnings.text = ""
	if def:
		build_facts(_facts)
		var found := problems_of(def)
		_warnings.text = "⚠ " + "\n⚠ ".join(found) if found else ""
	_warnings.visible = _warnings.text != ""


func _on_changed(rebuild: bool) -> void:
	if rebuild:
		_show_selected()
	else:
		_show_facts()
	_fill_list()


## Selects a thing and shows its form, from another page or screen.
func open_thing(key: String) -> void:
	_search.text = ""
	_group.select(0)
	select(key)
	pages.current_tab = 0
