@tool
extends Control
## Room grid of the Machine Maker: left click places the selected bench or conveyor, right click removes it.

signal edited

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var room: Resource
## Selected tool: machine key or "belt".
var tool := ""
var belt_dir := 0
var bench_rot := 0
var _cell := 24.0
var _hover := Vector2i(-1, -1)


func _ready() -> void:
	custom_minimum_size = Vector2(0, 220)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _machine(type: String) -> Resource:
	var path := "res://mechanics/factory/machines/%s.tres" % type
	return load(path) if ResourceLoader.exists(path) else null


func _size_of(type: String, rot: int) -> Vector2i:
	var m := _machine(type)
	var s: Vector2i = m.size if m else Vector2i.ONE
	return Vector2i(s.y, s.x) if rot % 2 == 1 else s


func _origin() -> Vector2:
	_cell = floorf(minf((size.x - 4) / room.size.x, (size.y - 4) / room.size.y))
	_cell = clampf(_cell, 8.0, 40.0)
	return ((size - Vector2(room.size) * _cell) * 0.5).floor()


func _cell_at(point: Vector2) -> Vector2i:
	return Vector2i(((point - _origin()) / _cell).floor())


func _bench_at(cell: Vector2i) -> int:
	for i in room.benches.size():
		var b: Dictionary = room.benches[i]
		if Rect2i(b["pos"], _size_of(b["type"], b.get("rot", 0))).has_point(cell):
			return i
	return -1


func _belt_at(cell: Vector2i) -> int:
	for i in room.belts.size():
		if Vector2i(room.belts[i].x, room.belts[i].y) == cell:
			return i
	return -1


func _free(rect: Rect2i) -> bool:
	if not Rect2i(Vector2i.ZERO, room.size).encloses(rect):
		return false
	for b: Dictionary in room.benches:
		if Rect2i(b["pos"], _size_of(b["type"], b.get("rot", 0))).intersects(rect):
			return false
	for v: Vector3i in room.belts:
		if rect.has_point(Vector2i(v.x, v.y)):
			return false
	return true


func _gui_input(event: InputEvent) -> void:
	if room == null:
		return
	if event is InputEventMouseMotion:
		_hover = _cell_at(event.position)
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_remove(_hover)
		elif event.button_mask & MOUSE_BUTTON_MASK_LEFT and tool == "belt":
			_put(_hover)
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var cell := _cell_at(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT:
			_put(cell)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_remove(cell)
		accept_event()


func _put(cell: Vector2i) -> void:
	if tool == "":
		return
	if tool == "belt":
		var at := _belt_at(cell)
		if at >= 0:
			var list: Array[Vector3i] = room.belts.duplicate()
			list[at] = Vector3i(cell.x, cell.y, belt_dir)
			room.belts = list
		elif _free(Rect2i(cell, Vector2i.ONE)):
			var list: Array[Vector3i] = room.belts.duplicate()
			list.append(Vector3i(cell.x, cell.y, belt_dir))
			room.belts = list
		else:
			return
	else:
		if not _free(Rect2i(cell, _size_of(tool, bench_rot))):
			return
		var list: Array[Dictionary] = room.benches.duplicate()
		list.append({"type": tool, "pos": cell, "rot": bench_rot})
		room.benches = list
	edited.emit()
	queue_redraw()


func _remove(cell: Vector2i) -> void:
	var b := _bench_at(cell)
	if b >= 0:
		var list: Array[Dictionary] = room.benches.duplicate()
		list.remove_at(b)
		room.benches = list
	else:
		var v := _belt_at(cell)
		if v < 0:
			return
		var belts: Array[Vector3i] = room.belts.duplicate()
		belts.remove_at(v)
		room.belts = belts
	edited.emit()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = Vector2i(-1, -1)
		queue_redraw()


func _draw() -> void:
	if room == null:
		return
	var o := _origin()
	var area := Rect2(o, Vector2(room.size) * _cell)
	draw_rect(area, Color("#2b2824"))
	for x in range(1, room.size.x):
		draw_line(o + Vector2(x * _cell, 0), o + Vector2(x * _cell, area.size.y), Color(1, 1, 1, 0.07))
	for y in range(1, room.size.y):
		draw_line(o + Vector2(0, y * _cell), o + Vector2(area.size.x, y * _cell), Color(1, 1, 1, 0.07))
	draw_rect(area, room.color, false, 2.0)
	for v: Vector3i in room.belts:
		var r := Rect2(o + Vector2(v.x, v.y) * _cell, Vector2.ONE * _cell).grow(-_cell * 0.12)
		draw_rect(r, Color("#47494d"))
		var c := r.get_center()
		var d := Vector2(DIRS[v.z])
		var s := _cell * 0.2
		var side := Vector2(-d.y, d.x)
		draw_polyline(PackedVector2Array([c - d * s + side * s, c + d * s * 0.5, c - d * s - side * s]), Color("#d9b44a"), 2.0)
	for b: Dictionary in room.benches:
		var m := _machine(b["type"])
		var r := Rect2(o + Vector2(b["pos"]) * _cell, Vector2(_size_of(b["type"], b.get("rot", 0))) * _cell).grow(-1)
		var color: Color = m.color if m else Color.RED
		draw_rect(r, color)
		draw_rect(r, Color(0, 0, 0, 0.7), false, 1.0)
		if m and m.icon:
			var side := minf(r.size.x, r.size.y) * 0.75
			draw_texture_rect(m.icon, Rect2(r.get_center() - Vector2(side, side) * 0.5, Vector2(side, side)), false)
	if tool != "" and Rect2i(Vector2i.ZERO, room.size).has_point(_hover):
		var ghost := Vector2i.ONE if tool == "belt" else _size_of(tool, bench_rot)
		var ok := tool == "belt" or _free(Rect2i(_hover, ghost))
		draw_rect(Rect2(o + Vector2(_hover) * _cell, Vector2(ghost) * _cell), Color(0.4, 0.9, 0.4, 0.3) if ok else Color(0.95, 0.3, 0.25, 0.3))
