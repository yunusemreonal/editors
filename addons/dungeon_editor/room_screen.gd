@tool
extends "dungeon_page.gd"
## The page "Rooms": draw a room cell by cell, put enemies, chests and doors in it, and try it in the game.
## Every room is one file in res://rooms/; changes are saved right away.
## What it can be drawn with and what can stand in it are lists: Definitions > Floor, walls, traps / Things in rooms.

const Canvas = preload("room_canvas.gd")
const Drafter = preload("room_drafter.gd")
const Fitter = preload("room_fitter.gd")

## How the floor, walls... are drawn.
enum Way { BRUSH, BOX, FILL, ALL }

const SELECT := "select"
const ERASE := "erase"
const DOOR := "door"
const CELL := "cell:"
const THING := "thing:"
const PIECE := "piece:"
const PLAIN_TOOLS := {
	SELECT: ["Select", "Click something to change it, drag it to move it. Drag over empty floor to select several; Ctrl+C, Ctrl+V, Delete."],
	ERASE: ["Erase", "Takes away whatever is there. The right mouse button does the same with every tool."],
	DOOR: ["Door", "Click on an outer wall. Another room can be joined here."],
}
const DOOR_PICTURE := preload("res://mechanics/dungeon/pictures/door.svg")

## func(key of the room): fill it on the page Room Maker.
var open_maker := Callable()

## "select", "erase", "door", "cell:pit", "thing:chest" or "piece:table_with_chairs"
var tool := SELECT
## Enemy the Enemy tool puts down.
var enemy := ""
var selected: DungeonThing
## All selected things; "selected" is one of them.
var many: Array[DungeonThing] = []
var draws := Way.BRUSH
var mirror_x := false
var mirror_y := false
## Color of the next switch or gate.
var circuit := ""

var _shown_list: VBoxContainer
var _shown_form: VBoxContainer
var _typed_name: LineEdit
var _new_shape: OptionButton
var _tools: HFlowContainer
var _put: HFlowContainer
var _enemy_row: HBoxContainer
var _canvas: Canvas
var _hint: Label
var _shown_problems: VBoxContainer
var _erasing := false
var _moving := false
var _whole_box := false
var _stroke_from := Vector2i.ZERO
var _rows_before := PackedStringArray()
var _stroke_cell := Vector2i.ZERO
var _before := ""
## Selecting with a rectangle.
var _boxing := false
var _copied: Array[DungeonThing] = []
## Copied for the next picture: size, solid, flat.
var _last_picture: DungeonThing
var _measure := Measure.new()
## Only held: a picture that nobody holds is gone right after it was drawn.
var _enemies := {}
var _hard: Label
## Only for looking: the room as it would be in a dungeon with this look.
var _look := DungeonDef.new()
## Waiting for the fights, to write the level.
var _wants_level := false


func folder() -> String:
	return DungeonRoom.FOLDER


func is_mine(file: Resource) -> bool:
	return file is DungeonRoom


func definitions_tab() -> String:
	return DungeonLists.THINGS["file"] if tool.begins_with(THING) else DungeonLists.CELLS["file"]


func make_new(title: String) -> Resource:
	var made := DungeonRoom.new()
	made.name = title
	shape(made, _shape_key())
	return made


func _shape_key() -> String:
	return str(_new_shape.get_selected_metadata()) if _new_shape.selected >= 0 else ""


## Gives the room one of the shapes, with a door in the middle of each side.
static func shape(room: DungeonRoom, which: String) -> void:
	var rows := PackedStringArray()
	for row: String in MadeLists.record(DungeonLists.SHAPES, which).get("rows", ["     ", "     ", "     "]):
		rows.append(row.replace(" ", ".").replace("#", " "))
	room.rows = rows
	room.fit_walls()
	for way in DungeonRoom.WAYS:
		var at := Drafter.outer_door(room, way)
		if at.x >= 0:
			room.doors.append(at)


func _build(into: Control) -> void:
	var split := HSplitContainer.new()
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 264 * unit
	split.add_child(left)
	_typed_name = LineEdit.new()
	_typed_name.placeholder_text = "New room"
	_typed_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	left.add_child(_typed_name)
	var row := HBoxContainer.new()
	left.add_child(row)
	_new_shape = OptionButton.new()
	_new_shape.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_shape.clip_text = true
	_new_shape.fit_to_longest_item = false
	_new_shape.tooltip_text = "Shape to begin with; it can be drawn over afterwards. Your own ones: \"Keep its shape...\""
	row.add_child(_new_shape)
	button(row, "Add", _create_typed)
	button(row, "Make...", func() -> void: open_maker.call(""), "The Room Maker thinks up whole rooms")
	var find_row := HBoxContainer.new()
	left.add_child(find_row)
	_search = LineEdit.new()
	_search.placeholder_text = "Search"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: _fill_list())
	find_row.add_child(_search)
	_group = OptionButton.new()
	_group.clip_text = true
	_group.fit_to_longest_item = false
	_group.custom_minimum_size.x = 100 * unit
	_group.item_selected.connect(func(_at: int) -> void: _fill_list())
	find_row.add_child(_group)
	# The list above, everything about the selected one below it; the rest of the screen is for drawing.
	var halves := VSplitContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(halves)
	_shown_list = scroll_box(halves)
	_shown_form = scroll_box(halves)
	_shown_list.get_parent().size_flags_stretch_ratio = 0.5
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(middle)
	_tools = HFlowContainer.new()
	middle.add_child(_tools)
	_put = HFlowContainer.new()
	middle.add_child(_put)
	_enemy_row = HBoxContainer.new()
	middle.add_child(_enemy_row)
	_canvas = Canvas.new()
	_canvas.unit = unit
	_canvas.look = _look
	_canvas.custom_minimum_size = Vector2(240, 180) * unit
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.pressed.connect(begin)
	_canvas.dragged.connect(go_on)
	_canvas.released.connect(end)
	_canvas.key_pressed.connect(_on_key)
	_canvas.picture_dropped.connect(func(picture: Texture2D, at: Vector2i) -> void: add_picture(picture, at))
	middle.add_child(_canvas)
	_hint = label(middle, "", "dim")
	_shown_problems = VBoxContainer.new()
	_shown_problems.add_theme_constant_override("separation", 0)
	middle.add_child(_shown_problems)


func _create_typed() -> void:
	var title := _typed_name.text.strip_edges()
	create(title if title else MadeLists.title(DungeonLists.SHAPES, _shape_key()))
	_typed_name.text = ""


func refresh() -> void:
	if not is_visible_in_tree():
		return
	DungeonLists.forget()
	read_values()
	_measure.forget()
	_enemies = EnemyDef.all()
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	var all := keys()
	if def == null and not all.is_empty():
		def = read(all[0])
	if enemy == "" or not _enemies.has(enemy):
		enemy = _enemies.keys()[0] if _enemies else ""
	if not _has_tool(tool):
		tool = SELECT
	_fill_choices()
	_fill_list()
	_build_all()


func _has_tool(which: String) -> bool:
	var key := which.get_slice(":", 1)
	if which.begins_with(CELL):
		return MadeLists.has(DungeonLists.CELLS, key)
	if which.begins_with(THING):
		return MadeLists.has(DungeonLists.THINGS, key)
	return MadeLists.has(DungeonLists.PIECES, key) if which.begins_with(PIECE) else PLAIN_TOOLS.has(which)


## The shapes and kinds that can be chosen; they are lists of the maker.
func _fill_choices() -> void:
	var now := _shape_key()
	_new_shape.clear()
	for key: String in MadeLists.records(DungeonLists.SHAPES):
		_new_shape.add_item(MadeLists.title(DungeonLists.SHAPES, key))
		_new_shape.set_item_metadata(-1, key)
		if key == now:
			_new_shape.select(_new_shape.item_count - 1)
	var wanted: String = _group.get_selected_metadata() if _group.selected > 0 else ""
	_group.clear()
	_group.add_item("All")
	_group.set_item_metadata(0, "")
	for key: String in MadeLists.records(DungeonLists.ROOM_KINDS):
		_group.add_item(MadeLists.title(DungeonLists.ROOM_KINDS, key))
		_group.set_item_metadata(-1, key)
		if key == wanted:
			_group.select(_group.item_count - 1)


func select(key: String) -> void:
	_pick([])
	_wants_level = false
	_canvas.fit()
	super(key)


func _step(from: Array[Resource], to: Array[Resource]) -> void:
	_pick([])
	super(from, to)


func _pick(things: Array[DungeonThing]) -> void:
	many = things
	selected = things[0] if things else null


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _measure.is_busy() and _measure.work(8):
		_show_hard()


func _on_changed(rebuild: bool) -> void:
	_fill_list()
	if rebuild:
		_build_all.call_deferred()
	else:
		_show_room()


func _build_all() -> void:
	_build_tools()
	_build_form()
	_show_room()


func _show_room() -> void:
	_canvas.room = def
	_canvas.selected = selected
	_canvas.many = many
	_canvas.mirror_x = mirror_x
	_canvas.mirror_y = mirror_y
	_canvas.show_door_spots = tool == DOOR
	_canvas.marks.clear()
	_canvas.carried.assign(from_records(_piece()) if tool.begins_with(PIECE) else [])
	clear(_shown_problems)
	_hint.text = "%s: %s" % [tool_name(tool), _about(tool)]
	if def:
		for problem: Dictionary in def.problems():
			if problem["at"].x >= 0:
				_canvas.marks.append(problem["at"])
			label(_shown_problems, "⚠ " + problem["text"], "warning")
	_canvas.queue_redraw()
	_show_hard()


func _piece() -> Array:
	return MadeLists.record(DungeonLists.PIECES, tool.trim_prefix(PIECE)).get("things", [])


## Names of the dungeons this room stands in.
static func used_in(key: String) -> PackedStringArray:
	var result := PackedStringArray()
	if DirAccess.dir_exists_absolute(DungeonDef.FOLDER):
		for file in ResourceLoader.list_directory(DungeonDef.FOLDER):
			var dungeon := load(DungeonDef.FOLDER + file) as DungeonDef if file.ends_with(".tres") else null
			if dungeon == null:
				continue
			if dungeon.mode == DungeonDef.Mode.RANDOM and dungeon.pool.get(key, 0.0) > 0.0 or dungeon.mode == DungeonDef.Mode.BY_HAND and dungeon.places.any(func(place: DungeonPlace) -> bool: return place and place.room == key):
				result.append(dungeon.name)
	return result


func _delete_note(key: String) -> String:
	var where := used_in(key)
	return "It is used in: %s." % ", ".join(where) if where else ""


func _fill_list() -> void:
	clear(_shown_list)
	var search := _search.text.strip_edges().to_lower()
	var wanted: String = _group.get_selected_metadata() if _group.selected > 0 else ""
	for key in keys():
		var room: DungeonRoom = read(key)
		if search and not room.name.to_lower().contains(search) and not key.contains(search) or wanted and room.kind != wanted:
			continue
		var item := button(_shown_list, room.name, select.bind(key), MadeLists.title(DungeonLists.ROOM_KINDS, room.kind) + (", level %d" % room.level if room.level else ""))
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.custom_minimum_size.y = 46 * unit
		item.toggle_mode = true
		item.button_pressed = room == def
		item.clip_text = true
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var box: StyleBox = item.get_theme_stylebox(state).duplicate()
			box.content_margin_left = 58 * unit
			item.add_theme_stylebox_override(state, box)
		var mark := ColorRect.new()
		mark.color = MadeLists.value(DungeonLists.ROOM_KINDS, room.kind, "color")
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.position = Vector2(4, 6) * unit
		mark.size = Vector2(4, 34) * unit
		item.add_child(mark)
		var small := MiniRoom.new(room, 38 * unit)
		small.position = Vector2(13, 4) * unit
		small.size = Vector2(38, 38) * unit
		item.add_child(small)


# --- Tools --------------------------------------------------------------------


func _build_tools() -> void:
	clear(_tools)
	clear(_put)
	clear(_enemy_row)
	for key: String in PLAIN_TOOLS:
		_tool_button(_tools, key)
	_tools.add_child(VSeparator.new())
	for key: String in MadeLists.records(DungeonLists.CELLS):
		_tool_button(_tools, CELL + key)
	_more_button(_tools, DungeonLists.CELLS, "Another kind of floor, wall or trap")
	_tools.add_child(VSeparator.new())
	for one: Array in [[Way.BRUSH, "Edit", "Brush", "Cell by cell"], [Way.BOX, "Rectangle", "Box", "A whole rectangle; holding Shift does the same"], [Way.FILL, "Bucket", "Fill", "Everything that is joined and of the same kind"], [Way.ALL, "Grid", "Everywhere", "Every cell of the kind that is clicked, in the whole room"]]:
		_small(one[1], one[2], one[3], draws == one[0], func() -> void: draws = one[0])
	_tools.add_child(VSeparator.new())
	_small("MirrorX", "↔", "Draw on the left and right side at once", mirror_x, func() -> void: mirror_x = not mirror_x)
	_small("MirrorY", "↕", "Draw above and below at once", mirror_y, func() -> void: mirror_y = not mirror_y)
	_tools.add_child(VSeparator.new())
	button(_tools, "Show all", _canvas.fit, "Wheel: closer and farther. Middle mouse button: move.")
	button(_tools, "▶ In the game", try_in_game, "Starts the game with only this room")
	for key: String in MadeLists.records(DungeonLists.THINGS):
		_tool_button(_put, THING + key)
	_more_button(_put, DungeonLists.THINGS, "Another kind of thing")
	_put.add_child(VSeparator.new())
	starts_menu(_put, "Pieces" if not tool.begins_with(PIECE) else MadeLists.title(DungeonLists.PIECES, tool.trim_prefix(PIECE)), DungeonLists.PIECES, Callable(), func(key: String) -> void: take_tool(PIECE + key))
	_put.get_child(-1).tooltip_text = "Several things put down with one click. To make one: select them in the room and choose \"Keep as a piece...\""
	_put.add_child(VSeparator.new())
	var seen_row := HBoxContainer.new()
	_put.add_child(seen_row)
	seen_row.add_child(caption("Seen as"))
	var seen := record_picker(DungeonLists.LOOKS, _look.look, func(key: String) -> void:
		_look.look = key
		_build_tools.call_deferred()
		_show_room())
	seen.tooltip_text = "Only for looking: rooms take the look of the dungeon they stand in, unless they have their own."
	seen.size_flags_horizontal = Control.SIZE_FILL
	seen_row.add_child(seen)
	_enemy_row.visible = tool.begins_with(THING) and _tool_does() == "enemy"
	if _enemy_row.visible:
		_enemy_row.add_child(caption("Puts down:"))
		_enemy_row.add_child(picker(enemy_list(), enemy, func(key: String) -> void:
			enemy = key
			_build_tools.call_deferred()))


## What the things do that this tool puts down.
func _tool_does() -> String:
	return DungeonLists.thing(tool.trim_prefix(THING))["does"] if tool.begins_with(THING) else ""


static func tool_name(which: String) -> String:
	var key := which.get_slice(":", 1)
	if which.begins_with(CELL):
		return MadeLists.title(DungeonLists.CELLS, key)
	if which.begins_with(THING):
		return MadeLists.title(DungeonLists.THINGS, key)
	return MadeLists.title(DungeonLists.PIECES, key) if which.begins_with(PIECE) else str(PLAIN_TOOLS[which][0])


static func _about(which: String) -> String:
	var key := which.get_slice(":", 1)
	for pair: Array in [[CELL, DungeonLists.CELLS], [THING, DungeonLists.THINGS], [PIECE, DungeonLists.PIECES]]:
		if which.begins_with(pair[0]):
			return MadeLists.value(pair[1], key, "about")
	return PLAIN_TOOLS[which][1]


func _tool_button(parent: Control, which: String) -> void:
	var item := button(parent, "", take_tool.bind(which), "%s\n%s" % [tool_name(which), _about(which)])
	item.toggle_mode = true
	item.button_pressed = tool == which
	item.custom_minimum_size = Vector2(36, 34) * unit
	item.expand_icon = true
	item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plain_icon(item)
	if which.begins_with(CELL):
		# As it lies in the room: turned, and on its ground.
		var rules := DungeonLists.cell(which.trim_prefix(CELL))
		var look := DungeonLook.of(_look, null)
		var view := Control.new()
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi(5 * unit))
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view.draw.connect(func() -> void:
			var box := Rect2(Vector2.ZERO, view.size)
			DungeonPainter.draw_ground(view, box, rules["looks"], look, Vector2i.ZERO, true)
			DungeonPainter.draw_cell(view, box, rules, Vector2i.ZERO, true))
		item.add_child(view)
		item.custom_minimum_size.x = 34 * unit
	else:
		item.icon = _tool_picture(which)
	if item.icon == null and not which.begins_with(CELL):
		item.text = tool_name(which)
	if which in [SELECT, ERASE]:
		item.expand_icon = false
	elif which.begins_with(CELL) or which.begins_with(THING):
		# Right click: change this kind.
		item.tooltip_text += "\nRight click: change it, for all rooms."
		item.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				open_definitions((DungeonLists.CELLS if which.begins_with(CELL) else DungeonLists.THINGS)["file"], which.get_slice(":", 1)))


func _tool_picture(which: String) -> Texture2D:
	var key := which.get_slice(":", 1)
	match which:
		SELECT:
			return editor_icon("ToolSelect")
		ERASE:
			return editor_icon("Eraser")
		DOOR:
			return DOOR_PICTURE
	if DungeonLists.thing(key)["does"] == "enemy":
		var foe := EnemyDef.read(enemy)
		return foe.picture if foe else null
	var rules := DungeonLists.thing(key)
	return rules["picture_wall"] if rules["picture_wall"] else rules["picture"]


func _more_button(parent: Control, list: Dictionary, tip: String) -> void:
	button(parent, "+", open_definitions.bind(list["file"]), tip + ". Ready-made ones are in Definitions > Templates.").custom_minimum_size.x = 30 * unit


func _small(icon: String, text: String, tip: String, on: bool, action: Callable) -> void:
	var item := button(_tools, "", func() -> void:
		action.call()
		_build_tools.call_deferred()
		_show_room(), "%s\n%s" % [text, tip])
	item.icon = editor_icon(icon)
	item.text = "" if item.icon else text
	item.toggle_mode = true
	item.button_pressed = on
	item.custom_minimum_size.y = 34 * unit


func take_tool(which: String) -> void:
	tool = which
	_build_tools.call_deferred()
	_show_room()


# --- Drawing ------------------------------------------------------------------


## The mouse went down on a cell. shift: a rectangle, or one more thing.
func begin(at: Vector2i, erase := false, shift := false) -> void:
	if def == null:
		return
	remember()
	_before = _state()
	_erasing = erase or tool == ERASE
	_moving = false
	_boxing = false
	_stroke_from = at
	_stroke_cell = at
	if _erasing and _take_away(at):
		_pick([])
	elif _erasing or tool.begins_with(CELL):
		# The empty cells around the room can be drawn on as well.
		def.set_area(Rect2i(Vector2i.ZERO, def.size()).grow(Canvas.MARGIN))
		_canvas.grown = true
		at += Vector2i.ONE * Canvas.MARGIN
		_whole_box = shift or draws == Way.BOX
		_stroke_from = at
		_rows_before = def.rows.duplicate()
		_stroke_cell = at
		if draws == Way.ALL and not shift:
			for twin in _twins(at):
				_change_all(def.cell(twin))
		elif draws == Way.FILL and not shift:
			for twin in _twins(at):
				_fill(twin)
		else:
			_paint(at, at)
	elif tool == DOOR:
		var has: bool = def.doors.has(at)
		for twin in _twins(at):
			if has:
				def.doors.erase(twin)
			elif def.door_way(twin) and not def.doors.has(twin):
				def.doors.append(twin)
	else:
		_begin_thing(at, shift)
	_show_room()


func _begin_thing(at: Vector2i, shift: bool) -> void:
	var found: DungeonThing = def.thing_at(at)
	if found and shift:
		if many.has(found):
			many.erase(found)
		else:
			many.append(found)
		_pick(many)
	elif found:
		if not many.has(found):
			_pick([found])
		selected = found
		_moving = true
	elif tool.begins_with(PIECE):
		_put_down(from_records(_piece()), at)
	elif tool.begins_with(THING):
		_pick([])
		for twin in _twins(at):
			if twin == at or not _tool_does() in ["start", "stairs"]:
				_add_thing(twin)
		_moving = selected != null and many.size() == 1
	else:
		if not shift:
			_pick([])
		_boxing = true


func go_on(at: Vector2i) -> void:
	if def == null:
		return
	if _canvas.grown:
		if draws in [Way.BRUSH, Way.BOX] or _whole_box:
			_paint(_stroke_cell, at)
		_stroke_cell = at
	elif _boxing:
		_canvas.box = Rect2i(_stroke_from, Vector2i.ONE).merge(Rect2i(at, Vector2i.ONE))
		var inside: Array[DungeonThing] = []
		for thing: DungeonThing in def.things:
			if _canvas.box.has_point(thing.at):
				inside.append(thing)
		_pick(inside)
	elif _moving and not _erasing:
		if _can_move(at - _stroke_cell):
			for thing in many:
				thing.at += at - _stroke_cell
			_stroke_cell = at
	_show_room()


func end() -> void:
	if def == null:
		return
	_boxing = false
	_canvas.box = Rect2i()
	if _canvas.grown:
		_canvas.grown = false
		def.fit_walls()
		def.trim()
		_drop_lost()
	if _state() == _before:
		_history.pop_back()
	changed(true)


## This cell and the ones opposite, if drawing on both sides is on.
func _twins(at: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = [at]
	if mirror_x:
		result.append(Vector2i(def.size().x - 1 - at.x, at.y))
	if mirror_y:
		for one in result.duplicate():
			result.append(Vector2i(one.x, def.size().y - 1 - one.y))
	var once: Array[Vector2i] = []
	for one in result:
		if not once.has(one):
			once.append(one)
	return once


## To see whether a click changed anything.
func _state() -> String:
	return str(def.rows, def.doors, def.things.map(func(thing: DungeonThing) -> Array: return [thing.kind, thing.at, thing.enemy]))


## Every cell from here to there; a fast mouse leaves no gaps.
func _paint(from: Vector2i, to: Vector2i) -> void:
	var cells: Array[Vector2i] = []
	if _whole_box:
		def.rows = _rows_before.duplicate()
		var box := Rect2i(_stroke_from, Vector2i.ONE).merge(Rect2i(to, Vector2i.ONE))
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				cells.append(Vector2i(x, y))
	else:
		var parts := maxi(maxi(absi(to.x - from.x), absi(to.y - from.y)), 1)
		for i in parts + 1:
			cells.append(Vector2i(Vector2(from).lerp(to, float(i) / parts).round()))
	for at in cells:
		for twin in _twins(at):
			def.set_cell(twin, _kind_now())


func _kind_now() -> String:
	return DungeonRoom.NOTHING if _erasing else tool.trim_prefix(CELL)


## Everything joined to this cell that is of the same kind. The dark around the room cannot be filled.
func _fill(from: Vector2i) -> void:
	var kind: String = def.cell(from)
	if kind == DungeonRoom.NOTHING or kind == _kind_now():
		return
	var open: Array[Vector2i] = [from]
	while open:
		var at: Vector2i = open.pop_back()
		if def.cell(at) != kind:
			continue
		def.set_cell(at, _kind_now())
		for way in DungeonRoom.WAYS:
			open.append(at + way)


## Every cell of this kind becomes the chosen one.
func _change_all(kind: String) -> void:
	if kind == DungeonRoom.NOTHING or kind == _kind_now():
		return
	for at: Vector2i in def.cells():
		if def.cell(at) == kind:
			def.set_cell(at, _kind_now())


## Removes the thing or door at this cell; false if there is none.
func _take_away(at: Vector2i) -> bool:
	var found := false
	for twin in _twins(at):
		var thing: DungeonThing = def.thing_at(twin)
		if thing:
			def.things.erase(thing)
			found = true
		elif def.doors.has(twin):
			def.doors.erase(twin)
			found = true
	return found


## Things and doors whose cell is gone.
func _drop_lost() -> void:
	def.things = def.things.filter(func(thing: DungeonThing) -> bool: return thing != null and def.cell(thing.at) != DungeonRoom.NOTHING)
	def.doors = def.doors.filter(func(at: Vector2i) -> bool: return def.door_way(at) != Vector2i.ZERO)


func _can_stand(thing: DungeonThing, at: Vector2i) -> bool:
	var kind: String = def.cell(at)
	match thing.rules()["where"]:
		"any":
			return kind != DungeonRoom.NOTHING
		"wall":
			return kind == DungeonRoom.WALL and def.arrow_way(at) != Vector2i.ZERO
	return kind != DungeonRoom.NOTHING and DungeonLists.cell(kind)["blocks"] != "all"


func _can_move(by: Vector2i) -> bool:
	return many.all(func(thing: DungeonThing) -> bool:
		var there: DungeonThing = def.thing_at(thing.at + by)
		return _can_stand(thing, thing.at + by) and (there == null or many.has(there)))


func _add_thing(at: Vector2i) -> void:
	var made := DungeonThing.new()
	if _tool_does() == "picture" and _last_picture:
		made = _last_picture.duplicate()
	made.kind = tool.trim_prefix(THING)
	made.at = at
	if not _can_stand(made, at) or def.thing_at(at) or (_tool_does() == "enemy" and enemy == ""):
		return
	match _tool_does():
		"enemy":
			made.enemy = enemy
		"start":
			# There is only one.
			def.things = def.things.filter(func(thing: DungeonThing) -> bool: return thing.does() != "start")
		"switch", "gate", "carry":
			made.circuit = _next_circuit(_tool_does())
	Starters.start_with(made)
	def.things.append(made)
	many.append(made)
	selected = many[0]


## The color used last; a switch cannot have one that opens by itself.
func _next_circuit(does: String) -> String:
	if MadeLists.has(DungeonLists.CIRCUITS, circuit) and (does != "switch" or MadeLists.value(DungeonLists.CIRCUITS, circuit, "when") != "dead"):
		return circuit
	for key: String in MadeLists.records(DungeonLists.CIRCUITS):
		if MadeLists.value(DungeonLists.CIRCUITS, key, "when") != "dead":
			return key
	return MadeLists.records(DungeonLists.CIRCUITS).keys()[0]


func add_picture(picture: Texture2D, at: Vector2i) -> void:
	if def.thing_at(at):
		return
	remember()
	var kinds := DungeonLists.things_that("picture")
	if kinds.is_empty():
		return
	tool = THING + kinds[0]
	_pick([])
	_add_thing(at)
	if selected:
		selected.picture = picture
		_last_picture = selected
	changed(true)


# --- Keys ---------------------------------------------------------------------


func _on_key(event: InputEventKey) -> void:
	if def == null or _canvas.grown:
		return
	var done := true
	if event.is_command_or_control_pressed():
		match event.keycode:
			KEY_Z:
				if event.shift_pressed:
					redo()
				else:
					undo()
			KEY_Y:
				redo()
			KEY_D:
				copy_things()
				paste_things()
			KEY_C:
				copy_things()
			KEY_X:
				copy_things()
				remove_things()
			KEY_V:
				paste_things()
			KEY_A:
				var all: Array[DungeonThing] = []
				all.assign(def.things)
				_pick(all)
				_build_all.call_deferred()
			_:
				done = false
	elif event.keycode == KEY_DELETE:
		remove_things()
	elif event.keycode == KEY_ESCAPE:
		_pick([])
		take_tool(SELECT)
		_build_form.call_deferred()
	else:
		done = false
	if done:
		_canvas.accept_event()


func remove_things() -> void:
	if many.is_empty():
		return
	remember()
	for thing in many:
		def.things.erase(thing)
	_pick([])
	changed(true)


## Also for another room.
func copy_things() -> void:
	if many.is_empty():
		return
	_copied.clear()
	for thing in many:
		_copied.append(thing.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL))


## At the mouse; those that do not fit there are left out.
func paste_things(to := Vector2i(-1000, -1000)) -> void:
	if _copied.is_empty():
		return
	if to.x <= -1000:
		to = _canvas.over if _canvas.over.x > -1000 else def.size() / 2
	remember()
	_put_down(_copied, to)
	changed(true)


## Copies of these things, with the corner of all of them at this cell; those that do not fit there are left out.
func _put_down(things: Array[DungeonThing], to: Vector2i) -> void:
	if things.is_empty():
		return
	var corner := things[0].at
	for thing in things:
		corner = corner.min(thing.at)
	var made: Array[DungeonThing] = []
	for thing in things:
		var at := thing.at - corner + to
		if _can_stand(thing, at) and def.thing_at(at) == null and not (thing.does() == "start" and def.count("start")):
			var copy: DungeonThing = thing.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
			copy.at = at
			def.things.append(copy)
			made.append(copy)
	_pick(made)


# --- Form ---------------------------------------------------------------------


func _build_form() -> void:
	clear(_shown_form)
	if def == null:
		label(_shown_form, "Choose a shape on the left and press Add, or let the Room Maker think of one.")
		return
	many.assign(many.filter(func(thing: DungeonThing) -> bool: return def.things.has(thing)))
	if many.size() > 1:
		_build_many()
		_shown_form.add_child(HSeparator.new())
	elif selected and def.things.has(selected):
		_build_thing()
		_shown_form.add_child(HSeparator.new())
	head_row(_shown_form)
	form(_shown_form, def, {
		"name": ["Name", func(box: Control, _title: String) -> void: box.add_child(line(def, "name", "Name, for yourself"))],
		"kind": ["Kind", _kind_row],
		"level": ["Level", _level_row],
		"look": ["Look", func(box: Control, title: String) -> void: titled(box, title, record_picker(DungeonLists.LOOKS, def.look, func(key: String) -> void:
			remember()
			def.look = key
			changed(), "(like the dungeon)"))],
		"closes": ["Doors", func(box: Control, _title: String) -> void: tick(box, def, "closes", "Doors shut until all are dead", "When the player comes in, the doors shut. They open when no enemy is left.")],
		"says": ["Says", func(box: Control, title: String) -> void:
			titled(box, title, line(def, "says", "Written when the player comes in the first time"))],
		"gives": ["Reward", _reward_box],
		"shape": ["Whole room", _shape_box],
		"facts": ["Enemies", _facts_box],
		"used": ["Used in", func(box: Control, title: String) -> void:
			var where := used_in(def.id())
			label(box, "%s: %s" % [title, ", ".join(where) if where else "no dungeon yet"], "dim")],
	})


func _kind_row(box: Control, title: String) -> void:
	var pick := record_picker(DungeonLists.ROOM_KINDS, def.kind, func(key: String) -> void:
		remember()
		def.kind = key
		changed())
	titled(box, title, pick)
	pick.tooltip_text = "Random dungeons look at this: a step asks for rooms of a kind."


func _level_row(box: Control, title: String) -> void:
	var row := HBoxContainer.new()
	var number_of := number_box(def.level, 0, DungeonRoom.LEVELS, 1, func(to: float) -> void:
		remember()
		def.level = int(to)
		changed())
	number_of.allow_greater = false
	number_of.tooltip_text = "How hard it is, 1 to 5; 0: not said. A random dungeon can keep the hard ones for later."
	row.add_child(number_of)
	button(row, "Measure", func() -> void:
		_wants_level = true
		_show_hard(), "Lets an average player fight the enemies of this room and writes what comes out")
	titled(box, title, row)


func _reward_box(box: Control, title: String) -> void:
	var inside := section(box, title, not def.gives.is_empty())
	label(inside, "Once all enemies are dead, or when the player comes in if there are none:", "dim")
	changes_box(inside, def.gives)


func _shape_box(box: Control, title: String) -> void:
	var inside := section(box, "%s, %d × %d" % [title, def.size().x, def.size().y], true)
	var row := HFlowContainer.new()
	inside.add_child(row)
	button(row, "Flip", _reshape.bind("flip"), "Left becomes right")
	button(row, "Turn", _reshape.bind("turn"), "A quarter to the right")
	button(row, "Fill it...", func() -> void: open_maker.call(def.id()), "The Room Maker puts enemies, traps and things into this room")
	button(row, "Decorate", decorate, "A few pictures from the list \"Decoration\"; press again for more")
	button(row, "Keep its shape...", keep_shape, "New rooms can then begin like this one, and the Room Maker uses it")
	button(row, "Take all out", take_all_out, "Removes every thing in it; walls and doors stay")


func _facts_box(box: Control, _title: String) -> void:
	label(box, _summary(), "dim")
	_hard = label(box, "")
	_show_hard()


func _reshape(how: String) -> void:
	remember()
	def.call(how)
	changed(true)


func decorate() -> void:
	remember()
	var one := Drafter.new()
	one.room = def
	one.dice.randomize()
	one.rules = {"look": def.look if def.look else _look.look}
	for door: Vector2i in def.doors:
		one._kept[def.behind(door)] = true
	one.decorate(3)
	changed(true)


## What the Room Maker has put into a copy of this room.
func take_filled(copy: DungeonRoom) -> void:
	remember()
	_pick([])
	def.legend = copy.legend
	def.rows = copy.rows.duplicate()
	def.things.assign(copy.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL).things)
	def.closes = copy.closes
	def.level = copy.level
	changed(true)


func take_all_out() -> void:
	remember()
	def.things.clear()
	_pick([])
	changed(true)


## The floor of this room as text; everything that is no wall counts as floor.
func shape_rows() -> Array:
	var rows := []
	for y in range(1, def.size().y - 1):
		var row := ""
		for x in range(1, def.size().x - 1):
			row += "#" if def.cell(Vector2i(x, y)) in [DungeonRoom.WALL, DungeonRoom.NOTHING] else " "
		rows.append(row)
	return rows


func keep_shape() -> void:
	ask_keep(DungeonLists.SHAPES, def.name, {"rows": shape_rows()})


## Enemies of the room, and how much there is to cut down.
func _summary() -> String:
	var number := 0.0
	var strength := 0.0
	for thing: DungeonThing in def.things:
		var foe := EnemyDef.read(thing.enemy) if thing and thing.does() == "enemy" else null
		if foe:
			number += thing.chance
			strength += thing.chance * ceilf(foe.health / maxf(float(Store.start_value("sword_damage", 1)), 1.0))
	if number == 0.0:
		return "No enemies."
	return "Enemies: %s. About %d hits with the sword." % [ValueList.short(number), roundi(strength)]


## What the enemies here cost an average player.
func _show_hard() -> void:
	if def == null:
		return
	var waves: Array[Array] = def.waves()
	var lost := _measure.lost(waves, Measure.Trial.judge())
	var health := float(_measure.numbers.get("health", 1))
	if _wants_level and (lost >= 0.0 or waves.is_empty()):
		_wants_level = false
		remember()
		def.level = Fitter.level_for(lost, health) if waves else 0
		changed(true)
	if not is_instance_valid(_hard):
		return
	_hard.text = "" if waves.is_empty() else "Fighting it out..." if lost < 0.0 else "An average player loses about %.1f of %d health to them." % [lost, int(health)]
	_hard.modulate = Color(1, 0.6, 0.5) if lost >= health * DungeonLists.limit("too_hard") else Color.WHITE


func _build_many() -> void:
	label(_shown_form, "%d things selected" % many.size(), "title")
	var row := HFlowContainer.new()
	_shown_form.add_child(row)
	button(row, "Copy", copy_things, "Ctrl+C; also for another room")
	button(row, "Keep as a piece...", func() -> void: ask_keep(DungeonLists.PIECES, "", {"things": as_records(many)}), "They can then be put down together with one click, in every room")
	button(row, "Remove", remove_things, "Delete key")
	if many.any(func(thing: DungeonThing) -> bool: return thing.does() == "enemy"):
		_wave_row(_shown_form, "Wave")
	if many.any(func(thing: DungeonThing) -> bool: return thing.does() in ["switch", "gate", "carry"]):
		_circuit_row(_shown_form, "Color")
	_chance_row(_shown_form, "How often")


func _chance_row(box: Control, title: String) -> void:
	var made := number_box(selected.chance * 100.0, 5, 100, 5, func(to: float) -> void:
		remember()
		for thing in many:
			thing.chance = clampf(to / 100.0, 0.0, 1.0)
		changed())
	made.suffix = "%"
	made.tooltip_text = "In how many of the games it is there"
	titled(box, title, made)


func _wave_row(box: Control, title: String) -> void:
	var made := number_box(selected.wave, 1, 20, 1, func(to: float) -> void:
		remember()
		for thing in many:
			thing.wave = int(to)
		changed())
	made.tooltip_text = "1 is there from the beginning. 2 comes when all of 1 are dead, and so on."
	titled(box, title, made)


func _circuit_row(box: Control, title: String) -> void:
	var now := selected if selected.does() in ["switch", "gate", "carry"] else many[many.find_custom(func(thing: DungeonThing) -> bool: return thing.does() in ["switch", "gate", "carry"])]
	titled(box, title, record_picker(DungeonLists.CIRCUITS, now.circuit, func(key: String) -> void:
		remember()
		for thing in many:
			thing.circuit = key
		circuit = key
		changed(true)))


func _build_thing() -> void:
	var does := selected.does()
	label(_shown_form, selected.title(), "title")
	var parts := {"what": ["What it is", _what_row]}
	match does:
		"enemy":
			parts["enemy"] = ["Enemy", _enemy_box]
			parts["wave"] = ["Wave", _wave_row]
		"chest":
			parts["price"] = ["Costs", _price_row]
			parts["gives"] = ["Gives", func(box: Control, _title: String) -> void:
				label(box, "To whoever opens it:", "dim")
				changes_box(box, selected.gives)]
		"breaks":
			parts["gives"] = ["Gives", func(box: Control, title: String) -> void:
				var inside := section(box, title + ", always", not selected.gives.is_empty())
				changes_box(inside, selected.gives)]
		"switch":
			parts["color"] = ["Color", _circuit_row]
			if not selected.rules()["toggles"]:
				parts["seconds"] = ["Goes back after", func(box: Control, title: String) -> void: number_row(box, title, selected, "seconds", 0, 60, 0.5, "s", "0: it stays down")]
		"gate", "carry":
			parts["color"] = ["Color", _circuit_row]
		"shoots":
			parts["seconds"] = ["One every", func(box: Control, title: String) -> void: number_row(box, title, selected, "seconds", 0.2, 30, 0.1, "s", "Damage, speed and everything else: right click on its tool")]
		"sign":
			parts["text"] = ["Text", func(box: Control, _title: String) -> void: box.add_child(area(selected, "text", "What is written on it", 60))]
	if does == "picture":
		parts["picture"] = ["Picture", _picture_box]
	elif does != "enemy":
		parts["picture"] = ["Picture", _own_look_box]
	if does != "start":
		parts["chance"] = ["How often", _chance_row]
	form(_shown_form, selected, parts)
	button(_shown_form, "Remove", remove_things, "Delete key").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _what_row(box: Control, title: String) -> void:
	titled(box, title, record_picker(DungeonLists.THINGS, selected.kind, func(key: String) -> void:
		remember()
		selected.kind = key
		if selected.does() == "enemy" and selected.enemy == "":
			selected.enemy = enemy
		changed(true)))


func _enemy_box(box: Control, title: String) -> void:
	titled(box, title, picker(enemy_list(), selected.enemy, func(key: String) -> void:
		remember()
		for thing in many:
			if thing.does() == "enemy":
				thing.enemy = key
		changed(true)))
	var foe := EnemyDef.read(selected.enemy)
	if foe:
		label(box, "Health %d, speed %d. The circle shows how far it sees." % [foe.health, roundi(foe.speed)], "dim")
		button(box, "Change this enemy", _open_enemy.bind(selected.enemy), "Opens it in the Enemies screen").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _price_row(box: Control, title: String) -> void:
	var made := number_box(selected.price(), 0, 100000, 1, func(to: float) -> void:
		remember()
		selected.costs = -1 if int(to) == int(selected.rules()["costs"]) else int(to)
		changed())
	made.suffix = "coins"
	titled(box, title, made)


## Its own picture and color instead of those of its kind.
func _own_look_box(box: Control, title: String) -> void:
	var inside := section(box, title, selected.picture != null or selected.color != Color.WHITE)
	var row := HBoxContainer.new()
	inside.add_child(row)
	picture_of(row, selected, "picture", "Own picture", 48.0)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(side)
	color_row(side, "Colored", selected)
	tick(side, selected, "flipped", "Left and right swapped")
	tick(side, selected, "solid", "Nobody walks through")


func _picture_box(box: Control, _title: String) -> void:
	_last_picture = selected
	var row := HBoxContainer.new()
	box.add_child(row)
	picture_of(row, selected, "picture", "Picture", 64.0)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(side)
	side.add_child(number(selected, "tall", 0.2, 6, 0.1, "Height", "cells"))
	tick(side, selected, "solid", "Nobody walks through")
	tick(side, selected, "flat", "Lies on the floor")
	tick(side, selected, "flipped", "Left and right swapped")
	color_row(box, "Colored", selected)
	starts_menu(box, "From the decoration", DungeonLists.DECOR, Callable(), func(key: String) -> void:
		var one := DungeonLists.whole(DungeonLists.DECOR, key)
		remember()
		selected.picture = one["picture"]
		for property in ["tall", "solid", "flat"]:
			selected.set(property, one[property])
		changed(true))
	button(box, "Keep as decoration...", func() -> void: ask_keep(DungeonLists.DECOR, "", {"picture": selected.picture, "tall": selected.tall, "solid": selected.solid, "flat": selected.flat}), "The Room Maker and \"Decorate\" can then use it").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _open_enemy(key: String) -> void:
	if not Engine.is_editor_hint():
		return
	for screen in EditorInterface.get_editor_main_screen().get_children():
		if screen.has_method("open_enemy"):
			EditorInterface.set_main_screen_editor("Enemies")
			screen.open_enemy(key)


func try_in_game() -> void:
	var scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if scene == "":
		OS.alert("The project has no main scene yet. Choose one in Project Settings > Application > Run.")
	elif def:
		play_with("TRY_ROOM", def.id(), scene)
