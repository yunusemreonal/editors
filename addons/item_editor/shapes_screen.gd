@tool
extends "res://addons/battle_rows/battle_screen.gd"
## The page "Shapes": draws the parts weapons are put together from. Heads, guards, ends of grips, what is on a head and
## the light around it. A shape that came with the editor can be changed, too: it is then taken apart into pieces.
## They are records of Lists.PARTS and can be chosen at once on the pages New weapon and Picture.

const Lists = preload("weapon_lists.gd")
const Drawer = preload("weapon_drawer.gd")
const Shapes = preload("weapon_shapes.gd")
const Canvas = preload("shape_canvas.gd")
const ItemSource = preload("item_source.gd")
const Change = preload("res://addons/ui_kit/kit_change.gd")
## What of the weapon is seen while drawing a part.
const ROOMS := {"head": Rect2(-7, 0, 38, 72), "guard": Rect2(-6, 36, 36, 24), "pommel": Rect2(1, 54, 22, 18), "mark": Rect2(-1, 8, 26, 40), "light": Rect2(4, 28, 16, 16)}
const WORDS := {
	"head": "Drawn for the longest weapon; shorter ones are made from it. The weapon points up.",
	"guard": "Between the head and the grip.", "pommel": "At the lower end of the grip.",
	"mark": "On the head, from 12 to 44. It is squeezed onto every head; \"Again every\" repeats it.",
	"light": "One single flame, spark or drop. Three to five of them stand around the head.",
}
## Pieces to add.
const NEW_PIECES := {
	"Blade": [[12, 4, 0, 0, 0, 0], [17, 14, 0, 0, 0, 0], [17, 46, 0, 0, 0, 0], [7, 46, 0, 0, 0, 0], [7, 14, 0, 0, 0, 0]],
	"Square": [[-5, -5, 0, 0, 0, 0], [5, -5, 0, 0, 0, 0], [5, 5, 0, 0, 0, 0], [-5, 5, 0, 0, 0, 0]],
	"Triangle": [[0, -6, 0, 0, 0, 0], [5, 5, 0, 0, 0, 0], [-5, 5, 0, 0, 0, 0]],
	"Diamond": [[0, -6, 0, 0, 0, 0], [4, 0, 0, 0, 0, 0], [0, 6, 0, 0, 0, 0], [-4, 0, 0, 0, 0, 0]],
	"Circle": [[0, -5, -2.76, 0, 2.76, 0], [5, 0, 0, -2.76, 0, 2.76], [0, 5, 2.76, 0, -2.76, 0], [-5, 0, 0, 2.76, 0, -2.76]],
	"Line": [[0, -6, 0, 0, 0, 0], [0, 6, 0, 0, 0, 0]],
}

var layer := "head"
## Key of the shape in Lists.PARTS.
var part := ""
var canvas: Canvas

var _look := {}
var _layers: HFlowContainer
var _shapes: VBoxContainer
var _rows_box: VBoxContainer
var _icon: TextureRect
var _held: TextureRect
var _help: Label
## [key, record] before each change.
var _past: Array[Array] = []
var _next: Array[Array] = []


func source() -> DefinitionSource:
	return ItemSource.new()


func definitions_tab() -> String:
	return Lists.PARTS["file"]


func _build(into: Control) -> void:
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", roundi(10 * unit))
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 176 * unit
	split.add_child(left)
	_layers = flow(left)
	_shapes = scroll_box(left)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(middle)
	canvas = Canvas.new()
	canvas.unit = unit
	canvas.custom_minimum_size = Vector2(200, 300) * unit
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.draw_with = _drawing
	canvas.change_started.connect(_begin)
	canvas.changed.connect(func(done: bool) -> void:
		_put(done)
		_show_preview())
	canvas.picked.connect(func() -> void: _build_form.call_deferred())
	middle.add_child(canvas)
	_help = label(middle, "Drag points. Double click an edge: a new point. Right click a point: it goes. Yellow dots bend the line; Alt: only one of them. Shift: without the grid.", "dim")
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 262 * unit
	split.add_child(right)
	var top := HBoxContainer.new()
	right.add_child(top)
	_icon = _box(top, Vector2(96, 96))
	_held = _box(top, Vector2(32, 96))
	_rows_box = scroll_box(right)


func _box(parent: Control, side: Vector2) -> TextureRect:
	var made := TextureRect.new()
	made.custom_minimum_size = side * unit
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(made)
	return made


func refresh() -> void:
	if not is_visible_in_tree():
		return
	if not MadeLists.has(Lists.PARTS, part):
		var some := Lists.parts(layer)
		part = some[0] if some else ""
	open_part(part)


## Shows a shape; "": the first one of its layer.
func open_part(key: String) -> void:
	part = key
	if MadeLists.has(Lists.PARTS, key):
		layer = MadeLists.value(Lists.PARTS, key, "layer")
		canvas.pieces = Drawer.taken_apart(key)
	else:
		canvas.pieces = []
	canvas.piece = 0 if canvas.pieces else -1
	canvas.point = -1
	_begin_look()
	canvas.room = ROOMS[layer]
	_build_list()
	_build_form()
	canvas.again(true)
	_show_preview()


## A weapon that shows this part well.
func _begin_look() -> void:
	_look = {"family": "Blade", "head": "blade_straight", "long": 1.0, "wide": 1.0, "guard": "guard_bar", "pommel": "pommel_ball", "mark": "mark_none", "light": "light_none"}.merged(Drawer.made_of(MadeLists.records(Lists.MATERIALS).keys()[mini(5, MadeLists.records(Lists.MATERIALS).size() - 1)]))
	if part:
		_look[layer] = part
		if layer == "head":
			_look["family"] = MadeLists.value(Lists.PARTS, part, "family")
	_look = Drawer.whole(_look)


## The inside of the SVG of the canvas. behind: the rest of the weapon.
func _drawing(behind: bool) -> String:
	if part == "":
		return ""
	if behind:
		if layer == "light":
			return ""
		var rest := ""
		for one: Array in Drawer.drawn(_look):
			if one[0] != layer and one[0] != "light" and not (layer == "head" and one[0] == "trim"):
				rest += one[1]
		return rest
	return Shapes.draw(canvas.pieces, Transform2D.IDENTITY, Drawer.paints(_look))


func _show_preview() -> void:
	var look := _look.merged({"light": "light_none"} if layer != "light" else {}, true)
	_icon.texture = Drawer.texture(Drawer.icon(look), 2.0)
	_held.texture = Drawer.texture(Drawer.held(look), 2.0)


# --- Changing and Undo --------------------------------------------------------


## Before a change. A shape that came with the editor becomes pieces now.
func _begin() -> void:
	_past.append([part, MadeLists.record(Lists.PARTS, part).duplicate(true)])
	if _past.size() > 60:
		_past.pop_front()
	_next.clear()


func _put(done: bool) -> void:
	var record: Dictionary = Change.own(Lists.PARTS).records[part]
	record["pieces"] = canvas.pieces
	if done:
		Change.save(Lists.PARTS)
		_build_list()
		_build_form.call_deferred()


func undo() -> void:
	_go(_past, _next)


func redo() -> void:
	_go(_next, _past)


func _go(from: Array[Array], to: Array[Array]) -> void:
	if from.is_empty():
		return
	var step: Array = from.pop_back()
	to.append([step[0], MadeLists.record(Lists.PARTS, step[0]).duplicate(true)])
	if step[1].is_empty():
		Change.erase(Lists.PARTS, step[0])
	else:
		Change.put(Lists.PARTS, step[1], step[0])
	open_part(step[0] if MadeLists.has(Lists.PARTS, step[0]) else "")
	refresh()


## Changes a piece with func(piece) and shows everything again.
func change_piece(what: Callable) -> void:
	_begin()
	what.call(canvas.here())
	canvas.again()
	_put(true)
	_show_preview()


func change_record(column: String, to: Variant) -> void:
	_begin()
	Change.set_in(Lists.PARTS, part, column, to)
	open_part(part)


## copy: the shape that is shown once more; otherwise one simple piece.
func new_shape(copy: bool) -> void:
	var record := {"name": "%s copy" % MadeLists.title(Lists.PARTS, part) if copy and part else "New shape", "layer": layer}
	if copy and part:
		record = MadeLists.record(Lists.PARTS, part).duplicate(true)
		record["name"] = MadeLists.title(Lists.PARTS, part) + " copy"
		record["pieces"] = Drawer.taken_apart(part)
		record.erase("draws")
	else:
		record["pieces"] = [_new_piece("Blade" if layer == "head" else "Diamond" if layer != "guard" else "Square")]
		if layer == "head":
			record["family"] = MadeLists.value(Lists.PARTS, part, "family") if part else MadeLists.records(Lists.FAMILIES).keys()[0]
	var key := Change.put(Lists.PARTS, record)
	_past.append([key, {}])
	_next.clear()
	open_part(key)


func _new_piece(shape: String) -> Dictionary:
	var middle := ROOMS[layer].get_center() as Vector2
	if layer == "pommel":
		middle.y = 66.0
	middle.x = 12.0
	var points: Array = NEW_PIECES[shape].map(func(p: Array) -> Array: return [p[0] + middle.x, p[1] + middle.y] + p.slice(2) if shape != "Blade" else p.duplicate())
	points = points.map(func(p: Array) -> Array: return p.map(func(number_now: Variant) -> float: return float(number_now)))
	var made := Shapes.piece(points, "glow" if layer in ["light", "mark"] else "trim" if layer in ["guard", "pommel"] else "metal")
	made["closed"] = shape != "Line"
	made["edge"] = layer not in ["light", "mark"]
	return made


# --- Lists --------------------------------------------------------------------


func _build_list() -> void:
	clear(_layers)
	for key: String in Lists.LAYERS:
		var made := button(_layers, Lists.LAYERS[key], func() -> void:
			layer = key
			open_part(Lists.parts(key)[0] if Lists.parts(key) else ""))
		made.toggle_mode = true
		made.button_pressed = key == layer
	clear(_shapes)
	var row := flow(_shapes)
	button(row, "+ New", new_shape.bind(false), "One simple piece to begin with")
	button(row, "+ Copy of this", new_shape.bind(true)).disabled = part == ""
	var groups: Array = MadeLists.records(Lists.FAMILIES).keys() if layer == "head" else [""]
	for family: String in groups:
		var mine := Lists.parts(layer, family)
		if mine.is_empty():
			continue
		if family:
			label(_shapes, MadeLists.title(Lists.FAMILIES, family), "dim")
		row = flow(_shapes)
		for key: String in mine:
			var made := button(row, "", open_part.bind(key), MadeLists.title(Lists.PARTS, key))
			made.icon = Drawer.texture(_face(key, family), 0.75 * unit)
			made.expand_icon = true
			made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			made.custom_minimum_size = Vector2(44, 44) * unit
			made.toggle_mode = true
			made.button_pressed = key == part
			plain_icon(made)


func _face(key: String, family: String) -> String:
	if layer == "head":
		return Drawer.icon({"family": family, "head": key, "mark": "mark_none"})
	var look := {"family": "Blade", "head": "blade_straight", "long": 1.0, "guard": "guard_bar", "mark": "mark_none", layer: key}
	match layer:
		"guard":
			return Drawer.piece(look, 36, 24)
		"pommel":
			return Drawer.piece(look, 48, 24)
	return Drawer.piece(look, 1, 32)


func _build_form() -> void:
	clear(_rows_box)
	var row := flow(_rows_box)
	button(row, "Undo", undo).disabled = _past.is_empty()
	button(row, "Redo", redo).disabled = _next.is_empty()
	if part == "":
		label(_rows_box, "There is no shape here yet. \"+ New\" makes one.", "dim")
		return
	button(row, "Delete", func() -> void:
		_begin()
		Change.erase(Lists.PARTS, part)
		part = ""
		refresh(), "Undo brings it back. Pictures that have it stay as they are.").modulate = Color(1, 0.6, 0.55)
	if Lists.PARTS["first"].has(part) and MadeLists.record(Lists.PARTS, part) != Lists.PARTS["first"][part]:
		button(row, "As it came", func() -> void:
			_begin()
			Change.put(Lists.PARTS, Lists.PARTS["first"][part].duplicate(true), part)
			open_part(part), "The shape that came with the editor")
	var title := LineEdit.new()
	title.text = MadeLists.title(Lists.PARTS, part)
	title.text_submitted.connect(func(text: String) -> void: change_record("name", text))
	title.focus_exited.connect(func() -> void:
		if is_instance_valid(title) and title.text != MadeLists.title(Lists.PARTS, part) and title.text.strip_edges():
			change_record("name", title.text))
	_rows_box.add_child(title)
	label(_rows_box, WORDS[layer], "dim")
	if layer == "head":
		titled(_rows_box, "Is held like", record_picker(Lists.FAMILIES, MadeLists.value(Lists.PARTS, part, "family"), func(key: String) -> void: change_record("family", key)))
	for column: Dictionary in Lists.PARTS["columns"]:
		if layer not in column.get("only", ["", []])[1] or column["key"] == "family":
			continue
		var now: Variant = MadeLists.value(Lists.PARTS, part, column["key"])
		var box: Control
		if column["type"] == "flag":
			var tick_box := CheckBox.new()
			tick_box.text = "yes"
			tick_box.button_pressed = now
			tick_box.toggled.connect(func(on: bool) -> void: change_record(column["key"], on))
			box = tick_box
		else:
			box = number_box(now, column["low"], column["high"], column["step"], func(to: float) -> void: change_record(column["key"], to))
		titled(_rows_box, column["title"], box).get_child(0).tooltip_text = column.get("tip", "")
	_build_pieces()


func _build_pieces() -> void:
	label(_rows_box, "Pieces, from back to front", "title")
	for i in canvas.pieces.size():
		var one: Dictionary = canvas.pieces[i]
		var row := HBoxContainer.new()
		_rows_box.add_child(row)
		var made := button(row, "%d  %s" % [i + 1, Shapes.PAINTS.get(one.get("paint", "metal"), "?")], func() -> void:
			canvas.piece = i
			canvas.point = -1
			canvas.queue_redraw()
			_build_form.call_deferred())
		made.icon = dot(Color(Drawer.paints(_look).get(one.get("paint", "metal"), "#ffffff")))
		made.alignment = HORIZONTAL_ALIGNMENT_LEFT
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made.toggle_mode = true
		made.button_pressed = i == canvas.piece
		plain_icon(made)
	var add := MenuButton.new()
	add.text = "+ Piece ▾"
	add.flat = false
	add.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for shape: String in NEW_PIECES:
		add.get_popup().add_item(shape)
	add.get_popup().index_pressed.connect(func(at: int) -> void: add_piece(NEW_PIECES.keys()[at]))
	_rows_box.add_child(add)
	var one := canvas.here()
	if one.is_empty():
		return
	label(_rows_box, "This piece", "title")
	var at := canvas.piece
	var row := flow(_rows_box)
	button(row, "Back", move_piece.bind(at - 1), "Further back").disabled = at == 0
	button(row, "Front", move_piece.bind(at + 1), "Further to the front").disabled = at == canvas.pieces.size() - 1
	button(row, "Copy", copy_piece, "The same once more")
	button(row, "Remove", remove_piece)
	titled(_rows_box, "Paint", _narrow(Shapes.PAINTS.values(), Shapes.PAINTS.keys().find(one.get("paint", "metal")), func(at: int) -> void: change_piece(func(to: Dictionary) -> void: to["paint"] = Shapes.PAINTS.keys()[at])))
	titled(_rows_box, "Mirrored", _narrow(Shapes.MIRRORS.values(), Shapes.MIRRORS.keys().find(one.get("mirror", "")), func(at: int) -> void: change_piece(func(to: Dictionary) -> void: to["mirror"] = Shapes.MIRRORS.keys()[at])))
	_flag("Outline", one.get("edge", true), "edge")
	_flag("Filled", one.get("closed", true), "closed")
	if not one.get("closed", true):
		titled(_rows_box, "Width of the line", number_box(one.get("wide", 2.0), 0.2, 20, 0.1, func(to: float) -> void: change_piece(func(which: Dictionary) -> void: which["wide"] = to)))
	if canvas.point >= 0:
		row = flow(_rows_box)
		row.add_child(caption("Point %d" % (canvas.point + 1)))
		button(row, "Make it a corner" if canvas.is_round() else "Make it round", func() -> void: canvas.set_round(not canvas.is_round()))
		button(row, "Remove it", canvas.remove_point)


func _narrow(names: Array, at: int, picked: Callable) -> OptionButton:
	var made := options(names, at, picked)
	made.fit_to_longest_item = false
	made.clip_text = true
	made.custom_minimum_size.x = 100 * unit
	return made


func _flag(text: String, on: bool, key: String) -> void:
	var made := CheckBox.new()
	made.text = "yes"
	made.button_pressed = on
	made.toggled.connect(func(to: bool) -> void: change_piece(func(which: Dictionary) -> void: which[key] = to))
	titled(_rows_box, text, made)


## func() changes canvas.pieces; then everything is shown again.
func _change_pieces(what: Callable) -> void:
	_begin()
	what.call()
	canvas.point = -1
	canvas.again()
	_put(true)
	_show_preview()


func move_piece(to: int) -> void:
	_change_pieces(func() -> void:
		canvas.pieces.insert(to, canvas.pieces.pop_at(canvas.piece))
		canvas.piece = to)


func copy_piece() -> void:
	_change_pieces(func() -> void:
		canvas.pieces.insert(canvas.piece + 1, canvas.here().duplicate(true))
		canvas.piece += 1)


func remove_piece() -> void:
	_change_pieces(func() -> void:
		canvas.pieces.remove_at(canvas.piece)
		canvas.piece = mini(canvas.piece, canvas.pieces.size() - 1))


func add_piece(shape: String) -> void:
	_change_pieces(func() -> void:
		canvas.pieces.append(_new_piece(shape))
		canvas.piece = canvas.pieces.size() - 1)
