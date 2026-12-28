@tool
extends VBoxContainer
## "New weapon": choose a kind, how strong it is, how it feels, its damage and what else it does. On the right it
## strikes already, before it exists. Below are ideas made by chance. "Make it" writes the item, its moves,
## its powers and its pictures.

signal closed

const Recipes = preload("weapon_recipes.gd")
const Drawer = preload("weapon_drawer.gd")
const Lists = preload("weapon_lists.gd")
const Found = preload("found_row.gd")
const LookRows = preload("look_rows.gd")
const StrengthLine = preload("strength_line.gd")
const View = preload("move_view.gd")
const Bar = preload("combo_bar.gd")
## What is written into a weapon that is made anew.
const MADE: Array[String] = ["name", "rarity", "damage_kind", "moves", "charged", "charge_time", "changes", "powers", "price", "text", "levels", "rolls", "rolls_from", "rolls_to", "recipe"]

## The Items screen.
var screen: Control
var wish := {}
## The weapon that is changed; null: a new one is made.
var into: GearItem
## Where the new one is found.
var found := Found.new()

var _title: Label
var _make: Button
var _next: Button
var _choices: VBoxContainer
var _name: LineEdit
var _picture: TextureRect
var _hand: TextureRect
var _facts: Label
var _text: Label
var _view: View
var _bar: Bar
var _foes: HFlowContainer
var _ideas: HFlowContainer
var _line: StrengthLine
var _line_words: Label
var _price: SpinBox
var _fit: Button
var _looks: LookRows
## Kind -> its picture in the list.
var _faces := {}
var _is_busy := false
var _look_before := {}
## Typed by hand: not replaced when something else changes.
var _is_named := false


func build(owner_screen: Control) -> void:
	screen = owner_screen
	var unit: float = screen.unit
	var top := HFlowContainer.new()
	add_child(top)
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
	left.custom_minimum_size.x = 350 * unit
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left)
	_choices = screen.scroll_box(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 340 * unit
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_build_result(right)


func _build_result(right: Control) -> void:
	var unit: float = screen.unit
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
	_picture = _picture_box(head, Vector2(84, 84))
	_hand = _picture_box(head, Vector2(28, 84))
	_hand.tooltip_text = "In the hand"
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(beside)
	_facts = screen.label(beside, "")
	_text = screen.label(beside, "", "dim")
	_view = View.new()
	_view.unit = unit
	_view.custom_minimum_size.y = 110 * unit
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.size_flags_stretch_ratio = 1.3
	right.add_child(_view)
	_bar = Bar.new()
	_bar.unit = unit
	_bar.custom_minimum_size.y = 46 * unit
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(_bar)
	var below: VBoxContainer = screen.scroll_box(right)
	_foes = HFlowContainer.new()
	_foes.add_theme_constant_override("h_separation", roundi(12 * unit))
	below.add_child(_foes)
	var line := HBoxContainer.new()
	below.add_child(line)
	screen.label(line, "Ideas", "title").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen.button(line, "Other ideas", new_ideas)
	_ideas = HFlowContainer.new()
	below.add_child(_ideas)


func _picture_box(parent: Control, side: Vector2) -> TextureRect:
	var made := TextureRect.new()
	made.custom_minimum_size = side * screen.unit
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	parent.add_child(made)
	return made


# --- What it needs to know ----------------------------------------------------


func rarities() -> Array:
	return screen.rarities()


## The other weapons.
func weapons() -> Array:
	return screen._items.values().filter(func(item: GearItem) -> bool: return Recipes.is_weapon(item) and item != into)


func glow() -> Color:
	return screen.damage_kinds().get(wish["damage"], Color("#ff8a3c"))


func usual() -> Dictionary:
	var result := {}
	for one: String in rarities():
		for far in [false, true]:
			result[[one, far]] = Recipes.usual_strength(one, rarities(), weapons(), screen.plain_numbers, far)
	return result


func names() -> Array:
	return screen._items.values().map(func(item: GearItem) -> String: return item.name)


# --- Opening ------------------------------------------------------------------


## item: a weapon that was made here before, to change it; null: a new one.
func open(item: GearItem = null) -> void:
	into = item
	found.place = ""
	_is_named = item != null
	if item:
		wish = Recipes.known(item.recipe)
		wish["name"] = item.name
		wish["rarity"] = item.rarity
		# Changed by hand since then?
		if Recipes.make(wish, screen.plain_numbers, weapons()).price != item.price:
			wish["price"] = item.price
		var now := Recipes.strength(item, screen.plain_numbers)
		if absf(now - wish["strength"]) > wish["strength"] * 0.05:
			wish["strength"] = snappedf(now, 0.1)
		var look := Drawer.read(item.icon.resource_path) if item.icon else {}
		wish["look"] = look if look else Recipes.look_for(wish["kind"], wish["damage"], wish["rarity"], glow())
		_look_before = look.duplicate()
	elif wish.is_empty():
		take_kind(Recipes.kinds()[0])
	_title.text = "Change %s" % item.name if item else "New weapon"
	_make.text = "Write it into %s" % item.name if item else "Make it"
	_make.tooltip_text = "Its moves, powers, numbers and picture are made anew. Undo brings the old ones back." if item else "Writes the item, its moves, its powers and its pictures"
	_next.visible = item == null
	show_all()
	if _ideas.get_child_count() == 0:
		new_ideas()


func show_all() -> void:
	_build_choices()
	_show_result()


## A kind brings its own feel, number of strikes and picture.
func take_kind(kind: String) -> void:
	if wish.is_empty():
		wish = Recipes.start()
		wish["rarity"] = rarities()[0]
	wish["kind"] = kind
	wish["feel"] = Recipes.of(kind, "feel")
	wish["strikes"] = int(Recipes.of(kind, "strikes"))
	wish["reach"] = 1.0
	if wish["hold"] != Recipes.NOTHING:
		wish["hold"] = Recipes.of(kind, "hold")
	wish["strength"] = Recipes.usual_strength(wish["rarity"], rarities(), weapons(), screen.plain_numbers, Recipes.shoots(kind))
	wish["look"] = Recipes.look_for(kind, wish["damage"], wish["rarity"], glow())
	_new_name()


func take(other: Dictionary) -> void:
	wish = other.duplicate(true)
	_is_named = false
	_name.text = wish["name"]
	show_all()


func surprise() -> void:
	take(Recipes.surprise(usual(), screen.damage_kinds(), names()))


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
		var idea := Recipes.surprise(usual(), screen.damage_kinds(), taken)
		taken.append(idea["name"])
		var made: Button = screen.button(_ideas, "", take.bind(idea))
		made.icon = Drawer.texture(Drawer.icon(idea["look"]), 0.8 * screen.unit)
		made.expand_icon = true
		made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		made.custom_minimum_size = Vector2(50, 50) * screen.unit
		var more := PackedStringArray([idea["name"], "%s %s" % [MadeLists.title(ItemLists.RARITIES, idea["rarity"]), MadeLists.title(Lists.KINDS, idea["kind"]).to_lower()], "%s damage per second" % ValueList.short(idea["strength"])])
		if idea["damage"]:
			more.append(BattleLists.damage_name(idea["damage"]))
		more.append_array(PackedStringArray(idea["extras"].map(func(one: String) -> String: return MadeLists.title(Lists.EXTRAS, one))))
		if idea["hold"] != Recipes.NOTHING:
			more.append("Hold: %s" % MadeLists.title(Lists.HOLDS, idea["hold"]))
		made.tooltip_text = "\n".join(more)
		screen.plain_icon(made)


# --- Choices ------------------------------------------------------------------


## rebuild: other rows are needed now.
func _change(key: String, to: Variant, rebuild := false) -> void:
	wish[key] = to
	if rebuild:
		show_all.call_deferred()
	else:
		_show_result()


func _build_choices() -> void:
	screen.clear(_choices)
	_build_kinds()
	_build_strength()
	_build_feel()
	_build_damage()
	_build_extras()
	var box: VBoxContainer = screen.section(_choices, "How it looks")
	screen.button(box, "Another look", func() -> void: _change("look", Recipes.look_for(wish["kind"], wish["damage"], wish["rarity"], glow()), true), "Other parts by chance; they fit the kind and the rarity").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_looks = LookRows.new()
	_looks.screen = screen
	box.add_child(_looks)
	_looks.show_look(wish["look"])
	_looks.look_changed.connect(func(look: Dictionary) -> void: _change("look", look))
	if into == null:
		found.rows(screen, screen.section(_choices, "Where it is found"), func() -> void: _build_choices.call_deferred())


func _build_kinds() -> void:
	var box: VBoxContainer = screen.section(_choices, "What kind")
	var row: HFlowContainer = screen.flow(box)
	for kind: String in Recipes.kinds():
		if not _faces.has(kind):
			_faces[kind] = Drawer.texture(Drawer.icon(Recipes.face_of(kind)), 0.6 * screen.unit)
		var made: Button = screen.button(row, MadeLists.title(Lists.KINDS, kind), func() -> void:
			take_kind(kind)
			show_all.call_deferred(), "%s\nRight click: change it" % Recipes.of(kind, "about"))
		made.icon = _faces[kind]
		made.add_theme_constant_override("icon_max_width", roundi(24 * screen.unit))
		made.toggle_mode = true
		made.button_pressed = kind == wish["kind"]
		made.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				screen.open_definitions(Lists.KINDS["file"], kind))
		screen.plain_icon(made)
	row = screen.flow(box)
	screen.button(row, "+ Own kind...", func() -> void: screen.ask_name(wish["name"], "It begins with the moves, the look and the numbers chosen here; everything else is in the Definitions.", func(title: String, about: String) -> void: keep_kind(title, about)), "A new kind out of the weapon that is shown now")
	screen.button(row, "Change the kinds...", func() -> void: screen.open_definitions(Lists.KINDS["file"], wish["kind"]))


## The weapon as it is now becomes a kind. Returns its key.
func keep_kind(title: String, about := "") -> String:
	var kind: String = wish["kind"]
	var look := Drawer.whole(wish["look"])
	var record: Dictionary = MadeLists.record(Lists.KINDS, kind).duplicate(true)
	record.merge({"family": look["family"], "heads": [look["head"]], "long_from": look["long"], "long_to": look["long"], "wide_from": look["wide"], "wide_to": look["wide"],
		"strikes": wish["strikes"], "hold": wish["hold"], "nouns": [title], "reach": snappedf(Recipes.of(kind, "reach") * wish["reach"], 0.05)}, true)
	if about == "":
		record.erase("about")
	var key: String = screen.write_record(Lists.KINDS, title, record, about)
	if key:
		_faces.erase(key)
		wish["kind"] = key
		wish["reach"] = 1.0
		show_all.call_deferred()
	return key


## A list was changed while this page is open.
func show_again() -> void:
	_faces.clear()
	var before: Dictionary = wish.get("look", {})
	wish = Recipes.known(wish)
	wish["look"] = Drawer.whole(before) if before else Recipes.look_for(wish["kind"], wish["damage"], wish["rarity"], glow())
	show_all()


func _build_strength() -> void:
	var box: VBoxContainer = screen.section(_choices, "How strong")
	var row: HFlowContainer = screen.flow(box)
	row.add_child(screen.options(screen.rarity_names(), maxi(rarities().find(wish["rarity"]), 0), func(at: int) -> void:
		wish["rarity"] = rarities()[at]
		wish["strength"] = Recipes.usual_strength(wish["rarity"], rarities(), weapons(), screen.plain_numbers, Recipes.shoots(wish["kind"]))
		_new_name()
		show_all.call_deferred()))
	row.add_child(screen.number_box(wish["strength"], 0.5, 1000, 0.1, func(to: float) -> void:
		_line.value = to
		_line.queue_redraw()
		_change("strength", to)))
	row.add_child(screen.caption("damage per second"))
	_line = StrengthLine.new()
	_line.unit = screen.unit
	_line.custom_minimum_size.y = 88 * screen.unit
	_line.value = wish["strength"]
	for item: GearItem in weapons():
		if Recipes.is_far(item) == Recipes.shoots(wish["kind"]):
			_line.others.append({"name": item.name, "icon": item.icon, "strength": Recipes.strength(item, screen.plain_numbers), "color": screen.color_of(item)})
	_line.dragged.connect(func(to: float) -> void: _change("strength", to))
	_line.drag_ended.connect(func() -> void: _build_choices.call_deferred())
	box.add_child(_line)
	_line_words = screen.label(box, "", "dim")
	row = screen.flow(box)
	row.add_child(screen.caption("Price"))
	_price = screen.number_box(0, 0, 100000, 1, func(to: float) -> void:
		_fit.show()
		_change("price", int(to)))
	row.add_child(_price)
	row.add_child(screen.caption("coins"))
	_fit = screen.button(row, "What fits", func() -> void:
		_fit.hide()
		_change("price", 0), "As much as other weapons that are this rare and this strong")
	_fit.visible = wish["price"] > 0


## Two words with a slider between them.
func _slider(parent: Control, less: String, more: String, key: String, low: float, high: float, step: float, tip: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_child(screen.caption(less, 48))
	var made := HSlider.new()
	made.min_value = low
	made.max_value = high
	made.step = step
	made.value = wish[key]
	made.tooltip_text = tip
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.value_changed.connect(func(to: float) -> void: _change(key, to))
	row.add_child(made)
	row.add_child(screen.caption(more, 48))


func _build_feel() -> void:
	var box: VBoxContainer = screen.section(_choices, "How it feels")
	_slider(box, "Quick", "Heavy", "feel", -1.0, 1.0, 0.05, "Heavy: fewer, stronger hits that push more. The damage per second stays the same.")
	_slider(box, "Short", "Long", "reach", 0.6, 1.6, 0.05, "How far it reaches")
	var row: HFlowContainer = screen.flow(box)
	row.add_child(screen.caption("Strikes in a row"))
	row.add_child(screen.number_box(wish["strikes"], 1, roundi(Lists.rule("most_strikes")), 1, func(to: float) -> void: _change("strikes", int(to))))
	row = screen.flow(box)
	row.add_child(screen.caption("Holding the button"))
	var hold: OptionButton = screen.record_picker(Lists.HOLDS, wish["hold"], func(key: String) -> void: _change("hold", key), "Nothing")
	hold.size_flags_horizontal = Control.SIZE_FILL
	hold.custom_minimum_size.x = 150 * screen.unit
	row.add_child(hold)


func _build_damage() -> void:
	var box: VBoxContainer = screen.section(_choices, "Damage")
	var row: HFlowContainer = screen.flow(box)
	for kind: String in [BattleLists.PLAIN] + screen.damage_kinds().keys().filter(func(one: String) -> bool: return one != BattleLists.PLAIN):
		var key := "" if kind == BattleLists.PLAIN else kind
		var made: Button = screen.button(row, BattleLists.damage_name(kind), func() -> void: _take_damage(key))
		made.icon = screen.dot(screen.damage_kinds().get(kind, Color.WHITE))
		made.toggle_mode = true
		made.button_pressed = wish["damage"] == key
		screen.plain_icon(made)
	row = screen.flow(box)
	row.add_child(screen.caption("Gives"))
	var things: Array[Dictionary] = [{"key": "", "title": "No effect", "group": ""}]
	var all := EffectDef.all()
	for one in all:
		things.append({"key": one, "title": all[one].name, "group": "", "icon": all[one].icon if all[one].icon else screen.dot(all[one].color)})
	row.add_child(screen.picker(things, wish["effect"], func(key: String) -> void: _change("effect", key, true)))
	if wish["effect"]:
		row.add_child(screen.caption("in"))
		row.add_child(screen.number_box(wish["effect_chance"] * 100.0, 1, 100, 1, func(to: float) -> void: _change("effect_chance", to / 100.0)))
		row.add_child(screen.caption("% of the hits"))


## The effect, the light and the name go with it.
func _take_damage(key: String) -> void:
	wish["damage"] = key
	var fitting := Recipes.effects_of(key)
	wish["effect"] = fitting[0] if fitting else ""
	wish["look"]["light"] = Recipes.light_of(key)
	if key:
		wish["look"]["glow"] = "#" + glow().to_html(false)
	_new_name()
	show_all.call_deferred()


func _build_extras() -> void:
	var box: VBoxContainer = screen.section(_choices, "What else it does")
	var row: HFlowContainer = screen.flow(box)
	for one: String in MadeLists.records(Lists.EXTRAS):
		if not Recipes.is_extra_known(one):
			continue
		_toggle(row, MadeLists.title(Lists.EXTRAS, one), MadeLists.value(Lists.EXTRAS, one, "tip"), wish["extras"].has(one), func(on: bool) -> void:
			if on:
				wish["extras"].append(one)
			else:
				wish["extras"].erase(one)
			_show_result())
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
		if "weapons" in MadeLists.value(Lists.ROLL_STARTS, one, "for") or one in wish["rolls"]:
			_toggle(row, MadeLists.title(Lists.ROLL_STARTS, one), ValueList.change_text(Lists.change_of(MadeLists.value(Lists.ROLL_STARTS, one, "value"), MadeLists.value(Lists.ROLL_STARTS, one, "action"), MadeLists.value(Lists.ROLL_STARTS, one, "to")), ValueList.list()) + " at most", one in wish["rolls"], func(on: bool) -> void:
				wish["rolls"].erase(one)
				if on:
					wish["rolls"].append(one)
				_show_result())


func _toggle(row: Control, text: String, tip: String, on: bool, picked: Callable) -> void:
	var made := Button.new()
	made.text = text
	made.tooltip_text = tip
	made.toggle_mode = true
	made.button_pressed = on
	made.toggled.connect(picked)
	row.add_child(made)


# --- How it comes out ---------------------------------------------------------


## The weapon as it would be, with pictures that are not saved yet.
func preview() -> GearItem:
	var item := Recipes.make(wish, screen.plain_numbers, weapons())
	item.held = Drawer.texture(Drawer.held(wish["look"]), 2.0)
	return item


func _show_result() -> void:
	var item := preview()
	if _name.text != wish["name"]:
		_name.text = wish["name"]
	_picture.texture = Drawer.texture(Drawer.icon(wish["look"]), 1.5)
	_hand.texture = item.held
	var numbers := GearRules.numbers(screen.plain_numbers, [item])
	var facts := Recipes.facts(item, screen.plain_numbers)
	_facts.text = "%s damage per second, %s a hit, every %.2f s. %d coins." % [ValueList.short(snappedf(facts["strength"], 0.1)), ValueList.short(snappedf(facts["hit"], 0.1)), facts["seconds"], item.price]
	_text.text = item.text
	_price.set_value_no_signal(item.price)
	_line_words.text = _line.words()
	_view.with = numbers
	_view.only = null
	_view.foe = screen.somebody(wish["damage"])
	_view.start()
	_bar.moves = Recipes.moves_of(item)
	_bar.strike_time = numbers.get("sword_time", 0.14)
	_bar.rest_time = numbers.get("sword_rest", 0.22)
	_bar.queue_redraw()
	screen.clear(_foes)
	for key: String in screen._enemies:
		var foe: EnemyDef = screen._enemies[key]
		var one := HBoxContainer.new()
		one.tooltip_text = "%s: falls after so many hits, so many seconds" % foe.name
		_foes.add_child(one)
		var face := TextureRect.new()
		face.texture = foe.picture
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size = Vector2(22, 22) * screen.unit
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		one.add_child(face)
		var hits: float = screen._hits_to_kill(foe, numbers)
		one.add_child(screen.caption("never" if hits == INF else "%d × (%s s)" % [int(hits), ValueList.short(screen._seconds_to_kill(foe, numbers))]))


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _bar:
		_bar.now = _view.now()
		_bar.queue_redraw()


# --- Making it ----------------------------------------------------------------


## Returns the key of the weapon.
func make_it(stay: bool) -> String:
	if _is_busy:
		return ""
	_is_busy = true
	_make.disabled = true
	_next.disabled = true
	if str(wish["name"]).strip_edges() == "":
		_is_named = false
		_new_name()
	var item := Recipes.make(wish, screen.plain_numbers, weapons())
	var key := ""
	if into:
		key = into.id()
		if screen.def != into:
			screen.select(key)
		screen.remember()
		# What is not made here stays: its set, its protection, its conditions.
		for property: String in MADE:
			into.set(property, item.get(property))
		if wish["look"] != _look_before:
			await screen.pictures.write_for(into, wish["look"], wish["name"])
		screen.changed(true)
	else:
		await screen.pictures.write_for(item, wish["look"], wish["name"])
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
