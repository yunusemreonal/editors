extends Node
## Plays the sounds of the game. Reachable from any code as "Sounds":
##     Sounds.play("train_leaves")            → plays once
##     Sounds.loop("machines", true / false)  → keeps playing until switched off
##     Sounds.set_volume("Music", 50)         → 0 - 100
## Button, window, value and music sounds need no code; choose them in the Sounds screen of the editor.
## A key without a sound file is simply silent, so the code can ask for sounds that do not exist yet.

const FOLDER := "res://sounds/"
const EFFECTS := "Sound"
const MUSIC := "Music"
## How many sounds can be heard at the same time.
const VOICES := 16
## Seconds for one piece of music to fade into the next.
const FADE := 1.5
const When := SoundDef.When

var _defs := {}
var _by_when := {}
var _voices: Array[AudioStreamPlayer] = []
var _loops := {}
var _last_time := {}
var _last_file := {}
var _last_value := {}
var _music: AudioStreamPlayer
var _music_key := ""
var _scene := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in [EFFECTS, MUSIC]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_load()
	for i in VOICES:
		_voices.append(_voice(EFFECTS))
	get_tree().node_added.connect(_on_node_added)
	for node in get_tree().root.find_children("*", "", true, false):
		_on_node_added(node)
	var game := get_node_or_null("/root/Game")
	if game and game.has_signal("changed"):
		game.changed.connect(_on_value_changed)


func _load() -> void:
	_defs.clear()
	_by_when.clear()
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file in ResourceLoader.list_directory(FOLDER):
		if not file.ends_with(".tres"):
			continue
		var def := load(FOLDER + file) as SoundDef
		if def:
			_defs[file.get_basename()] = def
			_by_when.get_or_add(def.when, []).append(file.get_basename())


func _voice(bus: String) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.bus = bus
	add_child(voice)
	return voice


# --- Playing ------------------------------------------------------------------


## Plays the sound once. Does nothing if the key has no sound.
func play(key: String) -> void:
	var def: SoundDef = _defs.get(key)
	var stream := _pick(key, def)
	if stream == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	# The same sound twice in the same instant is only louder; keep a tiny gap.
	if now - _last_time.get(key, -1000.0) < maxf(def.rest, 0.03):
		return
	_last_time[key] = now
	for voice in _voices:
		if not voice.playing:
			_start(voice, def, stream)
			return


## Keeps playing while on is true. Can be called every frame.
func loop(key: String, on: bool) -> void:
	var voice: AudioStreamPlayer = _loops.get(key)
	if not on:
		if voice and voice.playing:
			voice.stop()
		return
	if voice and voice.playing:
		return
	var def: SoundDef = _defs.get(key)
	var stream := _pick(key, def)
	if stream == null:
		return
	if voice == null:
		voice = _voice(EFFECTS)
		_loops[key] = voice
	_start(voice, def, stream)


func _start(voice: AudioStreamPlayer, def: SoundDef, stream: AudioStream) -> void:
	voice.stream = stream
	voice.volume_db = linear_to_db(def.volume / 100.0)
	voice.pitch_scale = maxf(def.pitch * (1.0 + randf_range(-def.variation, def.variation)), 0.05)
	voice.play()


## One of the files; not the same one twice in a row.
func _pick(key: String, def: SoundDef) -> AudioStream:
	if def == null:
		return null
	var files := def.files.filter(func(file: AudioStream) -> bool: return file != null)
	if files.is_empty():
		return null
	if files.size() > 1:
		files.erase(_last_file.get(key))
	_last_file[key] = files.pick_random()
	return _last_file[key]


## bus: "Sound" or "Music", percent: 0 - 100.
func set_volume(bus: String, percent: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(clampf(percent, 0.0, 100.0) / 100.0))
	AudioServer.set_bus_mute(index, percent <= 0.0)


# --- Sounds that need no code -------------------------------------------------


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		if not node.pressed.is_connected(_on_button):
			node.pressed.connect(_on_button.bind(node))
	elif node is Control and node.has_signal("opened") and node.has_signal("closed"):
		if not node.is_connected("opened", _play_all):
			_on_signal(node, "opened", When.WINDOW_OPENS)
			_on_signal(node, "closed", When.WINDOW_CLOSES)


## Some windows send something along with the signal (the info box: its province); it is not needed here.
func _on_signal(node: Node, key: String, when: int) -> void:
	for info in node.get_signal_list():
		if info["name"] == key:
			var extra: int = info["args"].size()
			var action := _play_all.bind(when)
			node.connect(key, action.unbind(extra) if extra else action)
			return


func _play_all(when: int) -> void:
	for key: String in _by_when.get(when, []):
		play(key)


## A sound made for this button comes before the sound of all buttons.
func _on_button(button: Node) -> void:
	var general := []
	var own := []
	for key: String in _by_when.get(When.BUTTON, []):
		var names := Array(_defs[key].buttons.split(",", false)).map(func(text: String) -> String: return text.strip_edges())
		if names.is_empty():
			general.append(key)
		elif names.has(str(button.name)):
			own.append(key)
	for key: String in own if own else general:
		play(key)


func _on_value_changed(key: String, value: Variant) -> void:
	if not (value is int or value is float):
		return
	var before: Variant = _last_value.get(key)
	_last_value[key] = value
	if before == null or before == value:
		return
	for sound: String in _by_when.get(When.VALUE_UP if value > before else When.VALUE_DOWN, []):
		if _defs[sound].value == key:
			play(sound)


# --- Music --------------------------------------------------------------------


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	var file := scene.scene_file_path if scene else ""
	if file != _scene:
		_scene = file
		for key: String in _loops:
			_loops[key].stop()
	var wanted := _music_for(_scene)
	if wanted != _music_key or (wanted and (_music == null or not _music.playing)):
		_play_music(wanted)


## Music of this scene; if there is none, the music that plays everywhere.
func _music_for(file: String) -> String:
	var everywhere := ""
	for key: String in _by_when.get(When.MUSIC, []):
		var def: SoundDef = _defs[key]
		if def.files.all(func(stream: AudioStream) -> bool: return stream == null):
			continue
		var place := def.scene
		if place.begins_with("uid://"):
			place = ResourceUID.uid_to_path(place)
		if place == "":
			everywhere = key
		elif place == file:
			return key
	return everywhere


func _play_music(key: String) -> void:
	_music_key = key
	if _music and _music.playing:
		var old := _music
		var fade_out := create_tween()
		fade_out.tween_property(old, "volume_db", -50.0, FADE)
		fade_out.tween_callback(old.queue_free)
	elif _music:
		_music.queue_free()
	_music = null
	var def: SoundDef = _defs.get(key)
	var stream := _pick(key, def)
	if stream == null:
		return
	_music = _voice(MUSIC)
	_start(_music, def, stream)
	var full := _music.volume_db
	_music.volume_db = -50.0
	create_tween().tween_property(_music, "volume_db", full, FADE)
