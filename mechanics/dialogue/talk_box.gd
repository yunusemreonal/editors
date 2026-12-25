@tool
class_name TalkBox
extends Control
## The conversation window: picture, name, words appearing letter by letter, answers.
## The look is in talk_box.tscn; nodes can be moved and restyled as long as their names stay.
## Click, Space, Enter or E: go on. Arrows or 1-9: choose an answer.

signal finished
## A line came on the screen (null: only answers).
signal line_shown(line: TalkLine)
signal chosen(answer: TalkAnswer)

## Letters appearing in a second. 0: all at once.
@export_range(0, 200, 1) var letters_per_second := 45.0
## The words stop this long after a full stop; half of it after a comma.
@export_range(0.0, 1.0, 0.01) var pause_at_stops := 0.22
## The voice is heard once in this many letters.
@export_range(1, 10, 1) var voice_every := 3

## Off in the editor's preview: keys belong to the editor there.
var take_keys := true
var runner: TalkRunner

var _shown := 0.0
var _wait := 0.0
var _age := 0.0
var _voice: AudioStreamPlayer

@onready var _face: TextureRect = %Face
@onready var _frame: Control = %FaceFrame
@onready var _speaker: Label = %Speaker
@onready var _words: RichTextLabel = %Words
@onready var _answers: VBoxContainer = %Answers
@onready var _more: Control = %More


func _ready() -> void:
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	if AudioServer.get_bus_index("Sound") >= 0:
		_voice.bus = "Sound"


func play(new_runner: TalkRunner) -> void:
	runner = new_runner
	_show()


func is_typing() -> bool:
	return _words.visible_characters >= 0 and _words.visible_characters < _words.get_total_character_count()


## Shows the rest of the words at once; if they are all there, goes on.
func go_on() -> void:
	if runner == null or runner.done:
		return
	if is_typing():
		_finish_line()
	elif not runner.awaits_answer():
		runner.advance()
		_show()


func choose(answer: TalkAnswer) -> void:
	runner.choose(answer)
	_show()
	chosen.emit(answer)


func _show() -> void:
	for child in _answers.get_children():
		_answers.remove_child(child)
		child.queue_free()
	_more.hide()
	if runner.done:
		hide()
		finished.emit()
		return
	show()
	var line := runner.line
	var who := CharacterDef.read(line.who) if line else null
	var face := who.face(line.mood) if who else null
	_face.texture = face
	_frame.visible = face != null
	_speaker.text = TalkRunner.fill(who.name, runner.read) if who else ""
	_speaker.visible = who != null
	if who:
		_speaker.add_theme_color_override("font_color", who.color)
	_words.text = TalkRunner.fill(line.text, runner.read) if line else ""
	_words.visible = line != null
	_voice.stream = who.voice if who else null
	_shown = 0.0
	_wait = 0.0
	line_shown.emit(line)
	if letters_per_second <= 0.0 or line == null or line.text == "":
		_finish_line()
	else:
		_words.visible_characters = 0


func _finish_line() -> void:
	_words.visible_characters = -1
	var number := 0
	for answer in runner.answers():
		number += 1
		var button := Button.new()
		button.text = "%d.  %s" % [number, TalkRunner.fill(answer.text, runner.read)]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.disabled = not runner.is_open(answer)
		button.pressed.connect(choose.bind(answer))
		# The chosen one is lit, with the mouse and with the arrow keys.
		button.focus_entered.connect(func() -> void: button.theme_type_variation = &"AccentButton")
		button.focus_exited.connect(func() -> void: button.theme_type_variation = &"")
		button.mouse_entered.connect(func() -> void:
			if take_keys and not button.disabled:
				button.grab_focus())
		_answers.add_child(button)
	_more.visible = number == 0
	if take_keys:
		for button: Button in _answers.get_children():
			if not button.disabled:
				button.grab_focus()
				break


func _process(delta: float) -> void:
	if runner == null or runner.done:
		return
	_age += delta
	if _more.visible:
		_more.modulate.a = 0.55 + 0.45 * sin(_age * 5.0)
	if not is_typing():
		return
	if _wait > 0.0:
		_wait -= delta
		return
	var before := int(_shown)
	_shown += delta * letters_per_second
	var plain := _words.get_parsed_text()
	for at in range(before, mini(int(_shown), plain.length())):
		if voice_every > 0 and at % voice_every == 0 and plain[at] != " " and _voice.stream:
			var who := CharacterDef.read(runner.line.who)
			_voice.pitch_scale = (who.voice_pitch if who else 1.0) * randf_range(0.94, 1.06)
			_voice.play()
		var next := plain[at + 1] if at + 1 < plain.length() else ""
		if next == " " and plain[at] in ".!?…,;:":
			_shown = at + 1
			_wait = pause_at_stops * (0.5 if plain[at] in ",;:" else 1.0)
			break
	if int(_shown) >= plain.length():
		_finish_line()
	else:
		_words.visible_characters = int(_shown)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		go_on()


func _unhandled_key_input(event: InputEvent) -> void:
	# The key that started the conversation should not also skip its first line.
	if not take_keys or runner == null or runner.done or not event.is_pressed() or event.is_echo() or _age < 0.1:
		return
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
		get_viewport().set_input_as_handled()
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused and _answers.is_ancestor_of(focused):
			focused.pressed.emit()
		else:
			go_on()
	elif key >= KEY_1 and key <= KEY_9 and key - KEY_1 < _answers.get_child_count():
		get_viewport().set_input_as_handled()
		var button: Button = _answers.get_child(key - KEY_1)
		if not button.disabled:
			button.pressed.emit()
