@tool
extends "res://addons/ui_kit/list_screen.gd"
## The "Buildings" page: workshops, factories, depots, camps and mines, or any mixture of them.

const Source = preload("factory_source.gd")
const Chain = preload("chain.gd")

var go := Callable()
var _chain: Chain


func folder() -> String:
	return BuildingDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is BuildingDef


func make_new(title: String) -> Resource:
	var made := BuildingDef.new()
	made.name = title
	if _group.selected > 0:
		made.group = _group.get_selected_metadata()
	return made


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "building_groups"


func thing_name() -> String:
	return "building"


func groups() -> Dictionary:
	return FactoryLists.BUILDING_GROUPS


func group_of(thing: Resource) -> String:
	return thing.group


func chain() -> Chain:
	if _chain == null:
		_chain = Chain.new()
	return _chain


func refresh() -> void:
	_chain = null
	super()


func problems_of(thing: Resource) -> PackedStringArray:
	return chain().building_problems(thing)


func table_columns() -> Array[Dictionary]:
	return [
		{"key": "name", "title": "Name", "type": "text"}, {"key": "group", "title": "Group", "type": "choice", "list": FactoryLists.BUILDING_GROUPS},
		{"key": "cost", "title": "Cost", "type": "whole"}, {"key": "per_province", "title": "Per province", "type": "whole"},
		{"key": "per_country", "title": "Per country", "type": "whole"}, {"key": "storage", "title": "Storage", "type": "whole"},
		{"key": "adds_storage", "title": "For others", "type": "whole"}, {"key": "interior", "title": "Interior", "type": "flag"},
		{"key": "wide", "title": "Wide", "type": "whole", "get": func(thing: BuildingDef) -> int: return thing.grid.x, "set": func(thing: BuildingDef, to: int) -> void: thing.grid.x = maxi(to, 1)},
		{"key": "high", "title": "High", "type": "whole", "get": func(thing: BuildingDef) -> int: return thing.grid.y, "set": func(thing: BuildingDef, to: int) -> void: thing.grid.y = maxi(to, 1)},
		{"key": "makes", "title": "Makes", "type": "text", "fixed": true, "get": func(thing: BuildingDef) -> String: return _amounts(thing.makes)},
		{"key": "about", "title": "Explanation", "type": "text"},
	]


static func _amounts(what: Dictionary) -> String:
	var parts := PackedStringArray()
	for item: ItemDef in what:
		if item:
			parts.append("%s %s" % [Source.short(what[item]), item.name])
	return ", ".join(parts)


func build_form(box: VBoxContainer) -> void:
	var items := Source.items()
	form(box, def, {
		"look": ["Name", func(to: Control, _name: String) -> void: look_row(to, "Name", "What it is for (shown to the player)")],
		"group": ["Group", func(to: Control, name: String) -> void: titled(to, name, record_picker(FactoryLists.BUILDING_GROUPS, def.group, func(key: String) -> void:
			remember()
			def.group = key
			changed(), "(no group)"))],
		"cost": ["Cost", func(to: Control, name: String) -> void: number_row(to, name, def, "cost", 0, 100000, 5, Source.title_of("money"))],
		"also_costs": ["Also costs", func(to: Control, name: String) -> void: amounts_row(to, name, def.also_costs, Source.prices().filter(func(thing: Dictionary) -> bool: return thing["key"] != "money"), 1.0, "Paid besides the treasury when it is raised.")],
		"upkeep": ["Every day", func(to: Control, name: String) -> void: amounts_row(to, name, def.upkeep, Source.prices(), 0.5, "Paid every day. When it cannot be paid the building stands still.")],
		"per_province": ["Most in a province", func(to: Control, name: String) -> void: number_row(to, name, def, "per_province", 1, 100, 1)],
		"per_country": ["Most in the country", func(to: Control, name: String) -> void: number_row(to, name, def, "per_country", 0, 1000, 1, "", "0 = no limit")],
		"interior": ["Interior", _build_interior],
		"groups_inside": ["What fits inside", _build_inside],
		"storage": ["Storage", func(to: Control, name: String) -> void: number_row(to, name, def, "storage", 0, 100000, 10, "items")],
		"adds_storage": ["Storage for others", func(to: Control, name: String) -> void: number_row(to, name, def, "adds_storage", 0, 100000, 10, "items", "Added to every other building in the province")],
		"makes": ["Makes every day", func(to: Control, name: String) -> void: amounts_row(to, name, def.makes, items, 0.5, "By itself, without machines. More where the map has that resource.")],
		"needs": ["Needs for that", func(to: Control, name: String) -> void: amounts_row(to, name, def.needs, items, 0.5, "Every day, from the storages in the state. With half of it, it makes half as much.")],
		"only_on_resource": ["Where", func(to: Control, name: String) -> void: flag_row(to, name, def, "only_on_resource", "only where the map has what it makes")],
	})


func _build_interior(to: Control, name: String) -> void:
	var row := HFlowContainer.new()
	var tick := CheckBox.new()
	tick.text = "you can go inside"
	tick.button_pressed = def.interior
	tick.toggled.connect(func(on: bool) -> void:
		remember()
		def.interior = on
		changed(true))
	row.add_child(tick)
	if def.interior:
		row.add_child(number_box(def.grid.x, 1, 60, 1, func(value: float) -> void:
			remember()
			def.grid.x = int(value)
			changed()))
		row.add_child(caption("×"))
		row.add_child(number_box(def.grid.y, 1, 60, 1, func(value: float) -> void:
			remember()
			def.grid.y = int(value)
			changed()))
	titled(to, name, row)


func _build_inside(to: Control, name: String) -> void:
	if not def.interior:
		return
	var row := HFlowContainer.new()
	var records := MadeLists.records(FactoryLists.MACHINE_GROUPS)
	for key: String in records:
		var tick := CheckBox.new()
		tick.text = MadeLists.title(FactoryLists.MACHINE_GROUPS, key)
		tick.button_pressed = key in def.groups_inside
		tick.toggled.connect(func(on: bool) -> void:
			remember()
			var now: Array[String] = def.groups_inside.duplicate()
			if on:
				now.append(key)
			else:
				now.erase(key)
			def.groups_inside = now
			changed())
		row.add_child(tick)
	row.add_child(caption("none ticked: all machines" if records else "all machines"))
	button(row, "Groups...", func() -> void: open_definitions("machine_groups"), "Add or change groups of machines")
	titled(to, name, row)


func build_facts(box: VBoxContainer) -> void:
	label(box, "In the game", "title")
	if def.interior:
		var machines := chain().machines.values().filter(func(each: MachineDef) -> bool: return def.groups_inside.is_empty() or each.group in def.groups_inside)
		label(box, "%d×%d cells inside. %d kinds of machines fit: %s" % [def.grid.x, def.grid.y, machines.size(),
			", ".join(PackedStringArray(machines.slice(0, 8).map(func(each: MachineDef) -> String: return each.name)))])
	if def.makes:
		label(box, "Makes %s a day%s." % [_amounts(def.makes), " out of " + _amounts(def.needs) if def.needs else ""])
		if def.storage > 0:
			var total := 0.0
			for amount: float in def.makes.values():
				total += amount
			label(box, "Its storage is full after %s days if nobody fetches anything." % Source.short(def.storage / maxf(total, 0.001)))
	if def.adds_storage > 0:
		label(box, "Every other building in the province holds %d more items." % def.adds_storage)
	label(box, "Costs %s%s." % [Source.price_text(def.price()), " and %s every day" % Source.price_text(def.upkeep) if def.upkeep else ""])
	for item: ItemDef in def.makes:
		if item:
			button(box, item.name, func() -> void: go.call("item", item.id()), "Open the item").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _delete_note(_key: String) -> String:
	return "Ones that stand in a saved game are removed when that save is loaded."
