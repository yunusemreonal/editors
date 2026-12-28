@tool
extends "res://addons/battle_rows/battle_screen.gd"
## What the pages of the Dungeon screen share.

const DungeonSource = preload("dungeon_source.gd")
const Starters = preload("starters.gd")
const MiniRoom = preload("mini_room.gd")
const Measure = preload("res://mechanics/enemies/fight_meter.gd")


func source() -> DefinitionSource:
	return DungeonSource.new()


## Asks for a name and writes a record into a list: a shape, a piece, a recipe.
func ask_keep(list: Dictionary, title: String, record: Dictionary) -> void:
	var ask := ConfirmationDialog.new()
	ask.title = list["title"]
	ask.ok_button_text = "Keep"
	var box := VBoxContainer.new()
	ask.add_child(box)
	label(box, "It goes into the list \"%s\". A new name adds one; a name that is there already is replaced." % list["title"])
	var name_edit := LineEdit.new()
	name_edit.text = title
	name_edit.placeholder_text = "Its name"
	box.add_child(name_edit)
	var about := LineEdit.new()
	about.placeholder_text = "Explanation (may stay empty)"
	box.add_child(about)
	ask.register_text_enter(name_edit)
	add_child(ask)
	ask.confirmed.connect(func() -> void: keep_record(list, name_edit.text, record, about.text))
	ask.visibility_changed.connect(func() -> void:
		if not ask.visible:
			ask.queue_free())
	ask.popup_centered(Vector2i(roundi(400 * unit), 0))
	name_edit.grab_focus()
	name_edit.select_all()


## Returns the key of the record.
func keep_record(list: Dictionary, title: String, record: Dictionary, about := "") -> String:
	title = title.strip_edges()
	if title == "":
		return ""
	var window := _boxes()
	window.source = source()
	var kept := window.own_list(list)
	var key := plain(title) if plain(title) else "one"
	for each: String in kept.records:
		if kept.records[each].get("name", "") == title:
			key = each
	var made: Dictionary = kept.records.get(key, {}).duplicate(true)
	made.merge({"name": title}, true)
	made.merge(record, true)
	if about:
		made["about"] = about
	kept.records[key] = made
	window._save(kept)
	DungeonLists.forget()
	refresh.call_deferred()
	return key


## Things as they are written into a list, with the corner of all of them at (0, 0).
static func as_records(things: Array[DungeonThing]) -> Array:
	var corner := things[0].at
	for thing in things:
		corner = corner.min(thing.at)
	var empty := DungeonThing.new()
	var result := []
	for thing in things:
		var one := {"at": thing.at - corner, "kind": thing.kind}
		for property in ["enemy", "wave", "costs", "chance", "circuit", "seconds", "text", "picture", "tall", "solid", "flat", "flipped", "color"]:
			if thing.get(property) != empty.get(property):
				one[property] = thing.get(property)
		if thing.gives:
			one["gives"] = thing.gives.map(func(change: ValueChange) -> Array: return [change.value, change.action, change.amount, change.text])
		result.append(one)
	return result


static func from_records(records: Array) -> Array[DungeonThing]:
	var result: Array[DungeonThing] = []
	for one: Dictionary in records:
		var thing := DungeonThing.new()
		for property: String in one:
			if property == "gives":
				for row: Array in one["gives"]:
					var change := ValueChange.new()
					change.value = row[0]
					change.action = row[1]
					change.amount = row[2]
					change.text = row[3]
					thing.gives.append(change)
			elif property in thing:
				thing.set(property, one[property])
		result.append(thing)
	return result


static func editor_icon(key: String) -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(key, "EditorIcons") if Engine.is_editor_hint() and EditorInterface.get_editor_theme().has_icon(key, "EditorIcons") else null


static func enemy_list() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var all := EnemyDef.all()
	for key in all:
		result.append({"key": key, "title": all[key].name, "group": "", "icon": all[key].picture})
	return result


## For something that needs the whole width: the name above it.
func wide_row(parent: Control, title: String, control: Control, tip := "") -> void:
	var name_label := caption(title)
	name_label.tooltip_text = tip
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(name_label)
	parent.add_child(control)


## A caption that is cut off instead of making everything wider.
func short_caption(text: String) -> Label:
	var made := caption(text)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.clip_text = true
	made.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	made.tooltip_text = text
	made.mouse_filter = Control.MOUSE_FILTER_PASS
	return made


## Which enemies may be used: a picture for each that can be switched off. chosen: key -> false for those that may not.
func foes_box(parent: Control, chosen: Dictionary, done: Callable) -> void:
	var row := flow(parent)
	var all := EnemyDef.all()
	for key: String in all:
		var item := Button.new()
		item.toggle_mode = true
		item.button_pressed = chosen.get(key, true)
		item.icon = all[key].picture
		item.expand_icon = true
		item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.custom_minimum_size = Vector2(38, 38) * unit
		item.tooltip_text = all[key].name
		plain_icon(item)
		item.modulate.a = 1.0 if item.button_pressed else 0.35
		item.toggled.connect(func(on: bool) -> void:
			chosen[key] = on
			item.modulate.a = 1.0 if on else 0.35
			done.call())
		row.add_child(item)
	if all.is_empty():
		label(row, "There are no enemies yet. Make some in the Enemies screen.", "dim")


## Those that may be used. Enemies whose health fills the top of the screen are only for rooms with one strong enemy.
static func foes_for(chosen: Dictionary, boss: bool) -> Array:
	var all := EnemyDef.all()
	return all.keys().filter(func(key: String) -> bool: return chosen.get(key, true) and (boss or MadeLists.value(EnemyLists.RANKS, all[key].rank, "bar") != "screen"))


## "2 × Slime, Bat"
static func foe_words(room: DungeonRoom) -> String:
	var names := {}
	for thing: DungeonThing in room.things:
		var foe := EnemyDef.read(thing.enemy) if thing and thing.does() == "enemy" else null
		if foe:
			names[foe.name] = names.get(foe.name, 0) + 1
	return ", ".join(names.keys().map(func(title: String) -> String: return title if names[title] == 1 else "%d × %s" % [names[title], title]))
