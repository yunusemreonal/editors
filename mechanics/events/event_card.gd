@tool
class_name EventCard
extends PanelContainer
## The window of an event: title, picture, text and one button per choice.
## The game and the preview in the Events screen both show this.

signal chosen(index: int)
signal finished

const Values = preload("res://mechanics/events/event_values.gd")

var _column: VBoxContainer
var _left: Label


func _init() -> void:
	theme_type_variation = &"WindowPanel"


## The {words} in the texts of an event.
static func words_in(event: EventDef) -> PackedStringArray:
	var texts := PackedStringArray([event.name, event.text])
	for choice in event.choices:
		if choice:
			texts.append_array([choice.text, choice.hint, choice.result])
			for outcome in choice.outcomes:
				if outcome:
					texts.append(outcome.result)
	var result := PackedStringArray()
	for piece in "\n".join(texts).split("{", false):
		if piece.contains("}"):
			result.append(piece.get_slice("}", 0))
	return result


## names: words in {braces} inside the text -> what is shown.
## problems: choice index -> why it cannot be picked; "" if it should not be shown at all.
func show_event(event: EventDef, names := {}, problems := {}) -> void:
	_start(event, event.text.format(names), names)
	for text in event.shown_fields():
		var line := Label.new()
		line.text = text
		line.modulate.a = 0.75
		_column.add_child(line)
	if event.choices.is_empty():
		_button(EventLists.text("ok"), "", "").pressed.connect(func() -> void: finished.emit())
	var free := 0
	for i in event.choices.size():
		var choice := event.choices[i]
		if choice == null or problems.get(i, "-") == "":
			continue
		var button := _button(choice.text.format(names), Values.choice_text(choice).format(names), problems.get(i, ""))
		button.name = "Choice%d" % (i + 1)
		if choice.icon:
			button.icon = choice.icon
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 16)
		button.pressed.connect(func() -> void: chosen.emit(i))
		free += 0 if problems.has(i) else 1
	# The player must never be stuck: if nothing can be picked, the event can still be closed.
	if not event.choices.is_empty() and free == 0:
		_button(EventLists.text("nothing"), "", "").pressed.connect(func() -> void: finished.emit())


## What happened after the choice.
func show_result(event: EventDef, text: String, names := {}) -> void:
	_start(event, text.format(names), names)
	_button(EventLists.text("continue"), "", "").pressed.connect(func() -> void: finished.emit())


## Under an event that does not wait forever; 0: nothing.
func show_days_left(days: int) -> void:
	_left.visible = days > 0
	_left.text = EventLists.text("days_left").format({"days": days})


func _start(event: EventDef, text: String, names: Dictionary) -> void:
	custom_minimum_size.x = event.look_value("width")
	size.x = custom_minimum_size.x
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
	heading.text = event.name.format(names)
	heading.theme_type_variation = &"Title"
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar.add_child(heading)
	var at: String = event.look_value("picture_at")
	var middle := BoxContainer.new()
	middle.vertical = at == "above"
	middle.add_theme_constant_override("separation", 8)
	_column.add_child(middle)
	var words := Label.new()
	words.text = text
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(words)
	if event.shown_picture() and at != "none":
		var side: float = event.look_value("picture")
		var shown := TextureRect.new()
		shown.texture = event.shown_picture()
		shown.custom_minimum_size = Vector2(side, side)
		shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shown.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		middle.add_child(shown)
		if at != "right":
			middle.move_child(shown, 0)
	_left = Label.new()
	_left.modulate.a = 0.75
	_left.hide()
	_column.add_child(_left)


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
