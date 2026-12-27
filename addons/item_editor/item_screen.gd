@tool
extends "res://addons/value_rows/value_screen.gd"
## The "Items" screen. On the left: what an item changes, its price and rarity. Try on: the player without and with it,
## against every enemy. All items: a table that can be edited like a spreadsheet.
## Every item is one file in res://items/; changes are saved right away.

const Swing = preload("swing_view.gd")
const Meter = preload("res://mechanics/enemies/fight_meter.gd")
const BETTER := Color("#8fd07a")
const WORSE := Color("#ff8a80")
const SKILLS := [Meter.Trial.Skill.BEGINNER, Meter.Trial.Skill.AVERAGE, Meter.Trial.Skill.GOOD]
## Values that are used up while playing; something worn cannot change them.
const SPENT := ["health", "coins"]
const POTION := "Potion"
const CARRIED := "Just carried"

## What the player wears already, place by place ("" = nothing).
var outfit: Array[String] = []
var skill := Meter.Trial.Skill.AVERAGE
## Which items the table shows; "" = all.
var shown := ""
## The numbers of the player without any item: name -> value of game/values.gd.
var plain_numbers := {}

var _list: VBoxContainer
var _form: VBoxContainer
var _new_name: LineEdit
var _new_kind: OptionButton
var _search: LineEdit
var _tabs: TabContainer
var _found: Label
var _warnings: VBoxContainer
var _meter := Meter.new()
var _items: Dictionary[String, GearItem] = {}
var _enemies: Dictionary[String, EnemyDef] = {}
## Item -> where it is found: ["Treasury", "Guard 15%"]
var _places := {}

# Trying it on
var _outfit_row: HFlowContainer
var _swing: Swing
var _numbers_grid: GridContainer
var _numbers_title: Label
var _fights: GridContainer
var _fights_note: Label
var _worn_part: Control
var _not_worn: Label

# Table
var _filter: OptionButton
var _table: Tree
## Values that have a column.
var _columns: Array[String] = []
var _sort := 0
var _sort_down := false


func folder() -> String:
	return BagItem.FOLDER


func is_mine(file: Resource) -> bool:
	return file is GearItem


func make_new(title: String) -> Resource:
	var made := GearItem.new()
	made.name = title
	var kind := _new_kind.get_item_text(_new_kind.selected) if _new_kind.selected >= 0 else CARRIED
	made.rarity = rarities()[0]
	match kind:
		POTION:
			made.use = GearItem.Use.USED_UP
			made.slot = ""
		CARRIED:
			made.use = GearItem.Use.CARRIED
			made.slot = ""
		_:
			made.slot = kind
	return made


## {"Weapon": 1, "Ring": 2}
func slots() -> Dictionary:
	var found: Variant = plain_numbers.get("gear_slots")
	return found if found is Dictionary else {"Weapon": 1}


func rarities() -> Array:
	var found: Variant = plain_numbers.get("rarities")
	return found.keys() if found is Dictionary and found else ["Common"]


func color_of(item: GearItem) -> Color:
	var found: Variant = plain_numbers.get("rarities")
	return found.get(item.rarity, Color.WHITE) if found is Dictionary else Color.WHITE


# --- Screen -------------------------------------------------------------------


func _build(into: Control) -> void:
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", roundi(10 * unit))
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 280 * unit
	split.add_child(left)
	var row := HBoxContainer.new()
	left.add_child(row)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New item"
	_new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	row.add_child(_new_name)
	_new_kind = OptionButton.new()
	row.add_child(_new_kind)
	button(row, "Add", _create_typed)
	_search = LineEdit.new()
	_search.placeholder_text = "Search"
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_text: String) -> void: _fill_list())
	left.add_child(_search)
	var halves := VSplitContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(halves)
	_list = _scroll(halves)
	_list.add_theme_constant_override("separation", roundi(2 * unit))
	_form = _scroll(halves)
	_list.get_parent().size_flags_stretch_ratio = 0.6
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 440 * unit
	split.add_child(right)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_tabs)
	_build_try()
	_build_table()
	_tabs.tab_changed.connect(func(_tab: int) -> void: _show())
	_found = label(right, "", "dim")
	_warnings = VBoxContainer.new()
	_warnings.add_theme_constant_override("separation", 0)
	right.add_child(_warnings)


func _scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(box)
	return box


func _create_typed() -> void:
	var title := _new_name.text.strip_edges()
	if title:
		_new_name.text = ""
		_search.text = ""
		create(title)


func refresh() -> void:
	if not is_visible_in_tree():
		return
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	_items = GearItem.everything()
	_enemies = EnemyDef.all()
	_meter.forget()
	plain_numbers = _meter.numbers.duplicate()
	_find_places()
	if def == null and not _items.is_empty():
		def = _items.values()[0]
	read_values()
	_fill_kinds()
	_fit_outfit()
	_fill_list()
	_build_all()


## Only what an item of this kind can really change.
func read_values() -> void:
	super()
	if def and def.is_for_a_while():
		values = values.filter(func(value: Dictionary) -> bool: return value["group"] == "Values" and not SPENT.has(value["key"]))


func select(key: String) -> void:
	super(key)


func _on_changed(rebuild: bool) -> void:
	_items = GearItem.everything()
	_fill_list()
	if rebuild:
		_build_all.call_deferred()
	else:
		_show()


func _build_all() -> void:
	read_values()
	_build_form()
	_show()


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _tabs.current_tab == 0 and _meter.is_busy() and _meter.work(8):
		_show_fights()


func _show() -> void:
	clear(_warnings)
	_found.text = ""
	if def:
		var where: PackedStringArray = _places.get(def.id(), PackedStringArray())
		_found.text = "Found: " + ", ".join(where) if where else ""
		for problem in problems():
			label(_warnings, "⚠ " + problem, "warning")
	if _tabs.current_tab == 0:
		_show_try()
	else:
		_fill_table.call_deferred()


func _fill_kinds() -> void:
	var before := _new_kind.get_item_text(_new_kind.selected) if _new_kind.selected >= 0 else ""
	_new_kind.clear()
	_filter.clear()
	_filter.add_item("All items")
	for kind: String in slots().keys() + [POTION, CARRIED]:
		_new_kind.add_item(kind)
		_filter.add_item(kind)
		if kind == before:
			_new_kind.select(_new_kind.item_count - 1)
		if kind == shown:
			_filter.select(_filter.item_count - 1)


## "Weapon", "Potion" or "Just carried"
static func kind_of(item: GearItem) -> String:
	return item.slot if item.use == GearItem.Use.WORN else POTION if item.use == GearItem.Use.USED_UP else CARRIED


func _fill_list() -> void:
	clear(_list)
	var wanted := _search.text.strip_edges().to_lower()
	var kinds: Array = slots().keys() + [POTION, CARRIED]
	for key in _items:
		if not kinds.has(kind_of(_items[key])):
			kinds.append(kind_of(_items[key]))
	for kind: String in kinds:
		var first := true
		for key in _sorted(kind):
			var item := _items[key]
			if wanted and not item.name.to_lower().contains(wanted):
				continue
			if first:
				label(_list, kind if kind else "No place", "dim")
				first = false
			var line_button := button(_list, item.name, select.bind(key))
			line_button.icon = item.icon
			line_button.add_theme_constant_override("icon_max_width", roundi(22 * unit))
			line_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			line_button.toggle_mode = true
			line_button.button_pressed = item == def
			for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				line_button.add_theme_color_override("icon_%s_color" % state, Color.WHITE)
				line_button.add_theme_color_override("font_color" if state == "normal" else "font_%s_color" % state, color_of(item))


## The items of a kind, the cheapest first.
func _sorted(kind: String) -> Array:
	var mine := _items.keys().filter(func(key: String) -> bool: return kind_of(_items[key]) == kind)
	mine.sort_custom(func(a: String, b: String) -> bool:
		return _items[a].price < _items[b].price if _items[a].price != _items[b].price else a < b)
	return mine


# --- Where it is found --------------------------------------------------------


func _find_places() -> void:
	_places.clear()
	var rooms := DungeonRoom.all()
	for room in rooms:
		for thing: DungeonThing in rooms[room].things:
			if thing and thing.kind == DungeonThing.Kind.CHEST:
				for change in thing.gives:
					if change and change.value.begins_with(ValueList.ITEM):
						_place(change.value.trim_prefix(ValueList.ITEM), "chest in %s" % rooms[room].name)
	for enemy in _enemies:
		for drop: ItemDrop in _enemies[enemy].drops:
			if drop:
				_place(drop.item, "%s %d%%" % [_enemies[enemy].name, roundi(drop.chance * 100.0)])
	var bag: Variant = plain_numbers.get("bag")
	if bag is Dictionary:
		for key: String in bag:
			_place(key, "in the bag from the start")


func _place(key: String, where: String) -> void:
	if not _places.has(key):
		_places[key] = PackedStringArray()
	if not _places[key].has(where):
		_places[key].append(where)


func _delete_note(key: String) -> String:
	var where: PackedStringArray = _places.get(key, PackedStringArray())
	return "It is found here: %s." % ", ".join(where) if where else ""


# --- What is wrong ------------------------------------------------------------


func problems() -> PackedStringArray:
	var result := PackedStringArray()
	var item: GearItem = def
	if item.icon == null:
		result.append("It has no picture.")
	if item.use == GearItem.Use.WORN and int(slots().get(item.slot, 0)) < 1:
		result.append("There is no place \"%s\" to wear it. The places are gear_slots in game/values.tscn." % item.slot)
	if item.use != GearItem.Use.CARRIED and item.changes.is_empty():
		result.append("It changes nothing.")
	var known := ValueList.list()
	for change in item.changes:
		if change == null:
			continue
		if ValueList.find(change.value, known).is_empty():
			result.append("Choose what it changes." if change.value == "" else "It changes \"%s\", which does not exist." % change.value)
		elif item.is_for_a_while() and (SPENT.has(change.value) or change.value.begins_with(ValueList.ITEM)):
			result.append("%s is used up while playing, so wearing something cannot change it. Use %s instead." % [title_of(change.value), "Max Health" if change.value == "health" else "a chest or a potion"])
		elif item.is_for_a_while() and _is_same_after(change):
			result.append("%s stays the same; the change is too small for a whole number." % title_of(change.value))
	if item.seconds > 0.0 and item.use != GearItem.Use.USED_UP:
		result.append("Its time only counts for things that are used up.")
	for check in item.needs:
		if check and ValueList.find(check.value, known).is_empty():
			result.append("One of its conditions has no value.")
	if not _places.has(item.id()):
		result.append("It is found nowhere: put it in a chest (Dungeon > Rooms) or let an enemy leave it behind (Enemies).")
	var other := beaten_by(item)
	if other:
		result.append("Nobody needs it: \"%s\" is at least as good in everything and does not cost more." % other.name)
	return result


func _is_same_after(change: ValueChange) -> bool:
	var before: Variant = plain_numbers.get(change.value)
	if not before is int or change.amount == 0.0:
		return false
	return change.action == ValueChange.Action.ADD and roundi(before + change.amount) == before


## Another item for the same place that is at least as good in every way, and not more expensive. null: none.
func beaten_by(item: GearItem) -> GearItem:
	if item.use != GearItem.Use.WORN or item.changes.is_empty():
		return null
	var mine := GearRules.numbers(plain_numbers, [item])
	for key in _items:
		var other := _items[key]
		if other == item or other.use != GearItem.Use.WORN or other.slot != item.slot or other.price > item.price or not other.needs.is_empty():
			continue
		var theirs := GearRules.numbers(plain_numbers, [other])
		var fine := true
		for value: String in mine:
			if mine[value] is int or mine[value] is float:
				fine = fine and GearRules.better(value, mine[value], theirs[value]) >= 0
			else:
				fine = fine and mine[value] == theirs[value]
		if fine:
			return other
	return null


func title_of(key: String) -> String:
	return ValueList.find(key, ValueList.list()).get("title", key.capitalize())


# --- Form ---------------------------------------------------------------------


func _build_form() -> void:
	clear(_form)
	if def == null:
		label(_form, "Add your first item above.")
		return
	head_row(_form)
	var top := HBoxContainer.new()
	_form.add_child(top)
	top.add_child(picture_slot("icon", 72.0))
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(beside)
	beside.add_child(line(def, "name", "Name"))
	var kinds: Array = slots().keys() + [POTION, CARRIED]
	var now := kind_of(def)
	if not kinds.has(now):
		kinds.append(now)
	var row := HFlowContainer.new()
	beside.add_child(row)
	row.add_child(options(kinds, kinds.find(now), func(at: int) -> void: set_kind(kinds[at])))
	row.add_child(options(rarities(), rarities().find(def.rarity), func(at: int) -> void:
		remember()
		def.rarity = rarities()[at]
		changed()))
	_form.add_child(number(def, "price", 0, 100000, 1, "Price", "coins", 60))
	_form.add_child(area(def, "text", "What the player reads about it", 44))
	if def.use != GearItem.Use.CARRIED:
		label(_form, "While it is worn" if def.use == GearItem.Use.WORN else "When it is used", "title")
		if def.use == GearItem.Use.USED_UP:
			var lasts := number(def, "seconds", 0, 600, 0.5, "Lasts", "s (0 = for good)", 60)
			lasts.get_child(1).value_changed.connect(func(_to: float) -> void: _build_all.call_deferred())
			_form.add_child(lasts)
		changes_box(_form, def.changes, "+ Change")
		label(_form, "Only if" if def.use == GearItem.Use.USED_UP else "Can only be worn if", "title")
		# Conditions can look at everything.
		var some := values
		values = ValueList.list()
		checks_box(_form, def.needs)
		values = some
	if kind_of(def) == "Weapon" or def.held:
		label(_form, "In the hand", "title")
		var hand := HBoxContainer.new()
		_form.add_child(hand)
		hand.add_child(picture_slot("held", 72.0))
		label(hand, "The weapon standing upright, three times as tall as wide. Empty: the usual sword.", "dim").size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Short enough for the narrow column: value, + × =, number.
func _change_row(parent: Control, changes: Array[ValueChange], at: int) -> void:
	var change := changes[at]
	if _kind(change.value) != "number":
		super(parent, changes, at)
		return
	var flow := _row(parent, changes, at)
	flow.add_child(value_picker(change, true))
	var action := options(["+", "×", "="], change.action, func(to: int) -> void:
		remember()
		change.action = to
		if to == ValueChange.Action.MULTIPLY and change.amount == 0.0:
			change.amount = 1.0
		changed(true))
	action.tooltip_text = "+ add, × multiply by, = set to"
	flow.add_child(action)
	flow.add_child(number(change, "amount", -1000000, 1000000, 0.01 if change.action == ValueChange.Action.MULTIPLY else _step(change.value)))


func set_kind(kind: String) -> void:
	remember()
	match kind:
		POTION:
			def.use = GearItem.Use.USED_UP
		CARRIED:
			def.use = GearItem.Use.CARRIED
		_:
			def.use = GearItem.Use.WORN
			def.slot = kind
			def.seconds = 0.0
	changed(true)


# --- Trying it on -------------------------------------------------------------


func _build_try() -> void:
	var page := VBoxContainer.new()
	page.name = "Try on"
	_tabs.add_child(page)
	var box := _scroll(page)
	# On a small screen it can be moved sideways instead of making everything wider.
	box.get_parent().horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	label(box, "The player already wears", "title")
	_outfit_row = HFlowContainer.new()
	box.add_child(_outfit_row)
	_not_worn = label(box, "")
	_worn_part = VBoxContainer.new()
	box.add_child(_worn_part)
	var middle := HFlowContainer.new()
	middle.add_theme_constant_override("h_separation", roundi(8 * unit))
	_worn_part.add_child(middle)
	_swing = Swing.new()
	_swing.unit = unit
	_swing.custom_minimum_size = Vector2(124, 140) * unit
	_swing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(_swing)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(side)
	_numbers_title = label(side, "", "title")
	_numbers_grid = GridContainer.new()
	_numbers_grid.columns = 3
	_numbers_grid.add_theme_constant_override("h_separation", roundi(8 * unit))
	side.add_child(_numbers_grid)
	var row := HFlowContainer.new()
	_worn_part.add_child(row)
	row.add_child(caption("Against one of each, for"))
	var names := SKILLS.map(func(one: int) -> String: return "%s %s player" % ["an" if one == Meter.Trial.Skill.AVERAGE else "a", Meter.Trial.SKILL_NAMES[one].to_lower()])
	row.add_child(options(names, SKILLS.find(skill), func(at: int) -> void:
		skill = SKILLS[at]
		_show_fights()))
	button(row, "▶ In the game with this", try_in_game, "Starts the game with everything above in the bag and worn")
	_fights = GridContainer.new()
	_fights.columns = 4
	_fights.add_theme_constant_override("h_separation", roundi(10 * unit))
	_worn_part.add_child(_fights)
	_fights_note = label(_worn_part, "Hits to fall: how many the player takes, by its strongest attack. Health lost: the average of %d fights in an empty room." % Meter.FIGHTS, "dim")


## One entry for each place; those whose item is gone become empty.
func _fit_outfit() -> void:
	var places := outfit_places()
	outfit.resize(places.size())
	for i in places.size():
		if not _items.has(outfit[i]) or _items[outfit[i]].slot != places[i]:
			outfit[i] = ""


## ["Weapon", "Helmet", "Ring", "Ring"]
func outfit_places() -> PackedStringArray:
	var result := PackedStringArray()
	for slot: String in slots():
		for i in int(slots()[slot]):
			result.append(slot)
	return result


func _fill_outfit() -> void:
	clear(_outfit_row)
	var places := outfit_places()
	for i in places.size():
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 0)
		_outfit_row.add_child(column)
		label(column, places[i], "dim").custom_minimum_size.x = 0
		var things: Array[Dictionary] = [{"key": "", "title": "Nothing", "group": ""}]
		for key: String in _sorted(places[i]):
			things.append({"key": key, "title": _items[key].name, "group": "", "icon": _items[key].icon})
		var choice := picker(things, outfit[i], func(key: String) -> void:
			outfit[i] = key
			_show_try())
		choice.custom_minimum_size.x = 104 * unit
		column.add_child(choice)


## Without the item that is looked at.
func items_without() -> Array[GearItem]:
	var result: Array[GearItem] = []
	for key in outfit:
		if key and _items.has(key) and _items[key] != def:
			result.append(_items[key])
	return result


## The same, with the item in its place; what was there makes room.
func items_with() -> Array[GearItem]:
	var result := items_without()
	if def.use == GearItem.Use.WORN:
		var there := result.filter(func(item: GearItem) -> bool: return item.slot == def.slot)
		if there.size() >= int(slots().get(def.slot, 1)) and there:
			result.erase(there[0])
	result.append(def)
	return result


func _show_try() -> void:
	_fill_outfit()
	_worn_part.visible = def != null and def.is_for_a_while()
	_not_worn.visible = not _worn_part.visible
	if def == null:
		_not_worn.text = ""
		return
	if _not_worn.visible:
		_not_worn.text = "It is only carried. Conditions and chests can ask for it: \"Items the player has\"." if def.use == GearItem.Use.CARRIED else "It works at once and is gone. %s" % used_text()
		return
	var before := GearRules.numbers(plain_numbers, items_without())
	var after := GearRules.numbers(plain_numbers, items_with())
	_swing.without = before
	_swing.with = after
	_swing.held = null
	for item in items_with():
		if item.held:
			_swing.held = item.held
	_swing.foe = _enemies.values()[0] if _enemies else null
	_swing.start()
	_show_numbers(before, after)
	_show_fights()


## "+4 Health: two hearts of three."
func used_text() -> String:
	var parts := PackedStringArray()
	for change: ValueChange in def.changes:
		if change == null:
			continue
		var text := ValueList.change_text(change, ValueList.list())
		if change.value == "health" and change.action == ValueChange.Action.ADD:
			text += " (%d%% of a full bar)" % roundi(change.amount / maxf(float(plain_numbers.get("max_health", 1)), 1.0) * 100.0)
		parts.append(text)
	return ", ".join(parts)


func _show_numbers(before: Dictionary, after: Dictionary) -> void:
	var gone := items_without().filter(func(item: GearItem) -> bool: return not items_with().has(item))
	_numbers_title.text = "%s instead of %s" % [def.name, gone[0].name] if gone else "With %s" % def.name
	clear(_numbers_grid)
	_number_row("Damage of a hit", GearRules.damage(before), GearRules.damage(after))
	_number_row("Damage per second", GearRules.damage(before) * GearRules.hits_per_second(before), GearRules.damage(after) * GearRules.hits_per_second(after))
	for key: String in after:
		if after[key] is int or after[key] is float:
			var side := GearRules.better(key, before[key], after[key])
			if side:
				_number_row(title_of(key), before[key], after[key], side)
		elif after[key] != before[key]:
			_cell(_numbers_grid, title_of(key))
			_cell(_numbers_grid, _any(before[key]))
			_cell(_numbers_grid, _any(after[key]))


static func _any(value: Variant) -> String:
	return ("yes" if value else "no") if value is bool else str(value)


func _number_row(title: String, before: float, after: float, side := 2) -> void:
	if side == 2:
		side = 0 if is_equal_approx(before, after) else 1 if after > before else -1
	_cell(_numbers_grid, title)
	_cell(_numbers_grid, _short(before)).modulate = Color(1, 1, 1, 0.65)
	var change := ""
	if side and not is_zero_approx(before):
		change = "  %s%d%%" % ["+" if after > before else "−", roundi(absf(after / before - 1.0) * 100.0)]
	_cell(_numbers_grid, _short(after) + change, side)


func _cell(parent: Control, text: String, side := 0) -> Label:
	var made := Label.new()
	made.text = text
	if side:
		made.add_theme_color_override("font_color", BETTER if side > 0 else WORSE)
	parent.add_child(made)
	return made


static func _short(number_shown: float) -> String:
	return ValueList.short(snappedf(number_shown, 0.01))


func _show_fights() -> void:
	clear(_fights)
	if def == null or not def.is_for_a_while() or _enemies.is_empty():
		_fights_note.visible = false
		return
	_fights_note.visible = true
	var before := GearRules.numbers(plain_numbers, items_without())
	var after := GearRules.numbers(plain_numbers, items_with())
	for title: String in ["", "Hits to kill", "Hits to fall", "Health lost"]:
		_cell(_fights, title).modulate = Color(1, 1, 1, 0.65)
	for key in _enemies:
		var foe := _enemies[key]
		var head := HBoxContainer.new()
		_fights.add_child(head)
		var face := TextureRect.new()
		face.texture = foe.picture
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size = Vector2(26, 26) * unit
		head.add_child(face)
		_cell(head, foe.name)
		_pair(_hits_to_kill(foe, before), _hits_to_kill(foe, after), true)
		_pair(_hits_to_fall(foe, before), _hits_to_fall(foe, after), false)
		var waves: Array[Array] = [[foe]]
		var lost_before := _meter.lost(waves, skill, before)
		var lost_after := _meter.lost(waves, skill, after)
		if lost_before < 0.0 or lost_after < 0.0:
			_cell(_fights, "...")
		else:
			_pair(snappedf(lost_before, 0.1), snappedf(lost_after, 0.1), true, 0.25)


## "5 → 4". A difference smaller than "least" is chance.
func _pair(before: float, after: float, less_is_better: bool, least := 0.01) -> void:
	if before == INF or after == INF:
		_cell(_fights, "never")
		return
	var side := 0 if absf(after - before) < least else 1 if (after < before) == less_is_better else -1
	_cell(_fights, "%s → %s" % [_short(before), _short(after)] if side else _short(after), side)


static func _hits_to_kill(foe: EnemyDef, with: Dictionary) -> float:
	var damage := GearRules.damage(with)
	return ceilf(foe.health / damage - 0.001) if damage > 0.0 else INF


## By its strongest attack.
static func _hits_to_fall(foe: EnemyDef, with: Dictionary) -> float:
	var most := foe.touch_damage
	for attack: EnemyAttack in foe.attacks:
		if attack:
			most = maxi(most, attack.damage)
	most = GearRules.after_armor(most, with.get("armor", 0))
	return ceilf(float(with.get("max_health", 1)) / most) if most > 0 else INF


func try_in_game() -> void:
	var scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if scene == "":
		OS.alert("The project has no main scene yet. Choose one in Project Settings > Application > Run.")
	elif def:
		play_with("TRY_ITEMS", try_text(), scene)


## The item itself comes last, so that it is the one that is worn.
func try_text() -> String:
	var all := PackedStringArray()
	for item in items_without():
		all.append(item.id())
	all.append(def.id())
	return ",".join(all)


# --- All items ----------------------------------------------------------------


func _build_table() -> void:
	var page := VBoxContainer.new()
	page.name = "All items"
	_tabs.add_child(page)
	var row := HBoxContainer.new()
	page.add_child(row)
	row.add_child(caption("Show"))
	_filter = OptionButton.new()
	_filter.item_selected.connect(func(at: int) -> void:
		shown = _filter.get_item_text(at) if at else ""
		_fill_table())
	row.add_child(_filter)
	label(page, "Click a cell twice to change it: +2, x1.5 or =3; empty removes it. Click a title to sort.", "dim")
	_table = Tree.new()
	_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_table.hide_root = true
	_table.column_titles_visible = true
	_table.select_mode = Tree.SELECT_SINGLE
	_table.add_theme_constant_override("icon_max_width", roundi(20 * unit))
	_table.item_edited.connect(_on_cell_edited)
	_table.item_selected.connect(_on_cell_selected)
	_table.column_title_clicked.connect(func(column: int, _button: int) -> void:
		_sort_down = not _sort_down if column == _sort else false
		_sort = column
		_fill_table())
	page.add_child(_table)


## Name, kind, rarity, price, one column per value, damage in a second.
func _fill_table() -> void:
	if not _table.is_visible_in_tree():
		return
	var rows: Array[GearItem] = []
	for key in _items:
		if shown == "" or kind_of(_items[key]) == shown:
			rows.append(_items[key])
	_columns.clear()
	var all := ValueList.list()
	for value in all:
		if rows.any(func(item: GearItem) -> bool: return _change_of(item, value["key"]) != null):
			_columns.append(value["key"])
	var titles := PackedStringArray(["Item", "Kind", "Rarity", "Price"])
	for key in _columns:
		titles.append(ValueList.find(key, all)["title"])
	titles.append("Damage/s")
	_sort = mini(_sort, titles.size() - 1)
	rows.sort_custom(func(a: GearItem, b: GearItem) -> bool:
		var one: Variant = _sort_value(a, _sort)
		var two: Variant = _sort_value(b, _sort)
		if one == two:
			return a.name < b.name
		return one > two if _sort_down else one < two)
	_table.clear()
	_table.columns = titles.size()
	for i in titles.size():
		_table.set_column_title(i, titles[i] + ((" ▼" if _sort_down else " ▲") if i == _sort else ""))
		_table.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		_table.set_column_expand(i, true)
		_table.set_column_expand_ratio(i, 3 if i == 0 else 2)
		_table.set_column_custom_minimum_width(i, roundi((120 if i == 0 else 76) * unit))
	var root := _table.create_item()
	for item in rows:
		var row := _table.create_item(root)
		row.set_metadata(0, item.id())
		row.set_text(0, item.name)
		row.set_icon(0, item.icon)
		row.set_custom_color(0, color_of(item))
		row.set_text(1, kind_of(item))
		row.set_cell_mode(2, TreeItem.CELL_MODE_RANGE)
		row.set_text(2, ",".join(PackedStringArray(rarities())))
		row.set_range(2, maxi(rarities().find(item.rarity), 0))
		row.set_cell_mode(3, TreeItem.CELL_MODE_RANGE)
		row.set_range_config(3, 0, 100000, 1)
		row.set_range(3, item.price)
		for i in _columns.size():
			row.set_text(4 + i, cell_text(_change_of(item, _columns[i])))
		var last := titles.size() - 1
		if item.use == GearItem.Use.WORN:
			var numbers := GearRules.numbers(plain_numbers, [item])
			row.set_text(last, _short(snappedf(GearRules.damage(numbers) * GearRules.hits_per_second(numbers), 0.1)))
		for i in titles.size():
			row.set_editable(i, i != 1 and i != last)
		row.set_custom_color(1, Color(1, 1, 1, 0.6))
		row.set_custom_color(last, Color(1, 1, 1, 0.6))
		if item == def:
			for i in titles.size():
				row.set_custom_bg_color(i, Color(1, 1, 1, 0.08))


func _sort_value(item: GearItem, column: int) -> Variant:
	match column:
		0:
			return item.name.to_lower()
		1:
			return kind_of(item)
		2:
			return rarities().find(item.rarity)
		3:
			return item.price
	if column - 4 < _columns.size():
		var change := _change_of(item, _columns[column - 4])
		return change.amount if change else -INF
	var numbers := GearRules.numbers(plain_numbers, [item])
	return GearRules.damage(numbers) * GearRules.hits_per_second(numbers)


static func _change_of(item: GearItem, key: String) -> ValueChange:
	for change in item.changes:
		if change and change.value == key:
			return change
	return null


## "+2", "x1.5", "=3", "" for none
static func cell_text(change: ValueChange) -> String:
	if change == null:
		return ""
	match change.action:
		ValueChange.Action.MULTIPLY:
			return "x" + ValueList.short(change.amount)
		ValueChange.Action.SET:
			return "=" + ValueList.short(change.amount)
	return ("+" if change.amount >= 0.0 else "-") + ValueList.short(absf(change.amount))


## Clicking a row selects its item without building the table anew.
func _on_cell_selected() -> void:
	var row := _table.get_selected()
	if row:
		_take(row.get_metadata(0))


func _take(key: String) -> void:
	if def and def.id() == key:
		return
	def = _items.get(key)
	_history.clear()
	read_values()
	_fill_list()
	_build_form.call_deferred()
	clear(_warnings)
	for problem in problems():
		label(_warnings, "⚠ " + problem, "warning")
	_found.text = "Found: " + ", ".join(_places[key]) if _places.has(key) else ""


func _on_cell_edited() -> void:
	var row := _table.get_edited()
	var column := _table.get_edited_column()
	_take(row.get_metadata(0))
	remember()
	match column:
		0:
			if row.get_text(0).strip_edges():
				def.name = row.get_text(0).strip_edges()
		2:
			def.rarity = rarities()[int(row.get_range(2))]
		3:
			def.price = int(row.get_range(3))
		_:
			set_cell(def, _columns[column - 4], row.get_text(column))
	changed(true)


## Writes "+2", "x1.5", "=3" or "" into an item. Anything that is no number changes nothing.
static func set_cell(item: GearItem, key: String, typed: String) -> void:
	var text := typed.strip_edges().to_lower().replace(",", ".").replace("−", "-").replace("×", "x").replace("*", "x")
	var change := _change_of(item, key)
	if text == "":
		item.changes.erase(change)
		return
	var action := ValueChange.Action.ADD
	if text.begins_with("x"):
		action = ValueChange.Action.MULTIPLY
	elif text.begins_with("="):
		action = ValueChange.Action.SET
	var amount := text.trim_prefix("x").trim_prefix("=").strip_edges()
	if not amount.is_valid_float():
		return
	if change == null:
		change = ValueChange.new()
		change.value = key
		item.changes.append(change)
	change.action = action
	change.amount = amount.to_float()
