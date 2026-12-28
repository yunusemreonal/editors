@tool
class_name CalendarLists
## The calendar of the game: days of the week, seasons, parts of the day, special dates.
## Only the beginning: change it in Characters > Definitions. The game asks the Clock: Clock.season(), Clock.weekday_key().

const WEEKDAYS := {
	"file": "weekdays", "title": "Days of the week", "used_in": [["DayPlan", "days"], ["ValueCheck", "text"]], "least": 1,
	"about": "The week has as many days as this list. The first day of the game is the first one.",
	"first": {
		"mon": {"name": "Mon", "long": "Monday"}, "tue": {"name": "Tue", "long": "Tuesday"}, "wed": {"name": "Wed", "long": "Wednesday"}, "thu": {"name": "Thu", "long": "Thursday"},
		"fri": {"name": "Fri", "long": "Friday"}, "sat": {"name": "Sat", "long": "Saturday"}, "sun": {"name": "Sun", "long": "Sunday"},
	},
	"columns": [{"key": "long", "title": "Whole name", "type": "text", "start": ""}],
}

const SEASONS := {
	"file": "seasons", "title": "Seasons", "used_in": [["DayPlan", "seasons"], ["CharacterDef", "birthday_season"], ["ValueCheck", "text"]],
	"about": "One after the other; together they are a year. They can also be months.",
	"first": {
		"spring": {"name": "Spring", "color": Color("#8fd07a")}, "summer": {"name": "Summer", "color": Color("#f2c94c")},
		"autumn": {"name": "Autumn", "color": Color("#d98a4f")}, "winter": {"name": "Winter", "color": Color("#9cc7e8")},
	},
	"columns": [
		{"key": "days", "title": "Lasts", "type": "number", "start": 28, "low": 1, "high": 1000, "step": 1, "unit": "days"},
		{"key": "color", "title": "Color", "type": "color", "start": Color("#8d8d8d")},
	],
}

const PARTS := {
	"file": "day_parts", "title": "Parts of the day", "used_in": [["ValueCheck", "text"]],
	"about": "Conditions can ask for them: \"Part of the day is Evening\". Before the first one of a day the last one still goes on.",
	"first": {"morning": {"name": "Morning", "from": 6.0}, "noon": {"name": "Noon", "from": 11.0}, "afternoon": {"name": "Afternoon", "from": 14.0}, "evening": {"name": "Evening", "from": 18.0}, "night": {"name": "Night", "from": 22.0}},
	"columns": [{"key": "from", "title": "Begins at", "type": "number", "start": 0.0, "low": 0.0, "high": 23.75, "step": 0.25, "unit": "h"}],
}

const DATES := {
	"file": "special_dates", "title": "Special dates", "used_in": [["DayPlan", "dates"], ["ValueCheck", "text"]],
	"about": "Festivals, market days, the first snow... They come every year. Plans and conditions can ask for them.",
	"first": {},
	"columns": [
		{"key": "season", "title": "Season", "type": "one", "start": "spring", "list": SEASONS},
		{"key": "day", "title": "Day of the season", "type": "number", "start": 1, "low": 1, "high": 1000, "step": 1},
		{"key": "days", "title": "Lasts", "type": "number", "start": 1, "low": 1, "high": 1000, "step": 1, "unit": "days"},
		{"key": "about", "title": "What happens", "type": "text", "start": ""},
	],
}

const TEXTS := {
	"file": "clock_texts", "title": "Texts of the clock", "fixed": true, "used_in": [],
	"about": "In braces: {weekday}, {long}, {time}, {day}, {season}, {season_day}, {year}, {part}, {date}.",
	"first": {"clock": {"name": "{weekday} {time}", "about": "Day and time, as Clock.text() gives them"}},
	"columns": [{"key": "about", "title": "Where", "type": "text", "start": ""}],
}


## Everything about a day of the game: {day, hour, weekday, season, season_day, year, part, dates}
static func about(day: int, hour := 12.0) -> Dictionary:
	var week := MadeLists.records(WEEKDAYS).keys()
	var result := {"day": day, "hour": hour, "weekday": week[posmod(day - 1, week.size())] if week else "", "season": "", "season_day": day, "year": 1, "part": part(hour), "dates": []}
	var length := year_length()
	if length > 0:
		var left := posmod(day - 1, length)
		result["year"] = floori(float(day - 1) / length) + 1
		for key: String in MadeLists.records(SEASONS):
			var days := int(MadeLists.value(SEASONS, key, "days"))
			if left < days:
				result["season"] = key
				result["season_day"] = left + 1
				break
			left -= days
	for key: String in MadeLists.records(DATES):
		var from := day_of(str(MadeLists.value(DATES, key, "season")), int(MadeLists.value(DATES, key, "day")))
		if from > 0 and length > 0 and posmod(day - from, length) < int(MadeLists.value(DATES, key, "days")):
			result["dates"].append(key)
	return result


static func year_length() -> int:
	var result := 0
	for key: String in MadeLists.records(SEASONS):
		result += maxi(int(MadeLists.value(SEASONS, key, "days")), 0)
	return result


## The first day of the game with this date; 0 if there is no such season.
static func day_of(season: String, season_day: int) -> int:
	var before := 0
	for key: String in MadeLists.records(SEASONS):
		if key == season:
			return before + season_day
		before += int(MadeLists.value(SEASONS, key, "days"))
	return 0


static func part(hour: float) -> String:
	var found := ""
	var last := ""
	for key: String in MadeLists.records(PARTS):
		var from := float(MadeLists.value(PARTS, key, "from"))
		if from <= hour + 0.0001 and (found == "" or from >= float(MadeLists.value(PARTS, found, "from"))):
			found = key
		if last == "" or from >= float(MadeLists.value(PARTS, last, "from")):
			last = key
	return found if found else last


static func text(day: int, hour: float, key := "clock") -> String:
	var now := about(day, hour)
	return MadeLists.title(TEXTS, key).format({
		"weekday": MadeLists.title(WEEKDAYS, now["weekday"]), "long": MadeLists.value(WEEKDAYS, now["weekday"], "long"), "time": DayStop.time_text(hour), "day": day,
		"season": MadeLists.title(SEASONS, now["season"]), "season_day": now["season_day"], "year": now["year"], "part": MadeLists.title(PARTS, now["part"]),
		"date": ", ".join(now["dates"].map(func(each: String) -> String: return MadeLists.title(DATES, each))),
	})
