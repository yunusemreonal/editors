@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "New event" page: a pattern, a few numbers, and the event is there with texts, costs and choices, ready to be rewritten.

const Source = preload("event_source.gd")
const Values = preload("res://mechanics/events/event_values.gd")
const PATTERNS := [
	["Offer", "Someone wants something and gives something for it. The player can refuse."],
	["Disaster", "Pay to stop it, or lose something."],
	["Gamble", "Pay, then luck decides: a big win, or nothing."],
	["Hard times", "Something changes for some days. Only a message, the game goes on."],
	["Vote", "Two sides want different things; one is happy, the other remembers it."],
	["Story in three parts", "An offer, news from it, and an end that depends on the first answer."],
]

var open := Callable()
var pattern := 0
var title := ""
var kind := ""
var gives := "money"
var gives_amount := 100.0
var costs := "money"
var costs_amount := 40.0
var length := 20
var every := 60
var _box: VBoxContainer


func folder() -> String:
	return EventDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is EventDef


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "templates"


func _build(into: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	into.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_box)


func refresh() -> void:
	if not is_node_ready():
		return
	clear(_box)
	label(_box, "A new event from a pattern", "title")
	titled(_box, "Pattern", options(PATTERNS.map(func(each: Array) -> String: return each[0]), pattern, func(at: int) -> void:
		pattern = at
		refresh()))
	label(_box, PATTERNS[pattern][1], "dim")
	var name := LineEdit.new()
	name.text = title
	name.placeholder_text = PATTERNS[pattern][0]
	name.text_changed.connect(func(text: String) -> void: title = text)
	titled(_box, "Title", name)
	titled(_box, "Kind", record_picker(EventLists.KINDS, kind, func(key: String) -> void: kind = key, "(no kind)"))
	var values := Values.list(true)
	var words: Array = [["It gives", "It costs"], ["It takes away", "Stopping it costs"], ["The win", "To take part"], ["What changes", ""],
		["The first side gives", "The second side gives"], ["At the end it gives", "It costs"]][pattern]
	_value_row(values, words[0], "gives")
	if words[1]:
		_value_row(values, words[1], "costs")
	if pattern in [3, 5]:
		_number_row("Lasts" if pattern == 3 else "Between the parts", "length", 365, "days")
	_number_row("Comes about once in", "every", 1000, "days")
	button(_box, "Make it", make).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _value_row(values: Array[Dictionary], text: String, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_child(picker(values, get(key), func(to: String) -> void: set(key, to)))
	row.add_child(number_box(get(key + "_amount"), 0, 1000000, 0.01, func(to: float) -> void: set(key + "_amount", to)))
	titled(_box, text, row)


func _number_row(text: String, key: String, high: float, ending: String) -> void:
	var box := number_box(get(key), 1, high, 1, func(to: float) -> void: set(key, int(to)))
	box.suffix = ending
	titled(_box, text, box)


# --- Making -------------------------------------------------------------------


static func effect(value: String, amount: float, for_days := 0) -> EventEffect:
	var made := EventEffect.new()
	made.value = value
	made.amount = amount
	made.days = for_days
	return made


static func choice(text: String, effects: Array, result := "") -> EventChoice:
	var made := EventChoice.new()
	made.text = text
	made.effects.assign(effects)
	made.result = result
	return made


func _event(name: String, text: String, choices: Array) -> EventDef:
	var made := EventDef.new()
	made.name = name
	made.text = text
	made.kind = kind
	made.every_days = every
	made.choices.assign(choices)
	made.picture = Values.icon_of(gives)
	return made


## Makes the event or events; returns the key of the first one.
func make() -> String:
	var name := title.strip_edges() if title.strip_edges() else str(PATTERNS[pattern][0])
	var give := effect(gives, gives_amount)
	var pay := effect(costs, -costs_amount)
	var key := ""
	match pattern:
		0:
			key = _write(_event(name, "A stranger has an offer for {country}.", [choice("Accept", [pay, give], "Both sides are pleased."), choice("Refuse", [])]))
		1:
			var lost := effect(gives, -gives_amount)
			lost.loss = true
			key = _write(_event(name, "Bad news reaches you. There is not much time.", [choice("Do everything to stop it", [pay], "It was close, but it is over."), choice("Let it happen", [lost], "The damage is done.")]))
		2:
			var play := choice("Take the chance", [pay])
			for way: Array in [[1.0, [give], "Luck was with you!"], [1.0, [], "Nothing. The money is gone."]]:
				var outcome := EventOutcome.new()
				outcome.weight = way[0]
				outcome.effects.assign(way[1])
				outcome.result = way[2]
				play.outcomes.append(outcome)
			key = _write(_event(name, "It could make you rich, or a little poorer.", [play, choice("Better not", [])]))
		3:
			var made := _event(name, "For the next %d days things are different." % length, [])
			made.effects.append(effect(gives, -gives_amount, length))
			for look: String in MadeLists.records(EventLists.LOOKS):
				if made.look == "" and MadeLists.value(EventLists.LOOKS, look, "place") == "message":
					made.look = look
			key = _write(made)
		4:
			var mark := _mark(name)
			key = _write(_event(name, "Two sides stand at your door. You can only help one of them.", [
				choice("Help the first", [give, effect(mark, 1)], "The others will not forget this."), choice("Help the second", [effect(costs, costs_amount), effect(mark, -1)], "The others will not forget this.")]))
		5:
			var mark := _mark(name)
			var glad := EventCondition.new()
			glad.value = mark
			glad.amount = 1
			var good := choice("Wonderful!", [give])
			good.conditions.append(glad)
			good.hidden_if_not = true
			var last := _event(name + ": the end", "The day has come. Now everyone sees what became of it.", [good, choice("So that is how it ends", [])])
			last.when = EventDef.When.CHAIN
			var end := _write(last)
			var on := choice("Go on", [])
			on.next_event = end
			on.next_days = length
			var news := _event(name + ": news", "A letter arrives. The work goes on, slowly.", [on])
			news.when = EventDef.When.CHAIN
			var middle := _write(news)
			var help := choice("Help", [pay, effect(mark, 1)])
			var not_now := choice("Not our business", [])
			for each: EventChoice in [help, not_now]:
				each.next_event = middle
				each.next_days = length
			var begin := _event(name, "Someone has a big plan and asks for your help.", [help, not_now])
			begin.once = true
			key = _write(begin)
	scan()
	title = ""
	open.call(key)
	return key


func _write(made: EventDef) -> String:
	return write_new(made, made.name)


## A new thing to remember, in Definitions.
func _mark(name: String) -> String:
	var key := plain(name)
	var kept := MadeLists.file(EventLists.MARKS["file"]) as DefinitionList
	if kept == null:
		kept = DefinitionList.new()
		kept.records = EventLists.MARKS["first"].duplicate(true)
		DirAccess.make_dir_recursive_absolute(MadeLists.FOLDER)
		kept.take_over_path(MadeLists.path_of(EventLists.MARKS["file"]))
		MadeLists.keep(EventLists.MARKS["file"], kept)
	if not kept.records.has(key):
		kept.records[key] = {"name": name}
	ResourceSaver.save(kept, kept.resource_path)
	return "mark:" + key
