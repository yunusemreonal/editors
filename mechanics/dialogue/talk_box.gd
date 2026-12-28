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
var _sound: AudioStreamPlayer
var _look := ""
## How much faster or slower than letters_per_second: the look, the mood, and the marks in the words.
var _speed := 1.0
var _marked := 1.0
## Letter -> [["pause", 0.5], ["speed", 2.0]]
var _marks := {}
var _shake := 0.0
## Where the picture is when it stands still.
var _still := Vector2.INF
var _left := 0.0
var _clock: Label
## How the window is in its scene.
var _usual := {}

@onready var _face: TextureRect = %Face
@onready var _frame: Control = %FaceFrame
@onready var _speaker: Label = %Speaker
@onready var _words: RichTextLabel = %Words
@onready var _answers: VBoxContainer = %Answers
@onready var _more: Control = %More


func _ready() -> void:
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	_sound = AudioStreamPlayer.new()
	add_child(_sound)
	if AudioServer.get_bus_index("Sound") >= 0:
		_voice.bus = "Sound"
		_sound.bus = "Sound"
	_clock = Label.new()
	_clock.theme_type_variation = &"Accent"
	_clock.size_flags_horizontal = Control.SIZE_SHRINK_END
	_clock.hide()
	_answers.add_sibling(_clock)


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
	_clear_answers()
	_more.hide()
	_clock.hide()
	_left = 0.0
	if runner.done:
		hide()
		finished.emit()
		return
	show()
	var line := runner.line
	var who := CharacterDef.read(line.who) if line else null
	_wear(runner.look())
	var face := who.face(line.mood) if who and MadeLists.value(TalkLists.LOOKS, _look, "face") != "none" else null
	_face.texture = face
	_frame.visible = face != null
	_speaker.text = TalkRunner.fill(tr(who.name), runner.read) if who else ""
	_speaker.visible = who != null and MadeLists.value(TalkLists.LOOKS, _look, "named")
	if who:
		_speaker.add_theme_color_override("font_color", who.color)
	_words.text = _take_marks(TalkRunner.fill(tr(line.text), runner.read)) if line else ""
	_words.visible = line != null
	_voice.stream = null
	if line and line.recording:
		_voice.pitch_scale = 1.0
		_voice.stream = line.recording
		_voice.play()
	elif who and MadeLists.value(TalkLists.LOOKS, _look, "voice"):
		_voice.stream = who.voice
	_sound.stream = line.sound if line else null
	if _sound.stream:
		_sound.play()
	var mood := line.mood if line else ""
	_speed = float(MadeLists.value(TalkLists.LOOKS, _look, "speed")) * float(MadeLists.value(CharacterLists.MOODS, mood, "speed")) / 10000.0
	_marked = 1.0
	_shake = float(MadeLists.value(CharacterLists.MOODS, mood, "shake")) if face else 0.0
	if _still != Vector2.INF:
		_face.position = _still
		_still = Vector2.INF
	_shown = 0.0
	_wait = 0.0
	line_shown.emit(line)
	if letters_per_second * _speed <= 0.0 or line == null or line.text == "":
		_finish_line()
	else:
		_words.visible_characters = 0


## Puts on a look of TalkLists.LOOKS. What it does not say stays as it is in the scene of the window.
func _wear(key: String) -> void:
	if key == _look:
		return
	_look = key
	var window := get_node_or_null("Window") as Control
	if window == null:
		return
	if _usual.is_empty():
		_usual = {"size": window.custom_minimum_size, "frame": window.theme_type_variation, "face": _face.custom_minimum_size, "at": _frame.get_index(), "tint": window.modulate,
			"top": window.anchor_top, "bottom": window.anchor_bottom, "grow": window.grow_vertical, "from": window.offset_top, "to": window.offset_bottom, "left": window.offset_left, "right": window.offset_right}
	var size_now: Vector2 = _usual["size"]
	var wide := float(MadeLists.value(TalkLists.LOOKS, key, "width"))
	window.custom_minimum_size = Vector2(wide if wide > 0.0 else size_now.x, size_now.y)
	window.offset_left = -wide / 2.0 if wide > 0.0 and window.anchor_left == 0.5 else _usual["left"]
	window.offset_right = wide / 2.0 if wide > 0.0 and window.anchor_left == 0.5 else _usual["right"]
	var edge := absf(_usual["to"]) if absf(_usual["to"]) < 200.0 else 20.0
	match MadeLists.value(TalkLists.LOOKS, key, "place"):
		"bottom":
			_stand(window, 1.0, Control.GROW_DIRECTION_BEGIN, -edge - size_now.y, -edge)
		"top":
			_stand(window, 0.0, Control.GROW_DIRECTION_END, edge, edge + size_now.y)
		"middle":
			_stand(window, 0.5, Control.GROW_DIRECTION_BOTH, -size_now.y / 2.0, size_now.y / 2.0)
		_:
			window.anchor_top = _usual["top"]
			window.anchor_bottom = _usual["bottom"]
			window.grow_vertical = _usual["grow"]
			window.offset_top = _usual["from"]
			window.offset_bottom = _usual["to"]
	var side := float(MadeLists.value(TalkLists.LOOKS, key, "face_size"))
	_face.custom_minimum_size = Vector2(side, side) if side > 0.0 else _usual["face"]
	_frame.get_parent().move_child(_frame, -1 if MadeLists.value(TalkLists.LOOKS, key, "face") == "right" else _usual["at"])
	var frame: String = MadeLists.value(TalkLists.LOOKS, key, "frame")
	window.theme_type_variation = &"" if frame == "none" else StringName(frame) if frame else _usual["frame"]
	if frame == "none":
		window.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		window.remove_theme_stylebox_override("panel")
	var tint: Color = MadeLists.value(TalkLists.LOOKS, key, "color")
	window.modulate = _usual["tint"] * tint


static func _stand(window: Control, anchor: float, grow: Control.GrowDirection, from: float, to: float) -> void:
	window.anchor_top = anchor
	window.anchor_bottom = anchor
	window.grow_vertical = grow
	window.offset_top = from
	window.offset_bottom = to


## Takes [pause=0.5] and [speed=2] out of the words and remembers at which letter they were.
func _take_marks(text: String) -> String:
	_marks.clear()
	var result := ""
	var letters := 0
	var at := 0
	while at < text.length():
		var end := text.find("]", at) if text[at] == "[" else -1
		if end < 0:
			result += text[at]
			letters += 1
			at += 1
			continue
		var mark := text.substr(at + 1, end - at - 1)
		if mark.begins_with("pause=") or mark.begins_with("speed="):
			_marks.get_or_add(letters, []).append([mark.left(5), mark.substr(6).to_float()])
		else:
			result += text.substr(at, end - at + 1)
			letters += 1 if mark in ["lb", "rb"] else 0
		at = end + 1
	return result


func _finish_line() -> void:
	_words.visible_characters = -1
	_clear_answers()
	var number := 0
	for answer in runner.answers():
		number += 1
		var button := Button.new()
		button.text = _answer_text(number, answer)
		if answer.tone:
			button.icon = _tone_mark(answer.tone)
			button.add_theme_constant_override("icon_max_width", 22)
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
	if number and runner.block.seconds > 0.0:
		_left = runner.block.seconds
		_clock.show()
	if take_keys:
		for button: Button in _answers.get_children():
			if not button.disabled:
				button.grab_focus()
				break


func _clear_answers() -> void:
	for child in _answers.get_children():
		_answers.remove_child(child)
		child.queue_free()


## The picture of a kind of answer, or a square of its color: colored words would be hard to read on some buttons.
func _tone_mark(tone: String) -> Texture2D:
	var picture := MadeLists.picture(TalkLists.TONES, tone)
	if picture:
		return picture
	var square := Image.create_empty(14, 14, false, Image.FORMAT_RGBA8)
	square.fill(MadeLists.value(TalkLists.TONES, tone, "color"))
	return ImageTexture.create_from_image(square)


func _answer_text(number: int, answer: TalkAnswer) -> String:
	var words := TalkRunner.fill(tr(answer.text), runner.read)
	if answer.tone:
		words = str(MadeLists.value(TalkLists.TONES, answer.tone, "before")) + words
	if not runner.is_open(answer):
		var closed := ValueCheck.closed(answer.checks, runner.read)
		words = str(MadeLists.value(TalkLists.LOCKS, answer.locked, "text")).format({"answer": words, "why": ValueList.checks_text(closed, ValueList.list())})
	return MadeLists.title(TalkLists.TEXTS, "answer").format({"number": number, "answer": words})


func _process(delta: float) -> void:
	if runner == null or runner.done:
		return
	_age += delta
	if _shake > 0.0:
		if _still == Vector2.INF:
			_still = _face.position
		_face.position = _still + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	if _left > 0.0:
		_left -= delta
		_clock.text = MadeLists.title(TalkLists.TEXTS, "time").format({"seconds": ceili(maxf(_left, 0.0))})
		if _left <= 0.0:
			runner.time_up()
			_show()
			return
	if _more.visible:
		_more.modulate.a = 0.55 + 0.45 * sin(_age * 5.0)
	if not is_typing():
		return
	if _wait > 0.0:
		_wait -= delta
		return
	var before := int(_shown)
	_shown += delta * letters_per_second * _speed * _marked
	var plain := _words.get_parsed_text()
	for at in range(before, mini(int(_shown), plain.length())):
		if _marks.has(at):
			for mark: Array in _marks[at]:
				if mark[0] == "speed":
					_marked = maxf(mark[1], 0.01)
				else:
					_wait = mark[1]
			_marks.erase(at)
			_shown = at
			break
		if voice_every > 0 and at % voice_every == 0 and plain[at] != " " and _voice.stream and runner.line.recording == null:
			var who := CharacterDef.read(runner.line.who)
			_voice.pitch_scale = (who.voice_pitch if who else 1.0) * randf_range(0.94, 1.06) * float(MadeLists.value(CharacterLists.MOODS, runner.line.mood, "pitch")) / 100.0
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
