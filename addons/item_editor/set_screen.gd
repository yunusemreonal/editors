@tool
extends "res://addons/battle_rows/battle_screen.gd"
## The "Sets" tab: items that belong together. On the left what each number of pieces gives, on the right
## which items belong to it and what the player is like with one, two, three... of them.
## Every set is one file in res://sets/; that an item belongs to it is written in the item.

const Meter = preload("res://mechanics/enemies/fight_meter.gd")

const ItemSource = preload("item_source.gd")

var _shown_list: VBoxContainer
var _shown_form: VBoxContainer
var _typed_name: LineEdit
var _pieces: HFlowContainer
var _shown_table: GridContainer
var _shown_problems: VBoxContainer
var _items: Dictionary[String, GearItem] = {}
var _enemies: Dictionary[String, EnemyDef] = {}
var _meter := Meter.new()


func source() -> DefinitionSource:
	return ItemSource.new()


func definitions_tab() -> String:
	return "ItemSet"


func folder() -> String:
	return ItemSet.FOLDER


func is_mine(file: Resource) -> bool:
	return file is ItemSet


func make_new(title: String) -> Resource:
	var made := ItemSet.new()
	made.name = title
	made.steps.append(SetStep.new())
	return made


func _build(into: Control) -> void:
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", roundi(10 * unit))
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 380 * unit
	split.add_child(left)
	var row := HBoxContainer.new()
	left.add_child(row)
	_typed_name = LineEdit.new()
	_typed_name.placeholder_text = "New set"
	_typed_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_typed_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	row.add_child(_typed_name)
	button(row, "Add", _create_typed)
	var halves := VSplitContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(halves)
	_shown_list = scroll_box(halves)
	_shown_list.add_theme_constant_override("separation", roundi(2 * unit))
	_shown_form = scroll_box(halves)
	_shown_list.get_parent().size_flags_stretch_ratio = 0.3
	var right := scroll_box(split)
	label(right, "Its pieces", "title")
	_pieces = flow(right)
	label(right, "The player with so many of them", "title")
	_shown_table = GridContainer.new()
	_shown_table.add_theme_constant_override("h_separation", roundi(18 * unit))
	sideways(right).add_child(_shown_table)
	label(right, "The cheapest pieces are put on first. Health lost: by an average player who fights one of each enemy.", "dim")
	_shown_problems = VBoxContainer.new()
	_shown_problems.add_theme_constant_override("separation", 0)
	right.add_child(_shown_problems)


func _create_typed() -> void:
	var title := _typed_name.text.strip_edges()
	if title:
		_typed_name.text = ""
		create(title)


func refresh() -> void:
	if not is_visible_in_tree():
		return
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	_meter.forget()
	read_plain()
	_items = GearItem.everything()
	_enemies = EnemyDef.all()
	if def == null and not keys().is_empty():
		def = read(keys()[0])
	read_values()
	_fill_list()
	_build_form()
	_show()


## Only what something worn can change.
func read_values() -> void:
	super()
	values = values.filter(func(value: Dictionary) -> bool: return value["group"] == "Values" and not ItemLists.is_spent(value["key"]) and ItemLists.is_offered(value["key"]))


func _on_changed(rebuild: bool) -> void:
	_fill_list()
	if rebuild:
		_build_form.call_deferred()
	_show()


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _meter.is_busy() and _meter.work(8):
		_fill_table()


func _fill_list() -> void:
	clear(_shown_list)
	for key in keys():
		var one: ItemSet = read(key)
		var item := button(_shown_list, one.name, select.bind(key))
		item.icon = dot(one.color)
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.toggle_mode = true
		item.button_pressed = one == def
		plain_icon(item)


func _build_form() -> void:
	clear(_shown_form)
	if def == null:
		label(_shown_form, "Add your first set above.")
		return
	head_row(_shown_form)
	var row := HBoxContainer.new()
	_shown_form.add_child(row)
	row.add_child(line(def, "name", "Name"))
	var color := ColorPickerButton.new()
	color.color = def.color
	color.custom_minimum_size.x = 60 * unit
	color.edit_alpha = false
	color.pressed.connect(remember)
	color.color_changed.connect(func(to: Color) -> void:
		def.color = to
		changed())
	row.add_child(color)
	form(_shown_form, def, {"steps": ["Bonuses", _steps_rows]})


func _steps_rows(parent: Control, _title: String) -> void:
	for step: SetStep in def.steps:
		if step == null:
			continue
		var box := card(parent)
		var row := HBoxContainer.new()
		box.add_child(row)
		row.add_child(number(step, "pieces", 1, 20, 1, "With", "of them or more"))
		var room := Control.new()
		room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(room)
		button(row, "×", func() -> void:
			remember()
			def.steps.erase(step)
			changed(true), "Remove")
		changes_box(box, step.changes, "+ Change")
		powers_box(box, step.powers, BattleLists.offered(BattleLists.MOMENTS, "items"), false)
	button(parent, "+ Bonus", func() -> void:
		remember()
		var made := SetStep.new()
		if def.steps:
			made.pieces = def.steps.back().pieces + 1
		def.steps.append(made)
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _show() -> void:
	clear(_shown_problems)
	fresh_power_words(_shown_form, false)
	_fill_pieces()
	_fill_table()
	if def:
		for problem in problems():
			label(_shown_problems, "⚠ " + problem, "warning")


## The items that belong to it, the cheapest first.
func pieces() -> Array[GearItem]:
	var result: Array[GearItem] = []
	for key in _items:
		if _items[key].set_key == def.id():
			result.append(_items[key])
	result.sort_custom(func(a: GearItem, b: GearItem) -> bool: return a.price < b.price if a.price != b.price else a.name < b.name)
	return result


## One button for everything that can be worn; pressed: it belongs to the set.
func _fill_pieces() -> void:
	clear(_pieces)
	if def == null:
		return
	for slot: String in slots():
		for key in _items:
			var item := _items[key]
			if item.use != GearItem.Use.WORN or item.slot != slot:
				continue
			var made := Button.new()
			made.icon = item.icon
			made.text = item.name
			made.add_theme_constant_override("icon_max_width", roundi(20 * unit))
			plain_icon(made)
			made.toggle_mode = true
			made.button_pressed = item.set_key == def.id()
			made.tooltip_text = item.kind_name()
			if item.set_key and item.set_key != def.id():
				made.modulate.a = 0.55
				made.tooltip_text = "Belongs to %s" % (ItemSet.read(item.set_key).name if ItemSet.read(item.set_key) else item.set_key)
			made.toggled.connect(func(on: bool) -> void:
				item.set_key = def.id() if on else ""
				save(item)
				_show.call_deferred())
			_pieces.add_child(made)


func _fill_table() -> void:
	clear(_shown_table)
	if def == null:
		return
	var all := pieces()
	_shown_table.columns = all.size() + 2
	var with: Array[Dictionary] = []
	for count in all.size() + 1:
		with.append(GearRules.numbers(plain_numbers, all.slice(0, count)))
	_table_row("", range(all.size() + 1).map(func(count: int) -> String: return "None" if count == 0 else "+ " + all[count - 1].name))
	_table_row("Damage per second", with.map(func(one: Dictionary) -> String: return ValueList.short(snappedf(GearRules.round_of(one)["per_second"], 0.1))))
	for key: String in plain_numbers:
		if (plain_numbers[key] is int or plain_numbers[key] is float) and with.any(func(one: Dictionary) -> bool: return not is_equal_approx(one[key], plain_numbers[key])):
			_table_row(ValueList.find(key, values).get("title", key.capitalize()), with.map(func(one: Dictionary) -> String: return ValueList.short(snappedf(one[key], 0.01))))
	_table_row("Powers", with.map(func(one: Dictionary) -> String: return str(one["kit"].powers.size())))
	if _enemies:
		_table_row("Health lost", with.map(func(one: Dictionary) -> String:
			var sum := 0.0
			for key in _enemies:
				var waves: Array[Array] = [[_enemies[key]]]
				var lost := _meter.lost(waves, Meter.Trial.judge(), one)
				if lost < 0.0:
					sum = -INF
				sum += lost
			return "..." if sum < 0.0 else ValueList.short(snappedf(sum, 0.1))))


func _table_row(title: String, texts: Array) -> void:
	_shown_table.add_child(caption(title))
	var before := ""
	for text: String in texts:
		var made := caption(text)
		if title == "":
			made.modulate = Color(1, 1, 1, 0.65)
		elif text != before and before:
			made.add_theme_color_override("font_color", Color("#8fd07a") if title != "Health lost" else TITLE_COLOR)
		before = text
		_shown_table.add_child(made)


func problems() -> PackedStringArray:
	var result := PackedStringArray()
	var all := pieces()
	if all.is_empty():
		result.append("Nothing belongs to it yet; click the items on the right.")
	# As many as can really be worn at once.
	var most := 0
	for slot: String in slots():
		most += mini(all.filter(func(item: GearItem) -> bool: return item.slot == slot).size(), int(slots()[slot]))
	for step: SetStep in def.steps:
		if step == null:
			continue
		if all and step.pieces > most and ItemLists.warns("set_size"):
			result.append("Nobody can wear %d of them at once; at most %d." % [step.pieces, most])
		if step.changes.is_empty() and step.powers.is_empty():
			result.append("The bonus for %d pieces gives nothing." % step.pieces)
		for change in step.changes:
			if change and ValueList.find(change.value, values).is_empty():
				result.append("The bonus for %d pieces changes nothing yet; choose what." % step.pieces)
		for power: FightPower in step.powers:
			if power:
				result.append_array(power.problems(false))
	return result


func _delete_note(_key: String) -> String:
	var all := pieces()
	return "These items belong to it: %s." % ", ".join(all.map(func(item: GearItem) -> String: return item.name)) if all else ""


## The items do not belong to something that is gone.
func delete_selected() -> void:
	for item in pieces():
		item.set_key = ""
		save(item)
	super()
