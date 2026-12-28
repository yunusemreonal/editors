extends "res://addons/ui_kit/window.gd"
## Army window: units on the left, the card of the selected one on the right; training, upgrading, dismissing.
## This script goes on the UI Kit's window part; the contents are built from code.

@export var army: Army

var _totals: Label
var _orders: Label
var _rows := {}
var _selected := ""
var _shown := ""
var _levels: HBoxContainer
var _card: UnitCard
var _scroll: ScrollContainer
var _problem: Label
var _buttons := {}


func _ready() -> void:
	super()
	find_child("Title", true, false).text = ArmyLists.text("title")
	var content: VBoxContainer = find_child("Content", true, false)
	for child in content.get_children():
		child.queue_free()
	content.add_theme_constant_override("separation", 3)
	_totals = _label("", 9)
	content.add_child(_totals)
	if army.defs.is_empty():
		content.add_child(_label(ArmyLists.text("no_units"), 9))
		return
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 6)
	content.add_child(both)
	both.add_child(_unit_list())
	both.add_child(_right_side())
	_orders = _label("", 8)
	_orders.theme_type_variation = &"Muted"
	_orders.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_orders)
	_selected = army.defs.keys()[0]
	army.changed.connect(_refresh_if_open)
	Game.changed.connect(func(_key: String, _value: Variant) -> void: _refresh_if_open())
	opened.connect(func() -> void:
		_select(army.newest(army.defs[_selected].base().id())))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		accept_event()


func _unit_list() -> Control:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Game.army_list_size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	var last := ""
	for key in _in_kinds():
		var kind := _kind_of(key)
		if _has_kinds() and (kind != last or list.get_child_count() == 0):
			var head := _label(MadeLists.title(ArmyLists.KINDS, kind) if kind else ArmyLists.text("other"), 8)
			head.theme_type_variation = &"Muted"
			list.add_child(head)
			last = kind
		var row := Button.new()
		row.icon = army.defs[key].icon
		row.expand_icon = true
		row.toggle_mode = true
		row.clip_text = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.focus_mode = Control.FOCUS_NONE
		row.custom_minimum_size.y = 24
		row.add_theme_constant_override("icon_max_width", 18)
		row.add_theme_font_size_override("font_size", 9)
		row.pressed.connect(func() -> void: _select(army.newest(key)))
		list.add_child(row)
		_rows[key] = row
	return scroll


func _kind_of(key: String) -> String:
	return army.defs[key].kind if MadeLists.has(ArmyLists.KINDS, army.defs[key].kind) else ""


func _has_kinds() -> bool:
	return army.defs.keys().any(func(key: String) -> bool: return _kind_of(key) != "")


## Units without their higher levels, kind after kind.
func _in_kinds() -> PackedStringArray:
	var result := PackedStringArray()
	for kind: String in MadeLists.records(ArmyLists.KINDS).keys() + [""]:
		for key: String in army.defs:
			if _kind_of(key) == kind and not army.defs[key].before():
				result.append(key)
	return result


func _right_side() -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"InnerPanel"
	panel.custom_minimum_size.x = Game.army_card_width
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 3)
	panel.add_child(side)
	_levels = HBoxContainer.new()
	_levels.add_theme_constant_override("separation", 2)
	side.add_child(_levels)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(_scroll)
	_card = UnitCard.new()
	_card.army = army
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_card)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 3)
	side.add_child(bottom)
	_problem = _label("", 8)
	_problem.add_theme_color_override("font_color", ArmyLists.color("bad"))
	_problem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(_problem)
	for info: Array in [["dismiss", army.dismiss], ["upgrade", army.upgrade], ["train", army.train]]:
		var made := _button(ArmyLists.text(info[0]))
		made.pressed.connect(func() -> void: info[1].call(_selected))
		bottom.add_child(made)
		_buttons[info[0]] = made
	_buttons["dismiss"].tooltip_text = ArmyLists.text("dismiss_tip")
	return panel


func _select(key: String) -> void:
	_selected = key
	_refresh()


func _refresh_if_open() -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	if _selected == "":
		return
	var total := 0
	for key: String in army.units:
		total += army.units[key]
	var due := PackedStringArray()
	var upkeep := army.daily_upkeep()
	for value: String in upkeep:
		due.append("%d %s" % [upkeep[value], EventValues.title_of(value)])
	_totals.text = ArmyLists.text("totals", {"count": total, "upkeep": ", ".join(due) if due else ArmyLists.text("nothing")})
	var base := army.defs[_selected].base().id() as String
	for key: String in _rows:
		var count := 0
		for level: String in _line_of(key):
			count += army.units.get(level, 0)
		_rows[key].text = ArmyLists.text("row", {"name": army.defs[key].name, "count": count})
		_rows[key].button_pressed = key == base
		_rows[key].modulate.a = 0.55 if army.why_locked(key) else 1.0
	_fill_levels(base)
	if _shown != _selected:
		_shown = _selected
		_card.terrains = _terrains()
		_card.show_unit(_selected)
		_scroll.scroll_vertical = 0
	else:
		_card.refresh()
	var why_not_train := army.why_not_train(_selected)
	_problem.text = why_not_train
	_buttons["train"].disabled = why_not_train != ""
	_buttons["dismiss"].disabled = army.units.get(_selected, 0) <= 0
	var why_not_upgrade := army.why_not_upgrade(_selected)
	_buttons["upgrade"].visible = army.units.get(_selected, 0) > 0 and army.newest(_selected) != _selected
	_buttons["upgrade"].disabled = why_not_upgrade != ""
	_buttons["upgrade"].tooltip_text = why_not_upgrade if why_not_upgrade else _price_text(army.upgrade_price(_selected))
	var parts := PackedStringArray()
	var going := army.in_progress()
	for order in army.training:
		var has_place := going.any(func(other: Dictionary) -> bool: return is_same(other, order))
		parts.append(ArmyLists.text("order", {"unit": army.defs[order["key"]].title(), "days": ArmyLists.days(order["days"]) if has_place else ArmyLists.text("waiting")}))
	_orders.text = ArmyLists.text("in_training", {"orders": ", ".join(parts)}) if parts else ArmyLists.text("idle", {"places": Game.training_places})


func _line_of(base: String) -> Array:
	return army.defs.keys().filter(func(key: String) -> bool: return army.defs[key].base().id() == base)


func _fill_levels(base: String) -> void:
	var line := _line_of(base)
	_levels.visible = line.size() > 1
	for child in _levels.get_children():
		_levels.remove_child(child)
		child.queue_free()
	for key: String in line:
		var made := _button(ArmyLists.text("level_button", {"level": army.defs[key].level(), "count": army.units.get(key, 0)}))
		made.toggle_mode = true
		made.button_pressed = key == _selected
		made.pressed.connect(_select.bind(key))
		_levels.add_child(made)


func _price_text(price: Dictionary) -> String:
	var parts := PackedStringArray()
	for value: String in price:
		parts.append("%s %s" % [UnitCard.short(price[value]), EventValues.title_of(value)])
	return ArmyLists.text("price", {"price": ", ".join(parts)}) if parts else ArmyLists.text("free")


## Terrains of the game's map
func _terrains() -> Dictionary:
	var result := {}
	var map: Resource = army.buildings.map_view.map if army.buildings and army.buildings.map_view else null
	if map:
		for key: String in map.terrains:
			result[key] = {"name": str(map.terrains[key].get("name", key)), "water": map.is_water_terrain(key), "icon": map.terrain_icon(key, map.terrains[key])}
	return result


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(46, 14)
	button.add_theme_font_size_override("font_size", 8)
	return button
