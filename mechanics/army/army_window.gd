extends "res://addons/ui_kit/window.gd"
## Army window: the units of the country, training new ones and dismissing them.
## This script goes on the UI Kit's window part; the contents are built from code.

const KINDS := ["Infantry", "Cavalry", "Artillery"]

@export var army: Army

var _totals: Label
var _orders: Label
var _list: VBoxContainer
var _rows := {}


func _ready() -> void:
	super()
	find_child("Title", true, false).text = "Army"
	var content: VBoxContainer = find_child("Content", true, false)
	for child in content.get_children():
		child.queue_free()
	content.add_theme_constant_override("separation", 3)
	_totals = _label("", 9)
	content.add_child(_totals)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(370, 170)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_list)
	for key: String in army.defs:
		_list.add_child(_unit_row(key))
	if army.defs.is_empty():
		_list.add_child(_label("There are no units yet.", 9))
	_orders = _label("", 8)
	_orders.theme_type_variation = &"Muted"
	_orders.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_orders.custom_minimum_size.x = 370
	content.add_child(_orders)
	army.changed.connect(_refresh_if_open)
	Game.changed.connect(func(_key: String, _value: Variant) -> void: _refresh_if_open())
	opened.connect(_refresh)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		accept_event()


func _refresh_if_open() -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	var total := 0
	for key: String in army.units:
		total += army.units[key]
	_totals.text = "%d units · upkeep %d %s per day · %d workers can still join" % [total, Game.army_upkeep, Game.title_of("money"), Game.workers]
	for key: String in _rows:
		var problem := army.why_not_train(key)
		_rows[key]["count"].text = "×%d" % army.units.get(key, 0)
		_rows[key]["train"].disabled = problem != ""
		_rows[key]["dismiss"].disabled = army.units.get(key, 0) <= 0
		_rows[key]["problem"].text = problem
		_rows[key]["problem"].visible = problem != ""
	var parts := PackedStringArray()
	for i in army.training.size():
		var order: Dictionary = army.training[i]
		parts.append("%s (%s)" % [army.defs[order["key"]].name, "%d days" % order["days"] if i < Game.training_places else "waiting"])
	_orders.text = "In training: " + ", ".join(parts) if parts else "Nobody is in training. %d units can be trained at the same time." % Game.training_places


func _unit_row(key: String) -> Control:
	var def: UnitDef = army.defs[key]
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Slot"
	panel.tooltip_text = def.about
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	panel.add_child(row)
	var picture := TextureRect.new()
	picture.texture = def.icon
	picture.custom_minimum_size = Vector2(28, 28)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(picture)
	var count := _label("×0", 11)
	count.custom_minimum_size.x = 26
	row.add_child(count)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	words.add_child(_label("%s  (%s)" % [def.name, KINDS[def.kind]], 9))
	var stats := _label("Attack %s · Health %s · Defense %d%% · Upkeep %s" % [_short(def.attack), _short(def.health), roundi(def.defense * 100), _short(def.upkeep)], 8)
	stats.theme_type_variation = &"Muted"
	words.add_child(stats)
	var price := _label("%s · %d days" % [def.cost_text(Game.title_of("money")), def.training_days], 8)
	price.theme_type_variation = &"Muted"
	words.add_child(price)
	var problem := _label("", 8)
	problem.theme_type_variation = &"Accent"
	problem.add_theme_font_size_override("font_size", 8)
	words.add_child(problem)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 2)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(side)
	var train := _button("Train")
	train.pressed.connect(func() -> void: army.train(key))
	side.add_child(train)
	var dismiss := _button("Dismiss")
	dismiss.tooltip_text = "One of them goes home; its men become workers again"
	dismiss.pressed.connect(func() -> void: army.dismiss(key))
	side.add_child(dismiss)
	_rows[key] = {"count": count, "train": train, "dismiss": dismiss, "problem": problem}
	return panel


static func _short(number: float) -> String:
	return String.num(number, 1).trim_suffix(".0")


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
