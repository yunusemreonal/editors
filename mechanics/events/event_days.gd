@tool
class_name EventDays
extends RefCounted
## Which event comes on which day. The game and the Calendar page of the editor both use it, so the page shows what the game will do.

const When := EventDef.When

## Key -> EventDef
var defs := {}
## func(value: String) -> float
var read := Callable()
## Days between two events that come by chance.
var between := 10

var days_passed := 0
var last_chance_day := 0
## Key -> day it last came.
var came := {}
## Key -> how many times.
var times := {}
## Events whose conditions were already true yesterday.
var _held := {}
var _often := {}
## Events that will come later: [{key, days}]
var waiting: Array[Dictionary] = []


## The events of the next day. busy: others are still waiting to be shown, so none comes by chance.
func next_day(month := 0, busy := false) -> Array[String]:
	days_passed += 1
	var result: Array[String] = []
	for later: Dictionary in waiting.duplicate():
		later["days"] -= 1
		if later["days"] <= 0:
			waiting.erase(later)
			if not defs.has(later["key"]) or defs[later["key"]].holds(read):
				result.append(later["key"])
	for key: String in defs:
		var def: EventDef = defs[key]
		match def.when:
			When.ON_DAY:
				if def.day == days_passed and may_come(key, month):
					result.append(key)
			When.REGULAR:
				if days_passed >= maxi(def.first_day, 1) and (days_passed - def.first_day) % maxi(def.every_days, 1) == 0 and may_come(key, month):
					result.append(key)
			When.AS_SOON:
				var holds := def.holds(read)
				if holds and not _held.has(key) and days_passed >= def.first_day and may_come(key, month):
					result.append(key)
					_held[key] = true
				elif not holds:
					_held.erase(key)
	if not busy and result.is_empty() and days_passed - last_chance_day >= between:
		var lucky := defs.keys().filter(func(key: String) -> bool:
			var def: EventDef = defs[key]
			return def.when == When.RANDOM and days_passed >= def.first_day and randf() < 1.0 / maxf(def.every_days, 1.0) * _often_of(def.kind) and may_come(key, month))
		if lucky:
			last_chance_day = days_passed
			result.append(lucky.pick_random())
	return result


## Asked for every event on every day, so it is looked up only once.
func _often_of(kind: String) -> float:
	if not _often.has(kind):
		_often[kind] = float(MadeLists.value(EventLists.KINDS, kind, "often"))
	return _often[kind]


func may_come(key: String, month := 0) -> bool:
	var def: EventDef = defs[key]
	if def.once and came.has(key) or def.most_times > 0 and times.get(key, 0) >= def.most_times:
		return false
	if def.last_day > 0 and days_passed > def.last_day or def.months and month > 0 and month not in def.months:
		return false
	if def.rest > 0 and came.has(key) and days_passed - came[key] < def.rest:
		return false
	var apart: int = MadeLists.value(EventLists.KINDS, def.kind, "between")
	if apart > 0 and came.keys().any(func(other: String) -> bool: return defs.has(other) and defs[other].kind == def.kind and days_passed - came[other] < apart):
		return false
	return def.holds(read)


func note(key: String) -> void:
	came[key] = days_passed
	times[key] = times.get(key, 0) + 1


## An event that comes days later; 0 is handled by the one who calls.
func later(key: String, days: int) -> void:
	waiting.append({"key": key, "days": maxi(days, 1)})


func save_data() -> Dictionary:
	return {"days_passed": days_passed, "last_chance_day": last_chance_day, "came": came.duplicate(), "times": times.duplicate(),
		"held": _held.keys(), "waiting": waiting.duplicate(true)}


func load_data(data: Dictionary) -> void:
	days_passed = int(data.get("days_passed", 0))
	last_chance_day = int(data.get("last_chance_day", 0))
	came.clear()
	times.clear()
	_held.clear()
	for key: String in data.get("came", {}):
		came[key] = int(data["came"][key])
		# Older saves only know the last day.
		times[key] = int(data.get("times", {}).get(key, 1))
	for key: String in data.get("held", []):
		_held[key] = true
	waiting.assign(data.get("waiting", []).duplicate(true))
	for each in waiting:
		each["days"] = int(each["days"])
