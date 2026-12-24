class_name Research
extends Node
## Research: one technology at a time, the others wait in a queue.
## The tree comes from res://mechanics/research/techs/ (Tech screen of the editor).
## Speed: Game.research_speed days of work per day.

signal changed
signal finished(key: String)

@export var time: Node
## Applies the value changes of a technology.
@export var events: GameEvents

## Key -> true
var known := {}
## Being researched now ("": nothing).
var current := ""
## Key -> days of work done. A key in here is paid; research that was put aside goes on from here.
var done := {}
var queue: Array[String] = []

var techs := {}
## "machine:loom" -> [keys of the technologies that unlock it]
var _unlocked_by := {}


## Read here, before the _ready of the Research window, which draws the tree.
func _enter_tree() -> void:
	techs = TechLibrary.techs()
	_unlocked_by.clear()
	for key: String in techs:
		for thing: String in techs[key].unlocks:
			_unlocked_by.get_or_add(thing, []).append(key)


func _ready() -> void:
	add_to_group("save")
	if time:
		time.day_passed.connect(_on_day_passed)


func _on_day_passed(_day: int, _month: int, _year: int) -> void:
	if current == "":
		_start_next()
	if current != "":
		done[current] += Game.research_speed
		if done[current] >= techs[current].days:
			_finish(current)
	if current != "" or not queue.is_empty():
		changed.emit()


## Next in the queue; waits there until there is money for it.
func _start_next() -> void:
	if current != "" or queue.is_empty():
		return
	var key := queue[0]
	if not done.has(key):
		if Game.money < techs[key].cost:
			return
		Game.money -= techs[key].cost
		done[key] = 0.0
	queue.pop_front()
	current = key


func _finish(key: String) -> void:
	known[key] = true
	done.erase(key)
	current = ""
	var tech: TechDef = techs[key]
	if events:
		for effect in tech.effects:
			if effect:
				events.apply(effect)
	Game.notify(tech.name, "Research finished.", "flask")
	Sounds.play("research_done")
	finished.emit(key)
	_start_next()
	changed.emit()


## Researches it; technologies that are needed first go before it.
func choose(key: String) -> void:
	for step in TechLibrary.path_to(key, techs):
		if not known.has(step) and step != current and not queue.has(step):
			queue.append(step)
	_start_next()
	changed.emit()


## Takes it out of the queue, together with what depends on it. The work done so far is kept.
func cancel(key: String) -> void:
	if current == key:
		current = ""
	queue.assign(queue.filter(func(other: String) -> bool: return not TechLibrary.path_to(other, techs).has(key)))
	_start_next()
	changed.emit()


## "known", "current", "queued", "open" (can begin now) or "later" (something else is needed first).
func state_of(key: String) -> String:
	if known.has(key):
		return "known"
	if current == key:
		return "current"
	if queue.has(key):
		return "queued"
	return "open" if techs[key].needs.all(func(need: String) -> bool: return known.has(need) or not techs.has(need)) else "later"


## 0 - 1
func progress_of(key: String) -> float:
	return 1.0 if known.has(key) else clampf(done.get(key, 0.0) / maxf(techs[key].days, 1.0), 0.0, 1.0)


## Days left at today's speed; -1 if research stands still.
func days_left(key: String) -> int:
	return ceili((techs[key].days - done.get(key, 0.0)) / Game.research_speed) if Game.research_speed > 0.0 else -1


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
	return {"known": known.keys(), "current": current, "done": done.duplicate(), "queue": queue.duplicate()}


## The value changes are not applied again; the values themselves are in the save. Deleted technologies are dropped.
func load_data(data: Dictionary) -> void:
	known.clear()
	for key: String in data.get("known", []):
		if techs.has(key):
			known[key] = true
	done.clear()
	for key: String in data.get("done", {}):
		if techs.has(key):
			done[key] = float(data["done"][key])
	current = data.get("current", "") if done.has(data.get("current", "")) else ""
	queue.assign(data.get("queue", []).filter(func(key: String) -> bool: return techs.has(key)))
	finished.emit("")
	changed.emit()
