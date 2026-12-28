@tool
extends "dungeon_page.gd"
## The page "Room Maker": choose what kind of room, how large and how hard, and get six to pick from.
## It can also fill a room that is drawn already. The recipes are a list: Definitions > Rooms for the Room Maker.

const Drafter = preload("room_drafter.gd")
const Fitter = preload("room_fitter.gd")
const Preview = preload("room_preview.gd")
const COUNT := 6
## These are shown at once, all others under "Everything else".
const FIRST := ["hard", "wide_from", "wide_to", "high_from", "high_to"]

## func(key of a room): shows it on the page Rooms.
var open := Callable()
## func(key of a room, filled copy): puts it into the room, with Undo.
var take := Callable()
## Key of the room that is filled; "" for new ones.
var base := ""

var recipe := ""
## The record of the recipe, changed for this time.
var rules := {}
var first_number := 1
## [{room, state: "draw" / "fight" / "done", first_number, added}]
var drafts: Array[Dictionary] = []

var _title := ""
var _look := DungeonDef.new()
var _chosen := {}
var _empty_first := true
var _with_floor := false
var _meter := Measure.new()
var _fitter := Fitter.new()
var _rooms := {}

var _choice: OptionButton
var _recipes: VBoxContainer
var _form_box: VBoxContainer
var _result: VBoxContainer
var _cards: HFlowContainer
var _message: Label
var _add_all: Button


func folder() -> String:
	return DungeonRoom.FOLDER


func is_mine(file: Resource) -> bool:
	return file is DungeonRoom


func definitions_tab() -> String:
	return DungeonLists.ROOM_RECIPES["file"]


func _build(into: Control) -> void:
	_fitter.meter = _meter
	var all := VBoxContainer.new()
	into.add_child(all)
	var top := HFlowContainer.new()
	all.add_child(top)
	top.add_child(caption("Make"))
	_choice = OptionButton.new()
	_choice.clip_text = true
	_choice.fit_to_longest_item = false
	_choice.custom_minimum_size.x = 250 * unit
	_choice.item_selected.connect(func(at: int) -> void:
		base = _choice.get_item_metadata(at)
		refresh.call_deferred())
	top.add_child(_choice)
	button(top, "Six others", another, "Thinks of six new ones")
	_add_all = button(top, "Add all", add_all, "Every one that is not added yet becomes a room")
	_message = label(top, "", "dim")
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(split)
	_recipes = scroll_box(split)
	_recipes.get_parent().custom_minimum_size.x = 170 * unit
	_recipes.get_parent().size_flags_stretch_ratio = 0.35
	var right := HSplitContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_form_box = scroll_box(right)
	_form_box.get_parent().custom_minimum_size.x = 270 * unit
	_form_box.get_parent().size_flags_stretch_ratio = 0.55
	_result = scroll_box(right)
	_result.get_parent().custom_minimum_size.x = 230 * unit
	_cards = flow(_result)


func refresh() -> void:
	if not is_visible_in_tree():
		return
	DungeonLists.forget()
	_meter.forget()
	_rooms = DungeonRoom.all()
	if not _rooms.has(base):
		base = ""
	_add_all.visible = base == ""
	_choice.clear()
	_choice.add_item("new rooms")
	_choice.set_item_metadata(0, "")
	for key: String in _rooms:
		_choice.add_item("things for: " + _rooms[key].name)
		_choice.set_item_metadata(-1, key)
		if key == base:
			_choice.select(_choice.item_count - 1)
	var all := MadeLists.records(DungeonLists.ROOM_RECIPES)
	if not all.has(recipe):
		recipe = all.keys()[0] if all else ""
		rules = {}
	if rules.is_empty() and recipe:
		_read_recipe()
	_show_recipes()
	_show_form()
	think()


func _read_recipe() -> void:
	rules = DungeonLists.whole(DungeonLists.ROOM_RECIPES, recipe).duplicate(true)


func pick_recipe(key: String) -> void:
	recipe = key
	_read_recipe()
	_show_recipes()
	_show_form()
	think()


func _show_recipes() -> void:
	clear(_recipes)
	label(_recipes, "What kind of room?", "title")
	for key: String in MadeLists.records(DungeonLists.ROOM_RECIPES):
		var item := button(_recipes, MadeLists.title(DungeonLists.ROOM_RECIPES, key), pick_recipe.bind(key), MadeLists.value(DungeonLists.ROOM_RECIPES, key, "about"))
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.toggle_mode = true
		item.button_pressed = key == recipe
		item.clip_text = true
	button(_recipes, "Change this list...", open_definitions.bind(DungeonLists.ROOM_RECIPES["file"], recipe)).flat = true


func _show_form() -> void:
	clear(_form_box)
	if recipe == "":
		label(_form_box, "There is no recipe. Make one: \"Change this list...\"", "dim")
		return
	label(_form_box, MadeLists.title(DungeonLists.ROOM_RECIPES, recipe), "title")
	label(_form_box, rules["about"], "dim")
	if base == "":
		var name_edit := LineEdit.new()
		name_edit.text = _title
		name_edit.placeholder_text = rules["name"]
		name_edit.text_changed.connect(func(text: String) -> void: _title = text)
		titled(_form_box, "Name", name_edit)
	else:
		for one: Array in [["_empty_first", "Take out first what is in it"], ["_with_floor", "Also pillars, pits and traps"]]:
			var made := CheckBox.new()
			made.text = one[1]
			made.button_pressed = get(one[0])
			made.toggled.connect(func(on: bool) -> void:
				set(one[0], on)
				think())
			_form_box.add_child(made)
	titled(_form_box, "Look", record_picker(DungeonLists.LOOKS, _look.look, func(key: String) -> void:
		_look.look = key
		think())).get_child(0).tooltip_text = "For the decoration and for the pictures here"
	var columns: Array = DungeonLists.ROOM_RECIPES["columns"].filter(func(column: Dictionary) -> bool: return column["key"] != "about")
	for column: Dictionary in columns:
		if column["key"] in FIRST and (base == "" or column["key"] == "hard"):
			_rule_row(_form_box, column)
	label(_form_box, "Enemies it may use", "title")
	foes_box(_form_box, _chosen, think)
	var rest := section(_form_box, "Everything else", false)
	for column: Dictionary in columns:
		if not column["key"] in FIRST:
			_rule_row(rest, column)
	button(_form_box, "Keep as a recipe...", func() -> void: ask_keep(DungeonLists.ROOM_RECIPES, "", _changed_rules()), "The numbers as they are now, under a new name").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


## The same boxes as in the Definitions window.
func _rule_row(parent: Control, column: Dictionary) -> void:
	var key: String = column["key"]
	var window := _boxes()
	window.source = source()
	var title: String = column["title"]
	if key.ends_with("_to") and rules.has(key.trim_suffix("_to") + "_from"):
		return
	if key.ends_with("_from"):
		# "Width 7 to 11"
		var row := HBoxContainer.new()
		for each: String in [key, key.trim_suffix("_from") + "_to"]:
			if each != key:
				row.add_child(caption("to"))
			var box := number_box(rules[each], column["low"], column["high"], 1, func(to: float) -> void:
				rules[each] = int(to)
				think())
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(box)
		titled(parent, title.trim_suffix(" from"), row)
		return
	var made := window._box(column, rules[column["key"]], func(to: Variant) -> void:
		rules[column["key"]] = to
		think())
	if column["type"] == "several":
		wide_row(parent, title, made, column.get("tip", ""))
		return
	if made is OptionButton:
		made.clip_text = true
		made.fit_to_longest_item = false
	titled(parent, title, made).get_child(0).tooltip_text = column.get("tip", "")


func _changed_rules() -> Dictionary:
	var result := {}
	for column: Dictionary in DungeonLists.ROOM_RECIPES["columns"]:
		if column["key"] != "about" and rules[column["key"]] != column["start"]:
			result[column["key"]] = rules[column["key"]]
	return result


# --- Thinking -----------------------------------------------------------------


func another() -> void:
	first_number += COUNT
	think()


## All six again, a moment after the last change.
func think() -> void:
	if has_meta("thinking"):
		return
	set_meta("thinking", true)
	_think_now.call_deferred()


func _think_now() -> void:
	remove_meta("thinking")
	_fitter.stop()
	drafts.clear()
	if recipe:
		for i in COUNT:
			drafts.append({"room": null, "state": "draw", "number": first_number + i, "added": ""})
	_show_cards()


## Only this one again.
func change_one(at: int) -> void:
	first_number += COUNT
	drafts[at] = {"room": null, "state": "draw", "number": first_number + at, "added": ""}
	_show_cards()


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or drafts.is_empty():
		return
	for at in drafts.size():
		if drafts[at]["state"] == "draw":
			_draw_one(drafts[at])
			_show_card(at)
			return
	var waiting := drafts.filter(func(draft: Dictionary) -> bool: return draft["state"] == "wait")
	if waiting:
		var usual := _fitter.usual(_rooms)
		if usual < 0.0:
			_message.text = "Finding out what your rooms cost..."
			_meter.work(12)
			return
		for draft: Dictionary in waiting:
			draft["state"] = "fight"
			_fitter.add(draft["room"], usual * rules["hard"], int(rules["waves"]), rules["boss"], foes_for(_chosen, rules["boss"]) if rules["hard"] > 0.0 else [], draft["number"])
	if _fitter.is_busy():
		_message.text = "Fighting it out... %d of %d" % [drafts.size() - _fitter.count(), drafts.size()]
		_fitter.work(12)
	for at in drafts.size():
		if drafts[at]["state"] == "fight" and not _fitter.waits_for(drafts[at]["room"]):
			drafts[at]["state"] = "done"
			_show_card(at)
	if drafts.all(func(draft: Dictionary) -> bool: return draft["state"] == "done"):
		_message.text = ""


func _draw_one(draft: Dictionary) -> void:
	rules["look"] = _look.look
	if base:
		var copy: DungeonRoom = _rooms[base].duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		if _empty_first:
			# Where the player begins and leaves stays.
			copy.things = copy.things.filter(func(thing: DungeonThing) -> bool: return thing != null and thing.does() in ["start", "stairs"])
		Drafter.into(copy, rules, draft["number"], _with_floor)
		draft["room"] = copy
	else:
		draft["room"] = Drafter.make(rules, draft["number"], _title)
	# Enemies that stay count as well, so nothing is added to them.
	draft["state"] = "wait" if not base or _empty_first or draft["room"].count("enemy") == 0 else "done"


func _show_cards() -> void:
	clear(_cards)
	for at in drafts.size():
		var box := card(_cards)
		box.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.get_parent().custom_minimum_size.x = 210 * unit
		_show_card(at)


func _show_card(at: int) -> void:
	if at >= _cards.get_child_count():
		return
	var box: Control = _cards.get_child(at).get_child(0)
	clear(box)
	var draft := drafts[at]
	var view := Preview.new()
	view.custom_minimum_size = Vector2(196, 150) * unit
	view.room = draft["room"]
	view.look = _look
	box.add_child(view)
	label(box, _words(draft), "dim").custom_minimum_size.y = 44 * unit
	var row := HBoxContainer.new()
	box.add_child(row)
	var ready: bool = draft["state"] == "done"
	if draft["added"]:
		button(row, "Open", func() -> void: open.call(draft["added"]), "Shows it on the page Rooms")
		row.add_child(caption("added"))
	elif base:
		button(row, "Take this one", func() -> void: take.call(base, draft["room"]), "Puts it into the room; Undo there takes it back").disabled = not ready
	else:
		button(row, "Add", func() -> void: add_draft(at), "Becomes a room").disabled = not ready
	button(row, "Another", change_one.bind(at), "Only this one again")


func _words(draft: Dictionary) -> String:
	if draft["room"] == null:
		return "..."
	if draft["state"] != "done":
		return "%d × %d, fighting it out..." % [draft["room"].size().x, draft["room"].size().y]
	var foes := foe_words(draft["room"])
	var lost := _meter.lost(draft["room"].waves(), _fitter.player)
	return "%d × %d. %s" % [draft["room"].size().x, draft["room"].size().y, "No enemies" if foes == "" else "%s: costs %.1f of %d health" % [foes, maxf(lost, 0.0), int(_meter.numbers.get("health", 1))]]


## Returns the key of the new room.
func add_draft(at: int) -> String:
	var draft := drafts[at]
	if draft["state"] != "done" or draft["added"] or base:
		return ""
	var made: DungeonRoom = draft["room"].duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	var title: String = _title if _title else rules["name"]
	var names := _rooms.values().map(func(room: DungeonRoom) -> String: return room.name)
	made.name = title
	var count := 2
	while names.has(made.name):
		made.name = "%s %d" % [title, count]
		count += 1
	draft["added"] = write_new(made, made.name)
	_rooms[draft["added"]] = made
	scan()
	_show_card(at)
	return draft["added"]


func add_all() -> void:
	for at in drafts.size():
		add_draft(at)
