@tool
extends Window
## Definitions of the map: layer names, terrains, resources, data fields, site types, themes, info box, templates.

## The user wants to use a definition on the map.
signal use_requested(tab: Tab, key: String)

enum Tab { LAYERS, TERRAINS, RESOURCES, FIELDS, SITES, THEMES, INFO_BOX, TEMPLATES }

const MapData = preload("map_data.gd")
const MapView = preload("map_view.gd")
const Canvas = preload("editor_canvas.gd")
const MapSprites = preload("map_sprites.gd")
const MotifCanvas = preload("motif_canvas.gd")
const Templates = preload("templates.gd")
const ThemeStore = preload("theme_store.gd")
const InfoBoxForm = preload("info_box_form.gd")
const TAB_NAMES := ["Layers", "Terrains", "Resources", "Data fields", "Sites", "Themes", "Info box", "Templates"]
const PARTS := {Tab.LAYERS: "layers", Tab.TERRAINS: "terrains", Tab.RESOURCES: "resources", Tab.FIELDS: "fields", Tab.SITES: "site_types", Tab.THEMES: "themes"}
const FIELD_TYPES := {"number": "Number", "text": "Text", "list": "List", "flag": "Yes / No"}
const IMAGE_TYPES := ["png", "webp", "jpg", "jpeg", "svg"]
## Pictures chosen from outside the project are copied here.
const SPRITE_FOLDER := "res://maps/pictures"
const GROUND_NAMES := ["Land", "Sea", "Lake"]

var canvas: Canvas
var theme_store: ThemeStore
var selected := ""

var _scale := 1.0
var _tabs: TabBar
var _list: ItemList
var _side: VBoxContainer
var _add_row: VBoxContainer
var _new_name: LineEdit
var _new_type: OptionButton
var _new_layer: OptionButton
var _form: VBoxContainer
var _message: Label
var _icon_dialog: FileDialog
var _sprite_dialog: FileDialog
var _scroll: ScrollContainer
var _keys: Array = []
var _templates: Array[Dictionary] = []
var _own_edit := false
## What the file picker fills in: "icon" or "font".
var _file_target := "icon"
## Record the file is written to; the one selected in the list if empty.
var _file_record := {}
## Preview that replaces the list on the info box page.
var _box_place: Control
var _box_form: InfoBoxForm
var _preview: MapView
## The terrain preview does not scroll with the form; it is always visible.
var _preview_place: MarginContainer
## Closed sections of the terrain page.
var _closed := {}
## Does the picture picker add a ground picture (grounds) or a scattered picture (sprites)?
var _image_target := "sprites"
## The pattern whose drawing area is open.
var _open_motif := ""
var _motif_dialog: FileDialog
var _motif_canvas: MotifCanvas
# The drawing tools should stay the same when the form is rebuilt.
var _pen := MotifCanvas.Pen.DRAW
var _pen_color := Color("#2f5d3a")
var _pen_size := 1


func _init() -> void:
	title = "Definitions"
	visible = false
	close_requested.connect(hide)


func _ready() -> void:
	if Engine.is_editor_hint():
		_scale = EditorInterface.get_editor_scale()
	var background := PanelContainer.new()
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(8 * _scale))
	background.add_child(margin)
	var root := VBoxContainer.new()
	margin.add_child(root)
	_tabs = TabBar.new()
	for text: String in TAB_NAMES:
		_tabs.add_tab(text)
	_tabs.tab_changed.connect(func(_tab: int) -> void:
		selected = ""
		refresh())
	root.add_child(_tabs)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", int(14 * _scale))
	root.add_child(body)

	_side = VBoxContainer.new()
	_side.custom_minimum_size.x = 250 * _scale
	body.add_child(_side)
	_box_place = Control.new()
	_box_place.custom_minimum_size.x = 440 * _scale
	_box_place.clip_contents = true
	_box_place.hide()
	body.add_child(_box_place)
	_box_form = InfoBoxForm.new(self)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(index: int) -> void:
		selected = _keys[index]
		_build_form())
	_side.add_child(_list)
	_add_row = VBoxContainer.new()
	_side.add_child(_add_row)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New name"
	_new_name.text_submitted.connect(func(_text: String) -> void: add_definition())
	_add_row.add_child(_new_name)
	_new_type = _options(FIELD_TYPES.values(), 0, func(_index: int) -> void: pass)
	_add_row.add_child(_new_type)
	_new_layer = OptionButton.new()
	_add_row.add_child(_new_layer)
	_button(_add_row, "Add", add_definition)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	_preview_place = MarginContainer.new()
	_preview_place.add_theme_constant_override("margin_right", int(12 * _scale))
	right.add_child(_preview_place)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	_scroll = scroll
	_form = VBoxContainer.new()
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_form.add_theme_constant_override("separation", int(7 * _scale))
	# Keep the scroll bar from covering the boxes.
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_right", int(12 * _scale))
	inset.add_child(_form)
	scroll.add_child(inset)
	_message = Label.new()
	root.add_child(_message)

	_icon_dialog = FileDialog.new()
	_icon_dialog.access = FileDialog.ACCESS_RESOURCES
	_icon_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_icon_dialog.filters = PackedStringArray(["*.png, *.svg, *.webp, *.jpg ; Icon"])
	_icon_dialog.file_selected.connect(func(file: String) -> void: set_file(_file_target, bring_inside(file)))
	add_child(_icon_dialog)
	_sprite_dialog = FileDialog.new()
	_sprite_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_sprite_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_sprite_dialog.filters = PackedStringArray(["*.png, *.webp, *.jpg, *.jpeg, *.svg ; Picture"])
	_sprite_dialog.files_selected.connect(func(files: PackedStringArray) -> void:
		if _image_target == "grounds":
			add_grounds(files)
		else:
			add_sprites(files))
	add_child(_sprite_dialog)
	_motif_dialog = FileDialog.new()
	_motif_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_motif_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_motif_dialog.filters = _sprite_dialog.filters
	_motif_dialog.file_selected.connect(load_motif)
	add_child(_motif_dialog)
	if Engine.is_editor_hint():
		# Refresh the map too when the picture is edited and saved in another program.
		EditorInterface.get_resource_filesystem().resources_reimported.connect(func(files: PackedStringArray) -> void:
			if Array(files).any(func(file: String) -> bool: return file.get_extension().to_lower() in IMAGE_TYPES):
				canvas.view.reload_sprites()
				if _preview:
					_preview.reload_sprites())
	canvas.committed.connect(func() -> void:
		if visible and not _own_edit:
			refresh())


func show_definition(tab: Tab, key: String) -> void:
	_tabs.current_tab = tab
	selected = key
	refresh()


func open(tab := Tab.LAYERS, key := "") -> void:
	show_definition(tab, key)
	popup_centered(Vector2i(Vector2(1020 if tab == Tab.INFO_BOX else 900, 700) * _scale))


func current_tab() -> Tab:
	return _tabs.current_tab as Tab


func _records() -> Dictionary:
	return canvas.map.get(PARTS[current_tab()])


# --- List ---------------------------------------------------------------------


func refresh() -> void:
	var tab := current_tab()
	_message.text = ""
	_side.visible = tab != Tab.INFO_BOX
	_box_place.visible = tab == Tab.INFO_BOX
	_add_row.visible = tab != Tab.TEMPLATES
	_new_type.visible = tab == Tab.FIELDS
	_new_layer.visible = tab in [Tab.FIELDS, Tab.LAYERS]
	if _new_layer.visible:
		var before := maxi(0, _new_layer.selected)
		_new_layer.clear()
		for kind: String in canvas.map.layers:
			_new_layer.add_item(("Belongs to: %s" if tab == Tab.FIELDS else "On top of: %s") % canvas.map.layer(kind))
		# A new layer goes to the top unless chosen otherwise.
		_new_layer.select(mini(before, _new_layer.item_count - 1) if tab == Tab.FIELDS else _new_layer.item_count - 1)
	if tab == Tab.TEMPLATES:
		_templates = Templates.all()
	_fill_list()
	_build_form()


func _fill_list() -> void:
	_list.clear()
	_keys = []
	if current_tab() == Tab.INFO_BOX:
		return
	if current_tab() == Tab.TEMPLATES:
		for template in _templates:
			_keys.append(template["title"])
			_list.add_item(template["title"])
	else:
		var records := _records()
		for key: String in records:
			_keys.append(key)
			var number := "%d. " % _keys.size() if current_tab() == Tab.LAYERS else ""
			var mark := " (default)" if current_tab() == Tab.THEMES and key == theme_store.default_theme else ""
			_list.add_item(number + records[key]["name"] + mark, _list_icon(records[key]))
	if selected not in _keys:
		selected = _keys[0] if _keys else ""
	if selected:
		_list.select(_keys.find(selected))


func _list_icon(record: Dictionary) -> Texture2D:
	return _swatch(record["color"]) if record.has("color") else null


func _swatch(color: Color) -> Texture2D:
	var side := int(14 * _scale)
	var image := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


## Adds a new definition with the name typed in the box below.
func add_definition() -> void:
	var map := canvas.map
	var text := _new_name.text.strip_edges()
	var key := MapData.key_for(text)
	if key.is_empty():
		_message.text = "Type a name first."
		return
	# Resources and fields write to the same data dictionary; they cannot share a key.
	var rivals := [map.resources, map.fields] if current_tab() in [Tab.RESOURCES, Tab.FIELDS] else [_records()]
	for records: Dictionary in rivals:
		if records.has(key):
			_message.text = "\"%s\" already exists." % records[key]["name"]
			return
	if _records().values().any(func(record: Dictionary) -> bool: return record["name"] == text):
		_message.text = "\"%s\" already exists." % text
		return
	if current_tab() == Tab.TERRAINS and _terrains_full():
		return
	var color := MapData.color_for(_records().size() + 3, 0.6, 0.82)
	var done := "%s added" % text
	match current_tab():
		Tab.LAYERS:
			key = map.add_layer(text, map.layers.keys()[_new_layer.selected])
			var above := map.layer_above(key)
			if above and not map.records_of(key).is_empty():
				done += ". Since it went in between, one was made for every record above it: %d" % map.records_of(key).size()
		Tab.THEMES:
			# Starts from the theme selected in the list, not from a blank page.
			map.themes[key] = map.themes[selected if map.themes.has(selected) else map.themes.keys()[0]].duplicate(true)
			map.themes[key]["name"] = text
		Tab.TERRAINS:
			map.terrains[key] = {"name": text, "color": color, "cost": 1.0}
		Tab.RESOURCES:
			map.add_resource(text, color, 1.0, key)
		Tab.FIELDS:
			map.fields[key] = {
				"name": text, "color": color, "type": FIELD_TYPES.keys()[_new_type.selected],
				"layer": map.layers.keys()[_new_layer.selected], "shared": false, "options": {},
			}
		Tab.SITES:
			map.site_types[key] = {"name": text, "color": Color("#fff4d6"), "icon": MapData.ICONS + "marker.svg"}
	_new_name.text = ""
	selected = key
	canvas.commit(done)
	refresh()
	_message.text = done


func remove_selected() -> void:
	var map := canvas.map
	var key := selected
	var text: String = _records()[key]["name"]
	match current_tab():
		Tab.LAYERS:
			if key == "province":
				_message.text = "The smallest layer cannot be deleted; the shapes on the map belong to it. You can rename it."
				return
			map.remove_layer(key)
		Tab.THEMES:
			if map.themes.size() < 2:
				_message.text = "At least one theme must remain."
				return
			map.themes.erase(key)
			if map.theme == key:
				map.theme = map.themes.keys()[0]
			if theme_store.default_theme == key:
				theme_store.set_default(map.themes.keys()[0], map.themes.values()[0])
		Tab.TERRAINS:
			var used := map.provinces.values().filter(func(province: Dictionary) -> bool: return province["terrain"] == key).size()
			if used > 0:
				_message.text = "%s is used in %d places on the map. Change those to another terrain first." % [text, used]
				return
			if map.terrains.size() < 2:
				_message.text = "At least one terrain must remain."
				return
			map.terrains.erase(key)
		Tab.RESOURCES:
			map.remove_resource(key)
		Tab.FIELDS:
			map.remove_field(key)
		Tab.SITES:
			map.remove_site_type(key)
	canvas.commit("%s deleted (Ctrl+Z brings it back)" % text)
	refresh()


func _terrains_full() -> bool:
	if canvas.map.terrains.size() < MapData.MAX_TERRAINS:
		return false
	_message.text = "There can be at most %d terrains. Delete one you do not use." % MapData.MAX_TERRAINS
	return true


## Makes an independent copy of the selected terrain.
func copy_selected_terrain() -> void:
	if _terrains_full():
		return
	selected = canvas.map.copy_terrain(selected)
	canvas.commit("Terrain copied")
	refresh()
	_message.text = "Copy created. You can change its name and look."


# --- Form ---------------------------------------------------------------------


func _build_form() -> void:
	_preview = null
	_motif_canvas = null
	for child in _preview_place.get_children():
		_preview_place.remove_child(child)
		child.queue_free()
	for child in _form.get_children():
		_form.remove_child(child)
		child.queue_free()
	for child in _box_place.get_children():
		_box_place.remove_child(child)
		child.queue_free()
	if current_tab() == Tab.INFO_BOX:
		_box_form.build_preview(_box_place)
		_box_form.build()
		return
	if current_tab() == Tab.TEMPLATES:
		_build_templates()
		return
	if selected.is_empty():
		_note("Nothing here yet. Type a name in the box on the left and press Add.")
		return
	var record: Dictionary = _records()[selected]
	if current_tab() == Tab.LAYERS:
		_build_layer(record)
	else:
		_row("Name", _text(record["name"], func(text: String) -> void: change(record, "name", text)))
	if record.has("color") and current_tab() != Tab.TERRAINS:
		_row("Color", _color(record))
	match current_tab():
		Tab.TERRAINS:
			_build_terrain(record)
		Tab.THEMES:
			_build_theme(record)
		Tab.RESOURCES:
			_build_resource(record)
		Tab.FIELDS:
			_build_field(record)
		Tab.SITES:
			_icon_row(record)
			_note("The icon's color is applied to the white parts of the picture.")
	_note("Name in code: \"%s\"" % selected)
	var actions := HBoxContainer.new()
	if current_tab() != Tab.TERRAINS or not canvas.map.is_water_terrain(selected):
		_button(actions, "Use on map", func() -> void: use_requested.emit(current_tab(), selected))
	if current_tab() == Tab.THEMES and selected != theme_store.default_theme:
		_button(actions, "Make default", func() -> void:
			theme_store.set_default(selected, canvas.map.themes[selected])
			refresh()
			_message.text = "New maps will now start with this theme.")
	if current_tab() == Tab.TERRAINS:
		_button(actions, "Duplicate", copy_selected_terrain)
	_button(actions, "Delete", remove_selected)
	_form.add_child(actions)


func _build_layer(record: Dictionary) -> void:
	_row("Name", _text(record["name"], func(text: String) -> void:
		# The plural is refreshed with the name unless it was changed by hand.
		if _is_live(record) and record["many"] == MapData.plural_of(record["name"]):
			record["many"] = MapData.plural_of(text)
		change(record, "name", text)
		_build_form.call_deferred()))
	_row("Plural", _text(record["many"], func(text: String) -> void: change(record, "many", text)))
	var map := canvas.map
	_note("There are %d on the map." % map.records_of(selected).size())
	if selected == "province":
		_note("Smallest layer: the shapes you draw on the map. It cannot be deleted.")
	elif map.layer_above(selected):
		_note("If you delete it, what is below attaches directly to the \"%s\" layer; the records and data fields of this layer are lost." % map.layer(map.layer_above(selected)))
	else:
		_note("If you delete it, the records and data fields of this layer are lost; the shapes on the map stay.")
	if selected == "country":
		_note("Ownership in the game is this layer: conquest, armies and the economy look at it.")


## Shows the theme on the open map.
func _build_theme(record: Dictionary) -> void:
	_preview = MapView.new()
	_preview.interactive = false
	_preview.conquest_time = 0.0
	_preview.theme_key = selected
	_preview.map = canvas.map
	var frame := Control.new()
	frame.custom_minimum_size.y = 260 * _scale
	frame.clip_contents = true
	frame.add_child(_preview)
	frame.resized.connect(func() -> void:
		if _preview:
			var zoom := maxf(frame.size.x / canvas.map.size.x, frame.size.y / canvas.map.size.y)
			_preview.scale = Vector2.ONE * zoom
			_preview.position = (frame.size - Vector2(canvas.map.size) * zoom) * 0.5)
	_form.add_child(frame)
	_note("Land")
	for item: Array in [["tint", "Paper color"], ["light", "Light color"], ["border", "Border line"], ["river", "River"]]:
		_row(item[1], _color(record, item[0]))
	for item: Array in [["tint_amount", "Paper effect"], ["saturation", "Color saturation"], ["stain", "Stains and age"], ["relief", "Relief"]]:
		_theme_slider(record, item[0], item[1])
	_note("Sea")
	for item: Array in [["sea", "Sea color"], ["shore", "Coast color"], ["hatch", "Coast lines"], ["strait", "Straits"]]:
		_row(item[1], _color(record, item[0]))
	for item: Array in [["sea_amount", "Sea color effect"], ["shore_amount", "Coast lightness"], ["hatch_amount", "Coast line strength"]]:
		_theme_slider(record, item[0], item[1])
	_note("If the sea color effect is 0, the color of the sea comes from the Terrains tab.")
	_note("Text and fog")
	for item: Array in [["text", "Text"], ["text_halo", "Text outline"], ["sea_text", "Sea text"], ["unknown", "Unexplored place"]]:
		_row(item[1], _color(record, item[0]))
	var line := HBoxContainer.new()
	_button(line, record["font"].get_file() if record["font"] else "Choose font...", _ask_file.bind("font"))
	if record["font"]:
		_button(line, "Remove", func() -> void: set_file("font", ""))
	_row("Font", line)


func _theme_slider(record: Dictionary, key: String, title_text: String) -> void:
	var slider := HSlider.new()
	slider.max_value = 1.5 if key == "saturation" else 1.0
	slider.step = 0.01
	slider.value = record[key]
	slider.drag_ended.connect(func(_changed: bool) -> void: change(record, key, slider.value))
	_row(title_text, slider)


## All settings of the terrain on one page: ground, things on it, elevation and game.
func _build_terrain(record: Dictionary) -> void:
	_add_preview(record)
	if _section("Ground"):
		_row("Color", _color(record))
		_build_grounds(record)
		_row("Pattern", _motif_picker(record, "motif"))
		if _has_motif(record, "motif"):
			_row("Second pattern", _motif_picker(record, "motif2"))
		for part: String in ["motif", "motif2"]:
			var key: Variant = MapData.look(record, part)
			if key is String and key == _open_motif and _motif_canvas == null and canvas.map.motifs.has(key):
				_build_motif(canvas.map.motifs[key], key)
		if _has_motif(record, "motif") or _has_motif(record, "motif2"):
			_look_number(record, "size", "Pattern size", 0.2, 10.0, 0.05)
			_look_slider(record, "density", "Pattern density", 1.0)
			_look_slider(record, "strength", "Strength", 3.0)
			_note("Patterns show up when you zoom in on the map.")
		_look_slider(record, "blend", "Smooth transition", 1.0)
		_note("Blending with the neighboring terrain. At 0 the border stays sharp. Works on land, in the terrain view.")
	if _section("On top"):
		_build_sprites(record)
	if _section("Elevation and game"):
		_look_slider(record, "relief", "Elevation", 1.0)
		_note("0 flat plain, 0.5 hilly, 1 mountain range.")
		_row("Type", _options(GROUND_NAMES, MapData.look(record, "ground"), func(index: int) -> void:
			change(record, "ground", index)
			_rebuild_form()))
		_row("Movement cost", _number(record["cost"], 0.1, 50.0, 0.05, func(value: float) -> void: change(record, "cost", value)))
		_note("A cost of 1 is normal speed, 2 is twice as slow.")
		_terrain_icon_row(record)
		_box_form._file_row("Landscape picture", record, "photo")
		_note("Shown in the info box. If you do not choose one, it is drawn from the terrain's color.")
	_form.add_child(HSeparator.new())


func _has_motif(record: Dictionary, part: String) -> bool:
	var motif: Variant = MapData.look(record, part)
	return motif is String or motif != MapData.Motif.NONE


## Section title that opens and closes. Returns true if the section is open.
func _section(text: String) -> bool:
	var open_now: bool = not _closed.get(text, false)
	var header := _button(_form, ("▾  " if open_now else "▸  ") + text, func() -> void:
		_closed[text] = open_now
		_rebuild_form())
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return open_now


func _look_slider(record: Dictionary, key: String, text: String, high: float) -> void:
	_slider(text, MapData.look(record, key), 0.0, high, func(value: float) -> void: change(record, key, value))


func _look_number(record: Dictionary, key: String, text: String, low: float, high: float, step: float) -> void:
	_row(text, _number(MapData.look(record, key), low, high, step, func(value: float) -> void: change(record, key, value)))


## Slider with its value next to it. Written to the map when released.
func _slider(text: String, value: float, low: float, high: float, action: Callable) -> void:
	var line := HBoxContainer.new()
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(slider)
	var number := Label.new()
	number.text = "%.2f" % value
	number.custom_minimum_size.x = 40 * _scale
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(number)
	# The wheel passing over it while scrolling the page must not change the value.
	slider.scrollable = false
	var state := {"drag": false}
	slider.drag_started.connect(func() -> void: state["drag"] = true)
	slider.value_changed.connect(func(now: float) -> void:
		number.text = "%.2f" % now
		if not state["drag"]:
			action.call(now))
	slider.drag_ended.connect(func(_changed: bool) -> void:
		state["drag"] = false
		action.call(slider.value))
	_row(text, line)


## Pictures tiled over the color.
func _build_grounds(record: Dictionary) -> void:
	var files: Array = MapData.look(record, "grounds")
	var flow := HFlowContainer.new()
	for index in files.size():
		var card := VBoxContainer.new()
		var image := MapSprites.load_image(files[index])
		var picture := _thumbnail(image, Vector2(72, 72))
		picture.tooltip_text = files[index] if image else "%s not found" % files[index]
		card.add_child(picture)
		_button(card, "Delete" if image else "Missing, delete", func() -> void:
			var kept := files.duplicate()
			kept.remove_at(index)
			change(record, "grounds", kept)
			_rebuild_form())
		flow.add_child(card)
	_button(flow, "Add picture...", _ask_images.bind("grounds")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row("Ground picture", flow)
	if files.is_empty():
		_note("Choose a PNG such as grass, soil or rock; it is tiled in its own colors. If you add several, they mix.")
		return
	_look_number(record, "ground_size", "Picture size", 4.0, 1000.0, 1.0)
	_slider("Brightness", MapData.look(record, "ground_light"), 0.2, 2.0, func(value: float) -> void: change(record, "ground_light", value))
	_look_slider(record, "ground_tint", "Match color", 1.0)
	var seamless := CheckBox.new()
	seamless.text = "Hide seams"
	seamless.button_pressed = MapData.look(record, "ground_seamless")
	seamless.toggled.connect(func(on: bool) -> void: change(record, "ground_seamless", on))
	_form.add_child(seamless)
	_note("Size is in map pixels. At Match color 0 you see the picture's own color, at 1 the terrain's color. If your picture already tiles perfectly, turn off hiding seams. In the country view the picture stays faded under the country color.")


func _thumbnail(image: Image, extent: Vector2) -> TextureRect:
	var picture := TextureRect.new()
	picture.custom_minimum_size = extent * _scale
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if image:
		picture.texture = ImageTexture.create_from_image(image)
		if image.get_width() <= 128:
			picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return picture


func _ask_images(target: String) -> void:
	_image_target = target
	_sprite_dialog.popup_centered_ratio(0.8)


## Adds the chosen files to the ground of the terrain.
func add_grounds(files: PackedStringArray) -> void:
	var record: Dictionary = _records()[selected]
	var total := 0
	for terrain: Dictionary in canvas.map.terrains.values():
		total += MapData.look(terrain, "grounds").size()
	var fresh: Array = MapData.look(record, "grounds").duplicate()
	var note := ""
	for file in files:
		if total >= MapData.MAX_GROUNDS:
			note = "There can be at most %d ground pictures on one map." % MapData.MAX_GROUNDS
			break
		var inside := bring_inside(file)
		if inside.is_empty() or MapSprites.load_image(inside) == null:
			note = "Could not open: %s" % file.get_file()
			continue
		fresh.append(inside)
		total += 1
	change(record, "grounds", fresh)
	if note:
		_message.text = note
	_rebuild_form()


## Built-in patterns, the ones the user drew and an option to draw a new one.
func _motif_picker(record: Dictionary, part: String) -> Control:
	var own := canvas.map.motifs
	var motif: Variant = MapData.look(record, part)
	var names: Array = MapData.MOTIF_NAMES.duplicate()
	for key: String in own:
		names.append(own[key]["name"])
	names.append("Draw a new pattern...")
	var current := 0
	if motif is not String:
		current = motif
	elif own.has(motif):
		current = MapData.MOTIF_NAMES.size() + own.keys().find(motif)
	var line := HBoxContainer.new()
	var picker := _options(names, current, func(index: int) -> void:
		if index == names.size() - 1:
			if not _is_live(record):
				return
			_open_motif = canvas.map.add_motif("%s pattern" % record["name"])
			change(record, part, _open_motif)
		else:
			change(record, part, index if index < MapData.MOTIF_NAMES.size() else canvas.map.motifs.keys()[index - MapData.MOTIF_NAMES.size()])
		_rebuild_form())
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(picker)
	if motif is String and own.has(motif):
		_button(line, "Close drawing" if _open_motif == motif else "Edit drawing", func() -> void:
			_open_motif = "" if _open_motif == motif else motif
			_rebuild_form())
	return line


## The pattern's drawing grid and tools.
func _build_motif(record: Dictionary, key: String) -> void:
	_row("Name of the pattern", _text(record["name"], func(text: String) -> void:
		change(record, "name", text)
		_rebuild_form()))
	var tools := HFlowContainer.new()
	var group := ButtonGroup.new()
	for item: Array in [["Pen", MotifCanvas.Pen.DRAW], ["Eraser", MotifCanvas.Pen.ERASE], ["Fill", MotifCanvas.Pen.FILL], ["Pick color", MotifCanvas.Pen.PICK]]:
		var button := _button(tools, item[0], func() -> void:
			_pen = item[1]
			_motif_canvas.pen = _pen)
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = _pen == item[1]
	var ink := ColorPickerButton.new()
	ink.color = _pen_color
	ink.edit_alpha = false
	ink.tooltip_text = "Color of the pen"
	ink.custom_minimum_size.x = 64 * _scale
	ink.color_changed.connect(func(color: Color) -> void:
		_pen_color = color
		_motif_canvas.color = color)
	tools.add_child(ink)
	_small_number(tools, "Thickness", _pen_size, 1.0, 16.0, 1.0, func(value: float) -> void:
		_pen_size = int(value)
		_motif_canvas.thickness = _pen_size)
	_form.add_child(tools)

	_motif_canvas = MotifCanvas.new()
	_motif_canvas.custom_minimum_size.y = 320 * _scale
	_motif_canvas.pen = _pen
	_motif_canvas.color = _pen_color
	_motif_canvas.thickness = _pen_size
	_motif_canvas.show_pixels(record["side"], record["pixels"])
	_motif_canvas.drawn.connect(func(pixels: PackedByteArray) -> void: change(record, "pixels", pixels))
	_motif_canvas.color_picked.connect(func(color: Color) -> void:
		_pen_color = color
		_motif_canvas.color = color
		ink.color = color)
	_motif_canvas.undo_requested.connect(_undo_drawing.bind(false))
	_motif_canvas.redo_requested.connect(_undo_drawing.bind(true))
	_form.add_child(_motif_canvas)

	var actions := HFlowContainer.new()
	_button(actions, "Undo", _undo_drawing.bind(false))
	_button(actions, "Redo", _undo_drawing.bind(true))
	for item: Array in [["←", Vector2i.LEFT], ["→", Vector2i.RIGHT], ["↑", Vector2i.UP], ["↓", Vector2i.DOWN]]:
		_button(actions, item[0], func() -> void: _motif_canvas.slide(item[1] * maxi(1, record["side"] / 8))).tooltip_text = "Shift the pattern"
	_button(actions, "Clear", func() -> void: _motif_canvas.clear())
	_button(actions, "Take from picture...", func() -> void: _motif_dialog.popup_centered_ratio(0.8))
	_button(actions, "Delete pattern", remove_motif.bind(key))
	_form.add_child(actions)
	var sides: Array = MapData.MOTIF_SIDES
	_row("Number of cells", _options(sides.map(func(side: int) -> String: return "%d × %d" % [side, side]), sides.find(record["side"]), func(index: int) -> void: resize_motif(record, sides[index])))
	_row("Color", _options(["Match the terrain (light and dark)", "The colors I drew"], int(record["own_colors"]), func(index: int) -> void: change(record, "own_colors", index == 1)))
	_note("Right click erases. The pattern repeats side by side; shift it with the arrows to fix the seams. Set its size and density below.")
	var users := canvas.map.motif_users(key)
	if users.size() > 1:
		_note("More than one terrain uses this pattern: %s. Changes show on all of them." % ", ".join(users))


func remove_motif(key: String) -> void:
	canvas.map.remove_motif(key)
	_open_motif = ""
	canvas.commit("Pattern deleted (Ctrl+Z brings it back)")
	_message.text = "Pattern deleted (Ctrl+Z brings it back)"


## Undo rebuilds the form; keep the scroll and keyboard on the drawing area.
func _undo_drawing(redo: bool) -> void:
	var at := _scroll.scroll_vertical
	if redo:
		canvas.redo()
	else:
		canvas.undo()
	if _motif_canvas:
		_motif_canvas.grab_focus()
	await get_tree().process_frame
	_scroll.scroll_vertical = at


func resize_motif(record: Dictionary, side: int) -> void:
	if not _is_live(record) or record["side"] == side:
		return
	var image := Image.create_from_data(record["side"], record["side"], false, Image.FORMAT_RGBA8, record["pixels"])
	image.resize(side, side, Image.INTERPOLATE_NEAREST)
	record["side"] = side
	change(record, "pixels", image.get_data())
	_rebuild_form()


## Turns a picture into the grid of the selected pattern. The pixels are stored in the map, no file is needed.
func load_motif(file: String) -> void:
	var image := Image.load_from_file(file)
	if image == null or image.is_empty():
		_message.text = "Could not open: %s" % file.get_file()
		return
	if not canvas.map.motifs.has(_open_motif):
		return
	var record: Dictionary = canvas.map.motifs[_open_motif]
	var longest := maxi(image.get_width(), image.get_height())
	var side: int = MapData.MOTIF_SIDES[-1]
	for choice: int in MapData.MOTIF_SIDES:
		if choice >= longest:
			side = choice
			break
	image.convert(Image.FORMAT_RGBA8)
	image.resize(side, side, Image.INTERPOLATE_LANCZOS if longest > side else Image.INTERPOLATE_NEAREST)
	record["side"] = side
	change(record, "pixels", image.get_data())
	_rebuild_form()


## Pictures scattered over the terrain and how they are scattered.
func _build_sprites(record: Dictionary) -> void:
	_note("Pictures such as trees, bushes, rocks and flowers are scattered randomly over the region.")
	var sprites: Array = record.get("sprites", [])
	for sprite: Dictionary in sprites:
		_build_sprite(record, sprite)
	var actions := HBoxContainer.new()
	_button(actions, "Add picture...", _ask_images.bind("sprites"))
	_form.add_child(actions)
	if sprites.is_empty():
		_note("A PNG with a transparent background works best. If one file has several trees you can split them after adding.")
		return
	for item: Array in [["sprite_size", "Size", 1.0, 200.0, 0.5], ["sprite_gap", "Spacing", 1.5, 200.0, 0.5]]:
		_row(item[1], _number(MapSprites.setting(record, item[0]), item[2], item[3], item[4], func(value: float) -> void: change(record, item[0], value)))
	for item: Array in [["sprite_random", "Randomness"], ["sprite_cluster", "Clustering"], ["sprite_vary", "Size variation"]]:
		_slider(item[1], MapSprites.setting(record, item[0]), 0.0, 1.0, func(value: float) -> void: change(record, item[0], value))
	for item: Array in [["sprite_flip", "Flip some of them"], ["sprite_smooth", "Smooth (keep off for pixel art)"]]:
		var box := CheckBox.new()
		box.text = item[1]
		box.button_pressed = MapSprites.setting(record, item[0])
		box.toggled.connect(func(on: bool) -> void: change(record, item[0], on))
		_form.add_child(box)
	_button(_form, "Scatter again", func() -> void: change(record, "sprite_seed", MapSprites.setting(record, "sprite_seed") + 1))
	_note("Size and spacing are in map pixels. Randomness 0 gives neat rows, 1 is fully random. Clustering leaves gaps and forms groves.")


func _build_sprite(record: Dictionary, sprite: Dictionary) -> void:
	var line := HBoxContainer.new()
	var image := MapSprites.load_image(sprite["file"])
	line.add_child(_thumbnail(image, Vector2(84, 64)))
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(side)
	var top := HBoxContainer.new()
	side.add_child(top)
	var title_label := Label.new()
	title_label.text = sprite["file"].get_file() if image else "%s not found" % sprite["file"].get_file()
	title_label.tooltip_text = sprite["file"]
	title_label.mouse_filter = Control.MOUSE_FILTER_STOP
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_label)
	var found := MapSprites.cut(sprite).size()
	var amount := Label.new()
	amount.text = "%d pictures" % found
	amount.modulate.a = 0.75
	top.add_child(amount)
	_button(top, "Delete", func() -> void:
		var kept: Array = record["sprites"].filter(func(other: Dictionary) -> bool: return not is_same(other, sprite))
		change(record, "sprites", kept)
		_rebuild_form())
	var bottom := HFlowContainer.new()
	side.add_child(bottom)
	bottom.add_child(_options(MapSprites.SPLIT_NAMES, sprite["split"], func(index: int) -> void:
		change(sprite, "split", index)
		_rebuild_form()))
	if sprite["split"] == MapSprites.Split.GRID:
		for item: Array in [["columns", "Columns"], ["rows", "Rows"]]:
			_small_number(bottom, item[1], sprite[item[0]], 1.0, 64.0, 1.0, func(value: float) -> void:
				change(sprite, item[0], int(value))
				amount.text = "%d pictures" % MapSprites.cut(sprite).size())
	_small_number(bottom, "Weight", sprite["weight"], 0.0, 100.0, 0.1, func(value: float) -> void: change(sprite, "weight", value))
	_small_number(bottom, "Size", sprite["size"], 0.05, 20.0, 0.05, func(value: float) -> void: change(sprite, "size", value))
	_form.add_child(line)


func _small_number(parent: Control, text: String, value: float, low: float, high: float, step: float, action: Callable) -> void:
	var pair := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	pair.add_child(label)
	pair.add_child(_number(value, low, high, step, action))
	parent.add_child(pair)


## Rebuilds the form but keeps the scroll position.
func _rebuild_form() -> void:
	var at := _scroll.scroll_vertical
	_build_form.call_deferred()
	await get_tree().process_frame
	await get_tree().process_frame
	_scroll.scroll_vertical = at


## Adds the chosen files to the scattered pictures. Ones outside the project are copied into it first.
func add_sprites(files: PackedStringArray) -> void:
	var records := []
	var failed := PackedStringArray()
	for file in files:
		var inside := bring_inside(file)
		if inside.is_empty() or MapSprites.load_image(inside) == null:
			failed.append(file.get_file())
			continue
		records.append({"file": inside, "split": MapSprites.Split.SINGLE, "columns": 1, "rows": 1, "weight": 1.0, "size": 1.0})
	if not records.is_empty():
		_add_sprite_records(records)
	if not failed.is_empty():
		_message.text = "Could not open: %s" % ", ".join(failed)


func _add_sprite_records(records: Array) -> void:
	var record: Dictionary = _records()[selected]
	var before: Array = record.get("sprites", [])
	var done := "%d pictures added" % records.size()
	if before.is_empty() and is_same(MapData.look(record, "motif"), MapData.Motif.TREES):
		# Drawn dots should not crowd under the pictures.
		record["motif"] = MapData.Motif.NONE
		done += ", the built-in tree pattern was turned off"
	change(record, "sprites", before + records)
	_message.text = done
	_rebuild_form()


## Path of the file inside the project. Copies it if it is outside; returns empty if it could not be copied.
static func bring_inside(file: String) -> String:
	var local := ProjectSettings.localize_path(file)
	if local.begins_with("res://"):
		return local
	DirAccess.make_dir_recursive_absolute(SPRITE_FOLDER)
	var target := SPRITE_FOLDER.path_join(file.get_file())
	var number := 2
	# If another picture has the same name, do not overwrite it.
	while FileAccess.file_exists(target) and FileAccess.get_md5(target) != FileAccess.get_md5(file):
		target = SPRITE_FOLDER.path_join("%s_%d.%s" % [file.get_file().get_basename(), number, file.get_extension()])
		number += 1
	if not FileAccess.file_exists(target) and DirAccess.copy_absolute(file, target) != OK:
		return ""
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan.call_deferred()
	return target


## How the terrain looks on the map: itself on the left, a neighboring terrain on the right to show the transition.
func _add_preview(record: Dictionary) -> void:
	var map := canvas.map
	var sample := MapData.new()
	sample.create_blank(Vector2i(256, 64))
	sample.motifs = map.motifs
	var terrains := {"sample": record}
	for key: String in map.terrains:
		if key != selected and map.is_water_terrain(key) == map.is_water_terrain(selected):
			terrains["neighbor"] = map.terrains[key]
			break
	sample.terrains = terrains
	var pixels := sample.pixels()
	pixels.fill(sample.add_province("sample"))
	if terrains.has("neighbor"):
		var other := sample.add_province("neighbor")
		for y in 64:
			for x in range(102 + int(9.0 * sin(y * 0.13) + 4.0 * sin(y * 0.31)), 256):
				pixels[y * 256 + x] = other
	sample.set_pixels(sample.size, pixels)
	_preview = MapView.new()
	_preview.interactive = false
	_preview.show_labels = false
	_preview.mode = MapView.Mode.TERRAIN
	_preview.theme_key = map.theme
	_preview.map = sample
	_preview.scale = Vector2.ONE * 4.0 * _scale
	var frame := Control.new()
	frame.custom_minimum_size.y = 170 * _scale
	frame.clip_contents = true
	frame.add_child(_preview)
	_preview_place.add_child(frame)


func _build_resource(record: Dictionary) -> void:
	_row("Price", _number(record["price"], 0.0, 1000000.0, 0.01, func(value: float) -> void: change(record, "price", value)))
	_icon_row(record)
	_row("Richness", _number(record.get("richness", 60), 1.0, 1000000.0, 1.0, func(value: float) -> void: change(record, "richness", value)))
	_note("Where it is found: when spreading randomly it is not put on terrains with 0, and the higher the number the more common it is. If all are 0 it can go anywhere.")
	for terrain: String in canvas.map.terrains:
		if canvas.map.is_water_terrain(terrain):
			continue
		_row(canvas.map.terrains[terrain]["name"], _number(record.get("terrains", {}).get(terrain, 0.0), 0.0, 10.0, 0.1, func(value: float) -> void:
			var places: Dictionary = record.get("terrains", {}).duplicate()
			if value > 0.0:
				places[terrain] = value
			else:
				places.erase(terrain)
			change(record, "terrains", places)))


func _build_field(record: Dictionary) -> void:
	_note("Type: %s · Belongs to: %s" % [FIELD_TYPES[record["type"]], canvas.map.layer(record["layer"])])
	if record["type"] == "number" and record["layer"] == "province":
		var shared := CheckBox.new()
		shared.text = "Divide on split, sum on merge (like population)"
		shared.button_pressed = record["shared"]
		shared.toggled.connect(func(on: bool) -> void: change(record, "shared", on))
		_form.add_child(shared)
	if record["type"] != "list":
		return
	_form.add_child(HSeparator.new())
	_note("Options")
	var options: Dictionary = record["options"]
	for key: String in options:
		var line := HBoxContainer.new()
		var edit := _text(options[key]["name"], func(text: String) -> void: change(options[key], "name", text))
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(edit)
		var color := _color(options[key])
		color.custom_minimum_size.x = 60 * _scale
		line.add_child(color)
		_button(line, "Delete", func() -> void: remove_option(record, key))
		_form.add_child(line)
	var row := HBoxContainer.new()
	var fresh := LineEdit.new()
	fresh.placeholder_text = "New option"
	fresh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fresh.text_submitted.connect(func(text: String) -> void: add_option(record, text))
	row.add_child(fresh)
	_button(row, "Add", func() -> void: add_option(record, fresh.text))
	_form.add_child(row)


func add_option(record: Dictionary, text: String) -> void:
	var key := MapData.key_for(text)
	if key.is_empty() or record["options"].has(key):
		_message.text = "This option already exists." if key else "Type a name first."
		return
	record["options"][key] = {"name": text.strip_edges(), "color": MapData.color_for(record["options"].size() * 2 + 1, 0.5, 0.8)}
	canvas.commit("Option added")


## Also removes the option from every record that uses it.
func remove_option(record: Dictionary, key: String) -> void:
	record["options"].erase(key)
	for records in canvas.map.versions_of(record["layer"]):
		for owner_record: Dictionary in records.values():
			if is_same(owner_record["data"].get(selected), key):
				owner_record["data"].erase(selected)
	canvas.commit("Option deleted (Ctrl+Z brings it back)")


func _build_templates() -> void:
	var index := _keys.find(selected)
	if index >= 0:
		var template := _templates[index]
		_note(template["note"])
		_note("Layers: %s" % ", ".join(PackedStringArray(template["layers"].values().map(func(record: Dictionary) -> String: return record["name"]))))
		for part: String in Templates.PARTS:
			# No need to count drawings; they come with the terrains.
			if part == "motifs":
				continue
			var names := PackedStringArray(template[part].values().map(func(record: Dictionary) -> String: return record["name"]))
			if names:
				_note("%s: %s" % [{"terrains": "Terrains", "resources": "Resources", "fields": "Data fields", "site_types": "Sites"}[part], ", ".join(names)])
		_button(_form, "Add to the open map", func() -> void:
			var added := Templates.apply(canvas.map, template)
			canvas.commit("%s added: %d new definitions" % [template["title"], added])
			_message.text = "%d new definitions added, layer names changed." % added)
		_note("Layer names change to those of the template; missing layers and definitions are added. Your existing definitions and what you wrote on the map do not change.")
	_form.add_child(HSeparator.new())
	_note("Make the definitions of the open map your own template:")
	var row := HBoxContainer.new()
	var edit := LineEdit.new()
	edit.placeholder_text = "Template name"
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	_button(row, "Save", func() -> void: save_template(edit.text.strip_edges()))
	_form.add_child(row)


func save_template(text: String) -> void:
	if MapData.key_for(text).is_empty():
		_message.text = "Give the template a name."
		return
	# Keep it from being mixed up with a built-in template.
	if [Templates.blank(), Templates.medieval(), Templates.modern(), Templates.fantasy()].any(func(each: Dictionary) -> bool: return each["title"] == text):
		_message.text = "This name belongs to a built-in template. Choose another one."
		return
	var error := Templates.save(canvas.map, text)
	selected = text
	refresh()
	_message.text = "Saved: %s" % Templates.FOLDER if error == OK else "Could not save: %s" % error_string(error)


func set_file(target: String, file: String) -> void:
	change(_file_record if _file_record else _records()[selected], target, file)
	_file_record = {}
	_rebuild_form()


func _ask_file(target: String, record := {}) -> void:
	_file_target = target
	_file_record = record
	# Pictures of the info box can also be chosen from outside the project; they are copied into it.
	_icon_dialog.access = FileDialog.ACCESS_FILESYSTEM if record else FileDialog.ACCESS_RESOURCES
	_icon_dialog.filters = PackedStringArray(["*.ttf, *.otf, *.woff2 ; Font"] if target == "font" else ["*.png, *.svg, *.webp, *.jpg ; Icon"])
	_icon_dialog.popup_centered_ratio(0.8)


## Writes the value. Ignored if it comes from an old form left on screen after an undo.
func change(record: Dictionary, key: String, value: Variant) -> void:
	if not _is_live(record) or (typeof(record.get(key)) == typeof(value) and record.get(key) == value):
		return
	record[key] = value
	_commit("Definition changed")
	if _preview:
		_preview.refresh_info()


func _is_live(record: Dictionary) -> bool:
	if is_same(canvas.map.info_box, record) or canvas.map.info_box.get("rows", []).any(func(row: Dictionary) -> bool: return is_same(row, record)):
		return true
	if canvas.map.motifs.values().any(func(motif: Dictionary) -> bool: return is_same(motif, record)):
		return true
	for part: String in PARTS.values():
		for other: Dictionary in canvas.map.get(part).values():
			if part == "terrains" and other.get("sprites", []).any(func(sprite: Dictionary) -> bool: return is_same(sprite, record)):
				return true
			if is_same(other, record) or other.get("options", {}).values().any(func(option: Dictionary) -> bool: return is_same(option, record)):
				return true
	return false


## Applies without rebuilding the form; the box being typed in keeps its focus.
func _commit(text: String) -> void:
	_own_edit = true
	canvas.commit(text)
	_own_edit = false
	_message.text = text
	_fill_list()


## For pages that change the record directly.
func commit_edit(text: String) -> void:
	_commit(text)


# --- Small parts --------------------------------------------------------------


func _row(text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 130 * _scale
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	_form.add_child(row)


func _note(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate.a = 0.75
	_form.add_child(label)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _text(value: String, action: Callable) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = value
	edit.max_length = 60
	var apply := func() -> void:
		var text := edit.text.strip_edges()
		if not text.is_empty() and text != value:
			action.call(text)
	edit.text_submitted.connect(func(_submitted: String) -> void: apply.call())
	edit.focus_exited.connect(apply)
	return edit


func _number(value: float, low: float, high: float, step: float, action: Callable) -> SpinBox:
	var box := SpinBox.new()
	box.min_value = low
	box.max_value = high
	box.step = step
	box.value = value
	box.value_changed.connect(action)
	return box


func _options(names: Array, current: int, action: Callable) -> OptionButton:
	var picker := OptionButton.new()
	for text: String in names:
		picker.add_item(text)
	picker.select(current)
	picker.item_selected.connect(action)
	return picker


func _color(record: Dictionary, key := "color") -> ColorPickerButton:
	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.color = record[key]
	picker.popup_closed.connect(func() -> void: change(record, key, picker.color))
	return picker


## Built-in terrain icons and a file of your own. The pressed one is what the game shows.
func _terrain_icon_row(record: Dictionary) -> void:
	var flow := HFlowContainer.new()
	var shown := MapData.terrain_icon(selected, record)
	for key: String in MapData.DEFAULT_TERRAINS:
		var file: String = MapData.TERRAIN_ICONS + key + ".svg"
		_picture_button(flow, file, file == shown, func() -> void:
			change(record, "icon", file)
			_rebuild_form())
	if shown.get_base_dir() + "/" != MapData.TERRAIN_ICONS:
		_picture_button(flow, shown, true, _rebuild_form)
	_button(flow, "Choose from file...", _ask_file.bind("icon", record))
	if record.get("icon", ""):
		_button(flow, "Automatic", func() -> void:
			change(record, "icon", "")
			_rebuild_form())
	_row("Icon", flow)


func _picture_button(flow: Control, file: String, on: bool, action: Callable) -> void:
	var button := Button.new()
	button.icon = load(file)
	button.expand_icon = true
	button.custom_minimum_size = Vector2(38, 38) * _scale
	button.toggle_mode = true
	button.button_pressed = on
	button.tooltip_text = file.get_file().get_basename()
	# The editor paints the icons of pressed buttons blue; a picture keeps its own colors.
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_color_override("icon_%s_color" % state, Color.WHITE)
	button.pressed.connect(action)
	flow.add_child(button)


func _icon_row(record: Dictionary) -> void:
	var flow := HFlowContainer.new()
	for file in ResourceLoader.list_directory(MapData.ICONS):
		if file.get_extension() != "svg":
			continue
		var button := Button.new()
		button.icon = load(MapData.ICONS + file)
		button.expand_icon = true
		button.custom_minimum_size = Vector2(38, 38) * _scale
		button.toggle_mode = true
		button.button_pressed = record["icon"] == MapData.ICONS + file
		button.tooltip_text = file.get_basename()
		button.pressed.connect(func() -> void: set_file("icon", MapData.ICONS + file))
		flow.add_child(button)
	_button(flow, "Choose from file...", _ask_file.bind("icon"))
	if not record["icon"].is_empty():
		_button(flow, "Remove", func() -> void: set_file("icon", ""))
	_row("Icon", flow)
