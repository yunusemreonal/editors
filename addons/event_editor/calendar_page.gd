@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "Calendar" page: plays the days of many games through with the rules of the game (event_days.gd) and shows
## how often every event comes. The map and the factories are not played; the values begin as written in game/values.gd,
## money grows by daily_income, and choices are picked by chance.

const Source = preload("event_source.gd")
const Values = preload("res://mechanics/events/event_values.gd")
const LENGTHS := [90, 180, 365, 730, 1825]

var open := Callable()
var days := 365
var games := 50
## Conditions count as true; otherwise they are asked.
var ignore := false
## Event -> {times, games, first}
var found := {}
var _strip: Control
var _tree: Tree
var _note: Label
## [[day, key], ...] of the first game
var _example: Array = []
var _state := {}
var _defs := {}


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "numbers"


func _build(into: Control) -> void:
	var column := VBoxContainer.new()
	into.add_child(column)
	var bar := HFlowContainer.new()
	column.add_child(bar)
	bar.add_child(caption("Play"))
	bar.add_child(options(LENGTHS.map(func(length: int) -> String: return "%d days" % length), LENGTHS.find(days), func(at: int) -> void:
		days = LENGTHS[at]
		play()))
	var many := number_box(games, 1, 500, 1, func(value: float) -> void:
		games = int(value)
		play())
	many.suffix = "times"
	many.custom_minimum_size.x = 110 * unit
	bar.add_child(many)
	var tick := CheckBox.new()
	tick.text = "as if all conditions were true"
	tick.toggled.connect(func(on: bool) -> void:
		ignore = on
		play())
	bar.add_child(tick)
	button(bar, "Again", play)
	_note = label(column, "", "dim")
	_strip = Control.new()
	_strip.custom_minimum_size.y = 60 * unit
	_strip.draw.connect(_draw_strip)
	column.add_child(_strip)
	_tree = Tree.new()
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.hide_root = true
	_tree.columns = 4
	_tree.column_titles_visible = true
	_tree.add_theme_constant_override("icon_max_width", roundi(20 * unit))
	for at in 4:
		_tree.set_column_title(at, ["Event", "Times in one game", "In games", "First on day"][at])
		_tree.set_column_title_alignment(at, HORIZONTAL_ALIGNMENT_LEFT)
		_tree.set_column_expand_ratio(at, 3 if at == 0 else 1)
	_tree.item_activated.connect(func() -> void:
		if _tree.get_selected():
			open.call(_tree.get_selected().get_metadata(0)))
	column.add_child(_tree)


func refresh() -> void:
	if is_node_ready() and is_visible_in_tree():
		play()


# --- Playing ------------------------------------------------------------------


func play() -> void:
	_defs = MadeLists.things_in(EventDef.FOLDER)
	found = {}
	_example = []
	for key: String in _defs:
		found[key] = {"times": 0, "games": 0, "first": 0}
	var start := {}
	for value: Dictionary in Values.Store.list():
		if value["value"] is int or value["value"] is float:
			start[value["name"]] = float(value["value"])
	for game in games:
		var log := _one_game(start.duplicate())
		if game == 0:
			_example = log
		var seen := {}
		for each: Array in log:
			found[each[1]]["times"] += 1
			if not seen.has(each[1]):
				seen[each[1]] = true
				found[each[1]]["games"] += 1
				found[each[1]]["first"] += each[0]
	_show()


func _read(value: String) -> float:
	if value == Values.DAYS:
		return _state["#days"]
	if value.begins_with("mark:") and not _state.has(value):
		return float(MadeLists.value(EventLists.MARKS, value.trim_prefix("mark:"), "start"))
	return _state.get(value, 0.0)


func _one_game(start: Dictionary) -> Array:
	_state = start
	var log := []
	var plan := EventDays.new()
	plan.defs = _defs
	if ignore:
		plan.defs = {}
		for key: String in _defs:
			var easy: EventDef = _defs[key].duplicate()
			easy.conditions = [] as Array[EventCondition]
			plan.defs[key] = easy
	plan.read = _read
	plan.between = roundi(start.get("days_between_events", 10))
	var running := []
	for day in days:
		_state["#days"] = day + 1.0
		_state["money"] = _state.get("money", 0.0) + _state.get("daily_income", 0.0)
		for each: Array in running.duplicate():
			each[2] -= 1
			if each[2] <= 0:
				running.erase(each)
				_state[each[0]] = _state.get(each[0], 0.0) - each[1]
		var queue := plan.next_day((day / 30) % 12 + 1)
		while queue:
			var key: String = queue.pop_front()
			if not _defs.has(key) or log.size() > days * 3:
				continue
			log.append([day + 1, key])
			plan.note(key)
			for next: String in _live(_defs[key], plan, running):
				queue.push_front(next)
	return log


## What the event changes, with a choice the player could pick. Returns the events that follow at once.
func _live(event: EventDef, plan: EventDays, running: Array) -> Array:
	var now := []
	_apply(event.effects, running)
	var free := event.choices.filter(func(choice: EventChoice) -> bool:
		return choice != null and (ignore or EventDef.hold(choice.conditions, _read) and choice.effects.all(func(effect: EventEffect) -> bool: return effect == null or _read(effect.value) >= effect.cost(_read) or effect.cost(_read) == 0.0)))
	if free.is_empty():
		return now
	var choice: EventChoice = free[0] if event.is_message() else free.pick_random()
	for way: Resource in [choice, choice.pick_outcome()]:
		if way == null:
			continue
		_apply(way.effects, running)
		if way.next_event and way.next_days <= 0:
			now.append(way.next_event)
		elif way.next_event:
			plan.later(way.next_event, way.next_days)
	return now


func _apply(effects: Array[EventEffect], running: Array) -> void:
	for effect in effects:
		if effect == null or effect.chance < 100.0 and randf() * 100.0 >= effect.chance:
			continue
		var amount := effect.roll(_read)
		var now := _read(effect.value)
		var to := now + amount if effect.action == EventEffect.Action.ADD else now * amount if effect.action == EventEffect.Action.MULTIPLY else amount
		if effect.loss:
			to = maxf(to, 0.0)
		_state[effect.value] = to
		if effect.days > 0:
			running.append([effect.value, to - now, effect.days])


# --- Showing ------------------------------------------------------------------


func _show() -> void:
	_tree.clear()
	var root := _tree.create_item()
	var order := found.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return found[a]["times"] > found[b]["times"])
	var all := 0
	var never := 0
	for key: String in order:
		var row := _tree.create_item(root)
		var one: Dictionary = found[key]
		all += one["times"]
		row.set_text(0, _defs[key].name)
		row.set_icon(0, _defs[key].shown_picture())
		row.set_metadata(0, key)
		row.set_text(1, String.num(float(one["times"]) / games, 1))
		row.set_text(2, "%d%%" % roundi(100.0 * one["games"] / games))
		row.set_text(3, str(roundi(float(one["first"]) / one["games"])) if one["games"] else "never")
		if one["times"] == 0:
			never += 1
			for at in 4:
				row.set_custom_color(at, Color(1, 0.8, 0.4))
	var each := float(all) / games
	_note.text = "About %s events in a game, one every %s days. %sThe strip is one of the games. The map and the factories are not played, so conditions about items and buildings see none; money grows by daily_income." % [
		String.num(each, 1), String.num(days / maxf(each, 0.01), 0) if all else "-", "%d never came. " % never if never else ""]
	_strip.queue_redraw()


func _draw_strip() -> void:
	var wide := _strip.size.x
	var middle := _strip.size.y * 0.6
	var font := get_theme_default_font()
	var small := roundi(10 * unit)
	_strip.draw_line(Vector2(0, middle), Vector2(wide, middle), Color(1, 1, 1, 0.3), 2.0 * unit)
	var step := 30 if days <= 365 else 90 if days <= 730 else 365
	for day in range(0, days + 1, step):
		var x := wide * day / days
		_strip.draw_line(Vector2(x, middle - 4 * unit), Vector2(x, middle + 4 * unit), Color(1, 1, 1, 0.4), unit)
		_strip.draw_string(font, Vector2(x + 2, _strip.size.y - 2 * unit), str(day), HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(1, 1, 1, 0.5))
	for each: Array in _example:
		var event: EventDef = _defs[each[1]]
		var at := Vector2(wide * each[0] / days, middle)
		_strip.draw_circle(at, 5 * unit, MadeLists.value(EventLists.KINDS, event.kind, "color") if event.kind else TITLE_COLOR)
		if event.shown_picture():
			_strip.draw_texture_rect(event.shown_picture(), Rect2(at - Vector2(9, 28) * unit, Vector2(18, 18) * unit), false)
