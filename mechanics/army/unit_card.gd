@tool
class_name UnitCard
extends VBoxContainer
## The information card of a unit: requirements, costs, upkeep, strength against armor classes, terrain.
## Everything comes from the unit's file; the parts, words and colors from Units > Definitions.

const Values = preload("res://mechanics/events/event_values.gd")

var army: Army
## Terrains of the map: key -> {name, water, icon}
var terrains := {}

## Labels of the numbers that turn red: [label, value, amount]
var _paid: Array[Array] = []
var _needs: Array[Array] = []


func _init() -> void:
	add_theme_constant_override("separation", 3)


func show_unit(key: String) -> void:
	show_def(army.defs[key])


## Without an army (in the editor) nothing turns red.
func show_def(def: UnitDef) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_paid.clear()
	_needs.clear()
	_head(def)
	for section: String in MadeLists.records(ArmyLists.SECTIONS):
		if not MadeLists.value(ArmyLists.SECTIONS, section, "shown"):
			continue
		var before := get_child_count()
		_title(MadeLists.title(ArmyLists.SECTIONS, section))
		match section:
			"production":
				_requirements(def.id(), def)
				_prices(ArmyLists.text("costs"), def.costs, true)
				_text(ArmyLists.text("time", {"days": ArmyLists.days(def.training_days)}))
				if def.comes > 1:
					_text(ArmyLists.text("comes", {"count": def.comes}))
				if def.most > 0:
					_text(ArmyLists.text("most", {"count": def.most}))
				_prices(ArmyLists.text("upkeep"), def.upkeep, false)
			"strength":
				_strength(def)
			"abilities":
				_abilities(def)
			"battle":
				_battle(def)
			"terrain":
				_terrain(def)
			"own":
				for text in def.shown_fields():
					_text(text)
		# A title with nothing below it: the line and the title go again.
		if get_child_count() == before + 2:
			for i in 2:
				var last := get_child(-1)
				remove_child(last)
				last.queue_free()
	refresh()


## What there is may have changed: only the colors.
func refresh() -> void:
	if army == null:
		return
	for row in _paid:
		_color(row[0], army.have(row[1]) >= row[2])
	for row in _needs:
		_color(row[0], row[1].call() == "")


func _color(label: Label, good: bool) -> void:
	if good:
		label.remove_theme_color_override("font_color")
	else:
		label.add_theme_color_override("font_color", ArmyLists.color("bad"))


func _head(def: UnitDef) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"Slot"
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.add_child(_picture(def.icon, Vector2(52, 44)))
	row.add_child(frame)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	words.add_child(_label(ArmyLists.text("level", {"name": def.base().name, "level": def.level()}), 12))
	if def.model:
		words.add_child(_label(ArmyLists.text("model", {"model": def.model}), 8, true))
	var about := _label(def.about, 8, true)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(about)


func _requirements(key: String, def: UnitDef) -> void:
	var tech := army.research.unlocked_by("unit:" + key) if army and army.research else "" if army else _tech_for("unit:" + key)
	if tech:
		var line := _text(ArmyLists.text("research", {"tech": tech}))
		if army:
			_needs.append([line, army.why_locked.bind(key)])
	if def.buildings:
		var line := _text(ArmyLists.text("buildings", {"buildings": ", ".join(def.buildings.map(func(type: String) -> String: return TechLibrary.title_of("building:" + type)))}))
		if army:
			_needs.append([line, army.why_no_buildings.bind(key)])
	for condition in def.conditions:
		if condition:
			var line := _text(ArmyLists.text("condition", {"condition": Values.condition_text(condition)}))
			if army:
				_needs.append([line, func() -> String: return "" if army.is_true(condition) else "no"])


## Name of the technology that unlocks it, read from the files.
static func _tech_for(thing: String) -> String:
	for tech: TechDef in TechLibrary.techs().values():
		if tech.unlocks.has(thing):
			return tech.name
	return ""


func _prices(title: String, prices: Dictionary, one_time: bool) -> void:
	if prices.is_empty():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var head := _label(title, 8)
	head.custom_minimum_size.x = 52
	row.add_child(head)
	for value: String in Values.in_order(prices):
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		box.tooltip_text = Values.title_of(value)
		row.add_child(box)
		var icon := Values.icon_of(value)
		if icon:
			var picture := _picture(icon, Vector2(24, 14))
			box.add_child(picture)
		else:
			box.add_child(_label(Values.title_of(value), 8, true))
		var amount := _label(short(prices[value]), 8)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(amount)
		if one_time:
			_paid.append([amount, value, prices[value]])


func _strength(def: UnitDef) -> void:
	var armors := Battle.armors()
	var grid := _grid(armors.size() + 1)
	grid.add_child(_label("", 8))
	for key: String in armors:
		var cell: Control
		if armors[key].icon:
			cell = _picture(armors[key].icon, Vector2(26, 13))
		else:
			cell = _label(armors[key].name, 8, true)
		cell.tooltip_text = armors[key].name
		grid.add_child(cell)
	for side: Array in [[ArmyLists.text("attacking"), def.attacking], [ArmyLists.text("defending"), def.defending]]:
		grid.add_child(_label(side[0], 8, true))
		for key: String in armors:
			var amount: float = side[1].get(key, 0.0)
			_cell(grid, short(amount) if amount > 0.0 else "–")
	if def.attack_range > 0.0:
		_text(ArmyLists.text("range", {"km": short(def.attack_range)})).add_theme_color_override("font_color", ArmyLists.color("good"))


func _abilities(def: UnitDef) -> void:
	for key in def.abilities:
		if not MadeLists.has(ArmyLists.ABILITIES, key):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		add_child(row)
		var icon := MadeLists.picture(ArmyLists.ABILITIES, key)
		if icon:
			row.add_child(_picture(icon, Vector2(14, 14)))
		row.add_child(_label(MadeLists.title(ArmyLists.ABILITIES, key), 8))
		var about := _label(MadeLists.value(ArmyLists.ABILITIES, key, "about"), 8, true)
		about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(about)


## Only what is not as usual: how it aims and moves, how often it hits.
func _battle(def: UnitDef) -> void:
	var usual := UnitDef.new()
	for pair: Array in [["aims", ArmyLists.AIMS], ["manner", ArmyLists.MANNERS]]:
		if def.get(pair[0]) != usual.get(pair[0]) and MadeLists.has(pair[1], def.get(pair[0])):
			_text(MadeLists.title(pair[1], def.get(pair[0])))
	if def.reload > 1:
		_text(ArmyLists.text("reload", {"rounds": def.reload}))
	if def.ammo > 0:
		_text(ArmyLists.text("ammo", {"shots": def.ammo}))
	if def.nerve > 0.0:
		_text(ArmyLists.text("nerve", {"health": short(def.nerve)}))


## Every terrain of the map on its own line; those it cannot enter are faded.
func _terrain(def: UnitDef) -> void:
	var armors := Battle.armors()
	var grid := _grid(5)
	for title in ["terrain", "hit_points", "armor", "speed", "strength"]:
		var head := _label(ArmyLists.text(title), 8, true)
		if title != "terrain":
			head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(head)
	for key: String in terrains:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.add_child(_picture(load(terrains[key]["icon"]), Vector2(14, 14)))
		row.add_child(_label(terrains[key]["name"], 8))
		grid.add_child(row)
		if not def.can_enter(key, terrains[key]["water"]):
			row.modulate.a = 0.5
			for text in ["–", ArmyLists.text("cannot_enter"), "–", "–"]:
				_cell(grid, text).modulate.a = 0.5
			continue
		var armor := def.armor_in(key)
		_cell(grid, short(def.hit_points_in(key)))
		_cell(grid, armors[armor].name if armors.has(armor) else "–")
		_cell(grid, ArmyLists.text("speed_value", {"speed": short(def.speed_in(key))}))
		var bonus := def.strength_in(key)
		var words := _cell(grid, "%s%s%%" % ["+" if bonus > 0.0 else "−", short(absf(bonus))] if bonus else "–")
		if bonus:
			words.add_theme_color_override("font_color", ArmyLists.color("good" if bonus > 0.0 else "bad"))


# --- Small parts --------------------------------------------------------------


func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 1)
	add_child(grid)
	return grid


func _cell(grid: GridContainer, text: String) -> Label:
	var label := _label(text, 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(label)
	return label


func _title(text: String) -> void:
	add_child(HSeparator.new())
	add_child(_label(text, 9))


func _text(text: String) -> Label:
	var label := _label(text, 8)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label


func _picture(texture: Texture2D, side: Vector2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.custom_minimum_size = side
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return picture


static func _label(text: String, font_size: int, muted := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	if muted:
		label.theme_type_variation = &"Muted"
	return label


static func short(number: float) -> String:
	return String.num(number, 2).trim_suffix(".0")
