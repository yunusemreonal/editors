@tool
extends "res://addons/value_rows/value_screen.gd"
## The "Items" page: what the player can carry and give. Every item is one file in res://items/.

const Source = preload("character_source.gd")


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "bag_kinds"


func folder() -> String:
	return BagItem.FOLDER


func is_mine(file: Resource) -> bool:
	return file is BagItem


func thing_name() -> String:
	return "item"


func groups() -> Dictionary:
	return ItemLists.KINDS


func group_of(thing: Resource) -> String:
	return thing.kind


func make_new(title: String) -> Resource:
	var made := BagItem.new()
	made.name = title
	return made


func refresh() -> void:
	if is_visible_in_tree():
		read_values()
		super()


func _delete_note(key: String) -> String:
	var users := PackedStringArray()
	for who: CharacterDef in CharacterDef.all().values():
		if who.gifts.has(key):
			users.append(who.name)
	return "These have an opinion about it as a gift: %s." % ", ".join(users) if users else ""


func delete_selected() -> void:
	for who: CharacterDef in CharacterDef.all().values():
		if who.gifts.has(def.id()):
			who.gifts.erase(def.id())
			save(who)
	super()


func build_form(box: VBoxContainer) -> void:
	form(box, def, {
		"look": ["Name and picture", func(parent: Control, _title: String) -> void: look_row(parent, "Name of the item", "What it is; for a window of your game")],
		"kind": ["Kind", func(parent: Control, title: String) -> void: record_row(parent, title, def, "kind", ItemLists.KINDS, "(no kind)")],
		"price": ["Price", func(parent: Control, title: String) -> void: number_row(parent, title, def, "price", 0, 1000000, 1)],
		"gift": ["Gift", func(parent: Control, title: String) -> void: flag_row(parent, title, def, "can_give", "can be given")],
		"tastes": ["Who likes it", _taste_rows],
	})


func _taste_rows(parent: Control, title: String) -> void:
	label(parent, title, "title")
	for who: CharacterDef in CharacterDef.all().values():
		var usual: String = who.taste(def.id()) if not who.gifts.has(def.id()) else str(who.gifts.get(CharacterDef.KIND + def.kind, CharacterLists.usual_taste()))
		titled(parent, who.name, record_picker(CharacterLists.TASTES, who.gifts.get(def.id(), ""), func(to: String) -> void:
			set_taste(who, def.id(), to)
			_on_changed(true), "as usual: %s" % MadeLists.title(CharacterLists.TASTES, usual)))


static func set_taste(who: CharacterDef, item: String, taste: String) -> void:
	if taste:
		who.gifts[item] = taste
	else:
		who.gifts.erase(item)
	ResourceSaver.save(who, who.resource_path)


func build_facts(box: VBoxContainer) -> void:
	label(box, "Used in", "title")
	var key: String = ValueList.ITEM + def.id()
	var found := PackedStringArray()
	for talk: Resource in MadeLists.things_in(ValueList.TALKS).values():
		var rows := []
		rows.append_array(talk.checks)
		for block: TalkBlock in talk.blocks:
			rows.append_array(block.changes)
			for answer in block.answers:
				rows.append_array(answer.checks)
				rows.append_array(answer.changes)
		if rows.any(func(row: Resource) -> bool: return row and row.value == key):
			found.append(talk.name)
	label(box, "\n".join(found) if found else "No conversation gives or asks for it yet.", "" if found else "dim")
	label(box, "In conditions and changes: \"%s\"\nIn the words of a conversation: {%s}" % [def.name, key], "dim")


func table_columns() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"key": "name", "title": "Name", "type": "text"}, {"key": "kind", "title": "Kind", "type": "choice", "list": ItemLists.KINDS},
		{"key": "price", "title": "Price", "type": "whole"}, {"key": "can_give", "title": "Gift", "type": "flag"}, {"key": "about", "title": "About", "type": "text"}]
	var tastes := {"": "-"}
	for key: String in MadeLists.records(CharacterLists.TASTES):
		tastes[key] = MadeLists.title(CharacterLists.TASTES, key)
	for who: CharacterDef in CharacterDef.all().values():
		result.append({"key": "taste:" + who.id(), "title": who.name, "type": "choice", "options": tastes,
			"get": func(item: Resource) -> String: return who.gifts.get(item.id(), ""),
			"set": func(item: Resource, to: Variant) -> void: set_taste(who, item.id(), str(to))})
	return result
