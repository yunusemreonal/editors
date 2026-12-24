@tool
## Running calendar: date, pause and three speed buttons. The space key pauses / resumes.
## In code: catch the day_passed signal with Write code (comes every day), $Time.pause(), $Time.set_speed(2)
extends HBoxContainer

signal day_passed(day: int, month: int, year: int)
signal speed_changed(speed: int)

const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
## How many seconds a day takes at each speed (speed 1, 2, 3).
const DAY_LENGTHS := [1.0, 0.4, 0.12]

@export var day := 1:
	set(new_value):
		day = new_value
		_refresh()
@export var month := 1:
	set(new_value):
		month = clampi(new_value, 1, 12)
		_refresh()
@export var year := 1200:
	set(new_value):
		year = new_value
		_refresh()
## Speed when the game starts: 0 paused, 1-3 running.
@export_range(0, 3) var start_speed := 0
## Should the space key pause and resume?
@export var space_pauses := true

var speed := 0
var _last_speed := 1
var _elapsed := 0.0


func _ready() -> void:
	_refresh()
	if Engine.is_editor_hint():
		return
	var group := ButtonGroup.new()
	for i in 4:
		var button := _button(i)
		if button == null:
			continue
		button.toggle_mode = true
		button.button_group = group
		if not button.pressed.is_connected(set_speed):
			button.pressed.connect(set_speed.bind(i))
	set_speed(start_speed)
	_refresh()


func _button(index: int) -> Button:
	return get_node_or_null("Pause" if index == 0 else "Speed%d" % index) as Button


func set_speed(new_value: int) -> void:
	speed = clampi(new_value, 0, 3)
	if speed > 0:
		_last_speed = speed
	var button := _button(speed)
	if button:
		button.set_pressed_no_signal(true)
	speed_changed.emit(speed)


func pause() -> void:
	set_speed(0)


func resume() -> void:
	set_speed(_last_speed)


func is_paused() -> bool:
	return speed == 0


func date_text() -> String:
	return "%d %s %d" % [day, MONTHS[month - 1], year]


## Moves the calendar one day forward.
func next_day() -> void:
	var new_day := day + 1
	var new_month := month
	var new_year := year
	if new_day > MONTH_DAYS[new_month - 1]:
		new_day = 1
		new_month += 1
		if new_month > 12:
			new_month = 1
			new_year += 1
	day = new_day
	month = new_month
	year = new_year
	day_passed.emit(day, month, year)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or speed == 0:
		return
	_elapsed += delta
	while _elapsed >= DAY_LENGTHS[speed - 1]:
		_elapsed -= DAY_LENGTHS[speed - 1]
		next_day()


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not space_pauses:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		if speed == 0:
			resume()
		else:
			pause()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if not is_node_ready():
		return
	var date_label := get_node_or_null("Date") as Label
	if date_label:
		date_label.text = date_text()
