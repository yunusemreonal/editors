@tool
class_name TalkRunner
extends RefCounted
## Walks through a conversation; shows nothing itself. The game and the Talks screen both use it, so they always agree.

## key -> value now
var read: Callable
## key, new value
var write: Callable
## key -> TalkDef, for boxes that go to another conversation.
var find_talk := Callable()
## What is remembered for the next time: ways taken in turn, answers that are gone.
var memory := {}

var def: TalkDef
var block: TalkBlock
var line: TalkLine
var done := false
## Other conversations this one went through.
var also := PackedStringArray()

## Lines of this box whose conditions hold.
var _lines: Array[TalkLine] = []
var _at := 0
## Boxes passed without anything to show; a circle of such boxes would never end.
var _silent := 0
## Conversations to come back to: [conversation, box]
var _back: Array[Array] = []


func _init(new_def: TalkDef, new_read: Callable, new_write: Callable, from := "", new_memory := {}, new_find := Callable()) -> void:
	def = new_def
	read = new_read
	write = new_write
	memory = new_memory
	find_talk = new_find
	_enter(from if from else def.start)


## The next line, or the next box. Does nothing while an answer is awaited.
func advance() -> void:
	if done or awaits_answer():
		return
	_at += 1
	_show()


## Is this the last line, with answers to choose from?
func awaits_answer() -> bool:
	return not done and _at >= _lines.size() - 1 and block.answers.any(is_open)


func is_open(answer: TalkAnswer) -> bool:
	return not (answer.once and memory.has(_mark(answer.text))) and ValueCheck.all_hold(answer.checks, read)


## Answers to show now: the open ones, and the locked ones that want to be seen.
func answers() -> Array[TalkAnswer]:
	var result: Array[TalkAnswer] = []
	if awaits_answer():
		for answer in block.answers:
			if is_open(answer) or answer.show_locked and not (answer.once and memory.has(_mark(answer.text))):
				result.append(answer)
	return result


func choose(answer: TalkAnswer) -> void:
	if awaits_answer() and is_open(answer):
		_silent = 0
		if answer.once:
			memory[_mark(answer.text)] = 1
		_apply(answer.changes)
		_enter(answer.next)


## The player took too long to answer.
func time_up() -> void:
	if awaits_answer():
		_silent = 0
		_enter(block.next)


## Key of TalkLists.LOOKS for the line shown now.
func look() -> String:
	var asked := []
	if block:
		asked.append(block.look)
		asked.append(MadeLists.value(TalkLists.BOXES, block.kind, "look"))
	asked.append(def.look)
	if def.kind:
		asked.append(MadeLists.value(TalkLists.KINDS, def.kind, "look"))
	var speaker := CharacterDef.read(line.who) if line else null
	if speaker:
		asked.append(speaker.look)
	for key: Variant in asked:
		if key and MadeLists.has(TalkLists.LOOKS, key):
			return key
	return TalkLists.first_of(TalkLists.LOOKS)


func _mark(what: String) -> String:
	return "%s/%s/%s" % [def.id(), block.id, what]


func _enter(key: String) -> void:
	_silent += 1
	if _silent > 100:
		push_error("Conversation \"%s\" goes round in a circle without saying anything." % def.name)
		_back.clear()
		key = ""
	block = def.block(key)
	line = null
	if block == null:
		if _back:
			var place: Array = _back.pop_back()
			def = place[0]
			_enter(place[1])
			return
		done = true
		return
	_apply(block.changes)
	match block.does():
		"check":
			for way in block.answers:
				if is_open(way):
					_take(way)
					return
			_enter(block.next)
		"chance":
			var open := block.answers.filter(is_open)
			var all: float = open.reduce(func(sum: float, way: TalkAnswer) -> float: return sum + way.weight, 0.0)
			var at := randf() * all
			for way: TalkAnswer in open:
				at -= way.weight
				if at < 0.0:
					_take(way)
					return
			_enter(block.next)
		"turns":
			var open := block.answers.filter(is_open)
			if open.is_empty():
				_enter(block.next)
				return
			var turn := int(memory.get(_mark("turn"), 0))
			memory[_mark("turn")] = turn + 1
			_take(open[turn % open.size()])
		"change":
			_enter(block.next)
		"other":
			var to: TalkDef = find_talk.call(block.other) if find_talk.is_valid() else null
			if to == null:
				_enter(block.next)
				return
			also.append(block.other)
			_back.append([def, block.next])
			def = to
			_enter(def.start)
		_:
			_lines.assign(block.lines.filter(func(each: TalkLine) -> bool: return ValueCheck.all_hold(each.checks, read)))
			_at = 0
			_show()


func _take(way: TalkAnswer) -> void:
	if way.once:
		memory[_mark(way.text)] = 1
	_apply(way.changes)
	_enter(way.next)


func _show() -> void:
	if _at < _lines.size():
		line = _lines[_at]
		_silent = 0
	elif not awaits_answer():
		_enter(block.next)


func _apply(changes: Array[ValueChange]) -> void:
	for change in changes:
		if change and change.value:
			write.call(change.value, change.applied(read.call(change.value), read))


## Puts the values of the game in the place of {money}. {raining?wet:dry} gives one of two texts.
## Also the own words of Talks > Definitions. A name that is nothing of these stays as it is.
static func fill(text: String, new_read: Callable, depth := 0) -> String:
	var result := ""
	var rest := text
	while rest.contains("{"):
		var from := rest.find("{")
		var to := rest.find("}", from)
		if to < 0:
			break
		var inner := rest.substr(from + 1, to - from - 1)
		result += rest.left(from)
		var ask := inner.find("?")
		var key := inner.left(ask) if ask > 0 else inner
		var value: Variant = new_read.call(key) if is_name(key) else null
		if ask > 0 and value != null:
			var parts := inner.substr(ask + 1).split(":", true, 1)
			result += parts[0] if _is_true(value) else parts[1] if parts.size() > 1 else ""
		elif value != null:
			result += shown(key, value)
		elif MadeLists.has(TalkLists.WORDS, key):
			# Words can hold other words; two that hold each other would never end.
			result += fill(str(MadeLists.value(TalkLists.WORDS, key, "text")), new_read, depth + 1) if depth < 5 else key
		else:
			result += "{%s}" % inner
		rest = rest.substr(to + 1)
	return result + rest


## Can this be the name of a value: "money", "item:flower"?
static func is_name(key: String) -> bool:
	return key.is_valid_ascii_identifier() or key.get_slice_count(":") == 2 and key.get_slice(":", 0).is_valid_ascii_identifier() and key.get_slice(":", 1).is_valid_ascii_identifier()


static func _is_true(value: Variant) -> bool:
	return value != "" if value is String else not value.is_empty() if value is Array else bool(value)


## Records are shown with their names: "winter" → "Winter".
static func shown(key: String, value: Variant) -> String:
	var lists := {"now:weekday": CalendarLists.WEEKDAYS, "now:season": CalendarLists.SEASONS, "now:part": CalendarLists.PARTS, "now:date": CalendarLists.DATES}
	var list: Dictionary = lists.get(key, CharacterLists.LEVELS if key.begins_with("level:") else CharacterLists.WAYS if key.begins_with("way:") else {})
	if value is Array:
		return ", ".join(value.map(func(each: String) -> String: return MadeLists.title(list, each)))
	if key.begins_with("place:"):
		return str(value).get_file().capitalize()
	return MadeLists.title(list, value) if list and value else str(value)
