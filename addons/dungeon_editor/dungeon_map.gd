@tool
extends Control
## The rooms of a dungeon as they stand. Drag a room; its doors snap to those of the others.
## Wheel: closer / farther. Middle or right mouse button: move the map.
## With Shift: click for one more room, or draw a rectangle around several.

signal room_picked(number: int)
signal rooms_picked(numbers: Array[int])
## All rooms that were dragged, and how far.
signal rooms_moved(numbers: Array[int], by: Vector2i)
signal room_opened(number: int)
## A door that leads nowhere was clicked.
signal door_clicked(number: int, door: Vector2i)
## A place where two doors meet was clicked.
signal joint_clicked(joint: Dictionary)

const KEY := preload("res://mechanics/dungeon/pictures/key.svg")
const CRACK := preload("res://mechanics/dungeon/pictures/crack.svg")
const LOCK := preload("res://mechanics/dungeon/pictures/lock.svg")
const MiniRoom = preload("mini_room.gd")
## Doors closer than this many cells snap together.
const SNAP := 3.0

var plan: DungeonPlan
var look: DungeonDef
var selected := -1
## All selected rooms.
var many: Array[int] = []
## The rooms in the order a player sees them; empty: not shown.
var route := PackedInt32Array()
## Rooms with a problem.
var marks: Array[int] = []
var can_edit := true
var unit := 1.0
## Pixels of one cell.
var zoom := 14.0
## Where cell 0, 0 is.
var offset := Vector2.ZERO

## The rooms being dragged; empty: none.
var _dragged: Array[int] = []
var _drag_from := Vector2.ZERO
## How far they have been dragged.
var _drag_by := Vector2i.ZERO
## A rectangle around rooms, in pixels.
var _boxing := false
var _panning := false
var _over := Vector2(-1, -1)


func _init() -> void:
	clip_contents = true
	resized.connect(queue_redraw)


func area() -> Rect2:
	var result := Rect2()
	if plan:
		for i in plan.places.size():
			if plan.rooms[i]:
				var box := Rect2(plan.places[i].at, plan.rooms[i].size())
				result = box if result.size == Vector2.ZERO else result.merge(box)
	return result


## Shows the whole dungeon.
func fit() -> void:
	var all := area().grow(1.5)
	if all.size.x < 4.0 or size.x < 8.0:
		return
	zoom = clampf(minf(size.x / all.size.x, size.y / all.size.y), 3.0, 34.0 * unit)
	offset = size / 2.0 - all.get_center() * zoom
	queue_redraw()


func to_view(cell: Vector2) -> Vector2:
	return offset + cell * zoom


func _place_of(number: int) -> Vector2i:
	return plan.places[number].at + (_drag_by if _dragged.has(number) else Vector2i.ZERO)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#120e17"))
	if plan == null:
		return
	var order := range(plan.places.size())
	for number in _dragged:
		order.erase(number)
		order.append(number)
	for i: int in order:
		var room := plan.rooms[i]
		var at := to_view(_place_of(i))
		if room == null:
			draw_rect(Rect2(at, Vector2(5, 5) * zoom), Color("#e8493f"), false, 2.0 * unit)
			_words(at + Vector2(2.5, 2.5) * zoom, "missing: " + plan.places[i].room, Color("#ff8a80"))
			continue
		var open := room.doors if _dragged.has(i) and _dragged.size() == 1 else plan.open_doors(i)
		if zoom >= 9.0:
			DungeonPainter.draw_room(self, room, at, zoom, open, look)
			for thing: DungeonThing in room.things:
				if thing:
					DungeonPainter.draw_thing(self, room, thing, at + (Vector2(thing.at) + Vector2(0.5, 0.5)) * zoom, zoom)
		else:
			MiniRoom.paint(self, room, at, zoom)
		if plan.steps[i] < 0 or marks.has(i):
			for cell in room.cells():
				draw_rect(Rect2(at + Vector2(cell) * zoom, Vector2(zoom, zoom)), Color(0.9, 0.25, 0.2, 0.22))
		if plan.places[i].key:
			var side := maxf(zoom * 1.3, 20.0 * unit)
			var where := at + (Vector2(room.key_cell()) + Vector2(0.5, 0.5)) * zoom
			draw_circle(where, side * 0.62, Color(0.07, 0.05, 0.09, 0.8))
			draw_texture_rect(KEY, Rect2(where - Vector2(side, side) / 2.0, Vector2(side, side)), false, DungeonPlace.KEY_COLORS[plan.places[i].key])
	for i in many:
		if i < plan.rooms.size() and plan.rooms[i]:
			draw_rect(Rect2(to_view(_place_of(i)), Vector2(plan.rooms[i].size()) * zoom).grow(2.0 * unit), Color.WHITE if i == selected else Color(1, 1, 1, 0.7), false, 2.0 * unit)
	for joint in plan.joints:
		if _dragged.has(joint["a"]) != _dragged.has(joint["b"]):
			continue
		var middle := joint_middle(joint) + Vector2(_drag_by if _dragged.has(joint["a"]) else Vector2i.ZERO) * zoom
		if joint["lock"] == DungeonPlace.HIDDEN:
			var side := maxf(zoom * 1.2, 18.0 * unit)
			var box := Rect2(middle - Vector2(side, side) / 2.0, Vector2(side, side))
			draw_rect(box, DungeonPlace.KEY_COLORS[DungeonPlace.HIDDEN])
			draw_texture_rect(CRACK, box, false)
			draw_rect(box, Color("#2b2130"), false, 1.5 * unit)
		elif joint["lock"]:
			var side := maxf(zoom * 1.5, 20.0 * unit)
			draw_texture_rect(LOCK, Rect2(middle - Vector2(side, side) / 2.0, Vector2(side, side)), false, DungeonPlace.KEY_COLORS[joint["lock"]])
		elif can_edit:
			draw_circle(middle, 4.0 * unit, Color("#2b2130"))
			draw_circle(middle, 3.0 * unit, Color("#8fd07a"))
	if can_edit:
		for i in plan.places.size():
			for door in _free_doors(i):
				var middle := to_view(Vector2(_place_of(i) + door) + Vector2(0.5, 0.5))
				var big := _over.distance_to(middle) < 10.0 * unit
				draw_circle(middle, (8.0 if big else 6.0) * unit, Color("#2b2130"))
				draw_circle(middle, (6.5 if big else 4.5) * unit, Color("#f2d27a"))
				draw_line(middle - Vector2(3, 0) * unit, middle + Vector2(3, 0) * unit, Color("#2b2130"), 1.5 * unit)
				draw_line(middle - Vector2(0, 3) * unit, middle + Vector2(0, 3) * unit, Color("#2b2130"), 1.5 * unit)
	_draw_route()
	if _boxing:
		var box := Rect2(_drag_from, _over - _drag_from).abs()
		draw_rect(box, Color(0.5, 0.77, 0.94, 0.18))
		draw_rect(box, Color("#7fc4f0"), false, 1.5 * unit)
	for i in plan.places.size():
		if plan.rooms[i] and (i == selected or i == _place_at(_over)):
			_words(to_view(Vector2(_place_of(i)) + Vector2(plan.rooms[i].size().x / 2.0, 0)) - Vector2(0, 6 * unit), plan.title(i), Color.WHITE)


## A number in every room: the way of a player who looks everywhere.
func _draw_route() -> void:
	var last := Vector2.INF
	for i in route.size():
		var number := route[i]
		if number >= plan.places.size() or plan.rooms[number] == null:
			continue
		var middle := to_view(Vector2(_place_of(number)) + Vector2(plan.rooms[number].size()) / 2.0)
		if last != Vector2.INF:
			draw_line(last, middle, Color(1, 1, 1, 0.35), 2.0 * unit, true)
		last = middle
	for i in route.size():
		var number := route[i]
		if number >= plan.places.size() or plan.rooms[number] == null:
			continue
		var middle := to_view(Vector2(_place_of(number)) + Vector2(plan.rooms[number].size()) / 2.0)
		draw_circle(middle, 11.0 * unit, Color("#2b2130"))
		draw_circle(middle, 9.5 * unit, Color("#f4f1fa"))
		var font := get_theme_default_font()
		var letters := roundi(get_theme_default_font_size() * 0.85)
		var wide := font.get_string_size(str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
		draw_string(font, middle + Vector2(-wide / 2.0, letters * 0.36), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color("#2b2130"))


func joint_middle(joint: Dictionary) -> Vector2:
	var a: Vector2i = plan.places[joint["a"]].at + joint["door_a"]
	var b: Vector2i = plan.places[joint["b"]].at + joint["door_b"]
	return to_view((Vector2(a) + Vector2(b)) / 2.0 + Vector2(0.5, 0.5))


func _free_doors(number: int) -> Array[Vector2i]:
	if plan.rooms[number] == null:
		return []
	var open := plan.open_doors(number)
	return plan.rooms[number].doors.filter(func(door: Vector2i) -> bool: return plan.rooms[number].has_door(door) and not open.has(door))


func _words(at: Vector2, text: String, color: Color) -> void:
	var font := get_theme_default_font()
	var letters := roundi(get_theme_default_font_size() * 0.9)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	at.x -= wide / 2.0
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, roundi(5 * unit), Color("#2b2130"))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)


func _place_at(at: Vector2) -> int:
	if plan == null:
		return -1
	return plan.owner.get(Vector2i(((at - offset) / zoom).floor()), -1)


## How far these rooms go when they are let go here: to the nearest door that fits, otherwise where they are.
func snapped_move(numbers: Array[int], wish: Vector2) -> Vector2i:
	var best := Vector2i(wish.round())
	var closest := SNAP
	var taken: Dictionary[Vector2i, bool] = {}
	var own: Array[Vector2i] = []
	for i in plan.places.size():
		if plan.rooms[i]:
			for cell in plan.shelf.cells(plan.rooms[i]):
				if numbers.has(i):
					own.append(plan.places[i].at + cell)
				else:
					taken[plan.places[i].at + cell] = true
	for i in plan.places.size():
		if numbers.has(i) or plan.rooms[i] == null:
			continue
		var ways := plan.shelf.ways(plan.rooms[i])
		for number in numbers:
			if plan.rooms[number] == null:
				continue
			var mine := plan.shelf.ways(plan.rooms[number])
			for door: Vector2i in ways:
				for other: Vector2i in mine:
					if mine[other] != -ways[door]:
						continue
					var by: Vector2i = plan.places[i].at + door + ways[door] - plan.places[number].at - other
					var far := Vector2(by).distance_to(wish)
					if far < closest and own.all(func(cell: Vector2i) -> bool: return not taken.has(cell + by)):
						closest = far
						best = by
	return best


func _gui_input(event: InputEvent) -> void:
	if plan == null:
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					accept_event()
					var before: Vector2 = (event.position - offset) / zoom
					zoom = clampf(zoom * (1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 2.0, 60.0 * unit)
					offset = event.position - before * zoom
					queue_redraw()
			MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT:
				accept_event()
				_panning = event.pressed
			MOUSE_BUTTON_LEFT:
				accept_event()
				if event.pressed:
					_press(event.position, event.double_click, event.shift_pressed)
				elif _boxing:
					_boxing = false
					rooms_picked.emit(_rooms_in(Rect2(_drag_from, event.position - _drag_from).abs()))
					queue_redraw()
				elif _dragged:
					var numbers := _dragged
					var by := _drag_by
					_dragged = []
					_drag_by = Vector2i.ZERO
					if by:
						rooms_moved.emit(numbers, by)
					queue_redraw()
				_panning = _panning and event.pressed
	elif event is InputEventMouseMotion:
		_over = event.position
		if _panning:
			offset += event.relative
		elif _dragged:
			# A little shaking is not a move.
			if event.position.distance_to(_drag_from) > 4.0 * unit or _drag_by:
				_drag_by = snapped_move(_dragged, (event.position - _drag_from) / zoom)
		queue_redraw()


func _rooms_in(box: Rect2) -> Array[int]:
	var result: Array[int] = []
	for i in plan.places.size():
		if plan.rooms[i] and box.intersects(Rect2(to_view(plan.places[i].at), Vector2(plan.rooms[i].size()) * zoom)):
			result.append(i)
	return result


func _press(at: Vector2, twice: bool, shift: bool) -> void:
	if shift:
		var there := _place_at(at)
		if there < 0:
			_boxing = true
			_drag_from = at
			_over = at
		else:
			var now := many.duplicate()
			if now.has(there):
				now.erase(there)
			else:
				now.append(there)
			rooms_picked.emit(now)
		return
	if can_edit:
		for i in plan.places.size():
			for door in _free_doors(i):
				if to_view(Vector2(plan.places[i].at + door) + Vector2(0.5, 0.5)).distance_to(at) < 10.0 * unit:
					door_clicked.emit(i, door)
					return
		for joint in plan.joints:
			if joint_middle(joint).distance_to(at) < 11.0 * unit:
				joint_clicked.emit(joint)
				return
	var number := _place_at(at)
	if twice and number >= 0:
		room_opened.emit(number)
		return
	# Dragging one of several selected rooms takes all of them along.
	if number < 0 or not many.has(number):
		room_picked.emit(number)
	if number < 0:
		_panning = true
	elif can_edit:
		_dragged = [number]
		if many.has(number):
			_dragged = many.duplicate()
		_drag_from = at
		_drag_by = Vector2i.ZERO
