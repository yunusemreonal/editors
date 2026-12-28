extends "res://addons/ui_kit/window.gd"
## Research window: the technology tree, and the selected technology on the right.
## Its colors and words are in Tech > Definitions, the size of the boxes in game/values.gd (research_box, research_gap).
## This script goes on the UI Kit's window part; the contents are built from code.

const Values = preload("res://mechanics/events/event_values.gd")
@export var research: Research

var _tree: Control
var _boxes := {}
var _side: VBoxContainer
var _selected := ""
var _corner := Vector2i.ZERO
## Only this branch is shown; "" for all.
var _branch := ""
var _filter: HFlowContainer
## Room above the boxes for the names of the eras.
var _head := 0.0


func _ready() -> void:
	super()
	find_child("Title", true, false).text = "Research"
	var content: VBoxContainer = find_child("Content", true, false)
	for child in content.get_children():
		child.queue_free()
	_filter = HFlowContainer.new()
	content.add_child(_filter)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	content.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(350, 226)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	row.add_child(scroll)
	_tree = Control.new()
	_tree.draw.connect(_draw_lines)
	scroll.add_child(_tree)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"InnerPanel"
	panel.custom_minimum_size.x = 160
	row.add_child(panel)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 3)
	panel.add_child(_side)
	_build_filter()
	_build_tree()
	research.changed.connect(func() -> void:
		if visible:
			_refresh())
	opened.connect(func() -> void:
		if _selected == "" or research.known.has(_selected):
			_selected = _suggestion()
		_refresh())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		accept_event()


## What to show first: what is being researched, otherwise something that can begin.
func _suggestion() -> String:
	if research.current:
		return research.current
	for key: String in research.techs:
		if research.state_of(key) == "open":
			return key
	return research.techs.keys()[0] if not research.techs.is_empty() else ""


# --- Tree ---------------------------------------------------------------------


## Buttons to look at one branch alone; none if there are no branches.
func _build_filter() -> void:
	var used := MadeLists.records(ResearchLists.BRANCHES).keys().filter(func(branch: String) -> bool:
		return research.techs.values().any(func(tech: TechDef) -> bool: return tech.branch == branch))
	_filter.visible = not used.is_empty()
	var together := ButtonGroup.new()
	for branch: String in [""] + used:
		var button := Button.new()
		button.text = MadeLists.title(ResearchLists.BRANCHES, branch) if branch else "All"
		button.icon = MadeLists.picture(ResearchLists.BRANCHES, branch)
		button.tooltip_text = MadeLists.value(ResearchLists.BRANCHES, branch, "about")
		button.toggle_mode = true
		button.button_group = together
		button.button_pressed = branch == _branch
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 8)
		button.add_theme_constant_override("icon_max_width", 10)
		button.pressed.connect(func() -> void:
			_branch = branch
			_refresh())
		_filter.add_child(button)


func _build_tree() -> void:
	var end := Vector2i.ZERO
	var step := Game.research_box + Game.research_gap
	_head = 14.0 if research.techs.values().any(func(tech: TechDef) -> bool: return MadeLists.has(ResearchLists.ERAS, tech.era)) else 0.0
	if not research.techs.is_empty():
		_corner = research.techs.values()[0].cell
	for tech: TechDef in research.techs.values():
		_corner = _corner.min(tech.cell)
	for key: String in research.techs:
		var tech: TechDef = research.techs[key]
		var box := Button.new()
		box.text = tech.name
		box.icon = tech.icon
		box.expand_icon = true
		box.alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.focus_mode = Control.FOCUS_NONE
		box.add_theme_font_size_override("font_size", 8)
		box.add_theme_constant_override("icon_max_width", 16)
		box.position = Vector2(tech.cell - _corner) * step + Vector2(4, 4 + _head)
		box.size = Game.research_box
		box.custom_minimum_size = Game.research_box
		box.pressed.connect(func() -> void:
			_selected = key
			_refresh())
		_tree.add_child(box)
		_boxes[key] = box
		end = end.max(tech.cell - _corner)
	_tree.custom_minimum_size = Vector2(end) * step + Game.research_box + Vector2(10, 10 + _head)


func _draw_lines() -> void:
	var size_of_box := Game.research_box
	_draw_eras()
	for key: String in _boxes:
		if not _boxes[key].visible:
			continue
		var to: Vector2 = _boxes[key].position + Vector2(0, size_of_box.y * 0.5)
		for need: String in research.techs[key].needs:
			if not _boxes.has(need) or not _boxes[need].visible:
				continue
			var from: Vector2 = _boxes[need].position + Vector2(size_of_box.x, size_of_box.y * 0.5)
			var middle := to.x - Game.research_gap.x * 0.5
			var known := research.known.has(need)
			_tree.draw_polyline([from, Vector2(middle, from.y), Vector2(middle, to.y), to], Color("#6b8a3c") if known else Color("#8a7350"), 2.0 if known else 1.0)
	# Work done, along the bottom of the box.
	for key: String in _boxes:
		var part := research.progress_of(key)
		if part > 0.0 and part < 1.0 and _boxes[key].visible:
			var place: Vector2 = _boxes[key].position + Vector2(0, size_of_box.y + 1)
			_tree.draw_rect(Rect2(place, Vector2(size_of_box.x, 3)), Color("#8a7350"))
			_tree.draw_rect(Rect2(place, Vector2(size_of_box.x * part, 3)), Color("#c96f1e"))


## A band behind the boxes of every era, with its name at the top.
func _draw_eras() -> void:
	for era: String in MadeLists.records(ResearchLists.ERAS):
		var from := INF
		var to := -INF
		for key: String in _boxes:
			if research.techs[key].era == era and _boxes[key].visible:
				from = minf(from, _boxes[key].position.x)
				to = maxf(to, _boxes[key].position.x + Game.research_box.x)
		if from > to:
			continue
		var color: Color = MadeLists.value(ResearchLists.ERAS, era, "color")
		var open := research.era_open(era)
		_tree.draw_rect(Rect2(from - 3, 0, to - from + 6, maxf(_tree.size.y, _tree.custom_minimum_size.y)), Color(color, 0.16 if open else 0.08))
		_tree.draw_string(get_theme_default_font(), Vector2(from, 10), MadeLists.title(ResearchLists.ERAS, era), HORIZONTAL_ALIGNMENT_LEFT, to - from, 9, Color(color.darkened(0.45), 1.0 if open else 0.6))


func _refresh() -> void:
	for key: String in _boxes:
		var tech: TechDef = research.techs[key]
		_boxes[key].visible = research.is_shown(key) and (_branch == "" or tech.branch == _branch)
		var state := research.state_of(key)
		var back: Color = MadeLists.value(ResearchLists.STATES, state, "color")
		for look: String in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = back.lightened(0.12) if look == "hover" else back
			style.border_color = Color("#8c2f12") if key == _selected else MadeLists.value(ResearchLists.BRANCHES, tech.branch, "color") if MadeLists.has(ResearchLists.BRANCHES, tech.branch) else Color("#6e4a24")
			style.set_border_width_all(2 if key == _selected else 1)
			if MadeLists.has(ResearchLists.BRANCHES, tech.branch):
				style.border_width_left = 4
			style.set_corner_radius_all(2)
			style.set_content_margin_all(3)
			style.content_margin_left = 5
			_boxes[key].add_theme_stylebox_override(look, style)
		# Not see-through: lines pass behind the boxes.
		_boxes[key].text = tech.name + (" %d" % research.level_of(key) if tech.times != 1 and research.level_of(key) > 0 else "")
		_boxes[key].add_theme_color_override("font_color", MadeLists.value(ResearchLists.STATES, state, "ink"))
		_boxes[key].add_theme_color_override("icon_normal_color", Color(1, 1, 1, MadeLists.value(ResearchLists.STATES, state, "picture")))
	_tree.queue_redraw()
	_fill_side()


# --- Selected technology ------------------------------------------------------


func _fill_side() -> void:
	for child in _side.get_children():
		_side.remove_child(child)
		child.queue_free()
	if not research.techs.has(_selected):
		_label("There are no technologies yet.", 9)
		return
	var tech: TechDef = research.techs[_selected]
	var state := research.state_of(_selected)
	_label(tech.name, 11)
	if tech.about:
		_label(tech.about, 8, true)
	for thing in tech.unlocks:
		_label("Unlocks: " + TechLibrary.title_of(thing), 9)
	for effect in tech.effects:
		if effect:
			_label(Values.effect_text(effect), 9)
	for text in tech.shown_fields():
		_label(text, 8)
	var level := research.level_of(_selected)
	# What is known for good shows what it cost the last time.
	var step := level - 1 if research.is_done(_selected) else level
	_label("%d days · %s" % [ceili(tech.work(step) / maxf(float(MadeLists.value(ResearchLists.BRANCHES, tech.branch, "speed")), 0.001)), _price(tech.price(step))], 9, true)
	if tech.per_day:
		_label("Every day: " + _price(tech.per_day), 8, true)
	if tech.times != 1 and level > 0:
		_label("Researched %d×" % level, 8, true)
	if state != "known":
		_fill_needs(tech)
	var words := MadeLists.title(ResearchLists.STATES, state)
	match state:
		"known", "blocked":
			_label(words, 10)
		"current":
			var left := research.days_left(_selected)
			_label("%d days left" % left if left >= 0 else "Stands still: not enough for today." if research.unpaid.has(_selected) else "Research stands still.", 10)
			_button("Stop", func() -> void: research.cancel(_selected))
		"queued":
			_label("Waiting for money" if research.queue[0] == _selected and not research.can_pay(_selected) else "Number %d in the queue" % (research.queue.find(_selected) + 1), 10)
			_button("Take out of the queue", func() -> void: research.cancel(_selected))
		_:
			var before := research.path(_selected).size() - 1
			var free: bool = research.running.size() < Game.research_places and state == "open"
			_button("Research" if free and before == 0 else ("Add to the queue" if before == 0 else "Research with the %d before it" % before),
				func() -> void: research.choose(_selected))
			if state == "open" and not research.can_pay(_selected):
				_label("Not enough to pay for it: it waits until there is.", 8, true)


func _fill_needs(tech: TechDef) -> void:
	var names := func(keys: Array) -> String: return ", ".join(PackedStringArray(keys.filter(func(key: String) -> bool: return research.techs.has(key)).map(func(key: String) -> String: return research.techs[key].name)))
	var missing := tech.needs.filter(func(need: String) -> bool: return not research.known.has(need) and research.techs.has(need))
	if TechLibrary.needs_of(_selected, research.techs, research.known).any(func(need: String) -> bool: return not research.known.has(need)):
		if tech.needs_count > 0 and tech.needs_count < tech.needs.size():
			_label("Needs %d of: %s" % [tech.needs_count, names.call(tech.needs)], 8, true)
		else:
			_label("Needs: " + names.call(missing), 8, true)
	var why := research.why_not(_selected)
	if why and not research.is_blocked(_selected):
		_label(why, 8, true)
	var ruled_out: Array = tech.excludes.duplicate()
	for key: String in research.techs:
		if _selected in research.techs[key].excludes and key not in ruled_out:
			ruled_out.append(key)
	if ruled_out:
		_label("Rules out: " + names.call(ruled_out), 8, true)


## "100 Treasury, 4 Lumber"
static func _price(price: Dictionary) -> String:
	var parts := PackedStringArray()
	for value: String in Values.in_order(price):
		parts.append("%s %s" % [String.num(price[value], 2).trim_suffix(".0"), Values.title_of(value)])
	return ", ".join(parts) if parts else "free"


func _label(text: String, font_size: int, muted := false) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 140
	if muted:
		label.theme_type_variation = &"Muted"
	label.add_theme_font_size_override("font_size", font_size)
	_side.add_child(label)


func _button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(140, 20)
	button.add_theme_font_size_override("font_size", 9)
	button.pressed.connect(action)
	_side.add_child(button)
