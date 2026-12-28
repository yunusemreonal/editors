@tool
extends "res://addons/ui_kit/list_screen.gd"
## The "Sounds" page: the moments of the game on the left, everything about the selected one on the right.
## Every moment is one file in res://sounds/; changes are saved right away.

const Source = preload("sound_source.gd")
const Ear = preload("ear.gd")
const WaveView = preload("wave_view.gd")
const Samples = preload("samples.gd")
const When := SoundDef.When
## In the order of SoundDef.When.
const WHEN_NAMES := ["The game's code asks for it", "A button is pressed", "A window opens", "A window closes", "A value goes up", "A value goes down",
	"Music in the background", "The mouse comes over a button", "A scene opens", "Again and again, by chance", "A signal is sent", "A value reaches a limit", "A value falls under a limit"]
## What does nothing at some moments is not shown there.
const FOR_VALUES := [When.VALUE_UP, When.VALUE_DOWN, When.VALUE_OVER, When.VALUE_UNDER]

var ear: Ear
## func(file, moment, music): opens a file in the page it was made with.
var edit_file := Callable()
var _asked := {}
var _picker: Window
var _scene_things := {}


# --- What the common screen asks ----------------------------------------------


func folder() -> String:
	return SoundDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is SoundDef


func thing_name() -> String:
	return "moment"


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "sound_channels"


func groups() -> Dictionary:
	return SoundLists.GROUPS


func group_of(thing: Resource) -> String:
	return thing.group


func list_icon(thing: Resource) -> Texture2D:
	return DefinitionsWindow.swatch(MadeLists.value(SoundLists.GROUPS, thing.group, "color")) if thing.group else null


func make_new(title: String) -> Resource:
	var made := SoundDef.new()
	made.name = title
	made.group = _group.get_selected_metadata() if _group and _group.selected > 0 else ""
	return made


func refresh() -> void:
	_asked = asked_in_code()
	_scene_things = {}
	super()


func build_more(_above: Container) -> void:
	_list.tooltip_text = "Sound files can be dragged onto a moment from the FileSystem."
	_list.set_drag_forwarding(Callable(),
		func(at: Vector2, data: Variant) -> bool: return _list.get_item_at_position(at, true) >= 0 and not Ear.dropped(data).is_empty(),
		func(at: Vector2, data: Variant) -> void:
			var item := _list.get_item_at_position(at, true)
			if _list.get_item_metadata(item):
				select(_list.get_item_metadata(item))
				add_files(Ear.dropped(data)))
	_list.item_activated.connect(func(_at: int) -> void: ear.hear(def))


func _delete_note(key: String) -> String:
	var used := used_by(key)
	return "Its sound files stay." + ("\nIt will be silent where it is asked for: %s." % ", ".join(used) if used else "")


func table_columns() -> Array[Dictionary]:
	var ways := {}
	for at in WHEN_NAMES.size():
		ways[str(at)] = WHEN_NAMES[at]
	return [
		{"key": "name", "title": "Name", "type": "text"}, {"key": "group", "title": "Group", "type": "choice", "list": SoundLists.GROUPS},
		{"key": "when", "title": "When it plays", "type": "choice", "options": ways, "get": func(sound: SoundDef) -> String: return str(sound.when),
			"set": func(sound: SoundDef, to: Variant) -> void: sound.when = int(str(to)) as SoundDef.When},
		{"key": "files", "title": "Files", "type": "whole", "fixed": true, "get": func(sound: SoundDef) -> int: return sound.streams().size()},
		{"key": "volume", "title": "Volume", "type": "number"}, {"key": "pitch", "title": "Pitch", "type": "number"},
		{"key": "variation", "title": "Variation", "type": "number"}, {"key": "rest", "title": "Rest", "type": "number"},
		{"key": "chance", "title": "Chance", "type": "number"}, {"key": "most", "title": "At once", "type": "whole"},
		{"key": "channel", "title": "Channel", "type": "choice", "list": SoundLists.CHANNELS}, {"key": "about", "title": "Note", "type": "text"},
	]


func problems_of(sound: Resource) -> PackedStringArray:
	var result := PackedStringArray()
	if sound.streams().is_empty():
		result.append("It is silent: it has no sound file.")
	elif sound.streams().size() < sound.files.size():
		result.append("One of its files does not exist any more.")
	if sound.when == When.CODE and used_by(sound.id()).is_empty():
		result.append("Nothing asks for it yet. Put the line on the right into a script, or choose another \"When it plays\".")
	if sound.when in FOR_VALUES and not _values().any(func(value: Dictionary) -> bool: return value["key"] == sound.value):
		result.append("Choose the value it belongs to.")
	if sound.asks and not _values().any(func(value: Dictionary) -> bool: return value["key"] == sound.asks):
		result.append("\"Only while\" asks for a value that does not exist: %s" % sound.asks)
	if sound.when == When.SIGNAL and (sound.node == "" or sound.signal_name == ""):
		result.append("Choose the signal it waits for.")
	if sound.scene and not ResourceLoader.exists(sound.scene):
		result.append("Its scene does not exist any more.")
	if sound.group and not MadeLists.has(SoundLists.GROUPS, sound.group):
		result.append("Its group does not exist any more: %s" % sound.group)
	if sound.channel and not MadeLists.has(SoundLists.CHANNELS, sound.channel):
		result.append("Its channel does not exist any more: %s" % sound.channel)
	if sound.volume <= 0.0 or sound.chance <= 0.0 or Ear.loudness_of(sound) <= 0.0:
		result.append("It is never heard: its volume, its chance, its group or its channel is 0.")
	return result


# --- Moments the game asks for ------------------------------------------------


## Moments the scripts of the game ask for: key -> file that asks.
static func asked_in_code() -> Dictionary:
	var result := {}
	var search := RegEx.create_from_string("Sounds\\.(?:play|play_at|loop|music)\\(\\s*\"([A-Za-z0-9_]+)\"")
	var folders: Array[String] = ["res://"]
	while folders:
		var at: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(at):
			if not sub.begins_with(".") and sub != "addons":
				folders.append(at.path_join(sub))
		for file in DirAccess.get_files_at(at):
			if file.get_extension() == "gd":
				for found in search.search_all(FileAccess.get_file_as_string(at.path_join(file))):
					var files: Array = result.get_or_add(found.get_string(1), [])
					if file not in files:
						files.append(file)
	return result


## Scripts, events and definitions that ask for this moment.
func used_by(key: String) -> PackedStringArray:
	var result := PackedStringArray(_asked.get(key, []))
	for event: Resource in MadeLists.things("EventDef").values():
		if event.get("sound") == key:
			result.append("the event \"%s\"" % event.name)
	for place in ["KINDS", "LOOKS"]:
		var list := MadeLists.list_at("res://mechanics/events/defs/event_lists.gd:" + place)
		for each: String in MadeLists.records(list) if list else {}:
			if MadeLists.value(list, each, "sound") == key:
				result.append("events: %s" % MadeLists.title(list, each))
	return result


## Below the moments: those the code asks for, but that are not made yet. A click makes them.
func _fill_list() -> void:
	super()
	var known := keys()
	var search := _search.text.strip_edges().to_lower()
	var missing := _asked.keys().filter(func(key: String) -> bool: return key not in known and (search == "" or key.to_lower().contains(search)))
	if missing.is_empty() or _group.selected > 0:
		return
	var head := _list.add_item("Asked by the code, not made yet", null, false)
	_list.set_item_custom_fg_color(head, TITLE_COLOR)
	for key: String in missing:
		var at := _list.add_item("+ " + key.capitalize())
		_list.set_item_metadata(at, "+" + key)
		_list.set_item_tooltip(at, "Asked in %s. Click: make it." % ", ".join(PackedStringArray(_asked[key])))


func select(key: String) -> void:
	if key.begins_with("+"):
		key = key.substr(1)
		var made := fresh(SoundDef.new())
		DirAccess.make_dir_recursive_absolute(folder())
		ResourceSaver.save(made, path_of(key))
		made.take_over_path(path_of(key))
		scan()
	super(key)


# --- Form ---------------------------------------------------------------------


func build_form(box: VBoxContainer) -> void:
	var row := HFlowContainer.new()
	box.add_child(row)
	button(row, "▶ Listen", func() -> void: ear.hear(def), "Also: double click in the list")
	button(row, "▶ Five times", _hear_often, "With the variation and the climbing of a sound that is heard again and again")
	button(row, "■ Stop", func() -> void: ear.stop())
	form(box, def, {
		"words": ["Name and note", _build_words],
		"group": ["Group", func(to: Control, name: String) -> void: _record_row(to, name, "group", SoundLists.GROUPS, "(no group)")],
		"when": ["When it plays", _build_when],
		"asks": ["Only while", _build_asks],
		"files": ["Sound files", _build_files],
		"loudness": ["How it sounds", _build_loudness],
		"limits": ["How often", _build_limits],
		"fades": ["Beginning and end", _build_fades],
		"channel": ["Channel", func(to: Control, name: String) -> void: _record_row(to, name, "channel", SoundLists.CHANNELS, "(as usual: %s)" % MadeLists.title(SoundLists.CHANNELS, "Music" if def.when == When.MUSIC else "Sound"))],
	})


func _record_row(to: Control, name: String, key: String, list: Dictionary, none: String) -> void:
	titled(to, name, record_picker(list, def.get(key), func(picked: String) -> void:
		remember()
		def.set(key, picked)
		changed(true), none))


func _build_words(to: Control, name: String) -> void:
	to.add_child(line(def, "name", name))
	to.add_child(line(def, "about", "Note to yourself"))


func _slider(to: Control, title: String, key: String, low: float, high: float, step: float, ending := "", tip := "") -> void:
	slider_row(to, title, def.get(key), low, high, step, ending, tip, remember, func(value: float) -> void:
		def.set(key, value)
		changed()).allow_greater = true


## Values of the game that are numbers.
func _values() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in Store.list():
		if item["value"] is int or item["value"] is float or item["value"] is bool:
			result.append({"key": item["name"], "title": item["title"], "group": "Values of the game"})
	return result


func _pick_row(to: Control, title: String, key: String, things: Array[Dictionary]) -> void:
	titled(to, title, picker(things, def.get(key), func(picked: String) -> void:
		remember()
		def.set(key, picked)
		changed(true)))


func _build_when(to: Control, name: String) -> void:
	titled(to, name, options(WHEN_NAMES, def.when, func(at: int) -> void:
		remember()
		def.when = at
		changed(true)))
	if def.when in [When.BUTTON, When.HOVER]:
		_build_buttons(to)
	elif def.when in FOR_VALUES:
		_pick_row(to, "Value", "value", _values())
		if def.when in [When.VALUE_OVER, When.VALUE_UNDER]:
			number_row(to, "Limit", def, "limit", -1000000, 1000000, 0.01)
	elif def.when == When.SIGNAL:
		_build_signal(to)
	if def.when in [When.MUSIC, When.SCENE, When.AMBIENT]:
		var scenes: Array[Dictionary] = [{"key": "", "title": "Everywhere" if def.when != When.SCENE else "Every scene", "group": ""}]
		for file in _scenes():
			scenes.append({"key": file, "title": file.trim_prefix("res://"), "group": "Scenes"})
		titled(to, "Scene", picker(scenes, def.scene_path(), func(picked: String) -> void:
			remember()
			def.scene = picked
			changed()))
	if def.when == When.AMBIENT:
		var flow := HFlowContainer.new()
		flow.add_child(number(def, "every", 0.5, 600, 0.5, "between"))
		flow.add_child(number(def, "every_most", 0.5, 600, 0.5, "and", "seconds"))
		titled(to, "Every", flow)
	if def.when == When.MUSIC:
		var flow := HFlowContainer.new()
		flow.add_child(number(def, "gap", 0, 600, 1, "silence of", "seconds between two pieces"))
		var change := number(def, "change_after", 0, 3600, 1, "next piece after", "seconds")
		change.tooltip_text = "0: when the piece ends. A file that repeats itself never ends, so give it a time here."
		flow.add_child(change)
		titled(to, "Pieces", flow)


func _build_buttons(to: Control) -> void:
	var names: Array = Array(def.buttons.split(",", false)).map(func(text: String) -> String: return text.strip_edges())
	var put := func(now: Array) -> void:
		remember()
		def.buttons = ", ".join(PackedStringArray(now))
		changed(true)
	var flow := HFlowContainer.new()
	if names.is_empty():
		flow.add_child(caption("All buttons"))
	for each: String in names:
		button(flow, each + "  ×", func() -> void: put.call(names.filter(func(other: String) -> bool: return other != each)), "Take it off")
	var things: Array[Dictionary] = [{"key": "", "title": "+ Button...", "group": ""}]
	for scene: String in _in_scenes()["buttons"]:
		for each: String in _in_scenes()["buttons"][scene]:
			if each not in names:
				things.append({"key": each, "title": each, "group": scene})
	flow.add_child(picker(things, "", func(picked: String) -> void:
		if picked:
			put.call(names + [picked])))
	var typed := LineEdit.new()
	typed.placeholder_text = "or its name + Enter"
	typed.custom_minimum_size.x = 140 * unit
	typed.text_submitted.connect(func(text: String) -> void:
		if text.strip_edges():
			put.call(names + [text.strip_edges()]))
	flow.add_child(typed)
	titled(to, "Buttons", flow).get_child(0).tooltip_text = "A button chosen here does not play the sound of all buttons."


func _build_signal(to: Control) -> void:
	var things: Array[Dictionary] = [{"key": "", "title": "(choose)", "group": ""}]
	for scene: String in _in_scenes()["signals"]:
		for pair: Array in _in_scenes()["signals"][scene]:
			things.append({"key": "%s|%s" % pair, "title": "%s: %s" % [pair[0], pair[1].capitalize().to_lower()], "group": scene})
	var now: String = "%s|%s" % [def.node, def.signal_name] if def.node else ""
	titled(to, "Signal", picker(things, now, func(picked: String) -> void:
		remember()
		def.node = picked.get_slice("|", 0)
		def.signal_name = picked.get_slice("|", 1) if picked else ""
		changed(true))).get_child(0).tooltip_text = "The signals of the scripts in the scenes of the game"
	var row := HBoxContainer.new()
	row.add_child(line(def, "node", "Name of the node"))
	row.add_child(line(def, "signal_name", "Signal"))
	row.add_child(line(def, "sends", "Only if it sends (empty: always)"))
	titled(to, "", row)


## Buttons and signals in the scenes of the game: {"buttons": {scene: [name]}, "signals": {scene: [[node, signal]]}}
func _in_scenes() -> Dictionary:
	if _scene_things:
		return _scene_things
	_scene_things = {"buttons": {}, "signals": {}}
	for file in _scenes():
		var packed := load(file) as PackedScene
		if packed == null:
			continue
		var state := packed.get_state()
		var place := file.trim_prefix("res://")
		for at in state.get_node_count():
			var name := str(state.get_node_name(at))
			var type := state.get_node_type(at)
			var script := _script_in(state, at)
			var from := state.get_node_instance(at)
			if from:
				type = from.get_state().get_node_type(0) if type == &"" else type
				script = script if script else _script_in(from.get_state(), 0)
			if type and ClassDB.is_parent_class(type, &"BaseButton"):
				_scene_things["buttons"].get_or_add(place, []).append(name)
			for info: Dictionary in script.get_script_signal_list() if script else []:
				_scene_things["signals"].get_or_add(place, []).append([name, info["name"]])
	return _scene_things


static func _script_in(state: SceneState, at: int) -> Script:
	for i in state.get_node_property_count(at):
		if state.get_node_property_name(at, i) == &"script":
			return state.get_node_property_value(at, i) as Script
	return null


static func _scenes() -> PackedStringArray:
	var result := PackedStringArray()
	for at: String in ["res://scenes/", "res://"]:
		for file in DirAccess.get_files_at(at):
			if file.get_extension() == "tscn":
				result.append(at + file)
	return result


func _build_asks(to: Control, name: String) -> void:
	var flow := HFlowContainer.new()
	var things: Array[Dictionary] = [{"key": "", "title": "always", "group": ""}]
	things.append_array(_values())
	flow.add_child(picker(things, def.asks, func(picked: String) -> void:
		remember()
		def.asks = picked
		changed(true)))
	if def.asks:
		flow.add_child(options(["is at least", "is at most", "is exactly"], def.asks_how, func(at: int) -> void:
			remember()
			def.asks_how = at
			changed()))
		flow.add_child(number(def, "asks_amount", -1000000, 1000000, 0.01))
	titled(to, name, flow).get_child(0).tooltip_text = "Music while there is little money, a warning only from some day on... Yes / no values are 1 and 0."


func _build_loudness(to: Control, name: String) -> void:
	label(to, name, "title")
	_slider(to, "Volume", "volume", 0, 100, 1, "%")
	_slider(to, "Pitch", "pitch", 0.25, 4, 0.01, " ×", "2: an octave higher and twice as fast")
	_slider(to, "Variation", "variation", 0, 0.5, 0.01, "", "Changes the pitch a little each time, so that a sound heard often does not get tiring")
	if def.when != When.MUSIC:
		_slider(to, "Climbs", "climb", 0, 4, 0.5, " half tones", "Higher each time it is heard again within a second: coins, chains of hits")


func _build_limits(to: Control, name: String) -> void:
	if def.when == When.MUSIC:
		return
	label(to, name, "title")
	_slider(to, "Rest", "rest", 0, 10, 0.05, " s", "It does not play again before this many seconds pass")
	_slider(to, "Chance", "chance", 0, 100, 1, "%", "Heard only this often")
	var most := number_row(to, "At once", def, "most", 0, 16, 1, "", "So many of it can be heard at the same time; 0: no limit")
	most.allow_greater = false


func _build_fades(to: Control, name: String) -> void:
	label(to, name, "title")
	if def.when != When.MUSIC:
		_slider(to, "Starts after", "delay", 0, 10, 0.05, " s")
	_slider(to, "Fades in", "fade_in", 0, 10, 0.05, " s")
	if def.when == When.CODE:
		_slider(to, "Fades out", "fade_out", 0, 10, 0.05, " s", "When Sounds.loop or Sounds.stop switches it off")


# --- Sound files --------------------------------------------------------------


func _build_files(to: Control, name: String) -> void:
	label(to, name, "title")
	var panel := PanelContainer.new()
	to.add_child(panel)
	panel.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return not Ear.dropped(data).is_empty(),
		func(_at: Vector2, data: Variant) -> void: add_files(Ear.dropped(data)))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	if def.files.is_empty():
		label(box, "Drag sound files here, or make one.", "dim").mouse_filter = Control.MOUSE_FILTER_IGNORE
	for at in def.files.size():
		_file_row(box, at)
	var adds := HFlowContainer.new()
	box.add_child(adds)
	button(adds, "+ Choose files...", _choose_files)
	button(adds, "+ Make a sound", func() -> void: edit_file.call(null, def.id(), false), "Opens the Sound Maker; no file is needed")
	button(adds, "+ Make a tune", func() -> void: edit_file.call(null, def.id(), true), "Opens the Tune Maker")
	if def.files.size() > 1:
		var turn := CheckBox.new()
		turn.text = "one after the other"
		turn.tooltip_text = "Off: a different one is picked by chance each time"
		turn.button_pressed = def.in_turn
		turn.toggled.connect(func(on: bool) -> void:
			remember()
			def.in_turn = on
			changed())
		adds.add_child(turn)


func _file_row(box: Control, at: int) -> void:
	var file: AudioStream = def.files[at]
	var row := HBoxContainer.new()
	box.add_child(row)
	button(row, "▶", func() -> void: ear.hear_stream(file, Ear.loudness_of(def), def.pitch), "Listen").disabled = file == null
	if file:
		var wave := WaveView.new()
		wave.ear = ear
		wave.tooltip_text = file.resource_path
		wave.clicked.connect(func() -> void: ear.hear_stream(file, Ear.loudness_of(def), def.pitch))
		row.add_child(wave)
		wave.custom_minimum_size = Vector2(60, 34) * unit
		wave.show_stream(file)
	var words := caption(file.resource_path.get_file() if file else "(missing file)", 110)
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	if file:
		button(row, "Change", func() -> void: edit_file.call(file, def.id(), false), "A made sound opens where it was made; a recorded one can be cut.")
	button(row, "↑", func() -> void:
		remember()
		def.files.remove_at(at)
		def.files.insert(at - 1, file)
		changed(true), "Move up").disabled = at == 0
	button(row, "×", func() -> void:
		remember()
		def.files.remove_at(at)
		changed(true), "Take it off this moment (the file stays)")


func add_files(files: Array[AudioStream]) -> void:
	remember()
	for file in files:
		if not def.files.has(file):
			def.files.append(file)
	changed(true)


func _choose_files() -> void:
	if _picker == null:
		var dialog: Window = EditorFileDialog.new() if Engine.is_editor_hint() else FileDialog.new()
		dialog.set("file_mode", 1)
		dialog.set("access", 0)
		dialog.call("add_filter", "*.wav,*.ogg,*.mp3,*.res", "Sounds")
		dialog.connect("files_selected", func(paths: PackedStringArray) -> void: add_files(Ear.streams(paths)))
		add_child(dialog)
		_picker = dialog
	_picker.popup_centered(Vector2i(900, 600))


# --- Next to the form ---------------------------------------------------------


func build_facts(box: VBoxContainer) -> void:
	var key: String = def.id()
	label(box, "In the game", "title")
	if def.when == When.CODE:
		label(box, "Put one of these lines where it should be heard:", "dim")
		for text: String in ["Sounds.play(\"%s\")", "Sounds.loop(\"%s\", true)", "Sounds.play_at(\"%s\", global_position)"]:
			var row := HBoxContainer.new()
			box.add_child(row)
			var code := LineEdit.new()
			code.text = text % key
			code.editable = false
			code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(code)
			button(row, "Copy", func() -> void: DisplayServer.clipboard_set(code.text))
	elif def.when == When.MUSIC:
		label(box, "Plays by itself. A script can also ask for it:", "dim")
		label(box, "Sounds.music(\"%s\")" % key)
	else:
		label(box, "Plays by itself, no code is needed.", "dim")
	var used := used_by(key)
	if used:
		label(box, "Asked for by", "title")
		label(box, "\n".join(used))
	label(box, "Loudness", "title")
	var parts := PackedStringArray(["its volume %d%%" % roundi(def.volume)])
	if def.group:
		parts.append("%s %d%%" % [MadeLists.title(SoundLists.GROUPS, def.group), MadeLists.value(SoundLists.GROUPS, def.group, "volume")])
	parts.append("%s %d%%" % [MadeLists.title(SoundLists.CHANNELS, def.channel_key()), MadeLists.value(SoundLists.CHANNELS, def.channel_key(), "volume")])
	label(box, "%s\n= %d%%" % [" × ".join(parts), roundi(Ear.loudness_of(def) * 100.0)])
	label(box, "The Mixer page compares it with all others.", "dim")


## Five times quickly, with what makes them different.
func _hear_often() -> void:
	var sound := def
	for turn in 5:
		if def != sound or not is_visible_in_tree():
			return
		ear.hear(sound)
		ear.pitch_scale *= pow(2.0, sound.climb * turn / 12.0)
		await get_tree().create_timer(maxf(0.28, minf(sound.rest, 1.0))).timeout
