extends Node
## Plays the sounds of the game. Reachable from any code as "Sounds":
##     Sounds.play("train_leaves")            → plays once
##     Sounds.play_at("train_leaves", place)  → plays once at a place of the 2D world; further away it is quieter
##     Sounds.loop("machines", true / false)  → keeps playing until switched off
##     Sounds.stop("train_leaves")            → stops it wherever it plays
##     Sounds.music("war")                    → this music from now on; Sounds.music("") → the usual one again
##     Sounds.set_volume("Music", 50)         → 0 - 100, a channel of Sounds > Definitions
## Button, window, value, signal, scene and music sounds need no code; choose them in the Sounds screen of the editor.
## A key without a sound file is simply silent, so the code can ask for sounds that do not exist yet.
## How many at once, fades: sounds_at_once, music_fade, sound_gap in res://game/values.gd (if they are there).

const FOLDER := SoundDef.FOLDER
const When := SoundDef.When
## Seconds in which a repeated sound climbs higher.
const CLIMB_TIME := 1.0
const SILENT := -60.0

var _defs := {}
var _by_when := {}
var _voices: Array[AudioStreamPlayer] = []
var _loops := {}
var _last_time := {}
var _last_file := {}
var _last_value := {}
var _climbed := {}
var _stopped := {}
var _next_ambient := {}
var _music: AudioStreamPlayer
var _music_key := ""
var _wanted_music := ""
var _silence := 0.0
var _music_time := 0.0
var _scene := ""
var _game: Node
## Channel -> 0 - 100 from the player, and how much of it is left while another one is heard.
var _sliders := {}
var _ducked := {}
## Luck of its own, so that sounds do not change the luck of the game.
var _luck := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_luck.randomize()
	_game = get_node_or_null("/root/Game")
	for channel: String in MadeLists.records(SoundLists.CHANNELS):
		_make_channel(channel, [])
	_load()
	get_tree().node_added.connect(_on_node_added)
	for node in get_tree().root.find_children("*", "", true, false):
		_on_node_added(node)
	if _game and _game.has_signal("changed"):
		for key: String in _game.all_values():
			_last_value[key] = _game.get_value(key)
		_game.changed.connect(_on_value_changed)


## A number of res://game/values.gd, or what is usual if the project does not have it.
func _number(key: String, usual: float) -> float:
	var now: Variant = _game.get(key) if _game else null
	return float(now) if now is int or now is float else usual


func _load() -> void:
	_defs.clear()
	_by_when.clear()
	var found := MadeLists.things_in(FOLDER)
	for key: String in found:
		if found[key] is SoundDef:
			_defs[key] = found[key]
			_by_when.get_or_add(found[key].when, []).append(key)


# --- Channels -----------------------------------------------------------------


## A channel is a bus of the AudioServer. The one it goes through must exist before it.
func _make_channel(channel: String, before: Array) -> void:
	if channel in before:
		return
	var into: String = MadeLists.value(SoundLists.CHANNELS, channel, "into")
	if MadeLists.has(SoundLists.CHANNELS, into) and AudioServer.get_bus_index(into) < 0:
		_make_channel(into, before + [channel])
	if AudioServer.get_bus_index(channel) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, channel)
	else:
		return
	var index := AudioServer.get_bus_index(channel)
	if into and AudioServer.get_bus_index(into) in range(0, index):
		AudioServer.set_bus_send(index, into)
	var muffle: float = MadeLists.value(SoundLists.CHANNELS, channel, "muffle")
	if muffle > 0.0:
		var wall := AudioEffectLowPassFilter.new()
		wall.cutoff_hz = 12000.0 * pow(1.0 - muffle * 0.97, 2.0)
		AudioServer.add_bus_effect(index, wall)
	var room: float = MadeLists.value(SoundLists.CHANNELS, channel, "room")
	if room > 0.0:
		var walls := AudioEffectReverb.new()
		walls.room_size = lerpf(0.3, 1.0, room)
		walls.wet = room * 0.6
		AudioServer.add_bus_effect(index, walls)
	_apply_volume(channel)


## 0 - 100, for a slider of the player.
func set_volume(channel: String, percent: float) -> void:
	_sliders[channel] = clampf(percent, 0.0, 100.0)
	_apply_volume(channel)


func _apply_volume(channel: String) -> void:
	var index := AudioServer.get_bus_index(channel)
	if index < 0:
		return
	var all: float = _sliders.get(channel, 100.0) / 100.0 * float(MadeLists.value(SoundLists.CHANNELS, channel, "volume")) / 100.0 * _ducked.get(channel, 1.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(all))
	AudioServer.set_bus_mute(index, all <= 0.0)


## Channels that become quieter while something plays in another one.
func _duck(delta: float) -> void:
	for channel: String in MadeLists.records(SoundLists.CHANNELS):
		var by: float = MadeLists.value(SoundLists.CHANNELS, channel, "quieter")
		var other: String = MadeLists.value(SoundLists.CHANNELS, channel, "while")
		if by <= 0.0 or other == "":
			continue
		var heard := get_children().any(func(voice: Node) -> bool: return voice.get("playing") == true and voice.bus == other)
		var now: float = move_toward(_ducked.get(channel, 1.0), 1.0 - by / 100.0 if heard else 1.0, delta * 2.0)
		if now != _ducked.get(channel, 1.0):
			_ducked[channel] = now
			_apply_volume(channel)


# --- Playing ------------------------------------------------------------------


func _voice(channel: String) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	_set_channel(voice, channel)
	add_child(voice)
	return voice


func _set_channel(voice: Node, channel: String) -> void:
	voice.bus = channel
	voice.process_mode = Node.PROCESS_MODE_PAUSABLE if MadeLists.value(SoundLists.CHANNELS, channel, "pauses") else Node.PROCESS_MODE_INHERIT


## A voice that is free; null if too many are heard already.
func _free_voice(channel: String) -> AudioStreamPlayer:
	var most := int(MadeLists.value(SoundLists.CHANNELS, channel, "most"))
	if most > 0 and _voices.filter(func(voice: AudioStreamPlayer) -> bool: return voice.playing and voice.bus == channel).size() >= most:
		return null
	for voice in _voices:
		if not voice.playing:
			_set_channel(voice, channel)
			return voice
	if _voices.size() < int(_number("sounds_at_once", 16)):
		_voices.append(_voice(channel))
		return _voices.back()
	return null


## Is it silent now, although it has a file? Rest, chance, its question to the game, too many of it.
func _is_held(key: String, def: SoundDef) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	# The same sound twice in the same instant is only louder; keep a tiny gap.
	if now - _last_time.get(key, -1000.0) < maxf(def.rest, _number("sound_gap", 0.03)):
		return true
	if not _asks_holds(def) or def.chance < 100.0 and _luck.randf() * 100.0 >= def.chance:
		return true
	return def.most > 0 and _voices.filter(func(voice: AudioStreamPlayer) -> bool: return voice.playing and voice.get_meta("key", "") == key).size() >= def.most


func _asks_holds(def: SoundDef) -> bool:
	if def.asks == "" or _game == null:
		return true
	var now: Variant = _game.get_value(def.asks)
	return def.asks_holds(float(now)) if now is int or now is float or now is bool else false


## Plays the sound once. Does nothing if the key has no sound.
func play(key: String) -> void:
	var def: SoundDef = _defs.get(key)
	if def == null or def.streams().is_empty() or _is_held(key, def):
		return
	if def.delay > 0.0:
		_note(key)
		get_tree().create_timer(def.delay).timeout.connect(_play_late.bind(key, def, Time.get_ticks_msec()))
	else:
		_play_now(key, def)
		_note(key)


## Stopped before it began: silent.
func _play_late(key: String, def: SoundDef, asked: int) -> void:
	if _stopped.get(key, -1) < asked:
		_play_now(key, def)


func _play_now(key: String, def: SoundDef) -> void:
	var voice := _free_voice(def.channel_key())
	if voice:
		voice.set_meta("key", key)
		_start(voice, key, def)


func _note(key: String) -> void:
	_last_time[key] = Time.get_ticks_msec() / 1000.0


## Once, at a place of the 2D world. reach: how far it can be heard.
func play_at(key: String, place: Vector2, reach := 1000.0) -> void:
	var def: SoundDef = _defs.get(key)
	if def == null or def.streams().is_empty() or _is_held(key, def):
		return
	var voice := AudioStreamPlayer2D.new()
	_set_channel(voice, def.channel_key())
	voice.max_distance = reach
	voice.finished.connect(voice.queue_free)
	(get_tree().current_scene if get_tree().current_scene else self).add_child(voice)
	voice.global_position = place
	_start(voice, key, def)
	_note(key)


## Keeps playing until it is called with false or another scene opens. Can be called every frame.
func loop(key: String, on: bool) -> void:
	var voice: AudioStreamPlayer = _loops.get(key)
	var def: SoundDef = _defs.get(key)
	if not on:
		if voice and voice.playing and not voice.has_meta("ends"):
			_silence_voice(voice, def)
		return
	if voice and voice.playing and not voice.has_meta("ends"):
		return
	if def == null or def.streams().is_empty() or not _asks_holds(def):
		return
	if voice == null:
		voice = _voice(def.channel_key())
		# A file that does not repeat itself starts again.
		voice.finished.connect(func() -> void:
			if not voice.has_meta("ends") and _loops.get(key) == voice and _asks_holds(def):
				_start(voice, key, def))
		_loops[key] = voice
	_start(voice, key, def)


## Stops a sound wherever it plays.
func stop(key: String) -> void:
	_stopped[key] = Time.get_ticks_msec()
	for voice in _voices + _loops.values():
		if voice.playing and voice.get_meta("key", "") == key:
			_silence_voice(voice, _defs.get(key))


func _silence_voice(voice: AudioStreamPlayer, def: SoundDef) -> void:
	if def == null or def.fade_out <= 0.0:
		voice.stop()
		return
	voice.set_meta("ends", true)
	_fade(voice, SILENT, def.fade_out).tween_callback(voice.stop)


func _fade(voice: Node, to: float, seconds: float) -> Tween:
	if voice.has_meta("fade") and is_instance_valid(voice.get_meta("fade")):
		voice.get_meta("fade").kill()
	var tween := create_tween()
	voice.set_meta("fade", tween)
	tween.tween_property(voice, "volume_db", to, seconds)
	return tween


func _start(voice: Node, key: String, def: SoundDef, fade := 0.0) -> void:
	if voice.has_meta("fade") and is_instance_valid(voice.get_meta("fade")):
		voice.get_meta("fade").kill()
	voice.remove_meta("ends")
	voice.set_meta("key", key)
	voice.stream = _pick(key, def)
	voice.pitch_scale = maxf(def.pitch * (1.0 + _luck.randf_range(-def.variation, def.variation)) * _climb(key, def), 0.05)
	var full := linear_to_db(maxf(def.loudness(), 0.00001))
	voice.volume_db = full
	voice.play()
	fade = maxf(fade, def.fade_in)
	if fade > 0.0:
		voice.volume_db = SILENT
		_fade(voice, full, fade)


## Every time a little higher when it is heard again and again.
func _climb(key: String, def: SoundDef) -> float:
	if def.climb <= 0.0:
		return 1.0
	var again: bool = Time.get_ticks_msec() / 1000.0 - _last_time.get(key, -1000.0) < CLIMB_TIME
	_climbed[key] = mini(_climbed.get(key, 0) + 1, 12) if again else 0
	return pow(2.0, def.climb * _climbed[key] / 12.0)


## One of the files: the next one, or by chance but not the same one twice in a row.
func _pick(key: String, def: SoundDef) -> AudioStream:
	var files := def.streams()
	if files.is_empty():
		return null
	if def.in_turn:
		_last_file[key] = files[(files.find(_last_file.get(key)) + 1) % files.size()]
		return _last_file[key]
	if files.size() > 1:
		files.erase(_last_file.get(key))
	_last_file[key] = files[_luck.randi_range(0, files.size() - 1)]
	return _last_file[key]


# --- Sounds that need no code -------------------------------------------------


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		if not node.pressed.is_connected(_on_button):
			node.pressed.connect(_on_button.bind(node, When.BUTTON))
			if _by_when.has(When.HOVER):
				node.mouse_entered.connect(func() -> void:
					if not node.disabled:
						_on_button(node, When.HOVER))
	elif node is Control and node.has_signal("opened") and node.has_signal("closed"):
		if not node.has_meta("sounds_here"):
			node.set_meta("sounds_here", true)
			node.connect("opened", func(..._sent: Array) -> void: _play_all(When.WINDOW_OPENS))
			node.connect("closed", func(..._sent: Array) -> void: _play_all(When.WINDOW_CLOSES))
	for key: String in _by_when.get(When.SIGNAL, []):
		var def: SoundDef = _defs[key]
		if def.node == str(node.name) and node.has_signal(def.signal_name) and not node.has_meta("sound_" + key):
			node.set_meta("sound_" + key, true)
			node.connect(def.signal_name, func(...sent: Array) -> void:
				if def.sends == "" or sent and str(sent[0]) == def.sends:
					play(key))


func _play_all(when: int) -> void:
	for key: String in _by_when.get(when, []):
		play(key)


## A sound made for this button comes before the sound of all buttons.
func _on_button(button: Node, when: int) -> void:
	var general := []
	var own := []
	for key: String in _by_when.get(when, []):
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
	if not (before is int or before is float) or before == value:
		return
	for sound: String in _by_when.get(When.VALUE_UP if value > before else When.VALUE_DOWN, []):
		if _defs[sound].value == key:
			play(sound)
	for sound: String in _by_when.get(When.VALUE_OVER, []) + _by_when.get(When.VALUE_UNDER, []):
		var def: SoundDef = _defs[sound]
		if def.value == key and (before < def.limit and value >= def.limit if def.when == When.VALUE_OVER else before >= def.limit and value < def.limit):
			play(sound)


# --- Every frame: scenes, "again and again", music ----------------------------


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	var file := scene.scene_file_path if scene else ""
	if file != _scene:
		_scene = file
		for key: String in _loops:
			_loops[key].stop()
		_next_ambient.clear()
		for key: String in _by_when.get(When.SCENE, []):
			if _is_here(_defs[key]):
				play(key)
	_play_ambient(delta)
	_play_music(delta)
	_duck(delta)


func _is_here(def: SoundDef) -> bool:
	return def.scene == "" or def.scene_path() == _scene


func _play_ambient(delta: float) -> void:
	for key: String in _by_when.get(When.AMBIENT, []):
		var def: SoundDef = _defs[key]
		if not _is_here(def):
			continue
		if not _next_ambient.has(key):
			_next_ambient[key] = _wait_of(def)
		_next_ambient[key] -= delta
		if _next_ambient[key] <= 0.0:
			_next_ambient[key] = _wait_of(def)
			play(key)


func _wait_of(def: SoundDef) -> float:
	return maxf(_luck.randf_range(minf(def.every, def.every_most), maxf(def.every, def.every_most)), 0.1)


## This music from now on, whatever the scene is; "" lets the scene decide again.
func music(key: String) -> void:
	_wanted_music = key


## Music of this scene; if there is none, the music that plays everywhere. One with a question to the game comes first.
func _music_for() -> String:
	if _defs.has(_wanted_music):
		return _wanted_music
	var best := ""
	var points := -1
	for key: String in _by_when.get(When.MUSIC, []):
		var def: SoundDef = _defs[key]
		if def.streams().is_empty() or not _is_here(def) or not _asks_holds(def):
			continue
		var now := (2 if def.scene else 0) + (1 if def.asks else 0)
		# Of two that fit equally the first one of a scene and the last one for everywhere play.
		if now > points or now == points and def.scene == "":
			best = key
			points = now
	return best


func _play_music(delta: float) -> void:
	var wanted := _music_for()
	_music_time += delta
	if wanted == _music_key:
		if wanted == "":
			return
		var def: SoundDef = _defs[wanted]
		if _music and _music.playing and not (def.change_after > 0.0 and _music_time >= def.change_after):
			_silence = def.gap
			return
		if _music and _music.playing == false or _music == null:
			_silence -= delta
			if _silence > 0.0:
				return
	_change_music(wanted)


func _change_music(key: String) -> void:
	var fade := _number("music_fade", 1.5)
	_music_key = key
	_music_time = 0.0
	if _music and _music.playing:
		_fade(_music, SILENT, maxf(fade, 0.01)).tween_callback(_music.queue_free)
	elif _music:
		_music.queue_free()
	_music = null
	var def: SoundDef = _defs.get(key)
	if def == null or def.streams().is_empty():
		return
	_silence = def.gap
	_music = _voice(def.channel_key())
	_start(_music, key, def, fade)
