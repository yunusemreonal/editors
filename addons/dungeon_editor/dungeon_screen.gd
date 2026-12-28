@tool
extends "dungeon_page.gd"
## The page "Dungeons": rooms joined door to door by hand, or the steps a random dungeon is put together from.
## It says when a room cannot be reached or a key lies behind its own lock.

const Map = preload("dungeon_map.gd")
const HardGraph = preload("hard_graph.gd")
## How many random dungeons "Check" makes.
const CHECKS := 100

signal room_wanted(key: String)

## Number of the selected place.
var selected := -1
## All selected places.
var many: Array[int] = []
## Which random dungeon is shown.
var shown := 1
var plan: DungeonPlan
var show_route := false
## How good the player of the graph is: key of EnemyLists.PLAYERS.
var skill := Measure.Trial.judge()

var _shown_list: VBoxContainer
var _shown_form: VBoxContainer
var _typed_name: LineEdit
var _map: Map
var _bar: HFlowContainer
var _shown_facts: Label
var _shown_problems: VBoxContainer
var _graph: HardGraph
var _graph_words: Label
var _measure := Measure.new()
## Only held: a picture that nobody holds is gone right after it was drawn.
var _enemies := {}
var _shelf: RoomShelf
var _menu: PopupMenu
var _menu_done := Callable()
## Answer of the last "Check".
var _checked := ""


func folder() -> String:
	return DungeonDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is DungeonDef


func definitions_tab() -> String:
	return DungeonLists.LOCKS["file"]


func make_new(title: String) -> Resource:
	var made := DungeonDef.new()
	made.name = title
	# Something to begin with: the first room.
	var rooms := DungeonRoom.all()
	for key in rooms:
		if rooms[key].count("start") or rooms[key].kind == "start":
			made.places.append(_new_place(key, Vector2i.ZERO))
			break
	for key in rooms:
		made.pool[key] = 1.0
	return made


static func _new_place(key: String, at: Vector2i) -> DungeonPlace:
	var place := DungeonPlace.new()
	place.room = key
	place.at = at
	return place


func _build(into: Control) -> void:
	_menu = PopupMenu.new()
	_menu.add_theme_constant_override("icon_max_width", roundi(20 * unit))
	_menu.index_pressed.connect(func(at: int) -> void: _menu_done.call(_menu.get_item_metadata(at)))
	add_child(_menu)
	var split := HSplitContainer.new()
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 290 * unit
	split.add_child(left)
	var row := HBoxContainer.new()
	left.add_child(row)
	_typed_name = LineEdit.new()
	_typed_name.placeholder_text = "New dungeon"
	_typed_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_typed_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	row.add_child(_typed_name)
	button(row, "Add", _create_typed)
	# The list above, everything about the selected one below it; the rest of the screen is for drawing.
	var halves := VSplitContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(halves)
	_shown_list = scroll_box(halves)
	_shown_form = scroll_box(halves)
	_shown_list.get_parent().size_flags_stretch_ratio = 0.3
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(middle)
	_bar = HFlowContainer.new()
	middle.add_child(_bar)
	_map = Map.new()
	_map.unit = unit
	_map.custom_minimum_size = Vector2(240, 180) * unit
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.focus_mode = Control.FOCUS_CLICK
	_map.room_picked.connect(pick)
	_map.rooms_picked.connect(pick_many)
	_map.rooms_moved.connect(move_rooms)
	_map.room_opened.connect(func(at: int) -> void: room_wanted.emit(plan.places[at].room))
	_map.door_clicked.connect(_ask_room)
	_map.joint_clicked.connect(_ask_lock)
	_map.gui_input.connect(_on_map_key)
	middle.add_child(_map)
	_shown_facts = label(middle, "")
	_build_graph(middle)
	_shown_problems = VBoxContainer.new()
	_shown_problems.add_theme_constant_override("separation", 0)
	middle.add_child(_shown_problems)


func _build_graph(into: Control) -> void:
	var row := HFlowContainer.new()
	into.add_child(row)
	row.add_child(caption("Difficulty for"))
	var players := Measure.Trial.alone()
	row.add_child(options(players.map(func(key: String) -> String: return MadeLists.title(EnemyLists.PLAYERS, key)), players.find(skill), func(at: int) -> void:
		skill = players[at]
		_show_graph()))
	_graph_words = label(row, "")
	_graph_words.custom_minimum_size.x = 260 * unit
	_graph_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_graph = HardGraph.new()
	_graph.unit = unit
	_graph.custom_minimum_size = Vector2(120, 118) * unit
	_graph.tooltip_text = ""
	_graph.room_picked.connect(pick)
	into.add_child(_graph)


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _measure.is_busy() and _measure.work(10):
		_show_graph()


## Goes through the rooms with the health the player still has.
func _show_graph() -> void:
	_graph.rooms.clear()
	_graph.selected = selected
	var numbers := _measure.numbers
	var most := float(numbers.get("max_health", 1))
	var health := minf(float(numbers.get("health", 1)), most)
	var waiting := false
	var hardest := -1
	var fallen := PackedStringArray()
	_graph.most = most
	var way := plan.route()
	for i in way.size():
		var room := plan.rooms[way[i]]
		var waves := room.waves()
		var names := {}
		for wave in waves:
			for foe: EnemyDef in wave:
				names[foe.name] = names.get(foe.name, 0) + 1
		var foes := ", ".join(names.keys().map(func(title: String) -> String: return "%d × %s" % [names[title], title]))
		var lost := _measure.lost(waves, skill)
		if lost < 0.0:
			waiting = true
		var one := {"place": way[i], "title": "%d. %s" % [i + 1, plan.title(way[i])], "before": health, "lost": -1.0 if waiting else lost, "found": 0.0, "falls": false, "foes": foes}
		_graph.rooms.append(one)
		if waiting:
			continue
		if hardest < 0 or lost > _graph.rooms[hardest]["lost"]:
			hardest = i
		if lost >= health:
			one["falls"] = true
			fallen.append(str(i + 1))
			# Goes on from here as if starting again, to see how hard the rest is.
			health = most
		else:
			health -= lost
		var found := _healing(room)
		most += found[1]
		_graph.most = maxf(_graph.most, most)
		# Full is full.
		one["found"] = minf(found[0], most - health)
		health += one["found"]
	if way.is_empty():
		_graph_words.text = ""
	elif waiting:
		_graph_words.text = "Fighting it out..."
	elif fallen:
		_graph_words.text = "Falls in room %s; after that it goes on with full health." % ", ".join(fallen)
	else:
		_graph_words.text = "Gets through with about %.1f of %d health." % [health, int(most)]
		if hardest >= 0 and _graph.rooms[hardest]["lost"] > 0.0:
			_graph_words.text += " Hardest: room %d." % (hardest + 1)
	_graph_words.tooltip_text = "Each fight is played %d times in an empty room; the graph shows the average. Pits, pillars, spikes and arrows are not counted; enemies that are only sometimes there count as there." % Measure.Trial.rule("quick")
	_graph_words.mouse_filter = Control.MOUSE_FILTER_PASS
	_graph.visible = not way.is_empty()
	_graph.queue_redraw()


## What a room gives back on average: [health, more max_health].
func _healing(room: DungeonRoom) -> Array[float]:
	var health := 0.0
	var more := 0.0
	var heart := float(_measure.numbers.get("heart_health", 1))
	for thing: DungeonThing in room.things:
		if thing == null:
			continue
		if thing.does() == "enemy":
			var foe := EnemyDef.read(thing.enemy)
			if foe:
				health += thing.chance * foe.heart_chance * heart
			continue
		if thing.does() == "breaks":
			health += thing.chance * _hearts(thing.rules(), heart)
		if thing.does() in ["breaks", "chest"] and thing.price() == 0:
			for change: ValueChange in thing.gives:
				if change and change.value == "health":
					health += thing.chance * change.amount
				elif change and change.value == "max_health":
					more += thing.chance * change.amount
	return [health, more]


func _create_typed() -> void:
	var title := _typed_name.text.strip_edges()
	if title:
		_typed_name.text = ""
		create(title)


func refresh() -> void:
	if not is_visible_in_tree():
		return
	DungeonLists.forget()
	read_values()
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	var all := keys()
	if def == null and not all.is_empty():
		def = read(all[0])
	_checked = ""
	# Rooms and enemies may have been changed in the other tabs.
	_shelf = null
	_measure.forget()
	_enemies = EnemyDef.all()
	_fill_list()
	_build_all()
	_map.fit.call_deferred()


func select(key: String) -> void:
	_choose([])
	shown = 1
	super(key)


func _step(from: Array[Resource], to: Array[Resource]) -> void:
	_choose([])
	super(from, to)


func _choose(numbers: Array[int]) -> void:
	many = numbers
	selected = numbers[-1] if numbers else -1


func _on_changed(rebuild: bool) -> void:
	_checked = ""
	_fill_list()
	if rebuild:
		_build_all.call_deferred()
	else:
		_show_plan()


func _build_all() -> void:
	_show_plan()
	_build_bar()
	_build_form()


func by_hand() -> bool:
	return def != null and def.mode == DungeonDef.Mode.BY_HAND


func _show_plan() -> void:
	clear(_shown_problems)
	_map.look = def
	_map.can_edit = by_hand()
	_map.marks.clear()
	var none: Array[DungeonPlace] = []
	if _shelf == null:
		_shelf = RoomShelf.new()
	plan = DungeonPlan.new(def.make(shown, _shelf) if def else none, _shelf)
	if many.any(func(number: int) -> bool: return number >= plan.places.size()):
		_choose([])
	_map.plan = plan
	_map.selected = selected
	_map.many = many
	_map.route = plan.route() if show_route else PackedInt32Array()
	_shown_facts.text = facts(plan)
	_show_graph()
	if def:
		for problem in problems():
			var at: int = problem["place"]
			if at >= 0:
				_map.marks.append(at)
			var item := button(_shown_problems, "⚠ " + problem["text"], pick.bind(at))
			item.flat = true
			item.alignment = HORIZONTAL_ALIGNMENT_LEFT
			item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			item.add_theme_color_override("font_color", Color("#ffcc66"))
	_map.queue_redraw()


## [{text, place}]
func problems() -> Array[Dictionary]:
	var result := plan.problems()
	if by_hand():
		if plan.places.is_empty():
			result.append({"text": "The dungeon is empty. Add a room.", "place": -1})
	elif DungeonLists.is_checked("random"):
		var kinds := {}
		for key in def.pool:
			var room := DungeonRoom.read(key)
			if room and def.pool[key] > 0.0:
				kinds[room.kind] = true
				if room.doors.is_empty():
					result.append({"text": "\"%s\" has no door, so it is never used." % room.name, "place": -1})
		var steps: Array[DungeonStep] = def.recipe()
		var missing := false
		for at in steps.size():
			if kinds.has(steps[at].kind):
				continue
			var what := MadeLists.title(DungeonLists.ROOM_KINDS, steps[at].kind)
			if at == 0 or steps[at].needed:
				missing = true
				result.append({"text": "The step \"%s\" needs a room of the kind \"%s\". Tick one below, or choose the kind in the Rooms page." % [steps[at].name, what], "place": -1})
			else:
				result.append({"text": "The step \"%s\" is left out: there is no room of the kind \"%s\"." % [steps[at].name, what], "place": -1})
		if not missing and plan.places.is_empty():
			result.append({"text": "The rooms do not fit together. They need more doors, or fewer rooms are wanted, or a key finds no place.", "place": -1})
	if DungeonLists.is_checked("next") and def.next and DungeonDef.read(def.next) == null:
		result.append({"text": "The next dungeon \"%s\" does not exist." % def.next, "place": -1})
	return result


## "9 rooms, 12 enemies, 3 chests. 5 rooms to the stairs."
static func facts(of: DungeonPlan) -> String:
	if of.places.is_empty():
		return ""
	var way := of.way_to_stairs()
	return "%d rooms, %d enemies, %d chests.%s" % [of.places.size(), of.count("enemy"), of.count("chest"),
		" The stairs are %d room%s from the start." % [way, "" if way == 1 else "s"] if way > 0 else ""]


func _fill_list() -> void:
	clear(_shown_list)
	for key in keys():
		var dungeon: DungeonDef = read(key)
		var item := button(_shown_list, dungeon.name, select.bind(key), "Random" if dungeon.mode == DungeonDef.Mode.RANDOM else "Made by hand")
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.toggle_mode = true
		item.clip_text = true
		item.button_pressed = dungeon == def


## What a pot or a crate leaves behind, in health.
func _hearts(rules: Dictionary, heart: float) -> float:
	var result := 0.0
	var left := 1.0
	for what: String in ["leaves", "or_leaves"]:
		if rules[what] == "":
			continue
		var chance := minf(float(_measure.numbers.get(rules[what + "_as"], 0.0)) if rules[what + "_as"] else rules[what + "_chance"] / 100.0, left)
		left -= chance
		var pickup := DungeonLists.whole(DungeonLists.PICKUPS, rules[what])
		if pickup["changes"] == "health":
			result += chance * (float(_measure.numbers.get(pickup["count_as"], heart)) if pickup["count_as"] else float(pickup["count"]))
	return result


# --- Above the map ------------------------------------------------------------


func _build_bar() -> void:
	clear(_bar)
	if def == null:
		return
	if by_hand():
		button(_bar, "+ Room", func() -> void: _ask_room(-1, Vector2i.ZERO), "Adds a room to a door that is still free")
		button(_bar, "+ Random room", add_random, "Any room that fits, at the selected room or wherever a door is free")
	else:
		button(_bar, "Another one", func() -> void:
			shown += 1
			_choose([])
			_build_all()
			_map.fit(), "Every game puts the rooms together anew; this shows a different one")
		var box := number_box(shown, 1, 999999, 1, func(to: float) -> void:
			shown = int(to)
			_choose([])
			_show_plan()
			_map.fit())
		box.tooltip_text = "The same number is always the same dungeon"
		_bar.add_child(box)
		button(_bar, "Check %d" % CHECKS, check_many, "Makes %d of them and looks whether each can be finished" % CHECKS)
		button(_bar, "Keep as hand-made", keep, "Makes a new dungeon of these rooms that can be changed by hand")
	button(_bar, "Show all", _map.fit)
	var way := button(_bar, "Route", func() -> void:
		show_route = not show_route
		_show_plan(), "The order in which a player sees the rooms who looks everywhere before taking the stairs")
	way.toggle_mode = true
	way.button_pressed = show_route
	button(_bar, "▶ In the game", try_in_game, "Starts the game in this dungeon")
	button(_bar, "▶ From here", try_in_game.bind(true), "Starts in the selected room, with the keys the player would have by then")
	if _checked:
		label(_bar, _checked).custom_minimum_size.x = 300 * unit


## Many random dungeons at once: does each have a way to its end?
func check_many() -> void:
	_checked = check_text()
	_build_bar()


func check_text() -> String:
	var good := 0
	var rooms := PackedInt32Array()
	var foes := PackedInt32Array()
	var ways := PackedInt32Array()
	for i in range(1, CHECKS + 1):
		var made := DungeonPlan.new(def.make(i, _shelf), _shelf)
		if made.places.is_empty():
			continue
		if made.problems().is_empty():
			good += 1
		rooms.append(made.places.size())
		foes.append(made.count("enemy"))
		ways.append(made.way_to_stairs())
	if rooms.is_empty():
		return "None of %d fit together." % CHECKS
	return "%d of %d can be finished. %s rooms, %s enemies, %s rooms to the stairs." % [good, CHECKS, _span(rooms), _span(foes), _span(ways)]


static func _span(numbers: PackedInt32Array) -> String:
	numbers.sort()
	return str(numbers[0]) if numbers[0] == numbers[-1] else "%d - %d" % [numbers[0], numbers[-1]]


## The random dungeon on the screen becomes one made by hand.
func keep() -> void:
	if plan.places.is_empty():
		return
	var made: DungeonDef = def.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	made.name = "%s %d" % [def.name, shown]
	made.mode = DungeonDef.Mode.BY_HAND
	made.places.assign(plan.places)
	add(made, made.name)


func try_in_game(from_here := false) -> void:
	var scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if scene == "":
		OS.alert("The project has no main scene yet. Choose one in Project Settings > Application > Run.")
	elif from_here and selected < 0:
		OS.alert("Click the room to start in first.")
	elif def:
		OS.set_environment("TRY_NUMBER", str(shown))
		if from_here:
			OS.set_environment("TRY_PLACE", str(selected))
		play_with("TRY_DUNGEON", def.id(), scene)
		await get_tree().create_timer(2.0).timeout
		OS.unset_environment("TRY_NUMBER")
		OS.unset_environment("TRY_PLACE")


# --- Rooms on the map ---------------------------------------------------------


func pick(at: int) -> void:
	var one: Array[int] = []
	if at >= 0:
		one.append(at)
	pick_many(one)


func pick_many(numbers: Array[int]) -> void:
	_choose(numbers)
	_map.selected = selected
	_map.many = many
	_map.queue_redraw()
	_graph.selected = selected
	_graph.queue_redraw()
	_build_form.call_deferred()


func move_rooms(numbers: Array[int], by: Vector2i) -> void:
	remember()
	for number in numbers:
		plan.places[number].at += by
	_choose(numbers)
	changed(true)


## Turns the selected rooms a quarter to the right, or flips left and right. Several stay joined.
func turn_rooms(flip := false) -> void:
	var numbers := many.filter(func(number: int) -> bool: return plan.rooms[number] != null)
	if numbers.is_empty():
		return
	remember()
	var before := _box_of(numbers)
	for number: int in numbers:
		var place := plan.places[number]
		var old := plan.rooms[number]
		if flip:
			place.turns = posmod(-place.turns, 4)
			place.flipped = not place.flipped
		else:
			place.turns = (place.turns + 1) % 4
		var now := _shelf.of(place)
		# The doors keep their order, so each lock finds its door again.
		var locks := {}
		for i in old.doors.size():
			if place.locks.has(old.doors[i]):
				locks[now.doors[i]] = place.locks[old.doors[i]]
		place.locks = locks
		var inside := place.at - before.position
		place.at = before.position + (Vector2i(before.size.x - inside.x - old.size().x, inside.y) if flip else Vector2i(before.size.y - inside.y - old.size().y, inside.x))
	# Around the middle, and then to the nearest door.
	plan = DungeonPlan.new(plan.places, _shelf)
	_map.plan = plan
	var after := _box_of(numbers)
	var wish := (Vector2(before.size) - Vector2(after.size)) / 2.0
	var by := _map.snapped_move(many, wish)
	for number: int in numbers:
		plan.places[number].at += by
	changed(true)


func _box_of(numbers: Array) -> Rect2i:
	var result := Rect2i()
	for number: int in numbers:
		var box := Rect2i(plan.places[number].at, plan.rooms[number].size())
		result = box if result.size == Vector2i.ZERO else result.merge(box)
	return result


## An ordinary room, whichever fits.
func add_random() -> void:
	var all := DungeonRoom.all()
	var able := all.keys().filter(func(key: String) -> bool: return not all[key].count("start") and not all[key].count("stairs"))
	able.shuffle()
	for key: String in able:
		if _free_place(key) != null:
			add_room(key)
			return
	OS.alert("No room fits at a free door.")


## Which room goes here? place -1: any free door will do.
func _ask_room(place: int, door: Vector2i) -> void:
	_menu.clear()
	var all := DungeonRoom.all()
	for key in all:
		if place < 0 or _fit_at(key, place, door) != null:
			_menu.add_icon_item(DefinitionsWindow.swatch(MadeLists.value(DungeonLists.ROOM_KINDS, all[key].kind, "color")), all[key].name)
			_menu.set_item_metadata(-1, key)
	if _menu.item_count == 0:
		_menu.add_item("No room fits here")
		_menu.set_item_disabled(-1, true)
	_menu_done = func(key: String) -> void: add_room(key, place, door)
	_popup_menu()


func _popup_menu() -> void:
	_menu.reset_size()
	_menu.position = Vector2i(get_screen_position() + get_local_mouse_position())
	_menu.popup()


func _taken() -> Dictionary[Vector2i, bool]:
	var result: Dictionary[Vector2i, bool] = {}
	for cell in plan.owner:
		result[cell] = true
	return result


func _fit_at(key: String, place: int, door: Vector2i) -> DungeonPlace:
	return DungeonMaker.fitting(_taken(), key, plan.places[place].at + door, plan.rooms[place].door_way(door), true, _shelf)


## At a free door of the selected room, or of any other; null: it fits nowhere.
func _free_place(key: String) -> DungeonPlace:
	var order := range(plan.places.size() - 1, -1, -1)
	if selected >= 0:
		order.erase(selected)
		order.push_front(selected)
	for i: int in order:
		if plan.rooms[i] == null:
			continue
		var open := plan.open_doors(i)
		for free in plan.rooms[i].doors:
			if plan.rooms[i].has_door(free) and not open.has(free):
				var found := _fit_at(key, i, free)
				if found:
					return found
	return null


## Adds a room at a door; place -1: at the selected room, or at any room with a free door that fits.
## It is turned if it does not fit otherwise.
func add_room(key: String, place := -1, door := Vector2i.ZERO) -> void:
	var made := _fit_at(key, place, door) if place >= 0 else _free_place(key)
	remember()
	# Without a door that fits it stands beside the others and can be dragged.
	if made == null:
		made = _new_place(key, Vector2i(_map.area().end.x + 2, _map.area().position.y) if plan.places else Vector2i.ZERO)
	def.places.append(made)
	_choose([def.places.size() - 1])
	changed(true)
	_map.fit.call_deferred()


func remove_room(at: int) -> void:
	_choose([at])
	remove_rooms()


func remove_rooms() -> void:
	if many.is_empty():
		return
	remember()
	for place: DungeonPlace in many.map(func(number: int) -> DungeonPlace: return plan.places[number]):
		def.places.erase(place)
	_choose([])
	changed(true)


func _on_map_key(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or not by_hand():
		return
	if event.is_command_or_control_pressed() and event.keycode in [KEY_Z, KEY_Y]:
		if event.keycode == KEY_Y or event.shift_pressed:
			redo()
		else:
			undo()
	elif event.keycode == KEY_DELETE and many:
		remove_rooms()
	elif event.keycode == KEY_R and many:
		turn_rooms()
	elif event.keycode == KEY_F and many:
		turn_rooms(true)
	else:
		return
	_map.accept_event()


## What is between these two rooms?
func _ask_lock(joint: Dictionary) -> void:
	_menu.clear()
	_menu.add_radio_check_item("Open")
	_menu.set_item_metadata(-1, "")
	_menu.set_item_checked(-1, joint["lock"] == "")
	for key: String in MadeLists.records(DungeonLists.LOCKS):
		_menu.add_radio_check_item(MadeLists.title(DungeonLists.LOCKS, key))
		_menu.set_item_metadata(-1, key)
		_menu.set_item_checked(-1, joint["lock"] == key)
		var picture := DungeonLists.lock(key)["key_picture" if DungeonLists.lock(key)["opens"] == "key" else "picture"] as Texture2D
		_menu.set_item_icon(-1, picture if picture else DefinitionsWindow.swatch(DungeonLists.lock(key)["color"]))
		_menu.set_item_icon_modulate(-1, DungeonLists.lock(key)["color"] if picture else Color.WHITE)
	_menu.add_separator()
	_menu.add_item("Change this list...")
	_menu.set_item_metadata(-1, "+change")
	_menu_done = func(key: String) -> void:
		if key == "+change":
			open_definitions(DungeonLists.LOCKS["file"], joint["lock"])
		else:
			set_lock(joint, key)
	_popup_menu()


func set_lock(joint: Dictionary, lock: String) -> void:
	remember()
	plan.places[joint["b"]].locks.erase(joint["door_b"])
	if lock:
		plan.places[joint["a"]].locks[joint["door_a"]] = lock
	else:
		plan.places[joint["a"]].locks.erase(joint["door_a"])
	changed(true)


func set_key(at: int, key: String) -> void:
	remember()
	plan.places[at].key = key
	changed(true)


# --- Form ---------------------------------------------------------------------


func _build_form() -> void:
	clear(_shown_form)
	if def == null:
		label(_shown_form, "Add your first dungeon on the left, or let the Dungeon Maker put some together. Its rooms are drawn on the page Rooms.")
		return
	if many.size() > 1:
		label(_shown_form, "%d rooms selected" % many.size(), "title")
		if by_hand():
			_room_buttons()
		_shown_form.add_child(HSeparator.new())
	elif selected >= 0 and selected < plan.places.size():
		_build_place()
		_shown_form.add_child(HSeparator.new())
	head_row(_shown_form)
	var parts := {
		"name": ["Name", func(box: Control, _title: String) -> void: box.add_child(line(def, "name", "Name, as the player sees it"))],
		"mode": ["Made", _mode_box],
	}
	if not by_hand():
		parts["steps"] = ["Put together from", _steps_box]
		parts["rules"] = ["Rules", _rules_box]
		parts["pool"] = ["Rooms it can use", _pool_box]
	parts.merge({
		"next": ["The stairs lead to", _next_box],
		"says": ["Says", func(box: Control, title: String) -> void: titled(box, title, line(def, "says", "Written when it begins, instead of its name"))],
		"gives": ["At the end", func(box: Control, title: String) -> void:
			var inside := section(box, title, not def.gives.is_empty())
			label(inside, "When the player goes down the stairs:", "dim")
			changes_box(inside, def.gives)],
		"look": ["Look", _look_box],
	})
	form(_shown_form, def, parts)


func _mode_box(box: Control, _title: String) -> void:
	box.add_child(options(["Made by hand", "Random, new in every game"], def.mode, func(to: int) -> void:
		remember()
		def.mode = to
		_choose([])
		changed(true)
		_map.fit.call_deferred()))
	if by_hand():
		label(box, "Click a yellow + on the map to join a room there. Click a green dot to lock that door. Drag rooms; double-click one to draw it. Shift: select several. R turns, F flips.", "dim")


func _next_box(box: Control, title: String) -> void:
	var others: Array[Dictionary] = [{"key": "", "title": "The end of the game", "group": ""}]
	for key in keys():
		others.append({"key": key, "title": read(key).name + (" (again)" if key == def.id() else ""), "group": ""})
	titled(box, title, picker(others, def.next, func(key: String) -> void:
		remember()
		def.next = key
		changed()))


func _look_box(box: Control, title: String) -> void:
	titled(box, title, record_picker(DungeonLists.LOOKS, def.look, func(key: String) -> void:
		remember()
		def.look = key
		changed(true)))
	var own: bool = def.floor_color != Color.WHITE or def.wall_color != Color.WHITE or def.floor_picture or def.wall_picture or def.wall_front_picture or def.pit_picture
	var inside := section(box, "Only here different", own)
	color_row(inside, "Floor colored", def, "floor_color")
	color_row(inside, "Walls colored", def, "wall_color")
	label(inside, "Your own pictures; one picture is one cell. Empty: those of the look.", "dim")
	var pictures := flow(inside)
	for pair: Array in [["Floor", "floor_picture"], ["Wall", "wall_picture"], ["Front", "wall_front_picture"], ["Pit", "pit_picture"]]:
		picture_of(pictures, def, pair[1], pair[0], 46.0)


func _build_place() -> void:
	var place := plan.places[selected]
	label(_shown_form, plan.title(selected), "title")
	var parts := {"about": ["Where it is", func(box: Control, _title: String) -> void:
		var steps := plan.steps[selected]
		label(box, "The player begins here." if steps == 0 else "%d room%s from the start." % [steps, "" if steps == 1 else "s"] if steps > 0 else "It cannot be reached.", "dim")]}
	if by_hand():
		parts["key"] = ["Key lying here", _key_row.bind(selected)]
	form(_shown_form, place, parts)
	var buttons := HFlowContainer.new()
	_shown_form.add_child(buttons)
	button(buttons, "Draw this room", func() -> void: room_wanted.emit(place.room), "Opens it on the page Rooms; it changes in every dungeon it is in")
	if by_hand():
		_room_buttons()


func _key_row(box: Control, title: String, at: int) -> void:
	var things: Array[Dictionary] = [{"key": "", "title": "None", "group": ""}]
	for key: String in DungeonLists.keys():
		things.append({"key": key, "title": MadeLists.title(DungeonLists.LOCKS, key), "group": "", "icon": DefinitionsWindow.swatch(DungeonLists.lock(key)["color"])})
	titled(box, title, picker(things, plan.places[at].key, func(key: String) -> void: set_key(at, key)))
	if plan.places[at].key and plan.rooms[at]:
		var room := plan.rooms[at]
		var chest := room.thing_at(room.key_cell()) != null
		label(box, "It is in the chest." if chest else "It appears when all enemies are dead." if room.closes else "It lies on the floor.", "dim")


func _room_buttons() -> void:
	var row := HFlowContainer.new()
	_shown_form.add_child(row)
	button(row, "Turn", turn_rooms.bind(false), "A quarter to the right (R). Only here; the room itself stays as it is.")
	button(row, "Flip", turn_rooms.bind(true), "Left and right (F)")
	button(row, "Take away", remove_rooms, "Delete key")


# --- Random dungeons ----------------------------------------------------------


## The steps one below the other; each opens when it is clicked.
func _steps_box(box: Control, title: String) -> void:
	label(box, title, "title")
	label(box, "One after the other, from top to bottom.", "dim")
	var steps: Array[DungeonStep] = def.recipe()
	for at in steps.size():
		_step_card(box, steps, at)
	var row := HFlowContainer.new()
	box.add_child(row)
	button(row, "+ Step", func() -> void:
		change_steps(func(list: Array) -> void:
			var made := DungeonStep.new()
			made.kind = "normal" if MadeLists.has(DungeonLists.ROOM_KINDS, "normal") else MadeLists.records(DungeonLists.ROOM_KINDS).keys()[0]
			list.append(made)
			_open_step = list.size() - 1))
	starts_menu(row, "Take a recipe", DungeonLists.RECIPES, Callable(), take_recipe)
	button(row, "Keep as a recipe...", func() -> void: ask_keep(DungeonLists.RECIPES, def.name, {"steps": def.recipe().map(func(step: DungeonStep) -> Dictionary: return step.as_record())}), "Other dungeons can then be put together the same way")


## Which step is open.
var _open_step := -1


func take_recipe(key: String) -> void:
	change_steps(func(list: Array) -> void:
		list.clear()
		for record: Dictionary in MadeLists.record(DungeonLists.RECIPES, key).get("steps", []):
			list.append(DungeonStep.from_record(record)))
	_map.fit.call_deferred()


## how: func(list of steps)
func change_steps(how: Callable) -> void:
	remember()
	def.own_steps()
	var list: Array = def.steps.duplicate()
	how.call(list)
	def.steps.assign(list)
	_choose([])
	changed(true)


const WHERE := {"anywhere": "wherever a door is free", "far": "as far from the start as possible", "near": "as close to the start as possible", "last": "behind the last room", "step": "behind the rooms of the step before"}


func _step_card(parent: Control, steps: Array[DungeonStep], at: int) -> void:
	var step := steps[at]
	var box := card(parent)
	var head := HBoxContainer.new()
	box.add_child(head)
	var is_open := _open_step == at
	var many_text := str(step.from) if step.to <= step.from else "%d–%d" % [step.from, step.to]
	var opener := button(head, "%s %s× %s" % ["▾" if is_open else "▸", many_text, step.name], func() -> void:
		_open_step = -1 if is_open else at
		_build_form.call_deferred(), step_words(step))
	opener.flat = true
	opener.alignment = HORIZONTAL_ALIGNMENT_LEFT
	opener.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opener.clip_text = true
	if step.lock:
		var mark := TextureRect.new()
		mark.texture = DungeonLists.lock(step.lock)["picture"]
		mark.modulate = DungeonLists.lock(step.lock)["color"]
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.custom_minimum_size = Vector2(18, 18) * unit
		mark.tooltip_text = MadeLists.title(DungeonLists.LOCKS, step.lock)
		head.add_child(mark)
	button(head, "↑", func() -> void:
		change_steps(func(list: Array) -> void:
			var one: Variant = list.pop_at(at)
			list.insert(at - 1, one)
			_open_step = -1), "Earlier").disabled = at == 0
	button(head, "×", func() -> void: change_steps(func(list: Array) -> void: list.remove_at(at)), "Remove")
	if not is_open:
		return
	# The usual steps are only made up; they have to be its own before one is changed.
	var put := func(property: String, to: Variant, rebuild := true) -> void:
		remember()
		def.own_steps()
		def.steps[at].set(property, to)
		changed(rebuild)
	var name_edit := LineEdit.new()
	name_edit.text = step.name
	name_edit.text_submitted.connect(func(text: String) -> void: put.call("name", text))
	name_edit.focus_exited.connect(func() -> void:
		if name_edit.text != step.name and name_edit.is_inside_tree():
			put.call("name", name_edit.text, false))
	titled(box, "Name", name_edit)
	form(box, step, {
		"kind": ["Kind of room", func(inside: Control, title: String) -> void: titled(inside, title, record_picker(DungeonLists.ROOM_KINDS, step.kind, func(key: String) -> void: put.call("kind", key)))],
		"count": ["How many", func(inside: Control, title: String) -> void:
			var row := HBoxContainer.new()
			row.add_child(number_box(step.from, 0, 60, 1, func(to: float) -> void: put.call("from", int(to), false)))
			row.add_child(caption("to"))
			row.add_child(number_box(maxi(step.to, step.from), 0, 60, 1, func(to: float) -> void: put.call("to", int(to), false)))
			titled(inside, title, row)],
		"where": ["Where", func(inside: Control, title: String) -> void:
			var pick := options(WHERE.values(), WHERE.keys().find(step.where), func(to: int) -> void: put.call("where", WHERE.keys()[to]))
			pick.clip_text = true
			pick.fit_to_longest_item = false
			pick.custom_minimum_size.x = 110 * unit
			titled(inside, title, pick)],
		"lock": ["Locked", func(inside: Control, title: String) -> void:
			titled(inside, title, record_picker(DungeonLists.LOCKS, step.lock, func(key: String) -> void: put.call("lock", key), "(open)"))
			if step.lock and DungeonLists.lock(step.lock)["opens"] == "key":
				titled(inside, "Its key is in", record_picker(DungeonLists.ROOM_KINDS, step.key_in, func(key: String) -> void: put.call("key_in", key), "(any, far from the start)"))],
		"more": ["More", func(inside: Control, _title: String) -> void:
			var away := number_box(step.away, 0, 60, 1, func(to: float) -> void: put.call("away", int(to), false))
			away.suffix = "rooms"
			titled(inside, "From the start at least", away)
			for one: Array in [["ends", "Nothing goes on behind it"], ["needed", "Without such a room there is no dungeon"]]:
				var made := CheckBox.new()
				made.text = one[1]
				made.button_pressed = step.get(one[0])
				made.toggled.connect(func(on: bool) -> void: put.call(one[0], on))
				inside.add_child(made)],
	})


static func step_words(step: DungeonStep) -> String:
	var text := "%s, %s" % [MadeLists.title(DungeonLists.ROOM_KINDS, step.kind), WHERE.get(step.where, step.where)]
	if step.lock:
		text += "\nLocked: %s" % MadeLists.title(DungeonLists.LOCKS, step.lock)
	return text


func _rules_box(box: Control, _title: String) -> void:
	tick(box, def, "rooms_turn", "Rooms may be turned", "The same room can also stand turned or flipped, so fewer rooms go further")
	tick(box, def, "harder_later", "Hard rooms come later", "Rooms of a higher level are more likely far from the start. The level is on the page Rooms; \"Measure\" finds it out")
	number_row(box, "The same room at most", def, "same_room_most", 0, 60, 1, "times", "0: does not matter")


func _pool_box(box: Control, title: String) -> void:
	var inside := section(box, title, true)
	label(inside, "2 is picked twice as often as 1; 0 never.", "dim")
	var row := HFlowContainer.new()
	inside.add_child(row)
	for one: Array in [["All", 1.0], ["None", 0.0]]:
		button(row, one[0], func() -> void:
			remember()
			for key: String in DungeonRoom.all():
				def.pool[key] = one[1]
			changed(true))
	var all := DungeonRoom.all()
	for kind: String in MadeLists.records(DungeonLists.ROOM_KINDS):
		var mine := all.keys().filter(func(key: String) -> bool: return all[key].kind == kind)
		if mine.is_empty():
			continue
		label(inside, MadeLists.title(DungeonLists.ROOM_KINDS, kind), "dim")
		for key: String in mine:
			var line_row := HBoxContainer.new()
			inside.add_child(line_row)
			line_row.add_child(MiniRoom.new(all[key], 26 * unit))
			line_row.add_child(short_caption(all[key].name + (" · %d" % all[key].level if all[key].level else "")))
			line_row.add_child(number_box(def.pool.get(key, 0.0), 0, 10, 0.5, func(to: float) -> void:
				remember()
				def.pool[key] = to
				changed()))
