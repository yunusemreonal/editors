@tool
extends Control
## The room being drawn. It only shows the room and says which cell the mouse is on; the screen does the rest.

signal pressed(cell: Vector2i, erase: bool, whole_box: bool)
signal dragged(cell: Vector2i)
signal released
signal key_pressed(event: InputEventKey)
signal picture_dropped(picture: Texture2D, cell: Vector2i)

## Empty cells around the room, so that it can be made larger by drawing over its edge.
const MARGIN := 3

var room: DungeonRoom
## While drawing, the empty cells are part of the room.
var grown := false
var selected: DungeonThing
## All selected things.
var many: Array[DungeonThing] = []
## The rectangle being drawn while selecting; no size: none.
var box := Rect2i()
## Lines in the middle, for drawing on both sides at once.
var mirror_x := false
var mirror_y := false
## Cells to mark, for example those with a problem.
var marks: Array[Vector2i] = []
## The look of the dungeon it is shown in; null: the usual one.
var look: DungeonDef
## A piece that is about to be put down follows the mouse.
var carried: Array[DungeonThing] = []
## Show where a door can be.
var show_door_spots := false
var unit := 1.0
var over := Vector2i(-1000, -1000)

var _down := false
var _panning := false
## Zoom and place chosen with the mouse.
var _closer := 1.0
var _shift := Vector2.ZERO


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	resized.connect(queue_redraw)
	mouse_exited.connect(func() -> void:
		over = Vector2i(-1000, -1000)
		queue_redraw())


## Shows the whole room.
func fit() -> void:
	_closer = 1.0
	_shift = Vector2.ZERO
	queue_redraw()


func cell_size() -> float:
	var all := _all_cells()
	return maxf(minf(size.x / all.x, size.y / all.y) * _closer, 4.0)


func zoom(by: float, at: Vector2) -> void:
	var before := (at - origin()) / cell_size()
	_closer = clampf(_closer * by, 0.5, 8.0)
	_shift += at - (origin() + before * cell_size())
	queue_redraw()


func _all_cells() -> Vector2:
	return Vector2(room.size() + (Vector2i.ZERO if grown else Vector2i.ONE * MARGIN * 2)) if room else Vector2.ONE


## Where the top left cell of the room is.
func origin() -> Vector2:
	var cell := cell_size()
	return _shift + (size - _all_cells() * cell) / 2.0 + (Vector2.ZERO if grown else Vector2(MARGIN, MARGIN) * cell)


func cell_at(at: Vector2) -> Vector2i:
	return Vector2i(((at - origin()) / cell_size()).floor())


func middle_of(cell: Vector2i) -> Vector2:
	return origin() + (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#120e17"))
	if room == null:
		return
	var cell := cell_size()
	var from := origin()
	DungeonPainter.draw_room(self, room, from, cell, room.doors, look)
	var whole := Vector2(room.size()) * cell
	var edge := Vector2.ZERO if grown else Vector2(MARGIN, MARGIN) * cell
	var line := Color(1, 1, 1, 0.06)
	for x in range(0, roundi(_all_cells().x) + 1):
		draw_line(from - edge + Vector2(x * cell, 0), from - edge + Vector2(x * cell, whole.y + edge.y * 2), line)
	for y in range(0, roundi(_all_cells().y) + 1):
		draw_line(from - edge + Vector2(0, y * cell), from - edge + Vector2(whole.x + edge.x * 2, y * cell), line)
	for door in room.doors:
		_draw_door(door, Color("#f2d27a") if room.has_door(door) else Color("#e8493f"))
	if show_door_spots:
		for at in room.cells():
			if room.cell(at) == DungeonRoom.WALL and not room.doors.has(at) and room.door_way(at):
				draw_circle(middle_of(at), cell * 0.14, Color("#f2d27a", 0.55))
	# Flat pictures lie below everything else.
	for flat: bool in [true, false]:
		for thing: DungeonThing in room.things:
			if thing and (thing.flat or thing.rules()["flat"]) == flat:
				DungeonPainter.draw_thing(self, room, thing, middle_of(thing.at), cell)
	_draw_links()
	for thing: DungeonThing in room.things:
		if thing == null:
			continue
		if thing.chance < 1.0:
			_words(middle_of(thing.at) + Vector2(0, cell * 0.5), "%d%%" % roundi(thing.chance * 100))
		if thing.does() == "enemy" and thing.wave > 1:
			var where := middle_of(thing.at) + Vector2(cell, -cell) * 0.32
			draw_circle(where, 9.0 * unit, Color("#2b2130"))
			draw_circle(where, 7.5 * unit, Color("#f2d27a"))
			_words(where + Vector2(0, 4.5 * unit), str(thing.wave))
	for at in marks:
		draw_rect(_box(at), Color("#ffb347"), false, 2.5 * unit)
	var whole_room := Rect2(from - edge, whole + edge * 2.0)
	if mirror_x:
		draw_dashed_line(Vector2(from.x + whole.x / 2.0, whole_room.position.y), Vector2(from.x + whole.x / 2.0, whole_room.end.y), Color("#7fc4f0"), 1.5 * unit, 6.0 * unit)
	if mirror_y:
		draw_dashed_line(Vector2(whole_room.position.x, from.y + whole.y / 2.0), Vector2(whole_room.end.x, from.y + whole.y / 2.0), Color("#7fc4f0"), 1.5 * unit, 6.0 * unit)
	for thing in many:
		if thing != selected and room.things.has(thing):
			draw_rect(_box(thing.at), Color(1, 1, 1, 0.8), false, 2.0 * unit)
	if box.size != Vector2i.ZERO:
		var drawn := Rect2(from + Vector2(box.position) * cell, Vector2(box.size) * cell)
		draw_rect(drawn, Color(0.5, 0.77, 0.94, 0.18))
		draw_rect(drawn, Color("#7fc4f0"), false, 1.5 * unit)
	if selected and room.things.has(selected):
		draw_rect(_box(selected.at), Color.WHITE, false, 2.0 * unit)
		var enemy := EnemyDef.read(selected.enemy) if selected.does() == "enemy" else null
		if enemy:
			draw_arc(middle_of(selected.at), enemy.sight / DungeonRoom.CELL * cell, 0, TAU, 64, Color(1, 1, 1, 0.35), 1.5 * unit, true)
	if over.x > -1000:
		for thing in carried:
			DungeonPainter.draw_thing(self, room, thing, middle_of(over + thing.at), cell)
		draw_rect(_box(over), Color(1, 1, 1, 0.5), false, 1.0 * unit)


## From each switch to the gates it opens, and between portals.
func _draw_links() -> void:
	var things := room.things.filter(func(thing: DungeonThing) -> bool: return thing != null and thing.does() in ["switch", "gate", "carry"])
	for thing: DungeonThing in things:
		for other: DungeonThing in things:
			if other.circuit == thing.circuit and (thing.does() == "switch" and other.does() == "gate" or thing.does() == "carry" and other.does() == "carry" and things.find(other) > things.find(thing)):
				draw_dashed_line(middle_of(thing.at), middle_of(other.at), Color(DungeonLists.circuit_color(thing.circuit), 0.8), 2.0 * unit, 6.0 * unit)


func _box(at: Vector2i) -> Rect2:
	return Rect2(origin() + Vector2(at) * cell_size(), Vector2.ONE * cell_size())


## An arrow that points out of the room.
func _draw_door(at: Vector2i, color: Color) -> void:
	var middle := middle_of(at)
	var cell := cell_size()
	draw_rect(_box(at).grow(-1.0), color, false, 2.0 * unit)
	var way := Vector2(room.door_way(at))
	if way:
		var side := way.orthogonal()
		draw_colored_polygon([middle + way * cell * 0.3, middle - way * cell * 0.1 + side * cell * 0.24, middle - way * cell * 0.1 - side * cell * 0.24], color)


func _words(at: Vector2, text: String) -> void:
	var font := get_theme_default_font()
	var letters := roundi(get_theme_default_font_size() * 0.8)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	draw_string_outline(font, at - Vector2(wide / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, roundi(4 * unit), Color("#2b2130"))
	draw_string(font, at - Vector2(wide / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)


func _gui_input(event: InputEvent) -> void:
	if room == null:
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				accept_event()
				if event.pressed and not _down:
					zoom(1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15, event.position)
			MOUSE_BUTTON_MIDDLE:
				accept_event()
				_panning = event.pressed
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				accept_event()
				if event.pressed and not _down:
					_down = true
					grab_focus()
					pressed.emit(cell_at(event.position), event.button_index == MOUSE_BUTTON_RIGHT, event.shift_pressed)
				elif not event.pressed and _down:
					_down = false
					released.emit()
	elif event is InputEventMouseMotion:
		if _panning:
			_shift += event.relative
			queue_redraw()
		var now := cell_at(event.position)
		if now != over:
			over = now
			if _down:
				dragged.emit(now)
			queue_redraw()
	elif event is InputEventKey and event.pressed:
		key_pressed.emit(event)


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	if room == null or _picture_in(data) == null:
		return false
	over = cell_at(at)
	queue_redraw()
	return room.cell(over) != DungeonRoom.NOTHING


func _drop_data(at: Vector2, data: Variant) -> void:
	picture_dropped.emit(_picture_in(data), cell_at(at))


static func _picture_in(data: Variant) -> Texture2D:
	return preload("res://addons/ui_kit/editor_screen.gd").dropped_picture(data)
