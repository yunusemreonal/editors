@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "Mixer" page: the volume of everything next to each other, with how loud each sound really is in the game.

const Source = preload("sound_source.gd")
const Ear = preload("ear.gd")
const Samples = preload("samples.gd")
## Decibels at the left end of the bars.
const QUIET := -50.0

var ear: Ear
var open := Callable()
var _box: VBoxContainer
var _bars := {}
var _past: Array[Dictionary] = []
var _back: Button
var _tour := 0
var _now: Label


func folder() -> String:
	return SoundDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is SoundDef


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "sound_channels"


func _build(into: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	into.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_box)


func refresh() -> void:
	if not is_node_ready():
		return
	_tour += 1
	clear(_box)
	_bars.clear()
	var row := HFlowContainer.new()
	_box.add_child(row)
	button(row, "Make them equally loud", even_out, "Changes the volume of every sound that is not music so that they are heard equally loud. A good start; then turn up what matters.")
	_back = button(row, "Undo", undo)
	_back.disabled = _past.is_empty()
	button(row, "▶ One after the other", tour)
	button(row, "■ Stop", func() -> void:
		_tour += 1
		ear.stop())
	_now = caption("")
	row.add_child(_now)
	for list: Dictionary in [SoundLists.CHANNELS, SoundLists.GROUPS]:
		if MadeLists.records(list).is_empty():
			continue
		label(_box, list["title"], "title")
		for key: String in MadeLists.records(list):
			slider_row(_box, MadeLists.title(list, key), MadeLists.value(list, key, "volume"), 0, 200, 1, "%", "Change this list in Definitions", _remember,
				func(value: float) -> void:
					_boxes().own_list(list).records[key]["volume"] = value
					_show_bars(),
				func() -> void: ResourceSaver.save(MadeLists.file(list["file"]), MadeLists.path_of(list["file"])))
	var by_channel := {}
	for key in keys():
		by_channel.get_or_add(read(key).channel_key(), []).append(key)
	for channel: String in MadeLists.records(SoundLists.CHANNELS):
		if not by_channel.has(channel):
			continue
		label(_box, "Sounds in \"%s\"" % MadeLists.title(SoundLists.CHANNELS, channel), "title")
		for key: String in by_channel[channel]:
			_sound_row(key)
	_show_bars()


func _sound_row(key: String) -> void:
	var sound: SoundDef = read(key)
	var row := HBoxContainer.new()
	_box.add_child(row)
	button(row, "▶", func() -> void: ear.hear(sound), "Listen").disabled = sound.streams().is_empty()
	var name := button(row, sound.name, func() -> void: open.call(key), "Open it")
	name.flat = true
	name.alignment = HORIZONTAL_ALIGNMENT_LEFT
	name.clip_text = true
	name.custom_minimum_size.x = 150 * unit
	var bar := ProgressBar.new()
	bar.min_value = QUIET
	bar.max_value = 0.0
	bar.step = 0.1
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(110, 14) * unit
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	_bars[key] = bar
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_stretch_ratio = 1.6
	row.add_child(side)
	var slider := slider_row(side, "", sound.volume, 0, 100, 1, "%", "", _remember, func(value: float) -> void:
		sound.volume = value
		_show_bars(), func() -> void: save(sound))
	slider.get_parent().get_parent().get_child(0).hide()


## How loud it is in the game: the file, its volume, its group, its channel.
static func heard(sound: SoundDef) -> float:
	var loudest := -80.0
	for file in sound.streams():
		loudest = maxf(loudest, Samples.loudness(file))
	return maxf(loudest + linear_to_db(maxf(Ear.loudness_of(sound), 0.0001)), -80.0)


func _show_bars() -> void:
	for key: String in _bars:
		var now := heard(read(key))
		_bars[key].value = now
		_bars[key].tooltip_text = "%.0f decibels" % now if now > -80.0 else "silent"


# --- Changes ------------------------------------------------------------------


func _state() -> Dictionary:
	var result := {"sounds": {}, "lists": {}}
	for key in keys():
		result["sounds"][key] = read(key).volume
	for list: Dictionary in [SoundLists.CHANNELS, SoundLists.GROUPS]:
		for key: String in MadeLists.records(list):
			result["lists"][[list["file"], key]] = MadeLists.value(list, key, "volume")
	return result


func _remember() -> void:
	_past.append(_state())
	_back.disabled = false


func undo() -> void:
	if _past.is_empty():
		return
	var before: Dictionary = _past.pop_back()
	for key: String in before["sounds"]:
		var sound: SoundDef = read(key)
		if sound and sound.volume != before["sounds"][key]:
			sound.volume = before["sounds"][key]
			save(sound)
	for list: Dictionary in [SoundLists.CHANNELS, SoundLists.GROUPS]:
		for key: String in MadeLists.records(list):
			var was: Variant = before["lists"].get([list["file"], key])
			if was != null and was != MadeLists.value(list, key, "volume"):
				var kept := _boxes().own_list(list)
				kept.records[key]["volume"] = was
				ResourceSaver.save(kept, kept.resource_path)
	refresh()


## All sounds become as loud as the middle one of them.
func even_out() -> void:
	var sounds: Array = Array(keys()).map(func(key: String) -> SoundDef: return read(key)).filter(func(sound: SoundDef) -> bool:
		return sound.when != SoundDef.When.MUSIC and heard(sound) > -80.0 and Ear.loudness_of(sound) > 0.0)
	if sounds.size() < 2:
		return
	_remember()
	var all := sounds.map(heard)
	all.sort()
	var goal: float = all[all.size() / 2]
	# A quiet file cannot go over 100%; then the others come down to it.
	for sound: SoundDef in sounds:
		goal = minf(goal, heard(sound) + linear_to_db(100.0 / sound.volume))
	for sound: SoundDef in sounds:
		sound.volume = clampf(roundf(sound.volume * db_to_linear(goal - heard(sound))), 1.0, 100.0)
		save(sound)
	refresh()


func tour() -> void:
	_tour += 1
	var mine := _tour
	for key in keys():
		var sound: SoundDef = read(key)
		if sound.streams().is_empty():
			continue
		_now.text = sound.name
		ear.hear(sound)
		await get_tree().create_timer(minf(sound.streams()[0].get_length(), 2.0) + 0.35).timeout
		if _tour != mine or not is_visible_in_tree():
			return
	_now.text = ""
