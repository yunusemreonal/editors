extends Control
## The bag: what the player wears, what is carried, and what an item would change. I or Tab opens it, Q drinks
## the first potion. Put it on a CanvasLayer; it builds itself from the items and stops the game while it is open.

const SLOT := Vector2(60, 60)
const COLUMNS := 6
const BETTER := Color("#2f7a34")
const WORSE := Color("#b3372b")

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
	_text(left, "Worn", "Title")
	_places = _column(left, 0)
	_sums = _text(left, "", "Muted")
	var bag := _column(row, 0)
	_text(bag, "Bag", "Title")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(COLUMNS * (SLOT.x + 6) + 10, 330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bag.add_child(scroll)
	_items = GridContainer.new()
	_items.columns = COLUMNS
	_items.add_theme_constant_override("h_separation", 6)
	_items.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_items)
	_text(bag, "Click: look    Double click: wear or use    I: close", "Muted")
	_about = _column(row, 230)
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
	if event.physical_keycode in [KEY_I, KEY_TAB] or (visible and event.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		show_bag(not visible)
	elif event.physical_keycode == KEY_Q and Game.health > 0:
		get_viewport().set_input_as_handled()
		drink()


func show_bag(on: bool) -> void:
	if on and Game.health <= 0:
		return
	visible = on
	get_tree().paused = on
	_refresh()


## The first item in the bag that can be used up.
func drink() -> void:
	for key: String in Game.bag:
		var item := BagItem.read(key) as GearItem
		if item and item.use == GearItem.Use.USED_UP and Gear.is_allowed(item):
			Gear.use(key)
			return


func _refresh() -> void:
	if not visible:
		return
	if not Game.bag.has(selected):
		selected = Game.bag.keys()[0] if Game.bag else ""
	_clear(_places)
	for slot: String in Game.gear_slots:
		var there := Gear.worn_at(slot)
		for i in int(Game.gear_slots[slot]):
			var row := HBoxContainer.new()
			_places.add_child(row)
			var key := there[i] if i < there.size() else ""
			row.add_child(_slot(key, Vector2(46, 46), false))
			var title := _text(row, BagItem.read(key).name if key else slot, "" if key else "Muted")
			title.size_flags_horizontal = SIZE_EXPAND_FILL
			title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_clear(_items)
	for key: String in Game.bag:
		_items.add_child(_slot(key, SLOT, true))
	_show_item()
	_sums.text = "Health %d    Armor %d\nDamage %s    %.1f swings/s" % [Gear.value("max_health"), Gear.value("armor"),
		_short(GearRules.damage(_numbers(Gear.items_at_work()))), GearRules.hits_per_second(_numbers(Gear.items_at_work()))]


func _slot(key: String, side: Vector2, in_bag: bool) -> Button:
	var made := Button.new()
	made.theme_type_variation = "Slot"
	made.custom_minimum_size = side
	made.expand_icon = true
	made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.focus_mode = FOCUS_NONE
	var item := BagItem.read(key)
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
	var item := BagItem.read(key)
	var box := Rect2(Vector2.ZERO, slot.size).grow(-2.0)
	if item is GearItem:
		slot.draw_rect(box, Game.rarities.get(item.rarity, Color.WHITE), false, 3.0)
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
	var item := BagItem.read(key) as GearItem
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
	var item := BagItem.read(selected)
	if item == null:
		_text(_about, "The bag is empty.", "Muted")
		return
	_text(_about, item.name, "Title")
	var gear := item as GearItem
	if gear == null:
		return
	var kind := gear.rarity
	if gear.use == GearItem.Use.WORN:
		kind += "  -  " + gear.slot
	_text(_about, kind).add_theme_color_override("font_color", Color(Game.rarities.get(gear.rarity, Color.GRAY)).darkened(0.5))
	if gear.text:
		_text(_about, gear.text, "Muted")
	var all := ValueList.list()
	match gear.use:
		GearItem.Use.WORN:
			_show_difference(gear)
		GearItem.Use.USED_UP:
			for change in gear.changes:
				if change:
					_text(_about, ValueList.change_text(change, all) + (" for %s s" % _short(gear.seconds) if gear.is_for_a_while() else ""))
	var allowed := Gear.is_allowed(gear)
	for check in gear.needs:
		if check:
			var fine := check.holds(Gear.read(check.value))
			_text(_about, "Needs: " + ValueList.check_text(check, all)).add_theme_color_override("font_color", BETTER if fine else WORSE)
	if gear.use == GearItem.Use.CARRIED:
		return
	var button := Button.new()
	button.theme_type_variation = "AccentButton"
	button.text = "Use" if gear.use == GearItem.Use.USED_UP else "Take off" if Gear.is_worn(selected) else "Wear"
	button.disabled = not allowed
	button.pressed.connect(act.bind(selected), CONNECT_DEFERRED)
	_about.add_child(button)


## What would be different if it were put on, or taken off.
func _show_difference(gear: GearItem) -> void:
	var now := Gear.items_at_work()
	var then := now.duplicate()
	if Gear.is_worn(selected):
		then.erase(gear)
		_text(_about, "Without it:", "Muted")
	else:
		var there := Gear.worn_at(gear.slot)
		if there and there.size() >= int(Game.gear_slots.get(gear.slot, 0)):
			then.erase(BagItem.read(there[0]))
			_text(_about, "Instead of %s:" % BagItem.read(there[0]).name, "Muted")
		then.append(gear)
	var before := _numbers(now)
	var after := _numbers(then)
	for key: String in before:
		if not (before[key] is int or before[key] is float):
			continue
		var side := GearRules.better(key, before[key], after[key])
		if side:
			_text(_about, "%s  %s → %s" % [Game.title_of(key), _short(before[key]), _short(after[key])]).add_theme_color_override("font_color", BETTER if side > 0 else WORSE)


static func _short(number: float) -> String:
	return ValueList.short(number)


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
