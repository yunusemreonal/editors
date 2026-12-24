@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "Tech" screen. The tree on the left: drag the boxes, pull a line from one box to another. The selected one on the right.
## Every technology is one file in res://mechanics/research/techs/; changes are saved right away.

const TechDef = preload("res://mechanics/research/defs/tech_def.gd")
const EventEffect = preload("res://mechanics/events/defs/event_effect.gd")
const Library = preload("res://mechanics/research/tech_library.gd")
const Values = preload("res://mechanics/events/event_values.gd")
const TRY := "TRY_SCREEN"
## Size of one place in the tree.
const CELL := Vector2(210, 90)

var _graph: GraphEdit
var _form: VBoxContainer
var _summary: Label
var _warnings: Label
var _new_name: LineEdit
var _techs := {}
var _things: Array[Dictionary] = []
var _values: Array[Dictionary] = []
var _drawing := false
var _shown_once := false


func folder() -> String:
	return Library.TECHS


func is_mine(file: Resource) -> bool:
	return file is TechDef


func make_new(title: String) -> Resource:
	var made := TechDef.new()
	made.name = title
	made.cell = _free_cell(def.cell + Vector2i(1, 0) if def else Vector2i.ZERO)
	return made


func _build(into: Control) -> void:
	var split := HSplitContainer.new()
	split.add_theme_constant_override("separation", roundi(10 * unit))
	into.add_child(split)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 2.0
	left.custom_minimum_size.x = 340 * unit
	split.add_child(left)
	var bar := HFlowContainer.new()
	left.add_child(bar)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New technology"
	_new_name.custom_minimum_size.x = 150 * unit
	_new_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	bar.add_child(_new_name)
	button(bar, "Add", _create_typed)
	button(bar, "Tidy up", tidy_up, "Lines the boxes up from left to right in the order they are needed")
	button(bar, "▶ Try in the game", func() -> void: play_with(TRY, "research"), "Starts the game with the Research window open")
	_graph = GraphEdit.new()
	_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph.right_disconnects = true
	_graph.show_arrange_button = false
	_graph.minimap_enabled = false
	_graph.show_grid = false
	_graph.show_grid_buttons = false
	_graph.show_minimap_button = false
	_graph.zoom_min = 0.3
	_graph.snapping_enabled = false
	_graph.connection_request.connect(_on_connect)
	_graph.disconnection_request.connect(_on_disconnect)
	_graph.connection_to_empty.connect(_on_pulled_to_empty)
	_graph.node_selected.connect(_on_box_selected)
	_graph.end_node_move.connect(_on_boxes_moved)
	_graph.delete_nodes_request.connect(func(_names: Array) -> void: ask_delete())
	left.add_child(_graph)
	label(left, "Pull a line from the right edge of a box to the next technology, or into empty space to make a new one. Pull its end away to remove it.", "dim")
	_summary = label(left, "", "dim")
	_warnings = label(left, "", "warning")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.x = 290 * unit
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(scroll)
	_form = VBoxContainer.new()
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_form.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(_form)


func refresh() -> void:
	_techs = {}
	for key in keys():
		_techs[key] = read(key)
	_things = Library.things()
	_values = Values.list(true)
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	if def == null and not _techs.is_empty():
		def = _techs.values()[0]
	_draw_tree()
	_build_form()
	if not _shown_once and is_visible_in_tree():
		_shown_once = true
		_show_start.call_deferred()


## The first look at the tree: all of its columns fit if possible.
func _show_start() -> void:
	await get_tree().process_frame
	var corner := Vector2.INF
	var end := -Vector2.INF
	for tech: Resource in _techs.values():
		corner = corner.min(Vector2(tech.cell) * CELL * unit)
		end = end.max(Vector2(tech.cell + Vector2i.ONE) * CELL * unit)
	if corner != Vector2.INF:
		_graph.zoom = clampf(_graph.size.x / (end.x - corner.x), 0.55, 1.0)
		_graph.scroll_offset = corner * _graph.zoom - Vector2(12, 40) * unit


func _create_typed() -> void:
	var title := _new_name.text.strip_edges()
	if title:
		_new_name.text = ""
		create(title)


## The closest empty place, looking downwards.
func _free_cell(wanted: Vector2i, except: Resource = null) -> Vector2i:
	var taken := {}
	for tech: Resource in _techs.values():
		if tech != except:
			taken[tech.cell] = true
	while taken.has(wanted):
		wanted.y += 1
	return wanted


func _delete_note(key: String) -> String:
	var after := _after(key)
	return "It is needed by: %s. That condition is removed from them." % ", ".join(after.map(func(other: String) -> String: return _techs[other].name)) if after else ""


## Technologies that need this one.
func _after(key: String) -> Array:
	return _techs.keys().filter(func(other: String) -> bool: return _techs[other].needs.has(key))


func delete_selected() -> void:
	var key: String = def.id()
	for other: String in _after(key):
		_techs[other].needs.erase(key)
		save(_techs[other])
	super()


# --- Tree ---------------------------------------------------------------------


func _draw_tree() -> void:
	_drawing = true
	_graph.clear_connections()
	for child in _graph.get_children():
		if child is GraphNode:
			_graph.remove_child(child)
			child.queue_free()
	for key: String in _techs:
		_graph.add_child(_box(key))
	for key: String in _techs:
		for need: String in _techs[key].needs:
			if _techs.has(need):
				_graph.connect_node(need, 0, key, 0)
	_drawing = false
	_show_warnings()


func _box(key: String) -> GraphNode:
	var tech: Resource = _techs[key]
	var box := GraphNode.new()
	box.name = key
	box.title = tech.name
	box.position_offset = Vector2(tech.cell) * CELL * unit
	box.custom_minimum_size = Vector2(160, 60) * unit
	box.selected = def == tech
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var picture := TextureRect.new()
	picture.texture = tech.icon
	picture.custom_minimum_size = Vector2(26, 26) * unit
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var words := caption("%d days · %d" % [tech.days, tech.cost])
	words.modulate = Color(1, 1, 1, 0.75)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	for thing: String in tech.unlocks:
		var file := Library.thing(thing)
		if file and file.get("icon"):
			var small := TextureRect.new()
			small.texture = file.get("icon")
			small.custom_minimum_size = Vector2(16, 16) * unit
			small.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			small.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			small.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(small)
	box.set_slot(0, true, 0, TITLE_COLOR, true, 0, TITLE_COLOR)
	return box


func _on_box_selected(box: Node) -> void:
	var tech: Resource = _techs.get(str(box.name))
	if _drawing or tech == null or tech == def:
		return
	def = tech
	_history.clear()
	_build_form()


func _on_connect(from: StringName, _from_port: int, to: StringName, _to_port: int) -> void:
	join(from, to)


## to needs from. Returns false if it would go round in a circle.
func join(from: String, to: String) -> bool:
	if from == to or Library.path_to(from, _techs).has(to):
		_warnings.text = "⚠ That would go round in a circle: %s already needs %s." % [_techs[from].name, _techs[to].name]
		return false
	if not _techs[to].needs.has(from):
		_pick(to)
		remember()
		def.needs.append(from)
		changed(true)
	return true


func _on_disconnect(from: StringName, _from_port: int, to: StringName, _to_port: int) -> void:
	_pick(to)
	remember()
	def.needs.erase(str(from))
	changed(true)


func _on_pulled_to_empty(from: StringName, _from_port: int, at: Vector2) -> void:
	var made := make_new("New technology")
	made.needs.append(str(from))
	made.cell = _free_cell(_cell_at((at + _graph.scroll_offset) / _graph.zoom))
	add(made, made.name)


## Selects without rebuilding the tree.
func _pick(key: String) -> void:
	if def != _techs[key]:
		def = _techs[key]
		_history.clear()


func _cell_at(place: Vector2) -> Vector2i:
	return Vector2i((place / (CELL * unit)).round())


## The boxes snap to their places; a taken place moves the box to the next one below.
func _on_boxes_moved() -> void:
	for child in _graph.get_children():
		if not child is GraphNode or not _techs.has(str(child.name)):
			continue
		var tech: Resource = _techs[str(child.name)]
		var cell := _cell_at(child.position_offset)
		if cell != tech.cell:
			_pick(str(child.name))
			remember()
			tech.cell = _free_cell(cell, tech)
			_save_soon()
		child.position_offset = Vector2(tech.cell) * CELL * unit
	_build_form()


## Column: number of steps before it. Row: near the technologies it comes from.
func tidy_up() -> void:
	var columns := {}
	for key: String in _techs:
		columns.get_or_add(_depth(key), []).append(key)
	var rows := {}
	for column in columns.size():
		var here: Array = columns.get(column, [])
		var wish := {}
		for key: String in here:
			var known: Array = _techs[key].needs.filter(func(need: String) -> bool: return rows.has(need))
			var sum := 0.0
			for need: String in known:
				sum += rows[need]
			wish[key] = sum / known.size() if known else float(_techs[key].cell.y)
		here.sort_custom(func(a: String, b: String) -> bool: return wish[a] < wish[b])
		var next := 0
		for key: String in here:
			next = maxi(next, roundi(wish[key]) if column > 0 else 0)
			rows[key] = next
			_techs[key].cell = Vector2i(column, next)
			save(_techs[key])
			next += 1
	_history.clear()
	refresh()


func _depth(key: String) -> int:
	var deepest := 0
	for need: String in _techs[key].needs:
		if _techs.has(need):
			deepest = maxi(deepest, _depth(need) + 1)
	return deepest


## What is wrong, in plain words.
func problems() -> PackedStringArray:
	var result := PackedStringArray()
	var values := _values.map(func(value: Dictionary) -> String: return value["key"])
	for key: String in _techs:
		var tech: Resource = _techs[key]
		if tech.unlocks.is_empty() and tech.effects.is_empty() and _after(key).is_empty():
			result.append("%s does nothing: it unlocks nothing, changes nothing and leads nowhere." % tech.name)
		for thing: String in tech.unlocks:
			if Library.thing(thing) == null:
				result.append("%s unlocks something that does not exist: %s" % [tech.name, thing])
		for effect: Resource in tech.effects:
			if effect and not values.has(effect.value):
				result.append("%s changes a value that does not exist: %s" % [tech.name, effect.value])
		for need: String in tech.needs:
			if not _techs.has(need):
				result.append("%s needs a technology that does not exist: %s" % [tech.name, need])
	return result


func _show_warnings() -> void:
	var days := 0
	var cost := 0
	for tech: Resource in _techs.values():
		days += tech.days
		cost += tech.cost
	_summary.text = "%d technologies. All of them: %d days (%.1f years), %d %s." % [_techs.size(), days, days / 365.0, cost, Values.title_of("money")]
	var found := problems()
	_warnings.text = "⚠ " + "\n⚠ ".join(found.slice(0, 4)) if found else ""


func _on_changed(rebuild: bool) -> void:
	_draw_tree()
	if rebuild:
		_build_form.call_deferred()


# --- Form ---------------------------------------------------------------------


func _build_form() -> void:
	clear(_form)
	if def == null:
		label(_form, "Add your first technology on the left.")
		return
	head_row(_form)
	var top := HBoxContainer.new()
	_form.add_child(top)
	top.add_child(picture_slot())
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	words.add_child(line(def, "name", "Name"))
	words.add_child(area(def, "about", "What the player reads about it", 42))
	var price := HFlowContainer.new()
	_form.add_child(price)
	price.add_child(number(def, "days", 1, 1000, 1, "Takes", "days"))
	price.add_child(number(def, "cost", 0, 100000, 1, "Costs", Values.title_of("money")))
	_path_info()
	label(_form, "Unlocks", "title")
	for i in def.unlocks.size():
		_unlock_row(i)
	button(_form, "+ Machine, building or unit", func() -> void:
		remember()
		def.unlocks.append("")
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label(_form, "Something no technology unlocks can be used from the start of the game.", "dim")
	label(_form, "Changes", "title")
	for i in def.effects.size():
		effect_row(_form, def.effects, i, _values)
	button(_form, "+ Change a value", func() -> void:
		remember()
		def.effects.append(EventEffect.new())
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label(_form, "Needs", "title")
	for need: String in def.needs:
		var row := HBoxContainer.new()
		_form.add_child(row)
		label(row, _techs[need].name if _techs.has(need) else need + " (missing)").size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button(row, "×", func() -> void:
			remember()
			def.needs.erase(need)
			changed(true), "Remove")
	if def.needs.is_empty():
		label(_form, "Nothing: it can be researched from the start.", "dim")


## How long and how much until the player can have it at the earliest.
func _path_info() -> void:
	var days := 0
	var cost := 0
	var path := Library.path_to(def.id(), _techs)
	for key in path:
		days += _techs[key].days
		cost += _techs[key].cost
	if path.size() > 1:
		label(_form, "With everything before it: %d days, %d %s." % [days, cost, Values.title_of("money")], "dim")


func _unlock_row(at: int) -> void:
	var row := HBoxContainer.new()
	_form.add_child(row)
	row.add_child(picker(_things, def.unlocks[at], func(key: String) -> void:
		remember()
		def.unlocks[at] = key
		changed()))
	button(row, "×", func() -> void:
		remember()
		def.unlocks.remove_at(at)
		changed(true), "Remove")
