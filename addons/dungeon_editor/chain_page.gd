@tool
extends "dungeon_page.gd"
## The page "Dungeon Maker": several floors at once, one behind the other. It can use the rooms that are there, think up new ones
## for every floor, and make each floor harder than the one before. Nothing is written until "Keep them".

const Drafter = preload("room_drafter.gd")
const Fitter = preload("room_fitter.gd")
const Map = preload("dungeon_map.gd")

## func(key of a dungeon)
var open := Callable()

var first_number := 1
## Every setting of the page.
var wish := {"name": "", "floors": 3, "recipe": "usual", "looks": ["stone"], "old_rooms": true, "new_rooms": 4, "room_recipes": ["fight", "traps", "corridor", "crowd"],
	"hard_from": 0.8, "hard_to": 1.8, "boss": true, "by_hand": false}
## [{def, rooms: {key: DungeonRoom}, plan, key}]
var floors: Array[Dictionary] = []

var _chosen := {}
var _meter := Measure.new()
var _fitter := Fitter.new()
## Rooms that still have to be drawn: [{floor, recipe, first_number, hard}]
var _todo: Array[Dictionary] = []
var _all := 0
var _rooms := {}
var _shelf: RoomShelf
var _is_kept := false
var _state := ""

var _form_box: VBoxContainer
var _cards: HFlowContainer
var _progress: ProgressBar
var _message: Label
var _go: Button
var _keep: Button


func folder() -> String:
	return DungeonDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is DungeonDef


func definitions_tab() -> String:
	return DungeonLists.RECIPES["file"]


func _build(into: Control) -> void:
	_fitter.meter = _meter
	var split := HSplitContainer.new()
	into.add_child(split)
	_form_box = scroll_box(split)
	_form_box.get_parent().custom_minimum_size.x = 300 * unit
	_form_box.get_parent().size_flags_stretch_ratio = 0.5
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var top := HFlowContainer.new()
	right.add_child(top)
	_go = button(top, "Think of them", begin, "Puts all floors together; nothing is written yet")
	_keep = button(top, "Keep them", keep_all, "Writes the dungeons and their new rooms")
	_message = label(top, "", "dim")
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.custom_minimum_size.x = 220 * unit
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 5 * unit
	right.add_child(_progress)
	_cards = flow(scroll_box(right))


func refresh() -> void:
	if not is_visible_in_tree():
		return
	DungeonLists.forget()
	_meter.forget()
	_rooms = DungeonRoom.all()
	_show_form()
	_show_state()


func _show_form() -> void:
	clear(_form_box)
	label(_form_box, "Several floors, each behind the stairs of the one before", "title")
	var name_edit := LineEdit.new()
	name_edit.text = wish["name"]
	name_edit.placeholder_text = "Deep cellar"
	name_edit.text_changed.connect(func(text: String) -> void: wish["name"] = text)
	titled(_form_box, "Name", name_edit)
	_number_row("Floors", "floors", 1, 30, 1)
	if not MadeLists.has(DungeonLists.RECIPES, wish["recipe"]):
		wish["recipe"] = MadeLists.records(DungeonLists.RECIPES).keys()[0] if MadeLists.records(DungeonLists.RECIPES) else ""
	titled(_form_box, "Put together", record_picker(DungeonLists.RECIPES, wish["recipe"], func(key: String) -> void: wish["recipe"] = key))
	_ticks_row("Looks", "looks", DungeonLists.LOOKS, "The floors go through them from the first to the last")
	_flag_row("The same in every game", "by_hand", "Then every floor can be changed by hand afterwards")
	label(_form_box, "Rooms", "title")
	_flag_row("Use the rooms that are there", "old_rooms")
	_number_row("New ones per floor", "new_rooms", 0, 20, 1, "", "Thought up by the Room Maker, only for this floor. First rooms, treasure rooms and last rooms are made as well")
	_ticks_row("... of these kinds", "room_recipes", DungeonLists.ROOM_RECIPES)
	label(_form_box, "Enemies of the new rooms", "title")
	foes_box(_form_box, _chosen, func() -> void: pass)
	_number_row("First floor", "hard_from", 0, 20, 0.05, "×", "How much health a room costs, compared with your ordinary rooms")
	_number_row("Last floor", "hard_to", 0, 20, 0.05, "×")
	_flag_row("A strong enemy on every floor", "boss", "Off: only on the last one")


func _number_row(title: String, key: String, low: float, high: float, step: float, ending := "", tip := "") -> void:
	var box := number_box(wish[key], low, high, step, func(to: float) -> void: wish[key] = to if step < 1.0 else int(to))
	box.suffix = ending
	titled(_form_box, title, box).get_child(0).tooltip_text = tip


func _flag_row(title: String, key: String, tip := "") -> void:
	var made := CheckBox.new()
	made.text = title
	made.tooltip_text = tip
	made.button_pressed = wish[key]
	made.toggled.connect(func(on: bool) -> void: wish[key] = on)
	_form_box.add_child(made)


func _ticks_row(title: String, key: String, list: Dictionary, tip := "") -> void:
	var titles := {}
	for each: String in MadeLists.records(list):
		titles[each] = MadeLists.title(list, each)
	wide_row(_form_box, title, DefinitionsWindow.ticks(titles, wish[key], func(to: Array) -> void:
		# In the order of the list, not of the clicks.
		wish[key] = titles.keys().filter(func(each: String) -> bool: return to.has(each))), tip)


# --- Thinking -----------------------------------------------------------------


func begin() -> void:
	first_number += 1
	_fitter.stop()
	floors.clear()
	_todo.clear()
	_is_kept = false
	_rooms = DungeonRoom.all()
	_shelf = RoomShelf.new()
	var count: int = wish["floors"]
	var title: String = wish["name"] if wish["name"] else "Deep cellar"
	var looks: Array = wish["looks"] if wish["looks"] else ["stone"]
	var steps: Array = MadeLists.record(DungeonLists.RECIPES, wish["recipe"]).get("steps", [])
	for at in count:
		var made := DungeonDef.new()
		made.name = title if count == 1 else "%s %d" % [title, at + 1]
		made.mode = DungeonDef.Mode.RANDOM
		made.look = looks[at * looks.size() / count]
		made.harder_later = true
		for record: Dictionary in steps:
			made.steps.append(DungeonStep.from_record(record))
		var part := float(at) / maxi(count - 1, 1)
		var hard := lerpf(wish["hard_from"], wish["hard_to"], part)
		if wish["old_rooms"]:
			for key: String in _rooms:
				made.pool[key] = 1.0
		floors.append({"def": made, "rooms": {}, "plan": null, "key": _free_key(DungeonDef.FOLDER, made.name)})
		if wish["new_rooms"] > 0:
			_wish_rooms(at, hard, at == count - 1)
	_all = maxi(_todo.size(), 1)
	_state = "draw"
	_show_state()


## Which new rooms this floor needs: ordinary ones, and one of every other kind its steps ask for.
func _wish_rooms(at: int, hard: float, is_last: bool) -> void:
	var usual: Array = wish["room_recipes"].filter(func(key: String) -> bool: return MadeLists.has(DungeonLists.ROOM_RECIPES, key))
	for i in wish["new_rooms"] if usual else 0:
		_todo.append({"floor": at, "recipe": usual[i % usual.size()], "hard": hard})
	var kinds := {}
	for step in floors[at]["def"].recipe():
		kinds[step.kind] = true
	for kind: String in kinds:
		if usual.any(func(key: String) -> bool: return MadeLists.value(DungeonLists.ROOM_RECIPES, key, "room_kind") == kind):
			continue
		for key: String in MadeLists.records(DungeonLists.ROOM_RECIPES):
			if MadeLists.value(DungeonLists.ROOM_RECIPES, key, "room_kind") == kind:
				_todo.append({"floor": at, "recipe": key, "hard": hard, "calm": kind == "goal" and not wish["boss"] and not is_last})
				break


func _free_key(where: String, title: String) -> String:
	var base := plain(title) if plain(title) else "new"
	var key := base
	var count := 2
	while FileAccess.file_exists(where + key + ".tres") or floors.any(func(one: Dictionary) -> bool: return one["rooms"].has(key) or one["key"] == key):
		key = "%s_%d" % [base, count]
		count += 1
	return key


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or _state == "":
		return
	match _state:
		"draw":
			var usual := _fitter.usual(_rooms)
			if usual < 0.0:
				_message.text = "Finding out what your rooms cost..."
				_meter.work(12)
			elif _todo:
				_draw_room(_todo.pop_front(), usual)
			else:
				_state = "fight"
		"fight":
			_fitter.work(14)
			if not _fitter.is_busy():
				_finish()
	_show_state()


func _draw_room(one: Dictionary, usual: float) -> void:
	var floor: Dictionary = floors[one["floor"]]
	var rules := DungeonLists.whole(DungeonLists.ROOM_RECIPES, one["recipe"]).duplicate(true)
	rules["look"] = floor["def"].look
	if one.get("calm", false):
		rules["boss"] = false
		rules["hard"] = 1.0
	var seed_of := hash([first_number, one["floor"], _todo.size()])
	var made := Drafter.make(rules, seed_of, "%s: %s" % [floor["def"].name, rules["name"]])
	var key := _free_key(DungeonRoom.FOLDER, made.name)
	floor["rooms"][key] = made
	_shelf.put(key, made)
	# New rooms are what this floor is about.
	floor["def"].pool[key] = 2.0
	if made.kind in ["start", "goal"]:
		for old: String in _rooms:
			if _rooms[old].kind == made.kind:
				floor["def"].pool.erase(old)
	_fitter.add(made, usual * rules["hard"] * one["hard"], int(rules["waves"]), rules["boss"], foes_for(_chosen, rules["boss"]) if rules["hard"] > 0.0 else [], seed_of)


func _finish() -> void:
	_state = ""
	for at in floors.size():
		var def_now: DungeonDef = floors[at]["def"]
		def_now.next = floors[at + 1]["key"] if at + 1 < floors.size() else ""
		var places := def_now.make(first_number, _shelf)
		floors[at]["plan"] = DungeonPlan.new(places, _shelf)
	_show_floors()


func _show_state() -> void:
	var left := _todo.size() + _fitter.count()
	_progress.max_value = _all
	_progress.value = _all - left if _state else 0
	_go.text = "Think of others" if floors else "Think of them"
	_keep.disabled = floors.is_empty() or _state != "" or _is_kept or not floors.any(func(one: Dictionary) -> bool: return one["plan"] and one["plan"].places)
	if _state:
		if _fitter.is_busy() or _todo:
			_message.text = "New rooms: %d of %d" % [_all - left, _all]
	elif _is_kept:
		_message.text = "Kept. They are on the page Dungeons."
	elif floors:
		_message.text = "Nothing is written yet."
	else:
		_message.text = "Choose on the left how it should be."


func _show_floors() -> void:
	clear(_cards)
	for at in floors.size():
		var one := floors[at]
		var box := card(_cards)
		box.get_parent().custom_minimum_size.x = 300 * unit
		label(box, one["def"].name, "title")
		var map := Map.new()
		map.unit = unit
		map.can_edit = false
		map.look = one["def"]
		map.plan = one["plan"]
		map.custom_minimum_size = Vector2(280, 210) * unit
		map.resized.connect(map.fit)
		box.add_child(map)
		map.fit.call_deferred()
		if one["plan"].places.is_empty():
			label(box, "⚠ These rooms do not fit together. Take more rooms or another recipe.", "warning")
			continue
		var plan: DungeonPlan = one["plan"]
		label(box, "%d rooms, %d enemies, %d chests, %d new rooms" % [plan.places.size(), plan.count("enemy"), plan.count("chest"), one["rooms"].size()], "dim")
		for problem in plan.problems():
			label(box, "⚠ " + problem["text"], "warning")
		if _is_kept:
			button(box, "Open", func() -> void: open.call(one["key"])).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func keep_all() -> void:
	if _is_kept or floors.is_empty() or _state:
		return
	DirAccess.make_dir_recursive_absolute(DungeonRoom.FOLDER)
	DirAccess.make_dir_recursive_absolute(DungeonDef.FOLDER)
	for one in floors:
		for key: String in one["rooms"]:
			_write(one["rooms"][key], DungeonRoom.FOLDER + key + ".tres")
	# From the last to the first, so that every "next" is there already.
	for at in range(floors.size() - 1, -1, -1):
		var made: DungeonDef = floors[at]["def"]
		if wish["by_hand"]:
			made.mode = DungeonDef.Mode.BY_HAND
			made.places.assign(floors[at]["plan"].places)
		_write(made, DungeonDef.FOLDER + floors[at]["key"] + ".tres")
	_is_kept = true
	scan()
	_show_floors()
	_show_state()


static func _write(made: Resource, path: String) -> void:
	ResourceSaver.save(made, path)
	made.take_over_path(path)
