class_name GameEvents
extends Node
## Brings the events in res://mechanics/events/list/ into the game: checks them every day, stops time and
## shows the window, applies the result of the choice and undoes what was only for some days.
## Days between two chance events: Game.days_between_events.

const LIST := "res://mechanics/events/list/"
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

var days_passed := 0

var _defs := {}
## Key -> day it last came.
var _came := {}
## Changes that will be undone: [{value, change, days}]
var _running: Array[Dictionary] = []
## Events that will come later: [{key, days}]
var _waiting: Array[Dictionary] = []
var _queue: Array[String] = []
var _last_chance_day := 0
var _open := ""
var _cover: ColorRect
var _card: EventCard
var _speed_before := 0


func _ready() -> void:
	add_to_group("save")
	if DirAccess.dir_exists_absolute(LIST):
		for file in ResourceLoader.list_directory(LIST):
			if file.ends_with(".tres"):
				var def := load(LIST + file) as EventDef
				if def:
					_defs[file.get_basename()] = def
	if time:
		time.day_passed.connect(_on_day_passed)
	_build_window()
	var wanted := OS.get_environment(TRY) if OS.has_feature("editor") else ""
	if wanted:
		open_event.call_deferred(wanted)


func is_open() -> bool:
	return _open != ""


# --- Every day ----------------------------------------------------------------


func _on_day_passed(_day: int, _month: int, _year: int) -> void:
	days_passed += 1
	for change: Dictionary in _running.duplicate():
		change["days"] -= 1
		if change["days"] <= 0:
			_running.erase(change)
			_change(change["value"], -change["change"])
	for later: Dictionary in _waiting.duplicate():
		later["days"] -= 1
		if later["days"] <= 0:
			_waiting.erase(later)
			_queue.append(later["key"])
	for key: String in _defs:
		var def: EventDef = _defs[key]
		if def.when == EventDef.When.ON_DAY and def.day == days_passed and _may_come(key):
			_queue.append(key)
	if _queue.is_empty() and days_passed - _last_chance_day >= Game.days_between_events:
		var lucky := _defs.keys().filter(func(key: String) -> bool:
			var def: EventDef = _defs[key]
			return def.when == EventDef.When.RANDOM and days_passed >= def.first_day and randf() < 1.0 / maxf(def.every_days, 1.0) and _may_come(key))
		if lucky:
			_last_chance_day = days_passed
			_queue.append(lucky.pick_random())
	_open_next()


func _may_come(key: String) -> bool:
	var def: EventDef = _defs[key]
	if def.once and _came.has(key):
		return false
	for condition in def.conditions:
		if condition and not condition.holds(read(condition.value)):
			return false
	return true


func _open_next() -> void:
	if not is_open() and not _queue.is_empty():
		open_event(_queue.pop_front())


# --- Values -------------------------------------------------------------------


func read(value: String) -> float:
	if value == Values.DAYS:
		return days_passed
	if value.begins_with(Values.ITEM):
		return buildings.total_of(value.trim_prefix(Values.ITEM)) if buildings else 0
	if value.begins_with(Values.BUILDING):
		return buildings.count_of(value.trim_prefix(Values.BUILDING)) if buildings else 0
	var now: Variant = Game.get_value(value)
	return float(now) if now is int or now is float else 0.0


## Adds to a value; returns how much it really changed.
func _change(value: String, by: float) -> float:
	if value.begins_with(Values.ITEM):
		return buildings.change_total(value.trim_prefix(Values.ITEM), roundi(by)) if buildings else 0
	if not Game.has_value(value):
		push_warning("Events: there is no value named \"%s\" in res://game/values.gd." % value)
		return 0.0
	var before: Variant = Game.get_value(value)
	Game.set_value(value, roundi(before + by) if before is int else before + by)
	return Game.get_value(value) - before


## Used by technologies too.
func apply(effect: EventEffect) -> void:
	var now := read(effect.value)
	# What lasts forever is worked out without what is only there for some days; otherwise a technology
	# found during a strike (work speed 0) would bring nothing.
	if effect.days == 0:
		for change in _running:
			if change["value"] == effect.value:
				now -= change["change"]
	var by := effect.amount
	match effect.action:
		EventEffect.Action.MULTIPLY:
			by = now * effect.amount - now
		EventEffect.Action.SET:
			by = effect.amount - now
	var changed := _change(effect.value, by)
	if effect.days > 0 and changed != 0.0:
		_running.append({"value": effect.value, "change": changed, "days": effect.days})


## Choices that cost more than there is: index -> reason.
func _problems(def: EventDef) -> Dictionary:
	var result := {}
	for i in def.choices.size():
		if def.choices[i] == null:
			continue
		var needs := {}
		for effect in def.choices[i].effects:
			if effect and effect.action == EventEffect.Action.ADD and effect.amount < 0.0:
				needs[effect.value] = needs.get(effect.value, 0.0) - effect.amount
		for value: String in needs:
			if read(value) < needs[value]:
				result[i] = "Not enough: %s" % Values.title_of(value)
	return result


## Words that can be used in texts: {country}, {days_passed} and every value, like {money}.
func _names() -> Dictionary:
	var names := {"country": player_country.record().get("name", "") if player_country else "", "days_passed": days_passed}
	for value in Game.all_values():
		names[value] = Game.get_value(value)
	return names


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
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.add_child(middle)
	_card = EventCard.new()
	middle.add_child(_card)
	_card.chosen.connect(choose)
	_card.finished.connect(close)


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
	_open = key
	_came[key] = days_passed
	if time:
		_speed_before = time.speed
		time.pause()
		time.space_pauses = false
	_card.show_event(def, _names(), _problems(def))
	_cover.show()
	_cover.move_to_front()
	Sounds.play("event_opens")
	opened.emit(key)


func choose(index: int) -> void:
	var def: EventDef = _defs[_open]
	var choice := def.choices[index]
	for effect in choice.effects:
		if effect:
			apply(effect)
	if choice.next_event:
		_waiting.append({"key": choice.next_event, "days": maxi(choice.next_days, 1)})
	if choice.result:
		_card.show_result(def, choice, _names())
	else:
		close()


func close() -> void:
	if not is_open():
		return
	var key := _open
	_open = ""
	_cover.hide()
	if time:
		time.space_pauses = true
		time.set_speed(_speed_before)
	closed.emit(key)
	_open_next.call_deferred()


## Esc does not open the pause menu while an event waits for an answer.
func _input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()


# --- Save / load --------------------------------------------------------------


func save_data() -> Dictionary:
	return {"days_passed": days_passed, "last_chance_day": _last_chance_day, "came": _came.duplicate(), "running": _running.duplicate(true),
		"waiting": _waiting.duplicate(true), "queue": _queue.duplicate()}


func load_data(data: Dictionary) -> void:
	days_passed = int(data.get("days_passed", 0))
	_last_chance_day = int(data.get("last_chance_day", 0))
	_came.clear()
	for key: String in data.get("came", {}):
		_came[key] = int(data["came"][key])
	_running.assign(data.get("running", []))
	for change in _running:
		change["days"] = int(change["days"])
	_waiting.assign(data.get("waiting", []))
	for later in _waiting:
		later["days"] = int(later["days"])
	_queue.assign(data.get("queue", []))
