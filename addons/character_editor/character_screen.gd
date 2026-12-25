@tool
extends "res://addons/value_rows/value_screen.gd"
## The "Characters" screen. Who: name, color, a picture per mood, voice. Day: where they are at which hour.
## Gifts: what they think of each item. Friendship: the levels and what each opens.
## Every character is one file in res://characters/, every item one in res://items/; changes are saved right away.

const PlaceList = preload("place_list.gd")
const DayBar = preload("day_bar.gd")
const PlaceMap = preload("place_map.gd")
const WEEKDAYS := ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

enum Tab { WHO, DAY, GIFTS, FRIENDSHIP }

var _list: VBoxContainer
var _form: VBoxContainer
var _new_name: LineEdit
var _voice: AudioStreamPlayer
var _tabs: TabContainer
var _warnings: VBoxContainer

# Day
var _plan_row: HFlowContainer
var _bar: DayBar
var _map: PlaceMap
var _day_form: VBoxContainer
var _scene_picker: OptionButton
var _weekday_picker: OptionButton
var _time: Label
var _scenes: PackedStringArray
## Key -> where; of all scenes.
var _places := {}
## Number of the selected plan and stop.
var _plan := 0
var _stop := 0
var _playing := false

var _gift_form: VBoxContainer
var _friend_form: VBoxContainer


func folder() -> String:
	return CharacterDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is CharacterDef


func make_new(title: String) -> Resource:
	var made := CharacterDef.new()
	made.name = title
	made.color = Color.from_hsv(fmod(keys().size() * 0.381 + 0.1, 1.0), 0.45, 0.92)
	return made


func _build(into: Control) -> void:
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", roundi(12 * unit))
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 190 * unit
	split.add_child(left)
	var row := HBoxContainer.new()
	left.add_child(row)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New character"
	_new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	row.add_child(_new_name)
	button(row, "Add", _create_typed)
	_list = _scroll(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 3.0
	split.add_child(right)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_tabs)
	_form = _page("Who")
	_build_day()
	_gift_form = _page("Gifts")
	_friend_form = _page("Friendship")
	_warnings = VBoxContainer.new()
	_warnings.add_theme_constant_override("separation", 0)
	right.add_child(_warnings)


func _page(title: String) -> VBoxContainer:
	var box := _scroll(_tabs)
	box.get_parent().name = title
	return box


func _scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(box)
	return box


func _create_typed() -> void:
	var title := _new_name.text.strip_edges()
	if title:
		_new_name.text = ""
		create(title)


func refresh() -> void:
	# The scenes are opened only when somebody looks.
	if not is_visible_in_tree():
		return
	read_values()
	_read_places()
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	var all := keys()
	if def == null and not all.is_empty():
		def = read(all[0])
	_fill_list()
	_build_all()


func select(key: String) -> void:
	_plan = 0
	_stop = 0
	super(key)


func _on_changed(rebuild: bool) -> void:
	_fill_list()
	if rebuild:
		_build_all.call_deferred()
	else:
		_show_day()
		_show_warnings()


func _build_all() -> void:
	_build_form()
	_build_day_form()
	_build_gifts()
	_build_friendship()
	_show_warnings()


func _delete_note(_key: String) -> String:
	return "The lines it says in conversations stay, without a name and a picture."


func _fill_list() -> void:
	clear(_list)
	for key in keys():
		var character: CharacterDef = read(key)
		var item := button(_list, character.name, select.bind(key))
		item.icon = character.face(CharacterDef.NORMAL)
		item.add_theme_constant_override("icon_max_width", roundi(28 * unit))
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.toggle_mode = true
		item.button_pressed = character == def
		_plain_icon(item)


## The editor paints the pictures of pressed buttons blue.
func _plain_icon(item: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		item.add_theme_color_override("icon_%s_color" % state, Color.WHITE)


func _build_form() -> void:
	clear(_form)
	if def == null:
		label(_form, "Add your first character on the left.")
		return
	head_row(_form)
	var top := HBoxContainer.new()
	_form.add_child(top)
	top.add_child(line(def, "name", "Name, as the player sees it"))
	var color := ColorPickerButton.new()
	color.color = def.color
	color.edit_alpha = false
	color.custom_minimum_size.x = 60 * unit
	color.tooltip_text = "Color of the name, and of its boxes in the Talks screen"
	color.pressed.connect(remember)
	color.color_changed.connect(func(to: Color) -> void:
		def.color = to
		changed())
	top.add_child(color)
	label(_form, "In the scenes", "title")
	var figure := HBoxContainer.new()
	_form.add_child(figure)
	figure.add_child(picture_slot("body", 96.0))
	label(figure, "The whole figure, walking around. Where it goes is in the Day tab.", "dim").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label(_form, "Faces", "title")
	label(_form, "One picture for each mood. Drag it in, or click to make one. A line of a conversation picks its mood; without a picture the normal one is shown.", "dim")
	var faces := HFlowContainer.new()
	faces.add_theme_constant_override("h_separation", roundi(10 * unit))
	_form.add_child(faces)
	for mood: String in def.faces:
		_face(faces, mood)
	button(_form, "+ Mood", func() -> void:
		remember()
		var number := 1
		var mood := "happy"
		while def.faces.has(mood):
			mood = (["happy", "sad", "angry", "surprised", "worried"] + ["mood %d" % number])[mini(number, 5)]
			number += 1
		def.faces[mood] = null
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label(_form, "Voice", "title")
	label(_form, "A very short sound, heard again and again while the words appear.", "dim")
	var row := HBoxContainer.new()
	_form.add_child(row)
	var sound := EditorResourcePicker.new() if Engine.is_editor_hint() else null
	if sound:
		sound.base_type = "AudioStream"
		sound.edited_resource = def.voice
		sound.custom_minimum_size.x = 200 * unit
		sound.resource_changed.connect(func(to: Resource) -> void:
			remember()
			def.voice = to
			changed(true))
		row.add_child(sound)
	row.add_child(number(def, "voice_pitch", 0.3, 3.0, 0.05, "Pitch"))
	button(row, "▶ Listen", _listen).disabled = def.voice == null


func _face(parent: Control, mood: String) -> void:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 104 * unit
	parent.add_child(column)
	var picture := Button.new()
	picture.custom_minimum_size = Vector2(104, 104) * unit
	picture.icon = def.faces[mood]
	picture.expand_icon = true
	picture.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	picture.text = "" if picture.icon else "Drag a\npicture\nhere"
	picture.tooltip_text = "Drag a picture here from the FileSystem.\nClick: make one in the Icon Maker.\nRight click: remove."
	_plain_icon(picture)
	picture.pressed.connect(func() -> void:
		var stand_in := IconTarget.new()
		stand_in.name = "%s %s" % [def.name, mood]
		stand_in.icon = def.faces[mood]
		make_picture_for(stand_in, func() -> void: _set_face(mood, stand_in.icon)))
	picture.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_set_face(mood, null))
	picture.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return dropped_picture(data) != null,
		func(_at: Vector2, data: Variant) -> void: _set_face(mood, dropped_picture(data)))
	column.add_child(picture)
	if mood == CharacterDef.NORMAL:
		var fixed := caption(mood)
		fixed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(fixed)
		return
	var row := HBoxContainer.new()
	column.add_child(row)
	var title := LineEdit.new()
	title.text = mood
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.tooltip_text = "Name of the mood; press Enter to change it"
	var rename := func() -> void: rename_mood(mood, title.text.strip_edges())
	title.text_submitted.connect(func(_text: String) -> void: rename.call())
	title.focus_exited.connect(rename)
	row.add_child(title)
	button(row, "×", func() -> void:
		remember()
		def.faces.erase(mood)
		changed(true), "Remove this mood")


func _set_face(mood: String, picture: Texture2D) -> void:
	remember()
	def.faces[mood] = picture
	changed(true)


## The order of the moods stays.
func rename_mood(from: String, to: String) -> void:
	if def == null or to == "" or to == from or def.faces.has(to) or not def.faces.has(from):
		return
	remember()
	var faces: Dictionary[String, Texture2D] = {}
	for mood: String in def.faces:
		faces[to if mood == from else mood] = def.faces[mood]
	def.faces = faces
	for words: TalkLine in def.reactions:
		if words and words.mood == from:
			words.mood = to
	changed(true)
	_rename_in_talks(from, to)


func _rename_in_talks(from: String, to: String) -> void:
	if not DirAccess.dir_exists_absolute(ValueList.TALKS):
		return
	for file in DirAccess.get_files_at(ValueList.TALKS):
		var talk := load(ValueList.TALKS + file) as TalkDef if file.ends_with(".tres") else null
		var found := false
		for block in talk.blocks if talk else []:
			for said: TalkLine in block.lines:
				if said.who == def.id() and said.mood == from:
					said.mood = to
					found = true
		if found:
			save(talk)


func _listen() -> void:
	_voice.stream = def.voice
	for i in 6:
		_voice.pitch_scale = def.voice_pitch * randf_range(0.94, 1.06)
		_voice.play()
		await get_tree().create_timer(0.07).timeout


# --- Day ----------------------------------------------------------------------


func _read_places() -> void:
	_scenes = PlaceList.scenes()
	_places = {}
	for file in _scenes:
		var scene: Node = (load(file) as PackedScene).instantiate()
		_places.merge(PlaceList.in_scene(scene, file))
		scene.free()


func _build_day() -> void:
	var page := VBoxContainer.new()
	page.name = "Day"
	_tabs.add_child(page)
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
	_weekday_picker = options(WEEKDAYS, 0, func(_at: int) -> void: _show_day())
	_weekday_picker.tooltip_text = "Where everybody is on this day of the week"
	row.add_child(_weekday_picker)
	_scene_picker = options([], 0, func(at: int) -> void:
		_map.show_scene(_scenes[at])
		_show_day())
	row.add_child(_scene_picker)
	button(row, "Open the scene", func() -> void:
		if _map.file:
			EditorInterface.open_scene_from_path(_map.file)
			EditorInterface.set_main_screen_editor("2D"), "To add or move places: Place nodes in the scene")
	button(row, "▶ In the game", try_in_game, "Starts the game at this hour and on this day of the week")
	var split := VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(split)
	_map = PlaceMap.new()
	_map.unit = unit
	_map.custom_minimum_size = Vector2(300, 170) * unit
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.tooltip_text = "Click a place: the selected stop goes there"
	_map.place_picked.connect(func(key: String) -> void: put_at(key))
	split.add_child(_map)
	_day_form = _scroll(split)


func _process(delta: float) -> void:
	if not _playing or not is_visible_in_tree() or _tabs.current_tab != Tab.DAY:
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
	var made := DayPlan.new()
	if def.plans.is_empty():
		var home := DayStop.new()
		home.at = 7.0
		home.place = _places.keys()[0] if _places else ""
		made.stops.append(home)
		def.plans.append(made)
		_plan = 0
	else:
		# A special day comes before the usual one and starts as a copy of it.
		made = def.plans[_plan].duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		made.name = "Special day"
		made.weekdays = 1 << 6
		def.plans.push_front(made)
		_plan = 0
	_stop = 0
	changed(true)


func add_stop() -> void:
	remember()
	var stops := plan().stops
	var made := DayStop.new()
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
	_scene_picker.clear()
	for file in _scenes:
		_scene_picker.add_item(file.get_file().get_basename())
	if def == null:
		_show_day()
		return
	_plan = clampi(_plan, 0, maxi(def.plans.size() - 1, 0))
	button(_plan_row, "Undo", undo).disabled = _history.is_empty()
	for i in def.plans.size():
		var item := button(_plan_row, "%d. %s" % [i + 1, def.plans[i].name], func() -> void:
			_plan = i
			_stop = 0
			_build_day_form())
		item.toggle_mode = true
		item.button_pressed = i == _plan
	button(_plan_row, "+ Special day" if def.plans else "+ Plan a day", add_plan, "The first plan that fits the day is followed")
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
		var row := HBoxContainer.new()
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
		var doing := line(stop, "doing", "doing what?")
		doing.focus_entered.connect(func() -> void:
			_stop = i
			_look_at_scene()
			_show_day())
		doing.size_flags_stretch_ratio = 1.6
		row.add_child(doing)
		var inside := CheckBox.new()
		inside.text = "inside"
		inside.tooltip_text = "Goes in there and is not seen"
		inside.button_pressed = stop.inside
		inside.toggled.connect(func(on: bool) -> void:
			remember()
			stop.inside = on
			changed(true))
		row.add_child(inside)
		button(row, "×", func() -> void:
			remember()
			now.stops.remove_at(i)
			changed(true), "Remove")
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
	var top := HBoxContainer.new()
	_day_form.add_child(top)
	top.add_child(line(now, "name", "Name, only for you"))
	button(top, "←", func() -> void: _move_plan(-1), "Looked at earlier").disabled = _plan == 0
	button(top, "→", func() -> void: _move_plan(1), "Looked at later").disabled = _plan == def.plans.size() - 1
	button(top, "Remove this plan", func() -> void:
		remember()
		def.plans.remove_at(_plan)
		changed(true)).modulate = Color(1, 0.6, 0.55)
	var days := HFlowContainer.new()
	_day_form.add_child(days)
	for i in 7:
		var day := button(days, WEEKDAYS[i], func() -> void:
			remember()
			now.weekdays ^= 1 << i
			changed(true))
		day.toggle_mode = true
		day.button_pressed = now.weekdays & (1 << i)
	label(_day_form, "Only if", "title")
	checks_box(_day_form, now.checks)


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
	_map.people = []
	_map.route.clear()
	_map.chosen = ""
	if now:
		for stop in now.stops:
			_map.route.append(stop.place)
		if _stop < now.stops.size():
			_map.chosen = now.stops[_stop].place
		_map.route_color = def.color.lightened(0.3)
	var start := func(key: String) -> Variant: return ValueList.find(key, values).get("start")
	for key in keys():
		var who: CharacterDef = read(key)
		# The others follow their own rules for that day; the one being edited follows the plan on the screen.
		var its: DayPlan = now if who == def else who.plan_for(_weekday_picker.selected, start)
		var stop := its.stop_at(_bar.hour) if its else null
		if stop:
			_map.people.append({"place": stop.place, "picture": who.body, "name": who.name, "inside": stop.inside, "main": who == def})
	_map.queue_redraw()


func try_in_game() -> void:
	var scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if scene == "":
		OS.alert("The project has no main scene yet. Choose one in Project Settings > Application > Run.")
		return
	OS.set_environment("TRY_DAY", str(_weekday_picker.selected + 1))
	play_with("TRY_HOUR", str(_bar.hour), scene)
	await get_tree().create_timer(2.0).timeout
	OS.unset_environment("TRY_DAY")


# --- Gifts --------------------------------------------------------------------


func _build_gifts() -> void:
	clear(_gift_form)
	if def == null:
		return
	label(_gift_form, "What does %s think of it?" % def.name, "title")
	var items := BagItem.all()
	var grid := GridContainer.new()
	grid.columns = 8
	_gift_form.add_child(grid)
	for title: String in ["", "Item", "Price"] + CharacterDef.TASTE_NAMES + [""]:
		var head := caption(title)
		head.modulate.a = 0.65
		grid.add_child(head)
	for key in items:
		_item_row(grid, key, items[key])
	var row := HBoxContainer.new()
	_gift_form.add_child(row)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "New item"
	name_edit.custom_minimum_size.x = 160 * unit
	name_edit.text_submitted.connect(func(text: String) -> void: add_item(text))
	row.add_child(name_edit)
	button(row, "Add", func() -> void: add_item(name_edit.text))
	label(_gift_form, "Points for a gift", "title")
	var points := HFlowContainer.new()
	_gift_form.add_child(points)
	for i in 4:
		points.add_child(caption("%s %s   " % [CharacterDef.TASTE_NAMES[i], ValueList.short(float(Store.start_value(["gift_loved", "gift_liked", "gift_neutral", "gift_disliked"][i])))]))
	button(points, "Change", open_values, "They are the same for everybody: game/values.tscn")
	label(_gift_form, "What it says to a gift", "title")
	for i in 4:
		_reaction_row(i)


## The things of the item itself (name, picture, price) are the same for all characters.
func _item_row(grid: GridContainer, key: String, item: BagItem) -> void:
	var picture := Button.new()
	picture.custom_minimum_size = Vector2(36, 36) * unit
	picture.icon = item.icon
	picture.expand_icon = true
	picture.text = "" if item.icon else "+"
	picture.tooltip_text = "Drag a picture here, or click to make one"
	_plain_icon(picture)
	picture.pressed.connect(func() -> void: make_picture_for(item, func() -> void:
		save(item)
		_build_gifts()))
	picture.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return dropped_picture(data) != null,
		func(_at: Vector2, data: Variant) -> void:
			item.icon = dropped_picture(data)
			save(item)
			_build_gifts.call_deferred())
	grid.add_child(picture)
	var title := LineEdit.new()
	title.text = item.name
	title.custom_minimum_size.x = 110 * unit
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_changed.connect(func(text: String) -> void:
		item.name = text
		save(item))
	grid.add_child(title)
	grid.add_child(number_box(item.price, 0, 100000, 1, func(to: float) -> void:
		item.price = int(to)
		save(item)))
	for taste in 4:
		var choice := button(grid, "●" if def.taste(key) == taste else "○", set_taste.bind(key, taste), CharacterDef.TASTE_NAMES[taste])
		choice.flat = true
		if def.taste(key) == taste:
			choice.add_theme_color_override("font_color", [Color("#e8637a"), Color("#8fd07a"), Color(1, 1, 1, 0.6), Color("#d9a14f")][taste])
	button(grid, "×", func() -> void: ask_delete_item(key), "Delete the item")


func set_taste(item: String, taste: CharacterDef.Taste) -> void:
	remember()
	if taste == CharacterDef.Taste.NEUTRAL:
		def.gifts.erase(item)
	else:
		def.gifts[item] = taste
	changed(true)


func add_item(title: String) -> String:
	title = title.strip_edges()
	if plain(title) == "":
		return ""
	DirAccess.make_dir_recursive_absolute(BagItem.FOLDER)
	var key := plain(title)
	var number := 2
	while FileAccess.file_exists(BagItem.FOLDER + key + ".tres"):
		key = "%s_%d" % [plain(title), number]
		number += 1
	var made := BagItem.new()
	made.name = title
	ResourceSaver.save(made, BagItem.FOLDER + key + ".tres")
	made.take_over_path(BagItem.FOLDER + key + ".tres")
	scan()
	read_values()
	_build_all.call_deferred()
	return key


func ask_delete_item(key: String) -> void:
	var item := BagItem.read(key)
	_confirm.dialog_text = "Delete the item \"%s\" for all characters?\n\nThe file goes to the recycle bin and can be restored from there." % item.name
	for connection in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(connection["callable"])
	_confirm.confirmed.connect(delete_item.bind(key), CONNECT_ONE_SHOT)
	_confirm.popup_centered(Vector2i(roundi(420 * unit), 0))


func delete_item(key: String) -> void:
	for other in keys():
		var who: CharacterDef = read(other)
		if who.gifts.erase(key):
			save(who)
	OS.move_to_trash(ProjectSettings.globalize_path(BagItem.FOLDER + key + ".tres"))
	scan()
	read_values()
	_build_all.call_deferred()


func _reaction_row(taste: int) -> void:
	var row := HBoxContainer.new()
	_gift_form.add_child(row)
	row.add_child(caption(CharacterDef.TASTE_NAMES[taste], 78))
	var words: TalkLine = def.reactions[taste] if taste < def.reactions.size() else null
	var moods: Array[Dictionary] = []
	for mood: String in def.faces:
		moods.append({"key": mood, "title": mood, "group": "", "icon": def.face(mood)})
	var pick := picker(moods, words.mood if words else CharacterDef.USUAL_WORDS[taste][0], func(mood: String) -> void:
		remember()
		_reaction(taste).mood = mood
		changed(true))
	pick.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(pick)
	var edit := LineEdit.new()
	edit.text = words.text if words else ""
	edit.placeholder_text = CharacterDef.USUAL_WORDS[taste][1]
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.focus_entered.connect(func() -> void: edit.set_meta("fresh", true))
	edit.text_changed.connect(func(text: String) -> void:
		_remember_once(edit)
		_reaction(taste).text = text
		changed())
	row.add_child(edit)


## The words for this taste; made when they are first written.
func _reaction(taste: int) -> TalkLine:
	while def.reactions.size() < 4:
		var made := TalkLine.new()
		made.who = def.id()
		made.mood = CharacterDef.USUAL_WORDS[def.reactions.size()][0]
		def.reactions.append(made)
	return def.reactions[taste]


# --- Friendship ---------------------------------------------------------------


func open_values() -> void:
	EditorInterface.open_scene_from_path(Store.SCENE)
	await get_tree().process_frame
	var root := EditorInterface.get_edited_scene_root()
	if root and root.scene_file_path == Store.SCENE:
		EditorInterface.edit_node(root)


func _build_friendship() -> void:
	clear(_friend_form)
	if def == null:
		return
	label(_friend_form, "Counted in", "title")
	var row := HFlowContainer.new()
	_friend_form.add_child(row)
	var numbers: Array[Dictionary] = [{"key": "", "title": "Nowhere: no friendship", "group": ""}]
	for value in values:
		if value["kind"] == "number" and not value["key"].contains(":"):
			numbers.append(value)
	var pick := picker(numbers, def.friendship, func(key: String) -> void:
		remember()
		def.friendship = key
		changed(true))
	pick.custom_minimum_size.x = 220 * unit
	row.add_child(pick)
	if def.friendship == "":
		button(row, "Make friendship_%s" % def.id(), make_friendship, "Adds the variable to game/values.gd")
		label(_friend_form, "With a value of its own, gifts and talks can make %s a friend, and conversations can ask for it." % def.name, "dim")
		return
	var levels: Dictionary = Store.start_value("friendship_levels", {})
	var order := levels.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return levels[a] < levels[b])
	label(_friend_form, "Levels, and what they open", "title")
	var opened := _opened_by_friendship()
	for i in order.size():
		var from: float = levels[order[i]]
		var to: float = levels[order[i + 1]] if i + 1 < order.size() else INF
		label(_friend_form, "%s   %s" % [ValueList.short(from), order[i]]).add_theme_color_override("font_color", TITLE_COLOR)
		var any := false
		for thing: Array in opened:
			if thing[0] >= from and thing[0] < to:
				any = true
				label(_friend_form, "      %s:  %s" % [ValueList.short(thing[0]), thing[1]])
		if not any and i > 0:
			label(_friend_form, "      nothing new", "dim")
	label(_friend_form, "Points", "title")
	label(_friend_form, "First conversation of the day: +%s.   Gifts: see the Gifts tab, %s a day.   Most: %s." % [
		Store.start_value("friendship_for_talking"), Store.start_value("gifts_per_day"), Store.start_value("friendship_max")])
	label(_friend_form, _how_long(levels, order), "dim")
	button(_friend_form, "Change levels and points", open_values, "The same for everybody: game/values.tscn").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func make_friendship() -> void:
	var key := add_value("friendship_" + def.id(), 0)
	if key:
		remember()
		def.friendship = key
		changed(true)


## Conversations and plans that ask for at least so much friendship: [points, name]
func _opened_by_friendship() -> Array[Array]:
	var result: Array[Array] = []
	var look := func(checks: Array, title: String) -> void:
		for check: ValueCheck in checks:
			if check and check.value == def.friendship and check.compare == ValueCheck.Compare.AT_LEAST:
				result.append([check.amount, title])
	if DirAccess.dir_exists_absolute(ValueList.TALKS):
		for file in DirAccess.get_files_at(ValueList.TALKS):
			var talk := load(ValueList.TALKS + file) as TalkDef if file.ends_with(".tres") else null
			if talk:
				look.call(talk.checks, "conversation \"%s\"" % talk.name)
				for block in talk.blocks:
					for answer in block.answers:
						look.call(answer.checks, "in \"%s\": %s" % [talk.name, answer.text if answer.text else "another way"])
	for key in keys():
		for its: DayPlan in read(key).plans:
			look.call(its.checks, "%s's day \"%s\"" % [read(key).name, its.name])
	result.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return result


## "Talking every day: 40 days to Close friend. With a loved gift each day: 5 days."
func _how_long(levels: Dictionary, order: Array) -> String:
	if order.is_empty():
		return ""
	var goal: float = levels[order[-1]]
	var talking: float = Store.start_value("friendship_for_talking")
	var gifts: float = talking + float(Store.start_value("gift_loved")) * float(Store.start_value("gifts_per_day"))
	return "To \"%s\": %s days of only talking, %s days with a loved gift every day." % [order[-1],
		ceili(goal / talking) if talking > 0.0 else "endless", ceili(goal / gifts) if gifts > 0.0 else "endless"]


# --- What is wrong ------------------------------------------------------------


## [text, tab]
func problems() -> Array[Array]:
	var result: Array[Array] = []
	if def == null:
		return result
	for i in def.plans.size():
		var its: DayPlan = def.plans[i]
		if its.stops.is_empty():
			result.append(["The plan \"%s\" has no stops." % its.name, Tab.DAY])
		if its.weekdays == 0:
			result.append(["The plan \"%s\" is on no day of the week." % its.name, Tab.DAY])
		if its.weekdays == DayPlan.EVERY_DAY and its.checks.is_empty() and i < def.plans.size() - 1:
			result.append(["The plans after \"%s\" are never followed: it fits every day. Move it to the end." % its.name, Tab.DAY])
		for n in its.stops.size():
			var stop := its.stops[n]
			if not _places.has(stop.place):
				result.append(["\"%s\", %s: %s" % [its.name, DayStop.time_text(stop.at), "there is no place \"%s\"." % stop.place if stop.place else "no place is chosen."], Tab.DAY])
			if n > 0 and is_equal_approx(stop.at, its.stops[n - 1].at):
				result.append(["\"%s\" has two stops at %s." % [its.name, DayStop.time_text(stop.at)], Tab.DAY])
		for check in its.checks:
			if check and ValueList.find(check.value, values).is_empty():
				result.append(["\"%s\": a condition has no value of the game." % its.name, Tab.DAY])
	if def.plans:
		var free := 0
		for its: DayPlan in def.plans:
			if its.checks.is_empty():
				free |= its.weekdays
		var missing := PackedStringArray()
		for i in 7:
			if not free & (1 << i):
				missing.append(WEEKDAYS[i])
		if missing:
			result.append(["No plan is sure to fit on %s; %s may be nowhere then." % [", ".join(missing), def.name], Tab.DAY])
		if def.body == null:
			result.append(["%s has no figure to walk around with." % def.name, Tab.WHO])
	if def.friendship and ValueList.find(def.friendship, values).is_empty():
		result.append(["Friendship is counted in \"%s\", which is not a value of the game." % def.friendship, Tab.FRIENDSHIP])
	return result


func _show_warnings() -> void:
	clear(_warnings)
	var found := problems()
	for problem in found.slice(0, 3):
		var item := button(_warnings, "⚠ " + problem[0], func() -> void: _tabs.current_tab = problem[1], "Click to go there")
		item.flat = true
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.clip_text = true
		item.modulate = Color(1, 0.8, 0.4)
	if found.size() > 3:
		label(_warnings, "and %d more" % (found.size() - 3), "warning")
