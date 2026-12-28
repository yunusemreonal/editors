@tool
extends Control
## The map of the production chain: raw materials on the left, what is made out of them to the right.

signal item_clicked(key: String)
## Double click: open it. kind: "item" or "machine"
signal opened(kind: String, key: String)

const Chain = preload("chain.gd")
const BACK := Color(0.12, 0.12, 0.13)
const LINE := Color(1, 1, 1, 0.22)
const LIT := Color("#f2d27a")

var unit := 1.0
var _nodes: Array[Dictionary] = []
var _lines: Array[Array] = []
var _over := -1


func _ready() -> void:
	mouse_exited.connect(func() -> void:
		_over = -1
		queue_redraw())


## plan: from Chain.plan(), its numbers are written on the map.
func show_chain(chain: Chain, plan: Dictionary, goal: String, only_goal: bool) -> void:
	_nodes.clear()
	_lines.clear()
	_over = -1
	var at := {}
	var columns := {}
	var flows: Dictionary = plan.get("flows", {})
	for key: String in chain.items:
		if only_goal and not flows.has(key):
			continue
		var item: ItemDef = chain.items[key]
		var from := chain.sources(key)
		var note := ", ".join(PackedStringArray(from.map(func(each: String) -> String: return chain.buildings[each].name)))
		at["item/" + key] = _nodes.size()
		_nodes.append({"kind": "item", "key": key, "title": item.name, "icon": item.icon, "column": chain.depth(key) * 2,
			"color": MadeLists.value(FactoryLists.ITEM_KINDS, item.kind, "color") if MadeLists.has(FactoryLists.ITEM_KINDS, item.kind) else Color.GRAY,
			"note": note, "bad": chain.makers(key).is_empty() and from.is_empty(), "number": flows.get(key, 0.0), "lit": flows.has(key), "goal": key == goal})
	for key: String in chain.machines:
		var machine: MachineDef = chain.machines[key]
		for number in machine.recipes.size():
			var recipe: RecipeDef = machine.recipes[number]
			var id := "%s/%d" % [key, number]
			if recipe == null or only_goal and not plan.get("machines", {}).has(id):
				continue
			var column := 1
			for item: ItemDef in recipe.outputs:
				if item:
					column = maxi(column, chain.depth(item.id()) * 2 - 1)
			var need: Dictionary = plan.get("machines", {}).get(id, {})
			var own := _nodes.size()
			_nodes.append({"kind": "machine", "key": key, "title": machine.name, "icon": machine.icon, "column": column, "color": machine.color,
				"note": recipe.name, "bad": false, "number": ceilf(need.get("count", 0.0) - 0.0001), "lit": not need.is_empty(), "goal": false})
			for item: ItemDef in recipe.inputs:
				if item and at.has("item/" + item.id()):
					_lines.append([at["item/" + item.id()], own, not need.is_empty()])
			for item: ItemDef in recipe.outputs:
				if item and at.has("item/" + item.id()):
					_lines.append([own, at["item/" + item.id()], not need.is_empty()])
	for i in _nodes.size():
		columns.get_or_add(_nodes[i]["column"], []).append(i)
	_place(columns)
	queue_redraw()


## Rows in every column, close to what they are connected with.
func _place(columns: Dictionary) -> void:
	var order := columns.keys()
	order.sort()
	var row := {}
	for column: int in order:
		for i in columns[column].size():
			row[columns[column][i]] = float(i)
	for turn in 6:
		for column: int in order if turn % 2 == 0 else _backwards(order):
			var wish := {}
			for i: int in columns[column]:
				var near: Array[float] = []
				for line in _lines:
					if line[0] == i:
						near.append(row[line[1]])
					elif line[1] == i:
						near.append(row[line[0]])
				wish[i] = near.reduce(func(sum: float, each: float) -> float: return sum + each, 0.0) / near.size() if near else row[i]
			columns[column].sort_custom(func(a: int, b: int) -> bool: return wish[a] < wish[b] if wish[a] != wish[b] else a < b)
			for i in columns[column].size():
				row[columns[column][i]] = float(i)
	var most := 1
	for column: int in order:
		most = maxi(most, columns[column].size())
	var box := Vector2(150, 44) * unit
	var step := Vector2(190, 58) * unit
	for place in order.size():
		var list: Array = columns[order[place]]
		var top := (most - list.size()) * 0.5
		for i in list.size():
			_nodes[list[i]]["rect"] = Rect2(Vector2(20, 20) * unit + Vector2(place, top + i) * step, box)
	custom_minimum_size = Vector2(order.size(), most) * step + Vector2(40, 40) * unit


static func _backwards(list: Array) -> Array:
	var result := list.duplicate()
	result.reverse()
	return result


func _node_at(point: Vector2) -> int:
	for i in _nodes.size():
		if _nodes[i]["rect"].has_point(point):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var now := _node_at(event.position)
		if now != _over:
			_over = now
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _node_at(event.position) >= 0:
		var node := _nodes[_node_at(event.position)]
		if event.double_click:
			opened.emit(node["kind"], node["key"])
		elif node["kind"] == "item":
			item_clicked.emit(node["key"])
		accept_event()


func _get_tooltip(at: Vector2) -> String:
	var node := _node_at(at)
	return "" if node < 0 else "Click: make this the goal. Double click: open it." if _nodes[node]["kind"] == "item" else "Double click: open it."


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var font := get_theme_default_font()
	if _nodes.is_empty():
		draw_string(font, Vector2(20, 40) * unit, "Nothing to show yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(14 * unit), Color(1, 1, 1, 0.5))
		return
	for line in _lines:
		var from: Rect2 = _nodes[line[0]]["rect"]
		var to: Rect2 = _nodes[line[1]]["rect"]
		var a := Vector2(from.end.x, from.get_center().y)
		var b := Vector2(to.position.x, to.get_center().y)
		var bend := maxf(absf(b.x - a.x) * 0.5, 20.0 * unit)
		var curve := Curve2D.new()
		curve.add_point(a, Vector2.ZERO, Vector2(bend, 0))
		curve.add_point(b, Vector2(-bend, 0))
		var near := _over in [line[0], line[1]]
		draw_polyline(curve.tessellate(4), Color.WHITE if near else LIT.lerp(BACK, 0.25) if line[2] else LINE, (2.5 if near or line[2] else 1.5) * unit, true)
		draw_colored_polygon(PackedVector2Array([b, b + Vector2(-7, -4) * unit, b + Vector2(-7, 4) * unit]), Color.WHITE if near else LIT if line[2] else LINE)
	for i in _nodes.size():
		_draw_node(_nodes[i], font, i == _over)


func _draw_node(node: Dictionary, font: Font, over: bool) -> void:
	var r: Rect2 = node["rect"]
	var is_item: bool = node["kind"] == "item"
	var style := StyleBoxFlat.new()
	style.bg_color = BACK.lerp(node["color"], 0.28 if is_item else 0.12)
	style.border_color = LIT if node["goal"] else Color("#e0843c") if node["bad"] else node["color"]
	style.set_border_width_all(roundi((3 if node["goal"] or over else 1) * unit))
	style.set_corner_radius_all(roundi((14 if is_item else 3) * unit))
	draw_style_box(style, r)
	var side := 30 * unit
	if node["icon"]:
		draw_texture_rect(node["icon"], Rect2(r.position + Vector2(7, 7) * unit, Vector2(side, side)), false)
	var left := r.position.x + 42 * unit
	var wide := r.end.x - left - 6 * unit
	var ink := Color(1, 1, 1, 0.95 if node["lit"] or not is_item else 0.75)
	draw_string(font, Vector2(left, r.position.y + 18 * unit), node["title"], HORIZONTAL_ALIGNMENT_LEFT, wide, roundi(13 * unit), ink)
	var note: String = "nobody makes it" if node["bad"] else node["note"]
	if node["number"] > 0.0:
		note = ("%s a day" if is_item else "%s machines" if node["number"] != 1.0 else "%s machine") % String.num(node["number"], 1).trim_suffix(".0")
	draw_string(font, Vector2(left, r.position.y + 35 * unit), note, HORIZONTAL_ALIGNMENT_LEFT, wide, roundi(11 * unit), LIT if node["number"] > 0.0 else Color("#ffb070") if node["bad"] else Color(1, 1, 1, 0.5))
