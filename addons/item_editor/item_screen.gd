@tool
extends "res://addons/battle_rows/battle_screen.gd"
## The "Items" tab. On the left: what an item changes, its price and rarity. Try on: the player without and with it,
## against every enemy. Fight: play with it. Moves: the strikes of a weapon. Powers: what happens when it hits,
## what it protects from, its set. Picture: drawing it from parts. Levels: improving it. All items: a table that can be edited like a spreadsheet.
## "New weapon..." makes a whole weapon out of a few wishes.
## Every item is one file in res://items/; changes are saved right away.

const MoveView = preload("move_view.gd")
const MovesPage = preload("moves_page.gd")
const LevelsPage = preload("levels_page.gd")
const PicturePage = preload("picture_page.gd")
const MakerPage = preload("maker_page.gd")
const SeriesPage = preload("series_page.gd")
const WeaponMap = preload("weapon_map.gd")
const Recipes = preload("weapon_recipes.gd")
const Drawer = preload("weapon_drawer.gd")
const Lists = preload("weapon_lists.gd")
const ItemSource = preload("item_source.gd")
const ItemMaker = preload("item_maker.gd")
const TryPage = preload("res://addons/battle_rows/try_page.gd")
const Meter = preload("res://mechanics/enemies/fight_meter.gd")
const BETTER := Color("#8fd07a")
const WORSE := Color("#ff8a80")
## Before the key of a place or of a kind, where both are in one list: "worn:Ring", "kind:potion"
const WORN := "worn:"
const KIND := "kind:"

## A shape of a weapon should be drawn: its key in Lists.PARTS.
signal shape_wanted(part: String)

enum Tab { TRY_ON, FIGHT, MOVES, POWERS, LEVELS, PICTURE, ALL }

## Key of EnemyLists.PLAYERS.
var skill := Meter.Trial.judge()
## Which items the table shows; "" = all.
var shown := ""

var pictures: PicturePage
var maker: MakerPage
## The same for everything that is no weapon.
var other_maker: ItemMaker
var series: SeriesPage

var _split: HBoxContainer
var _shown_list: VBoxContainer
var _shown_form: VBoxContainer
var _typed_name: LineEdit
var _new_kind: OptionButton
var _typed_search: LineEdit
var _tabs: TabContainer
var _found: Label
var _shown_problems: VBoxContainer
var _meter := Meter.new()
var _items: Dictionary[String, GearItem] = {}
var _enemies: Dictionary[String, EnemyDef] = {}
## Item -> where it is found: ["Treasury", "Guard 15%"]
var _places := {}

# Trying it on
var _outfit_row: HFlowContainer
var _swing: MoveView
var _numbers_grid: GridContainer
var _numbers_title: Label
var _fights: GridContainer
var _fights_note: Label
var _worn_part: Control
var _not_worn: Label
var _extra: VBoxContainer

# Playing with it
var _play: TryPage
var _play_against: OptionButton
## Key of the enemy to play against.
var _rival := ""

var _moves: MovesPage
var _levels: LevelsPage
var _powers: VBoxContainer

# Table
var _filter: OptionButton
var _shown_table: Tree
## Values that have a column.
var _columns: Array[String] = []
var _sort := 0
var _sort_down := false
# The same as a map
var map: WeaponMap
var _map_page: VBoxContainer
var _table_page: VBoxContainer
var _map_words: Label
## The weapon as it was before it was dragged on the map.
var _before_drag: GearItem


func folder() -> String:
	return BagItem.FOLDER


func is_mine(file: Resource) -> bool:
	return file is GearItem


func make_new(title: String) -> Resource:
	var made := GearItem.new()
	made.name = title
	made.rarity = rarities()[0]
	put_sort(made, str(_new_kind.get_selected_metadata()) if _new_kind.selected >= 0 else sorts()[0])
	return made


## Every place and every kind an item can have: "worn:Weapon", "kind:potion".
func sorts() -> Array[String]:
	var result: Array[String] = []
	for key: String in MadeLists.records(ItemLists.PLACES):
		result.append(WORN + key)
	for key: String in MadeLists.records(ItemLists.KINDS):
		result.append(KIND + key)
	return result


static func sort_of(item: GearItem) -> String:
	return WORN + item.slot if item.use == GearItem.Use.WORN else KIND + item.kind_key()


static func sort_title(sort: String) -> String:
	var list := ItemLists.PLACES if sort.begins_with(WORN) else ItemLists.KINDS
	var key := sort.get_slice(":", 1)
	return MadeLists.title(list, key) + ("" if MadeLists.has(list, key) else " (missing)")


static func put_sort(item: GearItem, sort: String) -> void:
	var key := sort.get_slice(":", 1)
	if sort.begins_with(WORN):
		item.kind = ""
		item.use = GearItem.Use.WORN
		item.slot = key
		item.seconds = 0.0
	else:
		item.kind = key
		item.use = GearItem.Use.CARRIED if MadeLists.value(ItemLists.KINDS, key, "does") == ItemLists.CARRIED else GearItem.Use.USED_UP
		item.slot = ""


func rarities() -> Array:
	return MadeLists.records(ItemLists.RARITIES).keys()


func rarity_names() -> Array:
	return rarities().map(func(key: String) -> String: return MadeLists.title(ItemLists.RARITIES, key))


func color_of(item: GearItem) -> Color:
	return ItemLists.color_of(item.rarity)


func source() -> DefinitionSource:
	return ItemSource.new()


func definitions_tab() -> String:
	return Lists.KINDS["file"] if maker.visible else ItemLists.PLACES["file"]


# --- Screen -------------------------------------------------------------------


func _build(into: Control) -> void:
	var split := HBoxContainer.new()
	_split = split
	split.add_theme_constant_override("separation", roundi(10 * unit))
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 348 * unit
	split.add_child(left)
	var makers := HBoxContainer.new()
	left.add_child(makers)
	button(makers, "New weapon...", open_maker, "Choose a kind, how strong it is, its damage and its looks; the moves, numbers and pictures are made for you").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(makers, "New other item...", open_other_maker, "Armor, rings, potions, bombs, food...: choose what it begins as and how strong it is; its numbers, its name and its picture are made for you").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	left.add_child(row)
	_typed_name = LineEdit.new()
	_typed_name.placeholder_text = "New item"
	_typed_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_typed_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	row.add_child(_typed_name)
	_new_kind = OptionButton.new()
	_new_kind.custom_minimum_size.x = 92 * unit
	_new_kind.clip_text = true
	_new_kind.fit_to_longest_item = false
	row.add_child(_new_kind)
	button(row, "Add", _create_typed)
	_typed_search = LineEdit.new()
	_typed_search.placeholder_text = "Search"
	_typed_search.clear_button_enabled = true
	_typed_search.text_changed.connect(func(_text: String) -> void: _fill_list())
	left.add_child(_typed_search)
	var halves := VSplitContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(halves)
	_shown_list = scroll_box(halves)
	_shown_list.add_theme_constant_override("separation", roundi(2 * unit))
	_shown_form = scroll_box(halves)
	_shown_list.get_parent().size_flags_stretch_ratio = 0.6
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 344 * unit
	split.add_child(right)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_tabs)
	_build_try()
	_build_play()
	_moves = MovesPage.new()
	_tabs.add_child(_moves)
	_moves.build(self)
	var page := VBoxContainer.new()
	page.name = "Powers"
	_tabs.add_child(page)
	_powers = scroll_box(page)
	_levels = LevelsPage.new()
	_tabs.add_child(_levels)
	_levels.build(self)
	pictures = PicturePage.new()
	_tabs.add_child(pictures)
	pictures.build(self)
	_build_table()
	_tabs.tab_changed.connect(func(_tab: int) -> void:
		_build_page()
		_show())
	_found = label(right, "", "dim")
	_shown_problems = VBoxContainer.new()
	_shown_problems.add_theme_constant_override("separation", 0)
	right.add_child(_shown_problems)
	maker = MakerPage.new()
	maker.visible = false
	into.add_child(maker)
	maker.build(self)
	maker.closed.connect(close_maker)
	other_maker = ItemMaker.new()
	other_maker.visible = false
	into.add_child(other_maker)
	other_maker.build(self)
	other_maker.closed.connect(close_maker)
	series = SeriesPage.new()
	series.visible = false
	into.add_child(series)
	series.build(self)
	series.closed.connect(close_maker)


## item: a weapon that was made there, to change it.
func open_maker(item: GearItem = null) -> void:
	_split.hide()
	other_maker.hide()
	maker.show()
	maker.open(item)


func open_other_maker(item: GearItem = null) -> void:
	_split.hide()
	other_maker.show()
	other_maker.open(item)


func open_shape(part := "") -> void:
	shape_wanted.emit(part)


## Several items out of the one that is selected.
func open_series() -> void:
	_split.hide()
	series.show()
	series.open(def)


func close_maker() -> void:
	maker.hide()
	other_maker.hide()
	series.hide()
	_split.show()
	_build_all()


func _create_typed() -> void:
	var title := _typed_name.text.strip_edges()
	if title:
		_typed_name.text = ""
		_typed_search.text = ""
		create(title)


func refresh() -> void:
	if not is_visible_in_tree():
		return
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	_items = GearItem.everything()
	_enemies = EnemyDef.all()
	_meter.forget()
	read_plain()
	_find_places()
	if def == null and not _items.is_empty():
		def = _items.values()[0]
	read_values()
	_fill_kinds()
	fit_outfit(_items)
	_fill_list()
	_build_all()
	# The lists may have changed while a maker is open.
	if maker.visible:
		maker.show_again()
	elif other_maker.visible:
		other_maker.show_again()


## Only what an item of this kind can really change.
func read_values() -> void:
	super()
	if def and def.is_for_a_while():
		values = values.filter(func(value: Dictionary) -> bool: return value["group"] == "Values" and not ItemLists.is_spent(value["key"]) and ItemLists.is_offered(value["key"]))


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
	_build_page()
	_show()


## The rows of the tab that is open; the others are built when they are opened.
func _build_page() -> void:
	match _tabs.current_tab:
		Tab.MOVES:
			_moves.show_item()
		Tab.POWERS:
			_build_powers()
		Tab.LEVELS:
			_levels.show_item()
		Tab.PICTURE:
			pictures.show_item()


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _tabs.current_tab == Tab.TRY_ON and _meter.is_busy() and _meter.work(8):
		_show_fights()


func _show() -> void:
	clear(_shown_problems)
	_found.text = ""
	if def:
		var where: PackedStringArray = _places.get(def.id(), PackedStringArray())
		_found.text = "Found: " + ", ".join(where) if where else ""
		for problem in problems():
			label(_shown_problems, "⚠ " + problem, "warning")
	match _tabs.current_tab:
		Tab.TRY_ON:
			_show_try()
		Tab.FIGHT:
			_restart()
		Tab.MOVES:
			_moves.show_numbers()
		Tab.POWERS:
			fresh_power_words(_powers, false)
		Tab.LEVELS:
			_levels.show_numbers()
		Tab.PICTURE:
			pictures.show_numbers()
		Tab.ALL:
			_fill_table.call_deferred()
			fill_map.call_deferred()


func _fill_kinds() -> void:
	var before: Variant = _new_kind.get_selected_metadata() if _new_kind.selected >= 0 else ""
	_new_kind.clear()
	_filter.clear()
	_filter.add_item("All items")
	_filter.set_item_metadata(0, "")
	for sort in sorts():
		_new_kind.add_item(sort_title(sort))
		_new_kind.set_item_metadata(-1, sort)
		_filter.add_item(sort_title(sort))
		_filter.set_item_metadata(-1, sort)
		if sort == before:
			_new_kind.select(_new_kind.item_count - 1)
		if sort == shown:
			_filter.select(_filter.item_count - 1)


func _fill_list() -> void:
	clear(_shown_list)
	var wanted := _typed_search.text.strip_edges().to_lower()
	var kinds := sorts()
	for key in _items:
		if not kinds.has(sort_of(_items[key])):
			kinds.append(sort_of(_items[key]))
	for kind: String in kinds:
		var first := true
		for key in _sorted(kind):
			var item := _items[key]
			if wanted and not item.name.to_lower().contains(wanted):
				continue
			if first:
				label(_shown_list, sort_title(kind), "dim")
				first = false
			var line_button := button(_shown_list, item.name, select.bind(key))
			line_button.icon = item.icon
			line_button.add_theme_constant_override("icon_max_width", roundi(22 * unit))
			line_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			line_button.toggle_mode = true
			line_button.button_pressed = item == def
			plain_icon(line_button)
			for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				line_button.add_theme_color_override("font_color" if state == "normal" else "font_%s_color" % state, color_of(item))


## The items of a kind, the cheapest first.
func _sorted(kind: String) -> Array:
	var mine := _items.keys().filter(func(key: String) -> bool: return sort_of(_items[key]) == kind)
	mine.sort_custom(func(a: String, b: String) -> bool:
		return _items[a].price < _items[b].price if _items[a].price != _items[b].price else a < b)
	return mine


# --- Pictures -----------------------------------------------------------------


## Undo brings these files back as they are now. Call after remember().
func keep_pictures(files: PackedStringArray) -> void:
	var texts := {}
	for file in files:
		texts[file] = FileAccess.get_file_as_string(file)
	_history.back().set_meta("pictures", texts)


func undo() -> void:
	var texts: Dictionary = _history.back().get_meta("pictures", {}) if _history else {}
	for path: String in texts:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string(texts[path])
			file.close()
	if texts:
		await import_files(PackedStringArray(texts.keys()))
	super()


func import_files(files: PackedStringArray) -> void:
	await Icons.take_in(files, get_tree())


# --- Where it is found --------------------------------------------------------


func _find_places() -> void:
	_places.clear()
	var rooms := DungeonRoom.all()
	for room in rooms:
		for thing: DungeonThing in rooms[room].things:
			if thing and thing.does() == "chest":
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
	if item.icon == null and ItemLists.warns("picture"):
		result.append("It has no picture.")
	if item.use == GearItem.Use.WORN and int(slots().get(item.slot, 0)) < 1:
		result.append("There is no place \"%s\" to wear it. The places are in Definitions > Places to wear." % item.slot)
	if ItemLists.warns("nothing") and item.use != GearItem.Use.CARRIED and item.changes.is_empty() and not item.is_special():
		result.append("It changes nothing.")
	var known := ValueList.list()
	for change in item.changes:
		if change == null:
			continue
		if ValueList.find(change.value, known).is_empty():
			result.append("Choose what it changes." if change.value == "" else "It changes \"%s\", which does not exist." % change.value)
		elif item.is_for_a_while() and (ItemLists.is_spent(change.value) or change.value.begins_with(ValueList.ITEM)):
			result.append("%s is used up while playing, so wearing something cannot change it. Use %s instead." % [value_title(change.value), "Max Health" if change.value == "health" else "a chest or a potion"])
		elif ItemLists.warns("too_small") and item.is_for_a_while() and _is_same_after(change):
			result.append("%s stays the same; the change is too small for a whole number." % value_title(change.value))
	if item.seconds > 0.0 and item.use != GearItem.Use.USED_UP:
		result.append("Its time only counts for things that are used up.")
	for check in item.needs:
		if check and ValueList.find(check.value, known).is_empty():
			result.append("One of its conditions has no value.")
	result.append_array(_deeper_problems(item))
	if ItemLists.warns("nowhere") and not _places.has(item.id()):
		result.append("It is found nowhere: put it in a chest (Dungeon > Rooms) or let an enemy leave it behind (Enemies).")
	var other := beaten_by(item) if ItemLists.warns("beaten") else null
	if other:
		result.append("Nobody needs it: \"%s\" is at least as good in everything and does not cost more." % other.name)
	return result


## Moves, powers, levels and properties.
func _deeper_problems(item: GearItem) -> PackedStringArray:
	var result := PackedStringArray()
	for one: WeaponMove in item.moves + [item.charged]:
		if one:
			result.append_array(one.problems())
	for power: FightPower in item.powers:
		if power:
			result.append_array(power.problems(false))
	if item.use == GearItem.Use.USED_UP and item.seconds <= 0.0 and item.powers.any(func(one: FightPower) -> bool: return one and one.on() != FightPower.When.USED):
		result.append("A power only works while the item lasts, but it is over at once. Give it some seconds.")
	if item.set_key and ItemSet.read(item.set_key) == null:
		result.append("Its set \"%s\" does not exist." % item.set_key)
	var before := 0
	for number in item.levels.size():
		var level: ItemLevel = item.levels[number]
		if level == null:
			continue
		if level.changes.is_empty():
			result.append("The improvement +%d makes nothing better." % (number + 1))
		if level.price < before and ItemLists.warns("cheaper"):
			result.append("The improvement +%d is cheaper than the one before." % (number + 1))
		if level.item and BagItem.read(level.item) == null:
			result.append("The improvement +%d needs \"%s\", which does not exist." % [number + 1, level.item])
		before = level.price
	if maxi(item.rolls_from, item.rolls_to) > item.rolls.size() and item.rolls:
		result.append("It can have %d properties, but there are only %d to choose from." % [maxi(item.rolls_from, item.rolls_to), item.rolls.size()])
	return result


func _is_same_after(change: ValueChange) -> bool:
	var before: Variant = plain_numbers.get(change.value)
	if not before is int or change.amount == 0.0:
		return false
	return change.how() in ["add", "take"] and roundi(before + change.amount) == before


## Another item for the same place that is at least as good in every way, and not more expensive. null: none.
func beaten_by(item: GearItem) -> GearItem:
	# What it does besides changing numbers cannot be compared.
	if item.use != GearItem.Use.WORN or item.changes.is_empty() or item.is_special():
		return null
	var mine := GearRules.numbers(plain_numbers, [item])
	for key in _items:
		var other := _items[key]
		if other == item or other.use != GearItem.Use.WORN or other.slot != item.slot or other.price > item.price or not other.needs.is_empty() or other.is_special():
			continue
		var theirs := GearRules.numbers(plain_numbers, [other])
		var fine := true
		for value: String in mine:
			if mine[value] is int or mine[value] is float:
				fine = fine and GearRules.better(value, mine[value], theirs[value]) >= 0
			else:
				fine = fine and (value == "kit" or mine[value] == theirs[value])
		if fine:
			return other
	return null


func value_title(key: String) -> String:
	return ValueList.find(key, ValueList.list()).get("title", key.capitalize())


# --- Form ---------------------------------------------------------------------


func _build_form() -> void:
	clear(_shown_form)
	if def == null:
		label(_shown_form, "Add your first item above.")
		return
	head_row(_shown_form)
	var tools := flow(_shown_form)
	if def.recipe:
		button(tools, "Change in the maker...", func() -> void:
			if def.recipe.has("start"):
				open_other_maker(def)
			else:
				open_maker(def), "Opens it with the wishes it was made from")
	if def.use == GearItem.Use.WORN:
		button(tools, "Make a series...", open_series, "Several items from this one: stronger and stronger, or one of each kind of damage")
	var top := HBoxContainer.new()
	_shown_form.add_child(top)
	top.add_child(picture_slot("icon", 72.0))
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(beside)
	beside.add_child(line(def, "name", "Name"))
	var kinds := sorts()
	var now := sort_of(def)
	if not kinds.has(now):
		kinds.append(now)
	var row := HFlowContainer.new()
	beside.add_child(row)
	row.add_child(options(kinds.map(sort_title), kinds.find(now), func(at: int) -> void: set_sort(kinds[at])))
	row.add_child(_rarity_picker())
	form(_shown_form, def, {
		"price": ["Price", func(box: Control, title: String) -> void: box.add_child(number(def, "price", 0, 100000, 1, title, "coins", 60))],
		"text": ["What the player reads", func(box: Control, _title: String) -> void: box.add_child(area(def, "text", "What the player reads about it", 44))],
		"changes": ["What it changes", _changes_rows],
		"needs": ["Only if", _needs_rows],
		"deeper": ["What else it has", _deeper_rows],
		"hand": ["In the hand", _hand_rows],
	})


func _rarity_picker() -> OptionButton:
	var made := record_picker(ItemLists.RARITIES, def.rarity, func(key: String) -> void:
		remember()
		def.rarity = key
		changed())
	made.size_flags_horizontal = Control.SIZE_FILL
	made.custom_minimum_size.x = 116 * unit
	return made


func _changes_rows(parent: Control, title: String) -> void:
	if def.use == GearItem.Use.CARRIED:
		return
	label(parent, title if MadeLists.form_of(def).titles.has("changes") else "While it is worn" if def.use == GearItem.Use.WORN else "When it is used", "title")
	if def.use == GearItem.Use.USED_UP:
		var lasts := number(def, "seconds", 0, 600, 0.5, "Lasts", "s (0 = for good)", 60)
		lasts.get_child(1).value_changed.connect(func(_to: float) -> void: _build_all.call_deferred())
		parent.add_child(lasts)
	changes_box(parent, def.changes, "+ Change")


func _needs_rows(parent: Control, title: String) -> void:
	if def.use == GearItem.Use.CARRIED:
		return
	label(parent, title if MadeLists.form_of(def).titles.has("needs") else "Only if" if def.use == GearItem.Use.USED_UP else "Can only be worn if", "title")
	# Conditions can look at everything.
	var some := values
	values = ValueList.list()
	checks_box(parent, def.needs)
	values = some


func _deeper_rows(parent: Control, _title: String) -> void:
	var deeper := PackedStringArray()
	if def.powers:
		deeper.append("%d power%s" % [def.powers.size(), "" if def.powers.size() == 1 else "s"])
	if def.moves:
		deeper.append("%d move%s" % [def.moves.size(), "" if def.moves.size() == 1 else "s"])
	if def.levels:
		deeper.append("%d level%s" % [def.levels.size(), "" if def.levels.size() == 1 else "s"])
	if deeper:
		label(parent, "It also has %s; see the tabs on the right." % ", ".join(deeper), "dim")
	button(flow(parent), "Keep as a start...", func() -> void: ask_name(def.name, "\"New other item...\" can then begin like this one." if not def.is_weapon() else "The New weapon page then makes weapons like this one.", func(title: String, about: String) -> void:
		if def.is_weapon():
			write_kind(def, title, about)
		else:
			other_maker.write_item(def, title, about)), "For more items like this")


func _hand_rows(parent: Control, title: String) -> void:
	if not def.is_weapon() and def.held == null:
		return
	label(parent, title, "title")
	var hand := HBoxContainer.new()
	parent.add_child(hand)
	hand.add_child(picture_slot("held", 72.0))
	label(hand, "The weapon standing upright, three times as tall as wide. Empty: the usual sword.", "dim").size_flags_horizontal = Control.SIZE_EXPAND_FILL


## A weapon as a kind of the New weapon page.
func keep_kind(item: GearItem) -> void:
	ask_name(item.name, "The New weapon page then makes weapons with its moves and its look.", func(title: String, about: String) -> void: write_kind(item, title, about))


func write_kind(item: GearItem, title: String, about := "") -> String:
	var like := Recipes.guess_kind(item)
	var look := Drawer.whole(Drawer.read(item.icon.resource_path) if item.icon and Drawer.read(item.icon.resource_path) else Recipes.face_of(like))
	var moves := []
	var shot := ""
	for one in Recipes.moves_of(item):
		var settings := Lists.settings_of(one)
		if one.shot_picture:
			shot = one.shot_picture.resource_path
		# The maker chooses these for each weapon.
		for key: String in ["effect", "effect_chance", "damage_kind", "shot_picture"]:
			settings.erase(key)
		moves.append(settings)
	var hold := ""
	if item.charged:
		var settings := Lists.settings_of(item.charged)
		for key: String in ["effect", "effect_chance", "damage_kind", "shot_picture"]:
			settings.erase(key)
		hold = write_record(Lists.HOLDS, item.charged.name if not MadeLists.has(Lists.HOLDS, item.charged.name) else "%s (%s)" % [item.charged.name, title], {"move": settings})
	return write_record(Lists.KINDS, title, {"family": look["family"], "heads": [look["head"]], "long_from": look["long"], "long_to": look["long"],
		"wide_from": snappedf(look["wide"] * 0.9, 0.01), "wide_to": snappedf(look["wide"] * 1.1, 0.01), "moves": moves if moves else [{"name": "Swing"}], "last": {}, "strikes": maxi(moves.size(), 1),
		"hold": hold, "feel": 0.0, "reach": 1.0, "shot": shot, "magic": Recipes.of(like, "magic"), "nouns": [title]}, about)


## Short enough for the narrow column: value, + × =, number.
func _change_row(parent: Control, changes: Array[ValueChange], at: int) -> void:
	var change := changes[at]
	if _kind(change.value) != "number":
		super(parent, changes, at)
		return
	var flow := _row(parent, changes, at)
	var what := value_picker(change, true)
	what.custom_minimum_size.x = 100 * unit
	what.fit_to_longest_item = false
	flow.add_child(what)
	flow.add_child(action_picker(change.action, func(to: String) -> void:
		remember()
		change.action = to
		if change.how() in ["multiply", "divide"] and change.amount == 0.0:
			change.amount = 1.0
		changed(true)))
	flow.add_child(number(change, "amount", -1000000, 1000000, 0.01 if change.how() in ["multiply", "divide"] else _step_of(change.value)))


func set_sort(sort: String) -> void:
	remember()
	put_sort(def, sort)
	changed(true)


# --- Trying it on -------------------------------------------------------------


func _build_try() -> void:
	var page := VBoxContainer.new()
	page.name = "Try on"
	_tabs.add_child(page)
	var box := scroll_box(page)
	label(box, "The player already wears", "title")
	_outfit_row = HFlowContainer.new()
	box.add_child(_outfit_row)
	_not_worn = label(box, "")
	_worn_part = VBoxContainer.new()
	box.add_child(_worn_part)
	var middle := HFlowContainer.new()
	middle.add_theme_constant_override("h_separation", roundi(8 * unit))
	_worn_part.add_child(middle)
	_swing = MoveView.new()
	_swing.unit = unit
	_swing.custom_minimum_size = Vector2(200, 170) * unit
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
	_extra = VBoxContainer.new()
	_extra.add_theme_constant_override("separation", 0)
	_worn_part.add_child(_extra)
	var row := HFlowContainer.new()
	_worn_part.add_child(row)
	row.add_child(caption("Against one of each, for"))
	var players := Meter.Trial.alone()
	row.add_child(options(players.map(func(key: String) -> String: return MadeLists.title(EnemyLists.PLAYERS, key)), players.find(skill), func(at: int) -> void:
		skill = players[at]
		_show_fights()))
	button(row, "▶ In the game with this", try_in_game, "Starts the game with everything above in the bag and worn")
	_fights = GridContainer.new()
	_fights.columns = 5
	_fights.add_theme_constant_override("h_separation", roundi(10 * unit))
	sideways(_worn_part).add_child(_fights)
	_fights_note = label(_worn_part, "Hits to fall: how many the player takes, by its strongest attack. Health lost: how much a player who plays on their own loses, the average of %d fights in an empty room." % Meter.Trial.rule("quick"), "dim")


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
		var shut := ItemLists.shut_by(def.slot)
		result.assign(result.filter(func(item: GearItem) -> bool: return item.slot not in shut or item.slot == def.slot))
		var there := result.filter(func(item: GearItem) -> bool: return item.slot == def.slot)
		if there.size() >= int(slots().get(def.slot, 1)) and there:
			result.erase(there[0])
	result.append(def)
	return result


func _show_try() -> void:
	fill_outfit(_outfit_row, _items, _show_try)
	_worn_part.visible = def != null and def.is_for_a_while()
	_not_worn.visible = not _worn_part.visible
	if def == null:
		_not_worn.text = ""
		return
	if _not_worn.visible:
		_not_worn.text = "It is only carried. Conditions and chests can ask for it: \"Items the player has\"." if def.use == GearItem.Use.CARRIED else "It works at once%s. %s" % ["" if def.stays() else " and is gone", used_text()]
		return
	var before := GearRules.numbers(plain_numbers, items_without())
	var after := GearRules.numbers(plain_numbers, items_with())
	_swing.without = before
	_swing.with = after
	_swing.foe = somebody()
	_swing.start()
	_show_numbers(before, after)
	_show_fights()


func numbers_with_item() -> Dictionary:
	return GearRules.numbers(plain_numbers, items_with())


## An enemy that stands there to be hit.
## Rather one that this kind of damage really hurts; "" is the usual damage.
func somebody(damage: String = def.damage_kind if def else "") -> EnemyDef:
	for foe: EnemyDef in _enemies.values():
		if foe.takes_of(damage) >= 1.0:
			return foe
	return _enemies.values()[0] if _enemies else null


## "+4 Health: two hearts of three."
func used_text() -> String:
	var parts := PackedStringArray()
	for change: ValueChange in def.changes:
		if change == null:
			continue
		var text := ValueList.change_text(change, ValueList.list())
		if change.value == "health" and change.how() == "add":
			text += " (%d%% of a full bar)" % roundi(change.amount / maxf(float(plain_numbers.get("max_health", 1)), 1.0) * 100.0)
		parts.append(text)
	for power: FightPower in def.powers:
		if power:
			parts.append(power.what("the player"))
	return ", ".join(parts)


func _show_numbers(before: Dictionary, after: Dictionary) -> void:
	var gone := items_without().filter(func(item: GearItem) -> bool: return not items_with().has(item))
	_numbers_title.text = "%s instead of %s" % [def.name, gone[0].name] if gone else "With %s" % def.name
	clear(_numbers_grid)
	var round_before := GearRules.round_of(before)
	var round_after := GearRules.round_of(after)
	_number_row("Damage of a hit", round_before["damage"] / round_before["hits"], round_after["damage"] / round_after["hits"])
	_number_row("Damage per second", round_before["per_second"], round_after["per_second"])
	for key: String in after:
		if key == "kit":
			continue
		if after[key] is int or after[key] is float:
			var side := GearRules.better(key, before[key], after[key])
			if side:
				_number_row(value_title(key), before[key], after[key], side)
		elif after[key] != before[key]:
			_cell(_numbers_grid, value_title(key))
			_cell(_numbers_grid, _any(before[key]))
			_cell(_numbers_grid, _any(after[key]))


	_show_extra(before["kit"], after["kit"])


## What numbers do not tell: moves, powers, protection, bonuses of sets.
func _show_extra(before: GearKit, after: GearKit) -> void:
	clear(_extra)
	var words := PackedStringArray()
	if def.moves:
		words.append("%d moves: %s" % [def.moves.size(), ", ".join(def.moves.map(func(one: WeaponMove) -> String: return one.name))])
	if def.charged:
		words.append("Holding the button: %s" % def.charged.name)
	if after.damage_kind != before.damage_kind:
		words.append("%s damage" % BattleLists.damage_name(after.damage_kind if after.damage_kind else BattleLists.PLAIN))
	for power in after.powers:
		if not before.powers.has(power):
			words.append(power.words("you"))
	for power in before.powers:
		if not after.powers.has(power):
			words.append("No longer: " + power.words("you"))
	for kind: String in after.resists:
		if not is_equal_approx(after.resists[kind], before.resists.get(kind, 0.0)):
			words.append("%d%% less %s damage" % [roundi(after.resists[kind] * 100.0), BattleLists.damage_name(kind)])
	for effect in after.immune:
		if not before.immune.has(effect):
			words.append("Never %s" % (EffectDef.read(effect).name if EffectDef.read(effect) else effect))
	var whole := ItemSet.read(def.set_key)
	if whole:
		var there := items_with().filter(func(one: GearItem) -> bool: return one.set_key == def.set_key).size()
		words.append("Set \"%s\": %d of %d worn" % [whole.name, there, whole.pieces().size()])
	for one in words:
		label(_extra, "• " + one)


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
	for title: String in ["", "Hits to kill", "Seconds", "Hits to fall", "Health lost"]:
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
		_pair(_seconds_to_kill(foe, before), _seconds_to_kill(foe, after), true, 0.06)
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


## Weak spots of the enemy count, powers do not.
static func _hits_to_kill(foe: EnemyDef, with: Dictionary) -> float:
	var one := GearRules.round_of(with)
	var damage: float = one["damage"] / one["hits"] * foe.takes_of(with["kit"].damage_kind)
	return ceilf(foe.health / damage - 0.001) if damage > 0.0 else INF


static func _seconds_to_kill(foe: EnemyDef, with: Dictionary) -> float:
	var damage: float = GearRules.round_of(with)["per_second"] * foe.takes_of(with["kit"].damage_kind)
	return snappedf(foe.health / damage, 0.1) if damage > 0.0 else INF


## By its strongest attack.
static func _hits_to_fall(foe: EnemyDef, with: Dictionary) -> float:
	var kit: GearKit = with["kit"]
	var after := func(damage: int, kind: String) -> int:
		return GearRules.after_armor(roundi(damage * (1.0 - kit.resists.get(kind if kind else BattleLists.PLAIN, 0.0))), with.get("armor", 0))
	var most: int = after.call(foe.touch_damage, foe.touch_kind)
	for attack: EnemyAttack in foe.attacks:
		if attack:
			most = maxi(most, after.call(attack.damage, attack.damage_kind))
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


# --- Playing with it ----------------------------------------------------------


func _build_play() -> void:
	_play = TryPage.new()
	_play.name = "Fight"
	_tabs.add_child(_play)
	_play.build(self, unit)
	_play.restart_wanted.connect(_restart)
	_play.game_wanted.connect(try_in_game)


func _restart() -> void:
	if not _play.is_visible_in_tree() or def == null or _enemies.is_empty():
		return
	if not _enemies.has(_rival):
		_rival = _enemies.keys()[0]
	if is_instance_valid(_play_against):
		_play_against.free()
	var things: Array[Dictionary] = []
	for key in _enemies:
		things.append({"key": key, "title": _enemies[key].name, "group": "", "icon": _enemies[key].picture})
	_play_against = picker(things, _rival, func(key: String) -> void:
		_rival = key
		_restart.call_deferred())
	_play.against.add_child(_play_against)
	_play.start(_enemies[_rival], numbers_with_item() if def.is_for_a_while() else GearRules.numbers(plain_numbers, items_without()))


# --- Powers, protection, set --------------------------------------------------


func _build_powers() -> void:
	clear(_powers)
	if def == null:
		return
	if def.use == GearItem.Use.CARRIED:
		label(_powers, "It is only carried; it cannot do anything.", "dim")
		return
	label(_powers, "What happens", "title")
	var whens := BattleLists.offered(BattleLists.MOMENTS, "items")
	if def.use == GearItem.Use.USED_UP:
		whens = [FightPower.When.USED] + (whens if def.seconds > 0.0 else [])
	powers_box(_powers, def.powers, whens, false)
	copy_menu(_powers, "powers")
	if def.use == GearItem.Use.USED_UP:
		return
	label(_powers, "Less damage of a kind", "title")
	shares_box(_powers, def, "resists", 0.0, 1.0)
	label(_powers, "Whoever wears it is never", "title")
	immune_box(_powers, def)
	label(_powers, "Set", "title")
	var things: Array[Dictionary] = [{"key": "", "title": "No set", "group": ""}]
	var sets := ItemSet.all()
	for key in sets:
		things.append({"key": key, "title": sets[key].name, "group": "", "icon": dot(sets[key].color)})
	var row := flow(_powers)
	var made := picker(things, def.set_key, func(to: String) -> void:
		remember()
		def.set_key = to
		changed(true))
	made.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(made)
	if sets.has(def.set_key):
		for step: SetStep in sets[def.set_key].steps:
			if step:
				label(_powers, "%d pieces: %s" % [step.pieces, ", ".join(step_words(step))], "dim")
	else:
		label(row, "Sets are made in the Sets tab.", "dim").size_flags_horizontal = Control.SIZE_EXPAND_FILL


## "Copy from...": the powers, levels or rolls of another item. Powers and rolls are added, levels take the place
## of the old ones.
func copy_menu(parent: Control, key: String) -> void:
	var others := _items.values().filter(func(item: GearItem) -> bool: return item != def and item.use == def.use and not (item.get(key) as Array).is_empty())
	if others.is_empty():
		return
	var made := MenuButton.new()
	made.text = "Copy from..."
	made.flat = false
	made.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	made.tooltip_text = {"powers": "Adds the powers of another item", "levels": "Takes the levels of another item in place of these", "rolls": "Adds the properties of another item"}[key]
	var menu := made.get_popup()
	menu.add_theme_constant_override("icon_max_width", roundi(18 * unit))
	for item: GearItem in others:
		if item.icon:
			menu.add_icon_item(item.icon, "%s (%d)" % [item.name, item.get(key).size()])
		else:
			menu.add_item("%s (%d)" % [item.name, item.get(key).size()])
	menu.index_pressed.connect(func(at: int) -> void: copy_from(others[at], key))
	parent.add_child(made)


func copy_from(other: GearItem, key: String) -> void:
	remember()
	var copy := other.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL) as GearItem
	var mine: Array = def.get(key)
	if key == "levels":
		mine.clear()
	mine.append_array(copy.get(key))
	if key == "rolls":
		def.rolls_from = maxi(def.rolls_from, 1)
		def.rolls_to = maxi(def.rolls_to, copy.rolls_to)
	changed(true)


static func step_words(step: SetStep) -> PackedStringArray:
	var words := PackedStringArray()
	var known := ValueList.list()
	for change in step.changes:
		if change:
			words.append(ValueList.change_text(change, known))
	for power: FightPower in step.powers:
		if power:
			words.append(power.words("you"))
	return words


# --- All items ----------------------------------------------------------------


func _build_table() -> void:
	var page := VBoxContainer.new()
	page.name = "All items"
	_tabs.add_child(page)
	var ways := HBoxContainer.new()
	page.add_child(ways)
	var group := ButtonGroup.new()
	for way: String in ["Table", "Map of weapons"]:
		var made := button(ways, way, func() -> void:
			_table_page.visible = way == "Table"
			_map_page.visible = not _table_page.visible
			_fill_table()
			fill_map())
		made.toggle_mode = true
		made.button_group = group
		made.button_pressed = way == "Table"
	_build_map(page)
	_table_page = VBoxContainer.new()
	_table_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_table_page)
	page = _table_page
	var row := HBoxContainer.new()
	page.add_child(row)
	row.add_child(caption("Show"))
	_filter = OptionButton.new()
	_filter.item_selected.connect(func(at: int) -> void:
		shown = _filter.get_item_metadata(at)
		_fill_table())
	row.add_child(_filter)
	label(page, "Click a cell twice to change it: +2, x1.5 or =3; empty removes it. Click a title to sort.", "dim")
	_shown_table = Tree.new()
	_shown_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shown_table.hide_root = true
	_shown_table.column_titles_visible = true
	_shown_table.select_mode = Tree.SELECT_SINGLE
	_shown_table.add_theme_constant_override("icon_max_width", roundi(20 * unit))
	_shown_table.item_edited.connect(_on_cell_edited)
	_shown_table.item_selected.connect(_on_cell_selected)
	_shown_table.column_title_clicked.connect(func(column: int, _button: int) -> void:
		_sort_down = not _sort_down if column == _sort else false
		_sort = column
		_fill_table())
	page.add_child(_shown_table)


func _build_map(page: Control) -> void:
	_map_page = VBoxContainer.new()
	_map_page.visible = false
	_map_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_map_page)
	var row := flow(_map_page)
	row.add_child(caption("Damage per second against"))
	row.add_child(options(["price", "reach", "seconds for a strike", "damage of a hit"], 0, func(at: int) -> void:
		map.across = WeaponMap.ACROSS.keys()[at]
		map.queue_redraw()))
	label(_map_page, "Drag a weapon up or down to make it stronger or weaker, sideways to change its price.", "dim")
	map = WeaponMap.new()
	map.unit = unit
	map.custom_minimum_size.y = 200 * unit
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_page.add_child(map)
	_map_words = label(_map_page, "", "dim")
	map.picked.connect(func(key: String) -> void:
		_take(key)
		map.chosen = key)
	map.move_started.connect(func() -> void:
		remember()
		_before_drag = def.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL))
	map.strength_changed.connect(func(to: float) -> void:
		# Always from how it was before the drag, so that nothing gets lost by rounding again and again.
		var made := _before_drag.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL) as GearItem
		Recipes.tune(made, to, plain_numbers)
		def.changes = made.changes
		def.moves = made.moves
		def.charged = made.charged
		_save_soon()
		_fill_map_point())
	map.price_changed.connect(func(to: int) -> void:
		def.price = to
		_save_soon()
		_fill_map_point())
	map.move_ended.connect(func() -> void: changed(true))


func _map_point(item: GearItem) -> Dictionary:
	var made := {"key": item.id(), "name": item.name, "icon": item.icon, "color": color_of(item), "far": Recipes.is_far(item), "price": item.price}
	made.merge(Recipes.facts(item, plain_numbers))
	return made


func _fill_map_point() -> void:
	map.point(def.id()).merge(_map_point(def), true)
	_map_words.text = map.words()
	map.queue_redraw()


func fill_map() -> void:
	if not _map_page.is_visible_in_tree():
		return
	map.points.clear()
	for item: GearItem in _items.values():
		if Recipes.is_weapon(item):
			map.points.append(_map_point(item))
	map.chosen = def.id() if def else ""
	_map_words.text = map.words()
	map.queue_redraw()


## Name, kind, rarity, price, one column per value, damage in a second.
func _fill_table() -> void:
	if not _shown_table.is_visible_in_tree():
		return
	var rows: Array[GearItem] = []
	for key in _items:
		if shown == "" or sort_of(_items[key]) == shown:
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
	_shown_table.clear()
	_shown_table.columns = titles.size()
	for i in titles.size():
		_shown_table.set_column_title(i, titles[i] + ((" ▼" if _sort_down else " ▲") if i == _sort else ""))
		_shown_table.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		_shown_table.set_column_expand(i, true)
		_shown_table.set_column_expand_ratio(i, 3 if i == 0 else 2)
		_shown_table.set_column_custom_minimum_width(i, roundi((120 if i == 0 else 76) * unit))
	var root := _shown_table.create_item()
	for item in rows:
		var row := _shown_table.create_item(root)
		row.set_metadata(0, item.id())
		row.set_text(0, item.name)
		row.set_icon(0, item.icon)
		row.set_custom_color(0, color_of(item))
		row.set_text(1, sort_title(sort_of(item)))
		row.set_cell_mode(2, TreeItem.CELL_MODE_RANGE)
		row.set_text(2, ",".join(PackedStringArray(rarity_names())))
		row.set_range(2, maxi(rarities().find(item.rarity), 0))
		row.set_cell_mode(3, TreeItem.CELL_MODE_RANGE)
		row.set_range_config(3, 0, 100000, 1)
		row.set_range(3, item.price)
		for i in _columns.size():
			row.set_text(4 + i, cell_text(_change_of(item, _columns[i])))
		var last := titles.size() - 1
		if item.use == GearItem.Use.WORN:
			var numbers := GearRules.numbers(plain_numbers, [item])
			row.set_text(last, _short(snappedf(GearRules.round_of(numbers)["per_second"], 0.1)))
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
			return sort_title(sort_of(item))
		2:
			return rarities().find(item.rarity)
		3:
			return item.price
	if column - 4 < _columns.size():
		var change := _change_of(item, _columns[column - 4])
		return change.amount if change else -INF
	var numbers := GearRules.numbers(plain_numbers, [item])
	return GearRules.round_of(numbers)["per_second"]


static func _change_of(item: GearItem, key: String) -> ValueChange:
	for change in item.changes:
		if change and change.value == key:
			return change
	return null


## "+2", "x1.5", "=3", "" for none
static func cell_text(change: ValueChange) -> String:
	if change == null:
		return ""
	match change.how():
		"multiply":
			return "x" + ValueList.short(change.amount)
		"set":
			return "=" + ValueList.short(change.amount)
		"take":
			return "-" + ValueList.short(change.amount)
		"divide", "raise", "lower", "chance":
			return "%s %s" % [MadeLists.title(ValueLists.ACTIONS, change.action), ValueList.short(change.amount)]
	return ("+" if change.amount >= 0.0 else "-") + ValueList.short(absf(change.amount))


## Clicking a row selects its item without building the table anew.
func _on_cell_selected() -> void:
	var row := _shown_table.get_selected()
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
	clear(_shown_problems)
	for problem in problems():
		label(_shown_problems, "⚠ " + problem, "warning")
	_found.text = "Found: " + ", ".join(_places[key]) if _places.has(key) else ""


func _on_cell_edited() -> void:
	var row := _shown_table.get_edited()
	var column := _shown_table.get_edited_column()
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
	var action := "add"
	if text.begins_with("x"):
		action = "multiply"
	elif text.begins_with("="):
		action = "set"
	var amount := text.trim_prefix("x").trim_prefix("=").strip_edges()
	if not amount.is_valid_float():
		return
	if change == null:
		change = ValueChange.new()
		change.value = key
		item.changes.append(change)
	change.action = how_key(ValueLists.ACTIONS, action)
	change.amount = amount.to_float()
