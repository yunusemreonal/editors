@tool
extends "making_page.gd"
## The "Cut a file" page: a piece of a recorded sound, faded, faster, backwards... becomes a new file. The recording stays as it is.
## state: see Samples.start()

const Samples = preload("samples.gd")

var _box: VBoxContainer
var _wave: WaveView
var _new_wave: WaveView
var _samples := PackedVector2Array()
var _read := ""


func inside(file: AudioStream) -> Dictionary:
	if file.has_meta(Samples.META):
		return file.get_meta(Samples.META).duplicate()
	return Samples.start(file.resource_path, file.get_length())


func is_made_here(file: AudioStream) -> bool:
	return file.has_meta(Samples.META) and super(file)


## The file it is cut from must stay.
func keep() -> bool:
	if Ear.FILES + plain(file_name) + ".res" == state.get("file", ""):
		say("This is the name of the whole file; type a different one.")
		return false
	return await super()


func result() -> AudioStreamWAV:
	return Samples.cut(_samples, state) if _samples else null


func _build(into: Control) -> void:
	_box = scrolling(into)


func use(path: String) -> void:
	if ResourceLoader.exists(path):
		take(load(path), moment)
		refresh()


func refresh() -> void:
	if not is_node_ready():
		return
	clear(_box)
	label(_box, "Take a piece out of a sound file", "title")
	var files: Array[Dictionary] = [{"key": "", "title": "(choose a file, or drag one here)", "group": ""}]
	for path in Ear.all_files():
		files.append({"key": path, "title": path.get_file(), "group": path.get_base_dir().trim_prefix("res://")})
	var from: String = state.get("file", "")
	titled(_box, "File", picker(files, from, use))
	_box.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return not Ear.dropped(data).is_empty(),
		func(_at: Vector2, data: Variant) -> void: use(Ear.dropped(data)[0].resource_path))
	if from == "" or not ResourceLoader.exists(from):
		_samples.clear()
		_read = ""
		label(_box, "Wind from a long recording, one step out of a walk, a sound without the silence before it. The file itself is not changed.", "dim")
		return
	var whole: AudioStream = load(from)
	if _read != from:
		_samples = Samples.of(whole)
		_read = from
	_wave = WaveView.new()
	_wave.ear = ear
	_wave.cuts = true
	_wave.tooltip_text = "Drag the two yellow lines."
	_wave.from = state["from"]
	_wave.to = state["to"]
	_wave.chosen.connect(func(first: float, last: float) -> void:
		step()
		state["from"] = first
		state["to"] = last
		_changed())
	_box.add_child(_wave)
	_wave.custom_minimum_size.y = 120 * unit
	_wave.show_stream(whole, _samples)
	var row := HFlowContainer.new()
	_box.add_child(row)
	button(row, "▶ Whole file", func() -> void: ear.hear_stream(whole))
	button(row, "Cut off the silence", func() -> void:
		var there := Samples.without_silence(_samples)
		step()
		state["from"] = there.x
		state["to"] = there.y
		_changed(), "Finds where the sound begins and ends")
	button(row, "All of it", func() -> void:
		step()
		state["from"] = 0.0
		state["to"] = minf(_wave.length, Samples.LONGEST)
		_changed())
	steps_row(row)
	for pair: Array in [["from", "From"], ["to", "To"]]:
		slider_row(_box, pair[1], state[pair[0]], 0.0, _wave.length, 0.001, " s", "", step, func(value: float) -> void:
			state[pair[0]] = value
			_wave.set(pair[0], value)
			_wave.queue_redraw(), _show_result)
	label(_box, "What becomes of it", "title")
	for key: String in Samples.SLIDERS:
		var info: Array = Samples.SLIDERS[key]
		slider_row(_box, info[0], state[key], info[1], info[2], info[3], info[5], info[6], step, func(value: float) -> void: state[key] = value, _show_result)
	var ticks := HFlowContainer.new()
	_box.add_child(ticks)
	for pair: Array in [["backwards", "Backwards"], ["loop", "Keeps going (for Sounds.loop)"], ["as_loud", "As loud as possible"]]:
		var tick := CheckBox.new()
		tick.text = pair[1]
		tick.button_pressed = state[pair[0]]
		tick.toggled.connect(func(on: bool) -> void:
			step()
			state[pair[0]] = on
			_changed())
		ticks.add_child(tick)
	_new_wave = WaveView.new()
	_new_wave.ear = ear
	_new_wave.clicked.connect(listen)
	_box.add_child(_new_wave)
	var last := HFlowContainer.new()
	_box.add_child(last)
	button(last, "▶ Listen", listen)
	button(last, "■ Stop", func() -> void: ear.stop())
	save_row(_box)
	_new_wave.show_stream(result())


func _changed() -> void:
	refresh()
	listen()


func _show_result() -> void:
	listen()


func listen() -> void:
	var made := result()
	if made:
		_new_wave.show_stream(made)
		ear.hear_stream(made)
