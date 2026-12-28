@tool
extends Control
## Footprint of the machine. Drag the handle in the bottom right corner to change the size.
## Click the outer side of an edge cell: the port cycles none -> input (green) -> output (red).
## Without ports the machine takes and gives on every side.

signal changed
## Before the size or a port changes, for Undo.
signal before_change

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
## The view shows at least this many cells and grows with the machine.
const LEAST := 6

var machine: Resource
var _cell := 32.0
var _origin := Vector2.ZERO
var _resizing := false
## Cells the view shows.
var _shown := LEAST


func _ready() -> void:
	custom_minimum_size = Vector2(0, 300)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)


func _layout() -> void:
	if machine == null:
		return
	var room := size - Vector2(40, 40)
	# While dragging the view stays as it is, except to give more room.
	var wanted := maxi(LEAST, maxi(machine.size.x, machine.size.y) + 1)
	_shown = maxi(_shown, wanted) if _resizing else wanted
	_cell = maxf(floorf(minf(minf(room.x / _shown, room.y / _shown), 40.0)), 4.0)
	_origin = Vector2(20, 20)


func _handle() -> Rect2:
	var end := _origin + Vector2(machine.size) * _cell
	return Rect2(end - Vector2(7, 7), Vector2(14, 14))


func _gui_input(event: InputEvent) -> void:
	if machine == null:
		return
	_layout()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _handle().grow(4).has_point(event.position):
				before_change.emit()
				_resizing = true
			else:
				_click_port(event.position)
		else:
			if _resizing:
				_resizing = false
				changed.emit()
		accept_event()
	elif event is InputEventMouseMotion and _resizing:
		var cells: Vector2 = ((event.position - _origin) / _cell).round()
		var new_size := Vector2i(clampi(int(cells.x), 1, 30), clampi(int(cells.y), 1, 30))
		if new_size != machine.size:
			machine.size = new_size
			drop_outside_ports(machine)
			queue_redraw()


func _click_port(point: Vector2) -> void:
	var local := (point - _origin) / _cell
	var cell := Vector2i(local.floor())
	var s: Vector2i = machine.size
	# Find the cell and direction closest to the outside (an edge) of the machine.
	var inside := Rect2i(Vector2i.ZERO, s)
	var best := -1
	var best_cell := Vector2i.ZERO
	var best_dist := 0.6
	for dir in 4:
		var from := cell - DIRS[dir]
		if not inside.has_point(from) and not inside.has_point(cell):
			continue
		var c := cell if inside.has_point(cell) else from
		if inside.has_point(c + DIRS[dir]):
			continue
		var edge := Vector2(c) + Vector2(0.5, 0.5) + Vector2(DIRS[dir]) * 0.5
		var dist := edge.distance_to(local)
		if dist < best_dist:
			best_dist = dist
			best = dir
			best_cell = c
	if best < 0:
		return
	before_change.emit()
	var port := Vector3i(best_cell.x, best_cell.y, best)
	var ins: Array[Vector3i] = machine.input_ports.duplicate()
	var outs: Array[Vector3i] = machine.output_ports.duplicate()
	if ins.has(port):
		ins.erase(port)
		outs.append(port)
	elif outs.has(port):
		outs.erase(port)
	else:
		ins.append(port)
	machine.input_ports = ins
	machine.output_ports = outs
	queue_redraw()
	changed.emit()


## Ports that are no longer at an edge go away.
static func drop_outside_ports(machine: Resource) -> void:
	for key in ["input_ports", "output_ports"]:
		var kept: Array[Vector3i] = []
		for port: Vector3i in machine.get(key):
			var c := Vector2i(port.x, port.y)
			var rect := Rect2i(Vector2i.ZERO, machine.size)
			if rect.has_point(c) and not rect.has_point(c + DIRS[port.z]):
				kept.append(port)
		machine.set(key, kept)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.12, 0.13))
	if machine == null:
		return
	_layout()
	for x in _shown + 1:
		draw_line(_origin + Vector2(x * _cell, 0), _origin + Vector2(x * _cell, _shown * _cell), Color(1, 1, 1, 0.06))
	for y in _shown + 1:
		draw_line(_origin + Vector2(0, y * _cell), _origin + Vector2(_shown * _cell, y * _cell), Color(1, 1, 1, 0.06))
	var rect := Rect2(_origin, Vector2(machine.size) * _cell)
	var color: Color = machine.color
	draw_rect(rect, color.darkened(0.3))
	draw_rect(rect.grow(-3), color)
	draw_rect(rect, Color.BLACK, false, 1.5)
	if machine.icon:
		var side := minf(rect.size.x, rect.size.y) * 0.7
		draw_texture_rect(machine.icon, Rect2(rect.get_center() - Vector2(side, side) * 0.5, Vector2(side, side)), false)
	var font := get_theme_default_font()
	for output in [false, true]:
		for port: Vector3i in (machine.output_ports if output else machine.input_ports):
			var dir := Vector2(DIRS[port.z])
			var center := _origin + (Vector2(port.x, port.y) + Vector2(0.5, 0.5)) * _cell + dir * _cell * 0.5
			var way := dir if output else -dir
			var across := Vector2(-dir.y, dir.x) * 7.0
			var tip := center + way * 8.0
			var back := center - way * 2.0
			draw_colored_polygon(PackedVector2Array([tip, back + across, back - across]), Color("#e0533c") if output else Color("#56c24f"))
	var handle := _handle()
	draw_rect(handle, Color("#f2d27a"))
	draw_rect(handle, Color.BLACK, false, 1.0)
	draw_string(font, Vector2(4, size.y - 6), "%d×%d   drag the corner: size · click an edge: input/output" % [machine.size.x, machine.size.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.6))
