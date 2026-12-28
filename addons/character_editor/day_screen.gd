@tool
extends "res://addons/value_rows/value_screen.gd"
## The Day tab of the Characters page: plans, the bar of the day, the map, the stops.

const PlaceList = preload("place_list.gd")
const DayBar = preload("day_bar.gd")
const DayLook = preload("day_look.gd")
const DayPicker = preload("day_picker.gd")
const PlaceMap = preload("place_map.gd")

var look := DayLook.new()

var _plan_row: HFlowContainer
var _bar: DayBar
var _map: PlaceMap
var _day_page: Control
var _day_form: VBoxContainer
var _day_picker: DayPicker
var _scene_picker: OptionButton
var _time: Label
var _scenes: PackedStringArray
## Key -> where; of all scenes.
var _places := {}
## Number of the selected plan and stop.
var _plan := 0
var _stop := 0
var _playing := false


func folder() -> String:
	return CharacterDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is CharacterDef


func select(key: String) -> void:
	_plan = 0
	_stop = 0
	super(key)


func _on_changed(rebuild: bool) -> void:
	super(rebuild)
	if rebuild:
		_build_day_form.call_deferred()
	else:
		_show_day()


## The scenes are opened only when somebody looks.
func _read_places() -> void:
	_scenes = PlaceList.scenes()
	_places = {}
	for file in _scenes:
		var scene: Node = (load(file) as PackedScene).instantiate()
		_places.merge(PlaceList.in_scene(scene, file))
		scene.free()


## The column that scrolls, without the least width of the forms.
func _scroll(parent: Control) -> VBoxContainer:
	return _column(parent, 0)


func _build_day() -> void:
	var page := VBoxContainer.new()
	page.name = "Day"
	_day_page = page
	pages.add_child(page)
	_plan_row = HFlowContainer.new()
	page.add_child(_plan_row)
	_bar = DayBar.new()
	_bar.unit = unit
	_bar.custom_minimum_size.y = 62 * unit
	page.add_child(_bar)
	_bar.stop_selected.connect(select_stop)
	_bar.move_started.connect(remember)
	_bar.stop_moved.connect(func(number: int, hour: float) -> void:
		plan().stops[number].at = hour
		_stop = number
		changed())
	_bar.move_ended.connect(func() -> void: _build_day_form())
	_bar.hour_picked.connect(func(_hour: float) -> void: _show_day())
	var row := HFlowContainer.new()
	page.add_child(row)
	button(row, "▶", func() -> void: _playing = not _playing, "Lets the day pass on the map")
	_time = caption("", 44)
	row.add_child(_time)
	_scene_picker = options([], 0, func(at: int) -> void:
		_map.show_scene(_scenes[at])
		_show_day())
	row.add_child(_scene_picker)
	button(row, "Open the scene", func() -> void:
		if _map.file:
			EditorInterface.open_scene_from_path(_map.file)
			EditorInterface.set_main_screen_editor("2D"), "To add or move places: Place nodes in the scene")
	button(row, "▶ In the game", try_in_game, "Starts the game on this day and at this hour")
	_day_picker = DayPicker.new(look, unit)
	_day_picker.picked.connect(_show_day)
	page.add_child(_day_picker)
	var split := VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(split)
	_map = PlaceMap.new()
	_map.unit = unit
	_map.custom_minimum_size = Vector2(300, 150) * unit
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.tooltip_text = "Click a place: the selected stop goes there"
	_map.place_picked.connect(func(key: String) -> void: put_at(key))
	split.add_child(_map)
	_day_form = _scroll(split)


func _process(delta: float) -> void:
	if not _playing or not _bar.is_visible_in_tree():
		return
	_bar.hour = fposmod(_bar.hour + delta * 1.5, 24.0)
	_show_day()


func plan() -> DayPlan:
	return def.plans[_plan] if def and _plan < def.plans.size() else null


func select_stop(number: int) -> void:
	_stop = number
	_build_day_form()


## The selected stop goes to this place.
func put_at(key: String) -> void:
	if plan() and _stop < plan().stops.size():
		remember()
		plan().stops[_stop].place = key
		changed(true)


func add_plan() -> void:
	remember()
	if def.plans.is_empty():
		var made: DayPlan = fresh(DayPlan.new())
		var home: DayStop = fresh(DayStop.new())
		home.at = 7.0
		home.place = _places.keys()[0] if _places else ""
		made.stops.append(home)
		def.plans.append(made)
	else:
		# A special day comes before the usual one and starts as a copy of it.
		var made: DayPlan = def.plans[_plan].duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		made.name = "Special day"
		made.days.assign([MadeLists.records(CalendarLists.WEEKDAYS).keys()[-1]])
		def.plans.push_front(made)
	_plan = 0
	_stop = 0
	changed(true)


## The plan of somebody else, as a new one of this character.
func copy_plan(from: DayPlan) -> void:
	remember()
	# After a plan that always fits it would never be followed.
	_plan = def.plans.size()
	for i in def.plans.size():
		if def.plans[i].always_fits():
			_plan = i
			break
	def.plans.insert(_plan, from.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL))
	_stop = 0
	changed(true)


func add_stop() -> void:
	remember()
	var stops := plan().stops
	var made: DayStop = fresh(DayStop.new())
	if stops:
		# In the middle of the selected one.
		var now := stops[_stop]
		var end: float = stops[_stop + 1].at if _stop + 1 < stops.size() else 24.0
		made.at = floorf((now.at + end) / 2.0 * 6.0) / 6.0
		made.place = now.place
	stops.append(made)
	plan().sort()
	_stop = stops.find(made)
	changed(true)


func _build_day_form() -> void:
	clear(_plan_row)
	clear(_day_form)
	_day_picker.refresh()
	_scene_picker.clear()
	for file in _scenes:
		_scene_picker.add_item(file.get_file().get_basename())
	if def == null:
		_show_day()
		return
	_plan = clampi(_plan, 0, maxi(def.plans.size() - 1, 0))
	button(_plan_row, "Undo", undo).disabled = _history.is_empty()
	button(_plan_row, "Redo", redo).disabled = _future.is_empty()
	for i in def.plans.size():
		var item := button(_plan_row, "%d. %s" % [i + 1, def.plans[i].name], func() -> void:
			_plan = i
			_stop = 0
			_build_day_form())
		item.toggle_mode = true
		item.button_pressed = i == _plan
	button(_plan_row, "+ Special day" if def.plans else "+ Plan a day", add_plan, "The first plan that fits the day is followed")
	var others := MenuButton.new()
	others.text = "Copy a plan..."
	others.flat = false
	var found: Array[DayPlan] = []
	for key in keys():
		var who: CharacterDef = read(key)
		for its: DayPlan in who.plans:
			others.get_popup().add_item("%s: %s" % [who.name, its.name])
			found.append(its)
	others.get_popup().index_pressed.connect(func(at: int) -> void: copy_plan(found[at]))
	others.visible = found.size() > 0
	_plan_row.add_child(others)
	var now := plan()
	if now == null:
		label(_day_form, "Without a plan %s is not in the scenes." % def.name, "dim")
		if _places.is_empty():
			label(_day_form, "There are no places yet. Open a scene, add Place nodes to it where characters can stand, and one Villagers node.", "warning")
		_look_at_scene()
		_show_day()
		return
	_stop = clampi(_stop, 0, maxi(now.stops.size() - 1, 0))
	_stop_form(now)
	_plan_form(now)
	_look_at_scene()
	_show_day()


func _stop_form(now: DayPlan) -> void:
	label(_day_form, "The day", "title")
	for i in now.stops.size():
		var stop := now.stops[i]
		var row := HFlowContainer.new()
		_day_form.add_child(row)
		var mark := button(row, "●", select_stop.bind(i), "Select")
		mark.flat = true
		mark.add_theme_color_override("font_color", _bar.color_of(stop.place))
		mark.modulate.a = 1.0 if i == _stop else 0.55
		var time := LineEdit.new()
		time.text = DayStop.time_text(stop.at)
		time.custom_minimum_size.x = 62 * unit
		time.tooltip_text = "From this hour on: 8, 8:30, 0830"
		var take := func() -> void:
			var hour := DayStop.read_time(time.text)
			if hour < 0.0:
				time.text = DayStop.time_text(stop.at)
			elif not is_equal_approx(hour, stop.at):
				remember()
				stop.at = hour
				now.sort()
				_stop = now.stops.find(stop)
				changed(true)
		time.text_submitted.connect(func(_text: String) -> void: take.call())
		time.focus_exited.connect(take)
		row.add_child(time)
		row.add_child(_place_picker(stop, i))
		var ways := _short_picker(CharacterLists.WAYS, stop.way if stop.way else CharacterLists.usual_way(), func(to: String) -> void:
			remember()
			stop.way = "" if to == CharacterLists.usual_way() else to
			changed(true))
		ways.tooltip_text = "Can it be seen and talked to there? Does it walk around?"
		row.add_child(ways)
		var doing := line(stop, "doing", "doing what?")
		doing.focus_entered.connect(func() -> void:
			_stop = i
			_look_at_scene()
			_show_day())
		doing.size_flags_stretch_ratio = 1.6
		doing.custom_minimum_size.x = 100 * unit
		row.add_child(doing)
		button(row, "⋯", func() -> void:
			_stop = i
			stop.set_meta("open", not stop.get_meta("open", false))
			_build_day_form(), "More about this stop")
		button(row, "×", func() -> void:
			remember()
			now.stops.remove_at(i)
			changed(true), "Remove")
		if stop.get_meta("open", false):
			var more := VBoxContainer.new()
			var inset := MarginContainer.new()
			inset.add_theme_constant_override("margin_left", roundi(40 * unit))
			inset.add_child(more)
			_day_form.add_child(inset)
			form(more, stop, {
				"looks": ["Looks", func(box: Control, title: String) -> void: titled(box, title, options(["As it came", "To the left", "To the right", "At the player"], stop.looks, func(to: int) -> void:
					remember()
					stop.looks = to
					changed()))],
				"pace": ["Walks there at", func(box: Control, title: String) -> void: number_row(box, title, stop, "pace", 10, 500, 5, "% of its speed")],
			})
	button(_day_form, "+ Stop", add_stop).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _place_picker(stop: DayStop, number: int) -> OptionButton:
	var things: Array[Dictionary] = []
	for key: String in _places:
		things.append({"key": key, "title": key.get_file().capitalize(), "group": key.get_slice("/", 0).capitalize()})
	return picker(things, stop.place, func(key: String) -> void:
		_stop = number
		put_at(key))


func _plan_form(now: DayPlan) -> void:
	label(_day_form, "This plan", "title")
	var top := HFlowContainer.new()
	_day_form.add_child(top)
	var name := line(now, "name", "Name, only for you")
	name.custom_minimum_size.x = 120 * unit
	top.add_child(name)
	button(top, "←", func() -> void: _move_plan(-1), "Looked at earlier").disabled = _plan == 0
	button(top, "→", func() -> void: _move_plan(1), "Looked at later").disabled = _plan == def.plans.size() - 1
	button(top, "Remove this plan", func() -> void:
		remember()
		def.plans.remove_at(_plan)
		changed(true)).modulate = Color(1, 0.6, 0.55)
	form(_day_form, now, {
		"days": ["Days of the week", func(box: Control, title: String) -> void: switches_row(box, title, now, "days", CalendarLists.WEEKDAYS, "Every day")],
		"seasons": ["Seasons", func(box: Control, title: String) -> void: switches_row(box, title, now, "seasons", CalendarLists.SEASONS, "All year")],
		"dates": ["Special dates", func(box: Control, title: String) -> void: switches_row(box, title, now, "dates", CalendarLists.DATES, "Any date", "Festivals and the like; new ones are made in Definitions > Special dates")],
		"birthday": ["Birthday", func(box: Control, title: String) -> void: flag_row(box, title, now, "birthday", "only on the birthday of %s" % def.name)],
		"outfit": ["Clothes", func(box: Control, title: String) -> void: record_row(box, title, now, "outfit", CharacterLists.OUTFITS, "what fits the season")],
		"checks": ["Only if", func(box: Control, title: String) -> void:
			label(box, title, "title")
			checks_box(box, now.checks)],
	})


func _move_plan(by: int) -> void:
	remember()
	var moved: DayPlan = def.plans[_plan]
	def.plans.remove_at(_plan)
	_plan += by
	def.plans.insert(_plan, moved)
	changed(true)


## The map shows the scene of the selected stop.
func _look_at_scene() -> void:
	var wanted := _map.file
	if plan() and _stop < plan().stops.size():
		for file in _scenes:
			if plan().stops[_stop].place.get_slice("/", 0) == file.get_file().get_basename():
				wanted = file
	if not wanted in _scenes:
		wanted = _scenes[0] if _scenes else ""
	_map.show_scene(wanted)
	_scene_picker.visible = _scenes.size() > 1
	if wanted:
		_scene_picker.select(_scenes.find(wanted))


## The bar and the map at the chosen hour.
func _show_day() -> void:
	var now := plan()
	_bar.plan = now
	_bar.selected = _stop
	_bar.queue_redraw()
	_time.text = DayStop.time_text(_bar.hour)
	look.hour = _bar.hour
	look.values = values
	look.chosen = {def: now} if def else {}
	_map.route.clear()
	_map.chosen = ""
	if now:
		for stop in now.stops:
			_map.route.append(stop.place)
		if _stop < now.stops.size():
			_map.chosen = now.stops[_stop].place
		_map.route_color = def.color.lightened(0.3)
	# The others follow their own rules for that day; the one being edited follows the plan on the screen.
	_map.people = people_at(look, Array(keys()).map(read), def)
	_map.queue_redraw()


## For the map: [{place, picture, name, inside, main}]
static func people_at(at: DayLook, all: Array, main: CharacterDef = null) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for who: CharacterDef in all:
		var stop := at.stop_of(who)
		if stop:
			result.append({"place": stop.place, "picture": who.figure(at.plan_of(who), at.today()["season"]), "name": who.name, "inside": stop.inside, "main": who == main})
	return result


func try_in_game() -> void:
	var scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if scene == "":
		OS.alert("The project has no main scene yet. Choose one in Project Settings > Application > Run.")
		return
	OS.set_environment("TRY_DAY", str(look.day))
	play_with("TRY_HOUR", str(look.hour), scene)
	await get_tree().create_timer(2.0).timeout
	OS.unset_environment("TRY_DAY")
