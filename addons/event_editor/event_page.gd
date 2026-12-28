@tool
extends "res://addons/ui_kit/list_screen.gd"
## The "Events" page: the list of events, the form of the selected one and how it looks in the game.
## Every event is one file in res://mechanics/events/list/; changes are saved right away.

const Source = preload("event_source.gd")
const Values = preload("res://mechanics/events/event_values.gd")
const THEME := "res://ui/theme_game.tres"
const TRY := "TRY_EVENT"
const When := EventDef.When
const WHEN_NAMES := ["By chance", "On a certain day", "After another event", "Again and again", "As soon as its conditions are true"]
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var open_maker := Callable()
var _values: Array[Dictionary] = []
var _effect_values: Array[Dictionary] = []
var _stage: SubViewportContainer
var _screen: SubViewport
var _card: EventCard


# --- What the common screen asks ----------------------------------------------


func folder() -> String:
	return EventDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is EventDef


func thing_name() -> String:
	return "event"


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "event_kinds"


func groups() -> Dictionary:
	return EventLists.KINDS


func group_of(thing: Resource) -> String:
	return thing.kind


func list_icon(thing: Resource) -> Texture2D:
	return thing.shown_picture()


## A new event has two empty choices.
func make_new(title: String) -> Resource:
	var made := EventDef.new()
	made.name = title
	made.kind = _group.get_selected_metadata() if _group and _group.selected > 0 else ""
	for text in ["Accept", "Refuse"]:
		var choice := EventChoice.new()
		choice.text = text
		made.choices.append(choice)
	return made


func refresh() -> void:
	_values = Values.list(false)
	_effect_values = Values.list(true)
	super()


func build_more(above: Container) -> void:
	button(above, "New event from a pattern...", func() -> void: open_maker.call(), "Offer, disaster, gamble, season, a story in parts")


func table_columns() -> Array[Dictionary]:
	var ways := {}
	for at in WHEN_NAMES.size():
		ways[str(at)] = WHEN_NAMES[at]
	return [
		{"key": "name", "title": "Title", "type": "text"}, {"key": "kind", "title": "Kind", "type": "choice", "list": EventLists.KINDS},
		{"key": "look", "title": "Look", "type": "choice", "list": EventLists.LOOKS},
		{"key": "when", "title": "When it comes", "type": "choice", "options": ways, "get": func(event: EventDef) -> String: return str(event.when),
			"set": func(event: EventDef, to: Variant) -> void: event.when = int(str(to)) as EventDef.When},
		{"key": "every_days", "title": "Every ... days", "type": "whole"}, {"key": "first_day", "title": "From day", "type": "whole"},
		{"key": "last_day", "title": "Until day", "type": "whole"}, {"key": "once", "title": "Once", "type": "flag"}, {"key": "rest", "title": "Rest", "type": "whole"},
		{"key": "choices", "title": "Choices", "type": "text", "fixed": true, "get": func(event: EventDef) -> String:
			return " | ".join(PackedStringArray(event.choices.filter(func(choice: EventChoice) -> bool: return choice != null).map(func(choice: EventChoice) -> String: return "%s (%s)" % [choice.text, Values.effects_text(choice.effects)])))},
		{"key": "text", "title": "Text", "type": "text"},
	]


# --- Files --------------------------------------------------------------------


## Names of the events with a choice that leads to this one.
func leading_to(key: String) -> PackedStringArray:
	var result := PackedStringArray()
	for other in keys():
		var event: EventDef = read(other)
		for choice in event.choices:
			if choice and choice.leads_to().any(func(way: Array) -> bool: return way[0] == key) and not result.has(event.name):
				result.append(event.name)
	return result


func _delete_note(key: String) -> String:
	var from := leading_to(key)
	return "These events lead to it and will lead nowhere: %s." % ", ".join(from) if from else ""


func delete_selected() -> void:
	var key: String = def.id()
	for other in keys():
		var event: EventDef = read(other)
		var touched := false
		for choice in event.choices:
			for way: Resource in [choice] + choice.outcomes if choice else []:
				if way and way.next_event == key:
					way.next_event = ""
					touched = true
		if touched and other != key:
			save(event)
	super()


## Technologies and eras can bring an event too.
func _brought_by_others(key: String) -> PackedStringArray:
	var result := PackedStringArray()
	for tech: Resource in MadeLists.things("TechDef").values():
		if tech.get("event") == key:
			result.append(tech.name)
	for era: String in MadeLists.records(ResearchLists.ERAS):
		if MadeLists.value(ResearchLists.ERAS, era, "event") == key:
			result.append(MadeLists.title(ResearchLists.ERAS, era))
	return result


func problems_of(event: Resource) -> PackedStringArray:
	var result := PackedStringArray()
	if event.text.strip_edges() == "":
		result.append("The text is empty.")
	if event.when == When.CHAIN and leading_to(event.id()).is_empty() and _brought_by_others(event.id()).is_empty():
		result.append("No event or technology leads to it, so it never comes.")
	if event.when == When.AS_SOON and event.conditions.is_empty():
		result.append("It has no conditions, so it comes on day %d and never again." % maxi(event.first_day, 1))
	if event.last_day > 0 and event.last_day < (event.day if event.when == When.ON_DAY else event.first_day):
		result.append("Its last day is before its first day, so it never comes.")
	for pair: Array in [["kind", EventLists.KINDS], ["look", EventLists.LOOKS]]:
		if event.get(pair[0]) and not MadeLists.has(pair[1], event.get(pair[0])):
			result.append("Its %s does not exist any more: %s" % [pair[0], event.get(pair[0])])
	if event.sound and not ResourceLoader.exists("res://sounds/%s.tres" % event.sound):
		result.append("Its sound does not exist: %s" % event.sound)
	var asked: Array = event.conditions.duplicate()
	for choice: EventChoice in event.choices:
		if choice:
			asked.append_array(choice.conditions)
	for condition: EventCondition in asked:
		if condition and not Values.exists(condition.value):
			result.append("A condition asks for something that does not exist: %s" % condition.value)
	for effect: EventEffect in event.all_effects():
		if not Values.exists(effect.value):
			result.append("It changes something that does not exist: %s" % effect.value)
		if effect.per and not Values.exists(effect.per):
			result.append("It counts something that does not exist: %s" % effect.per)
	if event.is_message():
		if event.choices.size() > 1:
			result.append("It is only a message: the first choice happens by itself, the others never.")
		return result
	if event.choices.is_empty():
		result.append("There are no choices; the player can only press %s." % EventLists.text("ok"))
	var free: bool = event.choices.is_empty()
	for choice: EventChoice in event.choices:
		if choice == null:
			continue
		free = free or choice.conditions.is_empty() and not choice.effects.any(func(effect: EventEffect) -> bool: return effect != null and effect.cost(func(_value: String) -> float: return 1.0) > 0.0)
		for way: Array in choice.leads_to():
			if not ResourceLoader.exists(path_of(way[0])):
				result.append("\"%s\" leads to an event that does not exist: %s" % [choice.text, way[0]])
	if not free:
		result.append("Every choice costs or needs something; a poor player cannot pick any of them.")
	var known := ["country", "days_passed"] + Values.Store.list().map(func(value: Dictionary) -> String: return value["name"]) + MadeLists.records(EventLists.WORDS).keys()
	for word in EventCard.words_in(event):
		if word not in known and not Values.exists(word):
			result.append("{%s} in the text means nothing." % word)
	return result


# --- Form ---------------------------------------------------------------------


func build_form(box: VBoxContainer) -> void:
	form(box, def, {
		"words": ["Title and text", _build_words],
		"kind": ["Kind", func(to: Control, name: String) -> void: _record_row(to, name, "kind", EventLists.KINDS, "(no kind)")],
		"look": ["Look", func(to: Control, name: String) -> void: _record_row(to, name, "look", EventLists.LOOKS, "(as its kind)")],
		"sound": ["Sound", _build_sound],
		"when": ["When it comes", _build_when],
		"limits": ["How often", _build_limits],
		"months": ["Months", _build_months],
		"conditions": ["Only if", _build_conditions],
		"effects": ["At once", _build_effects],
		"choices": ["Choices", _build_choices],
		"answer": ["No answer", _build_answer],
	})


func _record_row(to: Control, name: String, key: String, list: Dictionary, none: String) -> void:
	titled(to, name, record_picker(list, def.get(key), func(picked: String) -> void:
		remember()
		def.set(key, picked)
		changed(true), none))


func _build_words(to: Control, name: String) -> void:
	var row := HBoxContainer.new()
	to.add_child(row)
	row.add_child(picture_slot("picture"))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	column.add_child(line(def, "name", name))
	var text := area(def, "text", "What happened? {country}, {money} and your own words are replaced in the game.", 74)
	column.add_child(text)
	_word_menu(column, text)


## Puts a {word} at the cursor.
func _word_menu(to: Control, text: TextEdit) -> void:
	var words: Array[Dictionary] = [{"key": "", "title": "+ {word}...", "group": ""}, {"key": "country", "title": "Name of the country", "group": "Words"}]
	for key: String in MadeLists.records(EventLists.WORDS):
		words.append({"key": key, "title": MadeLists.title(EventLists.WORDS, key), "group": "Words"})
	words.append_array(_values)
	var pick := picker(words, "", func(_key: String) -> void: pass)
	pick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pick.item_selected.connect(func(at: int) -> void:
		var key := str(pick.get_item_metadata(at))
		pick.select(0)
		if key:
			text.insert_text_at_caret("{%s}" % key))
	to.add_child(pick)


func _build_sound(to: Control, name: String) -> void:
	titled(to, name, picker(Source.sounds(), def.sound, func(key: String) -> void:
		remember()
		def.sound = key
		changed()))


func _build_when(to: Control, name: String) -> void:
	var flow := HFlowContainer.new()
	flow.add_child(options(WHEN_NAMES, def.when, func(at: int) -> void:
		remember()
		def.when = at
		changed(true)))
	match def.when:
		When.RANDOM:
			flow.add_child(number(def, "every_days", 1, 1000, 1, "about once in", "days"))
		When.REGULAR:
			flow.add_child(number(def, "every_days", 1, 1000, 1, "every", "days"))
		When.ON_DAY:
			flow.add_child(number(def, "day", 1, 1000, 1, "day"))
	if def.when not in [When.ON_DAY, When.CHAIN]:
		flow.add_child(number(def, "first_day", 0, 1000, 1, "from day"))
		var last := number(def, "last_day", 0, 100000, 1, "until day")
		last.tooltip_text = "0: no end"
		flow.add_child(last)
	titled(to, name, flow)
	if def.when == When.CHAIN:
		var from := leading_to(def.id())
		from.append_array(_brought_by_others(def.id()))
		label(to, "Comes from: " + ", ".join(from) if from else "Pick this event under \"Then\" in a choice of another event, or draw a line in the Story map.", "dim")


func _build_limits(to: Control, name: String) -> void:
	if def.when == When.CHAIN:
		return
	var flow := HFlowContainer.new()
	var once := CheckBox.new()
	once.text = "Only once per game"
	once.button_pressed = def.once
	once.toggled.connect(func(on: bool) -> void:
		remember()
		def.once = on
		changed(true))
	flow.add_child(once)
	if not def.once:
		var most := number(def, "most_times", 0, 100, 1, "at most", "times")
		most.tooltip_text = "0: no limit"
		flow.add_child(most)
		flow.add_child(number(def, "rest", 0, 1000, 1, "at least", "days apart"))
	titled(to, name, flow)


func _build_months(to: Control, name: String) -> void:
	if def.when == When.CHAIN:
		return
	var flow := HFlowContainer.new()
	for month in range(1, 13):
		var tick := CheckBox.new()
		tick.text = MONTHS[month - 1]
		tick.button_pressed = month in def.months
		tick.toggled.connect(func(on: bool) -> void:
			remember()
			def.months.erase(month)
			if on:
				def.months.append(month)
				def.months.sort()
			changed())
		flow.add_child(tick)
	titled(to, name, flow).get_child(0).tooltip_text = "None ticked: in all months"


func _build_conditions(to: Control, name: String) -> void:
	label(to, name, "title")
	for at in def.conditions.size():
		condition_row(to, def.conditions, at, _values)
	if def.conditions.size() > 1:
		var names := ["All of them must be true"]
		for count in range(1, def.conditions.size()):
			names.append("%d of them %s enough" % [count, "is" if count == 1 else "are"])
		var pick := options(names, def.needs_count if def.needs_count < def.conditions.size() else 0, func(at: int) -> void:
			remember()
			def.needs_count = at
			changed())
		pick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		to.add_child(pick)
	_add_button(to, "+ Condition", def.conditions, EventCondition)


func _add_button(to: Control, text: String, list: Array, type: Script, tip := "") -> void:
	button(to, text, func() -> void:
		remember()
		list.append(type.new())
		changed(true), tip).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _build_effects(to: Control, name: String) -> void:
	label(to, name, "title").tooltip_text = "Happens when the event comes, whatever the player chooses"
	for at in def.effects.size():
		effect_row(to, def.effects, at, _effect_values, _values)
	_add_button(to, "+ Change a value", def.effects, EventEffect, "Happens when the event comes, whatever the player chooses")


func _build_choices(to: Control, name: String) -> void:
	label(to, name, "title")
	for at in def.choices.size():
		if def.choices[at]:
			_choice_box(to, at)
	_add_button(to, "+ Choice", def.choices, EventChoice)


func _panel(to: Control, strong := 0.05) -> VBoxContainer:
	var panel := PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, strong)
	back.set_corner_radius_all(roundi(4 * unit))
	back.set_content_margin_all(8 * unit)
	panel.add_theme_stylebox_override("panel", back)
	to.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	return box


func _choice_box(to: Control, at: int) -> void:
	var choice: EventChoice = def.choices[at]
	var box := _panel(to)
	var head := HBoxContainer.new()
	box.add_child(head)
	head.add_child(picture_slot("icon", 30.0, choice))
	head.add_child(line(choice, "text", "Text on the button"))
	button(head, "↑", _move_choice.bind(at, -1), "Move up").disabled = at == 0
	button(head, "↓", _move_choice.bind(at, 1), "Move down").disabled = at == def.choices.size() - 1
	button(head, "Copy", func() -> void:
		remember()
		def.choices.insert(at + 1, choice.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL))
		changed(true), "The same choice once more")
	button(head, "×", func() -> void:
		remember()
		def.choices.remove_at(at)
		changed(true), "Remove this choice")
	for i in choice.effects.size():
		effect_row(box, choice.effects, i, _effect_values, _values)
	for i in choice.conditions.size():
		var row := HBoxContainer.new()
		box.add_child(row)
		row.add_child(caption("Only if"))
		condition_row(row, choice.conditions, i, _values)
		row.get_child(-1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var adds := HFlowContainer.new()
	box.add_child(adds)
	_add_button(adds, "+ Change a value", choice.effects, EventEffect)
	_add_button(adds, "+ Condition", choice.conditions, EventCondition, "The choice can only be picked if it is true")
	_add_button(adds, "+ Outcome by luck", choice.outcomes, EventOutcome, "The choice can end in different ways; one of them comes by chance")
	if choice.conditions:
		_tick(adds, choice, "hidden_if_not", "not shown otherwise", "Off: the button is grey and says what is missing")
	_tick(adds, choice, "shows_effects", "changes are written on it", "Off: the player does not know what it will do")
	box.add_child(line(choice, "hint", "A line under the text of the button"))
	box.add_child(area(choice, "result", "Text shown afterwards (empty: the window closes)", 40))
	_then_row(box, choice)
	var all := 0.0
	for outcome in choice.outcomes:
		all += outcome.weight if outcome else 0.0
	for i in choice.outcomes.size():
		if choice.outcomes[i]:
			_outcome_box(box, choice, i, all)


func _outcome_box(to: Control, choice: EventChoice, at: int, all: float) -> void:
	var outcome := choice.outcomes[at]
	var box := _panel(to, 0.06)
	var head := HBoxContainer.new()
	box.add_child(head)
	var often := number_box(outcome.weight, 0, 100, 0.1, func(value: float) -> void:
		remember()
		outcome.weight = value
		changed(true))
	head.add_child(caption("Luck"))
	often.tooltip_text = "Compared with the other outcomes: 3 comes three times as often as 1"
	head.add_child(often)
	var share := caption("= %d%%" % roundi(outcome.weight / all * 100.0) if all > 0.0 else "= never")
	share.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(share)
	button(head, "×", func() -> void:
		remember()
		choice.outcomes.remove_at(at)
		changed(true), "Remove this outcome")
	for i in outcome.effects.size():
		effect_row(box, outcome.effects, i, _effect_values, _values)
	_add_button(box, "+ Change a value", outcome.effects, EventEffect)
	box.add_child(area(outcome, "result", "Text shown when this happens (empty: the text of the choice)", 40))
	_then_row(box, outcome)


func _tick(to: Control, target: Resource, key: String, text: String, tip: String) -> void:
	var tick := CheckBox.new()
	tick.text = text
	tick.tooltip_text = tip
	tick.button_pressed = target.get(key)
	tick.toggled.connect(func(on: bool) -> void:
		remember()
		target.set(key, on)
		changed())
	to.add_child(tick)


## All events for a picker.
func event_things(none: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"key": "", "title": none, "group": ""}]
	for key in keys():
		result.append({"key": key, "title": read(key).name, "group": "Events", "icon": read(key).shown_picture()})
	return result


## "Then": the event a choice or an outcome leads to.
func _then_row(to: Control, target: Resource) -> void:
	var then := HFlowContainer.new()
	to.add_child(then)
	then.add_child(caption("Then"))
	then.add_child(picker(event_things("(nothing)"), target.next_event, func(key: String) -> void:
		remember()
		target.next_event = key
		changed(true)))
	if target.next_event:
		var days := number(target, "next_days", 0, 365, 1, "after", "days")
		days.tooltip_text = "0: at once"
		then.add_child(days)


func _move_choice(at: int, by: int) -> void:
	remember()
	var moved: Resource = def.choices[at]
	def.choices.remove_at(at)
	def.choices.insert(at + by, moved)
	changed(true)


## Only for looks that let the game go on.
func _build_answer(to: Control, name: String) -> void:
	if def.is_message() or def.look_value("stops"):
		return
	var flow := HFlowContainer.new()
	var days := number_box(def.answer_days, 0, 365, 1, func(value: float) -> void:
		remember()
		def.answer_days = int(value)
		changed(true))
	days.suffix = "days"
	days.tooltip_text = "0: it waits as long as the player wants"
	flow.add_child(caption("after"))
	flow.add_child(days)
	if def.answer_days > 0 and def.choices:
		flow.add_child(options(def.choices.map(func(choice: EventChoice) -> String: return choice.text if choice else "-"), def.answer, func(at: int) -> void:
			remember()
			def.answer = at
			changed()))
		flow.add_child(caption("is chosen"))
	titled(to, name, flow)


# --- Preview ------------------------------------------------------------------


func build_facts(box: VBoxContainer) -> void:
	label(box, "In the game", "title")
	label(box, "Press the choices to see what comes after them.", "dim")
	var row := HFlowContainer.new()
	box.add_child(row)
	button(row, "Start again", show_preview)
	button(row, "▶ Try in the game", func() -> void: play_with(TRY, def.id()), "Starts the game; this event opens at once")
	# A small screen of its own, so that the letters stay sharp at every size.
	_stage = SubViewportContainer.new()
	_stage.stretch = true
	_stage.custom_minimum_size.y = 200 * unit
	box.add_child(_stage)
	_screen = SubViewport.new()
	_screen.transparent_bg = true
	_screen.size_2d_override_stretch = true
	_stage.add_child(_screen)
	_stage.resized.connect(_fit_preview)
	show_preview()


func show_preview() -> void:
	if _card:
		_card.queue_free()
		_card = null
	if def == null:
		return
	_card = EventCard.new()
	if ResourceLoader.exists(THEME):
		_card.theme = load(THEME)
	_card.position = Vector2(4, 4)
	_card.minimum_size_changed.connect(_fit_preview.call_deferred)
	_screen.add_child(_card)
	var event: EventDef = def
	_card.show_event(event, preview_names())
	if not event.look_value("stops"):
		_card.show_days_left(event.answer_days)
	_card.chosen.connect(func(at: int) -> void:
		var choice := event.choices[at]
		var outcome := choice.pick_outcome()
		var text := outcome.result if outcome and outcome.result else choice.result
		if text:
			_card.show_result(event, text, preview_names())
		else:
			show_preview())
	_card.finished.connect(show_preview)
	_fit_preview.call_deferred()


## The window of the event fills the width of the preview, and the preview is as high as the window.
func _fit_preview() -> void:
	if not is_instance_valid(_stage) or not is_instance_valid(_card) or _stage.size.x < 10.0:
		return
	_card.reset_size()
	var wide := _card.size.x + 8.0
	var high := (_card.size.y + 8.0) * _stage.size.x / wide
	if absf(_stage.custom_minimum_size.y - high) > 1.0:
		_stage.custom_minimum_size.y = high
	_screen.size_2d_override = Vector2i(roundi(wide), roundi(wide * maxf(_stage.size.y, high) / _stage.size.x))


## Example values for the {words} in the texts.
func preview_names() -> Dictionary:
	var names := {"country": "Your country", "days_passed": 30}
	for value: Dictionary in Values.Store.list():
		names[value["name"]] = value["value"]
	for word: String in MadeLists.records(EventLists.WORDS):
		var lines := (MadeLists.value(EventLists.WORDS, word, "list") as String).split("\n", false)
		names[word] = lines[0] if lines else word
	for word in EventCard.words_in(def):
		if Values.group_of(word):
			names[word] = 3
	return names
