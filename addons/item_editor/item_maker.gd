@tool
extends VBoxContainer
## "New other item": armor, rings, potions, bombs, food... Choose what it begins as, how rare and how strong it is and
## what else it does. On the right is what comes out, next to the others of its kind. Below are ideas made by chance.

signal closed

const Lists = preload("weapon_lists.gd")
const Others = preload("other_lists.gd")
const Recipes = preload("other_recipes.gd")
const Weapons = preload("weapon_recipes.gd")
const Found = preload("found_row.gd")
const Shapes = preload("res://addons/ui_kit/icon_shapes.gd")
const FOLDER := "res://art/items/"
const MADE: Array[String] = ["name", "use", "kind", "slot", "rarity", "changes", "seconds", "powers", "resists", "immune", "price", "text", "levels", "rolls", "rolls_from", "rolls_to", "recipe"]

## The Items screen.
var screen: Control
var wish := {}
## The item that is changed; null: a new one is made.
var into: GearItem
var found := Found.new()

var _title: Label
var _make: Button
var _next: Button
var _choices: VBoxContainer
var _name: LineEdit
var _picture: TextureRect
var _small: TextureRect
var _facts: Label
var _does: VBoxContainer
var _others: VBoxContainer
var _ideas: HFlowContainer
var _price: SpinBox
var _fit: Button
var _strength: SpinBox
var _faces := {}
var _is_busy := false
var _is_named := false
var _look_before := {}
## All shapes, or only those for items?
var _all_shapes := false


func build(owner_screen: Control) -> void:
	screen = owner_screen
	var unit: float = screen.unit
	var top: HFlowContainer = screen.flow(self)
	screen.button(top, "◀ Back", func() -> void: closed.emit())
	_title = screen.caption("")
	_title.add_theme_color_override("font_color", screen.TITLE_COLOR)
	top.add_child(_title)
	screen.button(top, "Surprise me", surprise, "Everything by chance, but all of it fits together")
	_make = screen.button(top, "", make_it.bind(false))
	_next = screen.button(top, "Make it, then another", make_it.bind(true), "Writes this one and stays here for the next")
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", roundi(10 * unit))
	add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 330 * unit
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left)
	_choices = screen.scroll_box(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 320 * unit
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var row := HBoxContainer.new()
	right.add_child(row)
	_name = LineEdit.new()
	_name.placeholder_text = "Name"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_changed.connect(func(text: String) -> void:
		wish["name"] = text
		_is_named = text != "")
	row.add_child(_name)
	screen.button(row, "Other name", rename)
	var head := HBoxContainer.new()
	right.add_child(head)
	_picture = _picture_box(head, 96)
	_small = _picture_box(head, 28)
	_small.tooltip_text = "As small as in the bag"
	_facts = screen.label(head, "")
	_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var below: VBoxContainer = screen.scroll_box(right)
	_does = VBoxContainer.new()
	below.add_child(_does)
	_others = VBoxContainer.new()
	below.add_child(_others)
	row = HBoxContainer.new()
	below.add_child(row)
	screen.label(row, "Ideas", "title").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen.button(row, "Other ideas", new_ideas)
	_ideas = screen.flow(below)


func _picture_box(parent: Control, side: float) -> TextureRect:
	var made := TextureRect.new()
	made.custom_minimum_size = Vector2.ONE * side * screen.unit
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	parent.add_child(made)
	return made


func names() -> Array:
	return screen._items.values().map(func(item: GearItem) -> String: return item.name)


# --- Opening ------------------------------------------------------------------


## item: one that was made here before, to change it; null: a new one.
func open(item: GearItem = null) -> void:
	into = item
	found.place = ""
	_is_named = item != null
	if item:
		wish = Recipes.known(item.recipe)
		wish["name"] = item.name
		wish["rarity"] = item.rarity
		if item.price != Recipes.usual_price(wish):
			wish["price"] = item.price
		_look_before = Shapes.read(item.icon.resource_path) if item.icon else {}
		wish["look"] = _look_before.duplicate() if _look_before else Recipes.look_for(wish["start"], wish["damage"], wish["rarity"])
	elif wish.is_empty() or wish.has("into"):
		wish = Recipes.start()
		take_start(wish["start"])
	_title.text = "Change %s" % item.name if item else "New item"
	_make.text = "Write it into %s" % item.name if item else "Make it"
	_make.tooltip_text = "What it does, its numbers and its picture are made anew. Undo brings the old ones back." if item else "Writes the item and its picture"
	_next.visible = item == null
	show_all()
	if _ideas.get_child_count() == 0:
		new_ideas()


## A list was changed while this page is open.
func show_again() -> void:
	_faces.clear()
	wish = Recipes.known(wish)
	if wish["look"].is_empty():
		wish["look"] = Recipes.look_for(wish["start"], wish["damage"], wish["rarity"])
	show_all()


func show_all() -> void:
	_build_choices()
	_show_result()


func take_start(start: String) -> void:
	wish["start"] = start
	wish["strength"] = Recipes.usual_strength(wish["rarity"])
	wish["price"] = 0
	if not Recipes.is_worn(start):
		wish["levels"] = ""
		wish["rolls"] = []
		wish["extras"] = []
	if Recipes.of(start, "protects") > 0.0 and wish["damage"] == "":
		var some: Array = screen.damage_kinds().keys().filter(func(one: String) -> bool: return one != BattleLists.PLAIN)
		wish["damage"] = some[0] if some else ""
	wish["look"] = Recipes.look_for(start, wish["damage"], wish["rarity"])
	_new_name()


func take(other: Dictionary) -> void:
	wish = other.duplicate(true)
	_is_named = false
	show_all()


func surprise() -> void:
	take(Recipes.surprise(names()))


func _new_name() -> void:
	if not _is_named:
		wish["name"] = Recipes.name_for(wish, names())


func rename() -> void:
	_is_named = false
	_new_name()
	_name.text = wish["name"]


func new_ideas() -> void:
	screen.clear(_ideas)
	var taken := names()
	for i in roundi(Lists.rule("ideas")):
		var idea := Recipes.surprise(taken)
		taken.append(idea["name"])
		var made: Button = screen.button(_ideas, "", take.bind(idea))
		made.icon = _face(idea["start"], idea["look"])
		made.expand_icon = true
		made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		made.custom_minimum_size = Vector2(50, 50) * screen.unit
		made.tooltip_text = "%s\n%s\n%s" % [idea["name"], MadeLists.title(ItemLists.RARITIES, idea["rarity"]), "\n".join(what_it_does(Recipes.make(idea, screen.put_sort)))]
		screen.plain_icon(made)


# --- Choices ------------------------------------------------------------------


func _change(key: String, to: Variant, rebuild := false) -> void:
	wish[key] = to
	if rebuild:
		show_all.call_deferred()
	else:
		_show_result()


func _face(start: String, look: Dictionary) -> Texture2D:
	return Shapes.picture(look, roundi(64 * screen.unit)) if look else MadeLists.picture(Others.STARTS, start)


func _build_choices() -> void:
	screen.clear(_choices)
	_build_starts()
	_build_strength()
	if Recipes.has_damage(wish["start"]):
		_build_damage()
	if Recipes.is_worn(wish["start"]):
		_build_extras()
	if wish["look"]:
		_build_look()
	if into == null:
		found.rows(screen, screen.section(_choices, "Where it is found"), func() -> void: _build_choices.call_deferred())


func _build_starts() -> void:
	var box: VBoxContainer = screen.section(_choices, "What it begins as")
	# Those of one place or kind stand together.
	for sort: String in screen.sorts():
		var mine := Recipes.starts().filter(func(key: String) -> bool: return Recipes.of(key, "sort") == sort)
		if mine.is_empty():
			continue
		var line := HBoxContainer.new()
		box.add_child(line)
		var title: Label = screen.caption(screen.sort_title(sort), 78)
		title.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		title.modulate = Color(1, 1, 1, 0.65)
		line.add_child(title)
		var row: HFlowContainer = screen.flow(line)
		for key: String in mine:
			if not _faces.has(key):
				_faces[key] = _face(key, Recipes.look_for(key, "", MadeLists.records(ItemLists.RARITIES).keys()[0]))
			var made: Button = screen.button(row, MadeLists.title(Others.STARTS, key), func() -> void:
				take_start(key)
				show_all.call_deferred(), "%s\nRight click: change it" % Recipes.of(key, "about"))
			made.icon = _faces[key]
			made.add_theme_constant_override("icon_max_width", roundi(22 * screen.unit))
			made.toggle_mode = true
			made.button_pressed = key == wish["start"]
			made.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
					screen.open_definitions(Others.STARTS["file"], key))
			screen.plain_icon(made)
	var row: HFlowContainer = screen.flow(box)
	screen.button(row, "+ Own start...", func() -> void: screen.ask_name(wish["name"], "It begins as the item that is shown now; everything about it is in the Definitions.", func(title: String, about: String) -> void: keep_start(title, about)))
	screen.button(row, "Change these...", func() -> void: screen.open_definitions(Others.STARTS["file"], wish["start"]))


## The item that is shown now becomes a start. Returns its key.
func keep_start(title: String, about := "") -> String:
	var made := Recipes.make(wish, screen.put_sort, _hit())
	var key := write_item(made, title, about, wish["look"])
	if key:
		wish["start"] = key
		wish["extras"] = []
		wish["strength"] = Recipes.usual_strength(wish["rarity"])
		show_all.call_deferred()
	return key


## Any item as a start. look: settings of its picture; {}: from the picture it has.
func write_item(item: GearItem, title: String, about := "", look := {}) -> String:
	if look.is_empty() and item.icon:
		look = Shapes.read(item.icon.resource_path)
	var values := Others.pack(item)
	for key: String in ["use", "kind", "slot", "rarity", "price", "icon", "recipe", "text", "name", "held", "set_key", "data"]:
		values.erase(key)
	var record := {"sort": screen.sort_of(item), "values": values, "price": item.price, "shape": look.get("shape", ""), "nouns": [title], "words": [], "made_of": false}
	if look:
		record.merge({"color": Color(str(look["color"])), "second": Color(str(look["second"]))})
	elif item.icon:
		record["icon"] = item.icon.resource_path
	return screen.write_record(Others.STARTS, title, record, about if about else item.text)


func _build_strength() -> void:
	var box: VBoxContainer = screen.section(_choices, "How strong")
	var row: HFlowContainer = screen.flow(box)
	var rarities: Array = screen.rarities()
	row.add_child(screen.options(screen.rarity_names(), maxi(rarities.find(wish["rarity"]), 0), func(at: int) -> void:
		wish["rarity"] = rarities[at]
		wish["strength"] = Recipes.usual_strength(wish["rarity"])
		if Recipes.of(wish["start"], "made_of"):
			wish["look"] = Recipes.look_for(wish["start"], wish["damage"], wish["rarity"])
		_new_name()
		show_all.call_deferred()))
	var slider := HSlider.new()
	slider.min_value = 0.25
	slider.max_value = 6.0
	slider.step = 0.05
	slider.value = wish["strength"]
	slider.scrollable = false
	slider.custom_minimum_size.x = 110 * screen.unit
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	_strength = screen.number_box(wish["strength"], 0.05, 100, 0.05, func(to: float) -> void:
		slider.set_value_no_signal(to)
		_change("strength", to))
	_strength.tooltip_text = "Compared with how it begins"
	slider.value_changed.connect(func(to: float) -> void:
		_strength.set_value_no_signal(to)
		_change("strength", to))
	row.add_child(_strength)
	row.add_child(screen.caption("× as it begins"))
	row = screen.flow(box)
	row.add_child(screen.caption("Price"))
	_price = screen.number_box(0, 0, 1000000, 1, func(to: float) -> void:
		_fit.show()
		_change("price", int(to)))
	row.add_child(_price)
	row.add_child(screen.caption("coins"))
	_fit = screen.button(row, "What fits", func() -> void:
		_fit.hide()
		_change("price", 0), "What this start costs, for this strength")
	_fit.visible = wish["price"] > 0


func _build_damage() -> void:
	var row: HFlowContainer = screen.flow(screen.section(_choices, "Kind of damage" if Recipes.of(wish["start"], "protects") == 0.0 else "Protects from"))
	for kind: String in screen.damage_kinds():
		var key := "" if kind == BattleLists.PLAIN else kind
		var made: Button = screen.button(row, BattleLists.damage_name(kind), func() -> void:
			wish["damage"] = key
			wish["look"] = Recipes.look_for(wish["start"], key, wish["rarity"]).merged({"color": wish["look"].get("color", "#ffffff"), "material": wish["look"].get("material", "")}, true) if wish["look"] else {}
			_new_name()
			show_all.call_deferred())
		made.icon = screen.dot(screen.damage_kinds()[kind])
		made.toggle_mode = true
		made.button_pressed = wish["damage"] == key
		screen.plain_icon(made)


func _toggle(row: Control, text: String, tip: String, list: String, key: String) -> void:
	var made := Button.new()
	made.text = text
	made.tooltip_text = tip
	made.toggle_mode = true
	made.button_pressed = key in wish[list]
	made.toggled.connect(func(on: bool) -> void:
		wish[list].erase(key)
		if on:
			wish[list].append(key)
		_show_result())
	row.add_child(made)


func _build_extras() -> void:
	var box: VBoxContainer = screen.section(_choices, "What else it does")
	var row: HFlowContainer = screen.flow(box)
	for one: String in MadeLists.records(Lists.EXTRAS):
		if Weapons.is_extra_known(one):
			_toggle(row, MadeLists.title(Lists.EXTRAS, one), MadeLists.value(Lists.EXTRAS, one, "tip"), "extras", one)
	screen.button(row, "Change these...", func() -> void: screen.open_definitions(Lists.EXTRAS["file"]))
	row = screen.flow(box)
	row.add_child(screen.caption("Can be improved"))
	var plan: OptionButton = screen.record_picker(Lists.LEVEL_PLANS, wish["levels"], func(key: String) -> void: _change("levels", key), "No")
	plan.size_flags_horizontal = Control.SIZE_FILL
	plan.custom_minimum_size.x = 210 * screen.unit
	row.add_child(plan)
	screen.label(box, "Each one that is found has one of these:", "dim")
	row = screen.flow(box)
	for one: String in MadeLists.records(Lists.ROLL_STARTS):
		if "others" in MadeLists.value(Lists.ROLL_STARTS, one, "for") or one in wish["rolls"]:
			_toggle(row, MadeLists.title(Lists.ROLL_STARTS, one), "", "rolls", one)


func _build_look() -> void:
	var box: VBoxContainer = screen.section(_choices, "How it looks")
	var row: HFlowContainer = screen.flow(box)
	for key: String in Shapes.keys():
		if not _all_shapes and MadeLists.value(Shapes.SHAPES, key, "group") != "Items" and key != wish["look"]["shape"]:
			continue
		var made: Button = screen.button(row, "", func() -> void: _look({"shape": key}), Shapes.title(key))
		made.icon = Shapes.picture(wish["look"].merged({"shape": key}, true), roundi(48 * screen.unit))
		made.expand_icon = true
		made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		made.custom_minimum_size = Vector2(38, 38) * screen.unit
		made.toggle_mode = true
		made.button_pressed = key == wish["look"]["shape"]
		screen.plain_icon(made)
	screen.button(row, "Fewer" if _all_shapes else "All shapes", func() -> void:
		_all_shapes = not _all_shapes
		_build_choices.call_deferred(), "Every shape of the Icon Maker. New ones can be added there from any SVG file.")
	row = screen.flow(box)
	row.add_child(screen.caption("Made of", 52))
	for one: String in MadeLists.records(Lists.MATERIALS):
		var made: Button = screen.button(row, "", func() -> void:
			_look(Recipes.paint_of(one))
			_new_name()
			_show_result(), MadeLists.title(Lists.MATERIALS, one))
		made.icon = screen.dot(MadeLists.value(Lists.MATERIALS, one, "color"))
		made.toggle_mode = true
		made.button_pressed = wish["look"].get("material", "") == one
		screen.plain_icon(made)
	row = screen.flow(box)
	row.add_child(screen.caption("Colors", 52))
	for one: Array in [["color", "Main"], ["second", "Second"], ["outline_color", "Outline"]]:
		var made := ColorPickerButton.new()
		made.color = Color(str(wish["look"][one[0]]))
		made.edit_alpha = false
		made.custom_minimum_size = Vector2(40, 24) * screen.unit
		made.color_changed.connect(func(to: Color) -> void:
			wish["look"][one[0]] = "#" + to.to_html(false)
			_show_result())
		made.popup_closed.connect(func() -> void: _build_choices.call_deferred())
		row.add_child(made)
		row.add_child(screen.caption(one[1]))


func _look(settings: Dictionary) -> void:
	wish["look"].merge(settings, true)
	show_all.call_deferred()


# --- How it comes out ---------------------------------------------------------


func _hit() -> float:
	return float(screen.plain_numbers.get("sword_damage", 1))


## Every change and power in words, as the player reads them.
static func what_it_does(item: GearItem) -> PackedStringArray:
	var words := PackedStringArray()
	var known := ValueList.list()
	for change in item.changes:
		words.append(ValueList.change_text(change, known) + (" for %s s" % ValueList.short(item.seconds) if item.use == GearItem.Use.USED_UP and item.seconds > 0.0 else ""))
	for power: FightPower in item.powers:
		words.append(power.words("you"))
	for kind: String in item.resists:
		words.append("%d%% less %s damage" % [roundi(item.resists[kind] * 100.0), BattleLists.damage_name(kind)])
	for effect in item.immune:
		words.append("Never %s" % (EffectDef.read(effect).name if EffectDef.read(effect) else effect))
	if item.levels:
		words.append("Can be improved %d times" % item.levels.size())
	return words


func _show_result() -> void:
	var item := Recipes.make(wish, screen.put_sort, _hit())
	if _name.text != wish["name"]:
		_name.text = wish["name"]
	_picture.texture = Shapes.picture(wish["look"], roundi(192 * screen.unit)) if wish["look"] else MadeLists.picture(Others.STARTS, wish["start"])
	_small.texture = _picture.texture
	_facts.text = "%s %s, %d coins.\n%s" % [MadeLists.title(ItemLists.RARITIES, item.rarity), item.kind_name().to_lower(), item.price, item.text]
	_price.set_value_no_signal(item.price)
	screen.clear(_does)
	screen.label(_does, "What it does", "title")
	var words := what_it_does(item)
	for one in words:
		screen.label(_does, "• " + one)
	if words.is_empty():
		screen.label(_does, "Nothing; it is only carried.", "dim")
	if item.is_for_a_while() and screen._enemies:
		_show_fights(item)
	_show_others(item)


## Hits until the player falls, and hits until the enemy does: with nothing else worn.
func _show_fights(item: GearItem) -> void:
	var before := GearRules.numbers(screen.plain_numbers, [])
	var after := GearRules.numbers(screen.plain_numbers, [item])
	var row: HFlowContainer = screen.flow(_does)
	row.add_theme_constant_override("h_separation", roundi(12 * screen.unit))
	for foe: EnemyDef in screen._enemies.values():
		var pairs := [[screen._hits_to_fall(foe, before), screen._hits_to_fall(foe, after), "falls after %s hits"], [screen._hits_to_kill(foe, before), screen._hits_to_kill(foe, after), "kills it with %s hits"]]
		var one := HBoxContainer.new()
		var words := PackedStringArray()
		for pair: Array in pairs:
			var text: String = "%s → %s" % [_many(pair[0]), _many(pair[1])] if pair[0] != pair[1] else _many(pair[1])
			words.append(pair[2] % text)
		one.tooltip_text = "%s\nThe player %s\nThe player %s" % [foe.name, words[0], words[1]]
		row.add_child(one)
		var face := TextureRect.new()
		face.texture = foe.picture
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size = Vector2(22, 22) * screen.unit
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		one.add_child(face)
		var said: Label = screen.caption("%s hits" % (_many(pairs[0][1]) if pairs[0][0] == pairs[0][1] else "%s → %s" % [_many(pairs[0][0]), _many(pairs[0][1])]))
		if pairs[0][0] != pairs[0][1]:
			said.add_theme_color_override("font_color", screen.BETTER if pairs[0][1] > pairs[0][0] else screen.WORSE)
		one.add_child(said)
	screen.label(_does, "So many hits the player takes from each of them, without and with it.", "dim")


static func _many(hits: float) -> String:
	return "∞" if hits == INF else str(int(hits))


## The other items for the same place, to compare.
func _show_others(item: GearItem) -> void:
	screen.clear(_others)
	var sort: String = screen.sort_of(item)
	var mine: Array = screen._items.values().filter(func(one: GearItem) -> bool: return one != into and screen.sort_of(one) == sort)
	mine.sort_custom(func(a: GearItem, b: GearItem) -> bool: return a.price < b.price)
	screen.label(_others, "Others: %s" % screen.sort_title(sort), "title")
	if mine.is_empty():
		screen.label(_others, "None yet.", "dim")
	for one: GearItem in mine:
		var row := HBoxContainer.new()
		_others.add_child(row)
		var face := TextureRect.new()
		face.texture = one.icon
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size = Vector2(22, 22) * screen.unit
		row.add_child(face)
		var title: Label = screen.caption(one.name, 110)
		title.add_theme_color_override("font_color", screen.color_of(one))
		row.add_child(title)
		row.add_child(screen.caption("%d coins" % one.price, 70))
		screen.label(_others, ", ".join(what_it_does(one)), "dim")


# --- Making it ----------------------------------------------------------------


## Returns the key of the item.
func make_it(stay: bool) -> String:
	if _is_busy:
		return ""
	_is_busy = true
	_make.disabled = true
	_next.disabled = true
	if str(wish["name"]).strip_edges() == "":
		_is_named = false
		_new_name()
	var item := Recipes.make(wish, screen.put_sort, _hit())
	var key := ""
	if into:
		key = into.id()
		if screen.def != into:
			screen.select(key)
		screen.remember()
		# What is not made here stays: its set, its conditions, its own fields.
		for property: String in MADE:
			into.set(property, item.get(property))
		if wish["look"] and wish["look"] != _look_before:
			await _write_picture(into, wish["name"])
		screen.changed(true)
	else:
		if wish["look"]:
			await _write_picture(item, wish["name"])
		else:
			item.icon = MadeLists.picture(Others.STARTS, wish["start"])
		key = screen.add(item, item.name)
		found.put(screen, key)
	_is_busy = false
	_make.disabled = false
	_next.disabled = false
	if stay:
		surprise()
		new_ideas()
	else:
		closed.emit()
	return key


## Writes its picture: over its own one if it was drawn here and nobody else has it, otherwise into a new file.
func _write_picture(item: GearItem, title: String) -> void:
	var file := item.icon.resource_path if item.icon else ""
	var is_own: bool = file.begins_with(FOLDER) and not Shapes.read(file).is_empty()
	for other: GearItem in screen._items.values():
		if other != item and other.icon and other.icon.resource_path == file:
			is_own = false
	if is_own:
		screen.keep_pictures(PackedStringArray([file]))
	else:
		DirAccess.make_dir_recursive_absolute(FOLDER)
		var base: String = screen.plain(title) if screen.plain(title) else "item"
		file = FOLDER + base + ".svg"
		var number := 2
		while FileAccess.file_exists(file):
			file = FOLDER + "%s_%d.svg" % [base, number]
			number += 1
	var writing := FileAccess.open(file, FileAccess.WRITE)
	if writing == null:
		return
	writing.store_string(Shapes.svg(wish["look"]))
	writing.close()
	await screen.import_files(PackedStringArray([file]))
	if ResourceLoader.exists(file):
		item.icon = load(file)
