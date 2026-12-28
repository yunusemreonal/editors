@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "Story map" page: which choice leads to which event. A line from a choice to an event makes one follow the other;
## a line into empty space makes a new event.

const Source = preload("event_source.gd")
const WIDE := 380.0

var open := Callable()
var _graph: GraphEdit
var _all: CheckBox
var _events := {}
## Event -> [[choice or outcome], ...] in the order of the ports of its box
var _ways := {}
var _back: Array[Dictionary] = []
var _undo: Button


func folder() -> String:
	return EventDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is EventDef


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "event_marks"


func _build(into: Control) -> void:
	var column := VBoxContainer.new()
	into.add_child(column)
	var bar := HFlowContainer.new()
	column.add_child(bar)
	_all = CheckBox.new()
	_all.text = "Also events that stand alone"
	_all.toggled.connect(func(_on: bool) -> void: refresh())
	bar.add_child(_all)
	_undo = button(bar, "Undo", undo_line)
	bar.add_child(caption("Pull a line from a choice to an event, or into empty space for a new one. Double click opens an event."))
	_graph = GraphEdit.new()
	_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph.right_disconnects = true
	_graph.show_arrange_button = false
	_graph.minimap_enabled = false
	_graph.show_grid = false
	_graph.show_grid_buttons = false
	_graph.zoom_min = 0.3
	_graph.connection_request.connect(func(from: StringName, port: int, to: StringName, _to_port: int) -> void: join(from, port, to))
	_graph.disconnection_request.connect(func(from: StringName, port: int, _to: StringName, _to_port: int) -> void: join(from, port, ""))
	_graph.connection_to_empty.connect(func(from: StringName, port: int, _at: Vector2) -> void: _follow(from, port))
	column.add_child(_graph)


func refresh() -> void:
	if not is_node_ready():
		return
	_events = {}
	for key in keys():
		_events[key] = read(key)
	_undo.disabled = _back.is_empty()
	_draw_map()


## The choices of an event and their outcomes: [[title, resource], ...]
static func ways_of(event: EventDef) -> Array:
	var result := []
	for choice in event.choices:
		if choice == null:
			continue
		result.append([choice.text, choice])
		for outcome in choice.outcomes:
			if outcome:
				result.append(["    luck %s: %s" % [String.num(outcome.weight, 1).trim_suffix(".0"), outcome.result.left(24)], outcome])
	return result


func _draw_map() -> void:
	_graph.clear_connections()
	for child in _graph.get_children():
		if child is GraphNode:
			_graph.remove_child(child)
			child.queue_free()
	_ways = {}
	var lines := []
	for key: String in _events:
		_ways[key] = ways_of(_events[key])
		for port in _ways[key].size():
			var next: String = _ways[key][port][1].next_event
			if _events.has(next):
				lines.append([key, port, next])
	var shown := _events.keys().filter(func(key: String) -> bool: return _all.button_pressed or lines.any(func(way: Array) -> bool: return way[0] == key or way[2] == key))
	var depth := {}
	for key: String in shown:
		depth[key] = _depth(key, lines, [])
	var heights := {}
	shown.sort_custom(func(a: String, b: String) -> bool: return depth[a] < depth[b])
	for key: String in shown:
		var box := _box(key)
		_graph.add_child(box)
		# Next to the first event that leads to it, if there is room.
		var y: float = heights.get(depth[key], 50.0)
		for way: Array in lines:
			if way[2] == key and _graph.has_node(way[0]) and depth[way[0]] < depth[key]:
				y = maxf(y, _graph.get_node(way[0]).position_offset.y / unit)
				break
		box.position_offset = Vector2(depth[key] * WIDE + 20, y) * unit
		heights[depth[key]] = box.position_offset.y / unit + box.get_combined_minimum_size().y / unit + 24
	for way: Array in lines:
		_graph.connect_node(way[0], way[1], way[2], 0)


## How many events come before it at most.
func _depth(key: String, lines: Array, seen: Array) -> int:
	var result := 0
	for way: Array in lines:
		if way[2] == key and way[0] != key and way[0] not in seen:
			result = maxi(result, _depth(way[0], lines, seen + [key]) + 1)
	return result


func _box(key: String) -> GraphNode:
	var event: EventDef = _events[key]
	var box := GraphNode.new()
	box.name = key
	box.title = event.name
	box.custom_minimum_size.x = 210 * unit
	if MadeLists.has(EventLists.KINDS, event.kind):
		var bar := StyleBoxFlat.new()
		bar.bg_color = (MadeLists.value(EventLists.KINDS, event.kind, "color") as Color).darkened(0.25)
		bar.set_content_margin_all(5 * unit)
		box.add_theme_stylebox_override("titlebar", bar)
	box.gui_input.connect(func(input: InputEvent) -> void:
		if input is InputEventMouseButton and input.double_click:
			open.call(key))
	var first := caption(event.text.left(36) + ("..." if event.text.length() > 36 else ""))
	first.modulate.a = 0.6
	first.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(first)
	box.set_slot(0, true, 0, TITLE_COLOR, false, 0, TITLE_COLOR)
	for way: Array in _ways[key]:
		var text: String = way[0].left(40)
		if way[1].next_event:
			text += "  (%d days)" % way[1].next_days if way[1].next_days > 0 else "  (at once)"
		var row := caption(text)
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(row)
		box.set_slot(box.get_child_count() - 1, false, 0, TITLE_COLOR, true, 0, TITLE_COLOR)
	return box


## A choice leads to another event; "" leads nowhere.
func join(from: String, port: int, to: String) -> void:
	var way: Resource = _ways[from][port][1]
	if way.next_event == to:
		return
	_back.append({"event": from, "port": port, "to": way.next_event})
	way.next_event = to
	save(_events[from])
	refresh()


func undo_line() -> void:
	var last: Dictionary = _back.pop_back()
	if _events.has(last["event"]) and last["port"] < _ways[last["event"]].size():
		_ways[last["event"]][last["port"]][1].next_event = last["to"]
		save(_events[last["event"]])
	refresh()


func _follow(from: String, port: int) -> void:
	var made := EventDef.new()
	made.name = "After " + _events[from].name
	made.when = EventDef.When.CHAIN
	made.kind = _events[from].kind
	made.picture = _events[from].picture
	made.choices.append(EventChoice.new())
	var key := write_new(fresh(made), made.name)
	scan()
	refresh()
	join(from, port, key)
