@tool
extends VBoxContainer
## The "Levels" tab of the Items screen: what it costs to improve an item and what gets better,
## and the properties it may have by chance when it is found.

const Lists = preload("weapon_lists.gd")

## The Items screen.
var screen: Control

var _none: Label
var _box: VBoxContainer
var _table: GridContainer
var _finds: VBoxContainer
## How the levels are made all at once.
var _many := 5
var _value := "sword_damage"
## Key of ValueLists.ACTIONS.
var _action := "add"
var _amount := 1.0
var _first := 40.0
var _dearer := 1.6
## What was thrown: [[name, value, action, amount]] for each example.
var _thrown := []


func build(owner_screen: Control) -> void:
	screen = owner_screen
	name = "Levels"
	_none = screen.label(self, "", "dim")
	_box = screen.scroll_box(self)


func item() -> GearItem:
	return screen.def


func show_item() -> void:
	screen.clear(_box)
	var of := item()
	var can := of != null and of.use == GearItem.Use.WORN
	_none.visible = not can
	_none.text = "Only things that are worn can be improved or have properties of their own."
	if not can:
		return
	screen.label(_box, "Improving it", "title")
	if of.levels.is_empty():
		screen.label(_box, "The player can pay to make it better. The bag of the game shows a button for it.", "dim")
	_build_maker(of)
	for number in of.levels.size():
		if of.levels[number]:
			_level_card(of, number)
	screen.button(_box, "+ Level", func() -> void:
		screen.remember()
		var made := ItemLevel.new()
		if of.levels:
			var last: ItemLevel = of.levels.back()
			made = last.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
			made.price = Lists.round_price(last.price * _dearer)
		of.levels.append(made)
		screen.changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	screen.copy_menu(_box, "levels")
	_table = GridContainer.new()
	_table.columns = 5
	_table.add_theme_constant_override("h_separation", roundi(16 * screen.unit))
	screen.sideways(_box).add_child(_table)
	_box.add_child(HSeparator.new())
	screen.label(_box, "Properties by chance", "title")
	screen.label(_box, "Every one that is found gets some of these, with a number between the two. \"Iron Sword of the Hawk\".", "dim")
	var row: HFlowContainer = screen.flow(_box)
	row.add_child(screen.number(of, "rolls_from", 0, 30, 1, "Each one has"))
	row.add_child(screen.number(of, "rolls_to", 0, 30, 1, "to", "of them"))
	for one: ItemRoll in of.rolls:
		if one:
			_roll_card(of, one)
	screen.button(_box, "+ Property", func() -> void:
		screen.remember()
		var made := ItemRoll.new()
		if of.rolls.is_empty():
			of.rolls_from = maxi(of.rolls_from, 1)
			of.rolls_to = maxi(of.rolls_to, 1)
		of.rolls.append(made)
		screen.changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var ready: HFlowContainer = screen.flow(_box)
	screen.starts_menu(ready, "Or one of these ▾", Lists.ROLL_STARTS, Callable(), func(key: String) -> void:
		screen.remember()
		if of.rolls.is_empty():
			of.rolls_from = maxi(of.rolls_from, 1)
			of.rolls_to = maxi(of.rolls_to, 1)
		of.rolls.append(Lists.roll_from(key))
		screen.changed(true))
	screen.copy_menu(_box, "rolls")
	_finds = VBoxContainer.new()
	_finds.add_theme_constant_override("separation", 0)
	_box.add_child(_finds)
	throw_again()
	show_numbers()


## "5 levels, each + 1 Sword Damage, the first for 40, each next one × 1.6"
func _build_maker(of: GearItem) -> void:
	var row: HFlowContainer = screen.flow(screen.card(_box))
	row.add_child(screen.caption("Make"))
	row.add_child(screen.number_box(_many, 1, 50, 1, func(to: float) -> void: _many = int(to)))
	row.add_child(screen.caption("levels, each"))
	row.add_child(screen.action_picker(_action, func(to: String) -> void:
		_action = to
		_amount = 1.1 if ValueLists.does(to) in ["multiply", "divide"] else 1.0
		show_item.call_deferred()))
	row.add_child(screen.number_box(_amount, -1000, 1000, 0.01, func(to: float) -> void: _amount = to))
	row.add_child(_value_picker(_value, func(key: String) -> void: _value = key))
	row.add_child(screen.caption("  First costs"))
	row.add_child(screen.number_box(_first, 0, 100000, 1, func(to: float) -> void: _first = to))
	row.add_child(screen.caption(", each next one ×"))
	row.add_child(screen.number_box(_dearer, 0.1, 100, 0.01, func(to: float) -> void: _dearer = to))
	screen.button(row, "Make", make_levels, "Replaces the levels below" if of.levels else "")
	screen.starts_menu(row, "Ready ways ▾", Lists.LEVEL_PLANS, Callable(), take_plan)
	screen.button(row, "☆", func() -> void: screen.ask_name("%d levels" % _many, "\"Ready ways\" then offers these levels.", func(title: String, _about: String) -> void: write_plan(title)), "Keep these numbers as a ready way")


## Fills the numbers from a ready way and makes the levels.
func take_plan(plan: String) -> void:
	_many = int(MadeLists.value(Lists.LEVEL_PLANS, plan, "count"))
	_value = MadeLists.value(Lists.LEVEL_PLANS, plan, "value")
	_action = MadeLists.value(Lists.LEVEL_PLANS, plan, "action")
	_amount = MadeLists.value(Lists.LEVEL_PLANS, plan, "amount")
	_first = Lists.round_price(maxf(item().price, 5.0) * MadeLists.value(Lists.LEVEL_PLANS, plan, "first"))
	_dearer = MadeLists.value(Lists.LEVEL_PLANS, plan, "dearer")
	make_levels()


func write_plan(title: String) -> void:
	screen.write_record(Lists.LEVEL_PLANS, title, {"count": _many, "value": _value, "action": _action, "amount": _amount, "first": snappedf(_first / maxf(item().price, 5.0), 0.01), "dearer": _dearer})


func make_levels() -> void:
	screen.remember()
	var of := item()
	of.levels.clear()
	var price := _first
	for i in _many:
		var made := ItemLevel.new()
		made.price = Lists.round_price(price)
		var change := ValueChange.new()
		change.value = _value
		change.action = _action
		change.amount = _amount
		made.changes.append(change)
		of.levels.append(made)
		price *= _dearer
	screen.changed(true)


func _value_picker(now: String, take: Callable) -> OptionButton:
	var things: Array[Dictionary] = []
	things.assign(screen.values.filter(func(value: Dictionary) -> bool: return not value["key"].contains(":") and value.get("kind", "number") == "number"))
	return screen.picker(things, now, take)


func _level_card(of: GearItem, number: int) -> void:
	var one: ItemLevel = of.levels[number]
	var box: VBoxContainer = screen.card(_box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var row: HFlowContainer = screen.flow(head)
	row.add_child(screen.caption("+%d" % (number + 1), 24))
	row.add_child(screen.number(one, "price", 0, 1000000, 1, "costs", "coins"))
	row.add_child(screen.item_picker(one, "item", "and no item"))
	if one.item:
		row.add_child(screen.number(one, "count", 1, 99, 1, "×"))
	screen.button(head, "×", func() -> void:
		screen.remember()
		of.levels.remove_at(number)
		screen.changed(true), "Remove")
	screen.changes_box(box, one.changes, "+ Change")


func _roll_card(of: GearItem, one: ItemRoll) -> void:
	var box: VBoxContainer = screen.card(_box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var row: HFlowContainer = screen.flow(head)
	var title: LineEdit = screen.line(one, "name", "of Power")
	title.custom_minimum_size.x = 120 * screen.unit
	row.add_child(title)
	row.add_child(_value_picker(one.value, func(key: String) -> void:
		screen.remember()
		one.value = key
		screen.changed(true)))
	row.add_child(screen.action_picker(one.action, func(to: String) -> void:
		screen.remember()
		one.action = to
		if ValueLists.does(to) in ["multiply", "divide"]:
			one.from = 1.1
			one.to = 1.3
		screen.changed(true)))
	var step := 1.0 if GearRules.is_whole(one.value) and ValueLists.does(one.action) not in ["multiply", "divide"] else 0.01
	row.add_child(screen.number(one, "from", -100000, 100000, step))
	row.add_child(screen.number(one, "to", -100000, 100000, step, "to"))
	var often: HBoxContainer = screen.number(one, "weight", 0, 100, 0.1, "  Comes", "×")
	often.tooltip_text = "Compared with the other properties: 2 comes twice as often as 1"
	row.add_child(often)
	screen.button(head, "☆", func() -> void: screen.write_record(Lists.ROLL_STARTS, one.name, {"value": one.value, "action": one.action, "from": one.from, "to": one.to, "weight": one.weight}), "Keep it: other items can then have this property, too")
	screen.button(head, "×", func() -> void:
		screen.remember()
		of.rolls.erase(one)
		screen.changed(true), "Remove")


## What each level is worth; the strength is that of the player with everything they wear.
func show_numbers() -> void:
	var of := item()
	if of == null or of.use != GearItem.Use.WORN or _table == null or not is_instance_valid(_table):
		return
	screen.clear(_table)
	if of.levels.is_empty():
		return
	for title: String in ["", "Costs", "All together", "Damage/s", "What is better than before"]:
		screen._cell(_table, title).modulate = Color(1, 1, 1, 0.65)
	var sum := 0
	var others: Array[GearItem] = screen.items_without()
	var known := ValueList.list()
	for number in of.levels.size() + 1:
		var level: ItemLevel = of.levels[number - 1] if number else null
		sum += level.price if level else 0
		screen._cell(_table, "%s +%d" % [of.name, number] if number else of.name)
		screen._cell(_table, str(level.price) if level else "")
		screen._cell(_table, str(sum) if number else "")
		var with: Array[GearItem] = others.duplicate()
		with.append(of.made(number))
		screen._cell(_table, ValueList.short(snappedf(GearRules.round_of(GearRules.numbers(screen.plain_numbers, with))["per_second"], 0.1)))
		var words := PackedStringArray()
		if level:
			for change in level.changes:
				if change:
					words.append(ValueList.change_text(change, known))
		screen._cell(_table, ", ".join(words))


func throw_again() -> void:
	_thrown.clear()
	for i in roundi(Lists.rule("examples")):
		_thrown.append(item().roll())
	screen.clear(_finds)
	if item().rolls.is_empty():
		return
	var row := HBoxContainer.new()
	_finds.add_child(row)
	row.add_child(screen.caption("%d that were found:" % _thrown.size()))
	screen.button(row, "Again", throw_again)
	var known := ValueList.list()
	for got: Array in _thrown:
		var words := PackedStringArray()
		for one: Array in got:
			var change := ValueChange.new()
			change.value = one[1]
			change.action = one[2]
			change.amount = one[3]
			words.append(ValueList.change_text(change, known))
		screen.label(_finds, "%s%s" % [item().made(0, got).name, ":  " + ", ".join(words) if words else ""], "" if got else "dim")
