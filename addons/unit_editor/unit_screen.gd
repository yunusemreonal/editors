@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "Units" screen. Units on the left; on the right the selected one, a battlefield to try battles on, and a table of all units.
## Every unit is one file in res://mechanics/army/units/; changes are saved right away.

const UnitDef = preload("res://mechanics/army/defs/unit_def.gd")
const Battle = preload("res://mechanics/army/battle.gd")
const Library = preload("res://mechanics/research/tech_library.gd")
const Values = preload("res://mechanics/events/event_values.gd")
const MapData = preload("res://addons/map_workshop/map_data.gd")
const KINDS := ["Infantry", "Cavalry", "Artillery"]
const ITEMS := "res://mechanics/factory/items/"
const MAPS := "res://maps/"
const TIMES := 500
const SIDES := ["Attacker", "Defender"]
const SIDE_COLORS := [Color("#d9803f"), Color("#5f9ad1")]

## The armies on the battlefield: [{key: number}, {key: number}]
var armies: Array[Dictionary] = [{}, {}]
var terrain := ""

var _units := {}
var _terrains := {}
var _list: VBoxContainer
var _new_name: LineEdit
var _tabs: TabContainer
var _form: VBoxContainer
var _field: VBoxContainer
var _outcome: VBoxContainer
var _table: VBoxContainer
var _same_money := true


func folder() -> String:
	return Battle.UNITS


func is_mine(file: Resource) -> bool:
	return file is UnitDef


func make_new(title: String) -> Resource:
	var made := UnitDef.new()
	made.name = title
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
	row.add_child(_tabs)
	_form = _tab("Unit")
	_field = _tab("Battlefield")
	_table = _tab("Against each other")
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


## Land terrains of the project's map: key -> name. Without a map: the usual ones of the Map Workshop.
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
		if MapData.look(source[key], "ground") == MapData.Ground.LAND:
			result[key] = str(source[key].get("name", key))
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
	var by := _unlocked_by(key)
	return "The technology \"%s\" unlocks it." % by if by else ""


func _unlocked_by(key: String) -> String:
	for tech: Resource in Library.techs().values():
		if tech.unlocks.has("unit:" + key):
			return tech.name
	return ""


func _on_changed(rebuild: bool) -> void:
	_fill_list()
	if rebuild:
		_fill_tab.call_deferred()


func _fill_list() -> void:
	clear(_list)
	for key: String in _units:
		var thing: Resource = _units[key]
		var made := button(_list, thing.name, func() -> void:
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
		made.button_pressed = def == thing


static func problem_of(thing: Resource) -> String:
	if thing.attack <= 0.0:
		return "It does no damage."
	if thing.items.has(null):
		return "An item it costs was deleted."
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


# --- Unit ---------------------------------------------------------------------


func _build_form() -> void:
	clear(_form)
	if def == null:
		label(_form, "Add your first unit on the left.")
		return
	head_row(_form)
	var top := HBoxContainer.new()
	_form.add_child(top)
	top.add_child(picture_slot())
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	var naming := HBoxContainer.new()
	words.add_child(naming)
	naming.add_child(line(def, "name", "Name"))
	naming.add_child(options(KINDS, def.kind, func(at: int) -> void:
		remember()
		def.kind = at
		changed()))
	words.add_child(area(def, "about", "What the player reads about it", 42))
	var by := _unlocked_by(def.id())
	label(_form, "Unlocked by the technology \"%s\"." % by if by else "Available from the start. To lock it, add it to a technology in the Tech screen.", "dim")

	label(_form, "In battle", "title")
	var fight := HFlowContainer.new()
	fight.add_theme_constant_override("h_separation", roundi(18 * unit))
	_form.add_child(fight)
	fight.add_child(_number_with_tip("attack", 0, 1000, 0.5, "Attack", "", "Damage one of them does per round"))
	fight.add_child(_number_with_tip("health", 1, 10000, 1, "Health", "", "Damage one of them can take"))
	fight.add_child(_number_with_tip("defense", 0, 0.9, 0.01, "Defense", "", "Share of the damage it does not feel: 0.2 = 20%"))
	fight.add_child(_number_with_tip("reach", 0, 10, 1, "Shoots", "rounds before contact", "0: fights only up close"))
	label(_form, "Damage is multiplied by", "title")
	var against := HFlowContainer.new()
	against.add_theme_constant_override("h_separation", roundi(18 * unit))
	_form.add_child(against)
	for i in KINDS.size():
		against.add_child(number(def, ["against_infantry", "against_cavalry", "against_artillery"][i], 0, 5, 0.05, "against " + KINDS[i].to_lower(), "", 110))
	for key: String in _terrains:
		var row := HBoxContainer.new()
		row.add_child(caption("in " + _terrains[key].to_lower(), 110))
		row.add_child(number_box(def.terrain.get(key, 1.0), 0, 5, 0.05, func(value: float) -> void:
			remember()
			if is_equal_approx(value, 1.0):
				def.terrain.erase(key)
			else:
				def.terrain[key] = value
			changed()))
		against.add_child(row)

	label(_form, "Cost", "title")
	var price := HFlowContainer.new()
	price.add_theme_constant_override("h_separation", roundi(18 * unit))
	_form.add_child(price)
	price.add_child(number(def, "cost", 0, 100000, 1, Values.title_of("money")))
	price.add_child(_number_with_tip("men", 0, 100000, 1, "Men", "", "Taken from the workers; they come back when it is dismissed"))
	price.add_child(number(def, "training_days", 1, 365, 1, "Training", "days"))
	price.add_child(number(def, "upkeep", 0, 1000, 0.1, "Upkeep", "per day"))
	for item: Resource in def.items:
		_item_row(item)
	button(_form, "+ Item from the factories", _add_item).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _number_with_tip(key: String, low: float, high: float, step: float, before: String, after: String, tip: String) -> Control:
	var row := number(def, key, low, high, step, before, after)
	for child in row.get_children():
		child.tooltip_text = tip
		child.mouse_filter = Control.MOUSE_FILTER_STOP
	return row


static func _items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if DirAccess.dir_exists_absolute(ITEMS):
		for file in DirAccess.get_files_at(ITEMS):
			if file.get_extension() == "tres":
				var item := load(ITEMS + file)
				result.append({"key": ITEMS + file, "title": item.name, "icon": item.icon, "group": "Items"})
	return result


func _add_item() -> void:
	for item in _items():
		var file := load(item["key"])
		if not def.items.has(file):
			remember()
			def.items[file] = 5
			changed(true)
			return


func _item_row(item: Resource) -> void:
	var row := HBoxContainer.new()
	_form.add_child(row)
	row.add_child(picker(_items(), item.resource_path if item else "", func(path: String) -> void:
		var fresh := load(path)
		if def.items.has(fresh):
			_build_form.call_deferred()
			return
		remember()
		var count: int = def.items[item]
		def.items.erase(item)
		def.items[fresh] = count
		changed(true)))
	row.add_child(number_box(def.items[item], 1, 10000, 1, func(value: float) -> void:
		remember()
		def.items[item] = int(value)
		changed()))
	button(row, "×", func() -> void:
		remember()
		def.items.erase(item)
		changed(true), "Remove")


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
	names.append_array(_terrains.values())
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
	label(_field, "The rules (luck, the defender's advantage, when a side runs away) are in the Battle group of res://game/values.gd.", "dim")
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
		var name_label := caption(_units[key].name, 76)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.tooltip_text = _units[key].name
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
	var result := Battle.chances(armies[0], armies[1], terrain, _units, rules(), TIMES)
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
		for key: String in armies[i]:
			money += _units[key].cost * armies[i][key]
			men += _units[key].men * armies[i][key]
			lines.append("%s: loses %s of %d" % [_units[key].name, _short(result["losses"][i].get(key, 0.0)), armies[i][key]])
		lines.append("Worth %d %s, %d men" % [money, Values.title_of("money"), men])
		var words := label(both, "\n".join(lines))
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL


static func _short(value: float) -> String:
	return String.num(value, 1).trim_suffix(".0")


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
	top.add_child(caption(Values.title_of("money") + " only; items and men are not counted." if _same_money else ""))
	label(_table, "How often the unit on the left wins when it attacks the one above. Green: strong, red: weak.", "dim")
	var grid := GridContainer.new()
	grid.columns = _units.size() + 1
	_table.add_child(grid)
	grid.add_child(caption(""))
	for key: String in _units:
		var head := caption(_units[key].name, 62)
		head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		head.tooltip_text = _units[key].name
		head.mouse_filter = Control.MOUSE_FILTER_STOP
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(head)
	var with := rules()
	# Enough money for about ten of the dearest unit.
	var purse := 1
	for thing: Resource in _units.values():
		purse = maxi(purse, thing.cost * 10)
	var strength := {}
	for row: String in _units:
		grid.add_child(caption(_units[row].name))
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
			label(_table, "⚠ %s beats almost everything; nobody needs another unit." % _units[key].name, "warning")
		elif strength[key] < 0.1:
			label(_table, "⚠ %s loses to almost everything as an attacker." % _units[key].name, "warning")


func _count_for(key: String, purse: int) -> int:
	return maxi(roundi(purse / float(maxi(_units[key].cost, 1))), 1) if _same_money else 10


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
