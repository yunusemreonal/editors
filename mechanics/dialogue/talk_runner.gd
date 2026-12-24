@tool
class_name TalkRunner
extends RefCounted
## Walks through a conversation; shows nothing itself. The game and the Talks screen both use it, so they always agree.

## key -> value now
var read: Callable
## key, new value
var write: Callable

var def: TalkDef
var block: TalkBlock
var line: TalkLine
var done := false

var _at := 0
## Boxes passed without anything to show; a circle of such boxes would never end.
var _silent := 0


func _init(new_def: TalkDef, new_read: Callable, new_write: Callable, from := "") -> void:
	def = new_def
	read = new_read
	write = new_write
	_enter(from if from else def.start)


## The next line, or the next box. Does nothing while an answer is awaited.
func advance() -> void:
	if done or awaits_answer():
		return
	_at += 1
	_show()


## Is this the last line, with answers to choose from?
func awaits_answer() -> bool:
	return not done and _at >= block.lines.size() - 1 and block.answers.any(is_open)


func is_open(answer: TalkAnswer) -> bool:
	return ValueCheck.all_hold(answer.checks, read)


## Answers to show now: the open ones, and the locked ones that want to be seen.
func answers() -> Array[TalkAnswer]:
	var result: Array[TalkAnswer] = []
	if awaits_answer():
		for answer in block.answers:
			if answer.show_locked or is_open(answer):
				result.append(answer)
	return result


func choose(answer: TalkAnswer) -> void:
	if awaits_answer() and is_open(answer):
		_silent = 0
		_apply(answer.changes)
		_enter(answer.next)


func _enter(key: String) -> void:
	_silent += 1
	if _silent > 100:
		push_error("Conversation \"%s\" goes round in a circle without saying anything." % def.name)
		key = ""
	block = def.block(key)
	line = null
	if block == null:
		done = true
		return
	_apply(block.changes)
	if block.kind == TalkBlock.Kind.CHECK:
		for way in block.answers:
			if is_open(way):
				_apply(way.changes)
				_enter(way.next)
				return
		_enter(block.next)
		return
	_at = 0
	_show()


func _show() -> void:
	if _at < block.lines.size():
		line = block.lines[_at]
		_silent = 0
	elif not awaits_answer():
		_enter(block.next)


func _apply(changes: Array[ValueChange]) -> void:
	for change in changes:
		if change and change.value:
			write.call(change.value, change.applied(read.call(change.value)))


## Puts the values of the game in the place of {money}. A name that is no value stays as it is.
static func fill(text: String, new_read: Callable) -> String:
	var result := ""
	var rest := text
	while rest.contains("{"):
		var from := rest.find("{")
		var to := rest.find("}", from)
		if to < 0:
			break
		var key := rest.substr(from + 1, to - from - 1)
		var value: Variant = new_read.call(key) if key.is_valid_ascii_identifier() else null
		result += rest.left(from) + (rest.substr(from, to - from + 1) if value == null else str(value))
		rest = rest.substr(to + 1)
	return result + rest
