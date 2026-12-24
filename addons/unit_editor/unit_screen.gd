@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "Units" screen. Units on the left; on the right the selected one, a battlefield to try battles on, and a table of all units.
## Every unit is one file in res://mechanics/army/units/; changes are saved right away.

const UnitDef = preload("res://mechanics/army/defs/unit_def.gd")
const UnitTerrain = preload("res://mechanics/army/defs/unit_terrain.gd")
const ArmorDef = preload("res://mechanics/army/defs/armor_def.gd")
const Battle = preload("res://mechanics/army/battle.gd")
const Library = preload("res://mechanics/research/tech_library.gd")
const Values = preload("res://mechanics/events/event_values.gd")
const MapData = preload("res://addons/map_workshop/map_data.gd")
const MOVES := ["Moves on land", "Moves on water", "Moves everywhere"]
const MAPS := "res://maps/"
const TIMES := 500
const SIDES := ["Attacker", "Defender"]
const SIDE_COLORS := [Color("#d9803f"), Color("#5f9ad1")]

## The armies on the battlefield: [{key: number}, {key: number}]
var armies: Array[Dictionary] = [{}, {}]
var terrain := ""

var _units := {}
## Key -> {name, water}
var _terrains := {}
var _armors := {}
## Cells whose grey text shows the usual value: [cell, how to get it]
var _usual: Array[Array] = []
var _list: VBoxContainer
var _new_name: LineEdit
var _tabs: TabContainer
var _form: VBoxContainer
var _field: VBoxContainer
var _outcome: VBoxContainer
var _table: VBoxContainer
var _classes: VBoxContainer
var _same_money := true


func folder() -> String:
	return Battle.UNITS


func is_mine(file: Resource) -> bool:
	return file is UnitDef


func make_new(title: String) -> Resource:
	var made := UnitDef.new()
	made.name = title
	made.costs = {"money": 50.0} as Dictionary[String, float]
	if not Battle.armors().is_empty() and not Battle.armors().has(made.armor):
		made.armor = Battle.armors().keys()[0]
	return made


func _build(into: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(10 * unit))
	into.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 185 * unit
	row.add_child(left)
	var bar := HBoxContainer.new()
	left.add_child(bar)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New unit"
	_new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	bar.add_child(_new_name)
	button(bar, "Add", _create_typed)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	button(left, "▶ Try in the game", func() -> void: play_with("TRY_SCREEN", "army"), "Starts the game with the Army window open")
	_tabs = TabContainer.new()
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.custom_minimum_size.x = 466 * unit
	row.add_child(_tabs)
	_form = _tab("Unit")
	_field = _tab("Battlefield")
	_table = _tab("Against each other")
	_classes = _tab("Armor classes")
	_tabs.tab_changed.connect(func(_at: int) -> void: _fill_tab())


func _tab(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, roundi(6 * unit))
	scroll.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(6 * unit))
	margin.add_child(box)
	return box


func refresh() -> void:
	_units = Battle.units()
	_armors = Battle.armors()
	_terrains = map_terrains()
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	if def == null and not _units.is_empty():
		def = _units.values()[0]
	for army in armies:
		for key: String in army.keys():
			if not _units.has(key):
				army.erase(key)
	if armies[0].is_empty() and armies[1].is_empty() and _units.size() > 1:
		armies[0][_units.keys()[0]] = 10
		armies[1][_units.keys()[1]] = 10
	_fill_list()
	_fill_tab()


## Terrains of the project's map: key -> {name, water}. Without a map: the usual ones of the Map Workshop.
static func map_terrains() -> Dictionary:
	var source: Dictionary = MapData.DEFAULT_TERRAINS
	if DirAccess.dir_exists_absolute(MAPS):
		for file in DirAccess.get_files_at(MAPS):
			var map: Resource = load(MAPS + file) if file.get_extension() == "res" else null
			if map is MapData:
				source = map.terrains
				break
	var result := {}
	for key: String in source:
		result[key] = {"name": str(source[key].get("name", key)), "water": MapData.look(source[key], "ground") != MapData.Ground.LAND}
	return result


## The rules of a battle, from res://game/values.gd.
static func rules() -> Dictionary:
	return Battle.rules(func(key: String) -> Variant: return Store.start_value(key))


func _create_typed() -> void:
	var title := _new_name.text.strip_edges()
	if title:
		_new_name.text = ""
		_tabs.current_tab = 0
		create(title)


func _delete_note(key: String) -> String:
	var tech := _unlocked_by(key)
	return "The technology \"%s\" unlocks it." % Library.techs()[tech].name if tech else ""


## The level above moves down to its place.
func delete_selected() -> void:
	var gone := def
	for other: Resource in _units.values():
		if other.previous == gone.id():
			other.previous = gone.previous
			if gone.previous == "":
				other.name = gone.name
			save(other)
	super()


## A copy is a unit of its own, not another level.
func duplicate_selected() -> void:
	var copy: Resource = def.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	copy.name = def.title() + " copy"
	copy.previous = ""
	add(copy, copy.name)


## A new level begins as a copy of the highest one.
func add_level() -> String:
	var top: Resource = levels().back()
	var copy: Resource = top.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	copy.name = ""
	copy.previous = top.id()
	return add(copy, "%s_%d" % [def.base().id(), top.level() + 1])


## All levels of the selected unit, from the lowest.
func levels() -> Array:
	return _units.values().filter(func(other: Resource) -> bool: return other.base() == def.base())


## Key of the technology that unlocks it
func _unlocked_by(key: String) -> String:
	var techs := Library.techs()
	for tech: String in techs:
		if techs[tech].unlocks.has("unit:" + key):
			return tech
	return ""


## Writes the choice into the technologies themselves, as the Tech screen does.
func set_research(tech: String) -> void:
	var techs := Library.techs()
	var me: String = "unit:" + def.id()
	for key: String in techs:
		if techs[key].unlocks.has(me) != (key == tech):
			if key == tech:
				techs[key].unlocks.append(me)
			else:
				techs[key].unlocks.erase(me)
			save(techs[key])


func _on_changed(rebuild: bool) -> void:
	_fill_list()
	if rebuild:
		_fill_tab.call_deferred()
		return
	for pair in _usual:
		if is_instance_valid(pair[0]):
			pair[0].placeholder_text = pair[1].call()


func _fill_list() -> void:
	clear(_list)
	for key: String in _units:
		var thing: Resource = _units[key]
		if thing.before():
			continue
		var count := _units.values().filter(func(other: Resource) -> bool: return other.base() == thing).size()
		var made := button(_list, thing.name if count == 1 else "%s  · %d lvl." % [thing.name, count], func() -> void:
			if _tabs.current_tab != 0:
				_tabs.current_tab = 0
			select(key), problem_of(thing))
		if problem_of(thing):
			made.text += "  ⚠"
		made.alignment = HORIZONTAL_ALIGNMENT_LEFT
		made.icon = thing.icon
		made.expand_icon = true
		made.clip_text = true
		made.custom_minimum_size.y = 34 * unit
		made.add_theme_constant_override("icon_max_width", roundi(26 * unit))
		for state in ["icon_pressed_color", "icon_hover_color", "icon_hover_pressed_color", "icon_focus_color"]:
			made.add_theme_color_override(state, Color.WHITE)
		made.toggle_mode = true
		made.button_pressed = def != null and def.base() == thing


func problem_of(thing: Resource) -> String:
	if thing.attacking.is_empty() and thing.defending.is_empty():
		return "It cannot hurt anything: give it a strength."
	if not _armors.has(thing.armor):
		return "Its armor class was deleted."
	return ""


## Only the open tab is built; the others are when they are opened.
func _fill_tab() -> void:
	match _tabs.current_tab:
		0:
			_build_form()
		1:
			_build_field()
		2:
			_build_table()
		3:
			_build_classes()


# --- Unit ---------------------------------------------------------------------


func _build_form() -> void:
	clear(_form)
	_usual.clear()
	if def == null:
		label(_form, "Add your first unit on the left.")
		return
	_level_row()
	head_row(_form)
	var top := HBoxContainer.new()
	_form.add_child(top)
	top.add_child(picture_slot("icon", 96))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	var naming := HBoxContainer.new()
	words.add_child(naming)
	if def.before():
		var fixed := caption(def.title())
		fixed.tooltip_text = "The name comes from level 1."
		fixed.mouse_filter = Control.MOUSE_FILTER_STOP
		naming.add_child(fixed)
	else:
		naming.add_child(line(def, "name", "Name"))
	naming.add_child(line(def, "model", "Type: Six-pounder, Clemson class..."))
	words.add_child(area(def, "about", "What the player reads about it", 58))
	_production()
	_strength()
	_terrain_table()


## Lvl. 1 | Lvl. 2 | + Level
func _level_row() -> void:
	var row := HFlowContainer.new()
	_form.add_child(row)
	for level: Resource in levels():
		var made := button(row, "Lvl. %d" % level.level(), select.bind(level.id()))
		made.toggle_mode = true
		made.button_pressed = level == def
	button(row, "+ Level", add_level, "Adds a level that begins as a copy of the highest one")


func _production() -> void:
	label(_form, "Requirements", "title")
	var techs: Array[Dictionary] = [{"key": "", "title": "None: available from the start", "group": "Research"}]
	var all := Library.techs()
	for key: String in all:
		techs.append({"key": key, "title": all[key].name, "icon": all[key].icon, "group": "Technologies"})
	var research := HBoxContainer.new()
	_form.add_child(research)
	research.add_child(caption("Research", 66))
	var pick := picker(techs, _unlocked_by(def.id()), set_research)
	pick.tooltip_text = "Written into the technology itself; the Tech screen shows it too. Undo does not bring it back."
	research.add_child(pick)
	var needed := HFlowContainer.new()
	_form.add_child(needed)
	needed.add_child(caption("Buildings", 66))
	for key: String in def.buildings:
		var chip := button(needed, Library.title_of("building:" + key) + "  ×", func() -> void:
			remember()
			def.buildings.erase(key)
			changed(true), "Remove")
		var file: Resource = Library.thing("building:" + key)
		if file:
			chip.icon = file.icon
			chip.add_theme_constant_override("icon_max_width", roundi(18 * unit))
	var others := Library.things().filter(func(thing: Dictionary) -> bool:
		return thing["key"].begins_with("building:") and not def.buildings.has(thing["key"].trim_prefix("building:")))
	_adder(needed, "+ Building", others, func(key: String) -> void:
		def.buildings.append(key.trim_prefix("building:"))).tooltip_text = "All of them must stand in a single province"
	_price("Costs", "costs", 50.0)
	var time := number(def, "training_days", 1, 365, 1, "Production time", "days")
	_form.add_child(time)
	_price("Daily upkeep", "upkeep", 1.0)


## Pictures with a number under each. key: "costs" or "upkeep".
func _price(title: String, key: String, first: float) -> void:
	label(_form, title, "title")
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", roundi(8 * unit))
	_form.add_child(row)
	var prices := Values.prices()
	var known := {}
	for thing in prices:
		known[thing["key"]] = thing
	for value: String in Values.in_order(def.get(key)):
		var thing: Dictionary = known.get(value, {"title": value + " (missing)", "icon": null})
		var box := VBoxContainer.new()
		box.custom_minimum_size.x = 58 * unit
		row.add_child(box)
		var picture := Button.new()
		picture.flat = true
		picture.icon = thing["icon"]
		picture.text = "" if thing["icon"] else thing["title"]
		picture.clip_text = true
		picture.add_theme_font_size_override("font_size", roundi(11 * unit))
		picture.expand_icon = true
		picture.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		picture.custom_minimum_size = Vector2(58, 34) * unit
		picture.tooltip_text = "%s\nClick: remove" % thing["title"]
		picture.pressed.connect(func() -> void:
			remember()
			def.get(key).erase(value)
			changed(true))
		box.add_child(picture)
		box.add_child(cell(def.get(key)[value], thing["title"], 1.0, func(amount: float) -> void: def.get(key)[value] = maxf(amount, 0.0)))
	_adder(row, "+ Add", prices.filter(func(thing: Dictionary) -> bool: return not def.get(key).has(thing["key"])),
		func(value: String) -> void: def.get(key)[value] = first)


## A list that adds what is picked.
func _adder(parent: Control, text: String, things: Array[Dictionary], add_it: Callable) -> OptionButton:
	var made := picker(things, "", func(key: String) -> void:
		if key:
			remember()
			add_it.call(key)
			changed(true))
	made.set_item_text(made.item_count - 1, text)
	made.text = text
	made.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.custom_minimum_size.x = 100 * unit
	made.visible = not things.is_empty()
	parent.add_child(made)
	return made


func _strength() -> void:
	label(_form, "Strength against armor class", "title")
	label(_form, "Damage one of them does per round. Empty: it cannot hit that class.", "dim")
	var grid := GridContainer.new()
	grid.columns = _armors.size() + 1
	_form.add_child(grid)
	grid.add_child(caption("", 72))
	for key: String in _armors:
		grid.add_child(_armor_picture(key))
	for side: Array in [["Attacking", "attacking"], ["Defending", "defending"]]:
		grid.add_child(caption(side[0], 72))
		var strengths: Dictionary = def.get(side[1])
		for key: String in _armors:
			grid.add_child(cell(strengths.get(key, 0.0), "%s, against %s" % [side[0], _armors[key].name], 0.5, func(amount: float) -> void:
				var now: Dictionary = def.get(side[1])
				if amount > 0.0:
					now[key] = amount
				else:
					now.erase(key), 0.0, func() -> String: return "–"))
	var more := HFlowContainer.new()
	more.add_theme_constant_override("h_separation", roundi(18 * unit))
	_form.add_child(more)
	var armor := HBoxContainer.new()
	more.add_child(armor)
	armor.add_child(caption("Own armor class"))
	armor.add_child(_armor_options(def.armor, "", func(key: String) -> void: def.armor = key))
	more.add_child(number(def, "hit_points", 0.5, 1000, 0.5, "Hit points"))
	more.add_child(number(def, "speed", 0, 1000, 0.5, "Speed", "km/h"))
	more.add_child(number(def, "attack_range", 0, 1000, 0.05, "Attack range", "km"))


func _armor_picture(key: String) -> Control:
	var picture := TextureRect.new()
	picture.texture = _armors[key].icon
	picture.tooltip_text = _armors[key].name
	picture.custom_minimum_size = Vector2(52, 26) * unit
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if picture.texture == null:
		return caption(_armors[key].name.left(5), 52)
	return picture


## usual: name of the usual class; then the first choice is "as usual".
func _armor_options(now: String, usual: String, picked: Callable) -> OptionButton:
	var keys_there := _armors.keys()
	var names := keys_there.map(func(key: String) -> String: return _armors[key].name)
	if usual:
		keys_there.push_front("")
		names.push_front("(%s)" % usual)
	var made := options(names, keys_there.find(now), func(at: int) -> void:
		remember()
		picked.call(keys_there[at])
		changed(true))
	made.clip_text = true
	made.custom_minimum_size.x = 96 * unit
	return made


func _terrain_table() -> void:
	label(_form, "Terrain properties", "title")
	var moving := options(MOVES, def.moves, func(at: int) -> void:
		remember()
		def.moves = at
		changed(true))
	moving.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_form.add_child(moving)
	label(_form, "Tick where it can go. Grey numbers are the usual ones; type over them to change them on that terrain only.", "dim")
	var grid := GridContainer.new()
	grid.columns = 5
	_form.add_child(grid)
	for title in ["Terrain", "HP", "Armor class", "km/h", "Strength %"]:
		var head := caption(title)
		head.modulate = Color(1, 1, 1, 0.65)
		grid.add_child(head)
	for key: String in _terrains:
		_terrain_row(grid, key)


func _terrain_row(grid: GridContainer, key: String) -> void:
	var water: bool = _terrains[key]["water"]
	var goes: bool = def.can_enter(key, water)
	var there: Resource = def.terrains.get(key)
	var tick := CheckBox.new()
	tick.text = _terrains[key]["name"]
	tick.button_pressed = goes
	tick.toggled.connect(func(on: bool) -> void:
		remember()
		var usual: bool = def.moves == UnitDef.Moves.EVERYWHERE or (def.moves == UnitDef.Moves.ON_WATER) == water
		_set_there(key, "enter", UnitTerrain.Enter.AS_USUAL if on == usual else (UnitTerrain.Enter.YES if on else UnitTerrain.Enter.NO))
		changed(true))
	grid.add_child(tick)
	if not goes:
		for i in 4:
			grid.add_child(caption(""))
		return
	grid.add_child(cell(there.hit_points if there else -1.0, "Hit points on this terrain. Empty: as usual", 1.0,
		func(amount: float) -> void: _set_there(key, "hit_points", amount if amount > 0.0 else -1.0), -1.0, func() -> String: return _short(def.hit_points)))
	grid.add_child(_armor_options(there.armor if there else "", _armors[def.armor].name if _armors.has(def.armor) else def.armor,
		func(armor: String) -> void: _set_there(key, "armor", armor)))
	grid.add_child(cell(there.speed if there else -1.0, "Speed on this terrain. Empty: as usual", 1.0,
		func(amount: float) -> void: _set_there(key, "speed", amount), -1.0, func() -> String: return _short(def.speed)))
	grid.add_child(cell(there.strength if there else 0.0, "Added to its strength: 50 = half as much again, -25 = a quarter less", 5.0,
		func(amount: float) -> void: _set_there(key, "strength", maxf(amount, -100.0)), 0.0, func() -> String: return "0"))


## Keeps only what differs from the usual.
func _set_there(key: String, property: String, value: Variant) -> void:
	var there: Resource = def.terrains.get(key)
	if there == null:
		there = UnitTerrain.new()
		def.terrains[key] = there
	there.set(property, value)
	if there.is_usual():
		def.terrains.erase(key)


## Small number field; the arrow keys change it by step. Empty stands for the value "empty", and shows usual() in grey.
func cell(value: float, tip: String, step: float, picked: Callable, empty := NAN, usual := Callable()) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = "" if value == empty else _short(value)
	edit.tooltip_text = tip
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.custom_minimum_size.x = 52 * unit
	edit.add_theme_constant_override("minimum_character_width", 0)
	edit.select_all_on_focus = true
	if usual.is_valid():
		edit.placeholder_text = usual.call()
		_usual.append([edit, usual])
	edit.focus_entered.connect(func() -> void: edit.set_meta("fresh", true))
	var take := func(text: String) -> void:
		text = text.strip_edges().replace(",", ".")
		if text.is_valid_float() or text == "" and not is_nan(empty):
			_remember_once(edit)
			picked.call(text.to_float() if text else empty)
			changed()
	edit.text_changed.connect(take)
	edit.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.keycode in [KEY_UP, KEY_DOWN]:
			var now := (edit.text if edit.text else edit.placeholder_text).to_float()
			edit.text = _short(now + (step if event.keycode == KEY_UP else -step))
			take.call(edit.text)
			edit.accept_event())
	return edit


# --- Armor classes ------------------------------------------------------------


func _build_classes() -> void:
	clear(_classes)
	label(_classes, "Every unit belongs to one class and has its own strength against each of them.", "dim")
	for key: String in _armors:
		var armor: Resource = _armors[key]
		var row := HBoxContainer.new()
		_classes.add_child(row)
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(40, 40) * unit
		slot.icon = armor.icon
		slot.expand_icon = true
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.tooltip_text = "Drag a picture here from the FileSystem, or click to make one in the Icon Maker."
		slot.set_drag_forwarding(Callable(),
			func(_at: Vector2, data: Variant) -> bool: return dropped_picture(data) != null,
			func(_at: Vector2, data: Variant) -> void:
				armor.icon = dropped_picture(data)
				_save_class(armor))
		slot.pressed.connect(func() -> void: make_picture_for(armor, _save_class.bind(armor)))
		row.add_child(slot)
		var edit := LineEdit.new()
		edit.text = armor.name
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		edit.text_changed.connect(func(text: String) -> void:
			armor.name = text
			save(armor))
		row.add_child(edit)
		var up := button(row, "▲", _move_class.bind(key), "Further to the left in the tables")
		up.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		up.disabled = key == _armors.keys()[0]
		var users := _units.values().filter(func(thing: Resource) -> bool: return thing.armor == key)
		var gone := button(row, "×", func() -> void:
			OS.move_to_trash(ProjectSettings.globalize_path(armor.resource_path))
			scan()
			refresh(), "Delete; the file goes to the recycle bin" if users.is_empty() else "Used by: " + ", ".join(users.map(func(thing: Resource) -> String: return thing.title())))
		gone.disabled = not users.is_empty()
		gone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bar := HBoxContainer.new()
	_classes.add_child(bar)
	var naming := LineEdit.new()
	naming.placeholder_text = "New class: Fortress, Airship..."
	naming.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	naming.text_submitted.connect(add_class)
	bar.add_child(naming)
	button(bar, "Add", func() -> void: add_class(naming.text))


func add_class(title: String) -> void:
	var key := plain(title)
	if key == "" or _armors.has(key):
		return
	var made := ArmorDef.new()
	made.name = title.strip_edges()
	made.order = _armors.values().back().order + 1 if not _armors.is_empty() else 0
	DirAccess.make_dir_recursive_absolute(Battle.ARMOR)
	ResourceSaver.save(made, Battle.ARMOR + key + ".tres")
	made.take_over_path(Battle.ARMOR + key + ".tres")
	scan()
	refresh.call_deferred()


func _save_class(armor: Resource) -> void:
	save(armor)
	refresh.call_deferred()


func _move_class(key: String) -> void:
	var order := _armors.keys()
	var at := order.find(key)
	order[at] = order[at - 1]
	order[at - 1] = key
	for i in order.size():
		_armors[order[i]].order = i
		save(_armors[order[i]])
	refresh.call_deferred()


# --- Battlefield --------------------------------------------------------------


func _build_field() -> void:
	clear(_field)
	if _units.is_empty():
		label(_field, "Add units first.")
		return
	label(_field, "Set up two armies. The battle is fought %d times; the result changes as you edit." % TIMES, "dim")
	var place := HBoxContainer.new()
	_field.add_child(place)
	place.add_child(caption("Where"))
	var names := ["Anywhere"]
	names.append_array(_terrains.values().map(func(info: Dictionary) -> String: return info["name"]))
	place.add_child(options(names, _terrains.keys().find(terrain) + 1, func(at: int) -> void:
		terrain = "" if at == 0 else _terrains.keys()[at - 1]
		_show_outcome()))
	button(place, "Swap sides", func() -> void:
		armies.reverse()
		_build_field.call_deferred())
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", roundi(14 * unit))
	_field.add_child(both)
	for i in 2:
		both.add_child(_army_box(i))
	_outcome = VBoxContainer.new()
	_field.add_child(_outcome)
	label(_field, "The rules (luck, how much a worn-out unit still hits, when a side runs away) are in the Battle group of res://game/values.gd.", "dim")
	_show_outcome()


func _army_box(side: int) -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label(box, SIDES[side]).add_theme_color_override("font_color", SIDE_COLORS[side])
	for key: String in _units:
		var row := HBoxContainer.new()
		box.add_child(row)
		var picture := TextureRect.new()
		picture.texture = _units[key].icon
		picture.custom_minimum_size = Vector2(22, 22) * unit
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(picture)
		var name_label := caption(_units[key].title(), 76)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.tooltip_text = _units[key].title()
		name_label.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(name_label)
		row.add_child(number_box(armies[side].get(key, 0), 0, 1000, 1, func(value: float) -> void:
			if value > 0:
				armies[side][key] = int(value)
			else:
				armies[side].erase(key)
			_show_outcome()))
	return box


func _show_outcome() -> void:
	clear(_outcome)
	if armies[0].is_empty() or armies[1].is_empty():
		label(_outcome, "Give both sides at least one unit.", "dim")
		return
	var fighting: Array[Dictionary] = [{}, {}]
	var left_out := {}
	for i in 2:
		for key: String in armies[i]:
			if terrain == "" or _units[key].can_enter(terrain, _terrains[terrain]["water"]):
				fighting[i][key] = armies[i][key]
			else:
				left_out[_units[key].title()] = true
	if left_out:
		label(_outcome, "⚠ Cannot enter %s and stays out: %s" % [_terrains[terrain]["name"], ", ".join(left_out.keys())], "warning")
	if fighting[0].is_empty() or fighting[1].is_empty():
		return
	var result := Battle.chances(fighting[0], fighting[1], terrain, _units, rules(), TIMES)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	bar.custom_minimum_size.y = 26 * unit
	_outcome.add_child(bar)
	for part: Array in [[result["attacker"], SIDE_COLORS[0]], [result["nobody"], Color("#777777")], [result["defender"], SIDE_COLORS[1]]]:
		if part[0] > 0.0:
			var piece := ColorRect.new()
			piece.color = part[1]
			piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			piece.size_flags_stretch_ratio = part[0]
			bar.add_child(piece)
	var verdict := "Attacker wins %d%%, defender %d%%" % [roundi(result["attacker"] * 100), roundi(result["defender"] * 100)]
	if result["nobody"] > 0.004:
		verdict += ", nobody %d%%" % roundi(result["nobody"] * 100)
	label(_outcome, verdict + ". About %d rounds." % roundi(result["rounds"])).add_theme_font_size_override("font_size", roundi(17 * unit))
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", roundi(14 * unit))
	_outcome.add_child(both)
	for i in 2:
		var lines := PackedStringArray()
		var money := 0
		var men := 0
		for key: String in fighting[i]:
			money += _units[key].costs.get("money", 0.0) * fighting[i][key]
			men += _units[key].costs.get("workers", 0.0) * fighting[i][key]
			lines.append("%s: loses %s of %d" % [_units[key].title(), _short(result["losses"][i].get(key, 0.0)), fighting[i][key]])
		lines.append("Worth %d %s, %d men" % [money, Values.title_of("money"), men])
		var words := label(both, "\n".join(lines))
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


static func _short(value: float) -> String:
	return String.num(value, 2).trim_suffix(".0")


# --- Against each other -------------------------------------------------------


func _build_table() -> void:
	clear(_table)
	if _units.size() < 2:
		label(_table, "Add at least two units.")
		return
	var top := HFlowContainer.new()
	_table.add_child(top)
	top.add_child(options(["For the same money", "With the same number (10)"], 0 if _same_money else 1, func(at: int) -> void:
		_same_money = at == 0
		_build_table.call_deferred()))
	top.add_child(caption(Values.title_of("money") + " only; the other costs are not counted." if _same_money else ""))
	label(_table, "How often the unit on the left wins when it attacks the one above. Green: strong, red: weak.", "dim")
	var grid := GridContainer.new()
	grid.columns = _units.size() + 1
	# With many units the table scrolls instead of pushing the Inspector away.
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_table.add_child(scroll)
	scroll.add_child(grid)
	grid.add_child(caption(""))
	for key: String in _units:
		var head := Button.new()
		head.flat = true
		head.text = "%d" % _units[key].level() if _units[key].before() else ("" if _units[key].icon else _units[key].name.left(6))
		head.icon = _units[key].icon
		head.add_theme_constant_override("icon_max_width", roundi(24 * unit))
		head.tooltip_text = _units[key].title()
		head.pressed.connect(func() -> void:
			_tabs.current_tab = 0
			select(key))
		grid.add_child(head)
	var with := rules()
	# Enough money for about ten of the dearest unit.
	var purse := 1
	for thing: Resource in _units.values():
		purse = maxi(purse, roundi(thing.costs.get("money", 0.0) * 10))
	var strength := {}
	for row: String in _units:
		grid.add_child(caption(_units[row].title()))
		var sum := 0.0
		for column: String in _units:
			if row == column:
				grid.add_child(_cell("–", Color(1, 1, 1, 0.06)))
				continue
			var share: float = Battle.chances({row: _count_for(row, purse)}, {column: _count_for(column, purse)}, terrain, _units, with, 100)["attacker"]
			sum += share
			grid.add_child(_cell("%d%%" % roundi(share * 100), Color("#b5473c").lerp(Color("#4f9a4a"), share)))
		strength[row] = sum / (_units.size() - 1)
	for key: String in strength:
		if strength[key] > 0.9:
			label(_table, "⚠ %s beats almost everything; nobody needs another unit." % _units[key].title(), "warning")
		elif strength[key] < 0.1:
			label(_table, "⚠ %s loses to almost everything as an attacker." % _units[key].title(), "warning")


func _count_for(key: String, purse: int) -> int:
	return maxi(roundi(purse / (maxf(_units[key].costs.get("money", 0.0), 1.0))), 1) if _same_money else 10


func _cell(text: String, color: Color) -> Control:
	var cell := PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = color
	back.set_content_margin_all(5 * unit)
	cell.add_theme_stylebox_override("panel", back)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var words := caption(text, 50)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(words)
	return cell
