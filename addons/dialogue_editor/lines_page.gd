@tool
extends "res://addons/value_rows/value_screen.gd"
## The "All words" page: every line and answer of all conversations below each other. Search, replace, change right there;
## a file for translators.

const Source = preload("talk_source.gd")
const TRANSLATIONS := "res://translations/dialogue.csv"

## func(talk: String, box: String)
var open := Callable()
var _tree: Tree
var _find: LineEdit
var _with: LineEdit
var _who: OptionButton
var _what: OptionButton
var _count: Label
var _said: Label
## Every text that can be changed: [talk, box, resource, property]
var _all: Array[Array] = []
var _back: Array[Array] = []
var _undo_words: Button


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "talk_words"


func _build(into: Control) -> void:
	var column := VBoxContainer.new()
	into.add_child(column)
	var top := HFlowContainer.new()
	column.add_child(top)
	_find = LineEdit.new()
	_find.placeholder_text = "Search"
	_find.clear_button_enabled = true
	_find.custom_minimum_size.x = 170 * unit
	_find.text_changed.connect(func(_text: String) -> void: show_lines())
	top.add_child(_find)
	_with = LineEdit.new()
	_with.placeholder_text = "Replace with"
	_with.custom_minimum_size.x = 150 * unit
	top.add_child(_with)
	button(top, "Replace all", func() -> void: replace_all(_find.text, _with.text), "In all rows shown below")
	_undo_words = button(top, "Undo", undo_words)
	_who = options([], 0, func(_at: int) -> void: show_lines())
	top.add_child(_who)
	_what = options(["Lines and answers", "Lines", "Answers", "Empty ones", "Long ones"], 0, func(_at: int) -> void: show_lines())
	top.add_child(_what)
	button(top, "File for translators", write_translations, "Writes res://translations/dialogue.csv: one row for each text. Add a column for each language (de, fr, tr...); what is already translated stays.")
	_tree = Tree.new()
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.columns = 4
	_tree.hide_root = true
	_tree.column_titles_visible = true
	_tree.select_mode = Tree.SELECT_ROW
	var wide := [130, 80, 80, 300]
	for i in 4:
		_tree.set_column_title(i, ["Conversation", "Who", "Mood", "Words"][i])
		_tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		_tree.set_column_expand_ratio(i, [2, 1, 1, 7][i])
		_tree.set_column_custom_minimum_width(i, roundi(wide[i] * unit))
		_tree.set_column_clip_content(i, true)
	_tree.item_edited.connect(_on_edited)
	_tree.item_activated.connect(func() -> void:
		var row := _tree.get_selected()
		if row and _tree.get_selected_column() < 3:
			var place: Array = row.get_metadata(0)
			open.call(place[0].id(), place[1]))
	column.add_child(_tree)
	_count = label(column, "", "dim")
	_said = label(column, "", "dim")


func refresh() -> void:
	if not is_visible_in_tree():
		return
	_all.clear()
	for talk: TalkDef in MadeLists.things_in(TalkDef.FOLDER).values():
		for block in talk.blocks:
			for said in block.lines:
				_all.append([talk, block.id, said, "text"])
			if block.does() == "talk":
				for reply in block.answers:
					_all.append([talk, block.id, reply, "text"])
	var now: Variant = _who.get_selected_metadata() if _who.selected > 0 else null
	_who.clear()
	_who.add_item("Everybody")
	var people := CharacterDef.all()
	for key in people:
		_who.add_item(people[key].name)
		_who.set_item_metadata(-1, key)
		if key == now:
			_who.select(_who.item_count - 1)
	show_lines()


func _wanted(place: Array) -> bool:
	var words: String = place[2].text
	var is_line: bool = place[2] is TalkLine
	if _find.text and not words.to_lower().contains(_find.text.to_lower()) and not place[0].name.to_lower().contains(_find.text.to_lower()):
		return false
	if _who.selected > 0 and not (is_line and place[2].who == _who.get_selected_metadata()):
		return false
	match _what.selected:
		1:
			return is_line
		2:
			return not is_line
		3:
			return words.strip_edges() == ""
		4:
			return words.length() > 140
	return true


func show_lines() -> void:
	_tree.clear()
	var root := _tree.create_item()
	var words := 0
	var shown := 0
	var people := CharacterDef.all()
	for place in _all:
		if not _wanted(place):
			continue
		var row := _tree.create_item(root)
		row.set_metadata(0, place)
		row.set_text(0, place[0].name)
		row.set_tooltip_text(0, "Double click: open it")
		if place[2] is TalkLine:
			row.set_text(1, people[place[2].who].name if people.has(place[2].who) else place[2].who)
			row.set_text(2, MadeLists.title(CharacterLists.MOODS, place[2].mood))
		else:
			row.set_text(1, "(answer)")
			row.set_custom_color(1, TITLE_COLOR)
		row.set_text(3, place[2].text)
		row.set_edit_multiline(3, true)
		row.set_editable(3, true)
		row.set_tooltip_text(3, place[2].text)
		shown += 1
		words += place[2].text.split(" ", false).size()
	_count.text = "%d of %d texts, %d words, about %d minutes of reading. Double click the words to change them, a conversation to open it." % [shown, _all.size(), words, ceili(words / 200.0)]
	_undo_words.disabled = _back.is_empty()


func _on_edited() -> void:
	var row := _tree.get_edited()
	put([[row.get_metadata(0), row.get_text(3)]])


## Writes new words: [[place, words], ...]
func put(changes: Array) -> void:
	var before := []
	var talks := {}
	for each: Array in changes:
		var place: Array = each[0]
		if place[2].text != each[1]:
			before.append([place, place[2].text])
			place[2].text = each[1]
			talks[place[0]] = true
	for talk: TalkDef in talks:
		save(talk)
	if before:
		_back.append(before)
		if _back.size() > 50:
			_back.pop_front()
	show_lines.call_deferred()


func undo_words() -> void:
	if _back:
		var last: Array = _back.pop_back()
		put(last)
		_back.pop_back()
		show_lines()


## In all rows shown; capital letters do not matter for finding.
func replace_all(from: String, to: String) -> int:
	if from == "":
		return 0
	var changes := []
	for place in _all:
		if _wanted(place) and place[2].text.containsn(from):
			changes.append([place, place[2].text.replacen(from, to)])
	put(changes)
	_said.text = "%d texts changed." % changes.size()
	return changes.size()


## The CSV format of Godot: keys, en, and whatever languages were added.
func write_translations(path := TRANSLATIONS) -> int:
	var head := PackedStringArray(["keys", "en"])
	var old := {}
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		head = file.get_csv_line()
		while not file.eof_reached():
			var row := file.get_csv_line()
			if row.size() > 1:
				old[row[0]] = row
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_csv_line(head)
	var written := {}
	var texts := _all.map(func(place: Array) -> String: return place[2].text)
	for who: CharacterDef in CharacterDef.all().values():
		texts.append(who.name)
		for words: Resource in who.reactions:
			texts.append(words.text if words else "")
	for words: String in texts:
		if words.strip_edges() and not written.has(words):
			written[words] = true
			var row: PackedStringArray = old.get(words, PackedStringArray([words, words]))
			row.resize(head.size())
			file.store_csv_line(row)
	file.close()
	scan()
	_said.text = "%d texts are in %s. After translating: Project Settings > Localization > Add." % [written.size(), path]
	return written.size()
