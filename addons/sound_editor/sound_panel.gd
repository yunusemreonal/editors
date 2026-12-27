@tool
extends PanelContainer
## The "Sounds" screen. Moments of the game on the left, the sound of the selected one on the right.
## Every moment is one file in res://sounds/; changes are saved right away.

const Def = preload("sound_def.gd")
const Synth = preload("sound_synth.gd")
const Store = preload("res://addons/ui_kit/scripts/store.gd")
const FOLDER := "res://sounds/"
const FILES := "res://sounds/files/"
const When := Def.When
const WHEN_NAMES := ["The game's code asks for it", "A button is pressed", "A window opens", "A window closes", "A value goes up", "A value goes down", "Music in the background"]
const AUDIO := ["wav", "ogg", "mp3", "res", "tres"]

var def: Resource
var unit := 1.0

var _list: VBoxContainer
var _form: VBoxContainer
var _new_name: LineEdit
var _search := ""
var _player: AudioStreamPlayer
var _confirm: ConfirmationDialog
var _picker: Window
var _maker := {}
var _maker_box: VBoxContainer
var _maker_name: LineEdit
var _message: Label
var _asked := {}
var _last_file: AudioStream


func _ready() -> void:
	unit = EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_confirm = ConfirmationDialog.new()
	_confirm.ok_button_text = "Delete"
	add_child(_confirm)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, roundi(10 * unit))
	add_child(margin)
	var split := HSplitContainer.new()
	split.split_offset = 0
	split.add_theme_constant_override("separation", roundi(14 * unit))
	margin.add_child(split)
	split.add_child(_left())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(scroll)
	_form = VBoxContainer.new()
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_form.add_theme_constant_override("separation", roundi(8 * unit))
	scroll.add_child(_form)
	_maker = Synth.START.merged(Synth.PRESETS["Click"], true)
	refresh()


func _left() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 270 * unit
	var add := HBoxContainer.new()
	column.add_child(add)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New moment (e.g. Train leaves)"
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
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	return column


# --- Files --------------------------------------------------------------------


static func keys() -> PackedStringArray:
	var result := PackedStringArray()
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in DirAccess.get_files_at(FOLDER):
			if file.get_extension() == "tres" and load(FOLDER + file) is Def:
				result.append(file.get_basename())
	return result


## Moments the scripts of the game ask for: key -> file that asks.
static func asked_in_code() -> Dictionary:
	var result := {}
	var search := RegEx.create_from_string("Sounds\\.(?:play|loop)\\(\\s*\"([A-Za-z0-9_]+)\"")
	var folders: Array[String] = ["res://"]
	while folders:
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			if not sub.begins_with(".") and sub != "addons":
				folders.append(folder.path_join(sub))
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() == "gd":
				for found in search.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
					result.get_or_add(found.get_string(1), file)
	return result


static func plain(text: String) -> String:
	var result := ""
	for letter in text.strip_edges().to_lower():
		result += letter if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") else "_"
	while result.contains("__"):
		result = result.replace("__", "_")
	return result.trim_prefix("_").trim_suffix("_")


func refresh() -> void:
	_asked = asked_in_code()
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	_fill_list()
	_build_form()


func stop() -> void:
	_player.stop()


func _create_typed() -> void:
	var key := plain(_new_name.text)
	if key:
		_new_name.text = ""
		create(key)


func create(key: String) -> void:
	var path := FOLDER + key + ".tres"
	if not ResourceLoader.exists(path):
		DirAccess.make_dir_recursive_absolute(FOLDER)
		var made := Def.new()
		ResourceSaver.save(made, path)
		made.take_over_path(path)
		_scan()
	select(key)


func select(key: String) -> void:
	stop()
	def = load(FOLDER + key + ".tres")
	_fill_list()
	_build_form()


func _save() -> void:
	if def:
		ResourceSaver.save(def, def.resource_path)


## While a slider is dragged the file is not written at every step.
func _save_soon() -> void:
	var changed := def
	if changed.has_meta("saving"):
		return
	changed.set_meta("saving", true)
	await get_tree().create_timer(0.4).timeout
	changed.remove_meta("saving")
	ResourceSaver.save(changed, changed.resource_path)


func _scan() -> void:
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()


# --- List ---------------------------------------------------------------------


func _fill_list() -> void:
	for child in _list.get_children():
		child.queue_free()
	var known := keys()
	var groups := {"Without code": [], "Asked by the game's code": [], "Not used by any code yet": []}
	for key in known:
		var entry: Resource = load(FOLDER + key + ".tres")
		groups["Without code" if entry.when != When.CODE else ("Asked by the game's code" if _asked.has(key) else "Not used by any code yet")].append(key)
	for key: String in _asked:
		if not known.has(key):
			groups["Asked by the game's code"].append(key)
	for title: String in groups:
		var shown: Array = groups[title].filter(func(key: String) -> bool: return _search == "" or key.replace("_", " ").contains(_search) or key.contains(_search))
		if shown.is_empty():
			continue
		shown.sort()
		_label(_list, title).add_theme_color_override("font_color", Color("#f2d27a"))
		for key: String in shown:
			_list_row(key, known.has(key))


func _list_row(key: String, exists: bool) -> void:
	var row := HBoxContainer.new()
	_list.add_child(row)
	var entry: Resource = load(FOLDER + key + ".tres") if exists else null
	var count: int = entry.files.filter(func(file: Variant) -> bool: return file != null).size() if entry else 0
	var hear := _button(row, "▶", func() -> void: _hear(entry), "Listen")
	hear.disabled = count == 0
	var button := _button(row, key.replace("_", " ").capitalize(), func() -> void:
		if exists:
			select(key)
		else:
			create(key))
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.toggle_mode = true
	button.button_pressed = def != null and exists and def.resource_path == entry.resource_path
	button.tooltip_text = "Sounds.play(\"%s\")%s" % [key, "\nAsked in " + _asked[key] if _asked.has(key) else ""]
	button.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return not _dropped(data).is_empty(),
		func(_at: Vector2, data: Variant) -> void:
			var streams := _dropped(data)
			create(key)
			_add_files(streams))
	var state := Label.new()
	state.text = "silent" if count == 0 else ("1 sound" if count == 1 else "%d sounds" % count)
	state.modulate = Color(1, 0.6, 0.5) if count == 0 else Color(1, 1, 1, 0.55)
	row.add_child(state)


# --- Form ---------------------------------------------------------------------


func _build_form() -> void:
	for child in _form.get_children():
		_form.remove_child(child)
		child.queue_free()
	_maker_box = null
	if def == null:
		_label(_form, "Pick a moment on the left, or add a new one.")
		_label(_form, "• Moments marked \"silent\" have no sound yet: drag a WAV, OGG or MP3 file onto them from the FileSystem.\n• No file at hand? The Sound Maker makes simple ones.\n• Clicks, windows, values and music need no code. For anything else write Sounds.play(\"name\") in a script; the name shows up here by itself.", true)
		return
	var key: String = def.id()
	var head := HBoxContainer.new()
	_form.add_child(head)
	var title := _label(head, key.replace("_", " ").capitalize())
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", roundi(20 * unit))
	_button(head, "▶ Listen", func() -> void: _hear(def))
	_button(head, "Stop", stop)
	var remove := _button(head, "Delete", _ask_delete)
	remove.modulate = Color(1, 0.6, 0.55)
	var about := LineEdit.new()
	about.placeholder_text = "Note to yourself"
	about.text = def.about
	about.text_changed.connect(func(text: String) -> void:
		def.about = text
		_save())
	_form.add_child(about)
	var when := OptionButton.new()
	for text: String in WHEN_NAMES:
		when.add_item(text)
	when.select(def.when)
	when.item_selected.connect(func(at: int) -> void:
		def.when = at
		_save()
		_fill_list()
		_build_form.call_deferred())
	_row("When it plays", when)
	_when_details(key)
	_form.add_child(HSeparator.new())
	_files_part()
	_form.add_child(HSeparator.new())
	_slider("Volume", "volume", 0.0, 100.0, 1.0, "%")
	_slider("Pitch", "pitch", 0.25, 4.0, 0.05, "×")
	_slider("Variation", "variation", 0.0, 0.5, 0.01, "", "Changes the pitch a little each time, so that a sound heard often does not get tiring")
	if def.when != When.MUSIC:
		_slider("Rest", "rest", 0.0, 10.0, 0.05, " s", "It does not play again before this many seconds pass")
	_form.add_child(HSeparator.new())
	_build_maker()


func _when_details(key: String) -> void:
	match def.when:
		When.CODE:
			var line := HBoxContainer.new()
			_form.add_child(line)
			var code := LineEdit.new()
			code.text = "Sounds.play(\"%s\")" % key
			code.editable = false
			code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(code)
			_button(line, "Copy", func() -> void: DisplayServer.clipboard_set(code.text))
			_label(_form, "Asked in %s." % _asked[key] if _asked.has(key) else "No script asks for it yet. Paste this line where it should be heard.", true)
		When.BUTTON:
			var names := LineEdit.new()
			names.text = def.buttons
			names.placeholder_text = "All buttons"
			names.text_changed.connect(func(text: String) -> void:
				def.buttons = text
				_save())
			_row("Only these", names)
			_label(_form, "Names of the button nodes, separated by commas (Play, Quit). A button named here does not play the sound of all buttons.", true)
		When.VALUE_UP, When.VALUE_DOWN:
			var values := OptionButton.new()
			values.add_item("(choose)")
			for item: Dictionary in Store.list():
				if item["value"] is int or item["value"] is float:
					values.add_item(item["title"])
					values.set_item_metadata(-1, item["name"])
					if item["name"] == def.value:
						values.select(values.item_count - 1)
			values.item_selected.connect(func(at: int) -> void:
				def.value = str(values.get_item_metadata(at)) if at > 0 else ""
				_save())
			_row("Value", values)
			_label(_form, "The list is the variables in res://game/values.gd.", true)
		When.MUSIC:
			var scenes := OptionButton.new()
			scenes.add_item("Everywhere")
			for file: String in _scenes():
				scenes.add_item(file.trim_prefix("res://"))
				if file == def.scene:
					scenes.select(scenes.item_count - 1)
			scenes.item_selected.connect(func(at: int) -> void:
				def.scene = "" if at == 0 else "res://" + scenes.get_item_text(at)
				_save())
			_row("Scene", scenes)
			_label(_form, "With several files they play one after another. Its volume follows the Music slider in the game's settings.", true)


static func _scenes() -> PackedStringArray:
	var result := PackedStringArray()
	for folder: String in ["res://scenes/", "res://"]:
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() == "tscn":
				result.append(folder + file)
	return result


func _files_part() -> void:
	var box := PanelContainer.new()
	_form.add_child(box)
	box.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return not _dropped(data).is_empty(),
		func(_at: Vector2, data: Variant) -> void: _add_files(_dropped(data)))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(column)
	if def.files.is_empty():
		_label(column, "No sound yet. Drag sound files here, or make one below.", true).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in def.files.size():
		var file: AudioStream = def.files[i]
		var row := HBoxContainer.new()
		column.add_child(row)
		_button(row, "▶", func() -> void: _play_stream(file, 0.7, 1.0), "Listen").disabled = file == null
		var name_label := Label.new()
		name_label.text = file.resource_path.get_file() if file else "(missing file)"
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		if file and file.has_meta(Synth.META):
			_button(row, "Change", func() -> void:
				_maker = Synth.START.merged(file.get_meta(Synth.META), true)
				_fill_maker()
				_maker_name.text = file.resource_path.get_file().get_basename(), "Opens it in the Sound Maker")
		_button(row, "×", func() -> void:
			def.files.remove_at(i)
			_save()
			_fill_list()
			_build_form.call_deferred(), "Take it off this moment (the file stays)")
	var line := HBoxContainer.new()
	column.add_child(line)
	_button(line, "+ Choose files...", _choose_files)
	if def.files.size() > 1 and def.when != When.MUSIC:
		_label(line, "A different one is picked each time.", true).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _choose_files() -> void:
	if _picker == null:
		var dialog: Window = EditorFileDialog.new() if Engine.is_editor_hint() else FileDialog.new()
		dialog.set("file_mode", 1)
		dialog.set("access", 0)
		dialog.call("add_filter", "*.wav,*.ogg,*.mp3,*.res", "Sounds")
		dialog.connect("files_selected", func(paths: PackedStringArray) -> void: _add_files(_streams(paths)))
		add_child(dialog)
		_picker = dialog
	_picker.popup_centered(Vector2i(900, 600))


func _streams(paths: PackedStringArray) -> Array:
	var result := []
	for path in paths:
		if path.get_extension().to_lower() in AUDIO and ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream:
				result.append(stream)
	return result


func _dropped(data: Variant) -> Array:
	if data is Dictionary and data.get("type", "") == "files":
		return _streams(PackedStringArray(data["files"]))
	if data is Dictionary and data.get("resource") is AudioStream:
		return [data["resource"]]
	return []


func _add_files(streams: Array) -> void:
	for stream: AudioStream in streams:
		if not def.files.has(stream):
			def.files.append(stream)
	_save()
	_fill_list()
	_build_form.call_deferred()


# --- Listening ----------------------------------------------------------------


func _hear(entry: Resource) -> void:
	var files: Array = entry.files.filter(func(file: Variant) -> bool: return file != null)
	if files.is_empty():
		return
	if files.size() > 1:
		files.erase(_last_file)
	_last_file = files.pick_random()
	_play_stream(_last_file, entry.volume / 100.0, entry.pitch * (1.0 + randf_range(-entry.variation, entry.variation)))


func _play_stream(stream: AudioStream, loud: float, pitch: float) -> void:
	_player.stream = stream
	_player.volume_db = linear_to_db(loud)
	_player.pitch_scale = maxf(pitch, 0.05)
	_player.play()


# --- Sound Maker --------------------------------------------------------------


func _build_maker() -> void:
	_label(_form, "Sound Maker").add_theme_color_override("font_color", Color("#f2d27a"))
	_label(_form, "Click a kind, listen, press \"Another one\" until you like it, then add it. These are simple sounds; recorded files can replace them at any time.", true)
	var kinds := HFlowContainer.new()
	_form.add_child(kinds)
	for kind: String in Synth.PRESETS:
		_button(kinds, kind, func() -> void:
			_maker = Synth.START.merged(Synth.PRESETS[kind], true)
			_maker_name.text = _free_name(def.id())
			_fill_maker()
			_try_maker())
	var actions := HFlowContainer.new()
	_form.add_child(actions)
	_button(actions, "▶ Listen", _try_maker)
	_button(actions, "🎲 Another one", func() -> void:
		_maker = Synth.vary(_maker)
		_fill_maker()
		_try_maker(), "The same kind of sound, slightly different")
	_maker_name = LineEdit.new()
	_maker_name.custom_minimum_size.x = 190 * unit
	_maker_name.text = _free_name(def.id())
	_maker_name.tooltip_text = "File name"
	actions.add_child(_maker_name)
	_button(actions, "Add to this moment", save_made)
	_message = _label(_form, "", true)
	_maker_box = VBoxContainer.new()
	_form.add_child(_maker_box)
	_fill_maker()


func _fill_maker() -> void:
	for child in _maker_box.get_children():
		_maker_box.remove_child(child)
		child.queue_free()
	var top := HFlowContainer.new()
	_maker_box.add_child(top)
	top.add_child(_caption("Kind of wave"))
	var waves := OptionButton.new()
	for text: String in Synth.WAVES:
		waves.add_item(text)
	waves.select(int(_maker["wave"]))
	waves.item_selected.connect(func(at: int) -> void:
		_maker["wave"] = at
		_try_maker())
	top.add_child(waves)
	var looped := CheckBox.new()
	looped.text = "Keeps going (for Sounds.loop)"
	looped.button_pressed = _maker["loop"]
	looped.toggled.connect(func(on: bool) -> void:
		_maker["loop"] = on
		_try_maker())
	top.add_child(looped)
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", roundi(20 * unit))
	_maker_box.add_child(grid)
	for key: String in Synth.SLIDERS:
		var info: Array = Synth.SLIDERS[key]
		var row := _slider_row(info[0], float(_maker[key]), info[1], info[2], info[3], "", key == "pitch", func(value: float) -> void: _maker[key] = value)
		row.get_node("Slider").drag_ended.connect(func(_changed: bool) -> void: _try_maker())
		grid.add_child(row)


func _try_maker() -> void:
	_play_stream(Synth.make(_maker), 0.7, 1.0)


func _free_name(base: String) -> String:
	var result := base
	var number := 2
	while FileAccess.file_exists(FILES + result + ".res"):
		result = "%s_%d" % [base, number]
		number += 1
	return result


## Saves the made sound and adds it to the selected moment. The same name replaces the old sound.
func save_made() -> void:
	var file := plain(_maker_name.text)
	if file == "":
		file = _free_name(def.id())
	DirAccess.make_dir_recursive_absolute(FILES)
	var path := FILES + file + ".res"
	if FileAccess.file_exists(path) and not load(path).has_meta(Synth.META):
		_message.text = "%s is another sound; type a different name." % path.get_file()
		return
	var stream := Synth.make(_maker)
	if ResourceSaver.save(stream, path, ResourceSaver.FLAG_COMPRESS) != OK:
		_message.text = "Could not save " + path
		return
	stream.take_over_path(path)
	for i in def.files.size():
		if def.files[i] and (def.files[i].resource_path == path or def.files[i].resource_path == ""):
			def.files[i] = stream
	_scan()
	if not def.files.has(stream):
		_add_files([stream])
	else:
		_save()


# --- Deleting -----------------------------------------------------------------


func _ask_delete() -> void:
	_confirm.dialog_text = "Delete \"%s\"?\n\nIts sound files stay. The file goes to the recycle bin and can be restored from there.%s" % [
		def.id().replace("_", " ").capitalize(), "\nThe game's code asks for it (%s); it will be silent." % _asked[def.id()] if _asked.has(def.id()) else ""]
	for connection in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(connection["callable"])
	_confirm.confirmed.connect(func() -> void:
		var path := def.resource_path
		def = null
		stop()
		OS.move_to_trash(ProjectSettings.globalize_path(path))
		_scan()
		_fill_list()
		_build_form(), CONNECT_ONE_SHOT)
	_confirm.popup_centered(Vector2i(roundi(420 * unit), 0))


# --- Small helpers ------------------------------------------------------------


func _label(parent: Control, text: String, dim := false) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 120 * unit
	if dim:
		label.modulate = Color(1, 1, 1, 0.65)
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _caption(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 125 * unit
	return label


func _row(caption: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.add_child(_caption(caption))
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	_form.add_child(row)


func _slider(caption: String, key: String, low: float, high: float, step: float, ending := "", tip := "") -> void:
	var row := _slider_row(caption, def.get(key), low, high, step, ending, false, func(value: float) -> void:
		def.set(key, value)
		_save_soon())
	row.tooltip_text = tip
	_form.add_child(row)


func _slider_row(caption: String, start: float, low: float, high: float, step: float, ending: String, curved: bool, changed: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_caption(caption))
	var slider := HSlider.new()
	slider.name = "Slider"
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.exp_edit = curved
	slider.value = start
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.x = 100 * unit
	row.add_child(slider)
	var number := Label.new()
	number.custom_minimum_size.x = 60 * unit
	number.text = String.num(start, 2) + ending
	row.add_child(number)
	slider.value_changed.connect(func(value: float) -> void:
		number.text = String.num(value, 2) + ending
		changed.call(value))
	return row
