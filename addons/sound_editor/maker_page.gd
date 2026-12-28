@tool
extends "making_page.gd"
## The "Sound Maker" page: pick a kind, listen, change it until you like it. Sounds can be put together from layers.
## state: {"layers": [settings, ...]}; the settings are the columns of SoundLists.KINDS.

const Synth = preload("sound_synth.gd")

var layer := 0
var more := 0
var _box: VBoxContainer
var _wave: WaveView
var _kind_name := ""


func definitions_tab() -> String:
	return "sound_kinds"


func start() -> Dictionary:
	return {"layers": [Synth.kind(MadeLists.records(SoundLists.KINDS).keys()[0])]}


func inside(file: AudioStream) -> Dictionary:
	layer = 0
	var all: Dictionary = Synth.full(file.get_meta(Synth.META))
	var layers: Array = [all] + all.get("more", [])
	all.erase("more")
	return {"layers": layers}


func settings() -> Dictionary:
	var all: Dictionary = state["layers"][0].duplicate(true)
	if state["layers"].size() > 1:
		all["more"] = state["layers"].slice(1).duplicate(true)
	return all


func result() -> AudioStreamWAV:
	return Synth.make(settings())


func _build(into: Control) -> void:
	_box = scrolling(into)


func refresh() -> void:
	if not is_node_ready():
		return
	if state.is_empty():
		take(null, moment)
	layer = clampi(layer, 0, state["layers"].size() - 1)
	clear(_box)
	label(_box, "Pick a kind", "title")
	var kinds := HFlowContainer.new()
	_box.add_child(kinds)
	for key: String in MadeLists.records(SoundLists.KINDS):
		button(kinds, MadeLists.title(SoundLists.KINDS, key), func() -> void: use_kind(key))
	_wave = WaveView.new()
	_wave.ear = ear
	_wave.clicked.connect(listen)
	_box.add_child(_wave)
	var row := HFlowContainer.new()
	_box.add_child(row)
	button(row, "▶ Listen", listen)
	button(row, "■ Stop", func() -> void: ear.stop())
	button(row, "Another one", another, "The same kind of sound, slightly different")
	steps_row(row)
	_build_save()
	_build_layers()
	_build_settings()
	_wave.show_stream(result())


func _build_save() -> void:
	var row := save_row(_box)
	var often := number_box(more, 0, 8, 1, func(value: float) -> void: more = int(value))
	often.get_line_edit().expand_to_text_length = true
	often.prefix = "+"
	often.suffix = "more like it"
	often.tooltip_text = "Saves slightly different ones too; the game picks another one each time"
	row.add_child(often)
	row.move_child(often, 4)
	var name := LineEdit.new()
	name.placeholder_text = "Name of a kind"
	name.text = _kind_name
	name.custom_minimum_size.x = 120 * unit
	name.text_changed.connect(func(text: String) -> void: _kind_name = text)
	row.add_child(name)
	button(row, "Keep as a kind", keep_as_kind, "It is then a button above, and can be an instrument (Definitions)")


func _build_layers() -> void:
	var row := HFlowContainer.new()
	_box.add_child(row)
	row.add_child(caption("Layers"))
	for at in state["layers"].size():
		var made := button(row, "%d" % (at + 1), func() -> void:
			layer = at
			refresh())
		made.toggle_mode = true
		made.button_pressed = at == layer
	button(row, "+ Layer", func() -> void:
		step()
		var added := Synth.vary(state["layers"][layer])
		added["loop"] = false
		state["layers"].append(added)
		layer = state["layers"].size() - 1
		_changed(), "Another sound mixed into this one, a click before a bell...")
	button(row, "Only this one", func() -> void: ear.hear_stream(Synth.make(state["layers"][layer])), "Listen to the chosen layer alone")
	button(row, "Remove this layer", func() -> void:
		step()
		state["layers"].remove_at(layer)
		_changed()).disabled = state["layers"].size() < 2


func _build_settings() -> void:
	var now: Dictionary = state["layers"][layer]
	titled(_box, "Wave", record_picker(SoundLists.WAVES, now["wave"], func(key: String) -> void:
		step()
		now["wave"] = key
		_changed()))
	if layer == 0:
		var looped := CheckBox.new()
		looped.text = "Keeps going (for Sounds.loop)"
		looped.button_pressed = now["loop"]
		looped.toggled.connect(func(on: bool) -> void:
			step()
			now["loop"] = on
			_changed())
		_box.add_child(looped)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", roundi(24 * unit))
	_box.add_child(grid)
	var looping: bool = state["layers"][0]["loop"]
	for column in Synth.sliders():
		var key: String = column["key"]
		if key in ["loud", "wait"] and state["layers"].size() < 2 or looping and key in ["slide", "jump", "jump_at", "rise", "fall", "echo", "echo_time", "repeat", "wait"]:
			continue
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cell)
		slider_row(cell, column["title"], now[key], column["low"], column["high"], column["step"], "", column.get("tip", ""), step,
			func(value: float) -> void: now[key] = value,
			func() -> void:
				_wave.show_stream(result())
				listen())


func _changed() -> void:
	refresh()
	listen()


func listen() -> void:
	var made := result()
	_wave.show_stream(made)
	ear.hear_stream(made)


## The chosen layer becomes a sound of this kind.
func use_kind(key: String) -> void:
	step()
	state["layers"][layer] = Synth.kind(key)
	_changed()


func another() -> void:
	step()
	state["layers"] = state["layers"].map(func(each: Dictionary) -> Dictionary: return Synth.vary(each))
	_changed()


func keep() -> bool:
	var name := plain(file_name)
	if not await super():
		return false
	var before := settings()
	for i in more:
		if not await write_sound(Synth.make(Synth.vary(before)), Ear.free_name(name)):
			return false
	file_name = name
	if more:
		var count := more
		more = 0
		refresh()
		say("Saved: %s and %d more like it." % [name, count])
	return true


## The chosen layer becomes a record of the list "Kinds of made sounds".
func keep_as_kind() -> void:
	var title := _kind_name.strip_edges()
	if title == "":
		say("Type a name for the kind first.")
		return
	var key := DefinitionsWindow.key_for(title)
	var kept := _boxes().own_list(SoundLists.KINDS)
	var record: Dictionary = {"name": title, "tunes": kept.records.get(key, {}).get("tunes", "")}
	record.merge(state["layers"][layer])
	kept.records[key] = record
	ResourceSaver.save(kept, kept.resource_path)
	_kind_name = ""
	refresh()
	say("\"%s\" is a kind now." % title)
