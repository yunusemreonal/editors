extends Control
## The bag: what the player wears, what is carried, and what an item would change. I or Tab opens it, Q drinks
## the first potion. Put it on a CanvasLayer; it builds itself from the items and stops the game while it is open.
## Its keys, colors and size are in the group "Bag" of game/values.tscn; its words and the rows about an item are in
## Items > Definitions.

## Key of the item whose text is shown.
var selected := ""

var _places: VBoxContainer
var _items: GridContainer
var _about: VBoxContainer
var _sums: Label


func _init() -> void:
	name = "Bag"
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if ResourceLoader.exists("res://ui/theme.tres"):
		theme = load("res://ui/theme.tres")
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.55)
	dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dark)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(middle)
	var window := PanelContainer.new()
	window.theme_type_variation = "WindowPanel"
	middle.add_child(window)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	window.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	margin.add_child(row)
	var left := _column(row, 190)
	_text(left, ItemLists.word("worn"), "Title")
	_places = _column(left, 0)
	_sums = _text(left, "", "Muted")
	var bag := _column(row, 0)
	_text(bag, ItemLists.word("bag"), "Title")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(Game.bag_columns * (Game.bag_slot_size + 6) + 10, 330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	bag.add_child(scroll)
	_items = GridContainer.new()
	_items.columns = maxi(Game.bag_columns, 1)
	_items.add_theme_constant_override("h_separation", 6)
	_items.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_items)
	var help := ItemLists.word("help")
	_text(bag, help % Game.bag_keys.get_slice(",", 0) if help.count("%") == 1 else help, "Muted")
	var about := ScrollContainer.new()
	about.custom_minimum_size = Vector2(270, 330)
	about.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	about.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	row.add_child(about)
	_about = _column(about, 0)
	_about.size_flags_horizontal = SIZE_EXPAND_FILL
	Gear.changed.connect(_refresh)


func _column(parent: Control, wide: float) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.custom_minimum_size.x = wide
	parent.add_child(made)
	return made


func _text(parent: Control, words: String, kind := "") -> Label:
	var made := Label.new()
	made.text = words
	made.theme_type_variation = kind
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(made)
	return made


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event.physical_keycode in _keys(Game.bag_keys) or (visible and event.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		show_bag(not visible)
	elif event.physical_keycode in _keys(Game.bag_quick_key) and Game.health > 0:
		get_viewport().set_input_as_handled()
		drink()


## "I, Tab" -> [KEY_I, KEY_TAB]
static func _keys(text: String) -> Array:
	return Array(text.split(",", false)).map(func(one: String) -> int: return OS.find_keycode_from_string(one.strip_edges()))


func show_bag(on: bool) -> void:
	if on and Game.health <= 0:
		return
	visible = on
	get_tree().paused = on
	_refresh()


## The first item in the bag of a kind the quick key takes.
func drink() -> void:
	for key: String in Game.bag:
		var item := Gear.item(key)
		if item and item.use == GearItem.Use.USED_UP and item.kind_key() and item.of_kind("quick") and Gear.is_allowed(item):
			Gear.use(key)
			return


func _refresh() -> void:
	if not visible:
		return
	if not Game.bag.has(selected):
		selected = Game.bag.keys()[0] if Game.bag else ""
	_clear(_places)
	var places := ItemLists.places(Game.more_places)
	# Many places are drawn smaller, so that all of them fit on the screen.
	var many: int = places.values().reduce(func(sum: int, one: int) -> int: return sum + one, 0)
	var side := clampf(500.0 / maxi(many, 1) - 4.0, 20.0, 46.0)
	for slot: String in places:
		var there := Gear.worn_at(slot)
		for i in int(places[slot]):
			var row := HBoxContainer.new()
			_places.add_child(row)
			var key := there[i] if i < there.size() else ""
			var place := _slot(key, Vector2(side, side), false)
			if key == "":
				place.icon = MadeLists.picture(ItemLists.PLACES, slot)
				place.modulate = Color(1, 1, 1, 0.5) if place.icon else Color.WHITE
			row.add_child(place)
			var title := _text(row, Gear.thing(key).name if key else MadeLists.title(ItemLists.PLACES, slot), "" if key else "Muted")
			title.size_flags_horizontal = SIZE_EXPAND_FILL
			title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_clear(_items)
	for key: String in Game.bag:
		_items.add_child(_slot(key, Vector2.ONE * Game.bag_slot_size, true))
	_show_item()
	var sums := ItemLists.word("sums")
	var three := [Gear.value("max_health"), Gear.value("armor"), _short(snappedf(GearRules.round_of(_numbers(Gear.items_at_work()))["per_second"], 0.1))]
	_sums.text = sums % three if sums.count("%") == 3 else sums


func _slot(key: String, side: Vector2, in_bag: bool) -> Button:
	var made := Button.new()
	made.theme_type_variation = "Slot"
	made.custom_minimum_size = side
	made.expand_icon = true
	made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.focus_mode = FOCUS_NONE
	var item := Gear.thing(key)
	if item == null:
		made.disabled = true
		return made
	made.icon = item.icon
	made.tooltip_text = item.name
	made.pressed.connect(_look_at.bind(key))
	made.gui_input.connect(_on_slot_input.bind(key))
	made.draw.connect(_draw_frame.bind(made, key, in_bag))
	return made


## The color of its rarity, how many there are, and a mark on worn ones.
func _draw_frame(slot: Button, key: String, in_bag: bool) -> void:
	var item := Gear.thing(key)
	var box := Rect2(Vector2.ZERO, slot.size).grow(-2.0)
	if item is GearItem:
		slot.draw_rect(box, ItemLists.color_of(item.rarity), false, 3.0)
	if key == selected:
		slot.draw_rect(box.grow(2.0), Color.WHITE, false, 2.0)
	if in_bag and Gear.is_worn(key):
		slot.draw_circle(Vector2(slot.size.x - 11, 11), 6.0, Color("#2b2130"))
		slot.draw_circle(Vector2(slot.size.x - 11, 11), 4.5, Color("#8fd07a"))
	if in_bag and Gear.count(key) > 1:
		var at := slot.size - Vector2(24, 7)
		slot.draw_string_outline(get_theme_default_font(), at, str(Gear.count(key)), HORIZONTAL_ALIGNMENT_RIGHT, 18, 14, 5, Color("#2b2130"))
		slot.draw_string(get_theme_default_font(), at, str(Gear.count(key)), HORIZONTAL_ALIGNMENT_RIGHT, 18, 14, Color.WHITE)


func _look_at(key: String) -> void:
	selected = key
	_refresh.call_deferred()


func _on_slot_input(event: InputEvent, key: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		act.call_deferred(key)


## Wears it, takes it off or uses it up.
func act(key: String) -> void:
	var item := Gear.item(key)
	if item == null:
		return
	if item.use == GearItem.Use.USED_UP:
		Gear.use(key)
	elif Gear.is_worn(key):
		Gear.take_off(key)
	else:
		Gear.wear(key)


func _numbers(items: Array) -> Dictionary:
	return GearRules.numbers(Game.all_values(), items)


func _show_item() -> void:
	_clear(_about)
	var item := Gear.thing(selected)
	if item == null:
		_text(_about, ItemLists.word("empty"), "Muted")
		return
	for row: String in MadeLists.records(ItemLists.BAG_ROWS):
		if MadeLists.value(ItemLists.BAG_ROWS, row, "shown"):
			_show_row(row, item, item as GearItem)


## The words of a row with what the item says in it.
static func _words_of(row: String, with: Array) -> String:
	var text: String = MadeLists.value(ItemLists.BAG_ROWS, row, "text")
	return text % with if text.replace("%%", "").count("%") == with.size() else text


func _show_row(row: String, item: BagItem, gear: GearItem) -> void:
	match row:
		"name":
			_text(_about, item.name, "Title")
		"price":
			_text(_about, _words_of(row, [item.price]), "Muted")
		"fields":
			for text in item.shown_fields():
				_text(_about, text, "Muted")
	if gear:
		_show_gear_row(row, gear)


func _show_gear_row(row: String, gear: GearItem) -> void:
	var all := ValueList.list()
	match row:
		"rarity":
			var kind := MadeLists.title(ItemLists.RARITIES, gear.rarity)
			if gear.use == GearItem.Use.WORN:
				kind += "  -  " + gear.kind_name()
			_text(_about, kind).add_theme_color_override("font_color", _dark(ItemLists.color_of(gear.rarity) if MadeLists.has(ItemLists.RARITIES, gear.rarity) else Color.GRAY))
		"text":
			if gear.text:
				_text(_about, gear.text, "Muted")
		"changes":
			if gear.use == GearItem.Use.WORN:
				_show_difference(gear)
			elif gear.use == GearItem.Use.USED_UP:
				for change in gear.changes:
					if change:
						_text(_about, ValueList.change_text(change, all) + (" for %s s" % _short(gear.seconds) if gear.is_for_a_while() else ""))
		"damage":
			if gear.damage_kind:
				_colored(_words_of(row, [BattleLists.damage_name(gear.damage_kind)]), _dark(BattleLists.color_of(gear.damage_kind)))
		"resists":
			for against: String in gear.resists:
				_text(_about, _words_of(row, [roundi(gear.resists[against] * 100.0), BattleLists.damage_name(against)]))
		"immune":
			for effect in gear.immune:
				if EffectDef.read(effect):
					_text(_about, _words_of(row, [EffectDef.read(effect).name.to_lower()]))
		"powers":
			for power: FightPower in gear.powers:
				if power:
					_colored(power.words("you"), Game.bag_power_color)
		"charged":
			if gear.charged:
				_colored(_words_of(row, [gear.charged.name]), Game.bag_power_color)
		"set":
			_show_set(gear, all)
		"needs":
			for check in gear.needs:
				if check:
					_colored(_words_of(row, [ValueList.check_text(check, all)]), Game.bag_better_color if check.holds(Gear.read(check.value), Gear.read) else Game.bag_worse_color)
		"use":
			_use_button(gear)
		"improve":
			_improve_button(gear, all)


func _colored(text: String, color: Color) -> void:
	_text(_about, text).add_theme_color_override("font_color", color)


func _use_button(gear: GearItem) -> void:
	if gear.use == GearItem.Use.CARRIED:
		return
	var button := Button.new()
	button.theme_type_variation = "AccentButton"
	button.text = str(gear.of_kind("word")) if gear.use == GearItem.Use.USED_UP else ItemLists.word("take_off" if Gear.is_worn(selected) else "wear")
	button.disabled = not Gear.is_allowed(gear)
	button.pressed.connect(act.bind(selected), CONNECT_DEFERRED)
	_about.add_child(button)


func _improve_button(gear: GearItem, all: Array[Dictionary]) -> void:
	var next := Gear.next_level(selected)
	if next == null or gear.use == GearItem.Use.CARRIED:
		return
	var better := Button.new()
	var price := "%d coins" % next.price if next.price else ""
	if next.item and BagItem.read(next.item):
		price += "%s%d %s" % [" and " if price else "", next.count, BagItem.read(next.item).name]
	better.text = _words_of("improve", [price])
	better.disabled = not Gear.can_improve(selected)
	better.tooltip_text = "\n".join(next.changes.map(func(change: ValueChange) -> String: return ValueList.change_text(change, all) if change else ""))
	better.pressed.connect(Gear.improve.bind(selected), CONNECT_DEFERRED)
	_about.add_child(better)


## The set it belongs to: how many are worn, and what that gives.
func _show_set(gear: GearItem, all: Array[Dictionary]) -> void:
	var whole := ItemSet.read(gear.set_key)
	if whole == null:
		return
	var worn := {}
	for one in Gear.items_at_work():
		if one.set_key == gear.set_key and one.made_from != GearRules.SET:
			worn[one.id()] = true
	_text(_about, "%s (%d of %d)" % [whole.name, worn.size(), whole.pieces().size()]).add_theme_color_override("font_color", _dark(whole.color))
	for step: SetStep in whole.steps:
		if step:
			var gives := PackedStringArray()
			for change in step.changes:
				if change:
					gives.append(ValueList.change_text(change, all))
			for power: FightPower in step.powers:
				if power:
					gives.append(power.words("you"))
			_text(_about, "%d: %s" % [step.pieces, ", ".join(gives)], "" if worn.size() >= step.pieces else "Muted")


static func _dark(color: Color) -> Color:
	return color.darkened(0.5)


## What would be different if it were put on, or taken off.
func _show_difference(gear: GearItem) -> void:
	var then: Array = Game.worn.duplicate()
	if Gear.is_worn(selected):
		then.erase(selected)
		_text(_about, ItemLists.word("without"), "Muted")
	else:
		var gone := Gear.makes_room(gear)
		if gone:
			for key in gone:
				then.erase(key)
			var words := ItemLists.word("instead")
			var names := ", ".join(Array(gone).map(func(key: String) -> String: return Gear.item(key).name))
			_text(_about, words % names if words.count("%") == 1 else words, "Muted")
		then.append(selected)
	var before := _numbers(Gear.items_at_work())
	var after := _numbers(Gear.items_with(then))
	for key: String in before:
		if not (before[key] is int or before[key] is float):
			continue
		var side := GearRules.better(key, before[key], after[key])
		if side:
			_colored("%s  %s → %s" % [Game.title_of(key), _short(before[key]), _short(after[key])], Game.bag_better_color if side > 0 else Game.bag_worse_color)


static func _short(number: float) -> String:
	return ValueList.short(number)


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
