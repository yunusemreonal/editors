@tool
extends PanelContainer
## Main screen of the Map Workshop: toolbar, canvas and the info panel on the right.

const MapData = preload("map_data.gd")
const MapView = preload("map_view.gd")
const Canvas = preload("editor_canvas.gd")
const Generator = preload("map_generator.gd")
const Names = preload("map_names.gd")
const Deposits = preload("map_resources.gd")
const MapTools = preload("map_tools.gd")
const TableWindow = preload("table_window.gd")
const Templates = preload("templates.gd")
const Backups = preload("backups.gd")
const ThemeStore = preload("theme_store.gd")
const Definitions = preload("definitions_window.gd")
const ExportDialog = preload("export_dialog.gd")
const MapExport = preload("map_export.gd")
const SYMMETRY_NAMES := ["None", "Left → right", "Top → bottom", "Rotated half a turn"]
const MAP_FOLDER := "res://maps"
const TOOL_NAMES := ["Select", "Assign", "Brush", "Eraser", "Draw shape", "Knife", "Border", "River", "Strait", "Icon", "Continent", "Paste", "Text"]
const TOOL_TIPS := [
	"Select a region (1)", "Assign what the view shows by dragging (2)", "Grow the selected region by painting (3)",
	"Erase from the map (4)", "New region by free drawing (5)", "Split a region with a line (6)",
	"Smooth the border or make it jagged (7)", "Draw a river on a region border (8)", "Connect two sides of the sea (9)",
	"Place a site such as a city, castle or harbor (0)",
	"Paint rough land that gets divided into regions (K)", "Place the copied piece (Ctrl+V)",
	"Place curved text such as the name of a sea, mountain or region (T)",
]
enum Pending { NONE, OPEN, IMPORT, BLANK, GENERATE }

var canvas: Canvas
var path := ""

var _scale := 1.0
var _tool_buttons: Array[Button] = []
## Buttons by view number; empty for layers the map does not have.
var _mode_buttons: Array[Button] = []
var _mode_group := ButtonGroup.new()
var _layer_bar: HBoxContainer
## layer key -> button
var _layer_buttons := {}
var _undo_button: Button
var _redo_button: Button
var _title: Label
var _status: Label
var _brush_row: HBoxContainer
var _brush_slider: HSlider
var _protect_picker: OptionButton
var _inspector: VBoxContainer
var _open_dialog: FileDialog
var _save_dialog: FileDialog
var _import_dialog: FileDialog
var _reference_dialog: FileDialog
var _discard_dialog: ConfirmationDialog
var _generator_dialog: ConfirmationDialog
var _blank_dialog: ConfirmationDialog
var _error_dialog: AcceptDialog
var _generator_fields := {}
var _blank_fields := {}
var _resource_dialog: ConfirmationDialog
var _resource_name: LineEdit
var _resource_color: ColorPickerButton
var _resource_price: SpinBox
var _icon_dialog: FileDialog
var _table: TableWindow
var _definitions: Definitions
var _export_dialog: ExportDialog
var _json_dialog: FileDialog
var _generator_template: OptionButton
var _blank_template: OptionButton
var _templates: Array[Dictionary] = []
var _size_dialog: ConfirmationDialog
var _size_fields := {}
var _size_fill: OptionButton
var _size_result: Label
const BACKUP_MINUTES := [0, 1, 3, 5, 10, 20]
## Only on in the Godot editor; it does not write by itself in a game or a test.
var backups: Backups
var theme_store := ThemeStore.new()
var _backup_timer: Timer
var _backup_needed := false
var _backup_dialog: AcceptDialog
var _backup_list: ItemList
var _backup_entries: Array[Dictionary] = []
var _rescue_bar: HBoxContainer
var _issue_dialog: AcceptDialog
var _issue_list: ItemList
var _pending := Pending.NONE
var _rebuild_queued := false


func _ready() -> void:
	if Engine.is_editor_hint():
		_scale = EditorInterface.get_editor_scale()
	var root := VBoxContainer.new()
	add_child(root)
	_build_toolbar(root)
	_rescue_bar = HBoxContainer.new()
	_rescue_bar.hide()
	root.add_child(_rescue_bar)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	_build_tools(body)
	canvas = Canvas.new()
	canvas.custom_minimum_size = Vector2(300, 240) * _scale
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(canvas)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 290 * _scale
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_inspector = VBoxContainer.new()
	_inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector.add_theme_constant_override("separation", int(7 * _scale))
	scroll.add_child(_inspector)

	_status = Label.new()
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	root.add_child(_status)
	_build_dialogs()
	_table = TableWindow.new()
	_table.canvas = canvas
	add_child(_table)
	_definitions = Definitions.new()
	_definitions.canvas = canvas
	_definitions.theme_store = theme_store
	_definitions.use_requested.connect(_use_definition)
	add_child(_definitions)
	_export_dialog = ExportDialog.new()
	_export_dialog.canvas = canvas
	_export_dialog.finished.connect(func(text: String, error: bool) -> void:
		if error:
			_fail(text)
		else:
			_status.text = text)
	add_child(_export_dialog)
	_json_dialog = _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, ["*.json ; JSON"], _write_json)
	_json_dialog.access = FileDialog.ACCESS_FILESYSTEM

	canvas.selection_changed.connect(_queue_rebuild)
	canvas.committed.connect(_on_committed)
	canvas.tool_changed.connect(_on_tool_changed)
	canvas.message.connect(func(text: String) -> void: _status.text = text)
	var first := Generator.generate({
		"size": Vector2i(768, 480), "seed": 7, "water": 0.52, "province_size": 30.0,
		"per_state": 5, "countries": 8, "islands": 0.35,
	})
	theme_store.join(first)
	canvas.open(first)
	canvas.set_mode(MapView.Mode.COUNTRY)
	canvas.set_tool(Canvas.Tool.SELECT)
	if Engine.is_editor_hint():
		start_backups(Backups.new())


## Unsaved work must not be lost when the editor closes or the project reloads.
func _exit_tree() -> void:
	if has_unsaved_changes():
		backup_now()


func has_unsaved_changes() -> bool:
	return canvas != null and canvas.dirty


## Ctrl+S: only writes a map that was saved to a file before.
func save_if_named() -> void:
	# Also runs when Godot closes. The user may have chosen "Don't save"; then the work is in the backup.
	if not is_inside_tree() or not has_unsaved_changes():
		return
	if path.is_empty():
		_status.text = "The map has not been saved to a file yet. Name it with the Save button first."
	else:
		_write(path)


# --- Backups ------------------------------------------------------------------

func start_backups(store: Backups) -> void:
	backups = store
	_backup_timer = Timer.new()
	_backup_timer.timeout.connect(_on_backup_time)
	add_child(_backup_timer)
	_set_backup_interval(backups.interval)
	canvas.committed.connect(func() -> void: _backup_needed = true)
	_show_rescue()


func _set_backup_interval(minutes: int) -> void:
	if backups.interval != minutes:
		backups.interval = minutes
	if minutes > 0:
		_backup_timer.start(minutes * 60.0)
	else:
		_backup_timer.stop()


func _on_backup_time() -> void:
	if not has_unsaved_changes() or not _backup_needed:
		return
	if canvas.is_stroking():
		# If in the middle of a drawing, try again shortly.
		_backup_timer.start(5.0)
		return
	_backup_timer.start(maxi(1, backups.interval) * 60.0)
	backup_now()


## Backs up the current state of the map. The original file does not change.
func backup_now() -> void:
	if backups == null or backups.interval == 0:
		return
	var error := backups.write(canvas.map, path)
	_backup_needed = error != OK
	if error == OK:
		_status.text = "Automatic backup made · %s" % Time.get_time_string_from_system().left(5)
	else:
		_status.text = "Automatic backup failed: %s" % error_string(error)


## If an unsaved map is left from the last session, tells about it with a bar at the top.
func _show_rescue() -> void:
	var entry := backups.unsaved()
	if entry.is_empty():
		return
	for child in _rescue_bar.get_children():
		child.queue_free()
	var text := _label("You have an unsaved map: %s · %s" % [entry["title"], entry["time"]])
	text.modulate = Color("#ffd86b")
	_rescue_bar.add_child(text)
	_button(_rescue_bar, "Restore", func() -> void: restore_backup(entry))
	_button(_rescue_bar, "No need", func() -> void:
		backups.settle()
		_rescue_bar.hide(), "The backup is not deleted, it stays in the Backups window")
	_rescue_bar.show()


## Opens a backup. The original file only changes when Save is pressed.
func restore_backup(entry: Dictionary) -> void:
	var map := backups.read(entry["file"])
	if map == null:
		_fail("This backup could not be read.")
		return
	_show_map(map, entry["source"])
	canvas.dirty = true
	_backup_needed = false
	backups._store("state", "unsaved", entry["file"])
	_update_title()
	_backup_dialog.hide()
	_status.text = "Backup of %s opened. Save it if you like it; the original file does not change unless you save." % entry["time"]


func _ask_backups() -> void:
	if backups == null:
		return
	_backup_entries = backups.all()
	_backup_list.clear()
	for entry in _backup_entries:
		_backup_list.add_item("%s   %s" % [entry["time"], entry["title"]])
	if _backup_entries.is_empty():
		_backup_list.add_item("No backups yet.", null, false)
	_backup_dialog.popup_centered()


func _build_backup_dialog() -> void:
	_backup_dialog = AcceptDialog.new()
	_backup_dialog.title = "Backups"
	_backup_dialog.ok_button_text = "Close"
	add_child(_backup_dialog)
	var column := VBoxContainer.new()
	_backup_dialog.add_child(column)
	var line := HBoxContainer.new()
	column.add_child(line)
	line.add_child(_label("Automatic backup"))
	var picker := OptionButton.new()
	for minutes: int in BACKUP_MINUTES:
		picker.add_item("every %d minutes" % minutes if minutes > 0 else "Off")
	picker.item_selected.connect(func(index: int) -> void: _set_backup_interval(BACKUP_MINUTES[index]))
	line.add_child(picker)
	_backup_dialog.about_to_popup.connect(func() -> void: picker.select(maxi(0, BACKUP_MINUTES.find(backups.interval))))
	_backup_list = ItemList.new()
	_backup_list.custom_minimum_size = Vector2(480, 320) * _scale
	_backup_list.item_activated.connect(_restore_at)
	column.add_child(_backup_list)
	column.add_child(_label("The last %d backups of each map are kept. Restoring does not change the original file." % Backups.KEEP))
	var actions := HBoxContainer.new()
	column.add_child(actions)
	_button(actions, "Restore selected", func() -> void:
		if not _backup_list.get_selected_items().is_empty():
			_restore_at(_backup_list.get_selected_items()[0]))
	_button(actions, "Open folder", func() -> void:
		DirAccess.make_dir_recursive_absolute(backups.folder)
		OS.shell_open(ProjectSettings.globalize_path(backups.folder)))


func _restore_at(index: int) -> void:
	if index < _backup_entries.size():
		restore_backup(_backup_entries[index])


# --- Building the interface ---------------------------------------------------


func _build_toolbar(parent: Control) -> void:
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", int(6 * _scale))
	parent.add_child(bar)
	_button(bar, "Random world...", _request.bind(Pending.GENERATE), "Generate a new world")
	_button(bar, "Empty map...", _request.bind(Pending.BLANK))
	_button(bar, "Open...", _request.bind(Pending.OPEN))
	_button(bar, "Save", _save)
	_button(bar, "Save as...", _save_as)
	_button(bar, "Backups...", _ask_backups, "See and restore automatic backups, set how often they are made")
	_button(bar, "Import...", _request.bind(Pending.IMPORT), "A PNG where each region has its own color, or a province_editor JSON file")
	var out := MenuButton.new()
	out.text = "Export..."
	out.flat = false
	out.tooltip_text = "Save the map as a picture or as data that other programs can read"
	out.get_popup().add_item("Picture (PNG, JPG, WebP)...")
	out.get_popup().add_item("Data (JSON)...")
	out.get_popup().index_pressed.connect(func(index: int) -> void:
		if index == 0:
			_export_dialog.ask(path if path else "map")
		else:
			_json_dialog.current_file = (path.get_file().get_basename() if path else "map") + ".json"
			_json_dialog.popup_centered_ratio(0.6))
	bar.add_child(out)
	bar.add_child(VSeparator.new())
	_undo_button = _button(bar, "Undo", func() -> void: canvas.undo(), "Ctrl+Z")
	_redo_button = _button(bar, "Redo", func() -> void: canvas.redo(), "Ctrl+Y")
	_button(bar, "Fit", func() -> void: canvas.fit(), "Fit the map to the screen (F)")
	_button(bar, "Size...", _ask_size, "Extend or crop the map at its edges")
	_button(bar, "Definitions...", func() -> void: _definitions.open(), "Layers, terrains, resources, data fields, sites, themes, info box, templates")
	_button(bar, "Table...", func() -> void: _table.open(), "Search, sort, change in bulk, exchange with Excel")
	_button(bar, "Check...", _show_issues, "Find problems such as places without an owner or separate pieces")
	bar.add_child(VSeparator.new())
	_mode_buttons.resize(MapView.Mode.size())
	_add_mode(bar, MapView.Mode.TERRAIN, "Terrain")
	_layer_bar = HBoxContainer.new()
	_layer_bar.add_theme_constant_override("separation", int(6 * _scale))
	bar.add_child(_layer_bar)
	_add_mode(bar, MapView.Mode.RESOURCE, "Resource")
	_add_mode(bar, MapView.Mode.FIELD, "Data")
	bar.add_child(VSeparator.new())
	_title = Label.new()
	bar.add_child(_title)


func _add_mode(parent: Control, mode: MapView.Mode, title: String) -> void:
	_mode_buttons[mode] = _button(parent, title, func() -> void: canvas.set_mode(mode))
	_mode_buttons[mode].toggle_mode = true
	_mode_buttons[mode].button_group = _mode_group


func _build_tools(parent: Control) -> void:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 96 * _scale
	parent.add_child(column)
	var group := ButtonGroup.new()
	for i in TOOL_NAMES.size():
		var button := _button(column, TOOL_NAMES[i], func() -> void: canvas.set_tool(i as Canvas.Tool), TOOL_TIPS[i])
		button.toggle_mode = true
		button.button_group = group
		_tool_buttons.append(button)


func _build_dialogs() -> void:
	_open_dialog = _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.res ; Map"], _open_path)
	_save_dialog = _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, ["*.res ; Map"], _write)
	_import_dialog = _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.png, *.bmp, *.json ; Picture or JSON"], _import_path)
	_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_reference_dialog = _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.png, *.jpg, *.jpeg, *.webp ; Picture"], _load_reference)
	_reference_dialog.access = FileDialog.ACCESS_FILESYSTEM

	_resource_dialog = _form_dialog("New resource", "Add", _create_resource)
	var fields := _resource_dialog.get_child(0, false) as GridContainer
	fields.add_child(_label("Name"))
	_resource_name = LineEdit.new()
	_resource_name.placeholder_text = "Iron ore"
	_resource_name.custom_minimum_size.x = 200 * _scale
	fields.add_child(_resource_name)
	_resource_dialog.register_text_enter(_resource_name)
	fields.add_child(_label("Color"))
	_resource_color = ColorPickerButton.new()
	_resource_color.edit_alpha = false
	_resource_color.custom_minimum_size.y = 30 * _scale
	fields.add_child(_resource_color)
	_resource_price = _spin_row(fields, "Unit price", 0, 1000000, 10, 0.01)
	_icon_dialog = _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.png, *.svg, *.webp, *.jpg ; Icon"], _set_resource_icon)

	_issue_dialog = AcceptDialog.new()
	_issue_dialog.ok_button_text = "Close"
	_issue_list = ItemList.new()
	_issue_list.custom_minimum_size = Vector2(520, 340) * _scale
	_issue_list.item_selected.connect(_go_to_issue)
	_issue_dialog.add_child(_issue_list)
	add_child(_issue_dialog)

	_error_dialog = AcceptDialog.new()
	_error_dialog.title = "Map Workshop"
	add_child(_error_dialog)
	_discard_dialog = ConfirmationDialog.new()
	_discard_dialog.title = "Unsaved changes"
	_discard_dialog.dialog_text = "The map has unsaved changes. They are lost if you continue."
	_discard_dialog.ok_button_text = "Continue without saving"
	_discard_dialog.cancel_button_text = "Cancel"
	_discard_dialog.confirmed.connect(_run_pending)
	add_child(_discard_dialog)

	_generator_dialog = _form_dialog("Random world", "Generate", _generate)
	var grid := _generator_dialog.get_child(0, false) as GridContainer
	_generator_fields["width"] = _spin_row(grid, "Width (pixels)", 256, MapData.MAX_SIZE, 768, 64)
	_generator_fields["height"] = _spin_row(grid, "Height (pixels)", 256, MapData.MAX_SIZE, 480, 32)
	_generator_fields["water"] = _spin_row(grid, "Water (%)", 0, 90, 52, 1)
	_generator_fields["islands"] = _spin_row(grid, "Fragmentation (%)", 0, 100, 35, 5)
	_generator_fields["province_size"] = _spin_row(grid, "Region size (pixels)", 12, 120, 30, 1)
	_generator_fields["per_state"] = _spin_row(grid, "Regions per 2nd layer", 1, 40, 5, 1)
	_generator_fields["countries"] = _spin_row(grid, "Number of the 3rd layer", 0, 200, 8, 1)
	_generator_fields["rivers"] = _spin_row(grid, "River density (%)", 0, 100, 50, 5)
	_generator_fields["seed"] = _spin_row(grid, "Seed (same number = same world)", 0, 999999, 7, 1)
	_generator_template = _template_row(grid)
	_blank_dialog = _form_dialog("Empty map", "Create", _create_blank)
	grid = _blank_dialog.get_child(0, false) as GridContainer
	_blank_fields["width"] = _spin_row(grid, "Width (pixels)", 64, MapData.MAX_SIZE, 1024, 64)
	_blank_fields["height"] = _spin_row(grid, "Height (pixels)", 64, MapData.MAX_SIZE, 640, 32)
	_blank_template = _template_row(grid)

	_build_backup_dialog()
	_size_dialog = _form_dialog("Map size", "Apply", _apply_size)
	grid = _size_dialog.get_child(0, false) as GridContainer
	for side: Array in [["left", "Add on the left"], ["right", "Add on the right"], ["top", "Add at the top"], ["bottom", "Add at the bottom"]]:
		_size_fields[side[0]] = _spin_row(grid, side[1], -MapData.MAX_SIZE, MapData.MAX_SIZE, 0, 1)
		_size_fields[side[0]].value_changed.connect(func(_value: float) -> void: _preview_size())
	grid.add_child(_label("Added area"))
	_size_fill = _choice(["Make it sea", "Leave it empty"], 0, func(_index: int) -> void: pass)
	grid.add_child(_size_fill)
	grid.add_child(_label("Type a negative number to crop."))
	_button(grid, "Crop to selection", _fit_size_to_selection, "Pulls the frame around the selected places with a margin of 20 pixels")
	grid.add_child(_label("Result"))
	_size_result = _label("")
	grid.add_child(_size_result)
	_size_dialog.visibility_changed.connect(func() -> void:
		if not _size_dialog.visible:
			canvas.frame_preview = Rect2i()
			canvas.refresh_overlay())


func _template_row(grid: Control) -> OptionButton:
	grid.add_child(_label("Template"))
	var picker := OptionButton.new()
	grid.add_child(picker)
	return picker


## The first option is the definitions of the open map; the rest are built-in and saved templates.
func _fill_templates(picker: OptionButton) -> void:
	_templates = [Templates.of_map(canvas.map, "Definitions of the open map")]
	_templates.append_array(Templates.all())
	var before := maxi(0, picker.selected)
	picker.clear()
	for template in _templates:
		picker.add_item(template["title"])
	picker.select(before if before < picker.item_count else 0)


func _ask_size() -> void:
	for spin: SpinBox in _size_fields.values():
		spin.set_value_no_signal(0)
	_preview_size()
	_size_dialog.popup_centered()


## New frame from the margins typed in the window, in current map coordinates.
func _new_frame() -> Rect2i:
	var start := Vector2i(-int(_size_fields["left"].value), -int(_size_fields["top"].value))
	var end := canvas.map.size + Vector2i(int(_size_fields["right"].value), int(_size_fields["bottom"].value))
	return Rect2i(start, end - start)


func _preview_size() -> void:
	var frame := _new_frame()
	_size_result.text = "%d × %d" % [frame.size.x, frame.size.y]
	canvas.frame_preview = frame
	canvas.refresh_overlay()


func _fit_size_to_selection() -> void:
	var area := Rect2i()
	for id: int in canvas.targets():
		var rect: Rect2i = canvas.map.stats[id]["rect"]
		area = rect if not area.has_area() else area.merge(rect)
	if not area.has_area():
		_size_result.text = "Select on the map first"
		return
	area = area.grow(20)
	_size_fields["left"].value = -area.position.x
	_size_fields["top"].value = -area.position.y
	_size_fields["right"].value = area.end.x - canvas.map.size.x
	_size_fields["bottom"].value = area.end.y - canvas.map.size.y


func _apply_size() -> void:
	var problem := canvas.resize_map(_new_frame(), _size_fill.selected == 0)
	if not problem.is_empty():
		_fail(problem)


func _file_dialog(mode: FileDialog.FileMode, filters: Array, action: Callable) -> FileDialog:
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_RESOURCES
	dialog.file_mode = mode
	dialog.filters = PackedStringArray(filters)
	dialog.file_selected.connect(action)
	add_child(dialog)
	return dialog


func _form_dialog(title: String, ok_text: String, action: Callable) -> ConfirmationDialog:
	var dialog := ConfirmationDialog.new()
	dialog.title = title
	dialog.ok_button_text = ok_text
	dialog.cancel_button_text = "Cancel"
	dialog.confirmed.connect(action)
	var grid := GridContainer.new()
	grid.columns = 2
	dialog.add_child(grid)
	add_child(dialog)
	return dialog


func _spin_row(grid: Control, title: String, low: float, high: float, value: float, step: float) -> SpinBox:
	grid.add_child(_label(title))
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.value = value
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(spin)
	return spin


func _button(parent: Control, title: String, action: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = title
	button.tooltip_text = tip
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


# --- File actions -------------------------------------------------------------


func _request(action: Pending) -> void:
	_pending = action
	if canvas.dirty:
		_discard_dialog.popup_centered()
	else:
		_run_pending()


func _run_pending() -> void:
	match _pending:
		Pending.OPEN:
			_open_dialog.popup_centered_ratio(0.6)
		Pending.IMPORT:
			_import_dialog.popup_centered_ratio(0.6)
		Pending.BLANK:
			_fill_templates(_blank_template)
			_blank_dialog.popup_centered()
		Pending.GENERATE:
			_generator_fields["seed"].value = randi() % 1000000
			_fill_templates(_generator_template)
			_generator_dialog.popup_centered()
	_pending = Pending.NONE


func _generate() -> void:
	_status.text = "Generating world..."
	await get_tree().process_frame
	await get_tree().process_frame
	var started := Time.get_ticks_msec()
	var map := Generator.generate({
		"size": Vector2i(int(_generator_fields["width"].value), int(_generator_fields["height"].value)),
		"seed": int(_generator_fields["seed"].value),
		"water": _generator_fields["water"].value / 100.0,
		"rivers": _generator_fields["rivers"].value / 100.0,
		"islands": _generator_fields["islands"].value / 100.0,
		"province_size": _generator_fields["province_size"].value,
		"per_state": int(_generator_fields["per_state"].value),
		"countries": int(_generator_fields["countries"].value),
	})
	if _templates:
		Templates.apply(map, _templates[_generator_template.selected], true)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(_generator_fields["seed"].value)
		for key: String in map.resources:
			Deposits.place_deposits(map, key, rng)
	_show_map(map, "")
	_status.text = "Generated · %s (%.1f s)" % [map.summary(), (Time.get_ticks_msec() - started) / 1000.0]


func _create_blank() -> void:
	var map := MapData.new()
	map.create_blank(Vector2i(int(_blank_fields["width"].value), int(_blank_fields["height"].value)))
	if _templates:
		Templates.apply(map, _templates[_blank_template.selected], true)
	_show_map(map, "")
	_mode_buttons[MapView.Mode.PROVINCE].button_pressed = true
	canvas.set_mode(MapView.Mode.PROVINCE)
	canvas.set_tool(Canvas.Tool.LASSO)


func _show_map(map: MapData, from: String) -> void:
	# A map left without saving can be brought back from the Backups window.
	if backups:
		if has_unsaved_changes():
			backup_now()
		backups.settle()
		_rescue_bar.hide()
	path = from
	theme_store.join(map)
	canvas.view.field_key = ""
	canvas.view.resource_key = ""
	canvas.open(map)


func _open_path(file: String) -> void:
	var loaded := ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not loaded is MapData or not loaded.is_valid():
		_fail("This file is not a Map Workshop map.")
		return
	_show_map(loaded, file)
	_status.text = "Opened · %s" % file


func _import_path(file: String) -> void:
	var result: Variant
	if file.get_extension().to_lower() == "json":
		result = Generator.from_polygon_json(FileAccess.get_file_as_string(file))
	else:
		var image := Image.load_from_file(file)
		result = Generator.from_image(image) if image else "The picture could not be opened."
	if result is String:
		_fail(result)
		return
	_show_map(result, "")
	canvas.dirty = true
	_update_title()
	_status.text = "Imported: %d regions" % canvas.map.provinces.size()


func _save() -> void:
	if path.is_empty():
		_save_as()
	else:
		_write(path)


func _save_as() -> void:
	DirAccess.make_dir_recursive_absolute(MAP_FOLDER)
	_save_dialog.current_dir = MAP_FOLDER
	_save_dialog.current_file = path.get_file() if path else "map.res"
	_save_dialog.popup_centered_ratio(0.6)


func _write(file: String) -> void:
	canvas.map.pack()
	var error := ResourceSaver.save(canvas.map, file, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		_fail("The map could not be saved: %s" % error_string(error))
		return
	path = file
	canvas.dirty = false
	if backups:
		_backup_needed = false
		backups.settle()
		_rescue_bar.hide()
	_update_title()
	_status.text = "Saved · %s" % file
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(file)
		# ProvinceMapView nodes in open scenes should see the new state too.
		if ResourceLoader.has_cached(file):
			ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)


func _write_json(file: String) -> void:
	var error := MapExport.save_json(canvas.map, file)
	if error != OK:
		_fail("The JSON could not be saved: %s" % error_string(error))
	else:
		_status.text = "Saved · %s and next to it %s_provinces.png" % [file, file.get_file().get_basename()]


func _fail(text: String) -> void:
	_status.text = text
	_error_dialog.dialog_text = text
	_error_dialog.popup_centered()


func _load_reference(file: String) -> void:
	var image := Image.load_from_file(file)
	if image == null:
		_fail("The picture could not be opened.")
		return
	canvas.reference = ImageTexture.create_from_image(image)
	canvas.refresh_overlay()
	_queue_rebuild()


func _ask_resource() -> void:
	_resource_name.text = ""
	_resource_color.color = MapData.color_for(canvas.map.resources.size() + 3, 0.7, 0.85)
	_resource_dialog.popup_centered()
	_resource_name.grab_focus()


func _create_resource() -> void:
	var title := _resource_name.text.strip_edges()
	var key := MapData.key_for(title)
	if key.is_empty():
		_fail("Give the resource a name.")
		return
	for records: Dictionary in [canvas.map.resources, canvas.map.fields]:
		if records.has(key):
			_fail("\"%s\" already exists." % records[key]["name"])
			return
	canvas.map.add_resource(title, _resource_color.color, _resource_price.value)
	_use_resource(key, "%s added. Type the amount, then drag on the map." % title)


## Selects the resource and makes it ready to spread.
func _use_resource(key: String, text: String) -> void:
	canvas.view.resource_key = key
	_mode_buttons[MapView.Mode.RESOURCE].button_pressed = true
	canvas.set_mode(MapView.Mode.RESOURCE)
	canvas.set_tool(Canvas.Tool.ASSIGN)
	if canvas.assign_amount <= 0.0:
		canvas.assign_amount = 50.0
	canvas.commit(text)


func _set_resource_icon(file: String) -> void:
	canvas.map.resources[canvas.view.active_resource()]["icon"] = file
	canvas.commit("Icon changed")


func _scatter_resource() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var key := canvas.view.active_resource()
	var title: String = canvas.map.resources[key]["name"]
	var placed := Deposits.place_deposits(canvas.map, key, rng)
	if placed == 0:
		_status.text = "There is no suitable terrain for %s on the map. You can place it by hand with the assign tool." % title
	else:
		canvas.commit("%s was put in %d places" % [title, placed])


## "Use on map" in the definitions window: opens the matching view and tool.
func _use_definition(tab: Definitions.Tab, key: String) -> void:
	_definitions.hide()
	match tab:
		Definitions.Tab.LAYERS:
			canvas.show_layer(key)
			_layer_buttons[key].button_pressed = true
		Definitions.Tab.THEMES:
			canvas.map.theme = key
			canvas.commit("Theme: %s" % canvas.map.themes[key]["name"])
		Definitions.Tab.TERRAINS:
			canvas.assign_terrain = key
			_open_mode(MapView.Mode.TERRAIN)
			canvas.set_tool(Canvas.Tool.ASSIGN)
		Definitions.Tab.RESOURCES:
			canvas.view.resource_key = key
			_open_mode(MapView.Mode.RESOURCE)
			canvas.set_tool(Canvas.Tool.ASSIGN)
		Definitions.Tab.FIELDS:
			canvas.show_field(key)
			_open_mode(MapView.Mode.FIELD)
			canvas.set_tool(Canvas.Tool.ASSIGN)
		Definitions.Tab.SITES:
			canvas.site_type = key
			canvas.set_tool(Canvas.Tool.SITE)


func _open_mode(mode: MapView.Mode) -> void:
	_mode_buttons[mode].button_pressed = true
	canvas.set_mode(mode)


func _scatter_missing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var map := canvas.map
	var done := PackedStringArray()
	var unsuitable := PackedStringArray()
	for key: String in map.resources:
		if map.provinces.keys().any(func(id: int) -> bool: return map.resource_amount(id, key) > 0.0):
			continue
		if Deposits.place_deposits(map, key, rng) > 0:
			done.append(map.resources[key]["name"])
		else:
			unsuitable.append(map.resources[key]["name"])
	var text := "Spread: %s" % ", ".join(done) if done else "Every resource is already on the map."
	if unsuitable:
		text += " · No suitable terrain: %s" % ", ".join(unsuitable)
		if done.is_empty():
			text = "No suitable terrain: %s" % ", ".join(unsuitable)
	if done:
		canvas.commit(text)
	else:
		_status.text = text


## Numeric fields typed by hand into the game data that are not defined as resources yet.
func _loose_numbers() -> Array[String]:
	var found := {}
	for province: Dictionary in canvas.map.provinces.values():
		for key: Variant in province["data"]:
			var value: Variant = province["data"][key]
			if (value is int or value is float) and not canvas.map.resources.has(str(key)) and not canvas.map.fields.has(str(key)):
				found[str(key)] = true
	var result: Array[String] = []
	result.assign(found.keys())
	return result


func _show_issues() -> void:
	var issues := MapTools.find_issues(canvas.map)
	_issue_list.clear()
	for issue in issues:
		_issue_list.add_item(issue["text"])
		_issue_list.set_item_metadata(_issue_list.item_count - 1, issue["ids"])
	if issues.is_empty():
		_issue_list.add_item("No problems found.", null, false)
	_issue_dialog.title = "Check: %d findings" % issues.size()
	_issue_dialog.popup_centered()


func _go_to_issue(index: int) -> void:
	var ids: Array = _issue_list.get_item_metadata(index)
	if not ids.is_empty():
		canvas.select(ids)
		canvas.focus_on(ids)


func _rename_country(country: int) -> void:
	var map := canvas.map
	var culture: String = map.countries[country].get("culture", "fantasy")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var used := {}
	for records: Dictionary in map.layers.keys().map(map.records_of):
		for record: Dictionary in records.values():
			used[record["name"]] = true
	map.countries[country]["name"] = Names.country_name(culture, rng, used)
	var lands := map.provinces_in_country(country)
	var kind := map.layer_below("country")
	while kind and kind != "province":
		var renamed := {}
		for id in lands:
			var group := map.id_of(kind, id)
			if map.records_of(kind).has(group) and not renamed.has(group):
				renamed[group] = true
				map.records_of(kind)[group]["name"] = Names.place_name(culture, rng, used)
		kind = map.layer_below(kind)
	for id in lands:
		map.provinces[id]["name"] = Names.place_name(culture, rng, used)
	canvas.commit("Names renewed")


func _add_rivers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var made := Generator.add_rivers(canvas.map, 0.4, rng)
	if made == 0:
		_status.text = "Rivers need a mountain or hill a few regions away from the sea."
	else:
		canvas.commit("%d rivers added" % made)


# --- Info panel ---------------------------------------------------------------


func _on_committed() -> void:
	_undo_button.disabled = not canvas.can_undo()
	_redo_button.disabled = not canvas.can_redo()
	theme_store.follow(canvas.map)
	_update_modes()
	_update_title()
	_queue_rebuild()


## Matches the layer buttons to the layers of the map.
func _update_modes() -> void:
	var map := canvas.map
	if _layer_buttons.keys() != map.layers.keys():
		for kind: String in _layer_buttons:
			_mode_buttons[MapView.mode_of(kind)] = null
			_layer_buttons[kind].queue_free()
		_layer_buttons.clear()
		for kind: String in map.layers:
			var button := _button(_layer_bar, "", func() -> void: canvas.show_layer(kind))
			button.toggle_mode = true
			button.button_group = _mode_group
			_layer_buttons[kind] = button
			_mode_buttons[MapView.mode_of(kind)] = button
	for kind: String in _layer_buttons:
		_layer_buttons[kind].text = map.layer(kind)
	if canvas.view.mode in [MapView.Mode.TERRAIN, MapView.Mode.RESOURCE, MapView.Mode.FIELD]:
		return
	var shown := canvas.view._layer_shown()
	_layer_buttons[shown].button_pressed = true
	if shown != canvas.view._layer_wanted():
		canvas.show_layer(shown)


func _on_tool_changed() -> void:
	for i in _tool_buttons.size():
		_tool_buttons[i].set_pressed_no_signal(i == canvas.tool)
	if is_instance_valid(_brush_slider) and _brush_slider.is_inside_tree():
		_brush_slider.set_value_no_signal(canvas.brush_radius)
	_queue_rebuild()


func _update_title() -> void:
	_title.text = (path.get_file() if path else "Untitled map") + (" •" if canvas.dirty else "")


func _queue_rebuild() -> void:
	if not _rebuild_queued:
		_rebuild_queued = true
		_rebuild_inspector.call_deferred()


func _rebuild_inspector() -> void:
	_rebuild_queued = false
	for child in _inspector.get_children():
		_inspector.remove_child(child)
		child.queue_free()
	if canvas.map == null:
		return
	_build_tool_options()
	match canvas.view.mode:
		MapView.Mode.STATE, MapView.Mode.COUNTRY, MapView.Mode.REALM, MapView.Mode.LAYER:
			_build_group_section(canvas.view._layer_shown())
		MapView.Mode.FIELD:
			_build_field_section()
			if canvas.view._layer_shown() == "province":
				_build_province_section()
			else:
				_build_group_section(canvas.view._layer_shown())
		MapView.Mode.RESOURCE:
			_build_resource_section()
			_build_province_section()
		_:
			_build_province_section()
	_build_map_section()


func _heading(text: String) -> void:
	if _inspector.get_child_count() > 0:
		_inspector.add_child(HSeparator.new())
	var label := _label(text)
	label.add_theme_font_size_override("font_size", int(17 * _scale))
	_inspector.add_child(label)


func _row(title: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var label := _label(title)
	label.custom_minimum_size.x = 84 * _scale
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	_inspector.add_child(row)


func _note(text: String) -> void:
	var label := _label(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate.a = 0.75
	_inspector.add_child(label)


func _build_tool_options() -> void:
	if canvas.tool == Canvas.Tool.PASTE:
		_build_paste_options()
	if canvas.tool in [Canvas.Tool.BRUSH, Canvas.Tool.ERASE, Canvas.Tool.BORDER, Canvas.Tool.LAND]:
		_heading("Continent brush" if canvas.tool == Canvas.Tool.LAND else "Brush")
		if canvas.tool == Canvas.Tool.BORDER:
			_row("Effect", _choice(["Smooth", "Make jagged"], int(canvas.roughen), func(index: int) -> void: canvas.roughen = index == 1))
		_brush_slider = HSlider.new()
		_brush_slider.min_value = 2
		_brush_slider.max_value = 120
		_brush_slider.value = canvas.brush_radius
		_brush_slider.value_changed.connect(func(value: float) -> void: canvas.brush_radius = value)
		_row("Size", _brush_slider)
	if canvas.tool == Canvas.Tool.LAND:
		_row("Terrain", _terrain_picker(canvas.assign_terrain, func(terrain: String) -> void: canvas.assign_terrain = terrain))
		_cell_rows()
		_inspector.add_child(_check("Make the coast jagged", canvas.rough_coast, func(on: bool) -> void: canvas.rough_coast = on))
		_note("Paint a rough shape. It does not touch existing land or locked places.")
	if canvas.tool in [Canvas.Tool.BRUSH, Canvas.Tool.LASSO]:
		if canvas.tool == Canvas.Tool.LASSO:
			_heading("Draw shape")
		_protect_picker = OptionButton.new()
		for title in ["Everything", "Only the empty area", "Land (protect the sea)", "Sea (protect the land)"]:
			_protect_picker.add_item(title)
		_protect_picker.select(canvas.protect)
		_protect_picker.item_selected.connect(func(index: int) -> void: canvas.protect = index as Canvas.Protect)
		_row("Draw over", _protect_picker)
	if canvas.tool == Canvas.Tool.ASSIGN:
		_heading("To assign")
		match canvas.view.mode:
			MapView.Mode.TERRAIN:
				_row("Terrain", _terrain_picker(canvas.assign_terrain, func(terrain: String) -> void: canvas.assign_terrain = terrain))
			MapView.Mode.STATE, MapView.Mode.COUNTRY, MapView.Mode.REALM, MapView.Mode.LAYER:
				var kind := canvas.view._layer_shown()
				_row(canvas.map.layer(kind), _record_picker(canvas.map.records_of(kind), canvas.assign_groups.get(kind, 0), "None", func(id: int) -> void: canvas.assign_groups[kind] = id))
				_button(_inspector, "Add new: %s" % canvas.map.layer(kind), _add_group.bind(kind))
			MapView.Mode.RESOURCE:
				var key := canvas.view.active_resource()
				if key.is_empty():
					_note("Add a new resource below first.")
				else:
					_row(canvas.map.resources[key]["name"], _number_box(canvas.assign_amount, func(value: float) -> void: canvas.assign_amount = value))
					_note("Drag on the map. Type 0 to delete.")
			MapView.Mode.FIELD:
				_build_value_target()
			_:
				_note("Choose another view at the top: terrain, resource, data or an upper layer.")
	if canvas.tool == Canvas.Tool.TEXT:
		_build_text_options()
	if canvas.tool == Canvas.Tool.SITE:
		_build_site_options()


func _check(title: String, on: bool, action: Callable) -> CheckBox:
	var box := CheckBox.new()
	box.text = title
	box.button_pressed = on
	box.toggled.connect(action)
	return box


## Shared settings of the continent brush and re-dividing.
func _cell_rows() -> void:
	var cell := SpinBox.new()
	cell.min_value = 10
	cell.max_value = 200
	cell.value = canvas.cell_size
	cell.value_changed.connect(func(value: float) -> void: canvas.cell_size = value)
	_row("Region size", cell)
	var above := canvas.map.layer_above("province")
	if above.is_empty():
		return
	var group := SpinBox.new()
	group.max_value = 60
	group.value = canvas.group_size
	group.value_changed.connect(func(value: float) -> void: canvas.group_size = int(value))
	group.tooltip_text = "About how many regions each new record gets. 0: do not make new records"
	_row("Per %s" % canvas.map.layer(above), group)


func _build_rebuild_section() -> void:
	_heading("Divide again")
	_cell_rows()
	_button(_inspector, "Divide the selected area again", func() -> void: canvas.rebuild_selected(),
		"The outer border, terrain, owner and total amounts stay; the inner borders are drawn again. Press again if you do not like it.")


func _build_paste_options() -> void:
	_heading("Paste")
	if canvas.clipboard.is_empty():
		_note("Nothing copied. Select on the map and press Ctrl+C.")
		return
	_note("%d regions · angle %d°%s" % [canvas.clipboard["provinces"].size(), roundi(rad_to_deg(canvas.paste_angle)), " · mirrored" if canvas.paste_flip else ""])
	_inspector.add_child(_check("Write over land too", canvas.paste_over_land, func(on: bool) -> void: canvas.paste_over_land = on))
	_inspector.add_child(_check("With their owners", canvas.paste_owners, func(on: bool) -> void: canvas.paste_owners = on))
	_note("Click the map. Q and E rotate, X mirrors, Esc finishes.")


## Copy, cut and lock buttons.
func _build_shape_actions() -> void:
	var line := HBoxContainer.new()
	_button(line, "Copy", func() -> void: canvas.copy_selected(), "Ctrl+C")
	_button(line, "Cut", func() -> void: canvas.cut_selected(), "Ctrl+X")
	var ids := canvas.targets()
	_button(line, "Unlock" if ids.all(canvas.map.is_locked) else "Lock", func() -> void: canvas.toggle_lock(), "Drawing and assign tools cannot touch a locked place (L)")
	_inspector.add_child(line)


func _build_text_options() -> void:
	_heading("Text")
	if not canvas.map.texts.has(canvas.selected_text):
		_note("On the map, draw the line the text follows from left to right. A click places straight text.")
		return
	var record: Dictionary = canvas.map.texts[canvas.selected_text]
	_row("Text", _name_edit(record))
	var box := SpinBox.new()
	box.min_value = 2
	box.max_value = 300
	box.step = 0.5
	box.value = record["size"]
	box.value_changed.connect(func(value: float) -> void:
		if _is_live(record):
			record["size"] = value
			canvas.commit("Text size changed"))
	_row("Largest size", box)
	var bend: PackedVector2Array = record["points"]
	var side := (bend[2] - bend[0]).normalized().orthogonal()
	var center := (bend[0] + bend[2]) * 0.5
	var slider := HSlider.new()
	slider.min_value = -0.5
	slider.max_value = 0.5
	slider.step = 0.01
	slider.value = (bend[1] - center).dot(side) / bend[0].distance_to(bend[2])
	slider.drag_ended.connect(func(_changed: bool) -> void:
		if _is_live(record):
			record["points"] = PackedVector2Array([bend[0], center + side * slider.value * bend[0].distance_to(bend[2]), bend[2]])
			canvas.commit("Bend changed"))
	_row("Bend", slider)
	_inspector.add_child(_check("Use its own color", record.has("color"), func(on: bool) -> void:
		if not _is_live(record):
			return
		if on:
			record["color"] = canvas.view.active_theme()["text"]
		else:
			record.erase("color")
		canvas.commit("Text color changed")))
	if record.has("color"):
		_row("Color", _color_edit(record))
	_button(_inspector, "Delete the text (Del)", func() -> void: canvas.delete_text())


func _build_site_options() -> void:
	var map := canvas.map
	_heading("Icon")
	_row("To place", _definition_picker(map.site_types, canvas.site_type, func(key: String) -> void: canvas.site_type = key))
	_button(_inspector, "Edit site types...", func() -> void: _definitions.open(Definitions.Tab.SITES, canvas.site_type))
	if not map.sites.has(canvas.selected_site):
		_note("Clicking the map places a site of this type. Right click an existing one to edit it.")
		return
	var site: Dictionary = map.sites[canvas.selected_site]
	_heading("Selected site")
	_row("Name", _name_edit(site))
	_row("Type", _definition_picker(map.site_types, site["type"], func(key: String) -> void:
		site["type"] = key
		canvas.commit("Site type changed")))
	_note("%s: %s" % [map.layer("province"), map.provinces.get(map.site_province(canvas.selected_site), {}).get("name", "none")])
	_data_edit(site, "")
	_button(_inspector, "Delete the site (Del)", func() -> void: canvas.delete_site())


## Value the assign tool writes to the custom field.
func _build_value_target() -> void:
	var key := canvas.view.active_field()
	if key.is_empty():
		_note("Add a data field below first.")
		return
	var field: Dictionary = canvas.map.fields[key]
	_row(field["name"], _value_edit(key, canvas.assign_value, func(value: Variant) -> void: canvas.assign_value = value))
	if field["type"] == "number":
		var clear := CheckBox.new()
		clear.text = "Delete the value instead of writing it"
		clear.button_pressed = canvas.assign_value == null
		clear.toggled.connect(func(on: bool) -> void:
			canvas.assign_value = null if on else 1
			_queue_rebuild())
		_inspector.add_child(clear)
	_note("Drag on the map. The value you typed is written to the %s record." % canvas.map.layer(field["layer"]))


## A box suited to the type of the field. action receives the value (or null to delete).
func _value_edit(key: String, current: Variant, action: Callable) -> Control:
	var field: Dictionary = canvas.map.fields[key]
	match field["type"]:
		"number":
			var box := SpinBox.new()
			box.min_value = -1000000000.0
			box.max_value = 1000000000.0
			box.step = 0.01
			box.value = current if current is int or current is float else 0.0
			box.value_changed.connect(func(value: float) -> void: action.call(int(value) if value == floorf(value) else value))
			return box
		"list":
			var keys: Array = [null] + field["options"].keys()
			var names: Array = ["None"] + field["options"].values().map(func(option: Dictionary) -> String: return option["name"])
			return _choice(names, maxi(0, keys.find(current)), func(index: int) -> void: action.call(keys[index]))
		"flag":
			return _choice(["None", "Yes", "No"], 0 if current == null else (1 if current else 2), func(index: int) -> void: action.call([null, true, false][index]))
	var edit := LineEdit.new()
	edit.text = canvas.map.field_text(key, current)
	var apply := func() -> void:
		var text := edit.text.strip_edges()
		if text != canvas.map.field_text(key, current):
			action.call(text if text else null)
	edit.text_submitted.connect(func(_text: String) -> void: apply.call())
	edit.focus_exited.connect(apply)
	return edit


## Ready boxes for the custom fields of the given layer.
func _field_rows(kind: String, ids: Array) -> void:
	var map := canvas.map
	var records := map.records_of(kind)
	for key: String in map.fields:
		if map.fields[key]["layer"] != kind:
			continue
		_row(map.fields[key]["name"], _value_edit(key, records[ids[0]]["data"].get(key), func(value: Variant) -> void:
			for id: int in ids:
				if canvas.map.records_of(kind).has(id) and canvas.map.fields.has(key):
					if value == null:
						canvas.map.records_of(kind)[id]["data"].erase(key)
					else:
						canvas.map.records_of(kind)[id]["data"][key] = value
			canvas.commit("%s changed" % map.fields[key]["name"])))


func _build_field_section() -> void:
	var map := canvas.map
	var key := canvas.view.active_field()
	_heading("Data fields")
	_button(_inspector, "Add or edit data fields...", func() -> void: _definitions.open(Definitions.Tab.FIELDS, key))
	if key.is_empty():
		_note("Population, religion, culture, castle level... Add a field; you can fill it in here and see its map.")
		return
	_row("Show", _definition_picker(map.fields, key, func(picked: String) -> void:
		canvas.show_field(picked)
		canvas.select(canvas.selection.duplicate())))
	for entry in canvas.view.legend():
		var line := HBoxContainer.new()
		var swatch := ColorRect.new()
		swatch.color = entry["color"]
		swatch.custom_minimum_size = Vector2(18, 18) * _scale
		line.add_child(swatch)
		line.add_child(_label("%s · %d" % [entry["text"], entry["count"]] if entry["count"] > 0 else entry["text"]))
		_inspector.add_child(line)


func _definition_picker(definitions: Dictionary, current: String, action: Callable) -> OptionButton:
	var keys := definitions.keys()
	var names := keys.map(func(key: String) -> String: return definitions[key]["name"])
	return _choice(names, keys.find(current), func(index: int) -> void:
		action.call(keys[index])
		_queue_rebuild())


func _choice(names: Array, current: int, action: Callable) -> OptionButton:
	var picker := OptionButton.new()
	for title: String in names:
		picker.add_item(title)
	picker.select(current)
	picker.item_selected.connect(action)
	return picker


func _add_group(kind: String) -> void:
	var map := canvas.map
	canvas.assign_groups[kind] = map.add_group(kind)
	canvas.set_tool(Canvas.Tool.ASSIGN)
	canvas.commit("%s added. Now assign it by dragging on the map." % map.layer(kind))


func _build_resource_section() -> void:
	var map := canvas.map
	var key := canvas.view.active_resource()
	_heading("Resources")
	_button(_inspector, "Add new resource...", _ask_resource)
	_button(_inspector, "Add from template...", func() -> void: _definitions.open(Definitions.Tab.TEMPLATES),
		"Built-in sets: medieval, modern or fantasy")
	for loose in _loose_numbers():
		_button(_inspector, "Turn the data \"%s\" into a resource" % loose, func() -> void:
			map.add_resource(loose.capitalize(), MapData.color_for(map.resources.size() + 3, 0.7, 0.85), 10.0, loose)
			_use_resource(loose, "Turned into a resource, the amounts were kept"))
	if key.is_empty():
		_note("No resources yet. Add what you like: iron ore, wheat, oil...")
		return
	_button(_inspector, "Spread the missing ones on the map", _scatter_missing,
		"Makes deposits on suitable terrain for every resource that is not on the map at all")
	var by_state := CheckBox.new()
	by_state.text = "Show totals: %s" % map.layer(canvas.view._sum_layer())
	by_state.button_pressed = canvas.view.resource_by_state
	by_state.toggled.connect(func(on: bool) -> void: canvas.view.resource_by_state = on)
	_inspector.add_child(by_state)
	var keys := map.resources.keys()
	var titles := keys.map(func(each: String) -> String: return map.resources[each]["name"])
	_row("Resource", _choice(titles, keys.find(key), func(index: int) -> void:
		canvas.view.resource_key = keys[index]
		_queue_rebuild()))
	var record: Dictionary = map.resources[key]
	_row("Name", _name_edit(record))
	_row("Color", _color_edit(record))
	var price := _number_box(record["price"], func(value: float) -> void:
		record["price"] = value
		canvas.commit("Price changed"))
	_row("Price", price)
	var icon := HBoxContainer.new()
	_button(icon, "Choose icon..." if record["icon"].is_empty() else "Change icon...", func() -> void: _icon_dialog.popup_centered_ratio(0.6), "A picture in the project folder")
	if not record["icon"].is_empty():
		_button(icon, "Remove", func() -> void: _set_resource_icon(""))
	_inspector.add_child(icon)
	var sum := 0.0
	var count := 0
	for id: int in map.provinces:
		sum += map.resource_amount(id, key)
		count += int(map.resource_amount(id, key) > 0.0)
	_note("Total %s · in %d places\nName in code: \"%s\"" % [String.num(sum, 2).trim_suffix(".0"), count, key])
	_button(_inspector, "Set where it is found...", func() -> void: _definitions.open(Definitions.Tab.RESOURCES, key))
	_button(_inspector, "Spread this resource", _scatter_resource, "Makes new deposits on terrain suitable for this resource")
	_button(_inspector, "Delete the resource", func() -> void:
		map.remove_resource(key)
		canvas.commit("Resource deleted from the map (Ctrl+Z brings it back)"))


func _number_box(value: float, action: Callable) -> SpinBox:
	var box := SpinBox.new()
	box.max_value = 1000000
	box.step = 0.01
	box.value = value
	box.value_changed.connect(action)
	return box


## A ready amount box for every resource of the selected provinces.
func _resource_rows() -> void:
	var map := canvas.map
	for key: String in map.resources:
		_row(map.resources[key]["name"], _number_box(map.resource_amount(canvas.selection[0], key), func(value: float) -> void:
			for id in canvas.selection:
				map.set_resource_amount(id, key, value)
			canvas.commit("Amount of %s changed" % map.resources[key]["name"])))


func _build_province_section() -> void:
	var map := canvas.map
	var ids := canvas.selection
	if ids.is_empty():
		_heading(map.layer("province"))
		_note("Select on the map. Hold Shift to select more than one.")
		return
	if ids.size() == 1:
		var id := ids[0]
		var province: Dictionary = map.provinces[id]
		_heading("%s %d" % [map.layer("province"), id])
		_row("Name", _name_edit(province))
		_row("Color", _color_edit(province))
	else:
		_heading("%s: %d selected" % [map.layer("province", true), ids.size()])
	var first: Dictionary = map.provinces[ids[0]]
	_row("Terrain", _terrain_picker(first["terrain"], func(terrain: String) -> void:
		for id in canvas.selection:
			map.provinces[id]["terrain"] = terrain
		canvas.commit("Terrain changed")))
	var above := map.layer_above("province")
	if above and not map.is_water(ids[0]):
		_row(map.layer(above), _record_picker(map.records_of(above), first.get(above, 0), "None", func(group: int) -> void:
			for id in canvas.selection:
				if not map.is_water(id):
					map.assign(above, id, group)
			canvas.commit("%s changed" % map.layer(above))))
	_resource_rows()
	_field_rows("province", ids)
	if ids.size() == 1:
		var names := PackedStringArray()
		for other: int in map.neighbors_of(ids[0]):
			names.append(map.provinces[other]["name"])
		var owners := PackedStringArray()
		for kind: String in map.upper_layers().slice(1):
			owners.append("%s: %s\n" % [map.layer(kind), map.records_of(kind).get(map.id_of(kind, ids[0]), {}).get("name", "none")])
		_note("%sArea: %s km²%s\nNeighbors: %s" % ["".join(owners),
			String.num(map.area_km2(ids[0]), 0), " · Coast" if map.is_coastal(ids[0]) else "", ", ".join(names) if names else "none"])
		var here := PackedStringArray()
		for site: int in map.sites_in(ids[0]):
			here.append("%s (%s)" % [map.sites[site]["name"], map.site_types[map.sites[site]["type"]]["name"]])
		if here:
			_note("Sites: %s" % ", ".join(here))
		_data_edit(first, "province")
		var split := HBoxContainer.new()
		var parts := SpinBox.new()
		parts.min_value = 2
		parts.max_value = 12
		parts.value = 3
		_button(split, "Split automatically", func() -> void: canvas.subdivide_selected(int(parts.value)), "Split into pieces of equal size")
		split.add_child(parts)
		split.add_child(_label("pieces"))
		_inspector.add_child(split)
	else:
		_button(_inspector, "Merge (M)", func() -> void: canvas.merge_selected(), "The info of the first selected one stays, amounts are summed")
		if above and not map.is_water(ids[0]):
			_button(_inspector, "Create from selection: %s" % map.layer(above), _group_from_selection)
	_button(_inspector, "Erase from the map (Del)", func() -> void: canvas.delete_selected())
	_build_shape_actions()
	_build_rebuild_section()


func _group_from_selection() -> void:
	var map := canvas.map
	var kind := map.layer_above("province")
	var parent := map.id_of(map.layer_above(kind), canvas.selection[0]) if map.layer_above(kind) else 0
	var group := map.add_group(kind, "", parent)
	for id in canvas.selection:
		if not map.is_water(id):
			map.assign(kind, id, group)
	canvas.commit("%s created" % map.layer(kind))


func _build_group_section(kind: String) -> void:
	var map := canvas.map
	var records := map.records_of(kind)
	var title := map.layer(kind)
	var id := 0
	if not canvas.selection.is_empty():
		id = map.id_of(kind, canvas.selection[0])
	# With the assign tool, show the target so that a new record without any land can be edited too.
	if canvas.tool == Canvas.Tool.ASSIGN and canvas.view.mode != MapView.Mode.FIELD:
		id = canvas.assign_groups.get(kind, 0)
	if not records.has(id):
		_heading(title)
		_note("Select on the map. Use the Assign tool to add a new one or change borders.")
		return
	var record: Dictionary = records[id]
	_heading("%s %d" % [title, id])
	_row("Name", _name_edit(record))
	_row("Color", _color_edit(record))
	var members := map.provinces.keys().filter(func(province: int) -> bool: return map.id_of(kind, province) == id)
	var area := 0.0
	for province: int in members:
		area += map.area_km2(province)
	var above := map.layer_above(kind)
	if above:
		_row(map.layer(above), _record_picker(map.records_of(above), record.get(above, 0), "None", func(value: int) -> void:
			record[above] = value
			canvas.commit("%s changed" % map.layer(above))))
		_button(_inspector, "Add new: %s" % map.layer(above), func() -> void:
			record[above] = map.add_group(above)
			canvas.commit("%s added" % map.layer(above)))
	if kind == "country":
		var keys := Names.CULTURES.keys()
		var labels := keys.map(func(key: String) -> String: return Names.CULTURES[key]["label"])
		_row("Name culture", _choice(labels, maxi(0, keys.find(record.get("culture", "fantasy"))), func(index: int) -> void:
			record["culture"] = keys[index]
			canvas.commit("Culture changed")))
		_button(_inspector, "Renew names with this culture", _rename_country.bind(id), "The names of this record and all places in it change")
	_note("%s: %d · %s km²" % [map.layer("province", true), members.size(), String.num(area, 0)])
	var totals := PackedStringArray()
	for key: String in map.shared_keys():
		var amount := 0.0
		for province: int in members:
			amount += map.resource_amount(province, key)
		if amount > 0.0:
			totals.append("%s: %s" % [map.resources.get(key, map.fields.get(key))["name"], String.num(amount, 2).trim_suffix(".0")])
	if totals:
		_note("Totals\n%s" % "\n".join(totals))
	_field_rows(kind, [id])
	_data_edit(record, kind)
	_button(_inspector, "Delete: %s" % title, func() -> void:
		map.remove_group(kind, id)
		canvas.commit("%s deleted, its land stays on the map" % title))
	if not canvas.selection.is_empty() and map.id_of(kind, canvas.selection[0]) == id and not members.is_empty():
		_build_shape_actions()
		_build_rebuild_section()


## Different starting states of the same map.
func _build_scenario_section() -> void:
	var map := canvas.map
	_heading("Scenarios")
	if map.scenarios.is_empty():
		_note("Different starting years and borders on the same map. The first scenario is the current state of the map.")
	else:
		var current: Dictionary = map.scenarios[map.active_scenario]
		_row("Open one", _record_picker(map.scenarios, map.active_scenario, "", func(id: int) -> void:
			if id > 0 and id != canvas.map.active_scenario:
				canvas.map.switch_scenario(id)
				canvas.commit("Scenario: %s" % canvas.map.scenarios[id]["name"])))
		_row("Name", _name_edit(current))
		for part: String in ["date", "note"]:
			var edit := LineEdit.new()
			edit.text = current[part]
			edit.placeholder_text = {"date": "1444", "note": "Short description"}[part]
			var apply := func() -> void:
				if edit.text != current[part] and _is_live(current):
					current[part] = edit.text
					canvas.commit("Scenario info changed")
			edit.text_submitted.connect(func(_text: String) -> void: apply.call())
			edit.focus_exited.connect(apply)
			_row({"date": "Date", "note": "Note"}[part], edit)
		_note("Ownership, names, data and sites are separate in each scenario. Shapes, terrains and rivers are shared.")
	var line := HBoxContainer.new()
	_button(line, "Make this a scenario" if map.scenarios.is_empty() else "New from a copy", func() -> void:
		canvas.map.add_scenario("Scenario %d" % (canvas.map.scenarios.size() + 1))
		canvas.commit("Scenario added"))
	if not map.scenarios.is_empty():
		_button(line, "Delete", func() -> void:
			canvas.map.remove_scenario(canvas.map.active_scenario)
			canvas.commit("Scenario deleted (Ctrl+Z brings it back)"))
	_inspector.add_child(line)


func _build_map_section() -> void:
	_build_scenario_section()
	var map := canvas.map
	_heading("Map")
	_note("%d × %d · %s" % [map.size.x, map.size.y, map.summary()])
	if not map.locked.is_empty():
		_button(_inspector, "Unlock everything (%d)" % map.locked.size(), func() -> void: canvas.unlock_all())
	var km := SpinBox.new()
	km.min_value = 0.01
	km.max_value = 1000.0
	km.step = 0.01
	km.value = map.km_per_pixel
	km.value_changed.connect(func(value: float) -> void:
		map.km_per_pixel = value
		canvas.commit("Scale changed"))
	_row("km / pixel", km)
	_row("Theme", _definition_picker(map.themes, map.theme, func(key: String) -> void:
		canvas.map.theme = key
		canvas.commit("Theme: %s" % canvas.map.themes[key]["name"])))
	_button(_inspector, "Edit themes, choose the default...", func() -> void: _definitions.open(Definitions.Tab.THEMES, canvas.map.theme))
	_row("Symmetry", _choice(SYMMETRY_NAMES, canvas.symmetry, func(index: int) -> void:
		canvas.symmetry = index as MapData.Symmetry
		canvas.refresh_overlay()
		_queue_rebuild()))
	if canvas.symmetry:
		_button(_inspector, "Make the whole map symmetric", func() -> void: canvas.make_symmetric(), "The first half is copied over the other half")
	_button(_inspector, "Generate rivers", _add_rivers, "Random rivers from the mountains to the sea")
	_button(_inspector, "Connect islands with straits", func() -> void: canvas.connect_islands())
	var labels := CheckBox.new()
	labels.text = "Show names"
	labels.button_pressed = canvas.view.show_labels
	labels.toggled.connect(func(on: bool) -> void: canvas.view.show_labels = on)
	_inspector.add_child(labels)
	for option: Array in [["Bend country names", "curved_names"], ["Show sites", "show_sites"], ["Show scattered pictures", "show_sprites"]]:
		var box := CheckBox.new()
		box.text = option[0]
		box.button_pressed = canvas.view.get(option[1])
		box.toggled.connect(func(on: bool) -> void: canvas.view.set(option[1], on))
		_inspector.add_child(box)
	for option: Array in [["Show the info box", canvas.show_info_box, func(on: bool) -> void: canvas.show_info_box = on], ["Show the minimap", canvas.mini_map.visible, func(on: bool) -> void: canvas.mini_map.visible = on]]:
		var box := CheckBox.new()
		box.text = option[0]
		box.button_pressed = option[1]
		box.toggled.connect(option[2])
		_inspector.add_child(box)
	_button(_inspector, "Edit the info box...", func() -> void: _definitions.open(Definitions.Tab.INFO_BOX), "Rows and look of the box that opens on click")
	var relief := CheckBox.new()
	relief.text = "Terrain texture"
	relief.button_pressed = canvas.view.relief > 0.0
	relief.toggled.connect(func(on: bool) -> void: canvas.view.relief = 1.0 if on else 0.0)
	_inspector.add_child(relief)
	_button(_inspector, "Turn empty areas into sea", func() -> void: canvas.fill_empty_with_sea())
	if canvas.reference == null:
		_button(_inspector, "Add a background picture...", func() -> void: _reference_dialog.popup_centered_ratio(0.6), "A see-through picture to trace over. It is not saved with the map.")
	else:
		var opacity := HSlider.new()
		opacity.max_value = 1.0
		opacity.step = 0.05
		opacity.value = canvas.reference_opacity
		opacity.value_changed.connect(func(value: float) -> void:
			canvas.reference_opacity = value
			canvas.refresh_overlay())
		_row("Background", opacity)
		_button(_inspector, "Remove the background", func() -> void:
			canvas.reference = null
			canvas.refresh_overlay()
			_queue_rebuild())


func _name_edit(record: Dictionary) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = record["name"]
	edit.max_length = 60
	var apply := func() -> void:
		var title := edit.text.strip_edges()
		if not title.is_empty() and title != record["name"] and _is_live(record):
			record["name"] = title
			canvas.commit("Name changed")
	edit.text_submitted.connect(func(_text: String) -> void: apply.call())
	edit.focus_exited.connect(apply)
	return edit


func _color_edit(record: Dictionary) -> ColorPickerButton:
	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.color = record["color"]
	picker.popup_closed.connect(func() -> void:
		if picker.color != record["color"] and _is_live(record):
			record["color"] = picker.color
			canvas.commit("Color changed"))
	return picker


func _terrain_picker(current: String, action: Callable) -> OptionButton:
	var picker := OptionButton.new()
	var keys := canvas.map.terrains.keys()
	for key: String in keys:
		picker.add_item(canvas.map.terrains[key]["name"])
	picker.select(keys.find(current))
	picker.item_selected.connect(func(index: int) -> void: action.call(keys[index]))
	return picker


func _record_picker(records: Dictionary, current: int, empty: String, action: Callable) -> OptionButton:
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	picker.clip_text = true
	if empty:
		picker.add_item(empty, 0)
	for id: int in records:
		picker.add_item(records[id]["name"], id)
		if id == current:
			picker.select(picker.item_count - 1)
	picker.item_selected.connect(func(index: int) -> void:
		action.call(picker.get_item_id(index))
		_queue_rebuild())
	return picker


## Free game data without a definition: each line is "key = value".
func _data_edit(record: Dictionary, kind: String) -> void:
	_inspector.add_child(_label("Free data"))
	var edit := TextEdit.new()
	edit.custom_minimum_size.y = 84 * _scale
	edit.placeholder_text = "tax = 12"
	edit.tooltip_text = "Write one piece of info per line. In the game: map.provinces[id].data.tax"
	var lines := PackedStringArray()
	# Defined resources and fields have their own boxes; only the rest show up here.
	var defined := canvas.map.fields.keys().filter(func(key: String) -> bool: return canvas.map.fields[key]["layer"] == kind)
	if kind == "province":
		defined.append_array(canvas.map.resources.keys())
	for key: Variant in record["data"]:
		if key in defined:
			continue
		var value: Variant = record["data"][key]
		lines.append("%s = %s" % [key, MapData.value_text(value)])
	edit.text = "\n".join(lines)
	edit.focus_exited.connect(func() -> void:
		var data := MapData.parse_data(edit.text)
		for key: String in defined:
			if record["data"].has(key) and not data.has(key):
				data[key] = record["data"][key]
		if data != record["data"] and _is_live(record):
			record["data"] = data
			canvas.commit("Game data changed"))
	_inspector.add_child(edit)


## Prevents writing to old records after an undo: is the record still on the map?
func _is_live(record: Dictionary) -> bool:
	for records: Dictionary in [canvas.map.provinces, canvas.map.states, canvas.map.countries, canvas.map.realms, canvas.map.resources, canvas.map.sites, canvas.map.scenarios, canvas.map.texts] + canvas.map.groups.values():
		for other: Dictionary in records.values():
			if is_same(other, record):
				return true
	return false
