@tool
extends RefCounted
## A day and an hour looked at in the editor: who is where then, with the values the game starts with.

var day := 1
var hour := 8.0
## ValueList.list()
var values: Array[Dictionary] = []
## Character -> plan, for one whose plan is chosen on the screen instead of by the day.
var chosen := {}
var _asked := {}


func today() -> Dictionary:
	return CalendarLists.about(day, hour)


func plan_of(who: CharacterDef) -> DayPlan:
	if chosen.has(who):
		return chosen[who]
	if who == null or _asked.has(who):
		return null
	_asked[who] = true
	var found: DayPlan = who.plan_for(today(), read)
	_asked.erase(who)
	return found


func stop_of(who: CharacterDef) -> DayStop:
	var plan := plan_of(who)
	return plan.stop_at(hour) if plan else null


func read(key: String) -> Variant:
	var name := key.get_slice(":", 1)
	match key.get_slice(":", 0) if key.contains(":") else "":
		"now":
			var now := today()
			return now["dates"] if name == "date" else now.get(name)
		"place":
			var stop := stop_of(CharacterDef.read(name))
			return stop.place if stop else ""
		"way":
			var stop := stop_of(CharacterDef.read(name))
			return "" if stop == null else stop.way if stop.way else CharacterLists.usual_way()
	return ValueList.find(key, values).get("start")
