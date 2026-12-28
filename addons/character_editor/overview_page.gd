@tool
extends "res://addons/value_rows/value_screen.gd"
## The "Who is where" page: the day of everybody below each other, and who meets at the chosen hour.

const Source = preload("character_source.gd")
const DayScreen = preload("day_screen.gd")
const DayBar = preload("day_bar.gd")
const DayLook = preload("day_look.gd")
const DayPicker = preload("day_picker.gd")
const PlaceList = preload("place_list.gd")
const PlaceMap = preload("place_map.gd")

var open := Callable()
var look := DayLook.new()
var _days: DayPicker
var _rows: VBoxContainer
var _bars: Array[DayBar] = []
var _colors := {}
var _map: PlaceMap
var _scene_picker: OptionButton
var _scenes: PackedStringArray
var _words: Label
var _playing := false


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "weekdays"


func _build(into: Control) -> void:
	var column := VBoxContainer.new()
	into.add_child(column)
	var top := HFlowContainer.new()
	column.add_child(top)
	button(top, "▶", func() -> void: _playing = not _playing, "Lets the day pass")
	_days = DayPicker.new(look, unit)
	_days.picked.connect(show_now)
	_days.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_days)
	var split := VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(split)
	_rows = _column(split, 300)
	var below := HSplitContainer.new()
	below.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(below)
	_map = PlaceMap.new()
	_map.unit = unit
	_map.custom_minimum_size = Vector2(260, 180) * unit
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.size_flags_stretch_ratio = 1.6
	below.add_child(_map)
	var side := _column(below, 180)
	_scene_picker = options([], 0, func(at: int) -> void:
		_map.show_scene(_scenes[at])
		show_now())
	side.add_child(_scene_picker)
	_words = label(side, "")


func refresh() -> void:
	if not is_visible_in_tree():
		return
	read_values()
	look.values = values
	_scenes = PlaceList.scenes()
	_scene_picker.clear()
	for file in _scenes:
		_scene_picker.add_item(file.get_file().get_basename())
	_scene_picker.visible = _scenes.size() > 1
	_map.show_scene(_map.file if _map.file in _scenes else _scenes[0] if _scenes else "")
	clear(_rows)
	_bars.clear()
	for who: CharacterDef in CharacterDef.all().values():
		if who.plans.is_empty():
			continue
		var row := HBoxContainer.new()
		_rows.add_child(row)
		var name := button(row, who.name, func() -> void: open.call(who.id()), "Open this character")
		name.icon = who.face(CharacterLists.usual_mood())
		name.add_theme_constant_override("icon_max_width", roundi(24 * unit))
		name.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name.custom_minimum_size.x = 120 * unit
		name.clip_text = true
		plain_icon(name)
		var bar := DayBar.new()
		bar.unit = unit
		bar.colors = _colors
		bar.can_move = false
		bar.custom_minimum_size.y = 62 * unit
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.set_meta("who", who)
		bar.hour_picked.connect(func(hour: float) -> void:
			look.hour = hour
			show_now())
		row.add_child(bar)
		_bars.append(bar)
	if _bars.is_empty():
		label(_rows, "Nobody has a plan for the day yet.", "dim")
	show_now()


func _process(delta: float) -> void:
	if _playing and is_visible_in_tree():
		look.hour = fposmod(look.hour + delta * 1.5, 24.0)
		show_now()


func show_now() -> void:
	_days.refresh()
	for bar in _bars:
		bar.plan = look.plan_of(bar.get_meta("who"))
		bar.hour = look.hour
		bar.selected = bar.plan.number_at(look.hour) if bar.plan else -1
		bar.queue_redraw()
	_map.people = DayScreen.people_at(look, CharacterDef.all().values())
	_map.queue_redraw()
	var at := {}
	var nowhere := PackedStringArray()
	for bar in _bars:
		var who: CharacterDef = bar.get_meta("who")
		var stop := look.stop_of(who)
		if stop:
			at.get_or_add(stop.place, PackedStringArray()).append(who.name + (" (%s)" % MadeLists.title(CharacterLists.WAYS, stop.way) if stop.way else ""))
		else:
			nowhere.append(who.name)
	var text := PackedStringArray([CalendarLists.text(look.day, look.hour)])
	for place: String in at:
		text.append("%s:  %s" % [place.get_file().capitalize() if place else "?", ", ".join(at[place])])
	if nowhere:
		text.append("Nowhere:  " + ", ".join(nowhere))
	_words.text = "\n".join(text)
