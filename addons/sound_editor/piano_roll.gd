@tool
extends Control
## The notes of one track: time to the right, higher notes above. The other tracks are faint.
## Click and drag: a new note. Drag a note: move it; its right end: longer or shorter. Right click: remove.

signal begins
signal edited
signal heard(note: int)

const Tune = preload("tune.gd")
const LOW := 36
const HIGH := 95
const NOTE := Color("#8fc1e8")

var tune := {}
var track := 0
var ear: AudioStreamPlayer
## The sound made of this tune, for the line that runs along.
var made: AudioStream
var unit := 1.0
var cell := Vector2(15, 13)
var _held: Array = []
var _mode := ""
var _grip := 0
var _length := 2


func _ready() -> void:
	unit = EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	cell *= unit
	var scroll := get_parent() as ScrollContainer
	if scroll:
		scroll.get_h_scroll_bar().value_changed.connect(func(_value: float) -> void: queue_redraw())


func names_width() -> float:
	return 36.0 * unit


func show_tune(what: Dictionary, which: int) -> void:
	tune = what
	track = which
	custom_minimum_size = Vector2(names_width() + tune["steps"] * cell.x, (HIGH - LOW + 1) * cell.y)
	queue_redraw()


func place_of(step: float, note: int) -> Vector2:
	return Vector2(names_width() + step * cell.x, (HIGH - note) * cell.y)


func step_at(at: Vector2) -> int:
	return clampi(floori((at.x - names_width()) / cell.x), 0, tune["steps"] - 1)


func note_at(at: Vector2) -> int:
	return clampi(HIGH - floori(at.y / cell.y), LOW, HIGH)


func notes() -> Array:
	return tune["tracks"][track]["notes"] if tune and track < tune["tracks"].size() else []


func _process(_delta: float) -> void:
	if ear and ear.playing and made and ear.stream == made and is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if tune.is_empty():
		return
	var scale := Tune.scale_notes(tune["scale"])
	var font := get_theme_default_font()
	var text := roundi(10 * unit)
	for note in range(LOW, HIGH + 1):
		var degree := posmod(note - int(tune["root"]), 12)
		var at := place_of(0, note)
		draw_rect(Rect2(at, Vector2(tune["steps"] * cell.x, cell.y - 1)), Color(1, 1, 1, 0.13 if degree == 0 else 0.07 if degree in scale else 0.02))
	for step in range(0, tune["steps"] + 1, 4):
		draw_line(place_of(step, HIGH), place_of(step, LOW - 1), Color(1, 1, 1, 0.35 if step % 16 == 0 else 0.1))
	for at in tune["tracks"].size():
		if at != track and not tune["tracks"][at].get("off", false):
			for note: Array in tune["tracks"][at]["notes"]:
				_draw_note(note, Color(1, 1, 1, 0.16))
	for note in notes():
		_draw_note(note, NOTE)
	if ear and ear.playing and made and ear.stream == made:
		var x := place_of(fposmod(ear.get_playback_position(), maxf(made.get_length(), 0.01)) * tune["tempo"] / 15.0, HIGH).x
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color.WHITE)
	var scroll := get_parent() as ScrollContainer
	var left := float(scroll.scroll_horizontal) if scroll else 0.0
	draw_rect(Rect2(left, 0, names_width() - 2, size.y), Color("#23272e"))
	for note in range(LOW, HIGH + 1):
		if posmod(note - int(tune["root"]), 12) in scale:
			draw_string(font, Vector2(left + 4, place_of(0, note).y + cell.y - 3), Tune.name_of(note), HORIZONTAL_ALIGNMENT_LEFT, -1, text, Color(1, 1, 1, 0.85 if posmod(note - int(tune["root"]), 12) == 0 else 0.5))


func _draw_note(note: Array, color: Color) -> void:
	if note[1] >= LOW and note[1] <= HIGH and note[0] < tune["steps"]:
		draw_rect(Rect2(place_of(note[0], note[1]) + Vector2(1, 1), Vector2(note[2] * cell.x - 2, cell.y - 3)), color)


## The note under the mouse; empty if there is none.
func _hit(at: Vector2) -> Array:
	for note in notes():
		if Rect2(place_of(note[0], note[1]), Vector2(note[2] * cell.x, cell.y)).has_point(at):
			return note
	return []


func _gui_input(event: InputEvent) -> void:
	if tune.is_empty() or tune["tracks"].is_empty():
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.position.x >= names_width():
			_press(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			begins.emit()
			_mode = "rub"
			_rub(event.position)
		elif not event.pressed and _mode and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_mode = ""
			_held = []
			edited.emit()
	elif event is InputEventMouseMotion and _mode:
		_drag(event.position)


func _press(at: Vector2) -> void:
	begins.emit()
	_held = _hit(at)
	if _held:
		_mode = "long" if at.x > place_of(_held[0] + _held[2], 0).x - 5.0 * unit else "move"
		_grip = step_at(at) - int(_held[0])
	else:
		_held = [step_at(at), note_at(at), mini(_length, tune["steps"] - step_at(at))]
		notes().append(_held)
		_mode = "long"
	heard.emit(_held[1])
	queue_redraw()


func _drag(at: Vector2) -> void:
	match _mode:
		"rub":
			_rub(at)
		"long":
			_held[2] = clampi(roundi((at.x - place_of(_held[0], 0).x) / cell.x), 1, tune["steps"] - _held[0])
			_length = _held[2]
		"move":
			_held[0] = clampi(step_at(at) - _grip, 0, tune["steps"] - _held[2])
			if note_at(at) != _held[1]:
				_held[1] = note_at(at)
				heard.emit(_held[1])
	queue_redraw()


func _rub(at: Vector2) -> void:
	var note := _hit(at)
	if note:
		notes().erase(note)
		queue_redraw()


func _get_tooltip(at: Vector2) -> String:
	return Tune.name_of(note_at(at))
