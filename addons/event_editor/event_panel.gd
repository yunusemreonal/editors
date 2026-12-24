@tool
extends PanelContainer
## The "Events" screen. Events on the left, the selected one in the middle, how it looks in the game on the right.
## Every event is one file in res://mechanics/events/list/; changes are saved right away.

const EventDef = preload("res://mechanics/events/defs/event_def.gd")
const EventChoice = preload("res://mechanics/events/defs/event_choice.gd")
const EventEffect = preload("res://mechanics/events/defs/event_effect.gd")
const EventCondition = preload("res://mechanics/events/defs/event_condition.gd")
const EventCard = preload("res://mechanics/events/event_card.gd")
const Values = preload("res://mechanics/events/event_values.gd")
const Icons = preload("res://addons/ui_kit/kit_icons.gd")
const LIST := "res://mechanics/events/list/"
const THEME := "res://ui/theme_game.tres"
const GAME := "res://scenes/game.tscn"
const TRY := "TRY_EVENT"
const When := EventDef.When
const WHEN_NAMES := ["By chance", "On a certain day", "After another event"]
const ACTIONS := ["add", "multiply by", "set to"]
const COMPARES := ["at least", "at most", "exactly"]

var def: Resource
var unit := 1.0

var _list: VBoxContainer
var _form: VBoxContainer
var _warning: Label
var _new_name: LineEdit
var _search := ""
var _stage: SubViewportContainer
var _screen: SubViewport
var _card: EventCard
var _confirm: ConfirmationDialog
var _icon_maker: Icons
var _values: Array[Dictionary] = []
var _effect_values: Array[Dictionary] = []
## Earlier states of the selected event, for Undo.
var _history: Array[Resource] = []
var _undo_button: Button


func _ready() -> void:
	unit = EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	_confirm = ConfirmationDialog.new()
	_confirm.ok_button_text = "Delete"
	add_child(_confirm)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, roundi(10 * unit))
	add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", roundi(14 * unit))
	margin.add_child(columns)
	columns.add_child(_left())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(scroll)
	_form = VBoxContainer.new()
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_form.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(_form)
	columns.add_child(_right())
	refresh()


func _left() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 170 * unit
	var add := HBoxContainer.new()
	column.add_child(add)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New event (e.g. Strike)"
	_new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	add.add_child(_new_name)
	_button(add, "Add", _create_typed)
	var search := LineEdit.new()
	search.placeholder_text = "Search..."
	search.clear_button_enabled = true
	search.text_changed.connect(func(text: String) -> void:
		_search = text.strip_edges().to_lower()
		_fill_list())
	column.add_child(search)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	return column


func _right() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 200 * unit
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 0.7
	_label(column, "In the game", "title")
	_label(column, "Press the choices to see what happens after them.", "dim")
	# A small screen of its own, so that the letters stay sharp at every size.
	_stage = SubViewportContainer.new()
	_stage.stretch = true
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_stage)
	_screen = SubViewport.new()
	_screen.transparent_bg = true
	_screen.size_2d_override_stretch = true
	_stage.add_child(_screen)
	_stage.resized.connect(_fit_preview)
	var again := HFlowContainer.new()
	column.add_child(again)
	_button(again, "Start again", _show_preview)
	_button(again, "▶ Try in the game", _try_in_game, "Starts the game; this event opens at once")
	return column


# --- Files --------------------------------------------------------------------


static func keys() -> PackedStringArray:
	var result := PackedStringArray()
	if DirAccess.dir_exists_absolute(LIST):
		for file in DirAccess.get_files_at(LIST):
			if file.get_extension() == "tres" and load(LIST + file) is EventDef:
				result.append(file.get_basename())
	return result


static func plain(text: String) -> String:
	var result := ""
	for letter in text.strip_edges().to_lower():
		result += letter if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") else "_"
	while result.contains("__"):
		result = result.replace("__", "_")
	return result.trim_prefix("_").trim_suffix("_")


func refresh() -> void:
	_values = Values.list(false)
	_effect_values = Values.list(true)
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	if def == null and not keys().is_empty():
		def = load(LIST + keys()[0] + ".tres")
	_fill_list()
	_build_form()
	_show_preview()


func select(key: String) -> void:
	def = load(LIST + key + ".tres")
	_history.clear()
	_fill_list()
	_build_form()
	_show_preview()


func _create_typed() -> void:
	var title := _new_name.text.strip_edges()
	if title:
		_new_name.text = ""
		create(title)


## New event with two empty choices; returns its key.
func create(title: String) -> String:
	var made := EventDef.new()
	made.name = title
	for text in ["Accept", "Refuse"]:
		var choice := EventChoice.new()
		choice.text = text
		made.choices.append(choice)
	return _add(made, title)


func _duplicate() -> void:
	var copy: Resource = def.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	copy.name = def.name + " copy"
	_add(copy, copy.name)


func _add(made: Resource, title: String) -> String:
	DirAccess.make_dir_recursive_absolute(LIST)
	var base := plain(title) if plain(title) else "event"
	var key := base
	var number := 2
	while FileAccess.file_exists(LIST + key + ".tres"):
		key = "%s_%d" % [base, number]
		number += 1
	ResourceSaver.save(made, LIST + key + ".tres")
	made.take_over_path(LIST + key + ".tres")
	_scan()
	select(key)
	return key


func _scan() -> void:
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()


## Call before a change; Undo comes back here. While typing, one step is kept per field.
func _remember() -> void:
	_history.append(def.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL))
	if _history.size() > 50:
		_history.pop_front()
	_undo_button.disabled = false


## Call after a change. rebuild: rows were added or removed.
func _changed(rebuild := false) -> void:
	_save_soon()
	_show_warnings()
	_show_preview()
	if rebuild:
		_build_form.call_deferred()


func _save_soon() -> void:
	var changed := def
	if changed.has_meta("saving"):
		return
	changed.set_meta("saving", true)
	await get_tree().create_timer(0.4).timeout
	changed.remove_meta("saving")
	ResourceSaver.save(changed, changed.resource_path)
	_fill_list()


func undo() -> void:
	if _history.is_empty():
		return
	var before: Resource = _history.pop_back()
	for property in def.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["usage"] & PROPERTY_USAGE_STORAGE:
			def.set(property["name"], before.get(property["name"]))
	_changed(true)


func _ask_delete() -> void:
	var key: String = def.id()
	var from := _leading_to(key)
	_confirm.dialog_text = "Delete \"%s\"?%s\n\nThe file goes to the recycle bin and can be restored from there." % [
		def.name, "\n\nThese events lead to it: " + ", ".join(from) if from else ""]
	for connection in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(connection["callable"])
	_confirm.confirmed.connect(func() -> void:
		var path := def.resource_path
		def = null
		OS.move_to_trash(ProjectSettings.globalize_path(path))
		_scan()
		refresh(), CONNECT_ONE_SHOT)
	_confirm.popup_centered(Vector2i(roundi(420 * unit), 0))


## Names of the events with a choice that leads to this one.
func _leading_to(key: String) -> PackedStringArray:
	var result := PackedStringArray()
	for other in keys():
		var event: Resource = load(LIST + other + ".tres")
		for choice: Resource in event.choices:
			if choice and choice.next_event == key and not result.has(event.name):
				result.append(event.name)
	return result


# --- List and warnings --------------------------------------------------------


func _fill_list() -> void:
	for child in _list.get_children():
		child.queue_free()
	for key in keys():
		var event: Resource = load(LIST + key + ".tres")
		if _search and not event.name.to_lower().contains(_search) and not event.text.to_lower().contains(_search):
			continue
		var bad := problems(event).size()
		var button := _button(_list, event.name + ("  ⚠" if bad else ""), select.bind(key), "\n".join(problems(event)))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = event.picture
		button.expand_icon = true
		button.clip_text = true
		for state in ["icon_pressed_color", "icon_hover_color", "icon_hover_pressed_color", "icon_focus_color"]:
			button.add_theme_color_override(state, Color.WHITE)
		button.custom_minimum_size.y = 34 * unit
		button.add_theme_constant_override("icon_max_width", roundi(26 * unit))
		button.toggle_mode = true
		button.button_pressed = def != null and def.resource_path == event.resource_path


## What is wrong with an event, in plain words.
func problems(event: Resource) -> PackedStringArray:
	var result := PackedStringArray()
	var known := _values.map(func(value: Dictionary) -> String: return value["key"])
	if event.text.strip_edges() == "":
		result.append("The text is empty.")
	if event.choices.is_empty():
		result.append("There are no choices; the player can only press OK.")
	if event.when == When.CHAIN and _leading_to(event.id()).is_empty():
		result.append("No event leads to it, so it never comes.")
	for condition: Resource in event.conditions:
		if condition and not known.has(condition.value):
			result.append("Condition on a value that does not exist: %s" % condition.value)
	var free: bool = event.choices.is_empty()
	for choice: Resource in event.choices:
		if choice == null:
			continue
		var costs := false
		for effect: Resource in choice.effects:
			if effect == null:
				continue
			costs = costs or (effect.action == EventEffect.Action.ADD and effect.amount < 0.0)
			if not known.has(effect.value):
				result.append("\"%s\" changes a value that does not exist: %s" % [choice.text, effect.value])
		free = free or not costs
		if choice.next_event and not ResourceLoader.exists(LIST + choice.next_event + ".tres"):
			result.append("\"%s\" leads to an event that does not exist: %s" % [choice.text, choice.next_event])
	if not free:
		result.append("Every choice costs something; a poor player cannot pick any of them.")
	return result


func _show_warnings() -> void:
	if _warning == null or def == null:
		return
	var found := problems(def)
	_warning.text = "⚠ " + "\n⚠ ".join(found) if found else ""
	_warning.visible = not found.is_empty()


# --- Form ---------------------------------------------------------------------


func _build_form() -> void:
	for child in _form.get_children():
		_form.remove_child(child)
		child.queue_free()
	_warning = null
	if def == null:
		_label(_form, "Add your first event on the left.")
		return
	var head := HBoxContainer.new()
	_form.add_child(head)
	var key_label := _label(head, "Key: %s" % def.id(), "dim")
	key_label.custom_minimum_size.x = 60 * unit
	key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_undo_button = _button(head, "Undo", undo)
	_undo_button.disabled = _history.is_empty()
	_button(head, "Duplicate", _duplicate)
	_button(head, "Delete", _ask_delete).modulate = Color(1, 0.6, 0.55)
	_warning = _label(_form, "")
	_warning.modulate = Color(1, 0.8, 0.4)
	_show_warnings()
	var top := HBoxContainer.new()
	_form.add_child(top)
	top.add_child(_picture_slot())
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	words.add_child(_line(def, "name", "Title"))
	words.add_child(_area(def, "text", "What happened? {country} and {money} are replaced in the game.", 74))
	_label(_form, "When it comes", "title")
	_build_when()
	_label(_form, "Only if", "title")
	for i in def.conditions.size():
		_condition_row(i)
	_button(_form, "+ Condition", func() -> void:
		_remember()
		def.conditions.append(EventCondition.new())
		_changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_label(_form, "Choices", "title")
	for i in def.choices.size():
		_choice_box(i)
	_button(_form, "+ Choice", func() -> void:
		_remember()
		def.choices.append(EventChoice.new())
		_changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _build_when() -> void:
	var line := HFlowContainer.new()
	_form.add_child(line)
	var when := _options(WHEN_NAMES, def.when, func(at: int) -> void:
		_remember()
		def.when = at
		_changed(true))
	line.add_child(when)
	match def.when:
		When.RANDOM:
			line.add_child(_number(def, "every_days", 1, 1000, 1, "about once in", "days"))
			line.add_child(_number(def, "first_day", 0, 1000, 1, "not before day", ""))
		When.ON_DAY:
			line.add_child(_number(def, "day", 1, 1000, 1, "day", ""))
	if def.when != When.CHAIN:
		var once := CheckBox.new()
		once.text = "Only once per game"
		once.button_pressed = def.once
		once.toggled.connect(func(on: bool) -> void:
			_remember()
			def.once = on
			_changed())
		line.add_child(once)
	else:
		var from := _leading_to(def.id())
		_label(_form, "Comes from: " + ", ".join(from) if from else "Pick this event under \"Then\" in a choice of another event.", "dim")


func _condition_row(at: int) -> void:
	var condition: Resource = def.conditions[at]
	if condition == null:
		return
	var row := HFlowContainer.new()
	_form.add_child(row)
	row.add_child(_value_picker(condition, _values))
	row.add_child(_options(COMPARES, condition.compare, func(to: int) -> void:
		_remember()
		condition.compare = to
		_changed()))
	row.add_child(_number(condition, "amount", -1000000, 1000000, 0.01, "", ""))
	_button(row, "×", func() -> void:
		_remember()
		def.conditions.remove_at(at)
		_changed(true), "Remove")


func _choice_box(at: int) -> void:
	var choice: Resource = def.choices[at]
	if choice == null:
		return
	var panel := PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.05)
	back.set_corner_radius_all(roundi(4 * unit))
	back.set_content_margin_all(8 * unit)
	panel.add_theme_stylebox_override("panel", back)
	_form.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	head.add_child(_line(choice, "text", "Text on the button"))
	_button(head, "↑", _move_choice.bind(at, -1), "Move up").disabled = at == 0
	_button(head, "↓", _move_choice.bind(at, 1), "Move down").disabled = at == def.choices.size() - 1
	_button(head, "×", func() -> void:
		_remember()
		def.choices.remove_at(at)
		_changed(true), "Remove this choice")
	for i in choice.effects.size():
		var effect: Resource = choice.effects[i]
		if effect == null:
			continue
		var line := HBoxContainer.new()
		box.add_child(line)
		var row := HFlowContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(row)
		row.add_child(_value_picker(effect, _effect_values))
		row.add_child(_options(ACTIONS, effect.action, func(to: int) -> void:
			_remember()
			effect.action = to
			if to == EventEffect.Action.MULTIPLY and effect.amount == 0.0:
				effect.amount = 1.0
			_changed(true)))
		row.add_child(_number(effect, "amount", -1000000, 1000000, 0.01, "", ""))
		var days := _number(effect, "days", 0, 365, 1, "for", "days (0 = always)")
		days.tooltip_text = "0: for good. Otherwise it is undone after this many days."
		row.add_child(days)
		_button(line, "×", func() -> void:
			_remember()
			choice.effects.remove_at(i)
			_changed(true), "Remove").size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_button(box, "+ Change a value", func() -> void:
		_remember()
		choice.effects.append(EventEffect.new())
		_changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(_area(choice, "result", "Text shown afterwards (empty: the window closes)", 40))
	var then := HFlowContainer.new()
	box.add_child(then)
	then.add_child(_caption("Then"))
	var names := ["(nothing)"]
	var others := [""]
	for key in keys():
		names.append(load(LIST + key + ".tres").name)
		others.append(key)
	if choice.next_event and not others.has(choice.next_event):
		names.append("%s (missing)" % choice.next_event)
		others.append(choice.next_event)
	then.add_child(_options(names, others.find(choice.next_event), func(to: int) -> void:
		_remember()
		choice.next_event = others[to]
		_changed(true)))
	if choice.next_event:
		then.add_child(_number(choice, "next_days", 1, 365, 1, "after", "days"))


func _move_choice(at: int, by: int) -> void:
	_remember()
	var moved: Resource = def.choices[at]
	def.choices.remove_at(at)
	def.choices.insert(at + by, moved)
	_changed(true)


# --- Picture ------------------------------------------------------------------


func _picture_slot() -> Control:
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(76, 76) * unit
	slot.icon = def.picture
	slot.expand_icon = true
	slot.text = "" if def.picture else "Drag a\npicture\nhere"
	slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.tooltip_text = "Drag a picture here from the FileSystem.\nClick: make one in the Icon Maker.\nRight click: remove."
	slot.pressed.connect(_make_picture)
	slot.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_set_picture(null))
	slot.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return _dropped(data) != null,
		func(_at: Vector2, data: Variant) -> void: _set_picture(_dropped(data)))
	return slot


func _set_picture(picture: Texture2D) -> void:
	_remember()
	def.picture = picture
	_changed(true)


## The Icon Maker writes to "icon"; a small stand-in passes the picture on to the event.
class IconTarget extends Resource:
	var name := ""
	var icon: Texture2D


func _make_picture() -> void:
	if _icon_maker == null or not is_instance_valid(_icon_maker):
		_icon_maker = Icons.new()
		(EditorInterface.get_base_control() if Engine.is_editor_hint() else get_tree().root).add_child(_icon_maker)
	var stand_in := IconTarget.new()
	stand_in.name = def.name
	_icon_maker.open(def.picture.resource_path if def.picture else "", stand_in, func() -> void: _set_picture(stand_in.icon))


func _dropped(data: Variant) -> Texture2D:
	if data is Dictionary and data.get("type", "") == "files":
		for path: String in data["files"]:
			var picture: Resource = load(path) if ResourceLoader.exists(path) else null
			if picture is Texture2D:
				return picture
	if data is Dictionary and data.get("resource") is Texture2D:
		return data["resource"]
	return null


# --- Preview ------------------------------------------------------------------


func _show_preview() -> void:
	if _card:
		_card.queue_free()
		_card = null
	if def == null:
		return
	_card = EventCard.new()
	if ResourceLoader.exists(THEME):
		_card.theme = load(THEME)
	_card.position = Vector2(4, 4)
	_screen.add_child(_card)
	_fit_preview()
	_card.show_event(def, preview_names())
	_card.chosen.connect(func(at: int) -> void:
		var choice: Resource = def.choices[at]
		if choice.result:
			_card.show_result(def, choice, preview_names())
		else:
			_show_preview())
	_card.finished.connect(_show_preview)


## The window of the event fills the width of the preview.
func _fit_preview() -> void:
	if _stage.size.x < 10.0:
		return
	var wide := 270.0
	_screen.size_2d_override = Vector2i(roundi(wide), roundi(wide * _stage.size.y / _stage.size.x))


## Example values for the {words} in the texts.
func preview_names() -> Dictionary:
	var names := {"country": "Your country", "days_passed": 30}
	for value: Dictionary in Values.Store.list():
		names[value["name"]] = value["value"]
	return names


func _try_in_game() -> void:
	if def == null or not Engine.is_editor_hint():
		return
	ResourceSaver.save(def, def.resource_path)
	# The game started from the editor sees this; it is removed again so that a normal start is not affected.
	OS.set_environment(TRY, def.id())
	EditorInterface.play_custom_scene(GAME)
	await get_tree().create_timer(2.0).timeout
	OS.unset_environment(TRY)


# --- Small helpers ------------------------------------------------------------


func _label(parent: Control, text: String, kind := "") -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 120 * unit
	if kind == "dim":
		label.modulate = Color(1, 1, 1, 0.65)
	elif kind == "title":
		label.add_theme_color_override("font_color", Color("#f2d27a"))
	parent.add_child(label)
	return label


func _caption(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


func _button(parent: Control, text: String, action: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _line(target: Resource, key: String, hint: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = target.get(key)
	edit.placeholder_text = hint
	edit.tooltip_text = hint
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.focus_entered.connect(func() -> void: edit.set_meta("fresh", true))
	edit.text_changed.connect(func(text: String) -> void:
		_remember_once(edit)
		target.set(key, text)
		_changed())
	return edit


func _area(target: Resource, key: String, hint: String, height: float) -> TextEdit:
	var edit := TextEdit.new()
	edit.text = target.get(key)
	edit.placeholder_text = hint
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.custom_minimum_size.y = height * unit
	edit.scroll_fit_content_height = true
	edit.focus_entered.connect(func() -> void: edit.set_meta("fresh", true))
	edit.text_changed.connect(func() -> void:
		_remember_once(edit)
		target.set(key, edit.text)
		_changed())
	return edit


## One Undo step for everything typed in a field.
func _remember_once(edit: Control) -> void:
	if edit.get_meta("fresh", true):
		edit.set_meta("fresh", false)
		_remember()


func _number(target: Resource, key: String, low: float, high: float, step: float, before: String, after: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var box := SpinBox.new()
	box.min_value = low
	box.max_value = high
	box.step = step
	box.allow_greater = true
	box.value = target.get(key)
	box.select_all_on_focus = true
	box.value_changed.connect(func(value: float) -> void:
		_remember()
		target.set(key, value)
		_changed())
	if before:
		row.add_child(_caption(before))
	row.add_child(box)
	if after:
		row.add_child(_caption(after))
	return row


func _options(names: Array, at: int, picked: Callable) -> OptionButton:
	var button := OptionButton.new()
	for text: String in names:
		button.add_item(text)
	button.select(maxi(at, 0))
	button.item_selected.connect(picked)
	return button


func _value_picker(target: Resource, values: Array[Dictionary]) -> OptionButton:
	var button := OptionButton.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.custom_minimum_size.x = 130 * unit
	var group := ""
	var found := false
	for value in values:
		if value["group"] != group:
			group = value["group"]
			button.add_separator(group)
		button.add_item(value["title"])
		button.set_item_metadata(-1, value["key"])
		if value["key"] == target.value:
			button.select(button.item_count - 1)
			found = true
	if not found:
		button.add_item("%s (missing)" % target.value)
		button.set_item_metadata(-1, target.value)
		button.select(button.item_count - 1)
	button.item_selected.connect(func(at: int) -> void:
		_remember()
		target.value = str(button.get_item_metadata(at))
		_changed())
	return button
