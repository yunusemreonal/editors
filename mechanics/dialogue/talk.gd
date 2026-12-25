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

const FOLDER := "res://dialogue/"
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
var _layer: CanvasLayer
var _box: TalkBox


func _ready() -> void:
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in ResourceLoader.list_directory(FOLDER):
			var def := load(FOLDER + file) as TalkDef if file.ends_with(".tres") else null
			if def:
				_talks[file.get_basename()] = def
	if OS.has_environment(TRY):
		await get_tree().create_timer(0.4).timeout
		start(OS.get_environment(TRY))


## What conditions look at. null: there is no such value.
##     "money"        a variable of res://game/values.gd
##     "item:flower"  how many the player carries (Game.bag)
##     "seen:talk"    has that conversation been had?
func read(key: String) -> Variant:
	if key.begins_with(ValueList.SEEN):
		return seen.has(key.trim_prefix(ValueList.SEEN))
	if key.begins_with(ValueList.ITEM):
		return int(Game.get_value("bag", {}).get(key.trim_prefix(ValueList.ITEM), 0))
	return Game.get_value(key, null)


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
	return def != null and not (def.once and seen.has(key)) and ValueCheck.all_hold(def.checks, read)


## The conversation this character would have now: highest priority, then the one that waited longest. "" if none.
func best(who: String) -> String:
	var found := ""
	for key in _talks:
		if who == "" or _talks[key].who != who or not fits(key):
			continue
		if found == "" or _talks[key].priority > _talks[found].priority \
				or _talks[key].priority == _talks[found].priority and _last.get(key, -1) < _last.get(found, -1):
			found = key
	return found


func has_news(who: String) -> bool:
	var key := best(who)
	return key != "" and not seen.has(key)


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
	_box = load(BOX).instantiate()
	if _box.theme == null and ResourceLoader.exists(THEME):
		_box.theme = load(THEME)
	_box.finished.connect(_on_finished.bind(key))
	_layer.add_child(_box)
	_box.play(TalkRunner.new(def, read, write))


func _on_finished(key: String) -> void:
	_layer.queue_free()
	if key:
		seen[key] = seen.get(key, 0) + 1
		_turn += 1
		_last[key] = _turn
	running = false
	ended.emit(key)


## For the save: Game.save_game(1, {"talk": Talk.save_data()})
func save_data() -> Dictionary:
	return {"seen": seen.duplicate(), "last": _last.duplicate(), "turn": _turn}


func load_data(data: Dictionary) -> void:
	seen = data.get("seen", {}).duplicate()
	_last = data.get("last", {}).duplicate()
	_turn = int(data.get("turn", 0))
