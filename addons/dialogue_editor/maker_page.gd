@tool
extends "res://addons/value_rows/value_screen.gd"
## The "Talk Maker" page: a pattern and a few choices, and a whole conversation is there with its boxes, conditions and changes.

const Source = preload("talk_source.gd")
## Name, explanation, what it asks for.
const PATTERNS := [
	["Small talk", "A few sentences, a different one each time.", ["who", "lines"]],
	["First meeting", "Once per game, before everything else. The player can be kind or rude.", ["who", "value"]],
	["Quest: bring something", "Asks for items, waits for them, takes them, gives something for it, remembers that it is done.", ["who", "item", "count", "reward"]],
	["Shop", "Sells several items as long as there is enough money.", ["who", "items", "money"]],
	["Secret for friends", "Only told when the friendship is high enough.", ["who", "friendship"]],
	["Festival or season", "Only on a special date, or in a season.", ["who", "when"]],
	["Gamble", "The player puts in money; luck decides.", ["who", "money", "count"]],
	["Letter in the morning", "Comes by itself after sleeping, once.", ["who", "day"]],
	["Quiz", "Three questions; counts the right answers, with a time limit.", ["who", "reward"]],
]

var open := Callable()
var pattern := 0
var title := ""
var who := ""
var text := ""
var item := ""
var items: Array[String] = []
var count := 3
var reward := "money"
var reward_amount := 50.0
var money := "money"
var value := ""
var friendship := 50.0
var when := ""
var day := 2
var _box: VBoxContainer
var _made: TalkDef


func folder() -> String:
	return TalkDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is TalkDef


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
	var people := CharacterDef.all()
	if not people.has(who):
		who = people.keys()[0] if people else ""
	clear(_box)
	label(_box, "A new conversation from a pattern", "title")
	titled(_box, "Pattern", options(PATTERNS.map(func(each: Array) -> String: return each[0]), pattern, func(at: int) -> void:
		pattern = at
		refresh()))
	label(_box, PATTERNS[pattern][1], "dim")
	var asks: Array = PATTERNS[pattern][2]
	var name := LineEdit.new()
	name.text = title
	name.placeholder_text = PATTERNS[pattern][0]
	name.text_changed.connect(func(to: String) -> void: title = to)
	titled(_box, "Name", name)
	var persons: Array[Dictionary] = [{"key": "", "title": "Nobody", "group": ""}]
	for key in people:
		persons.append({"key": key, "title": people[key].name, "group": "", "icon": people[key].face(CharacterLists.usual_mood())})
	titled(_box, "With", picker(persons, who, func(key: String) -> void:
		who = key
		refresh()))
	var things: Array[Dictionary] = []
	things.assign(values.filter(func(each: Dictionary) -> bool: return each["key"].begins_with(ValueList.ITEM)))
	var numbers: Array[Dictionary] = []
	numbers.assign(ValueList.list(true).filter(func(each: Dictionary) -> bool: return each["kind"] == "number"))
	if "lines" in asks:
		var edit := TextEdit.new()
		edit.text = text
		edit.placeholder_text = "One sentence in each row"
		edit.custom_minimum_size.y = 90 * unit
		edit.text_changed.connect(func() -> void: text = edit.text)
		titled(_box, "What is said", edit)
	if "item" in asks:
		titled(_box, "Wants", picker(things, item, func(key: String) -> void: item = key))
	if "items" in asks:
		var titles := {}
		for thing in things:
			titles[thing["key"]] = thing["title"]
		titled(_box, "Sells", DefinitionsWindow.ticks(titles, items, func(to: Array) -> void: items.assign(to)))
		label(_box, "The prices are those of the Items page.", "dim")
	if "money" in asks:
		titled(_box, "Paid with", picker(numbers, money, func(key: String) -> void: money = key))
	if "count" in asks:
		var box := number_box(count, 1, 100000, 1, func(to: float) -> void: count = int(to))
		titled(_box, "How much" if "money" in asks else "How many", box)
	if "reward" in asks:
		var row := HBoxContainer.new()
		row.add_child(picker(numbers, reward, func(key: String) -> void: reward = key))
		row.add_child(number_box(reward_amount, 0, 1000000, 1, func(to: float) -> void: reward_amount = to))
		titled(_box, "Gives for it", row)
	if "value" in asks:
		var some: Array[Dictionary] = [{"key": "", "title": "nothing", "group": ""}]
		some.append_array(numbers)
		if value == "" and people.has(who):
			value = people[who].friendship
		titled(_box, "A kind answer adds to", picker(some, value, func(key: String) -> void: value = key))
	if "friendship" in asks:
		titled(_box, "From", number_box(friendship, 0, 100000, 1, func(to: float) -> void: friendship = to)).add_child(caption("points of friendship"))
	if "when" in asks:
		var times: Array[Dictionary] = []
		for list: Array in [[CalendarLists.DATES, "now:date", "Special dates"], [CalendarLists.SEASONS, "now:season", "Seasons"], [CalendarLists.WEEKDAYS, "now:weekday", "Days of the week"], [CalendarLists.PARTS, "now:part", "Parts of the day"]]:
			for key: String in MadeLists.records(list[0]):
				times.append({"key": "%s=%s" % [list[1], key], "title": MadeLists.title(list[0], key), "group": list[2]})
		if when == "" and times:
			when = times[0]["key"]
		titled(_box, "When", picker(times, when, func(key: String) -> void: when = key))
	if "day" in asks:
		titled(_box, "From day", number_box(day, 1, 100000, 1, func(to: float) -> void: day = int(to)))
	button(_box, "Make it", make).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


# --- Making -------------------------------------------------------------------


static func check(key: String, amount: float, how := "least", words := "") -> ValueCheck:
	var made := ValueCheck.new()
	made.value = key
	made.compare = how_key(ValueLists.COMPARES, how)
	made.amount = amount
	made.text = words
	return made


static func change(key: String, amount: float, how := "add") -> ValueChange:
	var made := ValueChange.new()
	made.value = key
	made.action = how_key(ValueLists.ACTIONS, how)
	made.amount = amount
	return made


func _block(id: String, said: Array, next := "", column := 0, row := 0, does := "talk") -> TalkBlock:
	var made := TalkBlock.new()
	made.id = id
	for key: String in MadeLists.records(TalkLists.BOXES):
		if MadeLists.value(TalkLists.BOXES, key, "does") == does:
			made.kind = key
			break
	made.place = Vector2(column * 290, row * 190)
	made.next = next
	for each: Variant in said:
		var spoken := TalkLine.new()
		spoken.who = who
		spoken.text = each[1] if each is Array else each
		spoken.mood = each[0] if each is Array and MadeLists.has(CharacterLists.MOODS, each[0]) else CharacterLists.usual_mood()
		made.lines.append(spoken)
	_made.blocks.append(made)
	if _made.start == "":
		_made.start = id
	return made


static func answer(to: TalkBlock, words: String, next: String, tone := "", checks := [], changes := [], locked := "") -> TalkAnswer:
	var made := TalkAnswer.new()
	made.text = words
	made.next = next
	made.tone = tone if MadeLists.has(TalkLists.TONES, tone) else ""
	made.locked = locked if MadeLists.has(TalkLists.LOCKS, locked) else ""
	made.checks.assign(checks)
	made.changes.assign(changes)
	to.answers.append(made)
	return made


static func _pick(list: Dictionary, wanted: String) -> String:
	return wanted if MadeLists.has(list, wanted) else ""


## Makes it; returns its key.
func make() -> String:
	var name := title.strip_edges() if title.strip_edges() else str(PATTERNS[pattern][0])
	_made = TalkDef.new()
	_made.name = name
	_made.who = who
	_made = fresh(_made)
	_made.blocks.clear()
	_made.start = ""
	var mark := plain(name)
	match PATTERNS[pattern][0]:
		"Small talk":
			_made.kind = _pick(TalkLists.KINDS, "small_talk")
			var said := text.split("\n", false)
			if said.is_empty():
				said = PackedStringArray(["Nice to see you.", "I wonder what the weather will be like tomorrow.", "So much to do..."])
			if said.size() == 1:
				_block("b1", [said[0]])
			else:
				var turns := _block("b1", [], "", 0, 0, "turns")
				for i in said.size():
					_block("b%d" % (i + 2), [said[i]], "", 1, i)
					answer(turns, "", "b%d" % (i + 2))
		"First meeting":
			_made.repeat = _pick(TalkLists.REPEATS, "once")
			_made.priority = 5
			var first := _block("b1", ["Oh, a new face! Who are you?"])
			answer(first, "Pleased to meet you!", "b2", "kind", [], [change(value, 5)] if value else [])
			answer(first, "None of your business.", "b3", "rude", [], [change(value, -5)] if value else [])
			_block("b2", [["happy", "The pleasure is mine. Come by whenever you like."]], "", 1, 0)
			_block("b3", [["sad", "Hm. Well then."]], "", 1, 1)
		"Quest: bring something":
			_made.kind = _pick(TalkLists.KINDS, "quest")
			var wanted: String = item if item else str(values.filter(func(each: Dictionary) -> bool: return each["key"].begins_with(ValueList.ITEM)).map(func(each: Dictionary) -> String: return each["key"]).front())
			var thing := ValueList.title_of(wanted, values).to_lower()
			var asked := add_value(name + " asked", false)
			var ready := add_value(name + " done", false)
			_made.checks.append(check(ready, 0, "equal"))
			var begin := _block("b1", [], "b2", 0, 0, "check")
			answer(begin, "", "b4", "", [check(asked, 1, "equal")])
			var please := _block("b2", ["Could you bring me %d %s?" % [count, thing]], "", 1, 0)
			answer(please, "I will.", "b3", "kind", [], [change(asked, 1, "set")])
			answer(please, "Not now.", "", "leave")
			_block("b3", [["happy", "Thank you! I will wait for you."]], "", 2, 0)
			var back := _block("b4", ["Do you have the %s? You carry {%s}." % [thing, wanted]], "", 1, 1)
			answer(back, "Here you are.", "b5", "", [check(wanted, count)], [change(wanted, -count), change(reward, reward_amount), change(ready, 1, "set")], "why")
			answer(back, "Not yet.", "", "leave")
			_block("b5", [["happy", "Wonderful! Take this for your trouble."]], "", 2, 1)
		"Shop":
			_made.kind = _pick(TalkLists.KINDS, "shop")
			var shop := _block("b1", ["What would you like? You have {%s}." % money])
			for key in items if items else ([] as Array[String]):
				var good := BagItem.read(key.trim_prefix(ValueList.ITEM))
				if good:
					answer(shop, "%s, %d" % [good.name, good.price], "b2", "shop", [check(money, good.price)], [change(money, -good.price), change(key, 1)], "grey")
			answer(shop, "Nothing, thank you.", "b3", "leave")
			_block("b2", [["happy", "Here you are. Anything else?"]], "b1", 1, 0)
			_block("b3", ["Come again!"], "", 1, 1)
		"Secret for friends":
			_made.repeat = _pick(TalkLists.REPEATS, "once")
			_made.priority = 3
			var person := CharacterDef.read(who)
			if person and person.friendship:
				_made.checks.append(check(person.friendship, friendship))
			var secret := _block("b1", ["Can you keep a secret?"])
			answer(secret, "Of course.", "b2", "kind")
			answer(secret, "Better not tell me.", "", "leave")
			_block("b2", ["Then listen well... [pause=0.6]I have never told this to anyone."], "", 1, 0)
		"Festival or season":
			_made.repeat = _pick(TalkLists.REPEATS, "daily")
			_made.priority = 2
			_made.checks.append(check(when.get_slice("=", 0), 1, "equal", when.get_slice("=", 1)))
			_block("b1", [["happy", "It is {%s}! I have waited for this for so long." % when.get_slice("=", 0)]])
		"Gamble":
			var play := _block("b1", ["Heads or tails? You put in %d." % count])
			answer(play, "I am in.", "b2", "", [check(money, count)], [change(money, -count)], "grey")
			answer(play, "No, thank you.", "", "leave")
			var luck := _block("b2", [], "", 1, 0, "chance")
			answer(luck, "wins", "b3")
			answer(luck, "loses", "b4")
			_block("b3", [["surprised", "You win! Twice as much for you."]], "", 2, 0).changes.append(change(money, count * 2))
			_block("b4", [["happy", "Bad luck. Again?"]], "b1", 2, 1)
		"Letter in the morning":
			_made.repeat = _pick(TalkLists.REPEATS, "once")
			_made.begins = _pick(TalkLists.BEGINS, "morning")
			_made.look = _pick(TalkLists.LOOKS, "sign")
			_made.checks.append(check("day", day))
			_block("b1", ["A letter lies in front of the door.", "\"Dear {player_name}, ...\""])
			for spoken in _made.blocks[0].lines:
				spoken.who = ""
		"Quiz":
			var points := add_value(name + " points", 0)
			_block("b0", ["Three questions! Are you ready?"], "b1").changes.append(change(points, 0, "set"))
			for i in 3:
				var question := _block("b%d" % (i + 1), ["Question %d: ..." % (i + 1)], "b%d" % (i + 2), i + 1)
				question.seconds = 15.0
				answer(question, "The right answer", "b%d" % (i + 2), "", [], [change(points, 1)])
				answer(question, "A wrong answer", "b%d" % (i + 2))
				answer(question, "Another wrong answer", "b%d" % (i + 2))
			var end := _block("b4", [], "b6", 4, 0, "check")
			answer(end, "", "b5", "", [check(points, 3)])
			_block("b5", [["happy", "All right! Here is your prize."]], "", 5, 0).changes.append(change(reward, reward_amount))
			_block("b6", ["You had {%s} right. Try again another day." % points], "", 5, 1)
			_made.repeat = _pick(TalkLists.REPEATS, "daily")
	var key := write_new(_made, name)
	scan()
	title = ""
	open.call(key)
	return key
