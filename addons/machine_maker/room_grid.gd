@tool
extends Control
## The plan of a room. Left click places the chosen part or selects one that is there; drag moves it. Conveyors are drawn
## by dragging and point the way you drag. Right click removes. R turns.

signal before_change
signal edited
## A part was selected (its number in room.benches), or -1.
signal picked(bench: int)

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var room: RoomDef
## Key of the part to place; "" only selects.
var tool := ""
var rot := 0
var selected := -1
var _machines := {}
var _cell := 24.0
var _hover := Vector2i(-1, -1)
var _last := Vector2i(-1, -1)
var _moving := false
var _grip := Vector2i.ZERO
var _removing := false
## One Undo step for a whole stroke.
var _stroke := false


func _ready() -> void:
	_machines = MadeLists.things("MachineDef")
	focus_mode = Control.FOCUS_CLICK
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)


static func is_belt(type: String) -> bool:
	return MadeLists.has(FactoryLists.PARTS, type) and MadeLists.value(FactoryLists.PARTS, type, "does") == "carry"


static func usual_belt() -> String:
	if is_belt("belt"):
		return "belt"
	for type: String in MadeLists.records(FactoryLists.PARTS):
		if is_belt(type):
			return type
	return ""


func size_of(type: String, turned: int) -> Vector2i:
	var s: Vector2i = _machines[type].size if _machines.has(type) else Vector2i.ONE
	return Vector2i(s.y, s.x) if turned % 2 == 1 else s


func rect_of(bench: Dictionary) -> Rect2i:
	return Rect2i(bench["pos"], size_of(bench["type"], bench.get("rot", 0)))


func _origin() -> Vector2:
	_cell = clampf(floorf(minf((size.x - 4) / room.size.x, (size.y - 4) / room.size.y)), 6.0, 48.0)
	return ((size - Vector2(room.size) * _cell) * 0.5).floor()


func _cell_at(point: Vector2) -> Vector2i:
	return Vector2i(((point - _origin()) / _cell).floor())


func bench_at(cell: Vector2i) -> int:
	for i in room.benches.size():
		if rect_of(room.benches[i]).has_point(cell):
			return i
	return -1


func belt_at(cell: Vector2i) -> int:
	for i in room.belts.size():
		if Vector2i(room.belts[i].x, room.belts[i].y) == cell:
			return i
	return -1


## but: this bench does not count.
func _free(rect: Rect2i, but := -1) -> bool:
	if not Rect2i(Vector2i.ZERO, room.size).encloses(rect):
		return false
	for i in room.benches.size():
		if i != but and rect_of(room.benches[i]).intersects(rect):
			return false
	return not room.belts.any(func(v: Vector3i) -> bool: return rect.has_point(Vector2i(v.x, v.y)))


func _gui_input(event: InputEvent) -> void:
	if room == null:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		turn()
		accept_event()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_DELETE and selected >= 0:
		_begin()
		_take_bench(selected)
		_stroke = false
		accept_event()
	elif event is InputEventMouseMotion:
		_hover = _cell_at(event.position)
		if _removing:
			remove(_hover)
		elif _moving:
			_move_to(_hover - _grip)
		elif event.button_mask & MOUSE_BUTTON_MASK_LEFT and is_belt(tool) and _hover != _last:
			_draw_belt_to(_hover)
		queue_redraw()
	elif event is InputEventMouseButton:
		grab_focus()
		var cell := _cell_at(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			press(cell)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_removing = true
			remove(cell)
		elif not event.pressed:
			_moving = false
			_removing = false
			_stroke = false
			_last = Vector2i(-1, -1)
		accept_event()
		queue_redraw()


func _begin() -> void:
	if not _stroke:
		_stroke = true
		before_change.emit()


func press(cell: Vector2i) -> void:
	var bench := bench_at(cell)
	if bench >= 0:
		select(bench)
		_moving = true
		_grip = cell - Vector2i(room.benches[bench]["pos"])
		return
	select(-1)
	if is_belt(tool):
		_last = cell
		put_belt(cell, rot, tool)
	elif tool and _free(Rect2i(cell, size_of(tool, rot))):
		_begin()
		var list := room.benches.duplicate()
		list.append({"type": tool, "pos": cell, "rot": rot, "recipe": 0 if _machines.has(tool) and _machines[tool].recipes.size() == 1 else -1, "item": ""})
		room.benches = list
		edited.emit()
		select(list.size() - 1)


func select(bench: int) -> void:
	selected = bench
	picked.emit(bench)
	queue_redraw()


func put_belt(cell: Vector2i, dir: int, type: String) -> void:
	if not Rect2i(Vector2i.ZERO, room.size).has_point(cell) or bench_at(cell) >= 0:
		return
	_begin()
	var list := room.belts.duplicate()
	var at := belt_at(cell)
	if at >= 0:
		list[at] = Vector3i(cell.x, cell.y, dir)
	else:
		list.append(Vector3i(cell.x, cell.y, dir))
	room.belts = list
	var types := room.belt_types.duplicate()
	if type == usual_belt():
		types.erase(cell)
	else:
		types[cell] = type
	room.belt_types = types
	edited.emit()


## The conveyor just drawn turns towards the next cell.
func _draw_belt_to(cell: Vector2i) -> void:
	var dir := DIRS.find(cell - _last)
	if dir >= 0:
		rot = dir
		if belt_at(_last) >= 0:
			put_belt(_last, dir, tool)
	put_belt(cell, rot, tool)
	_last = cell


func _move_to(pos: Vector2i) -> void:
	if selected < 0 or room.benches[selected]["pos"] == pos:
		return
	var bench: Dictionary = room.benches[selected]
	if not _free(Rect2i(pos, size_of(bench["type"], bench.get("rot", 0))), selected):
		return
	_change_bench(selected, "pos", pos)


## Turns the selected part, or what is about to be placed.
func turn() -> void:
	if selected < 0:
		rot = (rot + 1) % 4
		queue_redraw()
		return
	var bench: Dictionary = room.benches[selected]
	var to: int = (bench.get("rot", 0) + 1) % 4
	if _free(Rect2i(bench["pos"], size_of(bench["type"], to)), selected):
		_change_bench(selected, "rot", to)
		_stroke = false


## Sets the recipe, the item, the place... of a part.
func set_in_selected(key: String, to: Variant) -> void:
	_change_bench(selected, key, to)
	_stroke = false


func _change_bench(at: int, key: String, to: Variant) -> void:
	_begin()
	var list: Array[Dictionary] = []
	for bench in room.benches:
		list.append(bench.duplicate())
	list[at][key] = to
	room.benches = list
	edited.emit()
	queue_redraw()


func remove(cell: Vector2i) -> void:
	var bench := bench_at(cell)
	if bench >= 0:
		_begin()
		_take_bench(bench)
	elif belt_at(cell) >= 0:
		_begin()
		var belts := room.belts.duplicate()
		belts.remove_at(belt_at(cell))
		room.belts = belts
		var types := room.belt_types.duplicate()
		types.erase(cell)
		room.belt_types = types
		edited.emit()
	queue_redraw()


func _take_bench(at: int) -> void:
	var list := room.benches.duplicate()
	list.remove_at(at)
	room.benches = list
	edited.emit()
	select(-1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = Vector2i(-1, -1)
		queue_redraw()


func _look(type: String) -> Array:
	if _machines.has(type):
		return [_machines[type].color, _machines[type].icon]
	if MadeLists.has(FactoryLists.PARTS, type):
		return [MadeLists.value(FactoryLists.PARTS, type, "color"), MadeLists.picture(FactoryLists.PARTS, type)]
	return [Color.RED, null]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.12, 0.13))
	if room == null:
		return
	var o := _origin()
	var floor_area := Rect2(o, Vector2(room.size) * _cell)
	draw_rect(floor_area, Color("#2b2824"))
	for x in range(1, room.size.x):
		draw_line(o + Vector2(x * _cell, 0), o + Vector2(x * _cell, floor_area.size.y), Color(1, 1, 1, 0.07))
	for y in range(1, room.size.y):
		draw_line(o + Vector2(0, y * _cell), o + Vector2(floor_area.size.x, y * _cell), Color(1, 1, 1, 0.07))
	draw_rect(floor_area, room.color, false, 2.0)
	for v: Vector3i in room.belts:
		var type: String = room.belt_types.get(Vector2i(v.x, v.y), usual_belt())
		var r := Rect2(o + Vector2(v.x, v.y) * _cell, Vector2.ONE * _cell).grow(-_cell * 0.12)
		draw_rect(r, _look(type)[0])
		_arrow(r.get_center(), v.z, MadeLists.value(FactoryLists.PARTS, type, "arrow") if type else Color.WHITE)
	for i in room.benches.size():
		var b: Dictionary = room.benches[i]
		var r := Rect2(o + Vector2(b["pos"]) * _cell, Vector2(size_of(b["type"], b.get("rot", 0))) * _cell).grow(-1)
		var look := _look(b["type"])
		draw_rect(r, look[0])
		draw_rect(r, Color("#f2d27a") if i == selected else Color(0, 0, 0, 0.7), false, 2.0 if i == selected else 1.0)
		if look[1]:
			var side := minf(r.size.x, r.size.y) * 0.75
			draw_texture_rect(look[1], Rect2(r.get_center() - Vector2(side, side) * 0.5, Vector2(side, side)), false)
		_draw_ports(b, o)
		_draw_product(b, r)
	if tool != "" and bench_at(_hover) < 0 and Rect2i(Vector2i.ZERO, room.size).has_point(_hover):
		var ghost := Vector2i.ONE if is_belt(tool) else size_of(tool, rot)
		var ok := is_belt(tool) or _free(Rect2i(_hover, ghost))
		var r := Rect2(o + Vector2(_hover) * _cell, Vector2(ghost) * _cell)
		draw_rect(r, Color(0.4, 0.9, 0.4, 0.3) if ok else Color(0.95, 0.3, 0.25, 0.3))
		_arrow(r.get_center(), rot, Color(1, 1, 1, 0.7))


func _arrow(at: Vector2, dir: int, color: Color) -> void:
	var d := Vector2(DIRS[dir])
	var s := _cell * 0.2
	var side := Vector2(-d.y, d.x)
	draw_polyline(PackedVector2Array([at - d * s + side * s, at + d * s * 0.5, at - d * s - side * s]), color, 2.0)


## The ports of a machine as they lie after turning, and the side a supply gate gives to.
func _draw_ports(bench: Dictionary, o: Vector2) -> void:
	var type: String = bench["type"]
	var turned: int = bench.get("rot", 0)
	var ports := []
	if _machines.has(type):
		for output in [false, true]:
			for port: Vector3i in _machines[type].output_ports if output else _machines[type].input_ports:
				ports.append([port, output])
	elif MadeLists.has(FactoryLists.PARTS, type) and MadeLists.value(FactoryLists.PARTS, type, "does") == "take":
		ports.append([Vector3i.ZERO, true])
	for each: Array in ports:
		var cell := Vector2i(each[0].x, each[0].y)
		var dir: int = each[0].z
		var s := size_of(type, 0)
		for _turn in turned:
			cell = Vector2i(s.y - 1 - cell.y, cell.x)
			s = Vector2i(s.y, s.x)
			dir = (dir + 1) % 4
		var out := Vector2(DIRS[dir])
		var way := out if each[1] else -out
		var center := o + (Vector2(Vector2i(bench["pos"]) + cell) + Vector2(0.5, 0.5) + out * 0.42) * _cell
		var across := Vector2(-out.y, out.x) * _cell * 0.16
		draw_colored_polygon(PackedVector2Array([center + way * _cell * 0.18, center + across, center - across]), Color("#e0533c") if each[1] else Color("#56c24f"))


## A small picture of what it makes or pulls.
func _draw_product(bench: Dictionary, r: Rect2) -> void:
	var icon: Texture2D = null
	var type: String = bench["type"]
	if _machines.has(type):
		var at: int = bench.get("recipe", -1)
		if at >= 0 and at < _machines[type].recipes.size() and _machines[type].recipes[at] and _machines[type].recipes[at].outputs:
			var item: ItemDef = _machines[type].recipes[at].outputs.keys()[0]
			icon = item.icon if item else null
	elif bench.get("item", "") and MadeLists.thing("ItemDef", bench["item"]):
		icon = MadeLists.thing("ItemDef", bench["item"]).icon
	if icon:
		var side := _cell * 0.5
		draw_texture_rect(icon, Rect2(r.end - Vector2(side, side), Vector2(side, side)), false)
