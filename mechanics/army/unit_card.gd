class_name UnitCard
extends VBoxContainer
## The information card of a unit: requirements, costs, upkeep, strength against armor classes, terrain.
## Everything comes from the unit's file; nothing is written here by hand.

const Values = preload("res://mechanics/events/event_values.gd")
const GOOD := Color("#3f7a35")
const BAD := Color("#a3271c")

var army: Army
## Terrains of the map: key -> {name, water}
var terrains := {}

## Labels of the numbers that turn red: [label, value, amount]
var _paid: Array[Array] = []
var _needs: Array[Array] = []


func _init() -> void:
	add_theme_constant_override("separation", 3)


func show_unit(key: String) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_paid.clear()
	_needs.clear()
	var def: UnitDef = army.defs[key]
	_head(def)
	_title("Production")
	_requirements(key, def)
	_prices("Costs", def.costs, true)
	_text("Production time: %d day%s" % [def.training_days, "" if def.training_days == 1 else "s"])
	_prices("Daily upkeep", def.upkeep, false)
	_title("Strength against armor class")
	_strength(def)
	_title("Terrain properties")
	_terrain(def)
	refresh()


## What there is may have changed: only the colors.
func refresh() -> void:
	for row in _paid:
		_color(row[0], army.have(row[1]) >= row[2])
	for row in _needs:
		_color(row[0], row[1].call() == "")


func _color(label: Label, good: bool) -> void:
	if good:
		label.remove_theme_color_override("font_color")
	else:
		label.add_theme_color_override("font_color", BAD)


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
	words.add_child(_label("%s Lvl. %d" % [def.base().name, def.level()], 12))
	if def.model:
		words.add_child(_label("Type: " + def.model, 8, true))
	var about := _label(def.about, 8, true)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(about)


func _requirements(key: String, def: UnitDef) -> void:
	var tech := army.research.unlocked_by("unit:" + key) if army.research else ""
	if tech:
		var line := _text("• Research: " + tech)
		_needs.append([line, army.why_locked.bind(key)])
	if def.buildings:
		var line := _text("• In a single province: " + ", ".join(def.buildings.map(func(type: String) -> String: return TechLibrary.title_of("building:" + type))))
		_needs.append([line, army.why_no_buildings.bind(key)])


func _prices(title: String, prices: Dictionary, one_time: bool) -> void:
	if prices.is_empty():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var head := _label(title + ":", 8)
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
	for side: Array in [["Attacking", def.attacking], ["Defending", def.defending]]:
		grid.add_child(_label(side[0], 8, true))
		for key: String in armors:
			var amount: float = side[1].get(key, 0.0)
			_cell(grid, short(amount) if amount > 0.0 else "–")
	if def.attack_range > 0.0:
		_text("Attack range: %s km" % short(def.attack_range)).add_theme_color_override("font_color", GOOD)


## Terrains where the unit is the same share a line.
func _terrain(def: UnitDef) -> void:
	var armors := Battle.armors()
	var lines := {}
	for key: String in terrains:
		if def.can_enter(key, terrains[key]["water"]):
			var line := [def.hit_points_in(key), def.armor_in(key), def.speed_in(key), def.strength_in(key)]
			lines.get_or_add(line, []).append(terrains[key]["name"])
	if lines.is_empty():
		lines[[def.hit_points, def.armor, def.speed, 0.0]] = ["Everywhere"]
	var grid := _grid(5)
	for title in ["Terrain", "HP", "Armor class", "Speed", "Strength"]:
		var head := _label(title, 8, true)
		if title != "Terrain":
			head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(head)
	for line: Array in lines:
		var names := _label(", ".join(lines[line]), 8)
		names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		names.custom_minimum_size.x = 112
		grid.add_child(names)
		_cell(grid, short(line[0]))
		_cell(grid, armors[line[1]].name if armors.has(line[1]) else "–")
		_cell(grid, "%s km/h" % short(line[2]))
		var bonus: float = line[3]
		var words := _cell(grid, "%s%s%%" % ["+" if bonus > 0.0 else "−", short(absf(bonus))] if bonus else "–")
		if bonus:
			words.add_theme_color_override("font_color", GOOD if bonus > 0.0 else BAD)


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
