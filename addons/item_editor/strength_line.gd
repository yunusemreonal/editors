@tool
extends Control
## All weapons of the game on a line, from weak to strong. The marker is the one that is being made; it can be dragged.

signal dragged(strength: float)
signal drag_ended

## [{name, icon, strength, color}]
var others: Array[Dictionary] = []
var value := 5.0
var color := Color.WHITE
var unit := 1.0

var _is_dragged := false
var _whole := 0.0


func _init() -> void:
	mouse_default_cursor_shape = Control.CURSOR_HSIZE


func whole() -> float:
	if _is_dragged:
		return _whole
	var most := value
	for one in others:
		most = maxf(most, one["strength"])
	return maxf(most * 1.25, 2.0)


func x_of(strength: float) -> float:
	return 14.0 * unit + strength / whole() * (size.x - 28.0 * unit)


func _strength_at(x: float) -> float:
	return clampf((x - 14.0 * unit) / (size.x - 28.0 * unit), 0.0, 1.0) * whole()


func _line_y() -> float:
	return size.y - 20.0 * unit


func _draw() -> void:
	var font := get_theme_default_font()
	var letters := roundi(get_theme_default_font_size() * 0.85)
	var y := _line_y()
	draw_line(Vector2(6 * unit, y), Vector2(size.x - 6 * unit, y), Color(1, 1, 1, 0.3), 2 * unit)
	var step := 1.0
	while whole() / step > 9.0:
		step *= 2.0 if str(step).begins_with("1") else 2.5 if str(step).begins_with("2") else 2.0
	var at := 0.0
	while at <= whole():
		draw_line(Vector2(x_of(at), y), Vector2(x_of(at), y + 4 * unit), Color(1, 1, 1, 0.3), unit)
		draw_string(font, Vector2(x_of(at) - 12 * unit, y + 6 * unit + font.get_ascent(letters)), str(snappedf(at, 0.1)).trim_suffix(".0"), HORIZONTAL_ALIGNMENT_CENTER, 24 * unit, letters, Color(1, 1, 1, 0.5))
		at += step
	# In two rows, so that those next to each other can be told apart.
	var sorted := others.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["strength"] < b["strength"])
	var side := 28.0 * unit
	var free := [-INF, -INF]
	for one: Dictionary in sorted:
		var x := x_of(one["strength"])
		var row := 0 if x - side / 2.0 >= free[0] else 1
		free[row] = x + side / 2.0
		var top := y - side * (row + 1) - 5 * unit
		draw_line(Vector2(x, y - 5 * unit), Vector2(x, y), one["color"], 2 * unit)
		if one["icon"]:
			draw_texture_rect(one["icon"], Rect2(x - side / 2.0, top, side, side), false)
		else:
			draw_circle(Vector2(x, top + side / 2.0), side / 3.0, one["color"])
	var mine := x_of(value)
	draw_line(Vector2(mine, 2 * unit), Vector2(mine, y + 5 * unit), Color("#f2d27a"), 2 * unit)
	draw_circle(Vector2(mine, y), 7 * unit, Color("#2b2130"))
	draw_circle(Vector2(mine, y), 5.5 * unit, Color("#f2d27a"))


## The one below and the one above: "Between Iron Sword and Broadsword."
func words() -> String:
	var below := {}
	var above := {}
	for one in others:
		if one["strength"] <= value and (below.is_empty() or one["strength"] > below["strength"]):
			below = one
		if one["strength"] > value and (above.is_empty() or one["strength"] < above["strength"]):
			above = one
	if below and above:
		return "Stronger than %s, weaker than %s." % [below["name"], above["name"]]
	if below:
		return "The strongest. Next: %s." % below["name"]
	return "The weakest. Next: %s." % above["name"] if above else ""


func _get_tooltip(at: Vector2) -> String:
	for one in others:
		if absf(x_of(one["strength"]) - at.x) < 9 * unit:
			return "%s: %s damage per second" % [one["name"], str(snappedf(one["strength"], 0.1))]
	return "Damage per second. Drag to change it."


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_whole = whole()
			_is_dragged = true
			_take(event.position.x)
		elif _is_dragged:
			_is_dragged = false
			queue_redraw()
			drag_ended.emit()
	elif event is InputEventMouseMotion and _is_dragged:
		_take(event.position.x)


func _take(x: float) -> void:
	value = maxf(snappedf(_strength_at(x), 0.1), 0.5)
	queue_redraw()
	dragged.emit(value)
