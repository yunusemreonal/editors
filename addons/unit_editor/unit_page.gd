@tool
extends "res://addons/ui_kit/list_screen.gd"
## The "Units" page: the list of units, the form of the selected one and its card as the player sees it.
## Every level of a unit is one file in res://mechanics/army/units/; changes are saved right away.

const Source = preload("unit_source.gd")
const Library = preload("res://mechanics/research/tech_library.gd")
const Values = preload("res://mechanics/events/event_values.gd")
const THEME := "res://ui/theme_game.tres"

var open_maker := Callable()
var _armors := {}
## Key -> {name, water, icon}
var _terrains := {}
var _prices: Array[Dictionary] = []
var _values: Array[Dictionary] = []
var _effect_values: Array[Dictionary] = []
## Cells whose grey text shows the usual value: [cell, how to get it]
var _usual: Array[Array] = []
var _stage: SubViewportContainer
var _screen: SubViewport
var _frame: PanelContainer
var _card: UnitCard
var _keys := PackedStringArray()


# --- What the common screen asks ----------------------------------------------


func folder() -> String:
	return UnitDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is UnitDef


## Levels of a unit one after the other, the cheapest unit first.
func keys() -> PackedStringArray:
	return _keys if _keys else PackedStringArray(Battle.units().keys())


func thing_name() -> String:
	return "unit"


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "unit_kinds"


func groups() -> Dictionary:
	return ArmyLists.KINDS


func group_of(thing: Resource) -> String:
	return thing.kind


func make_new(title: String) -> Resource:
	var made := UnitDef.new()
	made.name = title
	made.kind = _group.get_selected_metadata() if _group and _group.selected > 0 else ""
	made.costs = {"money": 50.0} as Dictionary[String, float]
	if not Battle.armors().is_empty() and not Battle.armors().has(made.armor):
		made.armor = Battle.armors().keys()[0]
	return made


func refresh() -> void:
	_keys = Battle.units().keys()
	_armors = Battle.armors()
	_terrains = Source.map_terrains()
	_prices = Values.prices()
	_values = Values.list(false)
	_effect_values = Values.list(true)
	super()
	# The next question reads the files again; only this refresh used the same list many times.
	_keys = PackedStringArray()


func build_more(above: Container) -> void:
	button(above, "New unit from a role...", func() -> void: open_maker.call(), "Front line, shooters, riders, support...: with numbers that fit the price")


func table_columns() -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		{"key": "name", "title": "Name", "type": "text", "get": func(unit_def: UnitDef) -> String: return unit_def.title(),
			"set": func(unit_def: UnitDef, to: Variant) -> void:
				if unit_def.before() == null:
					unit_def.name = str(to)},
		{"key": "kind", "title": "Kind", "type": "choice", "list": ArmyLists.KINDS},
		{"key": "armor", "title": "Armor class", "type": "choice", "options": _armor_names()},
		{"key": "hit_points", "title": "Hit points", "type": "number"},
	]
	for side: Array in [["attacking", "Attack: "], ["defending", "Defence: "]]:
		for key: String in _armors:
			result.append({"key": side[0] + ":" + key, "title": side[1] + _armors[key].name, "type": "number",
				"get": func(unit_def: UnitDef) -> float: return unit_def.get(side[0]).get(key, 0.0),
				"set": func(unit_def: UnitDef, to: Variant) -> void: set_strength(unit_def, side[0], key, float(to))})
	result.append_array([
		{"key": "speed", "title": "Speed", "type": "number"}, {"key": "attack_range", "title": "Range", "type": "number"},
		{"key": "reload", "title": "Hits every ... rounds", "type": "whole"}, {"key": "ammo", "title": "Shots", "type": "whole"}, {"key": "nerve", "title": "Runs below %", "type": "number"},
		{"key": "aims", "title": "Hits", "type": "choice", "list": ArmyLists.AIMS}, {"key": "manner", "title": "In battle it", "type": "choice", "list": ArmyLists.MANNERS},
		{"key": "moves", "title": "Moves", "type": "choice", "list": ArmyLists.MOVES},
		_price_column("costs", "money", "Costs: "), _price_column("costs", "workers", "Costs: "), _price_column("upkeep", "money", "Upkeep: "),
		{"key": "training_days", "title": "Days", "type": "whole"}, {"key": "comes", "title": "At once", "type": "whole"}, {"key": "most", "title": "At most", "type": "whole"},
		{"key": "model", "title": "Type", "type": "text"}, {"key": "about", "title": "Text", "type": "text"},
	])
	return result


func _price_column(key: String, value: String, before: String) -> Dictionary:
	return {"key": key + ":" + value, "title": before + Values.title_of(value), "type": "number",
		"get": func(unit_def: UnitDef) -> float: return unit_def.get(key).get(value, 0.0),
		"set": func(unit_def: UnitDef, to: Variant) -> void: set_strength(unit_def, key, value, float(to))}


func _armor_names() -> Dictionary:
	var result := {}
	for key: String in _armors:
		result[key] = _armors[key].name
	return result


## One number of a dictionary of the unit; 0 takes it out.
static func set_strength(unit_def: UnitDef, which: String, key: String, amount: float) -> void:
	if amount > 0.0:
		unit_def.get(which)[key] = amount
	else:
		unit_def.get(which).erase(key)


# --- Files and levels ---------------------------------------------------------


func _delete_note(key: String) -> String:
	var tech := _unlocked_by(key)
	return "The technology \"%s\" unlocks it." % Library.techs()[tech].name if tech else ""


## The level above moves down to its place.
func delete_selected() -> void:
	var gone := def
	for other: UnitDef in Battle.units().values():
		if other.previous == gone.id() and other != gone:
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
	var top: UnitDef = levels().back()
	var copy: Resource = top.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	copy.name = ""
	copy.previous = top.id()
	return add(copy, "%s_%d" % [def.base().id(), top.level() + 1])


## All levels of the selected unit, from the lowest.
func levels() -> Array:
	return Battle.units().values().filter(func(other: UnitDef) -> bool: return other.base() == def.base())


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
	_show_facts()


## Makes it the level above another unit, or a unit of its own ("").
func set_previous(key: String) -> void:
	remember()
	if key == "" and def.name == "":
		def.name = def.title()
	def.previous = key
	changed(true)


func problems_of(thing: Resource) -> PackedStringArray:
	var result := PackedStringArray()
	if thing.attacking.is_empty() and thing.defending.is_empty():
		result.append("It cannot hurt anything: give it a strength.")
	var armors := _armors if _armors else Battle.armors()
	if not armors.has(thing.armor):
		result.append("Its armor class does not exist any more: %s" % thing.armor)
	for pair: Array in [["kind", ArmyLists.KINDS], ["aims", ArmyLists.AIMS], ["manner", ArmyLists.MANNERS], ["moves", ArmyLists.MOVES]]:
		if thing.get(pair[0]) and not MadeLists.has(pair[1], thing.get(pair[0])):
			result.append("%s: \"%s\" does not exist any more." % [pair[1]["title"], thing.get(pair[0])])
	for ability: String in thing.abilities:
		if not MadeLists.has(ArmyLists.ABILITIES, ability):
			result.append("Its ability does not exist any more: %s" % ability)
	if thing.previous and thing.before() == null:
		result.append("The level before it does not exist any more: %s" % thing.previous)
	for building: String in thing.buildings:
		if Library.look("building:" + building).is_empty():
			result.append("It needs a building that does not exist: %s" % building)
	for pair: Array in [["costs", "It costs"], ["upkeep", "It needs every day"]]:
		for value: String in thing.get(pair[0]):
			if not Values.exists(value):
				result.append("%s something that does not exist: %s" % [pair[1], value])
	for condition: EventCondition in thing.conditions:
		if condition and not Values.exists(condition.value):
			result.append("A condition asks for something that does not exist: %s" % condition.value)
	for effect: EventEffect in thing.effects:
		if effect and not Values.exists(effect.value):
			result.append("It changes something that does not exist: %s" % effect.value)
	if _terrains and not _terrains.keys().any(func(key: String) -> bool: return thing.can_enter(key, _terrains[key]["water"])):
		result.append("There is no terrain on the map it can go to.")
	return result


# --- Form ---------------------------------------------------------------------


func build_form(box: VBoxContainer) -> void:
	_usual.clear()
	_level_row(box)
	form(box, def, {
		"look": ["Name", _build_look],
		"kind": ["Kind", _record_row.bind("kind", ArmyLists.KINDS, "(no kind)")],
		"previous": ["Next level of", _build_previous],
		"research": ["Research", _build_research],
		"buildings": ["Buildings", _build_buildings],
		"conditions": ["Only if", _build_conditions],
		"costs": ["Costs", func(to: Control, title: String) -> void: amounts_row(to, title, def.costs, _prices, 0.1, "Paid once, when the training begins")],
		"training_days": ["Production time", func(to: Control, title: String) -> void: number_row(to, title, def, "training_days", 1, 365, 1, "days")],
		"comes": ["Come at once", func(to: Control, title: String) -> void: number_row(to, title, def, "comes", 1, 1000, 1, "units", "How many come out of one training; the costs are for all of them together")],
		"most": ["At most", func(to: Control, title: String) -> void: number_row(to, title, def, "most", 0, 1000, 1, "units", "0: as many as you like. 1: a hero")],
		"upkeep": ["Daily upkeep", func(to: Control, title: String) -> void: amounts_row(to, title, def.upkeep, _prices, 0.1, "For each of them, every day")],
		"strength": ["Strength against armor class", _build_strength],
		"armor": ["Own armor class", func(to: Control, title: String) -> void: titled(to, title, _armor_options(def.armor, "", func(key: String) -> void: def.armor = key))],
		"hit_points": ["Hit points", func(to: Control, title: String) -> void: number_row(to, title, def, "hit_points", 0.5, 1000, 0.5)],
		"speed": ["Speed", func(to: Control, title: String) -> void: number_row(to, title, def, "speed", 0, 1000, 0.5, "km/h")],
		"attack_range": ["Attack range", func(to: Control, title: String) -> void: number_row(to, title, def, "attack_range", 0, 1000, 0.05, "km", "0: only up close")],
		"reload": ["Hits every", func(to: Control, title: String) -> void: number_row(to, title, def, "reload", 1, 100, 1, "rounds", "1: in every round")],
		"ammo": ["Shots", func(to: Control, title: String) -> void: number_row(to, title, def, "ammo", 0, 1000, 1, "times", "How often it can hit from afar; after that it has to go close. 0: as often as it likes")],
		"nerve": ["Runs away below", func(to: Control, title: String) -> void: number_row(to, title, def, "nerve", 0, 100, 1, "% of its health", "On its own, before the rest of the army. 0: only together with the army")],
		"aims": ["Whom it hits", _record_row.bind("aims", ArmyLists.AIMS, "")],
		"manner": ["In battle it", _record_row.bind("manner", ArmyLists.MANNERS, "")],
		"abilities": ["Abilities", _build_abilities],
		"moves": ["Moves", _record_row.bind("moves", ArmyLists.MOVES, "")],
		"terrains": ["Terrain properties", _build_terrains],
		"effects": ["When it is ready", _build_effects],
	})


func _record_row(to: Control, title: String, key: String, list: Dictionary, none: String) -> void:
	titled(to, title, record_picker(list, def.get(key), func(picked: String) -> void:
		remember()
		def.set(key, picked)
		changed(true), none))


## Lvl. 1 | Lvl. 2 | + Level
func _level_row(to: Control) -> void:
	var row := HFlowContainer.new()
	to.add_child(row)
	for level: UnitDef in levels():
		var made := button(row, "Lvl. %d" % level.level(), select.bind(level.id()))
		made.toggle_mode = true
		made.button_pressed = level == def
	button(row, "+ Level", add_level, "Adds a level that begins as a copy of the highest one")


func _build_look(to: Control, title: String) -> void:
	var row := HBoxContainer.new()
	to.add_child(row)
	row.add_child(picture_slot("icon", 90))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	if def.before():
		var fixed := caption(def.title())
		fixed.tooltip_text = "The name comes from level 1."
		fixed.mouse_filter = Control.MOUSE_FILTER_STOP
		words.add_child(fixed)
	else:
		words.add_child(line(def, "name", title))
	words.add_child(line(def, "model", "Type: Six-pounder, Clemson class..."))
	words.add_child(area(def, "about", "What the player reads about it", 48))


func _build_previous(to: Control, title: String) -> void:
	var things: Array[Dictionary] = [{"key": "", "title": "(a unit of its own)", "group": ""}]
	var all := Battle.units()
	for key: String in all:
		# Only the end of another line, or the one it already follows.
		var follows := all.values().any(func(other: UnitDef) -> bool: return other.previous == key and other != def)
		if key == def.previous or not follows and all[key].base() != def.base():
			things.append({"key": key, "title": all[key].title(), "group": "Units", "icon": all[key].icon})
	titled(to, title, picker(things, def.previous, set_previous)).get_child(0).tooltip_text = "This unit becomes the next level of the one you pick; the player upgrades to it."


func _build_research(to: Control, title: String) -> void:
	var techs: Array[Dictionary] = [{"key": "", "title": "None: available from the start", "group": ""}]
	var all := Library.techs()
	for key: String in all:
		techs.append({"key": key, "title": all[key].name, "icon": all[key].icon, "group": "Technologies"})
	var pick := picker(techs, _unlocked_by(def.id()), set_research)
	pick.tooltip_text = "Written into the technology itself; the Tech screen shows it too. Undo does not bring it back."
	titled(to, title, pick)


func _build_buildings(to: Control, title: String) -> void:
	var things: Array[Dictionary] = []
	for thing in Library.things():
		if thing["key"].begins_with("building:"):
			things.append({"key": thing["key"].trim_prefix("building:"), "title": thing["title"], "icon": thing["icon"], "group": ""})
	keys_row(to, title, def, "buildings", things, "+ Add...", "All of them must stand in a single province")


func _build_conditions(to: Control, title: String) -> void:
	label(to, title, "title")
	for at in def.conditions.size():
		condition_row(to, def.conditions, at, _values)
	button(to, "+ Condition", func() -> void:
		remember()
		def.conditions.append(EventCondition.new())
		changed(true), "Something that must be true before it can be trained: money, a building, a thing to remember...").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _build_effects(to: Control, title: String) -> void:
	label(to, title, "title")
	for at in def.effects.size():
		effect_row(to, def.effects, at, _effect_values, _values)
	button(to, "+ Change a value", func() -> void:
		remember()
		def.effects.append(EventEffect.new())
		changed(true), "Happens every time its training ends").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _build_abilities(to: Control, title: String) -> void:
	keys_row(to, title, def, "abilities", Source.records_of(ArmyLists.ABILITIES), "+ Add...")
	for key: String in def.abilities:
		label(to, "%s: %s" % [MadeLists.title(ArmyLists.ABILITIES, key), MadeLists.value(ArmyLists.ABILITIES, key, "about")], "dim")
	button(to, "Make and change abilities...", func() -> void: open_definitions("unit_abilities", def.abilities[0] if def.abilities else "")).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _build_strength(to: Control, title: String) -> void:
	label(to, title, "title")
	label(to, "Damage one of them does per round. Empty: it cannot hit that class.", "dim")
	var grid := GridContainer.new()
	grid.columns = _armors.size() + 1
	_wide(to).add_child(grid)
	grid.add_child(caption("", 72))
	for key: String in _armors:
		grid.add_child(armor_picture(key))
	for side: Array in [["Attacking", "attacking"], ["Defending", "defending"]]:
		grid.add_child(caption(side[0], 72))
		for key: String in _armors:
			grid.add_child(strength_cell(def, side[1], key, "%s, against %s" % [side[0], _armors[key].name]))


## A place for a table that may be wider than the form: only the table scrolls to the side.
func _wide(to: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	to.add_child(scroll)
	return scroll


func strength_cell(unit_def: UnitDef, side: String, key: String, tip: String) -> LineEdit:
	return cell(unit_def.get(side).get(key, 0.0), tip, 0.5, func(amount: float) -> void: set_strength(unit_def, side, key, amount), 0.0, func() -> String: return "–")


func armor_picture(key: String) -> Control:
	var picture := TextureRect.new()
	picture.texture = _armors[key].icon
	picture.tooltip_text = _armors[key].name
	picture.custom_minimum_size = Vector2(52, 26) * unit
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if picture.texture == null:
		return caption(_armors[key].name.left(7), 52)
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
	made.custom_minimum_size.x = 90 * unit
	return made


func _build_terrains(to: Control, title: String) -> void:
	label(to, title, "title")
	label(to, "Tick where it can go. Grey numbers are the usual ones; type over them to change them on that terrain only.", "dim")
	var grid := GridContainer.new()
	grid.columns = 6
	_wide(to).add_child(grid)
	for words in ["Terrain", "HP", "Armor class", "km/h", "Range", "Strength %"]:
		var head := caption(words)
		head.modulate = Color(1, 1, 1, 0.65)
		grid.add_child(head)
	for key: String in _terrains:
		_terrain_row(grid, key)


func _terrain_row(grid: GridContainer, key: String) -> void:
	var water: bool = _terrains[key]["water"]
	var goes: bool = def.can_enter(key, water)
	var there: UnitTerrain = def.terrains.get(key)
	var tick := CheckBox.new()
	tick.text = _terrains[key]["name"]
	tick.icon = load(_terrains[key]["icon"])
	tick.add_theme_constant_override("icon_max_width", int(20 * unit))
	# The editor paints the icons of pressed buttons blue; a picture keeps its own colors.
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		tick.add_theme_color_override("icon_%s_color" % state, Color.WHITE)
	tick.button_pressed = goes
	tick.toggled.connect(func(on: bool) -> void:
		remember()
		_set_there(key, "enter", UnitTerrain.Enter.AS_USUAL if on == def.goes_usually(key, water) else (UnitTerrain.Enter.YES if on else UnitTerrain.Enter.NO))
		changed(true))
	grid.add_child(tick)
	if not goes:
		for i in 5:
			grid.add_child(caption(""))
		return
	grid.add_child(cell(there.hit_points if there else -1.0, "Hit points on this terrain. Empty: as usual", 1.0,
		func(amount: float) -> void: _set_there(key, "hit_points", amount if amount > 0.0 else -1.0), -1.0, func() -> String: return Source.short(def.hit_points)))
	grid.add_child(_armor_options(there.armor if there else "", _armors[def.armor].name if _armors.has(def.armor) else def.armor,
		func(armor: String) -> void: _set_there(key, "armor", armor)))
	grid.add_child(cell(there.speed if there else -1.0, "Speed on this terrain. Empty: as usual", 1.0,
		func(amount: float) -> void: _set_there(key, "speed", amount), -1.0, func() -> String: return Source.short(def.speed)))
	grid.add_child(cell(there.attack_range if there else -1.0, "Attack range on this terrain in km. Empty: as usual", 0.1,
		func(amount: float) -> void: _set_there(key, "attack_range", amount), -1.0, func() -> String: return Source.short(def.attack_range)))
	grid.add_child(cell(there.strength if there else 0.0, "Added to its strength: 50 = half as much again, -25 = a quarter less", 5.0,
		func(amount: float) -> void: _set_there(key, "strength", maxf(amount, -100.0)), 0.0, func() -> String: return "0"))


## Keeps only what differs from the usual.
func _set_there(key: String, property: String, value: Variant) -> void:
	var there: UnitTerrain = def.terrains.get(key)
	if there == null:
		there = UnitTerrain.new()
		def.terrains[key] = there
	there.set(property, value)
	if there.is_usual():
		def.terrains.erase(key)


## Small number field; the arrow keys change it by step. Empty stands for the value "empty", and shows usual() in grey.
func cell(value: float, tip: String, step: float, picked: Callable, empty := NAN, usual := Callable()) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = "" if value == empty else Source.short(value)
	edit.tooltip_text = tip
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.custom_minimum_size.x = 48 * unit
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
			edit.text = Source.short(now + (step if event.keycode == KEY_UP else -step))
			take.call(edit.text)
			edit.accept_event())
	return edit


func _on_changed(rebuild: bool) -> void:
	super(rebuild)
	for pair in _usual:
		if is_instance_valid(pair[0]):
			pair[0].placeholder_text = pair[1].call()


# --- What follows from it -----------------------------------------------------


func build_facts(box: VBoxContainer) -> void:
	button(box, "▶ Try in the game", func() -> void: play_with("TRY_SCREEN", "army"), "Starts the game with the Army window open").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_build_worth(box)
	label(box, "What the player sees", "title")
	# A small screen of its own, so that the letters stay sharp at every size.
	_stage = SubViewportContainer.new()
	_stage.stretch = true
	_stage.custom_minimum_size.y = 200 * unit
	box.add_child(_stage)
	_screen = SubViewport.new()
	_screen.transparent_bg = true
	_screen.size_2d_override_stretch = true
	_stage.add_child(_screen)
	_stage.resized.connect(_fit_card)
	_frame = PanelContainer.new()
	if ResourceLoader.exists(THEME):
		_frame.theme = load(THEME)
	_frame.theme_type_variation = &"InnerPanel"
	_frame.position = Vector2(4, 4)
	_frame.custom_minimum_size.x = Store.start_value("army_card_width", 330.0)
	_frame.minimum_size_changed.connect(_fit_card.call_deferred)
	_screen.add_child(_frame)
	_card = UnitCard.new()
	_card.terrains = _terrains
	_frame.add_child(_card)
	_card.show_def(def)
	_fit_card.call_deferred()


## The card fills the width of the column, and the column is as high as the card.
func _fit_card() -> void:
	if not is_instance_valid(_stage) or not is_instance_valid(_frame) or _stage.size.x < 10.0:
		return
	_frame.reset_size()
	var wide := _frame.size.x + 8.0
	var high := (_frame.size.y + 8.0) * _stage.size.x / wide
	if absf(_stage.custom_minimum_size.y - high) > 1.0:
		_stage.custom_minimum_size.y = high
	_screen.size_2d_override = Vector2i(roundi(wide), roundi(wide * maxf(_stage.size.y, high) / _stage.size.x))


## What 100 money buys, next to the average of the other units.
func _build_worth(box: VBoxContainer) -> void:
	var mine := worth(def)
	var others := Battle.units().values().filter(func(other: UnitDef) -> bool: return other != def and worth(other)).map(worth)
	if mine.is_empty() or others.is_empty():
		return
	label(box, "For 100 %s" % Values.title_of("money"), "title")
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for words in ["", "This unit", "The others"]:
		var head := caption(words)
		head.modulate = Color(1, 1, 1, 0.65)
		grid.add_child(head)
	for at in 3:
		grid.add_child(caption(["Hit points", "Attack", "Defence"][at], 100))
		grid.add_child(caption(Source.short(mine[at]), 80))
		var total := 0.0
		for other: Array in others:
			total += other[at]
		grid.add_child(caption(Source.short(total / others.size())))


## [hit points, attack, defence] one gets for 100 money; the strengths are the average over all classes. Empty if it costs nothing.
static func worth(unit_def: UnitDef) -> Array:
	var price: float = unit_def.costs.get("money", 0.0) / unit_def.comes
	if price <= 0.0:
		return []
	var classes := maxi(Battle.armors().size(), 1)
	var result := [unit_def.hit_points * 100.0 / price]
	for side: Dictionary in [unit_def.attacking, unit_def.defending]:
		var total := 0.0
		for amount: float in side.values():
			total += amount
		result.append(total / classes / unit_def.reload * 100.0 / price)
	return result
