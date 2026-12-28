@tool
extends Control
## The 24 hours of a plan as a colored bar. Drag an edge to change a time, click a piece to select it,
## drag on the hours above to see where everybody is then.

signal stop_selected(number: int)
## A drag begins; the time of a stop is about to change.
signal move_started
signal stop_moved(number: int, hour: float)
signal move_ended
signal hour_picked(hour: float)

## Off: only shows and picks the hour; the times stay.
var can_move := true

const COLORS := ["#c9785d", "#6f9f6a", "#6a8fb8", "#b99a4f", "#9a78b5", "#5fa39c", "#b8708f", "#8a8f5a"]

var plan: DayPlan
var selected := -1
var hour := 8.0
var unit := 1.0
## Place -> color; the same place has the same color everywhere.
var colors := {}
var _dragged := -1
var _picking := false


func _init() -> void:
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	focus_mode = Control.FOCUS_NONE


func _top() -> float:
	return 20.0 * unit


func x_of(at: float) -> float:
	return at / 24.0 * size.x


func _hour_at(x: float) -> float:
	return clampf(roundf(x / maxf(size.x, 1.0) * 144.0) / 6.0, 0.0, 23.0 + 5.0 / 6.0)


func color_of(place: String) -> Color:
	if place == "":
		return Color("#555555")
	return colors.get_or_add(place, Color(COLORS[colors.size() % COLORS.size()]))


func _draw() -> void:
	var font := get_theme_default_font()
	var letters := roundi(get_theme_default_font_size() * 0.85)
	for at in range(0, 25, 2 if size.x > 520.0 * unit else 3):
		var text := "%02d" % (at % 24)
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
		draw_string(font, Vector2(clampf(x_of(at) - wide / 2.0, 0.0, size.x - wide), _top() - 5.0 * unit), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(1, 1, 1, 0.55))
	draw_rect(Rect2(0, _top(), size.x, size.y - _top()), Color(0, 0, 0, 0.3))
	if plan:
		var count := plan.stops.size()
		if count and plan.stops[0].at > 0.0:
			_piece(count - 1, 0.0, plan.stops[0].at, font, letters)
		for i in count:
			_piece(i, plan.stops[i].at, plan.stops[i + 1].at if i + 1 < count else 24.0, font, letters)
	var x := x_of(hour)
	draw_line(Vector2(x, _top() - 4.0 * unit), Vector2(x, size.y), Color.WHITE, 2.0 * unit)
	draw_colored_polygon([Vector2(x - 6 * unit, _top() - 10 * unit), Vector2(x + 6 * unit, _top() - 10 * unit), Vector2(x, _top() - 1 * unit)], Color.WHITE)


func _piece(number: int, from: float, to: float, font: Font, letters: int) -> void:
	var stop := plan.stops[number]
	var box := Rect2(x_of(from), _top(), x_of(to) - x_of(from), size.y - _top())
	var color := color_of(stop.place)
	draw_rect(box.grow_individual(-0.5, 0, -0.5, 0), color.darkened(0.45 if stop.inside else 0.1))
	if number == selected:
		draw_rect(box.grow(-1.0 * unit), Color.WHITE, false, 2.0 * unit)
	var room := box.size.x - 8.0 * unit
	if room > 16.0 * unit:
		var line := font.get_height(letters)
		var name_now := stop.place.get_file().capitalize() if stop.place else "?"
		draw_string(font, box.position + Vector2(5 * unit, 4 * unit + font.get_ascent(letters)), name_now, HORIZONTAL_ALIGNMENT_LEFT, room, letters, Color.WHITE)
		draw_string(font, box.position + Vector2(5 * unit, 4 * unit + line + font.get_ascent(letters)), DayStop.time_text(stop.at) + ("  " + MadeLists.title(CharacterLists.WAYS, stop.way) if stop.way else ""), HORIZONTAL_ALIGNMENT_LEFT, room, letters, Color(1, 1, 1, 0.7))


func _edge_at(at: Vector2) -> int:
	if plan and can_move and at.y >= _top():
		for i in plan.stops.size():
			if absf(x_of(plan.stops[i].at) - at.x) < 6.0 * unit:
				return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not event.pressed:
			if _dragged >= 0:
				move_ended.emit()
			_dragged = -1
			_picking = false
		elif event.position.y < _top():
			_picking = true
			_pick(event.position.x)
		else:
			_dragged = _edge_at(event.position)
			if _dragged >= 0:
				move_started.emit()
			elif plan and plan.stops:
				_pick(event.position.x)
				stop_selected.emit(plan.number_at(event.position.x / size.x * 24.0))
	elif event is InputEventMouseMotion:
		if _picking:
			_pick(event.position.x)
		elif _dragged >= 0 and plan and _dragged < plan.stops.size():
			var low := plan.stops[_dragged - 1].at + 1.0 / 6.0 if _dragged > 0 else 0.0
			var high := plan.stops[_dragged + 1].at - 1.0 / 6.0 if _dragged + 1 < plan.stops.size() else 23.0 + 5.0 / 6.0
			stop_moved.emit(_dragged, clampf(_hour_at(event.position.x), low, high))
			queue_redraw()
		mouse_default_cursor_shape = Control.CURSOR_HSIZE if _dragged >= 0 or _edge_at(event.position) >= 0 else Control.CURSOR_ARROW


func _pick(x: float) -> void:
	hour = _hour_at(x)
	hour_picked.emit(hour)
	queue_redraw()
