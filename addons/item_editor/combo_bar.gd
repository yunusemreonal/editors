@tool
extends Control
## The times of all moves of a weapon, one after the other: drawing back, striking, waiting.
## Click a move to choose it, drag it to another place, drag an edge to change its time.

signal picked(number: int)
signal move_started
signal time_changed(number: int, key: String, to: float)
signal move_ended
## A move was dragged to another place.
signal order_changed(from: int, to: int)

const KEYS := ["ready", "time", "rest"]
const COLORS := [Color("#d9a441"), Color("#d9534a"), Color("#5b86b8")]

## WeaponMove
var moves: Array[WeaponMove] = []
var chosen := -1
## Seconds of a strike and of the wait with a move that has × 1.
var strike_time := 0.14
var rest_time := 0.22
## What is played right now: [number, seconds]
var now := [-1, 0.0]
var unit := 1.0

var _dragged := []
var _whole := 0.0
## The move that is held with the mouse, and where; it only moves after a few pixels.
var _held := -1
var _held_from := 0.0
var _held_at := 0.0


func parts(of: WeaponMove) -> Array[float]:
	return [of.ready, strike_time * of.time, rest_time * of.rest]


## Seconds of a move.
func length(of: WeaponMove) -> float:
	var sum := 0.0
	for part in parts(of):
		sum += part
	return sum


func start_of(number: int) -> float:
	var sum := 0.0
	for i in number:
		sum += length(moves[i])
	return sum


func whole() -> float:
	return _whole if _dragged else maxf(start_of(moves.size()) * 1.06, 0.4)


func x_of(seconds: float) -> float:
	return seconds / whole() * size.x


func _top() -> float:
	return 18.0 * unit


func _draw() -> void:
	draw_rect(Rect2(0, _top(), size.x, size.y - _top()), Color(0, 0, 0, 0.3))
	var font := get_theme_default_font()
	var letters := roundi(get_theme_default_font_size() * 0.85)
	var step := 0.25 if whole() < 3.0 else 0.5
	for i in ceili(whole() / step):
		var text := "%.2f" % (i * step)
		if x_of(i * step) + 2 + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x <= size.x:
			draw_string(font, Vector2(x_of(i * step) + 2, _top() - 4 * unit), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(1, 1, 1, 0.45))
	for number in moves.size():
		var from := start_of(number)
		var box := Rect2(x_of(from), _top(), x_of(from + length(moves[number])) - x_of(from), size.y - _top())
		var at := from
		for i in 3:
			var part := parts(moves[number])[i]
			draw_rect(Rect2(x_of(at), _top(), x_of(at + part) - x_of(at), box.size.y).grow_individual(-0.5, 0, -0.5, 0), COLORS[i].darkened(0.0 if number == chosen or chosen < 0 else 0.45))
			at += part
		if box.size.x > 20 * unit:
			draw_string_outline(font, box.position + Vector2(5 * unit, 3 * unit + font.get_ascent(letters)), moves[number].name, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 8 * unit, letters, roundi(4 * unit), Color(0, 0, 0, 0.5))
			draw_string(font, box.position + Vector2(5 * unit, 3 * unit + font.get_ascent(letters)), moves[number].name, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 8 * unit, letters)
		draw_rect(box, Color.WHITE if number == chosen else Color(0, 0, 0, 0.6), false, 2.0 * unit if number == chosen else 1.0)
	if _is_carried():
		var gap := x_of(start_of(_gap_at(_held_at)))
		draw_line(Vector2(gap, _top() - 6 * unit), Vector2(gap, size.y), Color("#f2d27a"), 4 * unit)
	if now[0] >= 0 and now[0] < moves.size():
		var x := x_of(start_of(now[0]) + now[1])
		draw_line(Vector2(x, _top() - 3 * unit), Vector2(x, size.y), Color.WHITE, 2 * unit)


func _is_carried() -> bool:
	return _held >= 0 and moves.size() > 1 and absf(_held_at - _held_from) > 8.0 * unit


## The place between two moves that is closest: 0 is before the first one.
func _gap_at(x: float) -> int:
	var best := 0
	for number in moves.size() + 1:
		if absf(x_of(start_of(number)) - x) < absf(x_of(start_of(best)) - x):
			best = number
	return best


## [number of the move, part] whose end is here; [] if none.
func _edge_at(at: Vector2) -> Array:
	if at.y < _top():
		return []
	for number in range(moves.size() - 1, -1, -1):
		var end := start_of(number + 1)
		for part in [2, 1, 0]:
			if absf(x_of(end) - at.x) < 5.0 * unit:
				return [number, part]
			end -= parts(moves[number])[part]
	return []


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			var found := _edge_at(event.position)
			if found:
				_whole = whole()
				_dragged = found
				move_started.emit()
				return
			for number in moves.size():
				if event.position.x >= x_of(start_of(number)) and event.position.x < x_of(start_of(number + 1)):
					_held = number
					_held_from = event.position.x
					_held_at = event.position.x
					picked.emit(number)
					return
		elif _dragged:
			_dragged = []
			move_ended.emit()
		elif _held >= 0:
			var from := _held
			var to := _gap_at(_held_at)
			var is_carried := _is_carried()
			_held = -1
			# Taking it out moves everything behind it one place forward.
			if to > from:
				to -= 1
			if is_carried and to != from:
				order_changed.emit(from, to)
	elif event is InputEventMouseMotion:
		_held_at = event.position.x
		if _dragged:
			var of := moves[_dragged[0]]
			var before := start_of(_dragged[0])
			for i in int(_dragged[1]):
				before += parts(of)[i]
			var seconds := maxf(event.position.x / size.x * whole() - before, 0.0)
			match int(_dragged[1]):
				0:
					time_changed.emit(_dragged[0], "ready", snappedf(seconds, 0.01))
				1:
					time_changed.emit(_dragged[0], "time", maxf(snappedf(seconds / maxf(strike_time, 0.01), 0.05), 0.2))
				2:
					time_changed.emit(_dragged[0], "rest", maxf(snappedf(seconds / maxf(rest_time, 0.01), 0.05), 0.0))
		mouse_default_cursor_shape = Control.CURSOR_HSIZE if _dragged or _edge_at(event.position) else Control.CURSOR_MOVE if _is_carried() else Control.CURSOR_ARROW
	queue_redraw()
