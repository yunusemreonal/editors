@tool
extends "making_page.gd"
## The "Tune Maker" page: music from notes, played by the made sounds. A tune by chance is a good beginning.
## state: a tune, see tune.gd

const Synth = preload("sound_synth.gd")
const Tune = preload("tune.gd")
const Roll = preload("piano_roll.gd")

var track := 0
var by_scale := ""
var by_tempo := 0
var by_bars := 8
var by_drums := true
var _box: VBoxContainer
var _roll: Roll
var _made: AudioStreamWAV
var _made_of := 0
var _making := false


func definitions_tab() -> String:
	return "sound_scales"


func start() -> Dictionary:
	return Tune.by_chance(randi() % 100000, by_scale, by_tempo, by_bars, by_drums)


func inside(file: AudioStream) -> Dictionary:
	track = 0
	return file.get_meta(Tune.META).duplicate(true)


## Made next to the editor, so that it does not stand still.
func result() -> AudioStreamWAV:
	while _making:
		await get_tree().process_frame
	if _made and _made_of == state.hash():
		return _made
	_making = true
	say("Making it...")
	var copy := state.duplicate(true)
	# The lists are read here once, not by both threads at the same time.
	for list in source().lists():
		MadeLists.records(list)
	var out: Array[AudioStreamWAV] = []
	var task := WorkerThreadPool.add_task(func() -> void: out.append(Tune.make(copy)))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	_making = false
	say("")
	_made = out[0]
	_made_of = copy.hash()
	if is_instance_valid(_roll):
		_roll.made = _made
	return _made


func _build(into: Control) -> void:
	_box = VBoxContainer.new()
	into.add_child(_box)


func refresh() -> void:
	if not is_node_ready():
		return
	if state.is_empty():
		take(null, moment)
	track = clampi(track, 0, maxi(state["tracks"].size() - 1, 0))
	var at := Vector2i(-1, -1)
	if is_instance_valid(_roll) and _roll.has_meta("placed"):
		at = Vector2i(_roll.get_parent().scroll_horizontal, _roll.get_parent().scroll_vertical)
	clear(_box)
	_build_chance()
	_build_head()
	_build_tracks()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 160 * unit
	_box.add_child(scroll)
	_roll = Roll.new()
	_roll.ear = ear
	_roll.made = _made
	_roll.tooltip_text = "Notes"
	scroll.add_child(_roll)
	_roll.show_tune(state, track)
	_roll.begins.connect(step)
	_roll.heard.connect(hear_note)
	label(_box, "Click and drag: a note. Drag it: move. Its right end: longer. Right click: remove. Lighter lines are notes of the scale.", "dim")
	save_row(_box)
	_scroll_to(scroll, at)


## Where it was, or the middle of the notes.
func _scroll_to(scroll: ScrollContainer, at: Vector2i) -> void:
	for i in 2:
		await get_tree().process_frame
	if not is_instance_valid(scroll) or not is_visible_in_tree():
		return
	_roll.set_meta("placed", true)
	if at.y < 0:
		var notes: Array = _roll.notes()
		var middle := 66
		if notes:
			middle = notes.reduce(func(sum: int, note: Array) -> int: return sum + note[1], 0) / notes.size()
		at = Vector2i(0, int(_roll.place_of(0, middle).y - scroll.size.y / 2.0))
	scroll.scroll_horizontal = at.x
	scroll.scroll_vertical = at.y


func _build_chance() -> void:
	var row := HFlowContainer.new()
	_box.add_child(row)
	button(row, "A tune by chance", by_chance, "Press it until you like one, then change the notes below")
	var scales: Array[Dictionary] = [{"key": "", "title": "any mood", "group": ""}]
	for key: String in MadeLists.records(SoundLists.SCALES):
		scales.append({"key": key, "title": MadeLists.title(SoundLists.SCALES, key), "group": "Scales"})
	var mood := picker(scales, by_scale, func(key: String) -> void: by_scale = key)
	mood.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mood.custom_minimum_size.x = 170 * unit
	row.add_child(mood)
	var tempos := [0, 65, 90, 125, 160]
	row.add_child(options(["any speed", "slow", "walking", "quick", "very quick"], tempos.find(by_tempo), func(at: int) -> void: by_tempo = tempos[at]))
	var lengths := [4, 8, 16, 32]
	row.add_child(options(["4 bars", "8 bars", "16 bars", "32 bars"], lengths.find(by_bars), func(at: int) -> void: by_bars = lengths[at]))
	var drums := CheckBox.new()
	drums.text = "drums"
	drums.button_pressed = by_drums
	drums.toggled.connect(func(on: bool) -> void: by_drums = on)
	row.add_child(drums)
	button(row, "Empty", func() -> void:
		step()
		state = Tune.empty()
		track = 0
		refresh(), "Begin without any notes")


func _build_head() -> void:
	var row := HFlowContainer.new()
	_box.add_child(row)
	button(row, "▶ Listen", listen)
	button(row, "■ Stop", func() -> void: ear.stop())
	steps_row(row)
	var tempo := number_box(state["tempo"], 30, 300, 1, func(value: float) -> void:
		step()
		state["tempo"] = int(value))
	tempo.get_line_edit().expand_to_text_length = true
	tempo.suffix = "beats a minute"
	row.add_child(tempo)
	var bars := number_box(state["steps"] / 16.0, 1, 64, 1, func(value: float) -> void:
		step()
		state["steps"] = clampi(int(value), 1, 64) * 16
		refresh())
	bars.suffix = "bars"
	row.add_child(bars)
	row.add_child(options(Tune.NAMES, state["root"], func(at: int) -> void:
		step()
		state["root"] = at
		_roll.queue_redraw()))
	var scale := record_picker(SoundLists.SCALES, state["scale"], func(key: String) -> void:
		step()
		state["scale"] = key
		_roll.queue_redraw())
	scale.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	scale.custom_minimum_size.x = 150 * unit
	row.add_child(scale)
	var looped := CheckBox.new()
	looped.text = "repeats"
	looped.tooltip_text = "On: it goes on without a gap until something stops it. Off: it ends, and the next piece of the moment comes."
	looped.button_pressed = state["loop"]
	looped.toggled.connect(func(on: bool) -> void:
		step()
		state["loop"] = on)
	row.add_child(looped)
	button(row, "Twice as long", func() -> void:
		step()
		if state["steps"] <= 512:
			for each: Dictionary in state["tracks"]:
				each["notes"].append_array(each["notes"].map(func(note: Array) -> Array: return [note[0] + state["steps"], note[1], note[2]]))
			state["steps"] *= 2
		refresh(), "Copies all notes behind themselves")


func _build_tracks() -> void:
	var instruments: Array[Dictionary] = []
	for key: String in Tune.instruments():
		instruments.append({"key": key, "title": MadeLists.title(SoundLists.KINDS, key), "group": ""})
	var flow := HFlowContainer.new()
	_box.add_child(flow)
	for at in state["tracks"].size():
		var each: Dictionary = state["tracks"][at]
		var panel := PanelContainer.new()
		flow.add_child(panel)
		var row := HBoxContainer.new()
		panel.add_child(row)
		var show_it := button(row, "%d" % (at + 1), func() -> void:
			track = at
			refresh(), "Edit the notes of this track")
		show_it.toggle_mode = true
		show_it.button_pressed = at == track
		var on := CheckBox.new()
		on.tooltip_text = "Heard or not"
		on.button_pressed = not each["off"]
		on.toggled.connect(func(now: bool) -> void:
			step()
			each["off"] = not now
			_roll.queue_redraw())
		row.add_child(on)
		var sound := picker(instruments, each["kind"], func(key: String) -> void:
			step()
			each["kind"] = key
			hear_note(66))
		sound.custom_minimum_size.x = 110 * unit
		row.add_child(sound)
		var loud := HSlider.new()
		loud.max_value = 1.0
		loud.step = 0.05
		loud.value = each["loud"]
		loud.tooltip_text = "Volume of this track"
		loud.custom_minimum_size.x = 60 * unit
		loud.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		loud.drag_started.connect(step)
		loud.value_changed.connect(func(value: float) -> void: each["loud"] = value)
		row.add_child(loud)
		button(row, "×", func() -> void:
			step()
			state["tracks"].remove_at(at)
			refresh(), "Remove this track")
	button(flow, "+ Track", func() -> void:
		step()
		state["tracks"].append({"kind": instruments[0]["key"] if instruments else "", "loud": 0.6, "off": false, "notes": []})
		track = state["tracks"].size() - 1
		refresh())
	button(flow, "Change instruments...", func() -> void: open_definitions("sound_kinds"), "Every kind of made sound can be an instrument")
	if state["tracks"]:
		for pair: Array in [["↑", 1], ["↓", -1], ["↑ octave", 12], ["↓ octave", -12]]:
			button(flow, pair[0], func() -> void: _shift(pair[1]), "All notes of this track higher or lower")


func _shift(by: int) -> void:
	step()
	for note: Array in state["tracks"][track]["notes"]:
		note[1] = clampi(note[1] + by, Roll.LOW, Roll.HIGH)
	_roll.queue_redraw()


func by_chance() -> void:
	step()
	state = start()
	track = 0
	_roll.remove_meta("placed")
	refresh()
	listen()


func listen() -> void:
	var made: AudioStreamWAV = await result()
	if is_visible_in_tree():
		ear.hear_stream(made, 0.6)


func hear_note(note: int) -> void:
	var kind: String = state["tracks"][track]["kind"]
	if not MadeLists.has(SoundLists.KINDS, kind):
		return
	var settings := Synth.kind(kind)
	settings["loop"] = false
	if MadeLists.value(SoundLists.KINDS, kind, "tunes") != "drum":
		settings["pitch"] = 440.0 * pow(2.0, (note - 69) / 12.0)
	ear.hear_stream(Synth.make(settings), 0.5)
