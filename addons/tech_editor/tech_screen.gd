@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "Tech" screen. The tree on the left: drag the boxes, pull a line from one box to another. The selected one on the right.
## Every technology is one file in res://mechanics/research/techs/; changes are saved right away.

const Library = preload("res://mechanics/research/tech_library.gd")
const Source = preload("tech_source.gd")
const LinePage = preload("line_page.gd")
const ThingTable = preload("res://addons/ui_kit/thing_table.gd")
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
var _pages: TabContainer
var _table: ThingTable
var _line: LinePage
var _search: LineEdit
var _branch: OptionButton


func folder() -> String:
	return Library.TECHS


func is_mine(file: Resource) -> bool:
	return file is TechDef


func make_new(title: String) -> Resource:
	var made := TechDef.new()
	made.name = title
	made.branch = _branch.get_selected_metadata() if _branch and _branch.selected > 0 else def.branch if def else ""
	made.era = def.era if def else ""
	made.cell = free_cell(def.cell + Vector2i(1, 0) if def else Vector2i.ZERO)
	return made


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "tech_branches"


func _build(into: Control) -> void:
	_pages = TabContainer.new()
	_pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	into.add_child(_pages)
	var split := HSplitContainer.new()
	split.name = "Tree"
	split.add_theme_constant_override("separation", roundi(10 * unit))
	_pages.add_child(split)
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
	button(bar, "New line...", open_line, "Several technologies in a row that change the same value: Better tools I, II, III")
	button(bar, "Tidy up", tidy_up, "Lines the boxes up from left to right in the order they are needed")
	button(bar, "▶ Try in the game", func() -> void: play_with(TRY, "research"), "Starts the game with the Research window open")
	button(bar, "Definitions...", func() -> void: open_definitions(definitions_tab()), "Branches, eras, abilities, what can be unlocked, looks, the rows of the form, your own fields, templates")
	_search = LineEdit.new()
	_search.placeholder_text = "Search"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.x = 110 * unit
	_search.text_changed.connect(func(_text: String) -> void: _dim_others())
	bar.add_child(_search)
	_branch = OptionButton.new()
	_branch.item_selected.connect(func(_at: int) -> void: _dim_others())
	bar.add_child(_branch)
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
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.custom_minimum_size.x = 330 * unit
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(scroll)
	_form = VBoxContainer.new()
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_form.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(_form)
	_line = LinePage.new()
	_line.name = "New line"
	_line.screen = self
	_pages.add_child(_line)
	_pages.tab_changed.connect(func(at: int) -> void:
		if _pages.get_tab_control(at) == _line:
			_line.begin())
	_build_table()


func _build_table() -> void:
	_table = ThingTable.new()
	_table.name = "Table"
	_table.things = func() -> Dictionary: return _techs
	_table.columns = [
		{"key": "name", "title": "Name", "type": "text"}, {"key": "branch", "title": "Branch", "type": "choice", "list": ResearchLists.BRANCHES},
		{"key": "era", "title": "Era", "type": "choice", "list": ResearchLists.ERAS}, {"key": "days", "title": "Days", "type": "whole"},
		{"key": "cost", "title": "Cost", "type": "whole"}, {"key": "times", "title": "Times", "type": "whole"},
		{"key": "all_days", "title": "Days from the start", "type": "whole", "fixed": true, "get": func(tech: TechDef) -> int: return _path_sum(tech.id())[0]},
		{"key": "all_cost", "title": "Cost from the start", "type": "whole", "fixed": true, "get": func(tech: TechDef) -> int: return _path_sum(tech.id())[1]},
		{"key": "needs", "title": "Needs", "type": "text", "fixed": true, "get": func(tech: TechDef) -> String:
			return ", ".join(PackedStringArray(tech.needs.map(func(need: String) -> String: return _techs[need].name if _techs.has(need) else need)))},
		{"key": "unlocks", "title": "Unlocks", "type": "text", "fixed": true, "get": func(tech: TechDef) -> String: return ", ".join(PackedStringArray(tech.unlocks.map(Library.title_of)))},
		{"key": "about", "title": "Explanation", "type": "text"},
	] as Array[Dictionary]
	_table.edited.connect(func(_changed: Array) -> void:
		_forget_steps()
		_draw_tree()
		_build_form())
	_table.picked.connect(func(key: String) -> void:
		select(key)
		show_tree())
	_pages.add_child(_table)


## The tree with the selected technology in the middle.
func show_tree() -> void:
	_pages.current_tab = 0
	await get_tree().process_frame
	if def:
		_graph.scroll_offset = (Vector2(def.cell) + Vector2(0.4, 0.4)) * CELL * unit * _graph.zoom - _graph.size * 0.5


func open_line() -> void:
	_pages.current_tab = _pages.get_tab_idx_from_control(_line)
	_line.begin()


func _forget_steps() -> void:
	_history.clear()
	_future.clear()
	_show_steps()


## Reads the files again, without showing anything.
func reload() -> void:
	_techs = {}
	for key in keys():
		_techs[key] = read(key)


## All technologies for a picker.
func tech_things(but := "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: String in _techs:
		if key != but:
			result.append({"key": key, "title": _techs[key].name, "group": MadeLists.title(ResearchLists.BRANCHES, _techs[key].branch) if _techs[key].branch else "Technologies", "icon": _techs[key].icon})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["group"] < b["group"] if a["group"] != b["group"] else a["title"] < b["title"])
	return result


func refresh() -> void:
	reload()
	_fill_branches()
	_things = Library.things()
	_values = Values.list(true)
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	if def == null and not _techs.is_empty():
		def = _techs.values()[0]
	_draw_tree()
	_build_form()
	_table.refresh()
	if not _shown_once and is_visible_in_tree():
		_shown_once = true
		_show_start.call_deferred()


func _fill_branches() -> void:
	var now: String = _branch.get_selected_metadata() if _branch.selected > 0 else ""
	_branch.clear()
	_branch.add_item("All branches")
	_branch.set_item_metadata(0, "")
	for key: String in MadeLists.records(ResearchLists.BRANCHES):
		_branch.add_icon_item(DefinitionsWindow.swatch(MadeLists.value(ResearchLists.BRANCHES, key, "color")), MadeLists.title(ResearchLists.BRANCHES, key))
		_branch.set_item_metadata(-1, key)
		if key == now:
			_branch.select(_branch.item_count - 1)
	_branch.visible = _branch.item_count > 1


## What does not fit the search or the branch goes into the background.
func _dim_others() -> void:
	var wanted := _search.text.strip_edges().to_lower()
	var branch: String = _branch.get_selected_metadata() if _branch.selected > 0 else ""
	for child in _graph.get_children():
		if child is GraphNode and _techs.has(str(child.name)):
			var tech: TechDef = _techs[str(child.name)]
			var fits := (wanted == "" or wanted in tech.name.to_lower() or tech.unlocks.any(func(thing: String) -> bool: return wanted in Library.title_of(thing).to_lower())) and (branch == "" or tech.branch == branch)
			child.modulate.a = 1.0 if fits else 0.25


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
func free_cell(wanted: Vector2i, except: Resource = null) -> Vector2i:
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
	for tech: TechDef in _techs.values():
		if key in tech.excludes:
			tech.excludes.erase(key)
			save(tech)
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
	_dim_others()
	_show_warnings()


func _box(key: String) -> GraphNode:
	var tech: Resource = _techs[key]
	var box := GraphNode.new()
	box.name = key
	box.title = tech.name
	box.position_offset = Vector2(tech.cell) * CELL * unit
	box.custom_minimum_size = Vector2(160, 60) * unit
	box.selected = def == tech
	if MadeLists.has(ResearchLists.BRANCHES, tech.branch):
		for look: String in ["titlebar", "titlebar_selected"]:
			var bar := StyleBoxFlat.new()
			bar.bg_color = (MadeLists.value(ResearchLists.BRANCHES, tech.branch, "color") as Color).darkened(0.25 if look == "titlebar" else 0.0)
			bar.set_content_margin_all(5 * unit)
			box.add_theme_stylebox_override(look, bar)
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
		if Library.look(thing).get("icon"):
			var small := TextureRect.new()
			small.texture = Library.look(thing)["icon"]
			small.custom_minimum_size = Vector2(16, 16) * unit
			small.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			small.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			small.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(small)
	if MadeLists.has(ResearchLists.ERAS, tech.era):
		var era := caption(MadeLists.title(ResearchLists.ERAS, tech.era))
		era.add_theme_font_size_override("font_size", roundi(10 * unit))
		era.modulate = MadeLists.value(ResearchLists.ERAS, tech.era, "color")
		era.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(era)
	box.set_slot(0, true, 0, TITLE_COLOR, true, 0, TITLE_COLOR)
	return box


func _on_box_selected(box: Node) -> void:
	var tech: Resource = _techs.get(str(box.name))
	if _drawing or tech == null or tech == def:
		return
	def = tech
	_forget_steps()
	_build_form()


func _on_connect(from: StringName, _from_port: int, to: StringName, _to_port: int) -> void:
	join(from, to)


## to needs from. Returns false if it would go round in a circle.
func join(from: String, to: String) -> bool:
	if from == to or Library.depends_on(from, to, _techs):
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
	made.cell = free_cell(_cell_at((at + _graph.scroll_offset) / _graph.zoom))
	add(made, made.name)


## Selects without rebuilding the tree.
func _pick(key: String) -> void:
	if def != _techs[key]:
		def = _techs[key]
		_forget_steps()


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
			tech.cell = free_cell(cell, tech)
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
	_forget_steps()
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
			if Library.look(thing).is_empty():
				result.append("%s unlocks something that does not exist: %s" % [tech.name, thing])
		for effect: Resource in tech.effects:
			if effect and not values.has(effect.value):
				result.append("%s changes a value that does not exist: %s" % [tech.name, effect.value])
		if tech.branch and not MadeLists.has(ResearchLists.BRANCHES, tech.branch):
			result.append("%s is in a branch that does not exist any more: %s" % [tech.name, tech.branch])
		if tech.era and not MadeLists.has(ResearchLists.ERAS, tech.era):
			result.append("%s is in an era that does not exist any more: %s" % [tech.name, tech.era])
		if tech.event and MadeLists.thing("EventDef", tech.event) == null:
			result.append("%s brings an event that does not exist: %s" % [tech.name, tech.event])
		for value: String in tech.also_costs.keys() + tech.per_day.keys():
			if value not in values:
				result.append("%s costs something that does not exist: %s" % [tech.name, value])
		for condition: EventCondition in tech.conditions:
			if condition and not Values.exists(condition.value):
				result.append("%s has a condition about a value that does not exist: %s" % [tech.name, condition.value])
		var way := Library.path_to(key, _techs)
		for step in way:
			for other: String in _techs[step].excludes:
				if other in way:
					result.append("%s can never be known: on the way to it %s rules out %s." % [tech.name, _techs[step].name, _techs[other].name])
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
	form(_form, def, {
		"look": ["Name", func(to: Control, _name: String) -> void: look_row(to, "Name", "What the player reads about it")],
		"branch": ["Branch", _build_record_row.bind("branch", ResearchLists.BRANCHES, "(no branch)")],
		"era": ["Era", _build_record_row.bind("era", ResearchLists.ERAS, "(no era)")],
		"days": ["Takes", func(to: Control, name: String) -> void: number_row(to, name, def, "days", 1, 1000, 1, "days")],
		"cost": ["Cost", func(to: Control, name: String) -> void:
			number_row(to, name, def, "cost", 0, 100000, 1, Values.title_of("money"))
			_path_info(to)],
		"also_costs": ["Also costs", func(to: Control, name: String) -> void: amounts_row(to, name, def.also_costs, Values.prices().filter(func(thing: Dictionary) -> bool: return thing["key"] != "money"), 1.0, "Paid with it when the research begins")],
		"per_day": ["Every day", func(to: Control, name: String) -> void: amounts_row(to, name, def.per_day, Values.prices(), 0.5, "Paid every day while it is researched. When it cannot be paid the work stands still.")],
		"needs": ["Needs", func(to: Control, name: String) -> void: keys_row(to, name, def, "needs", tech_things(def.id()).filter(func(thing: Dictionary) -> bool: return thing["key"] in def.needs or not Library.depends_on(thing["key"], def.id(), _techs)), "+ Technology...", "Or pull a line in the tree")],
		"needs_count": ["How many of them", _build_needs_count],
		"conditions": ["Conditions", _build_conditions],
		"excludes": ["Rules out", func(to: Control, name: String) -> void: keys_row(to, name, def, "excludes", tech_things(def.id()), "+ Technology...", "Once one is known the other cannot be researched any more")],
		"unlocks": ["Unlocks", func(to: Control, name: String) -> void: keys_row(to, name, def, "unlocks", _things, "+ Thing...", "Something no technology unlocks can be used from the start of the game.")],
		"effects": ["Changes", _build_effects],
		"event": ["Event", _build_event],
		"times": ["How often", _build_times],
		"from_start": ["At the start", func(to: Control, name: String) -> void: flag_row(to, name, def, "from_start", "already known in a new game")],
		"hidden": ["Secret", func(to: Control, name: String) -> void: flag_row(to, name, def, "hidden", "not shown until it can begin")],
	})


func _build_record_row(to: Control, name: String, key: String, list: Dictionary, none: String) -> void:
	titled(to, name, record_picker(list, def.get(key), func(picked: String) -> void:
		remember()
		def.set(key, picked)
		changed(), none))


## Only shown when there is a choice.
func _build_needs_count(to: Control, name: String) -> void:
	if def.needs.size() < 2:
		return
	var names := ["All of them"]
	for count in range(1, def.needs.size()):
		names.append("Any %d of them" % count)
	titled(to, name, options(names, def.needs_count if def.needs_count < def.needs.size() else 0, func(at: int) -> void:
		remember()
		def.needs_count = at
		changed(true)))


func _build_conditions(to: Control, name: String) -> void:
	label(to, name, "title")
	for at in def.conditions.size():
		condition_row(to, def.conditions, at, Values.list(false))
	button(to, "+ Condition", func() -> void:
		remember()
		def.conditions.append(EventCondition.new())
		changed(true), "What must also be true to begin: money, items, buildings, days passed").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _build_effects(to: Control, name: String) -> void:
	label(to, name, "title")
	for at in def.effects.size():
		effect_row(to, def.effects, at, _values, Values.list(false))
	button(to, "+ Change a value", func() -> void:
		remember()
		def.effects.append(EventEffect.new())
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _build_event(to: Control, name: String) -> void:
	var things: Array[Dictionary] = [{"key": "", "title": "None", "group": ""}]
	var events := MadeLists.things("EventDef")
	for key: String in events:
		things.append({"key": key, "title": events[key].name, "group": "Events"})
	var pick := picker(things, def.event, func(key: String) -> void:
		remember()
		def.event = key
		changed())
	titled(to, name, pick).get_child(0).tooltip_text = "Comes when the research is finished"


func _build_times(to: Control, name: String) -> void:
	var row := HFlowContainer.new()
	var often := number_box(def.times, 0, 100, 1, func(value: float) -> void:
		remember()
		def.times = int(value)
		changed(true))
	often.suffix = "×"
	often.tooltip_text = "0 = again and again without end"
	row.add_child(often)
	if def.times != 1:
		row.add_child(caption("each time"))
		var more := number_box(def.growth, 0.1, 10, 0.05, func(value: float) -> void:
			remember()
			def.growth = value
			changed())
		more.suffix = "× as much"
		row.add_child(more)
	titled(to, name, row)


## Days and money for it and everything before it.
func _path_sum(key: String) -> Array[int]:
	var days := 0
	var cost := 0
	for step in Library.path_to(key, _techs):
		days += _techs[step].days
		cost += int(_techs[step].price().get("money", 0))
	return [days, cost]


## How long and how much until the player can have it at the earliest.
func _path_info(to: Control) -> void:
	if Library.path_to(def.id(), _techs).size() > 1:
		var sum := _path_sum(def.id())
		label(to, "With everything before it: %d days, %d %s." % [sum[0], sum[1], Values.title_of("money")], "dim")
