@tool
class_name DayPlan
extends MadeThing
## How a character spends a day. The first plan that fits the day is followed.

const OLD_DAYS := ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]

@export var name := "Usual day"
## Days of the week (CalendarLists.WEEKDAYS). Empty: every day.
@export var days: Array[String] = []
## Seasons (CalendarLists.SEASONS). Empty: all year.
@export var seasons: Array[String] = []
## Only on these special dates (CalendarLists.DATES). Empty: it does not matter.
@export var dates: Array[String] = []
## Only on the birthday of the character.
@export var birthday := false
## Only if all of these hold.
@export var checks: Array[ValueCheck] = []
## Clothes on such a day (CharacterLists.OUTFITS). Empty: what fits the season.
@export var outfit := ""
## In the order of the day.
@export var stops: Array[DayStop] = []

## Files of the first version kept the days of the week as bits.
var weekdays: int:
	set(bits):
		days.clear()
		if bits != 127:
			for i in 7:
				if bits & (1 << i):
					days.append(OLD_DAYS[i])
			if days.is_empty():
				days.append("never")


## today: CalendarLists.about(day)
func fits(today: Dictionary, read: Callable, is_birthday := false) -> bool:
	return (days.is_empty() or today["weekday"] in days) and (seasons.is_empty() or today["season"] in seasons) \
			and (dates.is_empty() or dates.any(func(key: String) -> bool: return key in today["dates"])) \
			and (is_birthday or not birthday) and ValueCheck.all_hold(checks, read)


## Does it fit whatever day it is?
func always_fits() -> bool:
	return days.is_empty() and seasons.is_empty() and dates.is_empty() and not birthday and checks.is_empty()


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
