@tool
extends HFlowContainer
## Chooses a day of the game: by its number, or the next one with this weekday, season or special date.

signal picked

const DayLook = preload("day_look.gd")

var look: DayLook
var _number: SpinBox
var _words: Label
var _lists := {}


func _init(new_look: DayLook, unit: float) -> void:
	look = new_look
	var title := Label.new()
	title.text = "Day"
	add_child(title)
	_number = SpinBox.new()
	_number.min_value = 1
	_number.max_value = 100000
	_number.tooltip_text = "Day of the game"
	_number.value_changed.connect(func(to: float) -> void: _go(int(to)))
	add_child(_number)
	for kind: String in ["weekday", "season", "dates"]:
		var pick := OptionButton.new()
		pick.tooltip_text = {"weekday": "Day of the week", "season": "Season", "dates": "Special date"}[kind]
		pick.item_selected.connect(func(at: int) -> void: _look_for(kind, str(pick.get_item_metadata(at))))
		_lists[kind] = pick
		add_child(pick)
	_words = Label.new()
	_words.modulate.a = 0.65
	add_child(_words)


func refresh() -> void:
	var now := look.today()
	_number.set_value_no_signal(look.day)
	for kind: String in _lists:
		var pick: OptionButton = _lists[kind]
		var list: Dictionary = {"weekday": CalendarLists.WEEKDAYS, "season": CalendarLists.SEASONS, "dates": CalendarLists.DATES}[kind]
		pick.clear()
		if kind == "dates":
			pick.add_item("no special date")
			pick.set_item_metadata(0, "")
		for key: String in MadeLists.records(list):
			pick.add_item(MadeLists.title(list, key))
			pick.set_item_metadata(-1, key)
			if key == now[kind] if kind != "dates" else key in now["dates"]:
				pick.select(pick.item_count - 1)
		pick.visible = pick.item_count > (1 if kind == "dates" else 0)
	_words.text = "Day %d of %s, year %d" % [now["season_day"], MadeLists.title(CalendarLists.SEASONS, now["season"]), now["year"]] if now["season"] else ""


func _go(day: int) -> void:
	look.day = day
	refresh()
	picked.emit()


## The nearest day that is so, keeping the other choices if there is one.
func _look_for(kind: String, key: String) -> void:
	var before := look.today()
	var length := maxi(CalendarLists.year_length(), MadeLists.records(CalendarLists.WEEKDAYS).size())
	for strict: bool in [true, false]:
		for i in length * (7 if strict else 1):
			var day := posmod(look.day - 1 + i, length * 7) + 1
			var now := CalendarLists.about(day)
			var right: bool = (now["dates"].is_empty() if key == "" else key in now["dates"]) if kind == "dates" else now[kind] == key
			if right and (not strict or (kind == "weekday" or kind == "dates" or now["weekday"] == before["weekday"]) and (kind != "weekday" or now["season"] == before["season"])):
				_go(day)
				return
	refresh()
