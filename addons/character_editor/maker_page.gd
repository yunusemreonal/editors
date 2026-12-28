@tool
extends "res://addons/value_rows/value_screen.gd"
## The "Character Maker" page: a pattern, a few names, and they are there: a day, friendship, tastes, words for gifts
## and their first conversations, ready to be rewritten.

const Source = preload("character_source.gd")
const PlaceList = preload("place_list.gd")

## Name, explanation, and the day: [hour, place (0 home, 1 work, 2 evening, -1 a place by chance), way, doing]
const PATTERNS := [
	["Villager", "Works by day, meets the others in the evening, is home at night.",
		[[7.0, 0, "there", "wakes up"], [9.0, 1, "there", "works"], [13.0, 2, "there", "has a break"], [14.5, 1, "there", "works"], [18.0, 2, "walks", ""], [21.0, 0, "inside", ""]]],
	["Shopkeeper", "Behind the counter all day; closed on the last day of the week.",
		[[8.0, 0, "there", "sweeps the floor"], [9.0, 1, "there", "sells things"], [17.0, 2, "there", "rests"], [20.0, 0, "inside", ""]]],
	["Wanderer", "Never stays long anywhere.",
		[[6.0, -1, "walks", ""], [10.0, -1, "walks", ""], [14.0, -1, "walks", ""], [18.0, -1, "walks", ""], [22.0, 0, "inside", ""]]],
	["Homebody", "Is nearly always at home.",
		[[8.0, 0, "there", ""], [12.0, 0, "inside", ""], [15.0, 0, "walks", "enjoys the sun"], [18.0, 0, "inside", ""]]],
	["Visitor", "Comes to the village on one day of the week only.",
		[[9.0, 1, "there", "shows the goods"], [17.0, 2, "there", "eats something"], [20.0, 0, "inside", ""]]],
	["Someone who only talks", "No day and no figure: for a letter, a voice, a narrator.", []],
]
const PLACE_NAMES := ["Home", "Work", "Evening"]

var open := Callable()
var pattern := 0
var names := ""
var kind := ""
var stays := ["", "", ""]
var loves := ""
var dislikes := ""
var friends := true
var talks := true
var _box: VBoxContainer
var _places := {}


func folder() -> String:
	return CharacterDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is CharacterDef


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "templates"


func _build(into: Control) -> void:
	_box = _column(into, 300)


func refresh() -> void:
	if not is_visible_in_tree():
		return
	read_values()
	_places = read_places()
	for i in 3:
		if not _places.has(stays[i]):
			stays[i] = _places.keys()[mini(i, _places.size() - 1)] if _places else ""
	clear(_box)
	label(_box, "New characters from a pattern", "title")
	titled(_box, "Pattern", options(PATTERNS.map(func(each: Array) -> String: return each[0]), pattern, func(at: int) -> void:
		pattern = at
		refresh()))
	label(_box, PATTERNS[pattern][1], "dim")
	var edit := LineEdit.new()
	edit.text = names
	edit.placeholder_text = "Anna, Ben, Old Mary"
	edit.text_changed.connect(func(text: String) -> void: names = text)
	titled(_box, "Names", edit).get_child(0).tooltip_text = "More than one with commas between them"
	titled(_box, "Kind", record_picker(CharacterLists.KINDS, kind, func(key: String) -> void: kind = key, "(no kind)"))
	if PATTERNS[pattern][2]:
		var things: Array[Dictionary] = []
		for key: String in _places:
			things.append({"key": key, "title": key.get_file().capitalize(), "group": key.get_slice("/", 0).capitalize()})
		for i in 3:
			if things:
				titled(_box, PLACE_NAMES[i], picker(things, stays[i], func(key: String) -> void: stays[i] = key))
		if things.is_empty():
			label(_box, "There are no places in the scenes yet; choose them later in the Day tab.", "warning")
	var gifts: Array[Dictionary] = [{"key": "", "title": "nothing special", "group": ""}]
	for key: String in MadeLists.records(ItemLists.KINDS):
		gifts.append({"key": CharacterDef.KIND + key, "title": "All " + MadeLists.title(ItemLists.KINDS, key).to_lower(), "group": "Kinds"})
	var items := BagItem.all()
	for key in items:
		gifts.append({"key": key, "title": items[key].name, "group": "Items", "icon": items[key].icon})
	titled(_box, "Loves", picker(gifts, loves, func(key: String) -> void: loves = key))
	titled(_box, "Dislikes", picker(gifts, dislikes, func(key: String) -> void: dislikes = key))
	_tick("Friendship", "count it: a variable in game/values.gd for each", "friends")
	_tick("Conversations", "a first meeting, daily talk, and one for friends", "talks")
	button(_box, "Make them", make).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _tick(title: String, text: String, key: String) -> void:
	var tick := CheckBox.new()
	tick.text = text
	tick.button_pressed = get(key)
	tick.toggled.connect(func(on: bool) -> void: set(key, on))
	titled(_box, title, tick)


static func read_places() -> Dictionary:
	var result := {}
	for file in PlaceList.scenes():
		var scene: Node = (load(file) as PackedScene).instantiate()
		result.merge(PlaceList.in_scene(scene, file))
		scene.free()
	return result


# --- Making -------------------------------------------------------------------


## Makes them all; returns the key of the first one.
func make() -> String:
	var first := ""
	for each in names.split(",", false) if names.strip_edges() else PackedStringArray(["New " + PATTERNS[pattern][0].to_lower()]):
		if each.strip_edges():
			var key := make_one(each.strip_edges())
			first = first if first else key
	scan()
	names = ""
	if first:
		open.call(first)
	return first


func make_one(title: String) -> String:
	var made := CharacterDef.new()
	made.name = title
	made.kind = kind
	made.color = Color.from_hsv(fmod(keys().size() * 0.381 + 0.1, 1.0), 0.45, 0.92)
	made = fresh(made)
	if PATTERNS[pattern][2]:
		made.plans.append_array(_plans())
	var tastes := MadeLists.records(CharacterLists.TASTES).keys()
	if loves:
		made.gifts[loves] = tastes[0]
	if dislikes:
		made.gifts[dislikes] = tastes[-1]
	var key := write_new(made, title)
	if friends:
		var value := add_value("friendship_" + key, 0)
		if value:
			made.feelings[CharacterDef.FRIENDSHIP] = value
			save(made)
	if talks:
		_make_talks(key, title, made.friendship)
	return key


func _plans() -> Array[Resource]:
	var week := MadeLists.records(CalendarLists.WEEKDAYS).keys()
	var usual := DayPlan.new()
	for row: Array in PATTERNS[pattern][2]:
		var stop := DayStop.new()
		stop.at = row[0]
		stop.place = stays[row[1]] if row[1] >= 0 else _places.keys().pick_random() if _places else ""
		stop.way = row[2] if MadeLists.has(CharacterLists.WAYS, row[2]) and row[2] != CharacterLists.usual_way() else ""
		stop.doing = row[3]
		usual.stops.append(stop)
	var result: Array[Resource] = [usual]
	match PATTERNS[pattern][0]:
		"Shopkeeper":
			var free := DayPlan.new()
			free.name = "Closed"
			free.days.assign([week[-1]])
			for row: Array in [[9.0, 0, ""], [12.0, 2, "walks"], [18.0, 0, "inside"]]:
				var stop := DayStop.new()
				stop.at = row[0]
				stop.place = stays[row[1]]
				stop.way = row[2] if MadeLists.has(CharacterLists.WAYS, row[2]) else ""
				free.stops.append(stop)
			result.push_front(free)
		"Visitor":
			usual.name = "Market day"
			usual.days.assign([week[week.size() / 2]])
	return result


func _make_talks(key: String, title: String, friendship: String) -> void:
	_talk(key, title + ": first meeting", "once", 5, [], ["Hello! We have not met yet, have we?", "I am %s. Nice to meet you." % title])
	_talk(key, title + ": every day", "", 0, [], ["Hello again. Lovely day, isn't it?"])
	var levels := CharacterLists.levels()
	if friendship and levels.size() > 2:
		var check := ValueCheck.new()
		check.value = friendship
		check.amount = MadeLists.value(CharacterLists.LEVELS, levels[levels.size() / 2], "from")
		_talk(key, title + ": as a friend", "once", 3, [check], ["I am glad we became friends.", "There is something I never told anyone here..."])


func _talk(who: String, title: String, repeat: String, priority: int, checks: Array, said: Array) -> void:
	var made := TalkDef.new()
	made.name = title
	made.who = who
	made.repeat = repeat if MadeLists.has(TalkLists.REPEATS, repeat) else ""
	made.priority = priority
	made.checks.assign(checks)
	var block := TalkBlock.new()
	block.id = "b1"
	for text: String in said:
		var spoken := TalkLine.new()
		spoken.who = who
		spoken.mood = CharacterLists.usual_mood()
		spoken.text = text
		block.lines.append(spoken)
	made.blocks.append(block)
	made.start = "b1"
	DirAccess.make_dir_recursive_absolute(TalkDef.FOLDER)
	var name := plain(title)
	while FileAccess.file_exists(TalkDef.FOLDER + name + ".tres"):
		name += "_2"
	ResourceSaver.save(made, TalkDef.FOLDER + name + ".tres")
	made.take_over_path(TalkDef.FOLDER + name + ".tres")
