class_name Research
extends Node
## Research: some technologies at a time (Game.research_places), the others wait in a queue.
## The tree comes from res://mechanics/research/techs/ (Tech screen of the editor).
## Speed: Game.research_speed days of work per day, times the speed of the branch.

signal changed
signal finished(key: String)
signal era_began(key: String)

@export var time: Node
## Applies the value changes of a technology and knows all values that can be paid with.
@export var events: GameEvents

## Key -> how many times it was researched
var known := {}
## Being researched now.
var running: Array[String] = []
## The first of them ("": nothing).
var current: String:
	get:
		return running[0] if running else ""
## Key -> days of work done. A key in here is paid; research that was put aside goes on from here.
var done := {}
var queue: Array[String] = []
## Those that stood still today because their daily costs could not be paid.
var unpaid := {}

var techs := {}
## "machine:loom" -> [keys of the technologies that unlock it]
var _unlocked_by := {}
## Eras that have begun.
var _eras := {}


## Read here, before the _ready of the Research window, which draws the tree.
func _enter_tree() -> void:
	techs = TechLibrary.techs()
	_unlocked_by.clear()
	for key: String in techs:
		for thing: String in techs[key].unlocks:
			_unlocked_by.get_or_add(thing, []).append(key)
		if techs[key].from_start:
			known[key] = 1


func _ready() -> void:
	add_to_group("save")
	if time:
		time.day_passed.connect(_on_day_passed)
	_begin.call_deferred()


func _begin() -> void:
	for key: String in known:
		_apply(techs[key])
	_look_at_eras(false)


func _on_day_passed(_day: int, _month: int, _year: int) -> void:
	_look_at_eras()
	_start_next()
	var worked := not running.is_empty() or not queue.is_empty()
	unpaid.clear()
	for key: String in running.duplicate():
		# Another one that was finished today may have ruled it out.
		if key not in running:
			continue
		var tech: TechDef = techs[key]
		if _missing(tech.per_day):
			unpaid[key] = true
			continue
		_pay(tech.per_day)
		done[key] += speed_of(key)
		if done[key] >= tech.work(level_of(key)):
			_finish(key)
	if worked:
		changed.emit()


## Days of work done per day.
func speed_of(key: String) -> float:
	return Game.research_speed * float(MadeLists.value(ResearchLists.BRANCHES, techs[key].branch, "speed"))


# --- Queue --------------------------------------------------------------------


## Begins what can begin, from the front of the queue. If there is no money for one the others behind it wait too.
func _start_next() -> void:
	for key: String in queue.duplicate():
		if running.size() >= Game.research_places:
			return
		if running.any(func(other: String) -> bool: return key in techs[other].excludes or other in techs[key].excludes):
			continue
		if not _has_place(key) or not _needs_known(key) or why_not(key):
			continue
		if not done.has(key):
			if _missing(price_of(key)):
				return
			_pay(price_of(key))
			done[key] = 0.0
		queue.erase(key)
		running.append(key)


func _has_place(key: String) -> bool:
	var most: int = MadeLists.value(ResearchLists.BRANCHES, techs[key].branch, "places")
	return most <= 0 or running.filter(func(other: String) -> bool: return techs[other].branch == techs[key].branch).size() < most


func _finish(key: String) -> void:
	known[key] = level_of(key) + 1
	done.erase(key)
	running.erase(key)
	var tech: TechDef = techs[key]
	_apply(tech)
	# What it rules out, and what needs that, leaves the queue.
	for other: String in queue.duplicate() + running.duplicate():
		if path(other).any(is_blocked):
			queue.erase(other)
			running.erase(other)
	Game.notify(tech.name, "Research finished.", "flask")
	Sounds.play("research_done")
	if tech.event and events:
		events.open_event(tech.event)
	finished.emit(key)
	_look_at_eras()
	_start_next()
	changed.emit()


func _apply(tech: TechDef) -> void:
	if events:
		for effect in tech.effects:
			if effect:
				events.apply(effect)


## Technologies still to be researched for this one, in order; itself is last.
func path(key: String) -> Array[String]:
	return TechLibrary.path_to(key, techs, known).filter(func(step: String) -> bool: return step == key or not known.has(step))


## Researches it; technologies that are needed first go before it.
func choose(key: String) -> void:
	if is_done(key) or path(key).any(is_blocked):
		return
	for step in path(key):
		if step not in running and step not in queue and (Game.research_queue <= 0 or queue.size() < Game.research_queue):
			queue.append(step)
	_start_next()
	changed.emit()


## Takes it out of the queue, together with what depends on it.
func cancel(key: String) -> void:
	for other: String in running.duplicate():
		if other == key:
			running.erase(other)
			if not Game.research_keeps_work:
				done.erase(other)
	queue.assign(queue.filter(func(other: String) -> bool: return key not in path(other)))
	_start_next()
	changed.emit()


# --- What is possible ---------------------------------------------------------


func level_of(key: String) -> int:
	return known.get(key, 0)


## For events: by > 0 teaches it at once, by < 0 makes it forgotten (what it changed stays). Returns how much really changed.
func give(key: String, by: int) -> int:
	if not techs.has(key) or by == 0 or by > 0 and is_done(key) or by < 0 and not known.has(key):
		return 0
	if by > 0:
		_finish(key)
		return 1
	known.erase(key)
	finished.emit("")
	changed.emit()
	return -1


## Nothing more to research in it?
func is_done(key: String) -> bool:
	return known.has(key) and techs[key].times > 0 and level_of(key) >= techs[key].times


## Ruled out by a technology that is known.
func is_blocked(key: String) -> bool:
	return not known.has(key) and known.keys().any(func(other: String) -> bool:
		return techs.has(other) and (key in techs[other].excludes or other in techs[key].excludes))


func _needs_known(key: String) -> bool:
	return TechLibrary.needs_of(key, techs, known).all(func(need: String) -> bool: return known.has(need))


## "known", "current", "queued", "open" (can begin now), "later" (something else is needed first) or "blocked".
func state_of(key: String) -> String:
	if key in running:
		return "current"
	if key in queue:
		return "queued"
	if is_done(key):
		return "known"
	if is_blocked(key):
		return "blocked"
	return "open" if _needs_known(key) and why_not(key) == "" else "later"


## Why it cannot begin although all technologies it needs are known: era, conditions; "" if it can.
func why_not(key: String) -> String:
	var tech: TechDef = techs[key]
	if is_blocked(key):
		return "Not possible any more."
	if tech.era and not era_open(tech.era):
		return why_no_era(tech.era)
	for condition in tech.conditions:
		if condition and events and not condition.holds(events.read(condition.value)):
			return EventValues.condition_text(condition)
	return ""


func is_shown(key: String) -> bool:
	return not techs[key].hidden or known.has(key) or state_of(key) not in ["later", "blocked"]


func era_open(era: String) -> bool:
	return why_no_era(era) == ""


## "Industrial age: 2 more of Early modern"; "" if it has begun. Eras that were deleted hold nothing back.
func why_no_era(era: String) -> String:
	var order := MadeLists.records(ResearchLists.ERAS).keys()
	var at := order.find(era)
	if at < 0 or _eras.has(era):
		return ""
	var title := MadeLists.title(ResearchLists.ERAS, era)
	var day: int = MadeLists.value(ResearchLists.ERAS, era, "day")
	if events and events.days_passed < day:
		return "%s begins in %d days." % [title, day - events.days_passed]
	if at == 0:
		return ""
	var before: String = order[at - 1]
	if not era_open(before):
		return "%s comes after %s." % [title, MadeLists.title(ResearchLists.ERAS, before)]
	var there := techs.keys().filter(func(key: String) -> bool: return techs[key].era == before)
	var wanted := mini(MadeLists.value(ResearchLists.ERAS, era, "known"), there.size())
	var left := wanted - there.filter(func(key: String) -> bool: return known.has(key)).size()
	return "%s needs %d more of %s." % [title, left, MadeLists.title(ResearchLists.ERAS, before)] if left > 0 else ""


## An era that has begun does not end.
func _look_at_eras(tell := true) -> void:
	for era: String in MadeLists.records(ResearchLists.ERAS):
		if _eras.has(era) or not era_open(era):
			continue
		_eras[era] = true
		if not tell:
			continue
		era_began.emit(era)
		Game.notify(MadeLists.title(ResearchLists.ERAS, era), MadeLists.value(ResearchLists.ERAS, era, "about"), "clock")
		var event: String = MadeLists.value(ResearchLists.ERAS, era, "event")
		if event and events:
			events.open_event(event)


# --- Costs --------------------------------------------------------------------


func price_of(key: String) -> Dictionary:
	return techs[key].price(level_of(key))


func have(value: String) -> float:
	return events.read(value) if events else float(Game.get_value(value))


## What there is not enough of: value -> how many are needed.
func _missing(price: Dictionary) -> Dictionary:
	var result := {}
	for value: String in price:
		if have(value) < price[value]:
			result[value] = price[value]
	return result


func can_pay(key: String) -> bool:
	return done.has(key) or _missing(price_of(key)).is_empty()


func _pay(price: Dictionary) -> void:
	for value: String in price:
		if events:
			events.change(value, -price[value])
		else:
			Game.add(value, -price[value])


## 0 - 1
func progress_of(key: String) -> float:
	return 1.0 if is_done(key) else clampf(done.get(key, 0.0) / maxf(techs[key].work(level_of(key)), 0.001), 0.0, 1.0)


## Days left at today's speed; -1 if research stands still.
func days_left(key: String) -> int:
	return ceili((techs[key].work(level_of(key)) - done.get(key, 0.0)) / speed_of(key)) if speed_of(key) > 0.0 and not unpaid.has(key) else -1


## Can "machine:loom" or "feature:trade" be used?
func is_open(thing: String) -> bool:
	return why_locked(thing) == ""


## Why "machine:loom" cannot be used yet; "" if it can.
func why_locked(thing: String) -> String:
	var by: Array = _unlocked_by.get(thing, [])
	if by.is_empty() or by.any(func(key: String) -> bool: return known.has(key)):
		return ""
	return "Research first: %s" % techs[by[0]].name


## Name of the technology that unlocks it; "" if it is available from the start.
func unlocked_by(thing: String) -> String:
	var by: Array = _unlocked_by.get(thing, [])
	return techs[by[0]].name if by else ""


# --- Save / load --------------------------------------------------------------


func save_data() -> Dictionary:
	return {"known": known.duplicate(), "running": running.duplicate(), "done": done.duplicate(), "queue": queue.duplicate(), "eras": _eras.keys()}


## The value changes are not applied again; the values themselves are in the save. Deleted technologies are dropped.
func load_data(data: Dictionary) -> void:
	known.clear()
	# Older saves have a list of keys here, and only one technology being researched.
	var old: Variant = data.get("known", {})
	for key: String in old:
		if techs.has(key):
			known[key] = int(old[key]) if old is Dictionary else 1
	done.clear()
	for key: String in data.get("done", {}):
		if techs.has(key):
			done[key] = float(data["done"][key])
	running.assign(data.get("running", [data.get("current", "")]).filter(func(key: String) -> bool: return done.has(key)))
	queue.assign(data.get("queue", []).filter(func(key: String) -> bool: return techs.has(key)))
	_eras.clear()
	for era: String in data.get("eras", []):
		_eras[era] = true
	_look_at_eras(false)
	unpaid.clear()
	finished.emit("")
	changed.emit()
