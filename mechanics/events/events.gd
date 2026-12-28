class_name GameEvents
extends Node
## Brings the events in res://mechanics/events/list/ into the game: checks them every day, stops time and
## shows the window, applies the result of the choice and undoes what was only for some days.
## Kinds, looks, things to remember, words: Events > Definitions in the editor. Which day brings what: event_days.gd
## Days between two chance events: Game.days_between_events.

const Values = preload("res://mechanics/events/event_values.gd")
## Set by the "Try in the game" button of the editor: this event opens as soon as the game starts.
const TRY := "TRY_EVENT"

signal opened(key: String)
signal closed(key: String)

@export var time: Node
@export var buildings: Node
@export var player_country: Node
## The event window is put here, above the other windows.
@export var screen: Control

var days_passed: int:
	get:
		return _days.days_passed

var _days := EventDays.new()
var _defs := {}
## Changes that will be undone: [{value, change, days}]
var _running: Array[Dictionary] = []
var _queue: Array[String] = []
## Things to remember that are not at their start any more.
var _marks := {}
## Words chosen for the whole game, and those of the open event.
var _kept_words := {}
var _words := {}
var _open := ""
## Days until the open event answers itself; 0: it waits.
var _days_left := 0
var _cover: ColorRect
var _place: MarginContainer
var _card: EventCard
var _stopped := false
var _speed_before := 0


func _ready() -> void:
	add_to_group("save")
	_defs = MadeLists.things_in(EventDef.FOLDER)
	_days.defs = _defs
	_days.read = read
	if time:
		time.day_passed.connect(_on_day_passed)
	_build_window()
	var wanted := OS.get_environment(TRY) if OS.has_feature("editor") else ""
	if wanted:
		open_event.call_deferred(wanted)


func is_open() -> bool:
	return _open != ""


# --- Every day ----------------------------------------------------------------


func _on_day_passed(_day: int, month: int, _year: int) -> void:
	for running: Dictionary in _running.duplicate():
		running["days"] -= 1
		if running["days"] <= 0:
			_running.erase(running)
			change(running["value"], -running["change"])
	_days.between = Game.days_between_events
	_queue.append_array(_days.next_day(month, not _queue.is_empty() or is_open()))
	if is_open() and _days_left > 0:
		_days_left -= 1
		if _days_left == 0:
			_answer_by_itself()
		else:
			_card.show_days_left(_days_left)
	_open_next()


func _open_next() -> void:
	if not is_open() and not _queue.is_empty():
		open_event(_queue.pop_front())


## The player did not answer in time.
func _answer_by_itself() -> void:
	var def: EventDef = _defs[_open]
	if def.answer < def.choices.size() and def.choices[def.answer] and not _problems(def).has(def.answer):
		_choose(def.answer)
	close()


# --- Values -------------------------------------------------------------------


func read(value: String) -> float:
	if value == Values.DAYS:
		return days_passed
	var group := Values.group_of(value)
	if group:
		var now: Variant = _ask(group, "read", [value.trim_prefix(group + ":")])
		return float(now) if now is int or now is float or now is bool else 0.0
	var now: Variant = Game.get_value(value)
	return float(now) if now is int or now is float else 0.0


## Adds to a value; returns how much it really changed.
func change(value: String, by: float) -> float:
	var group := Values.group_of(value)
	if group:
		var whole: bool = MadeLists.value(EventLists.SOURCES, group, "whole")
		var changed: Variant = _ask(group, "change", [value.trim_prefix(group + ":"), roundi(by) if whole else by])
		return float(changed) if changed is int or changed is float else 0.0
	if not Game.has_value(value):
		push_warning("Events: there is no value named \"%s\" in res://game/values.gd." % value)
		return 0.0
	var before: Variant = Game.get_value(value)
	Game.set_value(value, roundi(before + by) if before is int else before + by)
	return Game.get_value(value) - before


## Calls the function of a group ("read" or "change") on the node that knows its things.
func _ask(group: String, what: String, arguments: Array) -> Variant:
	var node_name: String = MadeLists.value(EventLists.SOURCES, group, "node")
	var function: String = MadeLists.value(EventLists.SOURCES, group, what)
	var node: Node = self if node_name == str(name) else buildings if node_name == "Buildings" else get_parent().get_node_or_null(node_name) if node_name else null
	if node == null or function == "" or not node.has_method(function):
		return null
	return node.callv(function, arguments)


# --- Things to remember -------------------------------------------------------


func mark_of(key: String) -> float:
	return _marks.get(key, float(MadeLists.value(EventLists.MARKS, key, "start")))


func change_mark(key: String, by: float) -> float:
	var before := mark_of(key)
	_marks[key] = clampf(before + by, MadeLists.value(EventLists.MARKS, key, "low"), MadeLists.value(EventLists.MARKS, key, "high"))
	return _marks[key] - before


# --- Changes ------------------------------------------------------------------


## Used by technologies too.
func apply(effect: EventEffect) -> void:
	if effect.chance < 100.0 and randf() * 100.0 >= effect.chance:
		return
	var now := read(effect.value)
	# What lasts forever is worked out without what is only there for some days; otherwise a technology
	# found during a strike (work speed 0) would bring nothing.
	if effect.days == 0:
		for change in _running:
			if change["value"] == effect.value:
				now -= change["change"]
	var amount := effect.roll(read)
	var by := amount
	match effect.action:
		EventEffect.Action.MULTIPLY:
			by = now * amount - now
		EventEffect.Action.SET:
			by = amount - now
	if effect.loss:
		by = maxf(by, -maxf(read(effect.value), 0.0))
	var changed := change(effect.value, by)
	if effect.days > 0 and changed != 0.0:
		_running.append({"value": effect.value, "change": changed, "days": effect.days})


func apply_all(effects: Array[EventEffect]) -> void:
	for effect in effects:
		if effect:
			apply(effect)


## Choices that cannot be picked: index -> reason; "" for those that are not even shown.
func _problems(def: EventDef) -> Dictionary:
	var result := {}
	for i in def.choices.size():
		var choice := def.choices[i]
		if choice == null:
			continue
		for condition in choice.conditions:
			if condition and not condition.holds(read(condition.value)):
				result[i] = "" if choice.hidden_if_not else Values.condition_text(condition)
		if result.has(i):
			continue
		var needs := {}
		for effect in choice.effects:
			if effect and effect.cost(read) > 0.0:
				needs[effect.value] = needs.get(effect.value, 0.0) + effect.cost(read)
		for value: String in needs:
			if read(value) < needs[value]:
				result[i] = EventLists.text("not_enough").format({"what": Values.title_of(value)})
	return result


## Words that can be used in texts: {country}, {days_passed}, every value like {money} or {item:lumber}, and the maker's own.
func _names(def: EventDef) -> Dictionary:
	var names := {"country": player_country.record().get("name", "") if player_country else "", "days_passed": days_passed}
	for value in Game.all_values():
		names[value] = Game.get_value(value)
	names.merge(_words, true)
	for word in EventCard.words_in(def):
		if Values.group_of(word):
			names[word] = String.num(read(word), 2).trim_suffix(".0")
	return names


func _choose_words() -> void:
	_words = {}
	for word: String in MadeLists.records(EventLists.WORDS):
		var lines := Array((MadeLists.value(EventLists.WORDS, word, "list") as String).split("\n", false))
		if lines.is_empty():
			continue
		if MadeLists.value(EventLists.WORDS, word, "keep"):
			_words[word] = _kept_words.get_or_add(word, lines.pick_random())
		else:
			_words[word] = lines.pick_random()


# --- Window -------------------------------------------------------------------


func _build_window() -> void:
	if screen == null:
		return
	# Covers the screen so that nothing behind the event can be pressed.
	_cover = ColorRect.new()
	_cover.name = "EventCover"
	_cover.color = Color(0, 0, 0, 0.45)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.hide()
	screen.add_child.call_deferred(_cover)
	_place = MarginContainer.new()
	_place.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.add_child(_place)
	_card = EventCard.new()
	_place.add_child(_card)
	_card.chosen.connect(choose)
	_card.finished.connect(close)


## Puts the window where the look of the event wants it.
func _set_look(def: EventDef) -> void:
	var place: String = def.look_value("place")
	_stopped = def.look_value("stops")
	_cover.color.a = def.look_value("dark")
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP if _stopped else Control.MOUSE_FILTER_IGNORE
	_card.size_flags_horizontal = {"left": Control.SIZE_SHRINK_BEGIN, "right": Control.SIZE_SHRINK_END}.get(place, Control.SIZE_SHRINK_CENTER)
	_card.size_flags_vertical = {"top": Control.SIZE_SHRINK_BEGIN, "bottom": Control.SIZE_SHRINK_END}.get(place, Control.SIZE_SHRINK_CENTER)
	# Away from the top bar and the buttons at the edges.
	for side: String in ["left", "right", "top", "bottom"]:
		_place.add_theme_constant_override("margin_" + side, 0 if place == "middle" else 34)


## Opens an event right away. From other mechanics: open_event("strike").
func open_event(key: String) -> void:
	var def: EventDef = _defs.get(key)
	if def == null or _card == null:
		push_warning("Events: there is no event named \"%s\"." % key)
		_open_next()
		return
	if is_open():
		_queue.append(key)
		return
	_days.note(key)
	_choose_words()
	apply_all(def.effects)
	if def.sound_key():
		Sounds.play(def.sound_key())
	if def.is_message():
		var names := _names(def)
		Game.notify(def.name.format(names), def.text.format(names), def.shown_picture() if def.shown_picture() else "bell", 6.0)
		opened.emit(key)
		if def.choices and def.choices[0]:
			_open = key
			_choose(0)
			_open = ""
		closed.emit(key)
		_open_next.call_deferred()
		return
	_show(key, def.answer_days if not def.look_value("stops") else 0)
	opened.emit(key)


func _show(key: String, days_left: int) -> void:
	var def: EventDef = _defs[key]
	_open = key
	_days_left = days_left
	_set_look(def)
	if time and _stopped:
		_speed_before = time.speed
		time.pause()
		time.space_pauses = false
	_card.show_event(def, _names(def), _problems(def))
	_card.show_days_left(_days_left)
	_cover.show()
	_cover.move_to_front()


func choose(index: int) -> void:
	var def: EventDef = _defs[_open]
	# While the game goes on the money can be gone by now.
	var problems := _problems(def)
	if problems.has(index):
		_card.show_event(def, _names(def), problems)
		_card.show_days_left(_days_left)
		return
	var text := _choose(index)
	if text:
		_days_left = 0
		_card.show_result(def, text, _names(def))
	else:
		close()


## Applies a choice; returns the text to show after it.
func _choose(index: int) -> String:
	var choice: EventChoice = _defs[_open].choices[index]
	apply_all(choice.effects)
	_lead_to(choice.next_event, choice.next_days)
	var outcome := choice.pick_outcome()
	if outcome == null:
		return choice.result
	apply_all(outcome.effects)
	_lead_to(outcome.next_event, outcome.next_days)
	return outcome.result if outcome.result else choice.result


func _lead_to(key: String, days: int) -> void:
	if key == "":
		return
	if days <= 0:
		_queue.push_front(key)
	else:
		_days.later(key, days)


func close() -> void:
	if not is_open():
		return
	var key := _open
	_hide_window()
	closed.emit(key)
	_open_next.call_deferred()


func _hide_window() -> void:
	_open = ""
	_days_left = 0
	if _cover:
		_cover.hide()
	if time and _stopped:
		time.space_pauses = true
		time.set_speed(_speed_before)
	_stopped = false


## Esc does not open the pause menu while an event waits for an answer.
func _input(event: InputEvent) -> void:
	if is_open() and _stopped and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()


# --- Save / load --------------------------------------------------------------


func save_data() -> Dictionary:
	var data := _days.save_data()
	data.merge({"running": _running.duplicate(true), "queue": _queue.duplicate(), "marks": _marks.duplicate(), "words": _kept_words.duplicate(),
		"open": _open, "days_left": _days_left})
	return data


func load_data(data: Dictionary) -> void:
	if is_open():
		_hide_window()
	_days.load_data(data)
	_running.assign(data.get("running", []).duplicate(true))
	for running in _running:
		running["days"] = int(running["days"])
	_queue.assign(data.get("queue", []))
	_marks = data.get("marks", {}).duplicate()
	_kept_words = data.get("words", {}).duplicate()
	# An event that did not stop the game can be open in a save.
	if _defs.has(data.get("open", "")):
		_choose_words()
		_show(data["open"], int(data.get("days_left", 0)))
