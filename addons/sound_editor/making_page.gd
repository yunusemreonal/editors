@tool
extends "res://addons/ui_kit/editor_screen.gd"
## Common part of the pages that make a sound file: Undo for what is made, its name, and the moment it is for.

const Source = preload("sound_source.gd")
const Ear = preload("ear.gd")
const WaveView = preload("wave_view.gd")
const NEW := "+new"

var ear: Ear
var open := Callable()
## What is being made; only plain dictionaries, arrays, numbers and texts.
var state := {}
var file_name := ""
## The moment it is added to; "": only the file is written.
var moment := ""
var message := ""
var _past: Array[Dictionary] = []
var _next: Array[Dictionary] = []
var _message: Label


# --- Written by the pages -----------------------------------------------------


## The finished sound.
func result() -> AudioStreamWAV:
	return null


## A new beginning.
func start() -> Dictionary:
	return {}


## What was kept inside a file; empty if it was not made here.
func inside(_file: AudioStream) -> Dictionary:
	return {}


## Was this file made by this page? Then saving replaces it.
func is_made_here(file: AudioStream) -> bool:
	return file.resource_path.begins_with(Ear.FILES)


# --- Common -------------------------------------------------------------------


func folder() -> String:
	return SoundDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is SoundDef


func source() -> DefinitionSource:
	return Source.new()


## file: changed again; null: something new for the moment.
func take(file: AudioStream, for_moment: String) -> void:
	_past.clear()
	_next.clear()
	message = ""
	moment = for_moment
	state = inside(file) if file else start()
	var from := file.resource_path.get_file().get_basename() if file else ""
	if file and is_made_here(file):
		file_name = from
	else:
		file_name = Ear.free_name(for_moment if for_moment else plain(from) if plain(from) else "sound")


## Before a change; Undo comes back here.
func step() -> void:
	_past.append(state.duplicate(true))
	if _past.size() > 60:
		_past.pop_front()
	_next.clear()
	_show_steps()


func undo() -> void:
	_go(_past, _next)


func redo() -> void:
	_go(_next, _past)


func _go(from: Array[Dictionary], to: Array[Dictionary]) -> void:
	if from:
		to.append(state)
		state = from.pop_back()
		refresh()


func _show_steps() -> void:
	if is_instance_valid(_undo_button):
		_undo_button.disabled = _past.is_empty()
	if is_instance_valid(_redo_button):
		_redo_button.disabled = _next.is_empty()


func steps_row(row: Control) -> void:
	_undo_button = button(row, "Undo", undo)
	_redo_button = button(row, "Redo", redo)
	_show_steps()


func scrolling(into: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	into.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(box)
	return box


## Name of the file, the moment it is for, Save.
func save_row(to: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	to.add_child(row)
	row.add_child(caption("Save as"))
	var edit := LineEdit.new()
	edit.text = file_name
	edit.custom_minimum_size.x = 150 * unit
	edit.tooltip_text = "Name of the file in %s\nThe same name replaces the sound everywhere it is used." % Ear.FILES
	edit.text_changed.connect(func(text: String) -> void: file_name = text)
	row.add_child(edit)
	row.add_child(caption("for"))
	var things: Array[Dictionary] = [{"key": "", "title": "no moment, only the file", "group": ""}, {"key": NEW, "title": "a new moment with this name", "group": ""}]
	for key in keys():
		things.append({"key": key, "title": read(key).name, "group": "Moments"})
	var pick := picker(things, moment, func(key: String) -> void: moment = key)
	pick.custom_minimum_size.x = 190 * unit
	pick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(pick)
	button(row, "Save", keep)
	if moment and moment != NEW:
		button(row, "Back to the moment", func() -> void: open.call(moment))
	_message = label(to, message, "dim")
	return row


func say(text: String) -> void:
	message = text
	if is_instance_valid(_message):
		_message.text = text


## Writes the file and gives it to the moment. True if it worked.
func keep() -> bool:
	return await write_sound(await result(), plain(file_name))


func write_sound(made: AudioStreamWAV, name: String) -> bool:
	if made == null:
		return false
	if name == "":
		name = Ear.free_name("sound")
	var wrong := Ear.write(made, name)
	if wrong:
		say(wrong)
		return false
	file_name = name
	if moment == NEW:
		moment = write_new(fresh_moment(name.capitalize()), name)
	var target := read(moment) as SoundDef if moment else null
	if target and not target.files.has(made):
		target.files.append(made)
	for key in keys():
		var each: SoundDef = read(key)
		if each.files.has(made):
			save(each)
	scan()
	refresh()
	say("Saved: %s%s.res%s" % [Ear.FILES, name, ", heard at \"%s\"" % target.name if target else ""])
	return true


func fresh_moment(title: String) -> SoundDef:
	var made := SoundDef.new()
	made.name = title
	return fresh(made)
