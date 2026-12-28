@tool
extends Control
## The times of an attack as a colored bar: getting ready, hitting, standing still, waiting. Drag an edge.

signal move_started
signal time_changed(key: String, seconds: float)
signal move_ended

## Properties of EnemyAttack; their names and colors are in EnemyLists.TIMES.
const PARTS := ["ready_time", "hit_time", "recover_time", "rest_time"]

var attack: EnemyAttack
## Where the preview is, in seconds.
var now := 0.0
var unit := 1.0

var _dragged := -1
## The bar does not change its scale while dragging.
var _whole := 0.0


func whole() -> float:
	if _dragged >= 0:
		return _whole
	return maxf(ceilf((attack.total_time() + attack.rest_time) * 2.0 + 0.4) / 2.0, 1.5) if attack else 2.0


func _top() -> float:
	return 18.0 * unit


func x_of(seconds: float) -> float:
	return seconds / whole() * size.x


func time_of(part: int) -> float:
	# Several shots one after the other take longer.
	return attack.hit_length() if part == 1 else attack.get(PARTS[part])


## Where a part ends, in seconds.
func edge(part: int) -> float:
	var sum := 0.0
	for i in part + 1:
		sum += time_of(i)
	return sum


func _draw() -> void:
	draw_rect(Rect2(0, _top(), size.x, size.y - _top()), Color(0, 0, 0, 0.3))
	if attack == null:
		return
	var font := get_theme_default_font()
	var letters := roundi(get_theme_default_font_size() * 0.85)
	var steps := roundi(whole() * 2.0)
	var free := 0.0
	for i in steps + 1:
		var x := x_of(i * 0.5)
		var text := "%.1f" % (i * 0.5)
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
		var at := clampf(x - wide / 2.0, 0, size.x - wide)
		if at >= free:
			free = at + wide + 8 * unit
			draw_string(font, Vector2(at, _top() - 4 * unit), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(1, 1, 1, 0.5))
		draw_line(Vector2(x, _top()), Vector2(x, size.y), Color(1, 1, 1, 0.07))
	var from := 0.0
	for i in PARTS.size():
		var to := edge(i)
		var box := Rect2(x_of(from), _top(), x_of(to) - x_of(from), size.y - _top())
		draw_rect(box.grow_individual(-0.5, 0, -0.5, 0), MadeLists.value(EnemyLists.TIMES, PARTS[i], "color"))
		var room := box.size.x - 8 * unit
		if room > 14 * unit:
			var at := box.position + Vector2(5 * unit, 4 * unit + font.get_ascent(letters))
			draw_string(font, at, MadeLists.title(EnemyLists.TIMES, PARTS[i]), HORIZONTAL_ALIGNMENT_LEFT, room, letters, Color.WHITE)
			draw_string(font, at + Vector2(0, font.get_height(letters)), "%.2f s" % time_of(i), HORIZONTAL_ALIGNMENT_LEFT, room, letters, Color(1, 1, 1, 0.75))
		from = to
	var x := x_of(now)
	draw_line(Vector2(x, _top() - 3 * unit), Vector2(x, size.y), Color.WHITE, 2 * unit)


func _edge_at(at: Vector2) -> int:
	if attack and at.y >= _top():
		# From the back, so that a part of length 0 can be pulled open again.
		for i in range(PARTS.size() - 1, -1, -1):
			if absf(x_of(edge(i)) - at.x) < 6.0 * unit:
				return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			var found := _edge_at(event.position)
			if found >= 0:
				_whole = whole()
				_dragged = found
				move_started.emit()
		elif _dragged >= 0:
			_dragged = -1
			move_ended.emit()
	elif event is InputEventMouseMotion:
		if _dragged >= 0 and attack:
			var before := edge(_dragged - 1) if _dragged > 0 else 0.0
			var seconds := snappedf(maxf(event.position.x / size.x * whole() - before, 0.0), 0.05)
			if _dragged == 1 and attack.does() == EnemyAttack.Kind.SHOT and attack.bursts > 1:
				time_changed.emit("burst_gap", maxf(snappedf((seconds - 0.05) / (attack.bursts - 1), 0.01), 0.03))
			else:
				time_changed.emit(PARTS[_dragged], maxf(seconds, 0.05 if _dragged == 1 else 0.0))
			queue_redraw()
		mouse_default_cursor_shape = Control.CURSOR_HSIZE if _dragged >= 0 or _edge_at(event.position) >= 0 else Control.CURSOR_ARROW
