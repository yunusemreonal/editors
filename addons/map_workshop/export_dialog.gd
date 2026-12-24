@tool
extends ConfirmationDialog
## Window for saving the map as a picture.

const MapData = preload("map_data.gd")
const MapView = preload("map_view.gd")
const Canvas = preload("editor_canvas.gd")
const MapExport = preload("map_export.gd")
const SCALES := [0.5, 1.0, 2.0, 3.0, 4.0, 6.0, 8.0]
const CHECKS := {"show_labels": "Names", "show_sites": "Sites such as cities and castles", "show_sprites": "Scattered pictures", "relief": "Terrain texture"}

signal finished(text: String, error: bool)

var canvas: Canvas
var file_dialog: FileDialog

var _looks: Array[Dictionary] = []
var _look: OptionButton
var _theme: OptionButton
var _area: OptionButton
var _scale: OptionButton
var _result: Label
var _checks := {}


func _init() -> void:
	title = "Save as picture"
	ok_button_text = "Save..."
	cancel_button_text = "Cancel"


func _ready() -> void:
	var column := VBoxContainer.new()
	add_child(column)
	var grid := GridContainer.new()
	grid.columns = 2
	column.add_child(grid)
	_look = _picker(grid, "View")
	_theme = _picker(grid, "Theme")
	_area = _picker(grid, "Area")
	for text: String in ["Whole map", "What is visible on the screen", "Selected places"]:
		_area.add_item(text)
	_scale = _picker(grid, "Size")
	for factor: float in SCALES:
		_scale.add_item("%s times" % String.num(factor, 1).trim_suffix(".0"))
	_scale.select(2)
	for key: String in CHECKS:
		var box := CheckBox.new()
		box.text = CHECKS[key]
		box.button_pressed = true
		column.add_child(box)
		_checks[key] = box
	_result = Label.new()
	column.add_child(_result)
	_area.item_selected.connect(func(_index: int) -> void: _show_size())
	_scale.item_selected.connect(func(_index: int) -> void: _show_size())
	confirmed.connect(func() -> void: file_dialog.popup_centered_ratio(0.6))
	file_dialog = FileDialog.new()
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	file_dialog.filters = PackedStringArray(["*.png ; PNG", "*.jpg ; JPG", "*.webp ; WebP"])
	file_dialog.file_selected.connect(save)
	add_child(file_dialog)


func _picker(grid: Control, text: String) -> OptionButton:
	var label := Label.new()
	label.text = text
	grid.add_child(label)
	var picker := OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(picker)
	return picker


func ask(file_name: String) -> void:
	var map := canvas.map
	_looks = [{"text": "Terrain", "mode": MapView.Mode.TERRAIN}]
	for kind: String in map.layers:
		_looks.append({"text": map.layer(kind), "mode": MapView.mode_of(kind), "layer_key": kind})
	for key: String in map.resources:
		_looks.append({"text": "Resource: " + map.resources[key]["name"], "mode": MapView.Mode.RESOURCE, "resource_key": key})
	for key: String in map.fields:
		_looks.append({"text": "Data: " + map.fields[key]["name"], "mode": MapView.Mode.FIELD, "field_key": key})
	_look.clear()
	for index in _looks.size():
		var look := _looks[index]
		_look.add_item(look["text"])
		# Start with the view on the screen selected.
		var same: bool = look["mode"] == canvas.view.mode
		match canvas.view.mode:
			MapView.Mode.LAYER:
				same = same and look.get("layer_key") == canvas.view.layer_key
			MapView.Mode.RESOURCE:
				same = same and look.get("resource_key") == canvas.view.active_resource()
			MapView.Mode.FIELD:
				same = same and look.get("field_key") == canvas.view.active_field()
		if same:
			_look.select(index)
	_theme.clear()
	for key: String in map.themes:
		_theme.add_item(map.themes[key]["name"])
	_theme.select(maxi(0, map.themes.keys().find(map.theme)))
	_area.set_item_disabled(2, canvas.selection.is_empty())
	_area.select(0)
	file_dialog.current_file = file_name.get_file().get_basename() + ".png"
	_show_size()
	popup_centered()


func area() -> Rect2:
	var whole := Rect2(Vector2.ZERO, canvas.map.size)
	var part := whole
	if _area.selected == 1:
		part = Rect2(-canvas.view.position / canvas.view.scale, canvas.size / canvas.view.scale)
	elif _area.selected == 2:
		part = Rect2()
		for id: int in canvas.targets():
			if canvas.map.stats.has(id):
				var rect := Rect2(canvas.map.stats[id]["rect"])
				part = part.merge(rect) if part.has_area() else rect
		part = part.grow(12.0)
	part = part.intersection(whole)
	return part if part.has_area() else whole


func _show_size() -> void:
	var extent: Vector2 = (area().size * SCALES[_scale.selected]).round()
	var too_big := maxf(extent.x, extent.y) > MapExport.MAX_SIDE
	_result.text = "%d × %d pixels%s" % [extent.x, extent.y, " · too large, at most %d" % MapExport.MAX_SIDE if too_big else ""]
	get_ok_button().disabled = too_big


func options() -> Dictionary:
	var look := _looks[_look.selected].duplicate()
	look.erase("text")
	look["theme_key"] = canvas.map.themes.keys()[_theme.selected]
	look["curved_names"] = canvas.view.curved_names
	for key: String in _checks:
		look[key] = _checks[key].button_pressed if key != "relief" else float(_checks[key].button_pressed)
	return look


func save(file: String) -> void:
	finished.emit("Preparing the picture...", false)
	var image := await MapExport.render(canvas, canvas.map, SCALES[_scale.selected], options(), area())
	var error := MapExport.save_image(image, file)
	if error == OK:
		finished.emit("Saved · %s (%d × %d)" % [file, image.get_width(), image.get_height()], false)
	else:
		finished.emit("The picture could not be saved: %s" % error_string(error), true)
