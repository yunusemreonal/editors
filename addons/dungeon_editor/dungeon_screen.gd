@tool
extends "res://addons/value_rows/value_screen.gd"
## The "Dungeons" tab: rooms joined door to door by hand, or the rules for a random dungeon.
## It says when a room cannot be reached or a key lies behind its own lock.

const Map = preload("dungeon_map.gd")
const MiniRoom = preload("mini_room.gd")
const HardGraph = preload("hard_graph.gd")
const Measure = preload("res://mechanics/enemies/fight_meter.gd")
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
## How good the player of the graph is.
var skill := Measure.Trial.Skill.AVERAGE

var _list: VBoxContainer
var _form: VBoxContainer
var _new_name: LineEdit
var _map: Map
var _bar: HFlowContainer
var _facts: Label
var _warnings: VBoxContainer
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


func make_new(title: String) -> Resource:
	var made := DungeonDef.new()
	made.name = title
	# Something to begin with: the first room.
	var rooms := DungeonRoom.all()
	for key in rooms:
		if rooms[key].kind == DungeonRoom.Kind.START:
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
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", roundi(10 * unit))
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 250 * unit
	split.add_child(left)
	var row := HBoxContainer.new()
	left.add_child(row)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New dungeon"
	_new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	row.add_child(_new_name)
	button(row, "Add", _create_typed)
	# The list above, everything about the selected one below it; the rest of the screen is for drawing.
	var halves := VSplitContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(halves)
	_list = _scroll(halves)
	_form = _scroll(halves)
	_list.get_parent().size_flags_stretch_ratio = 0.3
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
	_facts = label(middle, "")
	_build_graph(middle)
	_warnings = VBoxContainer.new()
	_warnings.add_theme_constant_override("separation", 0)
	middle.add_child(_warnings)


func _build_graph(into: Control) -> void:
	var row := HFlowContainer.new()
	into.add_child(row)
	row.add_child(caption("Difficulty for"))
	var names: Array = Measure.Trial.SKILL_NAMES.slice(Measure.Trial.Skill.BEGINNER)
	for i in names.size():
		names[i] = "%s %s player" % ["an" if names[i] == "Average" else "a", names[i].to_lower()]
	row.add_child(options(names, skill - Measure.Trial.Skill.BEGINNER, func(to: int) -> void:
		skill = to + Measure.Trial.Skill.BEGINNER as Measure.Trial.Skill
		_show_graph()))
	_graph_words = label(row, "")
	_graph_words.custom_minimum_size.x = 420 * unit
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
	_graph_words.tooltip_text = "Each fight is played %d times in an empty room; the graph shows the average. Pits, pillars, spikes and arrows are not counted; enemies that are only sometimes there count as there." % Measure.FIGHTS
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
		match thing.kind:
			DungeonThing.Kind.POT:
				health += thing.chance * float(_measure.numbers.get("pot_heart_chance", 0.0)) * heart
			DungeonThing.Kind.ENEMY:
				var foe := EnemyDef.read(thing.enemy)
				if foe:
					health += thing.chance * foe.heart_chance * heart
			DungeonThing.Kind.CHEST:
				for change: ValueChange in thing.gives:
					if change and change.value == "health":
						health += thing.chance * change.amount
					elif change and change.value == "max_health":
						more += thing.chance * change.amount
	return [health, more]


func _scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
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
	if not is_visible_in_tree():
		return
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


func undo() -> void:
	_choose([])
	super()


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
	clear(_warnings)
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
	_facts.text = facts(plan)
	_show_graph()
	if def:
		for problem in problems():
			var at: int = problem["place"]
			if at >= 0:
				_map.marks.append(at)
			var item := button(_warnings, "⚠ " + problem["text"], pick.bind(at))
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
	else:
		var kinds := {}
		for key in def.pool:
			var room := DungeonRoom.read(key)
			if room and def.pool[key] > 0.0:
				kinds[room.kind] = true
				if room.doors.is_empty():
					result.append({"text": "\"%s\" has no door, so it is never used." % room.name, "place": -1})
		if not kinds.has(DungeonRoom.Kind.START):
			result.append({"text": "A random dungeon needs a room of the kind \"First room\". Choose the kind in the Rooms tab.", "place": -1})
		elif not kinds.has(DungeonRoom.Kind.NORMAL):
			result.append({"text": "Tick at least one ordinary room.", "place": -1})
		elif plan.places.is_empty():
			result.append({"text": "The rooms do not fit together. Ordinary rooms need more doors, or fewer rooms are wanted.", "place": -1})
		if not kinds.has(DungeonRoom.Kind.GOAL):
			result.append({"text": "There is no room of the kind \"Last room\", so the dungeon just stops somewhere.", "place": -1})
	if def.next and DungeonDef.read(def.next) == null:
		result.append({"text": "The next dungeon \"%s\" does not exist." % def.next, "place": -1})
	return result


## "9 rooms, 12 enemies, 3 chests. 5 rooms to the stairs."
static func facts(of: DungeonPlan) -> String:
	if of.places.is_empty():
		return ""
	var way := of.way_to_stairs()
	return "%d rooms, %d enemies, %d chests.%s" % [of.places.size(), of.count(DungeonThing.Kind.ENEMY), of.count(DungeonThing.Kind.CHEST),
		" The stairs are %d room%s from the start." % [way, "" if way == 1 else "s"] if way > 0 else ""]


func _fill_list() -> void:
	clear(_list)
	for key in keys():
		var dungeon: DungeonDef = read(key)
		var item := button(_list, dungeon.name, select.bind(key), "Random" if dungeon.mode == DungeonDef.Mode.RANDOM else "Made by hand")
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.toggle_mode = true
		item.button_pressed = dungeon == def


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
		foes.append(made.count(DungeonThing.Kind.ENEMY))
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
		var locks: Dictionary[Vector2i, int] = {}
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
	var able := all.keys().filter(func(key: String) -> bool: return all[key].kind == DungeonRoom.Kind.NORMAL)
	able.shuffle()
	for key: String in able:
		if _free_place(key) != null:
			add_room(key)
			return
	OS.alert("No ordinary room fits at a free door.")


## Which room goes here? place -1: any free door will do.
func _ask_room(place: int, door: Vector2i) -> void:
	_menu.clear()
	var all := DungeonRoom.all()
	for key in all:
		if place < 0 or _fit_at(key, place, door) != null:
			_menu.add_item(all[key].name)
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
	if event.keycode == KEY_Z and event.is_command_or_control_pressed():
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


## Which key opens this door?
func _ask_lock(joint: Dictionary) -> void:
	_menu.clear()
	for color in DungeonPlace.LOCK_NAMES.size():
		_menu.add_radio_check_item(DungeonPlace.LOCK_NAMES[color])
		_menu.set_item_metadata(-1, color)
		_menu.set_item_checked(-1, joint["lock"] == color)
	_menu_done = func(color: int) -> void: set_lock(joint, color)
	_popup_menu()


func set_lock(joint: Dictionary, color: int) -> void:
	remember()
	plan.places[joint["b"]].locks.erase(joint["door_b"])
	if color:
		plan.places[joint["a"]].locks[joint["door_a"]] = color
	else:
		plan.places[joint["a"]].locks.erase(joint["door_a"])
	changed(true)


func set_key(at: int, color: int) -> void:
	remember()
	plan.places[at].key = color
	changed(true)


# --- Form ---------------------------------------------------------------------


func _build_form() -> void:
	clear(_form)
	if def == null:
		label(_form, "Add your first dungeon on the left. Its rooms are drawn in the Rooms tab.")
		return
	if many.size() > 1:
		label(_form, "%d rooms selected" % many.size(), "title")
		if by_hand():
			_room_buttons()
		_form.add_child(HSeparator.new())
	elif selected >= 0 and selected < plan.places.size():
		_build_place()
		_form.add_child(HSeparator.new())
	head_row(_form)
	_form.add_child(line(def, "name", "Name, as the player sees it"))
	_form.add_child(options(["Made by hand", "Random, new in every game"], def.mode, func(to: int) -> void:
		remember()
		def.mode = to
		_choose([])
		changed(true)
		_map.fit.call_deferred()))
	if by_hand():
		label(_form, "Click a yellow + on the map to join a room there. Click a green dot to lock that door. Drag rooms; double-click one to draw it. Shift: select several. R turns, F flips.", "dim")
	else:
		_build_random()
	label(_form, "The stairs lead to", "title")
	var others: Array[Dictionary] = [{"key": "", "title": "The end of the game", "group": ""}]
	for key in keys():
		others.append({"key": key, "title": read(key).name + (" (again)" if key == def.id() else ""), "group": ""})
	_form.add_child(picker(others, def.next, func(key: String) -> void:
		remember()
		def.next = key
		changed()))
	label(_form, "Look", "title")
	for pair: Array in [["Floor", "floor_color"], ["Walls", "wall_color"]]:
		var row := HBoxContainer.new()
		_form.add_child(row)
		row.add_child(caption(pair[0], 60))
		var color := ColorPickerButton.new()
		color.color = def.get(pair[1])
		color.edit_alpha = false
		color.custom_minimum_size.x = 60 * unit
		color.pressed.connect(remember)
		color.color_changed.connect(func(to: Color) -> void:
			def.set(pair[1], to)
			changed())
		row.add_child(color)
	label(_form, "Your own pictures; one picture is one cell. Empty: the usual ones.", "dim")
	var pictures := HFlowContainer.new()
	_form.add_child(pictures)
	for pair: Array in [["Floor", "floor_picture"], ["Wall", "wall_picture"], ["Wall front", "wall_front_picture"], ["Pit", "pit_picture"]]:
		var column := VBoxContainer.new()
		pictures.add_child(column)
		var slot := picture_slot(pair[1], 52.0)
		if slot.icon == null:
			slot.text = "+"
		column.add_child(slot)
		column.add_child(caption(pair[0]))


func _build_place() -> void:
	var place := plan.places[selected]
	label(_form, plan.title(selected), "title")
	var steps := plan.steps[selected]
	label(_form, "The player begins here." if steps == 0 else "%d room%s from the start." % [steps, "" if steps == 1 else "s"] if steps > 0 else "It cannot be reached.", "dim")
	if by_hand():
		var row := HBoxContainer.new()
		_form.add_child(row)
		row.add_child(caption("Key lying here"))
		var at := selected
		row.add_child(options(DungeonPlace.KEY_NAMES, place.key, func(color: int) -> void: set_key(at, color)))
		if place.key and plan.rooms[selected]:
			var room := plan.rooms[selected]
			var chest := room.thing_at(room.key_cell()) != null
			label(_form, "It is in the chest." if chest else "It appears when all enemies are dead." if room.closes else "It lies on the floor.", "dim")
	var buttons := HFlowContainer.new()
	_form.add_child(buttons)
	button(buttons, "Draw this room", func() -> void: room_wanted.emit(place.room), "Opens it in the Rooms tab; it changes in every dungeon it is in")
	if by_hand():
		_room_buttons()


func _room_buttons() -> void:
	var row := HFlowContainer.new()
	_form.add_child(row)
	button(row, "Turn", turn_rooms.bind(false), "A quarter to the right (R). Only here; the room itself stays as it is.")
	button(row, "Flip", turn_rooms.bind(true), "Left and right (F)")
	button(row, "Take away", remove_rooms, "Delete key")


func _build_random() -> void:
	var row := HBoxContainer.new()
	_form.add_child(row)
	row.add_child(number(def, "rooms_from", 1, 60, 1, "Rooms"))
	row.add_child(number(def, "rooms_to", 1, 60, 1, "to"))
	_form.add_child(number(def, "treasure_rooms", 0, 20, 1, "Treasure rooms"))
	for one: Array in [
			["last_room_locked", "The last room is locked", "Its key lies in a treasure room, or in a room far from the start"],
			["treasure_hidden", "Treasure rooms are hidden", "The way in looks like a cracked wall; the sword breaks it"],
			["rooms_turn", "Rooms may be turned", "The same room can also stand turned or flipped, so fewer rooms go further"]]:
		var tick := CheckBox.new()
		tick.text = one[1]
		tick.tooltip_text = one[2]
		tick.button_pressed = def.get(one[0])
		tick.toggled.connect(func(on: bool) -> void:
			remember()
			def.set(one[0], on)
			changed())
		_form.add_child(tick)
	label(_form, "Rooms it can use", "title")
	label(_form, "2 is picked twice as often as 1; 0 never.", "dim")
	var all := DungeonRoom.all()
	for kind in [DungeonRoom.Kind.START, DungeonRoom.Kind.NORMAL, DungeonRoom.Kind.TREASURE, DungeonRoom.Kind.GOAL]:
		var mine := all.keys().filter(func(key: String) -> bool: return all[key].kind == kind)
		if mine.is_empty():
			continue
		label(_form, DungeonRoom.KIND_NAMES[kind], "dim")
		for key: String in mine:
			var line_row := HBoxContainer.new()
			_form.add_child(line_row)
			line_row.add_child(MiniRoom.new(all[key], 26 * unit))
			var title := caption(all[key].name)
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title.clip_text = true
			line_row.add_child(title)
			line_row.add_child(number_box(def.pool.get(key, 0.0), 0, 10, 0.5, func(to: float) -> void:
				remember()
				def.pool[key] = to
				changed()))
