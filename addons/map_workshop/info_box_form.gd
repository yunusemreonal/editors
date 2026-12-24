@tool
extends RefCounted
## "Info box" page of the definitions window: the box itself on the left, its rows and look on the right.

const MapData = preload("map_data.gd")
const MapView = preload("map_view.gd")
const InfoBox = preload("info_box.gd")
const CORNERS := ["Top left", "Top right", "Bottom left", "Bottom right"]
const COLORS := {"back": "Ground", "edge": "Frame", "ribbon_color": "Ribbon", "heading_color": "Section title", "title_color": "Title", "label_color": "Info name", "text_color": "Info"}
## Ready-made looks changed with one click.
const LOOKS := {
	"Navy blue": {
		"back": Color("#1d2833"), "opacity": 0.98, "edge": Color("#b58c46"), "edge_width": 2, "round": 2, "serif": true,
		"ribbon_color": Color("#44542b"), "heading_color": Color("#24456b"),
		"title_color": Color("#f3ead2"), "label_color": Color("#d3cdbd"), "text_color": Color("#ffffff"),
	},
	"Dark": {
		"back": Color("#15181e"), "opacity": 0.92, "edge": Color("#b79a5b"), "edge_width": 2, "round": 6, "serif": false,
		"ribbon_color": Color("#3a2a1c"), "heading_color": Color("#2a2f38"),
		"title_color": Color("#f2dfae"), "label_color": Color("#a9adb5"), "text_color": Color("#f1f1ee"),
	},
	"Parchment": {
		"back": Color("#e6d3a8"), "opacity": 0.97, "edge": Color("#6b4a26"), "edge_width": 3, "round": 2, "serif": true,
		"ribbon_color": Color("#c9a66b"), "heading_color": Color("#cfb27c"),
		"title_color": Color("#4a1f10"), "label_color": Color("#5e452c"), "text_color": Color("#2e1d10"),
	},
	"Steel": {
		"back": Color("#2b3238"), "opacity": 0.95, "edge": Color("#707c86"), "edge_width": 2, "round": 0, "serif": false,
		"ribbon_color": Color("#3d4a3a"), "heading_color": Color("#3c4852"),
		"title_color": Color("#ffffff"), "label_color": Color("#9fb0bd"), "text_color": Color("#ffd27a"),
	},
	"Plain": {
		"back": Color("#ffffff"), "opacity": 0.95, "edge": Color("#d4d8dd"), "edge_width": 1, "round": 12, "serif": false,
		"ribbon_color": Color("#e9edf1"), "heading_color": Color("#eef1f4"),
		"title_color": Color("#1b1f24"), "label_color": Color("#6a737d"), "text_color": Color("#1b1f24"),
	},
}
const COLUMNS := ["", "left", "right"]

## definitions_window.gd
var window: Window
var box: InfoBox

## Index of the row whose details are open.
var _open := -1


func _init(owner_window: Window) -> void:
	window = owner_window


func _map() -> MapData:
	return window.canvas.map


func _look(key: String) -> Variant:
	return _map().info_box.get(key, MapData.DEFAULT_INFO_BOX[key])


## How the box looks over the map.
func build_preview(place: Control) -> void:
	var map := _map()
	var view := MapView.new()
	view.interactive = false
	view.conquest_time = 0.0
	view.show_labels = false
	view.map = map
	place.add_child(view)
	box = InfoBox.new()
	box.ui_scale = window._scale
	box.extra_rows = func(_id: int) -> Array:
		return [{"label": "Row from the game", "text": "…"}] if _look("rows").any(func(row: Dictionary) -> bool: return row["source"] == "code") else []
	place.add_child(box)
	box.watch(view)
	var id := sample_province()
	var center := func() -> void:
		if is_instance_valid(view) and place.size.x > 10.0:
			var zoom := maxf(place.size.x / map.size.x, place.size.y / map.size.y) * 1.6
			view.scale = Vector2.ONE * zoom
			view.position = (place.size * 0.5 - map.center_of(id) * zoom).clamp(place.size - Vector2(map.size) * zoom, Vector2.ZERO)
	place.resized.connect(center)
	center.call()
	if id > 0:
		view.set_selection([id])
		box.show_province(id)


## The selected province; if none, the place with the most info.
func sample_province() -> int:
	var canvas: Control = window.canvas
	if canvas.selection.size() == 1:
		return canvas.selection[0]
	var best := 0
	var most := -1
	for id: int in _map().provinces:
		var amount: int = _map().provinces[id]["data"].size() + int(not _map().is_water(id))
		if amount > most and _map().stats.has(id):
			most = amount
			best = id
	return best


## Changes the layout of the box without touching its colors.
func use_layout(rich: bool) -> void:
	var fresh: Dictionary = MapData.DEFAULT_INFO_BOX.duplicate(true)
	var layout := {}
	for key: String in ["width", "padding", "gap", "margin", "tabs", "title", "subtitle", "title_right", "subtitle_right", "ribbon", "shield", "strip", "rows"]:
		layout[key] = fresh[key]
	if not rich:
		layout.merge({
			"width": 300, "padding": 12, "gap": 5, "margin": 16, "tabs": [], "subtitle": "layer:country", "title_right": "", "subtitle_right": "",
			"ribbon": false, "shield": false, "strip": "country",
			"rows": [{"source": "terrain"}, {"source": "layers"}, {"source": "area"}, {"source": "fields"}, {"source": "resources"}, {"source": "sites"}, {"source": "code"}],
		}, true)
	_map().info_box.merge(layout, true)
	_open = -1
	window.commit_edit("Layout changed (Ctrl+Z brings it back)")
	window._rebuild_form()


func build() -> void:
	var layouts := HBoxContainer.new()
	window._button(layouts, "Strategy game", use_layout.bind(true))
	window._button(layouts, "Small list", use_layout.bind(false))
	window._row("Ready-made layout", layouts)
	if window._section("Tabs and title"):
		_build_tabs()
		var kinds := _map().upper_layers()
		var sources := ["name", "terrain"] + kinds.map(func(kind: String) -> String: return "layer:" + kind)
		var names := ["Name of the open tab", "Terrain"] + kinds.map(func(kind: String) -> String: return _map().layer(kind) + " name")
		_choice("title", "Large on the left", sources, names)
		for item: Array in [["subtitle", "Small on the left"], ["title_right", "Top on the right"], ["subtitle_right", "Bottom on the right"]]:
			_choice(item[0], item[1], [""] + sources, ["None"] + names)
		for item: Array in [["ribbon", "Ribbon"], ["shield", "Shield in the owner's color"]]:
			_flag(item[0], item[1])
		_choice("strip", "Color strip", [""] + kinds, ["None"] + kinds.map(func(kind: String) -> String: return _map().layer(kind) + " color"))
	if window._section("Rows"):
		_build_rows()
	if window._section("Look"):
		_build_look()
	window._note("These settings are saved with the map, and with the template too if you save one. The box shows the place selected on the map as an example.")


func _build_tabs() -> void:
	var flow := HFlowContainer.new()
	for kind: String in _map().layers:
		var check := CheckBox.new()
		check.text = _map().layer(kind)
		check.button_pressed = kind in _look("tabs")
		check.toggled.connect(func(on: bool) -> void:
			# Always ordered from small to large.
			window.change(_map().info_box, "tabs", _map().layers.keys().filter(func(other: String) -> bool:
				return on if other == kind else other in _look("tabs"))))
		flow.add_child(check)
	window._row("Tabs", flow)


func _flag(key: String, text: String) -> void:
	var check := CheckBox.new()
	check.text = text
	check.button_pressed = _look(key)
	check.toggled.connect(func(on: bool) -> void: window.change(_map().info_box, key, on))
	window._form.add_child(check)


func _choice(key: String, text: String, values: Array, names: Array) -> void:
	window._row(text, window._options(names, maxi(0, values.find(_look(key))), func(index: int) -> void: window.change(_map().info_box, key, values[index])))


func _build_rows() -> void:
	var sources := InfoBox.sources(_map())
	var rows: Array = _look("rows")
	for index in rows.size():
		var row: Dictionary = rows[index]
		var line := HBoxContainer.new()
		window._button(line, "↑", _move.bind(index, -1)).disabled = index == 0
		window._button(line, "↓", _move.bind(index, 1)).disabled = index == rows.size() - 1
		var known := sources.keys()
		var names := sources.values()
		if row["source"] not in known:
			# Row bound to a deleted resource or field.
			known.append(row["source"])
			names.append("Deleted info")
		var picker: OptionButton = window._options(names, known.find(row["source"]), func(at: int) -> void:
			window.change(row, "source", known[at])
			if known[at] in ["text", "image", "heading"]:
				_open = index
			window._rebuild_form())
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.fit_to_longest_item = false
		picker.clip_text = true
		line.add_child(picker)
		if row["source"] != "line":
			line.add_child(window._options(["Full", "Left", "Right"], maxi(0, COLUMNS.find(row.get("column", ""))), func(at: int) -> void: window.change(row, "column", COLUMNS[at])))
		if row["source"] != "line":
			window._button(line, "Close" if _open == index else "Set up", func() -> void:
				_open = -1 if _open == index else index
				window._rebuild_form())
		window._button(line, "Delete", func() -> void:
			var kept: Array = rows.duplicate()
			kept.remove_at(index)
			_open = -1
			_set_rows(kept))
		window._form.add_child(line)
		if _open == index and row["source"] != "line":
			_build_row(row)
	window._button(window._form, "Add row", func() -> void:
		_open = rows.size()
		_set_rows(rows + [{"source": "terrain"}]))


func _build_row(row: Dictionary) -> void:
	match row["source"]:
		"text":
			window._row("Text", _free_text(row, "text", "{name}, land of {country}"))
			var keys: Array = ["name", "terrain", "area"] + _map().upper_layers() + _map().fields.keys() + _map().resources.keys()
			window._note("Names in curly brackets are filled with info: %s" % ", ".join(PackedStringArray(keys.map(func(key: String) -> String: return "{%s}" % key))))
		"heading":
			window._row("Text", _free_text(row, "text", "Section name"))
			window._note("If there is no info to show under it, the title is hidden too.")
		"landscape":
			window._note("Drawn by itself from the terrain's color and elevation. To use your own picture: Terrains > terrain > Elevation and game > Landscape picture.")
		"image":
			_file_row("Picture", row, "icon")
		_:
			# In grouped rows each item shows its own name.
			if row["source"] not in ["layers", "fields", "resources", "sites", "code"]:
				window._row("Name", _free_text(row, "label", "Its own name"))
				_file_row("Icon", row, "icon")
			window._row("Display", window._options(["Rows one below the other", "Icons side by side"], int(row.get("style", "") == "chip"), func(at: int) -> void: window.change(row, "style", "chip" if at == 1 else "")))
			_check(row, "show_icon", "Show the icon or color")
			_check(row, "hide_empty", "Hide the row if there is no info")
	var sizes := HBoxContainer.new()
	var box_size: SpinBox = window._number(row.get("size", 1.0), 0.5, 4.0, 0.1, func(value: float) -> void: window.change(row, "size", value))
	box_size.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sizes.add_child(box_size)
	window._row("Size", sizes)
	if row["source"] not in ["image", "landscape"]:
		var tint := HBoxContainer.new()
		var picker := ColorPickerButton.new()
		picker.edit_alpha = false
		picker.color = row.get("color", _look("title_color" if row["source"] == "heading" else "text_color"))
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.popup_closed.connect(func() -> void:
			if picker.color != row.get("color", Color.TRANSPARENT):
				window.change(row, "color", picker.color)
				window._rebuild_form())
		tint.add_child(picker)
		if row.has("color"):
			window._button(tint, "Return to the shared color", func() -> void:
				if window._is_live(row):
					row.erase("color")
					window.commit_edit("Color removed")
					window._rebuild_form())
		window._row("Text color", tint)
	window._form.add_child(HSeparator.new())


func _move(index: int, step: int) -> void:
	var rows: Array = _look("rows").duplicate()
	var row: Dictionary = rows.pop_at(index)
	rows.insert(index + step, row)
	if _open == index:
		_open += step
	elif _open == index + step:
		_open -= step
	_set_rows(rows)


func _set_rows(rows: Array) -> void:
	window.change(_map().info_box, "rows", rows)
	window._rebuild_form()


func _build_look() -> void:
	var looks := HFlowContainer.new()
	for title: String in LOOKS:
		window._button(looks, title, func() -> void:
			_map().info_box.merge(LOOKS[title], true)
			window.commit_edit("Look: %s" % title)
			window._rebuild_form())
	window._row("Ready-made colors", looks)
	window._row("Corner", window._options(CORNERS, _look("corner"), func(index: int) -> void: window.change(_map().info_box, "corner", index)))
	for item: Array in [["width", "Width", 200.0, 700.0], ["margin", "Distance from the edge", 0.0, 200.0], ["title_size", "Title size", 8.0, 60.0], ["text_size", "Text size", 8.0, 40.0], ["gap", "Row spacing", 0.0, 30.0], ["padding", "Inner margin", 0.0, 60.0], ["edge_width", "Frame width", 0.0, 12.0], ["round", "Corner rounding", 0.0, 40.0]]:
		window._row(item[1], window._number(_look(item[0]), item[2], item[3], 1.0, func(value: float) -> void: window.change(_map().info_box, item[0], int(value))))
	window._slider("Transparency", 1.0 - _look("opacity"), 0.0, 1.0, func(value: float) -> void: window.change(_map().info_box, "opacity", 1.0 - value))
	window._slider("Maximum height", _look("max_height"), 0.2, 1.0, func(value: float) -> void: window.change(_map().info_box, "max_height", value))
	for key: String in COLORS:
		window._row(COLORS[key] + " color", window._color(_map().info_box, key))
	_file_row("Ground picture", _map().info_box, "back_image")
	_file_row("Font", _map().info_box, "font")
	_flag("serif", "Use a serif (book) font if no font is chosen")
	window._button(window._form, "Reset the box", func() -> void:
		_map().info_box = MapData.DEFAULT_INFO_BOX.duplicate(true)
		_open = -1
		window.commit_edit("Info box reset (Ctrl+Z brings it back)")
		window._rebuild_form())


func _file_row(text: String, record: Dictionary, key: String) -> void:
	var line := HBoxContainer.new()
	var file: String = record.get(key, "")
	window._button(line, file.get_file() if file else "Choose...", window._ask_file.bind(key, record))
	if file:
		window._button(line, "Remove", func() -> void:
			window.change(record, key, "")
			window._rebuild_form())
	window._row(text, line)


func _check(row: Dictionary, key: String, text: String) -> void:
	var check := CheckBox.new()
	check.text = text
	check.button_pressed = row.get(key, true)
	check.toggled.connect(func(on: bool) -> void: window.change(row, key, on))
	window._form.add_child(check)


## Text box that may be left empty.
func _free_text(row: Dictionary, key: String, hint: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = row.get(key, "")
	edit.placeholder_text = hint
	var apply := func() -> void:
		if edit.text != row.get(key, ""):
			window.change(row, key, edit.text)
	edit.text_submitted.connect(func(_text: String) -> void: apply.call())
	edit.focus_exited.connect(apply)
	return edit
