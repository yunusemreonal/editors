extends Node
## Conversations. Reachable from any code as "Talk":
##     Talk.with("tom")        → has the conversation that fits now; false if Tom has nothing to say
##     Talk.start("tom_first") → starts that one
##     Talk.running            → is there a conversation now? (the player should not walk)
##     Talk.say([["tom", "happy", "Hello!"]])            → only these words: [character, mood, words]
##     var answer: int = await Talk.ask("Sleep?", ["Yes", "No"])   → 0 or 1
##     Talk.has_news("tom")    → has Tom something to say that was not said before?
## Conversations are files in res://dialogue/, written in the Talks screen of the editor.

signal started(key: String)
signal ended(key: String)

const FOLDER := TalkDef.FOLDER
## The window. It is an ordinary scene: change its look there.
const BOX := "res://mechanics/dialogue/talk_box.tscn"
const THEME := "res://ui/theme.tres"
## Set by "Try in the game" of the Talks screen.
const TRY := "TRY_TALK"

var running := false
## Conversation -> how many times it was had. Goes into the save (save_data).
var seen := {}

var _talks: Dictionary[String, TalkDef] = {}
## Conversation -> turn it was last had; the one that waited longest comes first.
var _last := {}
var _turn := 0
## Conversation -> day it was last had.
var _days := {}
## Conversation -> day it last began by itself.
var _began := {}
## Ways taken in turn, answers that are gone.
var _memory := {}
var _since := 0.0
var _slept := false
var _layer: CanvasLayer
var _box: TalkBox


func _ready() -> void:
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in ResourceLoader.list_directory(FOLDER):
			var def := load(FOLDER + file) as TalkDef if file.ends_with(".tres") else null
			if def:
				_talks[file.get_basename()] = def
	(func() -> void: Clock.slept.connect(func() -> void: _slept = true)).call_deferred()
	if OS.has_environment(TRY):
		await get_tree().create_timer(0.4).timeout
		start(OS.get_environment(TRY))


## Conversations that begin without being asked for: near a character, as soon as they are possible, in the morning.
func _process(delta: float) -> void:
	_since += delta
	if running or _since < 0.25:
		return
	_since = 0.0
	var scene := get_tree().get_first_node_in_group(Villagers.GROUP)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if scene == null or player == null:
		return
	var found := ""
	for key in _talks:
		var def := _talks[key]
		var when := def.when()
		if when in ["talk", "code"] or _began.get(key, 0) == Game.day or when == "morning" and not _slept or not fits(key):
			continue
		if when == "near":
			var speaker: Node2D = scene.find(def.who)
			if speaker == null or not speaker.can("talk") or speaker.global_position.distance_to(player.global_position) > float(MadeLists.value(TalkLists.BEGINS, def.begins, "far")):
				continue
		if found == "" or def.worth() > _talks[found].worth():
			found = key
	_slept = false
	if found:
		_began[found] = Game.day
		start(found)


## What conditions look at. null: there is no such value.
##     "money"        a variable of res://game/values.gd
##     "item:flower"  how many the player carries (Game.bag)
##     "seen:talk"    has that conversation been had? "times:talk": how often
##     "now:season"   also now:weekday, now:part, now:date, now:season_day, now:year
##     "level:mira"   what she thinks of the player; "place:mira", "way:mira", "talked:mira", "gift:mira"
func read(key: String) -> Variant:
	var name_of := key.get_slice(":", 1)
	match key.get_slice(":", 0) if key.contains(":") else "":
		"":
			return Game.get_value(key, null)
		"seen":
			return seen.has(name_of)
		"times":
			return int(seen.get(name_of, 0))
		"item":
			return int(Game.get_value("bag", {}).get(name_of, 0))
		"now":
			var today := Clock.today()
			return today["dates"] if name_of == "date" else today.get(name_of)
		"level":
			return People.level_key(name_of)
		"place":
			return People.place_of(name_of)
		"way":
			return People.way_of(name_of)
		"talked":
			return People.talked.has(name_of)
		"gift":
			return int(People.gifts.get(name_of, 0)) > 0
	return null


## Changes a variable of the game or how many of an item the player carries.
func write(key: String, value: Variant) -> void:
	if key.begins_with(ValueList.ITEM) and Game.has_value("bag"):
		Game.get_value("bag")[key.trim_prefix(ValueList.ITEM)] = maxi(int(value), 0)
	elif Game.has_value(key):
		Game.set_value(key, value)
	else:
		push_error("There is no value named \"%s\" in res://game/values.gd." % key)


func def_of(key: String) -> TalkDef:
	return _talks.get(key)


## Can this conversation be had now?
func fits(key: String) -> bool:
	var def: TalkDef = _talks.get(key)
	if def == null:
		return false
	var times := int(MadeLists.value(TalkLists.REPEATS, def.repeat, "times")) if def.repeat else 0
	var days := int(MadeLists.value(TalkLists.REPEATS, def.repeat, "days")) if def.repeat else 0
	if times > 0 and int(seen.get(key, 0)) >= times or days > 0 and _days.has(key) and Game.day - int(_days[key]) < days:
		return false
	return ValueCheck.all_hold(def.checks, read)


## The conversation this character would have now: highest priority, then the one that waited longest. "" if none.
func best(who: String) -> String:
	var found := ""
	for key in _talks:
		if who == "" or _talks[key].who != who or not _talks[key].when() in ["talk", "near"] or not fits(key):
			continue
		if found == "" or _talks[key].worth() > _talks[found].worth() \
				or _talks[key].worth() == _talks[found].worth() and _last.get(key, -1) < _last.get(found, -1):
			found = key
	return found


func has_news(who: String) -> bool:
	var key := best(who)
	return key != "" and not seen.has(key)


## {text, color} of the mark over somebody with news; empty if there is none.
func mark(who: String) -> Dictionary:
	if not has_news(who):
		return {}
	var kind: String = _talks[best(who)].kind
	return {"text": MadeLists.value(TalkLists.KINDS, kind, "mark") if kind else CharacterLists.text("mark"), "color": MadeLists.value(TalkLists.KINDS, kind, "mark_color")}


func with(who: String) -> bool:
	var key := best(who)
	return key != "" and start(key)


func start(key: String) -> bool:
	if running:
		return false
	if not _talks.has(key):
		push_error("Conversation: there is no file %s%s.tres." % [FOLDER, key])
		return false
	_open(_talks[key], key)
	return true


## Words that are in no file. lines: [[character, mood, words], ...]
func say(lines: Array) -> bool:
	if running:
		return false
	_open(_made(lines, []), "")
	return true


## A question with answers; returns the number of the chosen one, -1 if there is a conversation already.
func ask(question: String, answers: PackedStringArray, who := "", mood := "normal") -> int:
	if running:
		return -1
	var def := _made([[who, mood, question]], answers)
	_open(def, "")
	var chosen: TalkAnswer = await _box.chosen
	return def.blocks[0].answers.find(chosen)


func _made(lines: Array, answers: PackedStringArray) -> TalkDef:
	var def := TalkDef.new()
	var block := TalkBlock.new()
	block.id = "b1"
	def.start = block.id
	def.blocks.append(block)
	for words: Array in lines:
		var line := TalkLine.new()
		line.who = words[0]
		line.mood = words[1]
		line.text = words[2]
		block.lines.append(line)
	for text in answers:
		var answer := TalkAnswer.new()
		answer.text = text
		block.answers.append(answer)
	return def


## key: "" if it is in no file; then it is not remembered.
func _open(def: TalkDef, key: String) -> void:
	running = true
	started.emit(key)
	_layer = CanvasLayer.new()
	_layer.layer = 50
	add_child(_layer)
	var runner := TalkRunner.new(def, read, write, "", _memory, def_of)
	_box = scene_for(runner).instantiate()
	if _box.theme == null and ResourceLoader.exists(THEME):
		_box.theme = load(THEME)
	_box.finished.connect(_on_finished.bind(key))
	_layer.add_child(_box)
	_box.play(runner)


## The window for a conversation: the usual one, or the one its look names.
static func scene_for(runner: TalkRunner) -> PackedScene:
	var other: Variant = MadeLists.value(TalkLists.LOOKS, runner.look(), "scene")
	return other if other is PackedScene else load(BOX)


func _on_finished(key: String) -> void:
	var also := _box.runner.also
	_layer.queue_free()
	for had: String in (Array(also) + [key] if key else []):
		seen[had] = int(seen.get(had, 0)) + 1
		_turn += 1
		_last[had] = _turn
		_days[had] = Game.day
	running = false
	ended.emit(key)


## For the save: Game.save_game(1, {"talk": Talk.save_data()})
func save_data() -> Dictionary:
	return {"seen": seen.duplicate(), "last": _last.duplicate(), "turn": _turn, "days": _days.duplicate(), "began": _began.duplicate(), "memory": _memory.duplicate()}


func load_data(data: Dictionary) -> void:
	seen = data.get("seen", {}).duplicate()
	_last = data.get("last", {}).duplicate()
	_turn = int(data.get("turn", 0))
	_days = data.get("days", {}).duplicate()
	_began = data.get("began", {}).duplicate()
	_memory = data.get("memory", {}).duplicate()
