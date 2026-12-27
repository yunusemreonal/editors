@tool
## Icon Maker window. Pick a shape, give it a color, save; or tick many colors and save the whole set at once.
## Icons are saved as SVG in res://ui/pictures/. Opening one again brings its settings back.
extends Window

const Shapes = preload("icon_shapes.gd")
const Looks = preload("kit_theme.gd")
const FOLDER := "res://ui/pictures/"
## Your named colors (iron, copper...). Edited on the right side of the window.
const COLORS_FILE := "res://ui/icon_colors.cfg"
## If the project has items, a set can also become items.
const ITEM_SCRIPT := "res://mechanics/factory/defs/item_def.gd"
const ITEM_FOLDER := "res://mechanics/factory/items/"

const FIRST_COLORS := {
	"Iron": "#aab4be", "Steel": "#7d93a8", "Copper": "#c8743c", "Bronze": "#a8773a", "Gold": "#e0b43c",
	"Tin": "#c9d0cf", "Lead": "#6a6f7d", "Coal": "#3a3a40", "Wood": "#a8764a", "Stone": "#8d8a84",
	"Clay": "#b5583f", "Rubber": "#3f4046", "Oil": "#2f2b3a", "Sulfur": "#e3d34a", "Glass": "#a9d8e0", "Plastic": "#d9574f",
}

## An icon file was saved.
signal saved(file: String)
## Items were made from a set.
signal items_made

## Resource waiting for an icon (item, machine...); it has an "icon" property. Empty if none.
var target: Resource
var target_done := Callable()
var settings := {}
var unit := 1.0

var _body: Control
var _preview: TextureRect
var _small: Array[TextureRect] = []
var _shape_buttons := {}
var _drawing := ""
var _name: LineEdit
var _name_typed := false
var _colors := {}
var _ticked := {}
var _color_list: VBoxContainer
var _color_pictures := {}
var _message: Label
var _file := ""
var _as_items: CheckBox


func _init() -> void:
	title = "Icon Maker"
	transient = true
	exclusive = false
	wrap_controls = false
	close_requested.connect(hide)
	unit = EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0


## Opens the window. file: an icon made here before, to change it. wants: the resource that will get the icon.
func open(file := "", wants: Resource = null, done := Callable()) -> void:
	target = wants
	target_done = done
	var kept := Shapes.read(file)
	settings = kept if kept else Shapes.START.duplicate()
	_file = file if kept else ""
	_drawing = ""
	_name_typed = _file != ""
	_load_colors()
	_build()
	if _file:
		_name.text = _file.get_file().get_basename()
	elif target:
		_name.text = _plain(str(target.get("name")))
		_name_typed = true
	_refresh()
	var screen := DisplayServer.screen_get_size()
	popup_centered(Vector2i(mini(roundi(1160 * unit), screen.x - 80), mini(roundi(760 * unit), screen.y - 120)))


# --- Window -------------------------------------------------------------------


func _build() -> void:
	if _body:
		remove_child(_body)
		_body.queue_free()
	_body = PanelContainer.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#202429")
	back.set_content_margin_all(12 * unit)
	_body.add_theme_stylebox_override("panel", back)
	add_child(_body)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", roundi(16 * unit))
	_body.add_child(columns)
	columns.add_child(_shapes_side())
	columns.add_child(_middle())
	columns.add_child(_colors_side())


func _shapes_side() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 400 * unit
	_label(column, "1. Pick a shape")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	column.add_child(scroll)
	var inside := VBoxContainer.new()
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inside)
	var grid := HFlowContainer.new()
	inside.add_child(grid)
	_shape_buttons = {}
	var group := ButtonGroup.new()
	for key: String in Shapes.SHAPES:
		var button := _shape_button(grid, group, Shapes.SHAPES[key][0])
		button.button_pressed = settings["shape"] == key
		button.pressed.connect(func() -> void:
			_drawing = ""
			settings["shape"] = key
			_refresh())
		_shape_buttons[key] = button
	var drawings := _own_drawings()
	_label(inside, "Your own drawings")
	_label(inside, "Pixel drawings from the Draw tab: draw one gray ingot, get it in every color. Dark lines stay as they are." if drawings else "None yet. Draw one in the UI Kit's Draw tab and it can be painted in every color here.", true)
	var own := HFlowContainer.new()
	inside.add_child(own)
	for file: String in drawings:
		var button := _shape_button(own, group, file.get_file().get_basename())
		button.icon = ImageTexture.create_from_image(Looks.picture(file))
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		button.pressed.connect(func() -> void:
			_drawing = file
			_refresh())
	return column


func _shape_button(parent: Control, group: ButtonGroup, tip: String) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.button_group = group
	button.expand_icon = true
	button.custom_minimum_size = Vector2(58, 58) * unit
	button.tooltip_text = tip
	# A light tile, so that the dark outline can be seen.
	for state: String in ["normal", "hover", "pressed"]:
		var tile := StyleBoxFlat.new()
		tile.bg_color = Color("#e4d0a4") if state != "normal" else Color("#b9a883")
		tile.set_corner_radius_all(roundi(4 * unit))
		tile.set_content_margin_all(3 * unit)
		tile.set_border_width_all(roundi(3 * unit) if state == "pressed" else 0)
		tile.border_color = Color("#e07a2f")
		button.add_theme_stylebox_override(state, tile)
	for state: String in ["icon_pressed_color", "icon_hover_color", "icon_hover_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(state, Color.WHITE)
	button.add_theme_stylebox_override("hover_pressed", button.get_theme_stylebox("pressed"))
	parent.add_child(button)
	return button


func _own_drawings() -> PackedStringArray:
	var result := PackedStringArray()
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in DirAccess.get_files_at(FOLDER):
			# Pictures painted here are not offered as shapes again.
			if file.get_extension() == "png" and _has_paint(FOLDER + file) and not file.get_basename().ends_with("_tinted"):
				result.append(FOLDER + file)
	return result


## False for an empty (fully see-through) drawing.
static func _has_paint(file: String) -> bool:
	var picture := Looks.picture(file)
	return picture != null and picture.get_used_rect().has_area()


func _middle() -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", roundi(6 * unit))
	_label(column, "2. Make it yours")
	var shown := HBoxContainer.new()
	column.add_child(shown)
	var board := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("#e4d0a4")
	paper.set_corner_radius_all(roundi(6 * unit))
	paper.set_content_margin_all(8 * unit)
	board.add_theme_stylebox_override("panel", paper)
	shown.add_child(board)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", roundi(12 * unit))
	board.add_child(line)
	_preview = _picture(line, 190)
	_small = []
	var sizes := VBoxContainer.new()
	sizes.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(sizes)
	for side: float in [64.0, 32.0, 20.0, 14.0]:
		_small.append(_picture(sizes, side))
	_color_row(column, "Color", "color")
	_color_row(column, "Second color", "second")
	_slider_row(column, "Shading", "shading", 0.0, 0.5, 0.02)
	_slider_row(column, "Outline", "outline", 0.0, 6.0, 0.5)
	_slider_row(column, "Size", "size", 0.5, 1.2, 0.05)
	var turn := HBoxContainer.new()
	turn.add_child(_caption("Turn"))
	column.add_child(turn)
	_button(turn, "⟲ 45°", func() -> void: _set_option("turn", posmod(int(settings["turn"]) - 45, 360)))
	_button(turn, "⟳ 45°", func() -> void: _set_option("turn", posmod(int(settings["turn"]) + 45, 360)))
	_button(turn, "Mirror", func() -> void: _set_option("flip", not settings["flip"]))
	var level := HBoxContainer.new()
	level.add_child(_caption("Level mark"))
	column.add_child(level)
	var levels := OptionButton.new()
	for text in ["None", "1", "2", "3"]:
		levels.add_item(text)
	levels.select(int(settings["level"]))
	levels.tooltip_text = "Small diamonds in the corner; for better versions of the same thing"
	levels.item_selected.connect(func(at: int) -> void: _set_option("level", at))
	level.add_child(levels)
	var back := HBoxContainer.new()
	back.add_child(_caption("Background"))
	column.add_child(back)
	var backs := OptionButton.new()
	for key: String in Shapes.BACKS:
		backs.add_item(Shapes.BACKS[key])
	backs.select(maxi(Shapes.BACKS.keys().find(settings["back"]), 0))
	backs.item_selected.connect(func(at: int) -> void: _set_option("back", Shapes.BACKS.keys()[at]))
	back.add_child(backs)
	back.add_child(_picker("back_color"))
	column.add_child(HSeparator.new())
	var name_row := HBoxContainer.new()
	name_row.add_child(_caption("Name"))
	column.add_child(name_row)
	_name = LineEdit.new()
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_changed.connect(func(_text: String) -> void: _name_typed = true)
	name_row.add_child(_name)
	if target:
		_button(column, "Save and use it for \"%s\"" % target.get("name"), _save_for_target)
	_button(column, "Save this icon", func() -> void: await save_one())
	_message = _label(column, "", true)
	_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return column


func _colors_side() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 330 * unit
	_label(column, "3. Or make the whole set")
	_label(column, "Tick the colors you want: the shape is saved once for each of them. Click a picture to use its color.", true)
	var add := HBoxContainer.new()
	column.add_child(add)
	var new_name := LineEdit.new()
	new_name.placeholder_text = "New color (e.g. Titanium)"
	new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.add_child(new_name)
	var create := func() -> void:
		var text := new_name.text.strip_edges()
		if text and not _colors.has(text):
			_colors[text] = settings["color"]
			_ticked[text] = true
			new_name.text = ""
			_save_colors()
			_fill_colors()
	new_name.text_submitted.connect(func(_text: String) -> void: create.call())
	_button(add, "Add", create, "Adds the current color under this name")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	column.add_child(scroll)
	_color_list = VBoxContainer.new()
	_color_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_color_list)
	_fill_colors()
	_as_items = CheckBox.new()
	_as_items.text = "Also make an item for each"
	_as_items.tooltip_text = "Adds \"Iron ingot\", \"Copper ingot\"... to the Items tab of the Machine Maker with their icons.\nAn item that already exists only gets the icon."
	_as_items.visible = ResourceLoader.exists(ITEM_SCRIPT)
	column.add_child(_as_items)
	_button(column, "Save the ticked set", func() -> void: await save_set())
	return column


func _fill_colors() -> void:
	for child in _color_list.get_children():
		child.queue_free()
	_color_pictures = {}
	for key: String in _colors:
		var row := HBoxContainer.new()
		_color_list.add_child(row)
		var tick := CheckBox.new()
		tick.button_pressed = _ticked.get(key, false)
		tick.toggled.connect(func(on: bool) -> void: _ticked[key] = on)
		row.add_child(tick)
		var picture := Button.new()
		picture.flat = true
		picture.expand_icon = true
		picture.custom_minimum_size = Vector2(36, 36) * unit
		picture.tooltip_text = "Use this color"
		picture.pressed.connect(func() -> void:
			_set_option("color", _colors[key])
			_build_again())
		row.add_child(picture)
		_color_pictures[key] = picture
		var label := Label.new()
		label.text = key
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var picker := ColorPickerButton.new()
		picker.custom_minimum_size = Vector2(44, 26) * unit
		picker.color = Color(str(_colors[key]))
		picker.edit_alpha = false
		picker.color_changed.connect(func(color: Color) -> void:
			_colors[key] = "#" + color.to_html(false)
			_paint_color(key))
		picker.popup_closed.connect(_save_colors)
		row.add_child(picker)
		_button(row, "×", func() -> void:
			_colors.erase(key)
			_ticked.erase(key)
			_save_colors()
			_fill_colors(), "Remove this color from the list")
		_paint_color(key)


func _paint_color(key: String) -> void:
	if _color_pictures.has(key):
		_color_pictures[key].icon = _texture(_colors[key], 72)


# --- Small helpers ------------------------------------------------------------


func _label(parent: Control, text: String, dim := false) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if dim:
		label.modulate = Color(1, 1, 1, 0.65)
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _caption(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 110 * unit
	return label


func _picture(parent: Control, side: float) -> TextureRect:
	var shown := TextureRect.new()
	shown.custom_minimum_size = Vector2.ONE * side * unit
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shown.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	shown.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(shown)
	return shown


func _picker(key: String) -> ColorPickerButton:
	var picker := ColorPickerButton.new()
	picker.color = Color(str(settings[key]))
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(90, 28) * unit
	picker.color_changed.connect(func(color: Color) -> void: _set_option(key, "#" + color.to_html(false)))
	return picker


func _color_row(parent: Control, caption: String, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_child(_caption(caption))
	row.add_child(_picker(key))
	parent.add_child(row)


func _slider_row(parent: Control, caption: String, key: String, low: float, high: float, step: float) -> void:
	var row := HBoxContainer.new()
	row.add_child(_caption(caption))
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = float(settings[key])
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void: _set_option(key, value))
	row.add_child(slider)
	parent.add_child(row)


func _set_option(key: String, value: Variant) -> void:
	settings[key] = value
	_refresh()


## Rebuilds the window, keeping what was typed.
func _build_again() -> void:
	var typed := _name.text
	var items := _as_items.button_pressed
	_build()
	_name.text = typed
	_as_items.button_pressed = items
	_refresh()


func _texture(color: String, pixels: int) -> Texture2D:
	if _drawing:
		return ImageTexture.create_from_image(Shapes.tinted(Looks.picture(_drawing), Color(color)))
	return Shapes.picture(settings.merged({"color": color}, true), pixels)


func _refresh() -> void:
	var filter := CanvasItem.TEXTURE_FILTER_NEAREST if _drawing else CanvasItem.TEXTURE_FILTER_LINEAR
	_preview.texture = _texture(settings["color"], roundi(190 * unit))
	_preview.texture_filter = filter
	for shown in _small:
		shown.texture = _texture(settings["color"], roundi(shown.custom_minimum_size.x))
		shown.texture_filter = filter
	for key: String in _shape_buttons:
		_shape_buttons[key].icon = Shapes.picture({"shape": key, "color": settings["color"], "second": settings["second"], "shading": settings["shading"]}, roundi(48 * unit))
	for key: String in _color_pictures:
		_paint_color(key)
	if not _name_typed:
		_name.text = _plain("%s %s" % [_color_name(), _shape_name()])


func _shape_name() -> String:
	return _drawing.get_file().get_basename() if _drawing else str(Shapes.SHAPES[settings["shape"]][0]).to_lower()


## Name of the current color if it is in the list ("iron"), otherwise empty.
func _color_name() -> String:
	for key: String in _colors:
		if Color(str(_colors[key])).is_equal_approx(Color(str(settings["color"]))):
			return key
	return ""


static func _plain(text: String) -> String:
	var plain := ""
	for letter in text.strip_edges().to_lower():
		plain += letter if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") else "_"
	while plain.contains("__"):
		plain = plain.replace("__", "_")
	plain = plain.trim_prefix("_").trim_suffix("_")
	return plain if plain else "icon"


func _say(text: String) -> void:
	_message.text = text


# --- Colors file --------------------------------------------------------------


func _load_colors() -> void:
	var file := ConfigFile.new()
	_colors = {}
	if file.load(COLORS_FILE) == OK and file.has_section("colors"):
		for key in file.get_section_keys("colors"):
			_colors[key] = file.get_value("colors", key)
	else:
		_colors = FIRST_COLORS.duplicate()
	if _ticked.is_empty():
		for key in ["Iron", "Copper", "Steel", "Gold"]:
			_ticked[key] = true


func _save_colors() -> void:
	var file := ConfigFile.new()
	for key: String in _colors:
		file.set_value("colors", key, _colors[key])
	DirAccess.make_dir_recursive_absolute(COLORS_FILE.get_base_dir())
	file.save(COLORS_FILE)


# --- Saving -------------------------------------------------------------------


## Writes one file; returns its path. A picture that was not made here is never overwritten.
func _write(plain: String, color: String) -> String:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	if _drawing:
		var base := FOLDER + plain
		var path := base + "_tinted.png"
		return path if Shapes.tinted(Looks.picture(_drawing), Color(color)).save_png(ProjectSettings.globalize_path(path)) == OK else ""
	var path := FOLDER + plain + ".svg"
	var number := 2
	while FileAccess.file_exists(path) and path != _file and Shapes.read(path).get("shape", "") != settings["shape"]:
		path = "%s%s_%d.svg" % [FOLDER, plain, number]
		number += 1
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(Shapes.svg(settings.merged({"color": color}, true)))
	file.close()
	return path


## Lets Godot import the files, so that they can be used right away.
func _import(files: PackedStringArray) -> void:
	await take_in(files, get_tree())


## Godot has to read new or changed picture files before they can be shown.
static func take_in(files: PackedStringArray, tree: SceneTree) -> void:
	if not Engine.is_editor_hint() or files.is_empty():
		return
	var system := EditorInterface.get_resource_filesystem()
	await _wait_for(system, tree)
	# Files in a folder that Godot does not know yet cannot be added one by one.
	if Array(files).any(func(file: String) -> bool: return system.get_filesystem_path(file.get_base_dir()) == null):
		system.scan()
		await _wait_for(system, tree)
	for file in files:
		system.update_file(file)
	system.reimport_files(files)
	for file in files:
		if ResourceLoader.exists(file):
			ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)


## While Godot reads the folders its list of files is about to be replaced, and it cannot do two of these at once.
static func _wait_for(system: EditorFileSystem, tree: SceneTree) -> void:
	var quiet := 0
	while quiet < 3:
		await tree.process_frame
		quiet = 0 if system.is_scanning() or system.is_importing() else quiet + 1


func save_one() -> String:
	var file := _write(_plain(_name.text), settings["color"])
	if file == "":
		_say("Could not save.")
		return ""
	await _import(PackedStringArray([file]))
	_file = file
	_name.text = file.get_file().get_basename()
	_say("Saved: " + file)
	saved.emit(file)
	return file


func _save_for_target() -> void:
	var file := await save_one()
	if file == "" or target == null:
		return
	target.set("icon", load(file))
	if target_done.is_valid():
		target_done.call()
	hide()


## One icon for every ticked color; items too if wanted. Returns the files.
func save_set() -> PackedStringArray:
	var files := PackedStringArray()
	var names := {}
	_file = ""
	for key: String in _colors:
		if not _ticked.get(key, false):
			continue
		var file := _write(_plain("%s %s" % [key, _shape_name()]), _colors[key])
		if file:
			files.append(file)
			names[file] = "%s %s" % [key, _shape_name().replace("_", " ")]
	if files.is_empty():
		_say("Tick at least one color.")
		return files
	await _import(files)
	var text := "%d icons saved in %s" % [files.size(), FOLDER]
	if _as_items.button_pressed:
		text += "\n" + _make_items(names)
	_say(text)
	saved.emit(files[0])
	return files


func _make_items(names: Dictionary) -> String:
	var script := load(ITEM_SCRIPT) as Script
	var made := 0
	for file: String in names:
		var path := ITEM_FOLDER + _plain(names[file]) + ".tres"
		var item: Resource
		if ResourceLoader.exists(path):
			item = load(path)
		else:
			item = script.new()
			item.set("name", names[file])
			made += 1
		item.set("icon", load(file))
		ResourceSaver.save(item, path)
		item.take_over_path(path)
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	items_made.emit()
	return "%d new items added, %d updated." % [made, names.size() - made]
