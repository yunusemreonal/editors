@tool
extends "res://addons/ui_kit/list_screen.gd"
## The "Items" page: every item, what kind it is, who makes it and what it is good for.

const Source = preload("factory_source.gd")
const Chain = preload("chain.gd")

var go := Callable()
var _chain: Chain


func folder() -> String:
	return ItemDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is ItemDef


func make_new(title: String) -> Resource:
	var made := ItemDef.new()
	made.name = title
	var kinds := MadeLists.records(FactoryLists.ITEM_KINDS).keys()
	if _group.selected > 0:
		made.kind = _group.get_selected_metadata()
	elif made.kind not in kinds:
		made.kind = kinds[0]
	return made


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "item_kinds"


func thing_name() -> String:
	return "item"


func groups() -> Dictionary:
	return FactoryLists.ITEM_KINDS


func group_of(thing: Resource) -> String:
	return thing.kind


func chain() -> Chain:
	if _chain == null:
		_chain = Chain.new()
	return _chain


func refresh() -> void:
	_chain = null
	super()


func problems_of(thing: Resource) -> PackedStringArray:
	return chain().item_problems(thing)


func build_more(above: Container) -> void:
	button(above, "Many at once...", _open_icon_maker, "The icon maker can make a whole set: one picture in many colors, each as its own item.")


func _open_icon_maker() -> void:
	if _icon_maker == null:
		_icon_maker = Icons.new()
		add_child(_icon_maker)
	if not _icon_maker.items_made.is_connected(refresh):
		_icon_maker.items_made.connect(refresh)
	_icon_maker.open()


func table_columns() -> Array[Dictionary]:
	return [
		{"key": "name", "title": "Name", "type": "text"}, {"key": "kind", "title": "Kind", "type": "choice", "list": FactoryLists.ITEM_KINDS},
		{"key": "makers", "title": "Made by", "type": "text", "fixed": true, "get": func(thing: ItemDef) -> String: return ", ".join(_made_by(thing.id()))},
		{"key": "users", "title": "Used by", "type": "text", "fixed": true, "get": func(thing: ItemDef) -> String: return ", ".join(_used_by(thing.id()))},
		{"key": "worth", "title": "Work in it", "type": "number", "fixed": true, "get": func(thing: ItemDef) -> float: return snappedf(chain().worth(thing.id()), 0.1)},
		{"key": "about", "title": "Explanation", "type": "text"},
	]


func build_form(box: VBoxContainer) -> void:
	form(box, def, {
		"look": ["Name", func(to: Control, _name: String) -> void: look_row(to, "Name", "What it is (shown to the player)")],
		"kind": ["Kind", func(to: Control, name: String) -> void: titled(to, name, record_picker(FactoryLists.ITEM_KINDS, def.kind, func(key: String) -> void:
			remember()
			def.kind = key
			changed()))],
	})


func _made_by(item: String) -> PackedStringArray:
	return PackedStringArray(_names(chain().makers(item)) + chain().sources(item).map(func(key: String) -> String: return chain().buildings[key].name))


func _used_by(item: String) -> PackedStringArray:
	return PackedStringArray(_names(chain().users(item)))


func _names(ways: Array[Dictionary]) -> Array:
	var result := []
	for way in ways:
		if chain().machines[way["machine"]].name not in result:
			result.append(chain().machines[way["machine"]].name)
	return result


func build_facts(box: VBoxContainer) -> void:
	label(box, "Made by", "title")
	_links(box, chain().makers(def.id()), chain().sources(def.id()))
	button(box, "+ New machine that makes it", func() -> void: go.call("make", def.id())).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label(box, "Used by", "title")
	_links(box, chain().users(def.id()), [])
	button(box, "Show the production chain", func() -> void: go.call("chain", def.id())).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _links(box: Control, ways: Array[Dictionary], buildings: Array) -> void:
	if ways.is_empty() and buildings.is_empty():
		label(box, "Nobody", "dim")
	for way in ways:
		var machine: MachineDef = chain().machines[way["machine"]]
		var row := HFlowContainer.new()
		box.add_child(row)
		button(row, machine.name, func() -> void: go.call("machine", way["machine"]))
		row.add_child(caption(machine.recipes[way["recipe"]].name))
	for key: String in buildings:
		button(box, chain().buildings[key].name, func() -> void: go.call("building", key)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _delete_note(key: String) -> String:
	var names := _made_by(key) + _used_by(key)
	return "It is also taken out of: %s." % ", ".join(names) if names else ""


## Recipes and buildings let go of it first, so no file points at something that is gone.
func delete_selected() -> void:
	var item := def as ItemDef
	for thing: Resource in chain().machines.values() + chain().buildings.values():
		var touched := false
		var amounts: Array = [thing.also_costs, thing.running if thing is MachineDef else thing.upkeep]
		for price: Dictionary in amounts:
			touched = price.erase("item:" + item.id()) or touched
		if thing is MachineDef:
			for recipe: RecipeDef in thing.recipes:
				if recipe:
					for side: Dictionary in [recipe.inputs, recipe.outputs, recipe.chances]:
						touched = side.erase(item) or touched
		else:
			for side: Dictionary in [thing.makes, thing.needs]:
				touched = side.erase(item) or touched
		if touched:
			ResourceSaver.save(thing, thing.resource_path)
	super()
