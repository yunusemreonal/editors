@tool
extends Control
## A picture of a sound. Click plays it; with "cuts" two handles choose a piece of it.

signal chosen(from: float, to: float)
signal clicked

const Samples = preload("samples.gd")
const WAVE := Color("#8fc1e8")
const HANDLE := Color("#f2d27a")

var ear: AudioStreamPlayer
var cuts := false
var from := 0.0
var to := 0.0
var length := 0.0
var _stream: AudioStream
var _samples := PackedVector2Array()
var _peaks := PackedFloat32Array()
var _held := 0


func _ready() -> void:
	custom_minimum_size.y = 70 * (EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	resized.connect(_measure)


func show_stream(stream: AudioStream, samples := PackedVector2Array()) -> void:
	_stream = stream
	_samples = samples if samples else Samples.of(stream) if stream else PackedVector2Array()
	length = _samples.size() / float(Samples.rate())
	_measure()


func _measure() -> void:
	_peaks = Samples.peaks(_samples, maxi(int(size.x / 2.0), 1)) if _samples else PackedFloat32Array()
	queue_redraw()


func _process(_delta: float) -> void:
	if ear and ear.playing and ear.stream == _stream and is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.25))
	var middle := size.y / 2.0
	draw_line(Vector2(0, middle), Vector2(size.x, middle), Color(1, 1, 1, 0.12))
	for at in _peaks.size():
		var x := at * 2.0 + 0.5
		var time := x / size.x * length
		var inside := not cuts or time >= from and time <= to
		var high := maxf(_peaks[at] * (middle - 3.0), 0.5)
		draw_line(Vector2(x, middle - high), Vector2(x, middle + high), WAVE if inside else Color(WAVE, 0.25), 1.0)
	if cuts and length > 0.0:
		for time in [from, to]:
			var x := clampf(time / length * size.x, 1.0, size.x - 1.0)
			draw_line(Vector2(x, 0), Vector2(x, size.y), HANDLE, 2.0)
			draw_rect(Rect2(x - 4, 0, 8, 10), HANDLE)
	if ear and ear.playing and ear.stream == _stream and length > 0.0:
		var x := fposmod(ear.get_playback_position(), length) / length * size.x
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color.WHITE)
	if size.y < 60.0 and length:
		return
	var font := get_theme_default_font()
	draw_string(font, Vector2(6, size.y - 6), "%.2f s" % length if length else "no sound", HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_default_font_size() - 2, Color(1, 1, 1, 0.6))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not cuts:
			if event.pressed:
				clicked.emit()
			return
		if event.pressed and length > 0.0:
			var time: float = event.position.x / size.x * length
			_held = 1 if absf(time - from) <= absf(time - to) else 2
			_move(time)
		elif _held:
			_held = 0
			chosen.emit(from, to)
	elif event is InputEventMouseMotion and _held:
		_move(event.position.x / size.x * length)


func _move(time: float) -> void:
	if _held == 1:
		from = clampf(time, 0.0, maxf(to - 0.01, 0.0))
	else:
		to = clampf(time, minf(from + 0.01, length), length)
	queue_redraw()
