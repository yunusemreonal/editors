extends Node
## Time of the game. Reachable from any code as "Clock":
##     Clock.text()       → "Mon 08:10"
##     Clock.sleep()      → the next morning
##     Clock.pass_minutes(30)
## The time itself is in the values: Game.day, Game.hour (13.5 = half past one).
## It runs while there is a Villagers node, so not in the menu, and stops during conversations.

signal day_started(day: int)
signal slept

const WEEKDAYS := ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
## Set by "In the game" of the Characters screen.
const TRY := "TRY_HOUR"

## Set it to true to stop the time (a menu is open...).
var paused := false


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


## 0 = Monday. The first day of the game is a Monday.
func weekday() -> int:
	return posmod(Game.day - 1, 7)


func text() -> String:
	return "%s %s" % [WEEKDAYS[weekday()], DayStop.time_text(floorf(Game.hour * 6.0) / 6.0)]
