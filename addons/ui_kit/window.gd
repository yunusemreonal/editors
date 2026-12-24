## Ready-made window. The × at the top right closes it; drag it by the title.
## In code: $Window.open() opens it, $Window.close() closes it.
extends PanelContainer

signal opened
signal closed

enum OpenEffect { NONE, GROW, FROM_ABOVE, FROM_BELOW, FROM_LEFT, FROM_RIGHT, FADE }

## Can it be dragged by the title?
@export var draggable := true
## How should it appear and disappear?
@export var open_effect := OpenEffect.GROW
@export_range(0.0, 1.0, 0.05) var duration := 0.18
## Pressing this key opens / closes it (I, B, Esc...). Leave it empty for none.
@export var hotkey: Key = KEY_NONE
## Start closed when the game begins?
@export var start_closed := false

var _dragging := false
var _tween: Tween
var _place := Vector2.ZERO


func _ready() -> void:
	var close_button := find_child("Close", true, false) as BaseButton
	if close_button:
		close_button.pressed.connect(close)
	var title_bar := find_child("TitleBar", true, false) as Control
	if title_bar:
		title_bar.gui_input.connect(_title_input)
	add_to_group("game_window")
	if start_closed:
		hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if hotkey != KEY_NONE and event is InputEventKey and event.pressed and not event.echo and event.keycode == hotkey:
		toggle()
		get_viewport().set_input_as_handled()


func open() -> void:
	if visible and not (_tween and _tween.is_running()):
		move_to_front()
		return
	show()
	move_to_front()
	_play(true)
	opened.emit()


func close() -> void:
	if not visible:
		return
	_play(false)
	closed.emit()


## Opening / closing motion.
func _play(opening: bool) -> void:
	if _tween and _tween.is_running():
		_tween.kill()
		position = _place
		scale = Vector2.ONE
		modulate.a = 1.0
	if open_effect == OpenEffect.NONE or duration <= 0.0:
		visible = opening
		return
	_place = position
	pivot_offset = size * 0.5
	var away := _place
	var small := Vector2.ONE
	match open_effect:
		OpenEffect.GROW:
			small = Vector2(0.85, 0.85)
		OpenEffect.FROM_ABOVE:
			away.y -= 40
		OpenEffect.FROM_BELOW:
			away.y += 40
		OpenEffect.FROM_LEFT:
			away.x -= 60
		OpenEffect.FROM_RIGHT:
			away.x += 60
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if opening else Tween.EASE_IN)
	if opening:
		position = away
		scale = small
		modulate.a = 0.0
		_tween.tween_property(self, "position", _place, duration)
		_tween.tween_property(self, "scale", Vector2.ONE, duration)
		_tween.tween_property(self, "modulate:a", 1.0, duration)
	else:
		_tween.tween_property(self, "position", away, duration)
		_tween.tween_property(self, "scale", small, duration)
		_tween.tween_property(self, "modulate:a", 0.0, duration)
		_tween.chain().tween_callback(func() -> void:
			hide()
			position = _place
			scale = Vector2.ONE
			modulate.a = 1.0)


## Closes it if open, opens it if closed.
func toggle() -> void:
	if visible:
		close()
	else:
		open()


func _title_input(event: InputEvent) -> void:
	if not draggable:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if _dragging:
			move_to_front()
	elif event is InputEventMouseMotion and _dragging:
		position += event.relative
		# Do not leave the screen.
		var area := get_viewport_rect().size
		position = position.clamp(Vector2.ZERO, (area - size).max(Vector2.ZERO))
