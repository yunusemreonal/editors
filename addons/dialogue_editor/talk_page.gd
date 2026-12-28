@tool
extends "res://addons/value_rows/value_screen.gd"
## The "Talks" page. Conversations on the left, the selected one as boxes joined by lines in the middle,
## and on the right: the selected box, when the conversation comes, and trying it out.
## Every conversation is one file in res://dialogue/; changes are saved right away.

const Source = preload("talk_source.gd")
const THEME := "res://ui/theme.tres"
const TRY := "TRY_TALK"
const BOX_SCENE := "res://mechanics/dialogue/talk_box.tscn"
const PORT_COLOR := Color("#f2d27a")
## Port number of "next" / "otherwise".
const NEXT := -1

enum Tab { BOX, COMES, TRY_IT }

## Shows the page that makes new ones.
var open_maker := Callable()
var _talks: VBoxContainer
var _name: LineEdit
var _find := ""
## Shown under: "who" or "kind".
var _sorted_by := "who"
var _graph: GraphEdit
var _box_buttons: HFlowContainer
var _problems: VBoxContainer
var _summary: Label
var _tabs: TabContainer
## The boxes and the form.
var _middle: SplitContainer
var _box_form: VBoxContainer
var _talk_form: VBoxContainer
var _characters: Dictionary[String, CharacterDef] = {}
## Id of the selected box.
var _at := ""
## Box name -> what each of its ports is: number of the answer, or NEXT.
var _ports := {}
var _drawing := false
## Line whose text field gets the cursor after the form is rebuilt.
var _focus_line := -1
var _focus_answer := -1

# Trying it
var _stage: SubViewportContainer
var _screen: SubViewport
var _talk_box: TalkBox
var _pretend_box: VBoxContainer
var _log: Label
## Values of the trial; the game's own values are not touched.
var _pretend := {}
var _trial_memory := {}


func folder() -> String:
	return ValueList.TALKS


func is_mine(file: Resource) -> bool:
	return file is TalkDef


func make_new(title: String) -> Resource:
	var made: TalkDef = fresh(TalkDef.new())
	made.name = title
	made.who = def.who if def else (_characters.keys()[0] if _characters else "")
	made.kind = def.kind if def and _sorted_by == "kind" else ""
	made.blocks.clear()
	var first: TalkBlock = fresh(TalkBlock.new())
	first.id = "b1"
	first.kind = _kind_that("talk")
	first.lines.append(_new_line(made.who))
	made.blocks.append(first)
	made.start = first.id
	return made


func _new_line(who: String) -> TalkLine:
	var made: TalkLine = fresh(TalkLine.new())
	made.who = who
	made.mood = CharacterLists.usual_mood()
	return made


## The first kind of box that does this.
static func _kind_that(does: String) -> String:
	for key: String in MadeLists.records(TalkLists.BOXES):
		if MadeLists.value(TalkLists.BOXES, key, "does") == does:
			return key
	return ""


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "talk_boxes" if _tabs.current_tab == Tab.BOX else "talk_kinds"


# --- The screen ---------------------------------------------------------------


func _build(into: Control) -> void:
	var outer := HSplitContainer.new()
	outer.add_theme_constant_override("separation", roundi(8 * unit))
	into.add_child(outer)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 180 * unit
	outer.add_child(left)
	var row := HBoxContainer.new()
	left.add_child(row)
	_name = LineEdit.new()
	_name.placeholder_text = "New conversation"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	row.add_child(_name)
	button(row, "Add", _create_typed)
	var search := LineEdit.new()
	search.placeholder_text = "Search in names and words"
	search.clear_button_enabled = true
	search.text_changed.connect(func(text: String) -> void:
		_find = text.to_lower()
		_fill_list())
	left.add_child(search)
	var sort_row := HBoxContainer.new()
	left.add_child(sort_row)
	sort_row.add_child(options(["By character", "By kind"], 0, func(to: int) -> void:
		_sorted_by = "kind" if to == 1 else "who"
		_fill_list()))
	button(sort_row, "Pattern...", func() -> void: open_maker.call(), "A new conversation from a pattern")
	_talks = _scroll(left)
	_talks.add_theme_constant_override("separation", roundi(3 * unit))
	_middle = SplitContainer.new()
	_middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_middle.add_theme_constant_override("separation", roundi(8 * unit))
	outer.add_child(_middle)
	_middle.add_child(_build_middle())
	_tabs = TabContainer.new()
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_middle.add_child(_tabs)
	resized.connect(_arrange)
	_box_form = _page("Box")
	_talk_form = _page("When it comes")
	_build_trial()
	_tabs.tab_changed.connect(func(tab: int) -> void:
		if tab == Tab.TRY_IT:
			play_from(def.start if def else "")
		else:
			_stop_trial())


func try_in_game() -> void:
	var scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if scene == "":
		OS.alert("The project has no main scene yet. Choose one in Project Settings > Application > Run.")
	elif def:
		play_with(TRY, def.id(), scene)


## Little room: the form is under the boxes. Much room: next to them.
func _arrange() -> void:
	var tall := size.x < 1150 * unit
	_middle.vertical = tall
	_tabs.custom_minimum_size.x = 0.0 if tall else 420 * unit


func _build_middle() -> Control:
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.custom_minimum_size.x = 340 * unit
	var bar := HFlowContainer.new()
	middle.add_child(bar)
	_box_buttons = HFlowContainer.new()
	middle.add_child(_box_buttons)
	middle.move_child(_box_buttons, 0)
	button(bar, "Tidy up", tidy_up, "Lines the boxes up from left to right")
	button(bar, "▶ Try this box", func() -> void:
		_tabs.current_tab = Tab.TRY_IT
		play_from(_at))
	button(bar, "▶ In the game", try_in_game, "Starts the game with this conversation")
	_graph = GraphEdit.new()
	_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph.custom_minimum_size.y = 200 * unit
	_graph.right_disconnects = true
	_graph.show_arrange_button = false
	_graph.minimap_enabled = false
	_graph.show_grid = false
	_graph.show_grid_buttons = false
	_graph.show_minimap_button = false
	_graph.zoom_min = 0.3
	_graph.snapping_enabled = false
	_graph.connection_request.connect(func(from: StringName, port: int, to: StringName, _to_port: int) -> void: link(from, port, to))
	_graph.disconnection_request.connect(func(from: StringName, port: int, _to: StringName, _to_port: int) -> void: link(from, port, ""))
	_graph.connection_to_empty.connect(_on_pulled_to_empty)
	_graph.node_selected.connect(_on_box_selected)
	_graph.end_node_move.connect(_on_boxes_moved)
	_graph.delete_nodes_request.connect(func(names: Array) -> void: delete_blocks(names.map(func(each: StringName) -> String: return str(each))))
	middle.add_child(_graph)
	label(middle, "Pull a line from an answer to a box, or into empty space for a new one.", "dim")
	_summary = label(middle, "", "dim")
	_problems = VBoxContainer.new()
	_problems.add_theme_constant_override("separation", 0)
	middle.add_child(_problems)
	return middle


func _scroll(parent: Control) -> VBoxContainer:
	return _column(parent, 0)


func _page(title: String) -> VBoxContainer:
	var box := _scroll(_tabs)
	box.get_parent().name = title
	return box


func refresh() -> void:
	if not is_visible_in_tree():
		return
	read_values()
	clear(_box_buttons)
	for kind: String in MadeLists.records(TalkLists.BOXES):
		button(_box_buttons, "+ " + MadeLists.title(TalkLists.BOXES, kind), func() -> void: add_block(kind), MadeLists.value(TalkLists.BOXES, kind, "about"))
	_characters = CharacterDef.all()
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	var all := keys()
	if def == null and not all.is_empty():
		def = read(all[0])
	if def and def.block(_at) == null:
		_at = def.start
	_fill_list()
	_draw_graph()
	_build_box_form()
	_build_talk_form()
	if is_visible_in_tree() and _tabs.current_tab == Tab.TRY_IT:
		play_from(def.start if def else "")


func select(key: String) -> void:
	_at = ""
	_pretend.clear()
	_trial_memory.clear()
	def = read(key)
	_history.clear()
	_future.clear()
	refresh()
	_show_all.call_deferred()


func _on_changed(rebuild: bool) -> void:
	if def.block(_at) == null:
		_at = def.start
	if rebuild:
		_draw_graph()
		_build_box_form.call_deferred()
		_build_talk_form.call_deferred()
		_fill_list()
	else:
		_update_box(_at)
		_show_warnings()


## Everything fits on the screen, if it is not too much.
func _show_all() -> void:
	# The boxes find their height a little after they are made.
	await get_tree().create_timer(0.1).timeout
	var corner := Vector2.INF
	var end := -Vector2.INF
	for child in _graph.get_children():
		if child is GraphNode:
			corner = corner.min(child.position_offset)
			end = end.max(child.position_offset + child.size)
	if corner == Vector2.INF or _graph.size.x < 10.0:
		return
	var margin := Vector2(24, 24) * unit
	var need := end - corner + margin * 2.0 + Vector2(0, 40 * unit)
	_graph.zoom = clampf(minf(_graph.size.x / need.x, _graph.size.y / need.y), 0.5, 1.0)
	_graph.scroll_offset = (corner - margin) * _graph.zoom - Vector2(0, 30 * unit)


# --- List ---------------------------------------------------------------------


func _create_typed() -> void:
	var title := _name.text.strip_edges()
	if title:
		_name.text = ""
		create(title)


func _delete_note(key: String) -> String:
	var users := PackedStringArray()
	for other in keys():
		var talk: TalkDef = read(other)
		if other != key and _all_checks(talk).any(func(check: ValueCheck) -> bool: return check and check.value == ValueList.SEEN + key):
			users.append(talk.name)
	return "These ask whether it was had: %s." % ", ".join(users) if users else ""


## Under the character they are had with, or under their kind; the one that comes first is on top.
func _fill_list() -> void:
	clear(_talks)
	var groups := {}
	if _sorted_by == "kind":
		for kind: String in MadeLists.records(TalkLists.KINDS):
			groups[kind] = []
	for key in keys():
		var talk: TalkDef = read(key)
		if _find == "" or _words_of(talk).to_lower().contains(_find):
			groups.get_or_add(talk.get(_sorted_by), []).append(talk)
	for group: String in groups:
		if groups[group].is_empty():
			continue
		var character: CharacterDef = _characters.get(group)
		var title := label(_talks, "")
		if _sorted_by == "kind":
			title.text = MadeLists.title(TalkLists.KINDS, group) if group else "No kind"
			title.add_theme_color_override("font_color", _readable(MadeLists.value(TalkLists.KINDS, group, "color")) if group else Color(1, 1, 1, 0.6))
		else:
			title.text = character.name if character else ("%s (missing)" % group if group else "Started by code, or by nobody")
			title.add_theme_color_override("font_color", _readable(character.color) if character else Color(1, 1, 1, 0.6))
		groups[group].sort_custom(func(a: TalkDef, b: TalkDef) -> bool: return a.worth() > b.worth())
		for talk: TalkDef in groups[group]:
			var sign := str(MadeLists.value(TalkLists.REPEATS, talk.repeat, "sign")) if talk.repeat else ""
			var item := button(_talks, (sign + "  " if sign else "") + talk.name, select.bind(talk.id()), talk.name + ("\n" + MadeLists.title(TalkLists.REPEATS, talk.repeat) if talk.repeat else ""))
			item.alignment = HORIZONTAL_ALIGNMENT_LEFT
			item.clip_text = true
			item.toggle_mode = true
			item.button_pressed = talk == def
			if _sorted_by == "who" and talk.kind:
				item.icon = record_mark(TalkLists.KINDS, talk.kind)
				item.add_theme_constant_override("icon_max_width", roundi(12 * unit))
				plain_icon(item)


## Colors chosen for a light window can be too dark for the editor.
static func _readable(color: Color) -> Color:
	return color if color.v > 0.75 else Color.from_hsv(color.h, color.s * 0.7, 0.88)


func _words_of(talk: TalkDef) -> String:
	var words := PackedStringArray([talk.name])
	for block in talk.blocks:
		for said in block.lines:
			words.append(said.text)
		for answer in block.answers:
			words.append(answer.text)
	return "\n".join(words)


func _all_checks(talk: TalkDef) -> Array:
	var result: Array = talk.checks.duplicate()
	for block in talk.blocks:
		for said in block.lines:
			result.append_array(said.checks)
		for answer in block.answers:
			result.append_array(answer.checks)
	return result


func _all_changes(talk: TalkDef) -> Array:
	var result := []
	for block in talk.blocks:
		result.append_array(block.changes)
		for answer in block.answers:
			result.append_array(answer.changes)
	return result


# --- Boxes --------------------------------------------------------------------


func _draw_graph() -> void:
	_drawing = true
	_ports.clear()
	_graph.clear_connections()
	for child in _graph.get_children():
		if child is GraphNode:
			_graph.remove_child(child)
			child.queue_free()
	if def:
		for block in def.blocks:
			var node := GraphNode.new()
			node.name = block.id
			node.position_offset = block.place * unit
			node.custom_minimum_size.x = 220 * unit
			node.selected = block.id == _at
			_graph.add_child(node)
			_fill_box(node, block)
		for block in def.blocks:
			var ports: Array = _ports[block.id]
			for port in ports.size():
				var to: String = block.next if ports[port] == NEXT else block.answers[ports[port]].next
				if to and def.block(to):
					_graph.connect_node(block.id, port, to, 0)
	_drawing = false
	_show_warnings()


func _node(id: String) -> GraphNode:
	return _graph.get_node_or_null(NodePath(id)) as GraphNode if id else null


## Only the words; the rows stay, so the lines between the boxes stay too.
func _update_box(id: String) -> void:
	var node := _node(id)
	var block: TalkBlock = def.block(id) if def else null
	if node and block:
		_name_box(node, block)
		var texts := _texts(block)
		for i in mini(texts.size(), node.get_child_count()):
			(node.get_child(i) as Label).text = texts[i]


func _fill_box(node: GraphNode, block: TalkBlock) -> void:
	_name_box(node, block)
	var texts := _texts(block)
	var ports := []
	for i in block.answers.size():
		ports.append(i)
	if _has_next(block):
		ports.append(NEXT)
	_ports[block.id] = ports
	var first_port := texts.size() - ports.size()
	for i in texts.size():
		var words := Label.new()
		words.text = texts[i]
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i == 0:
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		else:
			words.modulate = Color(1, 1, 1, 0.7) if i < first_port else PORT_COLOR
			words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			words.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if i >= first_port else HORIZONTAL_ALIGNMENT_LEFT
		words.custom_minimum_size.x = 200 * unit
		node.add_child(words)
		node.set_slot(i, i == 0, 0, Color.WHITE, i >= first_port, 0, PORT_COLOR)


func _name_box(node: GraphNode, block: TalkBlock) -> void:
	var color: Color = MadeLists.value(TalkLists.BOXES, block.kind, "color")
	var title := MadeLists.title(TalkLists.BOXES, block.kind)
	if block.does() == "talk":
		var who: CharacterDef = _characters.get(block.lines[0].who) if block.lines else null
		title = who.name if who else (title if block.kind != _kind_that("talk") else "..." if block.lines else "Choice")
		color = who.color if who else color
	elif block.does() == "other":
		var to: Resource = read(block.other)
		title += ": " + (to.name if to else "?")
	node.title = ("★ " if block.id == def.start else "") + title
	for state in ["titlebar", "titlebar_selected"]:
		var style := StyleBoxFlat.new()
		style.bg_color = color.darkened(0.45 if state == "titlebar" else 0.2)
		style.set_content_margin_all(5 * unit)
		style.content_margin_left = 10 * unit
		style.corner_radius_top_left = roundi(4 * unit)
		style.corner_radius_top_right = roundi(4 * unit)
		node.add_theme_stylebox_override(state, style)


## A way on without choosing: there are no answers, or all of them may be closed.
func _has_next(block: TalkBlock) -> bool:
	return block.does() != "talk" or block.seconds > 0.0 or block.answers.all(func(answer: TalkAnswer) -> bool: return not answer.checks.is_empty() or answer.once)


## What stands in the box, row by row. First the words, then the changes, last one row for each port.
func _texts(block: TalkBlock) -> PackedStringArray:
	var said := PackedStringArray()
	for at in block.lines.size():
		var spoken := block.lines[at]
		var who: CharacterDef = _characters.get(spoken.who)
		var before := "%s: " % who.name if who and at > 0 and block.lines[at - 1].who != spoken.who else ""
		said.append(before + ("⚿ " if spoken.checks else "") + (_short(spoken.text, 90) if spoken.text else "(empty)"))
	if said.size() > 4:
		said = said.slice(0, 3) + PackedStringArray(["+ %d more lines" % (block.lines.size() - 3)])
	if block.does() != "talk":
		said = PackedStringArray([{"check": "The first way that is open:", "chance": "One of these by chance:", "turns": "One after the other, each time the next:", "other": "Goes on there" + (", then comes back" if block.next else "")}.get(block.does(), "")])
	if block.note:
		said.append("✎ " + _short(block.note, 90))
	if said and said[0] == "":
		said.remove_at(0)
	var result := PackedStringArray(["\n".join(said)])
	if block.changes:
		result.append("⚙ " + _changes_text(block.changes))
	for answer in block.answers:
		var when := ValueList.checks_text(answer.checks, values)
		if block.has_ways():
			var name := answer.text + (": " if answer.text and when else "")
			result.append(name + (when if when else "" if answer.text else "always" if block.does() == "check" else "way %d" % (block.answers.find(answer) + 1)) + ("  ×%s" % ValueList.short(answer.weight) if block.does() == "chance" and answer.weight != 1.0 else ""))
		else:
			result.append(_short(answer.text if answer.text else "(empty)", 40) + ("  ⚿" if when else "") + ("  1×" if answer.once else "") + ("  ⚙" if answer.changes else ""))
	if _has_next(block):
		result.append(("after %s s" % ValueList.short(block.seconds) if block.seconds > 0.0 else "otherwise") if block.answers or block.does() == "check" else ("then" if block.next else "the end"))
	return result


func _changes_text(changes: Array[ValueChange]) -> String:
	return ", ".join(changes.map(func(change: ValueChange) -> String: return ValueList.change_text(change, values)))


static func _short(text: String, letters: int) -> String:
	text = text.replace("\n", " ")
	return text if text.length() <= letters else text.left(letters - 1).strip_edges() + "…"


func _on_box_selected(node: Node) -> void:
	if _drawing or def == null or _at == str(node.name):
		return
	_at = node.name
	_build_box_form()
	if _tabs.current_tab != Tab.BOX:
		_tabs.current_tab = Tab.BOX


## Selects a box and brings it into view.
func go_to(id: String) -> void:
	_at = id
	_tabs.current_tab = Tab.BOX
	_build_box_form()
	_drawing = true
	for child in _graph.get_children():
		if child is GraphNode:
			child.selected = child.name == id
	_drawing = false
	var node := _node(id)
	if node:
		_graph.scroll_offset = (node.position_offset + node.size * 0.5) * _graph.zoom - _graph.size * 0.5


func _free_id() -> String:
	var number: int = def.blocks.size() + 1
	while def.block("b%d" % number):
		number += 1
	return "b%d" % number


func _make_block(kind: String, place: Vector2, who := "") -> TalkBlock:
	var made: TalkBlock = fresh(TalkBlock.new())
	made.id = _free_id()
	made.kind = kind
	made.place = place
	match made.does():
		"talk":
			if made.lines.is_empty():
				made.lines.append(_new_line("" if MadeLists.value(TalkLists.BOXES, kind, "silent") else who if who else def.who))
		"check":
			var way: TalkAnswer = fresh(TalkAnswer.new())
			way.checks.append(ValueCheck.new())
			made.answers.append(way)
		"chance", "turns":
			for i in 2:
				made.answers.append(fresh(TalkAnswer.new()))
	def.blocks.append(made)
	if def.block(def.start) == null:
		def.start = made.id
	return made


## Next to the selected box; joined to it if it does not lead anywhere yet.
func add_block(kind: String) -> void:
	if def == null:
		return
	remember()
	var now: TalkBlock = def.block(_at)
	var made := _make_block(kind, now.place + Vector2(290, 0) if now else Vector2.ZERO)
	while def.blocks.any(func(other: TalkBlock) -> bool: return other != made and other.place.distance_to(made.place) < 60.0):
		made.place.y += 150.0
	if now and now.answers.is_empty() and now.next == "":
		now.next = made.id
	_at = made.id
	_focus_line = 0
	_tabs.current_tab = Tab.BOX
	changed(true)


## A copy of the selected box, leading to the same places.
func duplicate_block() -> void:
	var now: TalkBlock = def.block(_at)
	if now:
		remember()
		var made: TalkBlock = now.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		made.id = _free_id()
		made.place += Vector2(30, 40)
		def.blocks.append(made)
		_at = made.id
		changed(true)


func delete_blocks(ids: Array) -> void:
	if def == null or ids.is_empty():
		return
	remember()
	def.blocks.assign(def.blocks.filter(func(block: TalkBlock) -> bool: return not block.id in ids))
	for block in def.blocks:
		if block.next in ids:
			block.next = ""
		for answer in block.answers:
			if answer.next in ids:
				answer.next = ""
	if def.start in ids:
		def.start = def.blocks[0].id if def.blocks else ""
	changed(true)


## Joins a port to a box; "" removes the line.
func link(from: String, port: int, to: String) -> void:
	var block: TalkBlock = def.block(from)
	if block == null or port >= _ports[from].size():
		return
	remember()
	var which: int = _ports[from][port]
	if which == NEXT:
		block.next = to
	else:
		block.answers[which].next = to
	changed(true)


func _on_pulled_to_empty(from: StringName, port: int, at: Vector2) -> void:
	remember()
	var made := _make_block(_kind_that("talk"), (at + _graph.scroll_offset) / _graph.zoom / unit)
	var which: int = _ports[str(from)][port]
	if which == NEXT:
		def.block(from).next = made.id
	else:
		def.block(from).answers[which].next = made.id
	_at = made.id
	_focus_line = 0
	_tabs.current_tab = Tab.BOX
	changed(true)


func _on_boxes_moved() -> void:
	var moved: Array = def.blocks.filter(func(block: TalkBlock) -> bool: return not _node(block.id).position_offset.is_equal_approx(block.place * unit))
	if moved:
		remember()
		for block: TalkBlock in moved:
			block.place = _node(block.id).position_offset / unit
		_save_soon()


## Column: how many boxes come before it. Answers from top to bottom.
func tidy_up() -> void:
	if def == null:
		return
	remember()
	var column := {def.start: 0}
	var order := [def.start]
	var at := 0
	while at < order.size():
		var block: TalkBlock = def.block(order[at])
		at += 1
		if block:
			for to: String in _ways(block):
				if to and not column.has(to) and def.block(to):
					column[to] = column[block.id] + 1
					order.append(to)
	var last: int = column.values().max()
	for block in def.blocks:
		if not column.has(block.id):
			column[block.id] = last + 1
			order.append(block.id)
	var heights := {}
	for id: String in order:
		var block: TalkBlock = def.block(id)
		if block:
			var y: float = heights.get(column[id], 0.0)
			block.place = Vector2(column[id] * 290.0, y)
			heights[column[id]] = y + _node(id).size.y / unit + 24.0
	changed(true)
	_show_all()


func _ways(block: TalkBlock) -> Array:
	var result := block.answers.map(func(answer: TalkAnswer) -> String: return answer.next)
	if _has_next(block):
		result.append(block.next)
	return result


# --- What is wrong ------------------------------------------------------------


## [text, id of the box ("" if none)]
func problems() -> Array[Array]:
	var result: Array[Array] = []
	if def == null:
		return result
	if def.block(def.start) == null:
		return [["The conversation has no boxes.", ""]]
	var reached := {def.start: true}
	var open := [def.start]
	while open:
		for to: String in _ways(def.block(open.pop_back())):
			if def.block(to) and not reached.has(to):
				reached[to] = true
				open.append(to)
	for block in def.blocks:
		var title := _short(block.lines[0].text, 24) if block.lines and block.lines[0].text else (MadeLists.title(TalkLists.BOXES, block.kind) if block.does() != "talk" else "Empty box")
		if not reached.has(block.id):
			result.append(["\"%s\" is never reached: no line leads to it." % title, block.id])
		for said in block.lines:
			if said.text.strip_edges() == "":
				result.append(["\"%s\": a line is empty." % title, block.id])
			if said.who and not _characters.has(said.who):
				result.append(["\"%s\": there is no character \"%s\"." % [title, said.who], block.id])
			_look_at_values(result, title, block.id, said.checks, [])
			for key in _names_in(said.text):
				if ValueList.find(key, values).is_empty() and not MadeLists.has(TalkLists.WORDS, key):
					result.append(["\"%s\": {%s} is not a value of the game." % [title, key], block.id])
		for answer in block.answers:
			if block.does() == "talk" and answer.text.strip_edges() == "":
				result.append(["\"%s\": an answer is empty." % title, block.id])
			_look_at_values(result, title, block.id, answer.checks, answer.changes)
		_look_at_values(result, title, block.id, [], block.changes)
		if block.does() == "other" and read(block.other) == null:
			result.append(["\"%s\": no conversation is chosen." % title, block.id])
		if not MadeLists.has(TalkLists.BOXES, block.kind):
			result.append(["\"%s\": there is no kind of box \"%s\"." % [title, block.kind], block.id])
	_look_at_values(result, "When it comes", "", def.checks, [])
	return result


func _look_at_values(result: Array[Array], title: String, id: String, checks: Array, changes: Array) -> void:
	for row: Resource in checks + changes:
		if row and ValueList.find(row.value, values).is_empty():
			result.append(["%s: %s" % [title, "\"%s\" is not a value of the game." % row.value if row.value else "a condition or change has no value chosen."], id])


## Names of values in {braces}; of {raining?wet:dry} only "raining".
static func _names_in(text: String) -> PackedStringArray:
	var result := PackedStringArray()
	for part in text.split("{").slice(1):
		if part.contains("}"):
			result.append(part.get_slice("}", 0).get_slice("?", 0))
	return result


func _show_warnings() -> void:
	clear(_problems)
	if def == null:
		_summary.text = ""
		return
	var lines := 0
	var words := 0
	for block in def.blocks:
		lines += block.lines.size()
		for said in block.lines:
			words += said.text.split(" ", false).size()
	_summary.text = "%d boxes, %d lines, %d words." % [def.blocks.size(), lines, words]
	var found := problems()
	for problem in found.slice(0, 4):
		var item := button(_problems, "⚠ " + problem[0], func() -> void:
			if problem[1]:
				go_to(problem[1])
			else:
				_tabs.current_tab = Tab.COMES, "Click to go there")
		item.flat = true
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.clip_text = true
		item.modulate = Color(1, 0.8, 0.4)
	if found.size() > 4:
		label(_problems, "and %d more" % (found.size() - 4), "warning")


# --- The selected box ---------------------------------------------------------


func _build_box_form() -> void:
	clear(_box_form)
	if def == null:
		label(_box_form, "Add your first conversation on the left.")
		return
	var block: TalkBlock = def.block(_at)
	if block == null:
		label(_box_form, "Select a box, or add one.")
		return
	var head := HFlowContainer.new()
	_box_form.add_child(head)
	button(head, "Undo", undo).disabled = _history.is_empty()
	button(head, "Duplicate", duplicate_block)
	button(head, "Delete", func() -> void: delete_blocks([_at])).modulate = Color(1, 0.6, 0.55)
	button(head, "★ Starts here" if def.start == _at else "☆ Start here", func() -> void:
		remember()
		def.start = _at
		changed(true), "The conversation begins with this box").disabled = def.start == _at
	head.add_child(_short_picker(TalkLists.BOXES, block.kind, func(to: String) -> void:
		remember()
		block.kind = to
		if block.does() == "talk" and block.lines.is_empty() and block.answers.is_empty():
			block.lines.append(_new_line(def.who))
		changed(true)))
	match block.does():
		"talk":
			_lines_form(block)
		"other":
			var others: Array[Dictionary] = []
			for key in keys():
				if key != def.id():
					others.append({"key": key, "title": read(key).name, "group": _name_of(read(key).who)})
			titled(_box_form, "Goes on in", picker(others, block.other, func(to: String) -> void:
				remember()
				block.other = to
				changed(true)))
		_:
			label(_box_form, MadeLists.value(TalkLists.BOXES, block.kind, "about"), "dim")
	form(_box_form, block, {
		"changes": ["When this box is reached", func(parent: Control, title: String) -> void:
			label(parent, title, "title")
			changes_box(parent, block.changes)],
		"answers": ["Answers of the player", func(parent: Control, title: String) -> void: _answer_rows(parent, title, block)],
		"seconds": ["Time to answer", func(parent: Control, title: String) -> void:
			if block.does() == "talk" and block.answers:
				number_row(parent, title, block, "seconds", 0, 600, 0.5, "s", "0: as long as it takes. Afterwards the way \"after ... s\" comes.").value_changed.connect(func(_to: float) -> void: changed(true))],
		"look": ["Look of the window", func(parent: Control, title: String) -> void:
			if block.does() == "talk":
				record_row(parent, title, block, "look", TalkLists.LOOKS, "as usual")],
		"note": ["Note for you", func(parent: Control, title: String) -> void: titled(parent, title, line(block, "note", "shown in the box, never in the game"))],
	})


func _name_of(who: String) -> String:
	return _characters[who].name if _characters.has(who) else who


func _answer_rows(parent: Control, title: String, block: TalkBlock) -> void:
	var talks_on := block.does() == "talk"
	if talks_on or block.has_ways():
		label(parent, title if talks_on else "Ways", "title")
		for i in block.answers.size():
			_answer_form(parent, block, i)
		button(parent, "+ Answer" if talks_on else "+ Way", func() -> void:
			remember()
			var made: TalkAnswer = fresh(TalkAnswer.new())
			if block.does() == "check":
				made.checks.append(ValueCheck.new())
			# What came next without answers now comes after the first one.
			elif talks_on and block.answers.is_empty():
				made.next = block.next
				block.next = ""
			block.answers.append(made)
			_focus_answer = block.answers.size() - 1
			changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_target_row(parent, ("If time is up" if block.seconds > 0.0 else "Otherwise") if block.answers or block.does() == "check" else "Then", block.next, func(to: String) -> void: block.next = to).visible = _has_next(block)


func _lines_form(block: TalkBlock) -> void:
	for i in block.lines.size():
		var said := block.lines[i]
		var who: CharacterDef = _characters.get(said.who)
		var row := HBoxContainer.new()
		_box_form.add_child(row)
		var face := TextureRect.new()
		face.texture = who.face(said.mood) if who else null
		face.custom_minimum_size = Vector2(52, 52) * unit
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(face)
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(column)
		var top := HFlowContainer.new()
		column.add_child(top)
		top.add_child(_who_picker(said.who, "Nobody", func(key: String) -> void:
			remember()
			said.who = key
			changed(true)))
		if who:
			top.add_child(mood_picker(said, "mood", who))
		button(top, "⋯" if not (said.checks or said.recording or said.sound) else "⚙", func() -> void:
			said.set_meta("open", not said.get_meta("open", false))
			_build_box_form(), "Only if..., the voice of an actor, a sound")
		_move_buttons(top, block.lines, i)
		var edit := area(said, "text", "What is said. Enter: next line, Shift+Enter: new row in the same line", 34)
		edit.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not event.shift_pressed:
				edit.accept_event()
				add_line(block, i + 1))
		column.add_child(edit)
		if said.get_meta("open", false):
			form(column, said, {
				"checks": ["Said only if", func(parent: Control, title: String) -> void:
					label(parent, title, "dim")
					checks_box(parent, said.checks)],
				"recording": ["Spoken by an actor", func(parent: Control, title: String) -> void: file_row(parent, title, said, "recording", "sound", "The words as spoken; the voice of the character is silent then")],
				"sound": ["Sound", func(parent: Control, title: String) -> void: file_row(parent, title, said, "sound", "sound", "Heard when the line comes")],
			})
		top.add_child(_insert_menu(edit))
		top.move_child(top.get_child(-1), 1)
		if _focus_line == i:
			_focus_line = -1
			edit.grab_focus.call_deferred()
	button(_box_form, "+ Line", func() -> void: add_line(block, block.lines.size())).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


## A new line said by the one before it.
func add_line(block: TalkBlock, at: int) -> void:
	remember()
	block.lines.insert(at, _new_line(block.lines[at - 1].who if at > 0 else def.who))
	_focus_line = at
	changed(true)


func _who_picker(now: String, nobody: String, picked: Callable) -> OptionButton:
	var people: Array[Dictionary] = [{"key": "", "title": nobody, "group": ""}]
	for key in _characters:
		people.append({"key": key, "title": _characters[key].name, "group": "", "icon": _characters[key].face(CharacterLists.usual_mood())})
	var made := picker(people, now, picked)
	made.custom_minimum_size.x = 90 * unit
	return made


## Up, down, remove.
func _move_buttons(parent: Control, list: Array, at: int) -> void:
	button(parent, "↑", func() -> void: _swap(list, at, at - 1), "Move up").disabled = at == 0
	button(parent, "↓", func() -> void: _swap(list, at, at + 1), "Move down").disabled = at == list.size() - 1
	button(parent, "×", func() -> void:
		remember()
		list.remove_at(at)
		changed(true), "Remove")


func _swap(list: Array, a: int, b: int) -> void:
	remember()
	var kept: Variant = list[a]
	list[a] = list[b]
	list[b] = kept
	changed(true)


## Values and effects that can be put into the words.
func _insert_menu(edit: TextEdit) -> MenuButton:
	var menu := MenuButton.new()
	menu.text = "{ }"
	menu.flat = false
	menu.tooltip_text = "Put a value of the game or an effect into the words"
	var popup := menu.get_popup()
	popup.add_separator("The selected words")
	for effect: String in MadeLists.records(TalkLists.EFFECTS):
		popup.add_item(MadeLists.title(TalkLists.EFFECTS, effect))
		popup.set_item_metadata(-1, [MadeLists.value(TalkLists.EFFECTS, effect, "before"), MadeLists.value(TalkLists.EFFECTS, effect, "after")])
	if MadeLists.records(TalkLists.WORDS):
		popup.add_separator("Own words")
	for word: String in MadeLists.records(TalkLists.WORDS):
		popup.add_item(MadeLists.title(TalkLists.WORDS, word))
		popup.set_item_metadata(-1, "{%s}" % word)
	popup.add_separator("A value")
	for value in values:
		if value["key"].is_valid_ascii_identifier() or value["key"].begins_with("now:") or value["key"].begins_with("item:"):
			popup.add_item(value["title"])
			popup.set_item_metadata(-1, "{%s}" % value["key"])
	popup.add_separator("One of two texts")
	for value in values:
		if value["kind"] == "yes_no" and value["key"].is_valid_ascii_identifier():
			popup.add_item(value["title"] + "?")
			popup.set_item_metadata(-1, "{%s?yes:no}" % value["key"])
	popup.add_separator()
	popup.add_item("Change effects and words...")
	popup.set_item_metadata(-1, null)
	popup.index_pressed.connect(func(at: int) -> void:
		var what: Variant = popup.get_item_metadata(at)
		if what == null:
			open_definitions("talk_effects")
			return
		if what is Array:
			edit.insert_text_at_caret(what[0] + edit.get_selected_text() + what[1])
		else:
			edit.insert_text_at_caret(what)
		edit.grab_focus())
	return menu


func _answer_form(parent: Control, block: TalkBlock, at: int) -> void:
	var answer := block.answers[at]
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.05)
	style.set_corner_radius_all(roundi(4 * unit))
	style.set_content_margin_all(6 * unit)
	frame.add_theme_stylebox_override("panel", style)
	parent.add_child(frame)
	var column := VBoxContainer.new()
	frame.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	var spoken := block.does() == "talk"
	var edit := line(answer, "text", "What the player says" if spoken else "Way %d: name, only for you" % (at + 1))
	top.add_child(edit)
	if _focus_answer == at:
		_focus_answer = -1
		edit.grab_focus.call_deferred()
	_move_buttons(top, block.answers, at)
	form(column, answer, {
		"checks": ["Only if", func(box: Control, title: String) -> void:
			checks_box(box, answer.checks, "+ %s..." % title)
			if answer.checks and spoken:
				titled(box, "If not possible", _short_picker(TalkLists.LOCKS, answer.locked if answer.locked else TalkLists.first_of(TalkLists.LOCKS), func(to: String) -> void:
					remember()
					answer.locked = to
					changed()))],
		"changes": ["Changes", func(box: Control, _title: String) -> void: changes_box(box, answer.changes)],
		"tone": ["Kind", func(box: Control, title: String) -> void:
			if spoken:
				record_row(box, title, answer, "tone", TalkLists.TONES, "(no kind)", "", false)],
		"weight": ["Weight", func(box: Control, title: String) -> void:
			if block.does() == "chance":
				number_row(box, title, answer, "weight", 0, 100, 0.1, "", "2 comes twice as often as 1")],
		"once": ["Once", func(box: Control, title: String) -> void: flag_row(box, title, answer, "once", "gone after it was chosen", "", true)],
	})
	_target_row(column, "Leads to", answer.next, func(to: String) -> void: answer.next = to)


## Where it goes, without having to pull a line. put: writes the chosen box.
func _target_row(parent: Control, title: String, now: String, put: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_child(caption(title))
	var things: Array[Dictionary] = [{"key": "", "title": "The end", "group": ""}]
	for block: TalkBlock in def.blocks:
		things.append({"key": block.id, "title": _short(_texts(block)[0], 40), "group": ""})
	row.add_child(picker(things, now, func(to: String) -> void:
		remember()
		put.call(to)
		changed(true)))
	button(row, "→", func() -> void: go_to(now), "Go to that box").disabled = def.block(now) == null
	return row


# --- When it comes ------------------------------------------------------------


func _build_talk_form() -> void:
	clear(_talk_form)
	if def == null:
		return
	head_row(_talk_form)
	form(_talk_form, def, {
		"name": ["Name", func(parent: Control, _title: String) -> void: parent.add_child(line(def, "name", "Name, only for you"))],
		"about": ["Note", func(parent: Control, _title: String) -> void: parent.add_child(area(def, "about", "Notes for you", 34))],
		"kind": ["Kind", func(parent: Control, title: String) -> void: record_row(parent, title, def, "kind", TalkLists.KINDS, "(no kind)")],
		"who": ["Had with", func(parent: Control, title: String) -> void: titled(parent, title, _who_picker(def.who, "Nobody", func(key: String) -> void:
			remember()
			def.who = key
			changed(true)))],
		"begins": ["Begins", func(parent: Control, title: String) -> void: titled(parent, title, record_picker(TalkLists.BEGINS, def.begins if def.begins else TalkLists.first_of(TalkLists.BEGINS), func(to: String) -> void:
			remember()
			def.begins = "" if to == TalkLists.first_of(TalkLists.BEGINS) else to
			changed(true)))],
		"repeat": ["How often", func(parent: Control, title: String) -> void: titled(parent, title, record_picker(TalkLists.REPEATS, def.repeat if def.repeat else TalkLists.first_of(TalkLists.REPEATS), func(to: String) -> void:
			remember()
			def.repeat = "" if to == TalkLists.first_of(TalkLists.REPEATS) else to
			changed(true)))],
		"priority": ["Priority", func(parent: Control, title: String) -> void: number_row(parent, title, def, "priority", 0, 100, 1, "", "When more than one is possible, the higher number comes. A kind can add to it.")],
		"look": ["Look of the window", func(parent: Control, title: String) -> void: record_row(parent, title, def, "look", TalkLists.LOOKS, "as usual")],
		"checks": ["Only if", func(parent: Control, title: String) -> void:
			label(parent, title, "title")
			if def.checks.is_empty():
				label(parent, "Always possible.", "dim")
			checks_box(parent, def.checks)],
	})
	if def.when() in ["itself", "morning"]:
		label(_talk_form, "It begins by itself, at most once a day.", "dim")
	elif def.who and def.when() != "code":
		var who: CharacterDef = _characters.get(def.who)
		label(_talk_form, "When the player talks to %s, the first possible one in this order comes. Those with the same priority take turns." % (who.name if who else def.who), "dim")
		var talks := []
		for key in keys():
			var talk: TalkDef = read(key)
			if talk.who == def.who and talk.when() in ["talk", "near"]:
				talks.append(talk)
		talks.sort_custom(func(a: TalkDef, b: TalkDef) -> bool: return a.worth() > b.worth())
		for talk: TalkDef in talks:
			var when := ValueList.checks_text(talk.checks, values)
			var item := label(_talk_form, "%d   %s%s%s" % [talk.worth(), talk.name, "  · " + MadeLists.title(TalkLists.REPEATS, talk.repeat).to_lower() if talk.repeat else "", "\n      if " + when if when else ""])
			if talk == def:
				item.add_theme_color_override("font_color", TITLE_COLOR)
	else:
		label(_talk_form, "In the code: Talk.start(\"%s\")" % def.id(), "dim")


# --- Trying it ----------------------------------------------------------------


func _build_trial() -> void:
	var trial := VSplitContainer.new()
	trial.name = "Try it"
	_tabs.add_child(trial)
	_stage = SubViewportContainer.new()
	_stage.stretch = true
	_stage.custom_minimum_size = Vector2(200, 170) * unit
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.size_flags_stretch_ratio = 2.0
	trial.add_child(_stage)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.custom_minimum_size.x = 210 * unit
	trial.add_child(page)
	_screen = SubViewport.new()
	_screen.size_2d_override_stretch = true
	_stage.add_child(_screen)
	var back := ColorRect.new()
	back.color = Color("#5f7d4e")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(back)
	_stage.resized.connect(_fit_stage)
	var bar := HFlowContainer.new()
	page.add_child(bar)
	button(bar, "⟲ From the start", func() -> void: play_from(def.start if def else ""))
	button(bar, "⟲ From the selected box", func() -> void: play_from(_at))
	var scroll := _scroll(page)
	label(scroll, "Click the picture to go on.", "dim")
	_log = label(scroll, "")
	label(scroll, "Try it as if", "title")
	_pretend_box = VBoxContainer.new()
	scroll.add_child(_pretend_box)


## Shows the lower part of the game's screen, as wide as the conversation window needs, so that the words can be read.
func _fit_stage() -> void:
	if _stage.size.x > 10.0:
		var wide: int = ProjectSettings.get_setting("display/window/size/viewport_width", 1152)
		var window := _talk_box.get_node_or_null("Window") as Control if is_instance_valid(_talk_box) else null
		if window:
			wide = mini(wide, roundi(window.get_combined_minimum_size().x) + 60)
		_screen.size_2d_override = Vector2i(wide, roundi(wide * _stage.size.y / _stage.size.x))


func _stop_trial() -> void:
	if is_instance_valid(_talk_box):
		_talk_box.queue_free()
	_talk_box = null


## Plays the conversation in the preview, with pretended values.
func play_from(id: String) -> void:
	_stop_trial()
	_log.text = ""
	if def == null or def.block(id) == null:
		return
	_fill_pretend()
	# What the first box changes should not change what the next trial starts with.
	var trial := _pretend.duplicate()
	var runner := TalkRunner.new(def, func(key: String) -> Variant: return trial.get(key), func(key: String, value: Variant) -> void:
		trial[key] = value
		_log.text += "%s is now %s\n" % [ValueList.find(key, values).get("title", key), _said(value)], id, _trial_memory, func(key: String) -> Resource: return read(key))
	var scene: Variant = MadeLists.value(TalkLists.LOOKS, runner.look(), "scene")
	_talk_box = (scene if scene is PackedScene else load(BOX_SCENE)).instantiate()
	_talk_box.take_keys = false
	if _talk_box.theme == null and ResourceLoader.exists(THEME):
		_talk_box.theme = load(THEME)
	_talk_box.finished.connect(func() -> void: _log.text += "The end.")
	_screen.add_child(_talk_box)
	_fit_stage()
	_talk_box.play(runner)


static func _said(value: Variant) -> String:
	if value is bool:
		return "yes" if value else "no"
	return ValueList.short(value) if value is float else str(value)


## The values this conversation looks at, to try it with other ones.
func _fill_pretend() -> void:
	clear(_pretend_box)
	for value in values:
		if not _pretend.has(value["key"]):
			_pretend[value["key"]] = value["start"]
	var used := {}
	for row: Resource in _all_checks(def) + _all_changes(def):
		if row:
			used[row.value] = true
			for other: Variant in [row.get("than"), row.get("from")]:
				if other:
					used[other] = true
	for block in def.blocks:
		for said in block.lines:
			for key in _names_in(said.text):
				used[key] = true
	var grid := GridContainer.new()
	grid.columns = 2
	_pretend_box.add_child(grid)
	for value in values:
		var key: String = value["key"]
		if not used.has(key):
			continue
		grid.add_child(caption(value["title"]))
		match value["kind"]:
			"yes_no":
				grid.add_child(options(["no", "yes"], 1 if _pretend[key] else 0, func(to: int) -> void: _pretend_that(key, to == 1)))
			"text" when value.has("options"):
				var names: Array = value["options"].keys()
				var now: Variant = _pretend[key]
				grid.add_child(options(["(none)"] + value["options"].values(), names.find(now[0] if now is Array and now else now) + 1, func(to: int) -> void:
					var picked: String = names[to - 1] if to > 0 else ""
					_pretend_that(key, ([picked] if picked else []) if value["start"] is Array else picked)))
			"text":
				var edit := LineEdit.new()
				edit.text = _pretend[key]
				edit.text_submitted.connect(func(text: String) -> void: _pretend_that(key, text))
				grid.add_child(edit)
			_:
				grid.add_child(number_box(_pretend[key], -1000000, 1000000, 0.01 if value["start"] is float else 1.0, func(to: float) -> void: _pretend_that(key, to if value["start"] is float else int(to))))
	if grid.get_child_count() == 0:
		label(_pretend_box, "This conversation does not look at any value.", "dim")


func _pretend_that(key: String, value: Variant) -> void:
	_pretend[key] = value
	play_from.call_deferred(def.start)
