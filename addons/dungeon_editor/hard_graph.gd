@tool
extends Control
## How hard the dungeon is, room by room in the order a player sees them.
## One column per room: how much health the player comes in with, and how much of it is lost there.

signal room_picked(number: int)

const LEFT_COLOR := Color("#3987e5")
const LOST_COLOR := Color("#e34948")
const QUIET := Color("#a59fb3")

## [{place, title, before, lost (-1: not known yet), found, falls, foes}]
var rooms: Array[Dictionary] = []
## The top of the scale.
var most := 1.0
var selected := -1
var unit := 1.0

var _over := -1


func _init() -> void:
	custom_minimum_size = Vector2(120, 110)
	clip_contents = true
	resized.connect(queue_redraw)
	mouse_exited.connect(_forget_mouse)


func _forget_mouse() -> void:
	_over = -1
	queue_redraw()


func _plot() -> Rect2:
	return Rect2(Vector2(30, 24) * unit, size - Vector2(38, 44) * unit)


func _wide() -> float:
	return minf(_plot().size.x / maxi(rooms.size(), 1), 64.0 * unit)


func _column_at(at: Vector2) -> int:
	var number := floori((at.x - _plot().position.x) / _wide())
	return number if number >= 0 and number < rooms.size() else -1


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#17131f"))
	var plot := _plot()
	var line := maxf(unit, 1.0)
	for part: float in [0.0, 0.5, 1.0]:
		var y := plot.end.y - plot.size.y * part
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color(1, 1, 1, 0.22 if part == 0.0 else 0.08), line)
		_words(Vector2(plot.position.x - 6 * unit, y + 4 * unit), str(snappedf(most * part, 0.5)), QUIET, 1)
	_legend()
	var wide := _wide()
	var thick := minf(wide * 0.62, 24.0 * unit)
	var gap := 2.0 * unit
	for i in rooms.size():
		var room := rooms[i]
		var middle := plot.position.x + (i + 0.5) * wide
		if room["place"] == selected or i == _over:
			draw_rect(Rect2(middle - wide / 2.0, plot.position.y, wide, size.y - plot.position.y), Color(1, 1, 1, 0.12 if room["place"] == selected else 0.06))
		_words(Vector2(middle, plot.end.y + 15 * unit), str(i + 1), Color.WHITE if room["place"] == selected else QUIET)
		if room["lost"] < 0.0:
			_words(Vector2(middle, plot.end.y - 6 * unit), "...", QUIET)
			continue
		var before: float = room["before"]
		var lost := minf(room["lost"], before)
		var left := before - lost
		var scale_y := plot.size.y / most
		if left * scale_y > 1.0:
			_column(middle, plot.end.y, left * scale_y, thick, LEFT_COLOR, lost * scale_y < 1.0)
		if lost * scale_y >= 1.0:
			var foot := plot.end.y - left * scale_y - (gap if left * scale_y > 1.0 else 0.0)
			_column(middle, foot, maxf(lost * scale_y - gap, gap), thick, LOST_COLOR, true)
		if room["falls"]:
			_words(Vector2(middle, plot.end.y - before * scale_y - 5 * unit), "falls", Color.WHITE)
	if _over >= 0 and _over < rooms.size():
		_tip(rooms[_over], plot.position.x + (_over + 0.5) * wide)


func _column(middle: float, foot: float, tall: float, thick: float, color: Color, rounded: bool) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	if rounded:
		var corner := roundi(minf(4.0 * unit, tall))
		box.corner_radius_top_left = corner
		box.corner_radius_top_right = corner
	draw_style_box(box, Rect2(middle - thick / 2.0, foot - tall, thick, tall))


func _legend() -> void:
	var x := _plot().position.x
	for pair: Array in [[LEFT_COLOR, "Health left"], [LOST_COLOR, "Lost in this room"]]:
		draw_rect(Rect2(x, 7 * unit, 9 * unit, 9 * unit), pair[0])
		x += 13 * unit
		_words(Vector2(x, 16 * unit), pair[1], QUIET, -1)
		x += _width(pair[1]) + 16 * unit


func _tip(room: Dictionary, x: float) -> void:
	var lines := PackedStringArray([room["title"]])
	lines.append(room["foes"] if room["foes"] else "No enemies")
	if room["lost"] >= 0.0:
		lines.append("Comes in with %.1f, loses %.1f" % [room["before"], room["lost"]])
	if room["found"] > 0.0:
		lines.append("Gets back about %.1f here" % room["found"])
	var high := 16.0 * unit
	var wide := 0.0
	for text in lines:
		wide = maxf(wide, _width(text))
	var box := Rect2(clampf(x + 16 * unit, 0, maxf(size.x - wide - 16 * unit, 0)), 4 * unit, wide + 14 * unit, lines.size() * high + 8 * unit)
	# Not over the column it is about.
	if box.has_point(Vector2(x, box.position.y + 1)):
		box.position.x = maxf(x - box.size.x - 16 * unit, 0.0)
	draw_rect(box, Color("#2b2438"))
	draw_rect(box, Color(1, 1, 1, 0.2), false, maxf(unit, 1.0))
	for i in lines.size():
		_words(box.position + Vector2(7 * unit, high * (i + 1)), lines[i], Color.WHITE if i == 0 else Color("#d5d0e0"), -1)


func _letters() -> int:
	return roundi(get_theme_default_font_size() * 0.82)


func _width(text: String) -> float:
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _letters()).x


## side -1: begins here, 0: in the middle, 1: ends here.
func _words(at: Vector2, text: String, color: Color, side := 0) -> void:
	at.x -= _width(text) * (side + 1) / 2.0
	draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, _letters(), color)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var now := _column_at(event.position)
		if now != _over:
			_over = now
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var number := _column_at(event.position)
		room_picked.emit(rooms[number]["place"] if number >= 0 else -1)
