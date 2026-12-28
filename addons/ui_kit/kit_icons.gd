@tool
## Icon Maker window. Pick a shape, give it a color, save; or tick many colors and save the whole set at once.
## Icons are saved as SVG in res://ui/pictures/. Opening one again brings its settings back.
extends Window

const Shapes = preload("icon_shapes.gd")
const Looks = preload("kit_theme.gd")
const Change = preload("kit_change.gd")
const FOLDER := "res://ui/pictures/"
## Where the named colors were before they became a list of the Definitions window.
const COLORS_FILE := "res://ui/icon_colors.cfg"
## If the project has items, a set can also become items.
const ITEM_SCRIPT := "res://mechanics/factory/defs/item_def.gd"
const ITEM_FOLDER := "res://mechanics/factory/items/"

## An icon file was saved.
signal saved(file: String)
## Items were made from a set.
signal items_made
## Shapes, styles, colors... were changed in the Definitions window opened from here.
signal lists_changed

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
var _style := ""
var _search_text := ""
var _definitions: Window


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
	settings = kept if kept else Shapes.start()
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
	popup_centered(Vector2i(mini(roundi(1230 * unit), screen.x - 80), mini(roundi(760 * unit), screen.y - 120)))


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
	var head := HBoxContainer.new()
	column.add_child(head)
	_label(head, "1. Pick a shape").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(head, "Add a shape...", _ask_shape, "Takes the drawing out of an SVG file (a free icon pack, Inkscape...); it can then be painted and shaded like the others.")
	var find := LineEdit.new()
	find.placeholder_text = "Search"
	find.text = _search_text
	find.clear_button_enabled = true
	find.text_changed.connect(func(text: String) -> void:
		_search_text = text
		_show_found())
	column.add_child(find)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	column.add_child(scroll)
	var inside := VBoxContainer.new()
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inside)
	_shape_buttons = {}
	var group := ButtonGroup.new()
	var groups := {}
	for key: String in Shapes.keys():
		var kind := str(MadeLists.value(Shapes.SHAPES, key, "group")).strip_edges()
		if not groups.has(kind):
			if kind:
				_label(inside, kind, true)
			groups[kind] = HFlowContainer.new()
			inside.add_child(groups[kind])
		var button := _shape_button(groups[kind], group, Shapes.title(key) + "\nRight click: rename, change or delete")
		button.button_pressed = settings["shape"] == key
		button.pressed.connect(func() -> void:
			_drawing = ""
			settings["shape"] = key
			_refresh())
		button.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				_define("kit_shapes", key))
		_shape_buttons[key] = button
	_show_found.call_deferred()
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


## Only shapes with the searched word are shown.
func _show_found() -> void:
	for key: String in _shape_buttons:
		if is_instance_valid(_shape_buttons[key]):
			_shape_buttons[key].visible = _search_text.is_empty() or Shapes.title(key).containsn(_search_text) or str(MadeLists.value(Shapes.SHAPES, key, "group")).containsn(_search_text)


## The Definitions window of the UI Kit. Loaded when needed: it uses this window as well.
func _define(tab: String, key := "") -> void:
	if _definitions == null:
		_definitions = load("res://addons/ui_kit/definitions_window.gd").new()
		add_child(_definitions)
		_definitions.connect("changed", func() -> void:
			_load_colors()
			_build_again.call_deferred()
			lists_changed.emit())
	_definitions.call("open", load("res://addons/ui_kit/kit_source.gd").new(), tab, key)


func _ask_shape() -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = true
	dialog.filters = PackedStringArray(["*.svg ; Drawing"])
	dialog.title = "Choose SVG files"
	add_child(dialog)
	dialog.files_selected.connect(func(files: PackedStringArray) -> void: add_shapes(files))
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free.call_deferred())
	dialog.popup_centered(Vector2i(Vector2(800, 520) * unit))


## New shapes from SVG files; returns how many could be read.
func add_shapes(files: PackedStringArray) -> int:
	var added := 0
	for file in files:
		var body := Shapes.body_from(FileAccess.get_file_as_string(file))
		if body.is_empty() or Shapes.picture({"shape": "", "body": body}) == null:
			continue
		settings["shape"] = Change.put(Shapes.SHAPES, {"name": file.get_file().get_basename().replace("_", " ").replace("-", " ").capitalize(), "body": body, "group": "Own shapes"})
		added += 1
	_drawing = ""
	if added:
		_build_again()
	_say("%d shapes added." % added if added else "No drawing could be read from that.")
	return added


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
	var style_row := HBoxContainer.new()
	style_row.add_child(_caption("Style"))
	column.add_child(style_row)
	var styles := OptionButton.new()
	styles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	styles.add_item("Choose...")
	var style_keys: Array = MadeLists.records(Shapes.STYLES).keys()
	for key: String in style_keys:
		styles.add_item(MadeLists.title(Shapes.STYLES, key))
	styles.select(style_keys.find(_style) + 1)
	styles.tooltip_text = "Shading, outline and background in one click"
	styles.item_selected.connect(func(at: int) -> void:
		if at > 0:
			_style = style_keys[at - 1]
			settings.merge(Shapes.style(_style), true)
			_build_again())
	style_row.add_child(styles)
	_button(style_row, "Keep this style", _keep_style, "The shading, outline, size and background set below become a style with a name")
	_color_row(column, "Color", "color")
	_color_row(column, "Second color", "second")
	_slider_row(column, "Shading", "shading", 0.0, 0.5, 0.02)
	_slider_row(column, "Outline", "outline", 0.0, 10.0, 0.5, "outline_color")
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
	for text in ["None", "1", "2", "3", "4", "5"]:
		levels.add_item(text)
	levels.select(int(settings["level"]))
	levels.tooltip_text = "Small diamonds in the corner; for better versions of the same thing"
	levels.item_selected.connect(func(at: int) -> void: _set_option("level", at))
	level.add_child(levels)
	level.add_child(_picker("level_color"))
	var back := HBoxContainer.new()
	back.add_child(_caption("Background"))
	column.add_child(back)
	var backs := OptionButton.new()
	backs.add_item("None")
	var back_keys: Array = MadeLists.records(Shapes.BACKS).keys()
	for key: String in back_keys:
		backs.add_item(MadeLists.title(Shapes.BACKS, key))
	backs.select(back_keys.find(settings["back"]) + 1)
	backs.item_selected.connect(func(at: int) -> void: _set_option("back", back_keys[at - 1] if at > 0 else "none"))
	back.add_child(backs)
	back.add_child(_picker("back_color"))
	_mark_rows(column)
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


## A second, small shape in a corner: a plus, an arrow, a lock...
func _mark_rows(column: Control) -> void:
	var row := HFlowContainer.new()
	row.add_child(_caption("Small shape"))
	column.add_child(row)
	var pick := OptionButton.new()
	pick.clip_text = true
	pick.fit_to_longest_item = false
	pick.custom_minimum_size.x = 120 * unit
	pick.tooltip_text = "A second shape over the first one"
	pick.add_item("None")
	var keys := Shapes.keys()
	for key: String in keys:
		pick.add_item(Shapes.title(key))
	pick.select(keys.find(settings["mark"]) + 1)
	pick.item_selected.connect(func(at: int) -> void: _set_option("mark", keys[at - 1] if at > 0 else ""))
	row.add_child(pick)
	row.add_child(_picker("mark_color"))
	var places := OptionButton.new()
	for key: String in Shapes.PLACES:
		places.add_item(Shapes.PLACES[key][0])
	places.select(maxi(Shapes.PLACES.keys().find(settings["mark_place"]), 0))
	places.item_selected.connect(func(at: int) -> void: _set_option("mark_place", Shapes.PLACES.keys()[at]))
	row.add_child(places)
	_slider_row(column, "... its size", "mark_size", 0.2, 1.0, 0.05)


func _keep_style() -> void:
	var record := {"name": "Style %d" % (MadeLists.records(Shapes.STYLES).size() + 1)}
	for column: Dictionary in Shapes.STYLES["columns"]:
		var now: Variant = settings[column["key"]]
		record[column["key"]] = Color(str(now)) if column["type"] == "color" else ("" if column["key"] == "back" and str(now) == "none" else now)
	_style = Change.put(Shapes.STYLES, record)
	_build_again()
	_define("kit_icon_styles", _style)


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
		_color_pictures[key].icon = _texture(_colors[key], 72, key)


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


func _slider_row(parent: Control, caption: String, key: String, low: float, high: float, step: float, color := "") -> void:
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
	if color:
		row.add_child(_picker(color))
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


## The settings in one of the named colors; it can bring a second color as well.
func _in_color(color: String, key := "") -> Dictionary:
	var second: Color = MadeLists.value(Shapes.COLORS, _key_of(key), "second") if key and _key_of(key) else Color(0, 0, 0, 0)
	return settings.merged({"color": color, "second": "#" + second.to_html(false) if second.a > 0.0 else settings["second"]}, true)


func _texture(color: String, pixels: int, key := "") -> Texture2D:
	if _drawing:
		return ImageTexture.create_from_image(Shapes.tinted(Looks.picture(_drawing), Color(color)))
	return Shapes.picture(_in_color(color, key), pixels)


func _refresh() -> void:
	var filter := CanvasItem.TEXTURE_FILTER_NEAREST if _drawing else CanvasItem.TEXTURE_FILTER_LINEAR
	_preview.texture = _texture(settings["color"], roundi(190 * unit))
	_preview.texture_filter = filter
	for shown in _small:
		shown.texture = _texture(settings["color"], roundi(shown.custom_minimum_size.x))
		shown.texture_filter = filter
	for key: String in _shape_buttons:
		_shape_buttons[key].icon = Shapes.picture({"shape": key, "color": settings["color"], "second": settings["second"], "shading": settings["shading"], "outline_color": settings["outline_color"]}, roundi(48 * unit))
	for key: String in _color_pictures:
		_paint_color(key)
	if not _name_typed:
		_name.text = _plain("%s %s" % [_color_name(), _shape_name()])


func _shape_name() -> String:
	return _drawing.get_file().get_basename() if _drawing else Shapes.title(settings["shape"]).to_lower()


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


# --- Named colors -------------------------------------------------------------


## Key of a named color in the list; "" if it is not there.
func _key_of(title: String) -> String:
	for key: String in MadeLists.records(Shapes.COLORS):
		if MadeLists.title(Shapes.COLORS, key) == title:
			return key
	return ""


func _load_colors() -> void:
	if MadeLists.file(Shapes.COLORS["file"]) == null and FileAccess.file_exists(COLORS_FILE):
		_take_over_colors()
	_colors = {}
	for key: String in MadeLists.records(Shapes.COLORS):
		var title := MadeLists.title(Shapes.COLORS, key)
		_colors[title] = "#" + MadeLists.value(Shapes.COLORS, key, "color").to_html(false)
		if not _ticked.has(title):
			_ticked[title] = MadeLists.value(Shapes.COLORS, key, "ticked")


## Colors chosen before there was a Definitions window.
func _take_over_colors() -> void:
	var file := ConfigFile.new()
	if file.load(COLORS_FILE) != OK or not file.has_section("colors"):
		return
	_colors = {}
	for title in file.get_section_keys("colors"):
		_colors[title] = file.get_value("colors", title)
	_save_colors()


func _save_colors() -> void:
	var records := {}
	for title: String in _colors:
		var key := _key_of(title)
		var record: Dictionary = MadeLists.record(Shapes.COLORS, key).duplicate() if key else {"name": title}
		record["color"] = Color(str(_colors[title]))
		records[key if key else Change.free_key({"file": "", "first": records}, title)] = record
	Change.own(Shapes.COLORS).records = records
	Change.save(Shapes.COLORS)


# --- Saving -------------------------------------------------------------------


## Writes one file; returns its path. A picture that was not made here is never overwritten.
func _write(plain: String, color: String, key := "") -> String:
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
	file.store_string(Shapes.svg(_in_color(color, key)))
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
	# Files in a folder that Godot does not know yet cannot be added one by one, and right after other files were made
	# it may not take a new one either. A whole scan always finds and imports them.
	var known := func(file: String) -> bool:
		var place := system.get_filesystem_path(file.get_base_dir())
		return place != null and place.find_file_index(file.get_file()) >= 0
	for turn in 3:
		for file in files:
			system.update_file(file)
		if Array(files).all(known):
			system.reimport_files(files)
			await _wait_for(system, tree)
		if Array(files).all(func(file: String) -> bool: return ResourceLoader.exists(file)):
			break
		system.scan()
		await _wait_for(system, tree)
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
		var file := _write(_plain("%s %s" % [key, _shape_name()]), _colors[key], key)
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
