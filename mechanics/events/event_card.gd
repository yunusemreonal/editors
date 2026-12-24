@tool
class_name EventCard
extends PanelContainer
## The window of an event: title, picture, text and one button per choice.
## The game and the preview in the Events screen both show this.

signal chosen(index: int)
signal finished

const Values = preload("res://mechanics/events/event_values.gd")

var _column: VBoxContainer


func _init() -> void:
	theme_type_variation = &"WindowPanel"
	custom_minimum_size.x = 260


## names: words in {braces} inside the text -> what is shown. problems: choice index -> why it cannot be picked.
func show_event(event: EventDef, names := {}, problems := {}) -> void:
	_start(event.name.format(names), event.picture, event.text.format(names))
	if event.choices.is_empty():
		_button("OK", "", "").pressed.connect(func() -> void: finished.emit())
	for i in event.choices.size():
		var choice := event.choices[i]
		if choice == null:
			continue
		var button := _button(choice.text.format(names), Values.choice_text(choice), problems.get(i, ""))
		button.name = "Choice%d" % (i + 1)
		button.pressed.connect(func() -> void: chosen.emit(i))
	# The player must never be stuck: if nothing can be picked, the event can still be closed.
	if not event.choices.is_empty() and problems.size() >= event.choices.size():
		_button("There is nothing we can do", "", "").pressed.connect(func() -> void: finished.emit())


## What happened after the choice.
func show_result(event: EventDef, choice: EventChoice, names := {}) -> void:
	_start(event.name.format(names), event.picture, choice.result.format(names))
	_button("Continue", "", "").pressed.connect(func() -> void: finished.emit())


func _start(title: String, picture: Texture2D, text: String) -> void:
	if _column:
		remove_child(_column)
		_column.queue_free()
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 5)
	add_child(_column)
	var bar := PanelContainer.new()
	bar.theme_type_variation = &"TitleBar"
	_column.add_child(bar)
	var heading := Label.new()
	heading.text = title
	heading.theme_type_variation = &"Title"
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar.add_child(heading)
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 8)
	_column.add_child(middle)
	if picture:
		var shown := TextureRect.new()
		shown.texture = picture
		shown.custom_minimum_size = Vector2(56, 56)
		shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shown.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		middle.add_child(shown)
	var words := Label.new()
	words.text = text
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.custom_minimum_size.x = 180
	middle.add_child(words)


func _button(text: String, effects: String, problem: String) -> Button:
	var button := Button.new()
	button.text = text + ("\n" + effects if effects else "")
	button.disabled = problem != ""
	button.tooltip_text = problem
	if problem:
		button.text += "  (%s)" % problem
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 20
	_column.add_child(button)
	return button
