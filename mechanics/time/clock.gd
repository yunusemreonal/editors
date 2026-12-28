extends Node
## Time of the game. Reachable from any code as "Clock":
##     Clock.text()       → "Mon 08:10"
##     Clock.sleep()      → the next morning
##     Clock.pass_minutes(30)
##     Clock.today()      → {weekday, season, season_day, year, part, dates...}; the calendar is in Characters > Definitions
## The time itself is in the values: Game.day, Game.hour (13.5 = half past one).
## It runs while there is a Villagers node, so not in the menu, and stops during conversations.

signal day_started(day: int)
signal slept

## Set by "In the game" of the Characters screen.
const TRY := "TRY_HOUR"

## Set it to true to stop the time (a menu is open...).
var paused := false

var _today := {}


func _ready() -> void:
	if OS.has_environment(TRY):
		Game.hour = float(OS.get_environment(TRY))
		if OS.has_environment("TRY_DAY"):
			Game.day = int(OS.get_environment("TRY_DAY"))


func _process(delta: float) -> void:
	if not paused and not Talk.running and get_tree().get_first_node_in_group("villagers"):
		pass_minutes(delta * Game.minutes_per_second)


func pass_minutes(minutes: float) -> void:
	Game.hour += minutes / 60.0
	while Game.hour >= 24.0:
		Game.hour -= 24.0
		_new_day()


## To the morning: of the same day if it is still night, otherwise of the next one.
func sleep() -> void:
	if Game.hour >= Game.wakes_up_at:
		_new_day()
	Game.hour = Game.wakes_up_at
	slept.emit()


func _new_day() -> void:
	Game.day += 1
	day_started.emit(Game.day)


## The first day of the week is 0; the game begins with it.
func weekday() -> int:
	return posmod(Game.day - 1, maxi(MadeLists.records(CalendarLists.WEEKDAYS).size(), 1))


## Everything the calendar says about now: see CalendarLists.about().
func today() -> Dictionary:
	if _today.get("day") != Game.day:
		_today = CalendarLists.about(Game.day, Game.hour)
	if _today["hour"] != Game.hour:
		_today["hour"] = Game.hour
		_today["part"] = CalendarLists.part(Game.hour)
	return _today


## Key of the season: "winter".
func season() -> String:
	return today()["season"]


## What is written on the screen; the pattern is in Characters > Definitions.
func text() -> String:
	var steps := 60.0 / maxi(Game.clock_step, 1)
	return CalendarLists.text(Game.day, floorf(Game.hour * steps) / steps)
