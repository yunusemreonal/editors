@tool
## Large pixel drawing window. Left click paints, right click erases.
extends Window

const Pad = preload("kit_pad.gd")
const Looks = preload("kit_theme.gd")
const FOLDER := "res://ui/pictures/"
const Lists = preload("kit_lists.gd")
const Change = preload("kit_change.gd")
const ThemeLists = preload("theme_lists.gd")

var dock
var pad: Pad
var as_frame := false
var file_name: LineEdit
var saved_file := ""
var unit := 1.0
## Key of the palette shown.
var palette := ""
var _body: Control


func _init(owner_dock = null) -> void:
	dock = owner_dock
	title = "Draw pixels"
	transient = true
	exclusive = false
	wrap_controls = false
	close_requested.connect(hide)
	unit = EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0


## Opens a drawing. If file is set that picture is loaded; with as_frame the pink cut lines are shown.
func open(file := "", frame := false, cut: Array = []) -> void:
	as_frame = frame
	saved_file = file if file.begins_with(FOLDER) else ""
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
	var column := VBoxContainer.new()
	_body.add_child(column)
	var help := Label.new()
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.text = "Left click paints, right click erases. The bucket fills an area of the same color, the picker takes a color. Ctrl+Z undoes." + (" Drag the pink dots to where the corner decoration ends. The part in between stretches, the corners stay the same." if frame else "")
	column.add_child(help)
	pad = Pad.new()
	pad.unit = unit
	pad.frame = frame
	var start := _first_size("frame" if frame else "icon")
	var picture := Looks.picture(file)
	if picture and picture.get_width() <= 128 and picture.get_height() <= 128:
		start = picture.get_size()
	else:
		picture = null
	pad.cut = cut.duplicate() if cut.size() == 4 else ([4, 4, 4, 4] if frame else [0, 0, 0, 0])
	pad.start(start.x, start.y, picture)
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", roundi(12 * unit))
	column.add_child(middle)
	var left := ScrollContainer.new()
	left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	left.add_child(_tools())
	middle.add_child(left)
	middle.add_child(pad)
	middle.add_child(_side(file if picture else ""))
	title = "Draw pixels: " + ("frame" if frame else "icon")
	var screen := DisplayServer.screen_get_size()
	popup_centered(Vector2i(mini(roundi(1180 * unit), screen.x - 80), mini(roundi(780 * unit), screen.y - 120)))
	pad.grab_focus.call_deferred()


func _button(parent: Control, text: String, action: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _tools() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 210 * unit
	var tools := GridContainer.new()
	tools.columns = 2
	column.add_child(tools)
	var group := ButtonGroup.new()
	var buttons := {}
	for key: String in Pad.TOOLS:
		var button := _button(tools, Pad.TOOLS[key], func() -> void: pad.tool = key, {"pen": "B", "erase": "E", "fill": "G", "pick": "I", "line": "L", "rect": "R"}[key])
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = pad.tool == key
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons[key] = button
	pad.changed.connect(func() -> void:
		if is_instance_valid(buttons[pad.tool]):
			buttons[pad.tool].set_pressed_no_signal(true))
	for info: Array in [["Mirror left and right", "mirror_x"], ["Mirror top and bottom", "mirror_y"]]:
		var check := CheckBox.new()
		check.text = info[0]
		check.toggled.connect(func(on: bool) -> void:
			pad.set(info[1], on)
			pad.queue_redraw())
		column.add_child(check)
	var now := ColorPickerButton.new()
	now.color = pad.color
	now.custom_minimum_size.y = 32 * unit
	now.tooltip_text = "Current color; click to choose any color"
	now.color_changed.connect(func(color: Color) -> void: pad.color = color)
	pad.color_picked.connect(func(color: Color) -> void: now.color = color)
	column.add_child(now)
	var swatches := VBoxContainer.new()
	column.add_child(swatches)
	_fill_swatches(swatches, now)
	var last := [_colors_in(pad.image)]
	pad.changed.connect(func() -> void:
		var used := _colors_in(pad.image)
		if used.size() != last[0].size() or used.any(func(color: Color) -> bool: return color not in last[0]):
			last[0] = used
			_fill_swatches.call_deferred(swatches, now))
	var moves := HFlowContainer.new()
	column.add_child(moves)
	for info: Array in [["⇆", "flip_x", "Flip left to right"], ["⇅", "flip_y", "Flip upside down"], ["←", "left", "Shift left"], ["→", "right", "Shift right"], ["↑", "up", "Shift up"], ["↓", "down", "Shift down"]]:
		_button(moves, info[0], pad.shift.bind(info[1]), info[2])
	var line := HBoxContainer.new()
	column.add_child(line)
	_button(line, "Undo", pad.undo, "Ctrl+Z").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(line, "Clear", pad.clear).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return column


## The colors to click: a palette, the colors of the drawing and those of the theme.
func _fill_swatches(box: Control, now: ColorPickerButton) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var palettes := MadeLists.records(Lists.PALETTES).keys()
	var theme_colors: Array = MadeLists.records(ThemeLists.COLORS).keys().map(func(key: String) -> Color: return Color(Looks.value(dock.look, key), 1.0)) if dock else []
	if palettes.size() > 1:
		var pick := OptionButton.new()
		pick.clip_text = true
		pick.fit_to_longest_item = false
		pick.tooltip_text = "Palette; add your own in Definitions > Palettes"
		for key: String in palettes:
			pick.add_item(MadeLists.title(Lists.PALETTES, key))
		pick.select(maxi(palettes.find(palette), 0))
		pick.item_selected.connect(func(at: int) -> void:
			palette = palettes[at]
			_fill_swatches(box, now))
		box.add_child(pick)
	if palette not in palettes:
		palette = palettes[0]
	var colors: Array = MadeLists.value(Lists.PALETTES, palette, "colors")
	var in_drawing := _colors_in(pad.image)
	if colors.is_empty():
		colors = [Color.WHITE]
	for group_info: Array in [[MadeLists.title(Lists.PALETTES, palette), colors], ["In this drawing", in_drawing], ["Theme colors", theme_colors]]:
		if group_info[1].is_empty():
			continue
		var label := Label.new()
		label.text = group_info[0]
		label.modulate = Color(1, 1, 1, 0.65)
		box.add_child(label)
		var grid := GridContainer.new()
		grid.columns = 6
		box.add_child(grid)
		for paint: Color in group_info[1]:
			var swatch := Button.new()
			swatch.custom_minimum_size = Vector2(28, 24) * unit
			swatch.focus_mode = Control.FOCUS_NONE
			swatch.tooltip_text = "#" + paint.to_html(false)
			for state: String in ["normal", "hover", "pressed"]:
				var fill := StyleBoxFlat.new()
				fill.bg_color = paint
				fill.set_border_width_all(2 if state == "hover" else 1)
				fill.border_color = Color.WHITE if state == "hover" else Color(0, 0, 0, 0.6)
				swatch.add_theme_stylebox_override(state, fill)
			swatch.pressed.connect(func() -> void:
				pad.color = paint
				now.color = paint
				if pad.tool in ["erase", "pick"]:
					pad.tool = "pen"
					pad.changed.emit())
			if is_same(group_info[1], in_drawing):
				swatch.tooltip_text += "\nRight click: this color everywhere becomes the current color"
				swatch.gui_input.connect(func(event: InputEvent) -> void:
					if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
						pad.swap(paint, pad.color)
						_fill_swatches.call_deferred(box, now))
			grid.add_child(swatch)
	if in_drawing.size() > 1:
		_button(box, "Keep as a palette", func() -> void:
			palette = Change.put(Lists.PALETTES, {"name": "Colors of %s" % file_name.text, "colors": _colors_in(pad.image, 64)})
			_fill_swatches(box, now), "The colors of this drawing become a palette. Rename or change it in Definitions > Palettes.")


func _side(file: String) -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 290 * unit
	column.add_theme_constant_override("separation", roundi(8 * unit))
	var sizes := OptionButton.new()
	var canvases: Array = MadeLists.records(Lists.CANVASES).keys()
	var extents: Array = canvases.map(func(key: String) -> Vector2i: return _size_of(key))
	for key: String in canvases:
		sizes.add_item(MadeLists.title(Lists.CANVASES, key))
	var at := extents.find(pad.image.get_size())
	if at < 0:
		sizes.add_item("%d × %d" % [pad.image.get_width(), pad.image.get_height()])
		at = sizes.item_count - 1
	sizes.selected = at
	sizes.item_selected.connect(func(index: int) -> void:
		if index < extents.size():
			pad.resize_to(extents[index].x, extents[index].y))
	var size_line := HBoxContainer.new()
	var size_label := Label.new()
	size_label.text = "Size"
	size_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_line.add_child(size_label)
	size_line.add_child(sizes)
	column.add_child(size_line)
	var shown_label := Label.new()
	shown_label.text = "How it will look"
	shown_label.modulate = Color(1, 1, 1, 0.65)
	column.add_child(shown_label)
	var samples: Array[Control] = []
	if as_frame:
		for extent: Vector2 in [Vector2(270, 140), Vector2(170, 50)]:
			var sample := Panel.new()
			sample.custom_minimum_size = extent * unit
			sample.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			sample.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			column.add_child(sample)
			samples.append(sample)
	else:
		var line := HBoxContainer.new()
		column.add_child(line)
		for side_length: float in [16.0, 32.0, 64.0, 96.0]:
			var shown := TextureRect.new()
			shown.custom_minimum_size = Vector2.ONE * side_length * unit
			shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			shown.size_flags_vertical = Control.SIZE_SHRINK_END
			line.add_child(shown)
			samples.append(shown)
	var update := func() -> void:
		if as_frame:
			var factor := maxi(1, roundi(3 * unit))
			var big := pad.image.duplicate()
			big.resize(big.get_width() * factor, big.get_height() * factor, Image.INTERPOLATE_NEAREST)
			var box := StyleBoxTexture.new()
			box.texture = ImageTexture.create_from_image(big)
			for i in 4:
				box.set_texture_margin([SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM][i], pad.cut[i] * factor)
			for sample: Control in samples:
				sample.add_theme_stylebox_override("panel", box)
		else:
			var texture := ImageTexture.create_from_image(pad.image)
			for sample: Control in samples:
				sample.texture = texture
	pad.changed.connect(update)
	update.call()
	var name_line := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = "Name"
	name_line.add_child(name_label)
	file_name = LineEdit.new()
	file_name.text = file.get_file().get_basename() if file.begins_with(FOLDER) else ("frame" if as_frame else "icon")
	file_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_line.add_child(file_name)
	column.add_child(name_line)
	_button(column, "Save", func() -> void: await save())
	column.add_child(HSeparator.new())
	var then := Label.new()
	then.text = "Save and use:"
	then.modulate = Color(1, 1, 1, 0.65)
	column.add_child(then)
	var node: Node = dock.picked() if dock else null
	if not as_frame:
		if node is Button or node is TextureRect:
			_button(column, "Make it the icon of \"%s\"" % node.name, func() -> void:
				var target: String = await save()
				if target:
					dock.put_icon(target)
					hide())
		_button(column, "Add to the scene as a picture", func() -> void:
			var target: String = await save()
			if target:
				dock.add_part("picture", load(target))
				hide())
	else:
		if node is PanelContainer or node is Panel or node is Button:
			_button(column, "Make it the frame of \"%s\"" % node.name, func() -> void:
				var target: String = await save()
				if target:
					dock.put_frame(node, target, pad.cut.duplicate())
					hide())
		var line := HBoxContainer.new()
		column.add_child(line)
		var which := OptionButton.new()
		var parts: Array = MadeLists.records(ThemeLists.FRAMES).keys()
		for part: String in parts:
			which.add_item(MadeLists.title(ThemeLists.FRAMES, part))
		line.add_child(which)
		_button(line, "Make it a frame of the theme", func() -> void:
			var target: String = await save()
			if target:
				dock.put_theme_frame(parts[which.selected], target, pad.cut.duplicate())
				hide(), "Becomes the frame of all panels or all buttons")
	var tip := Label.new()
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.modulate = Color(1, 1, 1, 0.55)
	tip.text = "The drawing is saved as a PNG in res://ui/pictures/. It also shows up in the Icons tab."
	column.add_child(tip)
	return column


static func _size_of(key: String) -> Vector2i:
	return Vector2i(MadeLists.value(Lists.CANVASES, key, "width"), MadeLists.value(Lists.CANVASES, key, "height"))


## Size of a new icon or frame.
static func _first_size(kind: String) -> Vector2i:
	for key: String in MadeLists.records(Lists.CANVASES):
		if MadeLists.value(Lists.CANVASES, key, "start") == kind:
			return _size_of(key)
	return Vector2i(12, 12) if kind == "frame" else Vector2i(16, 16)


## Colors a picture already has, most used first.
static func _colors_in(image: Image, most := 12) -> Array:
	var count := {}
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if color.a > 0.1:
				count[color] = count.get(color, 0) + 1
	var result: Array = count.keys()
	result.sort_custom(func(one: Color, other: Color) -> bool: return count[one] > count[other])
	return result.slice(0, most)


## Saves the picture; returns the file path, or empty if it failed. Does not overwrite another drawing with the same name.
func save() -> String:
	var plain := ""
	for letter in file_name.text.strip_edges().to_lower():
		letter = {"ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ş": "s", "ü": "u"}.get(letter, letter)
		plain += letter if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") else "_"
	if plain.strip_edges().replace("_", "").is_empty():
		plain = "drawing"
	var target := FOLDER + plain + ".png"
	if target != saved_file and FileAccess.file_exists(target):
		var number := 2
		while FileAccess.file_exists("%s%s_%d.png" % [FOLDER, plain, number]):
			number += 1
		target = "%s%s_%d.png" % [FOLDER, plain, number]
	DirAccess.make_dir_recursive_absolute(FOLDER)
	if pad.image.save_png(ProjectSettings.globalize_path(target)) != OK:
		if dock:
			dock.note.emit("Could not save: " + target)
		return ""
	saved_file = target
	file_name.text = target.get_file().get_basename()
	if dock:
		await dock.picture_saved(target)
		dock.note.emit("Saved: " + target)
	return target
