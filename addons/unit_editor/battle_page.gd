@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "Battles" page: two armies, a place and circumstances. The battle is fought many times; one of them can be watched round
## by round. Battles worth looking at again are kept, with the result they should have.

const Source = preload("unit_source.gd")
const View = preload("battle_view.gd")
const Values = preload("res://mechanics/events/event_values.gd")
const TIMES := 500
const SIDES := ["Attacker", "Defender"]

## The armies: [{key: number}, {key: number}]
var armies: Array[Dictionary] = [{}, {}]
var terrain := ""
var circumstances: Array = []
## Opens a unit on the page "Units".
var open := Callable()

var _units := {}
## Key -> {name, water, icon}
var _terrains := {}
var _setup: VBoxContainer
var _right: VBoxContainer
var _outcome: VBoxContainer
var _view: View
var _round: HSlider
var _telling: Label
var _seed := 1
var _playing := false
var _result := {}


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "battle_circumstances"


func _build(into: Control) -> void:
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	into.add_child(split)
	_setup = _column(split, 330)
	_right = _column(split, 330)


func _column(parent: Control, least: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.x = least * unit
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(column)
	return column


func refresh() -> void:
	if not is_node_ready():
		return
	_units = Battle.units()
	_terrains = Source.map_terrains()
	if terrain and not _terrains.has(terrain):
		terrain = ""
	circumstances = circumstances.filter(func(key: String) -> bool: return MadeLists.has(ArmyLists.CIRCUMSTANCES, key))
	for army in armies:
		for key: String in army.keys():
			if not _units.has(key):
				army.erase(key)
	if armies[0].is_empty() and armies[1].is_empty() and _units.size() > 1:
		armies[0][_units.keys()[0]] = 10
		armies[1][_units.keys()[1]] = 10
	_show_setup()
	clear(_right)
	_outcome = VBoxContainer.new()
	_right.add_child(_outcome)
	if _units:
		_build_watch(_right)
	_show_outcome()


# --- The armies ---------------------------------------------------------------


func _show_setup() -> void:
	clear(_setup)
	if _units.is_empty():
		label(_setup, "Add units first, on the page Units.")
		return
	var names := ["Anywhere"]
	names.append_array(_terrains.values().map(func(info: Dictionary) -> String: return info["name"]))
	titled(_setup, "Where", options(names, _terrains.keys().find(terrain) + 1, func(at: int) -> void:
		terrain = "" if at == 0 else _terrains.keys()[at - 1]
		_show_outcome()))
	var ticks := HFlowContainer.new()
	for key: String in MadeLists.records(ArmyLists.CIRCUMSTANCES):
		var tick := CheckBox.new()
		tick.text = MadeLists.title(ArmyLists.CIRCUMSTANCES, key)
		tick.button_pressed = key in circumstances
		tick.toggled.connect(func(on: bool) -> void:
			circumstances.erase(key)
			if on:
				circumstances.append(key)
			_show_outcome())
		ticks.add_child(tick)
	button(ticks, "Change...", func() -> void: open_definitions("battle_circumstances")).flat = true
	titled(_setup, "Circumstances", ticks)
	var actions := HFlowContainer.new()
	_setup.add_child(actions)
	button(actions, "Swap sides", func() -> void:
		armies.reverse()
		_show_setup.call_deferred()
		_show_outcome())
	button(actions, "Same price", same_price, "Changes the number of defenders until both armies cost the same money")
	button(actions, "Make it even", make_even, "Changes the number of defenders until both sides win as often")
	button(actions, "Clear", func() -> void:
		for army in armies:
			army.clear()
		_show_setup.call_deferred()
		_show_outcome())
	var grid := GridContainer.new()
	grid.columns = 4
	_setup.add_child(grid)
	for words in ["", "", SIDES[0], SIDES[1]]:
		var head := caption(words)
		if words:
			head.add_theme_color_override("font_color", View.COLORS[SIDES.find(words)])
		grid.add_child(head)
	for key: String in _units:
		var picture := TextureRect.new()
		picture.texture = _units[key].icon
		picture.custom_minimum_size = Vector2(24, 24) * unit
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		grid.add_child(picture)
		var name_button := button(grid, _units[key].title(), func() -> void: open.call(key), "Open this unit")
		name_button.flat = true
		name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_button.clip_text = true
		name_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for side in 2:
			grid.add_child(number_box(armies[side].get(key, 0), 0, 1000, 1, func(value: float) -> void:
				if value > 0:
					armies[side][key] = int(value)
				else:
					armies[side].erase(key)
				_show_outcome()))
	_show_kept(_setup)


func price_of(army: Dictionary, value := "money") -> float:
	var total := 0.0
	for key: String in army:
		total += _units[key].costs.get(value, 0.0) / _units[key].comes * army[key]
	return total


static func _times(army: Dictionary, by: float) -> Dictionary:
	var result := {}
	for key: String in army:
		result[key] = maxi(roundi(army[key] * by), 1)
	return result


func same_price() -> void:
	if price_of(armies[0]) > 0.0 and price_of(armies[1]) > 0.0:
		armies[1] = _times(armies[1], price_of(armies[0]) / price_of(armies[1]))
	refresh()


## Looks for the number of defenders with which both sides win as often. If even the smallest change jumps over it, the nearest.
func make_even() -> void:
	var there := in_battle()
	if there[0].is_empty() or there[1].is_empty():
		return
	var low := 0.02
	var high := 50.0
	var best := armies[1]
	var off := INF
	for step in 14:
		var middle := sqrt(low * high)
		var tried := _times(armies[1], middle)
		var fighting := _times(there[1], middle)
		var result := Battle.chances(there[0], fighting, terrain, _units, _rules(), 200)
		var ahead: float = result["attacker"] - result["defender"]
		if absf(ahead) < off:
			off = absf(ahead)
			best = tried
		if ahead > 0.0:
			low = middle
		else:
			high = middle
	armies[1] = best
	refresh()


## The armies without the units that cannot enter the terrain.
func in_battle() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{}, {}]
	for i in 2:
		for key: String in armies[i]:
			if terrain == "" or _units[key].can_enter(terrain, _terrains[terrain]["water"]):
				result[i][key] = armies[i][key]
	return result


func _rules() -> Dictionary:
	var with := Source.rules()
	with["circumstances"] = circumstances
	return with


# --- How it ends --------------------------------------------------------------


func _show_outcome() -> void:
	if not is_instance_valid(_outcome):
		return
	clear(_outcome)
	_result = {}
	var fighting := in_battle()
	if _units.is_empty() or armies[0].is_empty() or armies[1].is_empty():
		label(_outcome, "Give both sides at least one unit.", "dim")
		_tell_one()
		return
	var left_out := {}
	for i in 2:
		for key: String in armies[i]:
			if not fighting[i].has(key):
				left_out[_units[key].title()] = true
	if left_out:
		label(_outcome, "⚠ Cannot enter %s and stays out: %s" % [_terrains[terrain]["name"], ", ".join(left_out.keys())], "warning")
	if fighting[0].is_empty() or fighting[1].is_empty():
		_tell_one()
		return
	var result := Battle.chances(fighting[0], fighting[1], terrain, _units, _rules(), TIMES)
	_result = result
	var verdict := "Attacker wins %d%%, defender %d%%" % [roundi(result["attacker"] * 100), roundi(result["defender"] * 100)]
	if result["nobody"] > 0.004:
		verdict += ", nobody %d%%" % roundi(result["nobody"] * 100)
	label(_outcome, verdict + ". About %d rounds." % roundi(result["rounds"])).add_theme_font_size_override("font_size", roundi(17 * unit))
	_bar([[result["attacker"], View.COLORS[0], SIDES[0]], [result["nobody"], Color("#777777"), "Nobody"], [result["defender"], View.COLORS[1], SIDES[1]]], 24)
	var parts := []
	var words := PackedStringArray()
	for key: String in MadeLists.records(ArmyLists.ENDINGS):
		var share: float = result["endings"].get(key, 0.0)
		if share > 0.0:
			parts.append([share, MadeLists.value(ArmyLists.ENDINGS, key, "color"), MadeLists.title(ArmyLists.ENDINGS, key)])
			words.append("%s %d%%" % [MadeLists.title(ArmyLists.ENDINGS, key), roundi(share * 100)])
	_bar(parts, 8)
	label(_outcome, " · ".join(words), "dim")
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", roundi(14 * unit))
	_outcome.add_child(both)
	for i in 2:
		var lines := PackedStringArray()
		for key: String in fighting[i]:
			lines.append("%s: loses %s of %d" % [_units[key].title(), Source.short(result["losses"][i].get(key, 0.0)), fighting[i][key]])
		lines.append("Costs %d %s, %d %s" % [price_of(fighting[i]), Values.title_of("money"), price_of(fighting[i], "workers"), Values.title_of("workers")])
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		both.add_child(column)
		label(column, SIDES[i]).add_theme_color_override("font_color", View.COLORS[i])
		label(column, "\n".join(lines))
	_tell_one()


## parts: [[share, color, name], ...]
func _bar(parts: Array, high: float) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	bar.custom_minimum_size.y = high * unit
	_outcome.add_child(bar)
	for part: Array in parts:
		if part[0] > 0.0:
			var piece := ColorRect.new()
			piece.color = part[1]
			piece.tooltip_text = "%s: %d%%" % [part[2], roundi(part[0] * 100)]
			piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			piece.size_flags_stretch_ratio = part[0]
			bar.add_child(piece)


# --- One battle, round by round -----------------------------------------------


func _build_watch(to: Control) -> void:
	label(to, "Watch one battle", "title")
	var row := HFlowContainer.new()
	to.add_child(row)
	button(row, "▶ Play", play)
	button(row, "Another one", func() -> void:
		_seed += 1
		_tell_one(), "The same armies with other luck")
	_round = HSlider.new()
	_round.custom_minimum_size.x = 160 * unit
	_round.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_round.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_round.scrollable = false
	_round.value_changed.connect(func(value: float) -> void:
		_view.at_round = int(value)
		_describe())
	row.add_child(_round)
	_telling = label(to, "", "dim")
	_view = View.new()
	_view.unit = unit
	_view.units = _units
	to.add_child(_view)


func _tell_one() -> void:
	if not is_instance_valid(_view):
		return
	var story := []
	var fighting := in_battle() if _units else [{}, {}]
	if fighting[0] and fighting[1]:
		var random := RandomNumberGenerator.new()
		random.seed = _seed
		_view.set_meta("end", Battle.fight(fighting[0], fighting[1], terrain, _units, _rules(), random, story))
	_view.show_story(story)
	_round.max_value = maxi(story.size() - 1, 0)
	_round.editable = not story.is_empty()
	_round.set_value_no_signal(0)
	_describe()


func _describe() -> void:
	if _view.story.is_empty():
		_telling.text = ""
		return
	var last := _view.story.size() - 1
	_telling.text = "Before the battle" if _view.at_round == 0 else "Round %d of %d" % [_view.at_round, last]
	if _view.at_round == last:
		var end: Dictionary = _view.get_meta("end")
		var ending := MadeLists.title(ArmyLists.ENDINGS, Battle.ending(end)) if Battle.ending(end) else ""
		_telling.text += ". %s%s" % ["Nobody wins" if end["winner"] < 0 else SIDES[end["winner"]] + " wins", ": " + ending if ending and end["winner"] >= 0 else ""]


func play() -> void:
	if _playing or _view.story.is_empty():
		return
	_playing = true
	_round.value = 0
	_describe()
	while is_instance_valid(_view) and is_visible_in_tree():
		await get_tree().create_timer(0.45).timeout
		if not is_instance_valid(_view) or _view.at_round >= _view.story.size() - 1:
			break
		_round.value = _view.at_round + 1
	_playing = false


# --- Kept battles -------------------------------------------------------------


func _show_kept(to: Control) -> void:
	label(to, "Kept battles", "title")
	label(to, "Keep a battle with the result it has now; after every change you see here whether it still ends like that.", "dim")
	var row := HBoxContainer.new()
	to.add_child(row)
	var naming := LineEdit.new()
	naming.placeholder_text = "Name: Riders against cannons..."
	naming.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	naming.text_submitted.connect(keep_battle)
	row.add_child(naming)
	button(row, "Keep this one", func() -> void: keep_battle(naming.text))
	for key: String in MadeLists.records(Source.BATTLES):
		var kept := MadeLists.record(Source.BATTLES, key)
		var line := HBoxContainer.new()
		to.add_child(line)
		var want: float = MadeLists.value(Source.BATTLES, key, "want")
		var share := share_of(kept)
		var fine: bool = share >= 0.0 and absf(share * 100.0 - want) <= MadeLists.value(Source.BATTLES, key, "close")
		var words := "%s %s: the attacker wins %s, wanted %d%%" % ["✓" if fine else "✗", MadeLists.title(Source.BATTLES, key), "%d%%" % roundi(share * 100) if share >= 0.0 else "— (a unit is gone)", roundi(want)]
		label(line, words, "" if fine else "warning").size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button(line, "Open", open_battle.bind(key))
		button(line, "⋯", func() -> void: open_definitions("kept_battles", key), "What the result should be")
		button(line, "×", forget_battle.bind(key), "Do not keep it any more")


## How often the attacker wins a kept battle; -1 if a unit of it is gone.
func share_of(kept: Dictionary) -> float:
	for side in ["attacker", "defender"]:
		if kept.get(side, {}).is_empty() or not _units.has_all(kept[side].keys()):
			return -1.0
	var with := Source.rules()
	with["circumstances"] = kept.get("circumstances", []).filter(func(key: String) -> bool: return MadeLists.has(ArmyLists.CIRCUMSTANCES, key))
	return Battle.chances(kept["attacker"], kept["defender"], kept.get("terrain", ""), _units, with, 200)["attacker"]


func keep_battle(title: String) -> void:
	var fighting := in_battle()
	if title.strip_edges() == "" or fighting[0].is_empty() or fighting[1].is_empty():
		return
	var made := {"name": title.strip_edges(), "attacker": fighting[0], "defender": fighting[1], "terrain": terrain, "circumstances": circumstances.duplicate()}
	made["want"] = float(roundi(share_of(made) * 100.0))
	var list := _kept_file()
	var base := plain(title) if plain(title) else "battle"
	var key := base
	var number := 2
	while list.records.has(key):
		key = "%s_%d" % [base, number]
		number += 1
	list.records[key] = made
	_save_kept(list)


func open_battle(key: String) -> void:
	var kept := MadeLists.record(Source.BATTLES, key)
	armies = [kept["attacker"].duplicate(), kept["defender"].duplicate()]
	terrain = kept.get("terrain", "")
	circumstances = kept.get("circumstances", []).duplicate()
	refresh()


func forget_battle(key: String) -> void:
	var list := _kept_file()
	list.records.erase(key)
	_save_kept(list)


func _kept_file() -> DefinitionList:
	var file: String = Source.BATTLES["file"]
	if MadeLists.file(file) == null:
		MadeLists.keep(file, DefinitionList.new())
	return MadeLists.file(file)


func _save_kept(list: DefinitionList) -> void:
	DirAccess.make_dir_recursive_absolute(MadeLists.FOLDER)
	var path := MadeLists.path_of(Source.BATTLES["file"])
	ResourceSaver.save(list, path)
	if list.resource_path != path:
		list.take_over_path(path)
		scan()
	refresh.call_deferred()
