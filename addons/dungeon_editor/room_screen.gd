@tool
extends "res://addons/value_rows/value_screen.gd"
## The "Rooms" tab: draw a room cell by cell, put enemies, chests and doors in it, and try it in the game.
## Every room is one file in res://rooms/; changes are saved right away.

const Canvas = preload("room_canvas.gd")
const MiniRoom = preload("mini_room.gd")

enum Tool { SELECT, FLOOR, WALL, PIT, SPIKES, CRACKED, ERASE, DOOR, ENEMY, CHEST, POT, TORCH, SWITCH, GATE, ARROWS, SIGN, PICTURE, START, STAIRS }
## How the floor, walls... are drawn.
enum Way { BRUSH, BOX, FILL }

const TOOL_NAMES := ["Select", "Floor", "Wall", "Pit", "Spikes", "Cracked wall", "Erase", "Door", "Enemy", "Chest", "Pot", "Torch", "Switch", "Gate", "Arrows", "Sign", "Picture", "Start", "Stairs"]
const TOOL_TIPS := [
	"Click something to change it, drag it to move it. Drag over empty floor to select several; Ctrl+C, Ctrl+V, Delete.",
	"Walls grow around it by themselves.",
	"Walls inside the room.",
	"Nobody can walk here, but shots and flying enemies pass.",
	"Spikes that go up and down.",
	"Looks like a wall with a crack; the sword breaks it. For secret corners and shortcuts.",
	"Takes away whatever is there. The right mouse button does the same with every tool.",
	"Click on an outer wall. Another room can be joined here.",
	"Click on the floor to put the enemy there.",
	"What is in it can be chosen on the left.",
	"Breaks when it is hit; there may be a coin or a heart in it.",
	"Gives light. On a wall it hangs.",
	"Whoever steps on it opens the gates of its color. With a time it goes back up.",
	"Opens when all switches of its color are down, or when all enemies are dead.",
	"Click on a wall: a hole that shoots arrows into the room.",
	"Shows a text to whoever comes near.",
	"Any picture of yours: a table, bones, a carpet. You can also drag one in from the FileSystem.",
	"The player begins here.",
	"The way to the next dungeon.",
]
const CELLS := {Tool.FLOOR: DungeonRoom.FLOOR, Tool.WALL: DungeonRoom.WALL, Tool.PIT: DungeonRoom.PIT, Tool.SPIKES: DungeonRoom.SPIKES, Tool.CRACKED: DungeonRoom.CRACKED, Tool.ERASE: DungeonRoom.NOTHING}
const THINGS := {Tool.ENEMY: DungeonThing.Kind.ENEMY, Tool.CHEST: DungeonThing.Kind.CHEST, Tool.POT: DungeonThing.Kind.POT, Tool.TORCH: DungeonThing.Kind.TORCH, Tool.START: DungeonThing.Kind.START, Tool.STAIRS: DungeonThing.Kind.STAIRS,
	Tool.SWITCH: DungeonThing.Kind.SWITCH, Tool.GATE: DungeonThing.Kind.GATE, Tool.ARROWS: DungeonThing.Kind.ARROWS, Tool.SIGN: DungeonThing.Kind.SIGN, Tool.PICTURE: DungeonThing.Kind.PICTURE}
const DOOR := preload("res://mechanics/dungeon/pictures/door.svg")
const ARROW := preload("res://mechanics/dungeon/pictures/arrow.svg")
const Measure = preload("res://mechanics/enemies/fight_meter.gd")
## Shapes for a new room, inside the walls.
const SHAPES := {
	"Rectangle": ["       ", "       ", "       ", "       ", "       "],
	"Small": ["     ", "     ", "     "],
	"Large hall": ["             ", "             ", "             ", "             ", "             ", "             ", "             ", "             ", "             "],
	"Corridor": ["         ", "         "],
	"Tall corridor": ["  ", "  ", "  ", "  ", "  ", "  ", "  "],
	"Cross": ["###   ###", "###   ###", "         ", "         ", "         ", "###   ###", "###   ###"],
	"Corner": ["       ", "       ", "       ", "   ####", "   ####", "   ####"],
	"Round": ["##     ##", "#       #", "         ", "         ", "         ", "#       #", "##     ##"],
	"Pillars": ["         ", " #  #  # ", "         ", "         ", " #  #  # ", "         "],
	"Ring": ["         ", "         ", "  #####  ", "  #####  ", "  #####  ", "         ", "         "],
}

var tool := Tool.SELECT
## Enemy the Enemy tool puts down.
var enemy := ""
var selected: DungeonThing
## All selected things; "selected" is one of them.
var many: Array[DungeonThing] = []
var draws := Way.BRUSH
var mirror_x := false
var mirror_y := false
## Color of the next switch or gate.
var circuit := 1

var _list: VBoxContainer
var _form: VBoxContainer
var _new_name: LineEdit
var _new_shape: OptionButton
var _tools: HFlowContainer
var _put: HFlowContainer
var _enemy_row: HBoxContainer
var _canvas: Canvas
var _hint: Label
var _warnings: VBoxContainer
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


func folder() -> String:
	return DungeonRoom.FOLDER


func is_mine(file: Resource) -> bool:
	return file is DungeonRoom


func make_new(title: String) -> Resource:
	var made := DungeonRoom.new()
	made.name = title
	shape(made, SHAPES.keys()[maxi(_new_shape.selected, 0)])
	return made


## Gives the room one of the shapes, with a door in the middle of each side.
static func shape(room: DungeonRoom, which: String) -> void:
	var rows := PackedStringArray()
	for row: String in SHAPES[which]:
		rows.append(row.replace(" ", DungeonRoom.FLOOR).replace("#", DungeonRoom.NOTHING))
	room.rows = rows
	room.fit_walls()
	var middle := Vector2(room.size()) / 2.0 - Vector2(0.5, 0.5)
	for way in DungeonRoom.WAYS:
		var best := Vector2i(-1, -1)
		for at in room.cells():
			if room.door_way(at) == way and _is_outer(room, at, way) and (best.x < 0 or absf((Vector2(at) - middle).dot(Vector2(way).orthogonal())) < absf((Vector2(best) - middle).dot(Vector2(way).orthogonal())) - 0.01):
				best = at
		if best.x >= 0:
			room.doors.append(best)


static func _is_outer(room: DungeonRoom, at: Vector2i, way: Vector2i) -> bool:
	var next := at + way
	while Rect2i(Vector2i.ZERO, room.size()).has_point(next):
		if room.cell(next) != DungeonRoom.NOTHING:
			return false
		next += way
	return true


func _build(into: Control) -> void:
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", roundi(10 * unit))
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 250 * unit
	split.add_child(left)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New room"
	_new_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	left.add_child(_new_name)
	var row := HBoxContainer.new()
	left.add_child(row)
	_new_shape = options(SHAPES.keys(), 0, func(_at: int) -> void: pass)
	_new_shape.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_shape.clip_text = true
	_new_shape.tooltip_text = "Shape to begin with; it can be drawn over afterwards"
	row.add_child(_new_shape)
	button(row, "Add", _create_typed)
	# The list above, everything about the selected one below it; the rest of the screen is for drawing.
	var halves := VSplitContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(halves)
	_list = _scroll(halves)
	_form = _scroll(halves)
	_list.get_parent().size_flags_stretch_ratio = 0.6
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
	_canvas.custom_minimum_size = Vector2(240, 180) * unit
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.pressed.connect(begin)
	_canvas.dragged.connect(go_on)
	_canvas.released.connect(end)
	_canvas.key_pressed.connect(_on_key)
	_canvas.picture_dropped.connect(func(picture: Texture2D, at: Vector2i) -> void: add_picture(picture, at))
	middle.add_child(_canvas)
	_hint = label(middle, "", "dim")
	_warnings = VBoxContainer.new()
	_warnings.add_theme_constant_override("separation", 0)
	middle.add_child(_warnings)


func _scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(box)
	return box


func _create_typed() -> void:
	var title := _new_name.text.strip_edges()
	create(title if title else SHAPES.keys()[_new_shape.selected])
	_new_name.text = ""


func refresh() -> void:
	if not is_visible_in_tree():
		return
	read_values()
	_measure.forget()
	_enemies = EnemyDef.all()
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	var all := keys()
	if def == null and not all.is_empty():
		def = read(all[0])
	if enemy == "" or EnemyDef.read(enemy) == null:
		var enemies := EnemyDef.all().keys()
		enemy = enemies[0] if enemies else ""
	_fill_list()
	_build_all()


func select(key: String) -> void:
	_pick([])
	_canvas.fit()
	super(key)


func undo() -> void:
	_pick([])
	super()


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
	_canvas.show_door_spots = tool == Tool.DOOR
	_canvas.marks.clear()
	clear(_warnings)
	_hint.text = "%s: %s" % [TOOL_NAMES[tool], TOOL_TIPS[tool]]
	if def:
		for problem: Dictionary in def.problems():
			if problem["at"].x >= 0:
				_canvas.marks.append(problem["at"])
			label(_warnings, "⚠ " + problem["text"], "warning")
	_canvas.queue_redraw()
	_show_hard()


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
	clear(_list)
	for key in keys():
		var room: DungeonRoom = read(key)
		var item := button(_list, room.name, select.bind(key))
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.custom_minimum_size.y = 46 * unit
		item.toggle_mode = true
		item.button_pressed = room == def
		item.clip_text = true
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var box: StyleBox = item.get_theme_stylebox(state).duplicate()
			box.content_margin_left = 52 * unit
			item.add_theme_stylebox_override(state, box)
		var small := MiniRoom.new(room, 38 * unit)
		small.position = Vector2(7, 4) * unit
		small.size = Vector2(38, 38) * unit
		item.add_child(small)


# --- Tools --------------------------------------------------------------------


func _build_tools() -> void:
	clear(_tools)
	clear(_put)
	clear(_enemy_row)
	for i in TOOL_NAMES.size():
		_tool_button(_tools if i <= Tool.ERASE else _put, i)
		if i == Tool.SELECT:
			_tools.add_child(VSeparator.new())
	_tools.add_child(VSeparator.new())
	for one: Array in [[Way.BRUSH, "Edit", "Brush", "Cell by cell"], [Way.BOX, "Rectangle", "Box", "A whole rectangle; holding Shift does the same"], [Way.FILL, "Bucket", "Fill", "Everything that is joined and of the same kind"]]:
		_small(one[1], one[2], one[3], draws == one[0], func() -> void: draws = one[0])
	_tools.add_child(VSeparator.new())
	_small("MirrorX", "↔", "Draw on the left and right side at once", mirror_x, func() -> void: mirror_x = not mirror_x)
	_small("MirrorY", "↕", "Draw above and below at once", mirror_y, func() -> void: mirror_y = not mirror_y)
	_tools.add_child(VSeparator.new())
	button(_tools, "Show all", _canvas.fit, "Wheel: closer and farther. Middle mouse button: move.")
	button(_tools, "▶ In the game", try_in_game, "Starts the game with only this room")
	_enemy_row.visible = tool == Tool.ENEMY
	if tool == Tool.ENEMY:
		_enemy_row.add_child(caption("Puts down:"))
		_enemy_row.add_child(picker(enemy_list(), enemy, func(key: String) -> void:
			enemy = key
			_build_tools.call_deferred()))


func _tool_button(parent: Control, which: Tool) -> void:
	var item := button(parent, "", take_tool.bind(which), "%s\n%s" % [TOOL_NAMES[which], TOOL_TIPS[which]])
	item.toggle_mode = true
	item.button_pressed = tool == which
	item.custom_minimum_size = Vector2(36, 34) * unit
	item.expand_icon = true
	item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		item.add_theme_color_override("icon_%s_color" % state, Color.WHITE)
	match which:
		Tool.SELECT:
			item.icon = _editor_icon("ToolSelect")
		Tool.ERASE:
			item.icon = _editor_icon("Eraser")
		Tool.FLOOR:
			item.icon = DungeonPainter.FLOORS[0]
		Tool.WALL:
			item.icon = DungeonPainter.WALL_FRONT
		Tool.PIT:
			item.icon = DungeonPainter.PIT
		Tool.SPIKES:
			item.icon = DungeonPainter.SPIKES_UP
		Tool.CRACKED:
			item.icon = DungeonPainter.CRACK
		Tool.DOOR:
			item.icon = DOOR
		Tool.ENEMY:
			var foe := EnemyDef.read(enemy)
			item.icon = foe.picture if foe else null
		Tool.TORCH:
			item.icon = DungeonPainter.TORCH
		Tool.ARROWS:
			item.icon = ARROW
		_:
			item.icon = DungeonPainter.picture_of(THINGS[which])
	if item.icon == null:
		item.text = TOOL_NAMES[which]
	if which in [Tool.SELECT, Tool.ERASE]:
		item.expand_icon = false


func _small(icon: String, text: String, tip: String, on: bool, action: Callable) -> void:
	var item := button(_tools, "", func() -> void:
		action.call()
		_build_tools.call_deferred()
		_show_room(), "%s\n%s" % [text, tip])
	item.icon = _editor_icon(icon)
	item.text = "" if item.icon else text
	item.toggle_mode = true
	item.button_pressed = on
	item.custom_minimum_size.y = 34 * unit


static func _editor_icon(key: String) -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(key, "EditorIcons") if Engine.is_editor_hint() and EditorInterface.get_editor_theme().has_icon(key, "EditorIcons") else null


static func enemy_list() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var all := EnemyDef.all()
	for key in all:
		result.append({"key": key, "title": all[key].name, "group": "", "icon": all[key].picture})
	return result


func take_tool(which: Tool) -> void:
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
	_erasing = erase or tool == Tool.ERASE
	_moving = false
	_boxing = false
	_stroke_from = at
	_stroke_cell = at
	if _erasing and _take_away(at):
		_pick([])
	elif _erasing or CELLS.has(tool):
		# The empty cells around the room can be drawn on as well.
		def.set_area(Rect2i(Vector2i.ZERO, def.size()).grow(Canvas.MARGIN))
		_canvas.grown = true
		at += Vector2i.ONE * Canvas.MARGIN
		_whole_box = shift or draws == Way.BOX
		_stroke_from = at
		_rows_before = def.rows.duplicate()
		_stroke_cell = at
		if draws == Way.FILL and not shift:
			for twin in _twins(at):
				_fill(twin)
		else:
			_paint(at, at)
	elif tool == Tool.DOOR:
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
	elif THINGS.has(tool):
		_pick([])
		for twin in _twins(at):
			if twin == at or not tool in [Tool.START, Tool.STAIRS]:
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
		if draws != Way.FILL or _whole_box:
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
	return DungeonRoom.NOTHING if _erasing else CELLS[tool]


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
	match thing.kind:
		DungeonThing.Kind.TORCH, DungeonThing.Kind.PICTURE:
			return def.cell(at) != DungeonRoom.NOTHING
		DungeonThing.Kind.ARROWS:
			return def.cell(at) == DungeonRoom.WALL and def.arrow_way(at) != Vector2i.ZERO
	return def.cell(at) in [DungeonRoom.FLOOR, DungeonRoom.SPIKES, DungeonRoom.PIT]


func _can_move(by: Vector2i) -> bool:
	return many.all(func(thing: DungeonThing) -> bool:
		var there: DungeonThing = def.thing_at(thing.at + by)
		return _can_stand(thing, thing.at + by) and (there == null or many.has(there)))


func _add_thing(at: Vector2i) -> void:
	var made := DungeonThing.new()
	if tool == Tool.PICTURE and _last_picture:
		made = _last_picture.duplicate()
	made.kind = THINGS[tool]
	made.at = at
	if not _can_stand(made, at) or def.thing_at(at) or (tool == Tool.ENEMY and enemy == ""):
		return
	match tool:
		Tool.ENEMY:
			made.enemy = enemy
		Tool.CHEST:
			if ValueList.find("coins", values):
				var coins := ValueChange.new()
				coins.value = "coins"
				coins.amount = 10
				made.gives.append(coins)
		Tool.START:
			# There is only one.
			def.things = def.things.filter(func(thing: DungeonThing) -> bool: return thing.kind != DungeonThing.Kind.START)
		Tool.SWITCH:
			made.circuit = maxi(circuit, 1)
		Tool.GATE:
			made.circuit = circuit
		Tool.ARROWS:
			made.seconds = 1.5
		Tool.SIGN:
			made.text = "Beware!"
	def.things.append(made)
	many.append(made)
	selected = many[0]


func add_picture(picture: Texture2D, at: Vector2i) -> void:
	if def.thing_at(at):
		return
	remember()
	tool = Tool.PICTURE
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
				undo()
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
		take_tool(Tool.SELECT)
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
	var corner := _copied[0].at
	for thing in _copied:
		corner = corner.min(thing.at)
	remember()
	var made: Array[DungeonThing] = []
	for thing in _copied:
		var at := thing.at - corner + to
		if _can_stand(thing, at) and def.thing_at(at) == null and not (thing.kind == DungeonThing.Kind.START and def.count(DungeonThing.Kind.START)):
			var copy: DungeonThing = thing.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
			copy.at = at
			def.things.append(copy)
			made.append(copy)
	_pick(made)
	changed(true)


# --- Form ---------------------------------------------------------------------


func _build_form() -> void:
	clear(_form)
	if def == null:
		label(_form, "Choose a shape on the left and press Add.")
		return
	many.assign(many.filter(func(thing: DungeonThing) -> bool: return def.things.has(thing)))
	if many.size() > 1:
		_build_many()
		_form.add_child(HSeparator.new())
	elif selected and def.things.has(selected):
		_build_thing()
		_form.add_child(HSeparator.new())
	head_row(_form)
	_form.add_child(line(def, "name", "Name, for yourself"))
	_form.add_child(options(DungeonRoom.KIND_NAMES, def.kind, func(to: int) -> void:
		remember()
		def.kind = to
		changed()))
	label(_form, "Only random dungeons look at this: they begin with a first room and end with a last room.", "dim")
	var closes := CheckBox.new()
	closes.text = "Doors shut until all are dead"
	closes.tooltip_text = "When the player comes in, the doors shut. They open when no enemy is left."
	closes.button_pressed = def.closes
	closes.toggled.connect(func(on: bool) -> void:
		remember()
		def.closes = on
		changed())
	_form.add_child(closes)
	var row := HBoxContainer.new()
	_form.add_child(row)
	button(row, "Flip", _reshape.bind("flip"), "Left becomes right")
	button(row, "Turn", _reshape.bind("turn"), "A quarter to the right")
	row.add_child(caption("  %d × %d" % [def.size().x, def.size().y]))
	label(_form, _summary(), "dim")
	_hard = label(_form, "")
	_show_hard()
	var where := used_in(def.id())
	label(_form, "Used in: %s" % (", ".join(where) if where else "no dungeon yet"), "dim")


func _reshape(how: String) -> void:
	remember()
	def.call(how)
	changed(true)


## Enemies of the room, and how much there is to cut down.
func _summary() -> String:
	var number := 0.0
	var strength := 0.0
	for thing: DungeonThing in def.things:
		var foe := EnemyDef.read(thing.enemy) if thing and thing.kind == DungeonThing.Kind.ENEMY else null
		if foe:
			number += thing.chance
			strength += thing.chance * ceilf(foe.health / maxf(float(Store.start_value("sword_damage", 1)), 1.0))
	if number == 0.0:
		return "No enemies."
	return "Enemies: %s. About %d hits with the sword." % [ValueList.short(number), roundi(strength)]


## What the enemies here cost an average player.
func _show_hard() -> void:
	if not is_instance_valid(_hard) or def == null:
		return
	var waves: Array[Array] = def.waves()
	var lost := _measure.lost(waves, Measure.Trial.Skill.AVERAGE)
	_hard.text = "" if waves.is_empty() else "Fighting it out..." if lost < 0.0 else "An average player loses about %.1f of %d health to them." % [lost, int(_measure.numbers.get("health", 1))]
	_hard.modulate = Color(1, 0.6, 0.5) if lost >= float(_measure.numbers.get("health", 1)) else Color.WHITE


func _build_many() -> void:
	label(_form, "%d things selected" % many.size(), "title")
	var row := HFlowContainer.new()
	_form.add_child(row)
	button(row, "Copy", copy_things, "Ctrl+C; also for another room")
	button(row, "Remove", remove_things, "Delete key")
	if many.any(func(thing: DungeonThing) -> bool: return thing.kind == DungeonThing.Kind.ENEMY):
		_wave_row()
	_chance_row()


func _chance_row() -> void:
	var row := HBoxContainer.new()
	_form.add_child(row)
	row.add_child(caption("Is there in"))
	row.add_child(number_box(selected.chance * 100.0, 5, 100, 5, func(to: float) -> void:
		remember()
		for thing in many:
			thing.chance = clampf(to / 100.0, 0.0, 1.0)
		changed()))
	row.add_child(caption("% of the games"))


func _wave_row() -> void:
	var row := HBoxContainer.new()
	row.tooltip_text = "1 is there from the beginning. 2 comes when all of 1 are dead, and so on."
	_form.add_child(row)
	row.add_child(caption("Comes in wave"))
	row.add_child(number_box(selected.wave, 1, 20, 1, func(to: float) -> void:
		remember()
		for thing in many:
			thing.wave = int(to)
		changed()))


func _circuit_row(names: Array, first: int) -> void:
	var row := HBoxContainer.new()
	_form.add_child(row)
	row.add_child(caption("Color" if first else "Opens"))
	row.add_child(options(names, selected.circuit - first, func(to: int) -> void:
		remember()
		selected.circuit = to + first
		circuit = selected.circuit
		changed(true)))


func _build_thing() -> void:
	var what: String = DungeonThing.KIND_NAMES[selected.kind]
	label(_form, what, "title")
	match selected.kind:
		DungeonThing.Kind.ENEMY:
			_form.add_child(picker(enemy_list(), selected.enemy, func(key: String) -> void:
				remember()
				selected.enemy = key
				changed(true)))
			var foe := EnemyDef.read(selected.enemy)
			if foe:
				label(_form, "Health %d, speed %d. The circle shows how far it sees." % [foe.health, roundi(foe.speed)], "dim")
				_wave_row()
				button(_form, "Change this enemy", _open_enemy.bind(selected.enemy), "Opens it in the Enemies screen").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		DungeonThing.Kind.CHEST:
			label(_form, "When it is opened:", "dim")
			changes_box(_form, selected.gives)
		DungeonThing.Kind.SWITCH:
			_circuit_row(DungeonThing.CIRCUIT_NAMES.slice(1), 1)
			label(_form, "It opens the gates of the same color. If there are several switches of a color, all have to be down.", "dim")
			var back := number(selected, "seconds", 0, 60, 0.5, "Goes back after", "s")
			_form.add_child(back)
			label(_form, "0: it stays down.", "dim")
		DungeonThing.Kind.GATE:
			var names := DungeonThing.CIRCUIT_NAMES.duplicate()
			for i in range(1, names.size()):
				names[i] += " switch"
			_circuit_row(names, 0)
		DungeonThing.Kind.ARROWS:
			_form.add_child(number(selected, "seconds", 0.2, 30, 0.1, "An arrow every", "s"))
			label(_form, "Damage and speed are the same for all: game/values.tscn", "dim")
		DungeonThing.Kind.SIGN:
			_form.add_child(area(selected, "text", "What is written on it", 60))
		DungeonThing.Kind.PICTURE:
			_build_picture()
	if selected.kind != DungeonThing.Kind.START:
		_chance_row()
	button(_form, "Remove", remove_things, "Delete key").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _build_picture() -> void:
	_last_picture = selected
	var row := HBoxContainer.new()
	_form.add_child(row)
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(64, 64) * unit
	slot.icon = selected.picture
	slot.expand_icon = true
	slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.text = "" if slot.icon else "Drag a\npicture\nhere"
	slot.tooltip_text = "Drag a picture here from the FileSystem, or click to make one."
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		slot.add_theme_color_override("icon_%s_color" % state, Color.WHITE)
	var thing := selected
	var put := func(picture: Texture2D) -> void:
		remember()
		thing.picture = picture
		changed(true)
	slot.pressed.connect(func() -> void:
		var stand_in := IconTarget.new()
		stand_in.name = "Dungeon picture"
		stand_in.icon = thing.picture
		make_picture_for(stand_in, func() -> void: put.call(stand_in.icon)))
	slot.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return dropped_picture(data) != null,
		func(_at: Vector2, data: Variant) -> void: put.call(dropped_picture(data)))
	row.add_child(slot)
	var side := VBoxContainer.new()
	row.add_child(side)
	side.add_child(number(selected, "tall", 0.2, 6, 0.1, "Height", "cells"))
	for one: Array in [["solid", "Nobody walks through"], ["flat", "Lies on the floor"]]:
		var tick := CheckBox.new()
		tick.text = one[1]
		tick.button_pressed = selected.get(one[0])
		tick.toggled.connect(func(on: bool) -> void:
			remember()
			thing.set(one[0], on)
			changed())
		side.add_child(tick)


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
