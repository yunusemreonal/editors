extends "res://addons/ui_kit/window.gd"
## Research window: the technology tree, and the selected technology on the right.
## This script goes on the UI Kit's window part; the contents are built from code.

const Values = preload("res://mechanics/events/event_values.gd")
const CELL := Vector2(118, 40)
const BOX := Vector2(100, 30)
## Color of the box and of the lines, by state.
const COLORS := {
	"known": Color("#8fae5d"), "current": Color("#e0a23a"), "queued": Color("#e6cf8a"), "open": Color("#f0e2bd"), "later": Color("#c4b18b"),
}

@export var research: Research

var _tree: Control
var _boxes := {}
var _side: VBoxContainer
var _selected := ""
var _corner := Vector2i.ZERO


func _ready() -> void:
	super()
	find_child("Title", true, false).text = "Research"
	var content: VBoxContainer = find_child("Content", true, false)
	for child in content.get_children():
		child.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	content.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(350, 226)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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


func _build_tree() -> void:
	var end := Vector2i.ZERO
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
		box.position = Vector2(tech.cell - _corner) * CELL + Vector2(4, 4)
		box.size = BOX
		box.custom_minimum_size = BOX
		box.pressed.connect(func() -> void:
			_selected = key
			_refresh())
		_tree.add_child(box)
		_boxes[key] = box
		end = end.max(tech.cell - _corner)
	_tree.custom_minimum_size = Vector2(end) * CELL + BOX + Vector2(10, 10)


func _draw_lines() -> void:
	for key: String in _boxes:
		var to: Vector2 = _boxes[key].position + Vector2(0, BOX.y * 0.5)
		for need: String in research.techs[key].needs:
			if not _boxes.has(need):
				continue
			var from: Vector2 = _boxes[need].position + Vector2(BOX.x, BOX.y * 0.5)
			var middle := to.x - (CELL.x - BOX.x) * 0.5
			var known := research.known.has(need)
			_tree.draw_polyline([from, Vector2(middle, from.y), Vector2(middle, to.y), to], Color("#6b8a3c") if known else Color("#8a7350"), 2.0 if known else 1.0)
	# Work done, along the bottom of the box.
	for key: String in _boxes:
		var part := research.progress_of(key)
		if part > 0.0 and part < 1.0:
			var place: Vector2 = _boxes[key].position + Vector2(0, BOX.y + 1)
			_tree.draw_rect(Rect2(place, Vector2(BOX.x, 3)), Color("#8a7350"))
			_tree.draw_rect(Rect2(place, Vector2(BOX.x * part, 3)), Color("#c96f1e"))


func _refresh() -> void:
	for key: String in _boxes:
		var state := research.state_of(key)
		for look: String in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = COLORS[state].lightened(0.12) if look == "hover" else COLORS[state]
			style.border_color = Color("#8c2f12") if key == _selected else Color("#6e4a24")
			style.set_border_width_all(2 if key == _selected else 1)
			style.set_corner_radius_all(2)
			style.set_content_margin_all(3)
			_boxes[key].add_theme_stylebox_override(look, style)
		# Not see-through: lines pass behind the boxes.
		_boxes[key].add_theme_color_override("font_color", Color("#7a6547") if state == "later" else Color("#2e1d10"))
		_boxes[key].add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0.6) if state == "later" else Color.WHITE)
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
	_label("%d days · %d %s" % [tech.days, tech.cost, Game.title_of("money")], 9, true)
	var missing: Array = tech.needs.filter(func(need: String) -> bool: return not research.known.has(need) and research.techs.has(need))
	if state != "known" and missing:
		_label("Needs: " + ", ".join(missing.map(func(need: String) -> String: return research.techs[need].name)), 8, true)
	match state:
		"known":
			_label("Known", 10)
		"current":
			var left := research.days_left(_selected)
			_label("%d days left" % left if left >= 0 else "Research stands still.", 10)
			_button("Stop", func() -> void: research.cancel(_selected))
		"queued":
			var waits := research.current == "" and research.queue[0] == _selected
			_label("Waiting for money" if waits else "Number %d in the queue" % (research.queue.find(_selected) + 1), 10)
			_button("Take out of the queue", func() -> void: research.cancel(_selected))
		_:
			var before := TechLibrary.path_to(_selected, research.techs).filter(func(key: String) -> bool: return not research.known.has(key)).size() - 1
			_button("Research" if research.current == "" and before == 0 else ("Add to the queue" if before == 0 else "Research with the %d before it" % before),
				func() -> void: research.choose(_selected))
			if before == 0 and Game.money < tech.cost and research.done.get(_selected) == null:
				_label("Not enough %s: it waits until there is." % Game.title_of("money"), 8, true)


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
