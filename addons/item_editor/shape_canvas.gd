@tool
extends Control
## Where the shape of a weapon part is drawn: points are dragged, round ones have two handles. A part of the weapon is
## shown pale behind it, so that everything fits together.

signal change_started
## while dragging; done: the drag is over.
signal changed(done: bool)
signal picked

const Shapes = preload("weapon_shapes.gd")
const GRID := Color(1, 1, 1, 0.06)
const LINE := Color("#7fc4f0")
const NEAR := 9.0

var unit := 1.0
var pieces: Array = []
var piece := -1
var point := -1
## What is seen: a part of the 24 × 72 units of a weapon.
var room := Rect2(-6, 0, 36, 72)
## Draws the pieces and what is behind them: func(behind: bool) -> String, the inside of an SVG.
var draw_with := Callable()
var snap := true

var _shown: Texture2D
var _behind: Texture2D
var _dragged := ""
var _from := Vector2.ZERO
var _start: Array = []
var _over := []


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK


func zoom() -> float:
	return minf(size.x / room.size.x, size.y / room.size.y)


func _left() -> Vector2:
	return (size - room.size * zoom()) / 2.0


func to_screen(at: Vector2) -> Vector2:
	return (at - room.position) * zoom() + _left()


func from_screen(at: Vector2) -> Vector2:
	return (at - _left()) / zoom() + room.position


func here() -> Dictionary:
	return pieces[piece] if piece >= 0 and piece < pieces.size() else {}


## Another picture is needed.
func again(with_behind := false) -> void:
	_shown = _texture(false)
	if with_behind or _behind == null:
		_behind = _texture(true)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and draw_with.is_valid():
		again(true)


func _texture(behind: bool) -> Texture2D:
	if not draw_with.is_valid() or size.x < 8.0:
		return null
	var svg := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" viewBox=\"%.2f %.2f %.2f %.2f\">%s</svg>" % [roundi(room.size.x * zoom()), roundi(room.size.y * zoom()), room.position.x, room.position.y, room.size.x, room.size.y, draw_with.call(behind)]
	var image := Image.new()
	return ImageTexture.create_from_image(image) if image.load_svg_from_string(svg) == OK else null


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#2c2934"))
	var from := to_screen(room.position)
	var to := to_screen(room.end)
	for x in range(ceili(room.position.x), floori(room.end.x) + 1):
		if zoom() > 9.0 or x % 2 == 0:
			var at := to_screen(Vector2(x, 0)).x
			draw_line(Vector2(at, from.y), Vector2(at, to.y), GRID if x != 12 else Color(LINE, 0.35))
	for y in range(ceili(room.position.y), floori(room.end.y) + 1):
		if zoom() > 9.0 or y % 2 == 0:
			var at := to_screen(Vector2(0, y)).y
			draw_line(Vector2(from.x, at), Vector2(to.x, at), GRID)
	# Outside of these the picture in the hand is cut off.
	for x: float in [0.0, 24.0]:
		var at := to_screen(Vector2(x, 0)).x
		draw_dashed_line(Vector2(at, from.y), Vector2(at, to.y), Color(1, 1, 1, 0.25), 1.0, 5.0)
	var place := Rect2(from, to - from)
	if _behind:
		draw_texture_rect(_behind, place, false, Color(1, 1, 1, 0.28))
	if _shown:
		draw_texture_rect(_shown, place, false)
	var one := here()
	if one.is_empty():
		return
	for points in Shapes.outlines(one):
		var line := PackedVector2Array()
		for at in Shapes.along(points, one.get("closed", true)):
			line.append(to_screen(at))
		if line.size() > 1:
			draw_polyline(line, Color(LINE, 0.8), 1.5)
	for i in one["points"].size():
		var p: Array = one["points"][i]
		var at := to_screen(Vector2(p[0], p[1]))
		if i == point:
			for side: int in [2, 4]:
				var arm := Vector2(p[side], p[side + 1])
				if not arm.is_zero_approx():
					var end := to_screen(Vector2(p[0], p[1]) + arm)
					draw_line(at, end, Color("#f2d27a"), 1.0)
					draw_circle(end, 4.5 * unit, Color("#f2d27a"))
		var half := (5.0 if i == point or _over == ["point", i] else 4.0) * unit
		draw_rect(Rect2(at - Vector2.ONE * half, Vector2.ONE * half * 2.0), Color.WHITE if i == point else LINE)
		draw_rect(Rect2(at - Vector2.ONE * half, Vector2.ONE * half * 2.0), Color("#2c2934"), false, 1.0)


# --- Mouse --------------------------------------------------------------------


## ["arm", 2 or 4], ["point", number], ["piece", number] or [].
func _under(mouse: Vector2) -> Array:
	var one := here()
	if one:
		if point >= 0 and point < one["points"].size():
			var p: Array = one["points"][point]
			for side: int in [2, 4]:
				var arm := Vector2(p[side], p[side + 1])
				if not arm.is_zero_approx() and to_screen(Vector2(p[0], p[1]) + arm).distance_to(mouse) < NEAR * unit:
					return ["arm", side]
		for i in one["points"].size():
			if to_screen(Vector2(one["points"][i][0], one["points"][i][1])).distance_to(mouse) < NEAR * unit:
				return ["point", i]
	var order := range(pieces.size() - 1, -1, -1)
	if piece >= 0:
		# The chosen one first, so that it can be moved below others.
		order.erase(piece)
		order.insert(0, piece)
	for i: int in order:
		if i >= pieces.size():
			continue
		for points in Shapes.outlines(pieces[i]):
			var outline := Shapes.along(points, pieces[i].get("closed", true))
			if pieces[i].get("closed", true) and Geometry2D.is_point_in_polygon(from_screen(mouse), outline):
				return ["piece", i]
			for at in outline.size() - 1:
				if Geometry2D.get_closest_point_to_segment(from_screen(mouse), outline[at], outline[at + 1]).distance_to(from_screen(mouse)) * zoom() < 6.0 * unit:
					return ["piece", i]
	return []


func _snapped(at: Vector2, free: bool) -> Vector2:
	return at.snapped(Vector2.ONE * 0.05) if free or not snap else at.snapped(Vector2.ONE * 0.5)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	var key := event as InputEventKey
	if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		grab_focus()
		accept_event()
		if button.double_click:
			add_point_at(from_screen(button.position))
			return
		var under := _under(button.position)
		_from = from_screen(button.position)
		_dragged = under[0] if under else ""
		match _dragged:
			"arm":
				point = point
				_dragged = "arm%d" % under[1]
			"point":
				point = under[1]
			"piece":
				if piece != under[1]:
					piece = under[1]
				point = -1
			_:
				point = -1
		_start = []
		picked.emit()
		queue_redraw()
	elif button and not button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		if _start:
			changed.emit(true)
		_dragged = ""
		_start = []
	elif button and button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
		var under := _under(button.position)
		if under and under[0] == "point":
			point = under[1]
			remove_point()
		accept_event()
	elif motion and _dragged and not here().is_empty():
		var now := from_screen(motion.position)
		if _start.is_empty():
			if now.distance_to(_from) * zoom() < 3.0:
				return
			change_started.emit()
			_start = here()["points"].duplicate(true)
		_drag(now, motion.shift_pressed, motion.alt_pressed)
		again()
		changed.emit(false)
	elif motion:
		var under := _under(motion.position)
		if under != _over:
			_over = under
			queue_redraw()
	elif key and key.pressed and here():
		_on_key(key)


func _drag(now: Vector2, free: bool, alone: bool) -> void:
	var points: Array = here()["points"]
	match _dragged:
		"point":
			var to := _snapped(now, free)
			points[point][0] = to.x
			points[point][1] = to.y
		"piece":
			var by := _snapped(now - _from, free)
			for i in points.size():
				points[i][0] = _start[i][0] + by.x
				points[i][1] = _start[i][1] + by.y
		"arm2", "arm4":
			var side := 2 if _dragged == "arm2" else 4
			var other := 6 - side
			var arm := _snapped(now - Vector2(points[point][0], points[point][1]), free)
			points[point][side] = arm.x
			points[point][side + 1] = arm.y
			var before := Vector2(_start[point][other], _start[point][other + 1])
			if not alone and not before.is_zero_approx():
				var turned := -arm.normalized() * before.length()
				points[point][other] = snappedf(turned.x, 0.01)
				points[point][other + 1] = snappedf(turned.y, 0.01)


func _on_key(key: InputEventKey) -> void:
	var by := {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}
	if by.has(key.keycode):
		change_started.emit()
		var points: Array = here()["points"]
		for i in points.size():
			if point < 0 or i == point:
				points[i][0] += by[key.keycode].x * (0.1 if key.shift_pressed else 0.5)
				points[i][1] += by[key.keycode].y * (0.1 if key.shift_pressed else 0.5)
		again()
		changed.emit(true)
		accept_event()
	elif key.keycode == KEY_DELETE and point >= 0:
		remove_point()
		accept_event()


# --- Points -------------------------------------------------------------------


## A new point on the edge that is nearest; the shape stays as it is.
func add_point_at(at: Vector2) -> void:
	var one := here()
	if one.is_empty():
		return
	var points: Array = one["points"]
	var best := INF
	var where := 0
	var part := 0.5
	for i in points.size() if one.get("closed", true) else points.size() - 1:
		var a: Array = points[i]
		var b: Array = points[(i + 1) % points.size()]
		for step in range(1, 40):
			var t := step / 40.0
			var there := Vector2(a[0], a[1]).bezier_interpolate(Vector2(a[0] + a[4], a[1] + a[5]), Vector2(b[0] + b[2], b[1] + b[3]), Vector2(b[0], b[1]), t)
			if there.distance_to(at) < best:
				best = there.distance_to(at)
				where = i
				part = t
	if best * zoom() > 24.0 * unit:
		return
	change_started.emit()
	var a: Array = points[where]
	var b: Array = points[(where + 1) % points.size()]
	if Vector2(a[4], a[5]).is_zero_approx() and Vector2(b[2], b[3]).is_zero_approx():
		var mid := _snapped(at, false)
		points.insert(where + 1, [mid.x, mid.y, 0.0, 0.0, 0.0, 0.0])
	else:
		var p0 := Vector2(a[0], a[1])
		var p1 := p0 + Vector2(a[4], a[5])
		var p3 := Vector2(b[0], b[1])
		var p2 := p3 + Vector2(b[2], b[3])
		var q0 := p0.lerp(p1, part)
		var q1 := p1.lerp(p2, part)
		var q2 := p2.lerp(p3, part)
		var r0 := q0.lerp(q1, part)
		var r1 := q1.lerp(q2, part)
		var mid := r0.lerp(r1, part)
		_arm(a, 4, q0 - p0)
		_arm(b, 2, q2 - p3)
		var made := [snappedf(mid.x, 0.01), snappedf(mid.y, 0.01), 0.0, 0.0, 0.0, 0.0]
		_arm(made, 2, r0 - mid)
		_arm(made, 4, r1 - mid)
		points.insert(where + 1, made)
	point = where + 1
	again()
	changed.emit(true)
	picked.emit()


static func _arm(p: Array, side: int, to: Vector2) -> void:
	p[side] = snappedf(to.x, 0.01)
	p[side + 1] = snappedf(to.y, 0.01)


func remove_point() -> void:
	var one := here()
	if one.is_empty() or point < 0 or point >= one["points"].size() or one["points"].size() <= (3 if one.get("closed", true) and one.get("mirror", "") != "whole" else 2):
		return
	change_started.emit()
	one["points"].remove_at(point)
	point = -1
	again()
	changed.emit(true)
	picked.emit()


func is_round() -> bool:
	var one := here()
	if one.is_empty() or point < 0 or point >= one["points"].size():
		return false
	var p: Array = one["points"][point]
	return not (Vector2(p[2], p[3]).is_zero_approx() and Vector2(p[4], p[5]).is_zero_approx())


## Gives the chosen point handles along its neighbors, or takes them away.
func set_round(on: bool) -> void:
	var one := here()
	if one.is_empty() or point < 0:
		return
	change_started.emit()
	var points: Array = one["points"]
	var p: Array = points[point]
	if on:
		var before: Array = points[posmod(point - 1, points.size())]
		var after: Array = points[(point + 1) % points.size()]
		var way := (Vector2(after[0], after[1]) - Vector2(before[0], before[1])).normalized()
		if way.is_zero_approx():
			way = Vector2.RIGHT
		_arm(p, 2, -way * Vector2(before[0], before[1]).distance_to(Vector2(p[0], p[1])) / 3.0)
		_arm(p, 4, way * Vector2(after[0], after[1]).distance_to(Vector2(p[0], p[1])) / 3.0)
	else:
		_arm(p, 2, Vector2.ZERO)
		_arm(p, 4, Vector2.ZERO)
	again()
	changed.emit(true)
	picked.emit()
