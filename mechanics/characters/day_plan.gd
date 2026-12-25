@tool
class_name DayPlan
extends Resource
## How a character spends a day. The first plan that fits the day is followed.

const EVERY_DAY := 127

@export var name := "Usual day"
## On which days of the week.
@export_flags("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun") var weekdays := EVERY_DAY
## Only if all of these hold.
@export var checks: Array[ValueCheck] = []
## In the order of the day.
@export var stops: Array[DayStop] = []


func fits(weekday: int, read: Callable) -> bool:
	return weekdays & (1 << weekday) and ValueCheck.all_hold(checks, read)


## Number of the stop at this hour. Before the first one: the last, where the night was spent. -1: no stops.
func number_at(hour: float) -> int:
	var found := stops.size() - 1
	for i in stops.size():
		if stops[i].at <= hour + 0.0001:
			found = i
	return found


func stop_at(hour: float) -> DayStop:
	return stops[number_at(hour)] if stops else null


## The stop before the one at this hour; null if there is only one.
func before(hour: float) -> DayStop:
	return stops[number_at(hour) - 1] if stops.size() > 1 else null


func sort() -> void:
	stops.sort_custom(func(a: DayStop, b: DayStop) -> bool: return a.at < b.at)
