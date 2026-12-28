@tool
extends "res://addons/ui_kit/list_screen.gd"
## The "Rooms" page: ready-made templates of machines, gates and conveyors the player can place in one go.

const Source = preload("factory_source.gd")
const Chain = preload("chain.gd")
const RoomGrid = preload("room_grid.gd")

var go := Callable()
var _tool := ""
var _grid: RoomGrid
var _part: HFlowContainer
var _selected_part := -1


func folder() -> String:
	return RoomDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is RoomDef


func make_new(title: String) -> Resource:
	var made := RoomDef.new()
	made.name = title
	made.size = Vector2i(8, 5)
	return made


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "factory_parts"


func thing_name() -> String:
	return "room"


func select(key: String) -> void:
	_selected_part = -1
	super(key)


func problems_of(thing: Resource) -> PackedStringArray:
	var result := PackedStringArray()
	if thing.benches.is_empty() and thing.belts.is_empty():
		result.append("It is empty.")
	var machines := MadeLists.things("MachineDef")
	for bench: Dictionary in thing.benches:
		var type: String = bench.get("type", "")
		if not machines.has(type) and not MadeLists.has(FactoryLists.PARTS, type):
			result.append("A part in it was deleted: %s" % type)
		elif machines.has(type) and machines[type].recipes.size() > 1 and bench.get("recipe", -1) < 0:
			result.append("%s: no recipe chosen, so the player has to." % machines[type].name)
	return result


func table_columns() -> Array[Dictionary]:
	return [
		{"key": "name", "title": "Name", "type": "text"},
		{"key": "parts", "title": "Parts", "type": "whole", "fixed": true, "get": func(thing: RoomDef) -> int: return thing.benches.size()},
		{"key": "belts", "title": "Conveyors", "type": "whole", "fixed": true, "get": func(thing: RoomDef) -> int: return thing.belts.size()},
		{"key": "about", "title": "Explanation", "type": "text"},
	]


func build_form(box: VBoxContainer) -> void:
	form(box, def, {
		"look": ["Name", func(to: Control, _name: String) -> void: look_row(to, "Name", "What it is for (shown to the player)")],
		"color": ["Color", func(to: Control, name: String) -> void: color_row(to, name, def)],
		"size": ["Size", _build_size],
		"plan": ["Plan", _build_plan],
	})


func _build_size(to: Control, name: String) -> void:
	var row := HBoxContainer.new()
	for axis in ["x", "y"]:
		row.add_child(number_box(def.size[axis], 1, 60, 1, func(value: float) -> void:
			remember()
			var now: Vector2i = def.size
			now[axis] = int(value)
			def.size = now
			_drop_outside()
			changed()
			_grid.queue_redraw()))
	titled(to, name, row)


## What no longer fits after making the room smaller goes away; Undo brings it back.
func _drop_outside() -> void:
	var area := Rect2i(Vector2i.ZERO, def.size)
	var benches: Array[Dictionary] = def.benches.filter(func(bench: Dictionary) -> bool: return area.encloses(_grid.rect_of(bench)))
	def.benches = benches
	var belts: Array[Vector3i] = def.belts.filter(func(belt: Vector3i) -> bool: return area.has_point(Vector2i(belt.x, belt.y)))
	def.belts = belts


func _build_plan(box: Control, title: String) -> void:
	label(box, title, "title")
	var tools := HFlowContainer.new()
	box.add_child(tools)
	var things := _parts()
	if _tool == "" and things:
		_tool = things[0]["key"]
	var pick := picker(things, _tool, func(key: String) -> void:
		_tool = key
		_grid.tool = key
		_grid.select(-1))
	pick.custom_minimum_size.x = 200 * unit
	tools.add_child(pick)
	button(tools, "Turn (R)", func() -> void: _grid.turn())
	button(tools, "Trim", _trim, "Makes the room as small as what is in it")
	button(tools, "Empty", func() -> void:
		remember()
		def.benches = [] as Array[Dictionary]
		def.belts = [] as Array[Vector3i]
		def.belt_types = {} as Dictionary[Vector2i, String]
		changed(true))
	_grid = RoomGrid.new()
	_grid.room = def
	_grid.tool = _tool
	_grid.custom_minimum_size.y = 340 * unit
	box.add_child(_grid)
	_part = HFlowContainer.new()
	box.add_child(_part)
	label(box, "Left click places, drag moves or draws conveyors, right click removes, R turns.", "dim")
	_grid.before_change.connect(remember)
	_grid.edited.connect(changed)
	_grid.picked.connect(_show_part)
	_grid.selected = _selected_part if _selected_part < def.benches.size() else -1
	_show_part(_grid.selected)


## Conveyors, gates and machines for the picker.
func _parts() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for type: String in MadeLists.records(FactoryLists.PARTS):
		result.append({"key": type, "title": MadeLists.title(FactoryLists.PARTS, type), "group": "Conveyors and gates", "icon": MadeLists.picture(FactoryLists.PARTS, type)})
	var machines := MadeLists.things("MachineDef")
	for group: String in [""] + MadeLists.records(FactoryLists.MACHINE_GROUPS).keys():
		for key: String in machines:
			if machines[key].group == group:
				result.append({"key": key, "title": machines[key].name, "group": MadeLists.title(FactoryLists.MACHINE_GROUPS, group) if group else "Machines", "icon": machines[key].icon})
	return result


## Recipe or item of the selected part.
func _show_part(at: int) -> void:
	_selected_part = at
	clear(_part)
	if at < 0 or at >= def.benches.size():
		_part.add_child(caption("Click a part in the plan to choose its recipe or item."))
		return
	var bench: Dictionary = def.benches[at]
	var machine := MadeLists.thing("MachineDef", bench["type"]) as MachineDef
	if machine:
		_part.add_child(caption(machine.name + " makes"))
		var names := ["(the player chooses)"]
		for recipe: RecipeDef in machine.recipes:
			names.append(recipe.name if recipe else "?")
		_part.add_child(options(names, bench.get("recipe", -1) + 1, func(to: int) -> void: _grid.set_in_selected("recipe", to - 1)))
		button(_part, "Open machine", func() -> void: go.call("machine", bench["type"]))
	elif MadeLists.has(FactoryLists.PARTS, bench["type"]):
		_part.add_child(caption(MadeLists.title(FactoryLists.PARTS, bench["type"])))
		var does: String = MadeLists.value(FactoryLists.PARTS, bench["type"], "does")
		if does in ["take", "pass"]:
			var kinds: Array = MadeLists.value(FactoryLists.PARTS, bench["type"], "kinds")
			var things: Array[Dictionary] = [{"key": "", "title": "(the player chooses)" if does == "take" else "Everything", "group": ""}]
			for thing in Source.items():
				var kind: String = thing["value"].kind
				if (kinds.is_empty() or kind in kinds) and (does == "pass" or MadeLists.value(FactoryLists.ITEM_KINDS, kind, "pulled")):
					things.append(thing)
			var pick := picker(things, bench.get("item", ""), func(key: String) -> void: _grid.set_in_selected("item", key))
			pick.custom_minimum_size.x = 180 * unit
			_part.add_child(pick)


func _trim() -> void:
	var used := Rect2i()
	for bench: Dictionary in def.benches:
		used = _grid.rect_of(bench) if used.size == Vector2i.ZERO else used.merge(_grid.rect_of(bench))
	for belt: Vector3i in def.belts:
		var cell := Rect2i(belt.x, belt.y, 1, 1)
		used = cell if used.size == Vector2i.ZERO else used.merge(cell)
	if used.size == Vector2i.ZERO:
		return
	remember()
	var benches: Array[Dictionary] = []
	for bench: Dictionary in def.benches:
		var copy := bench.duplicate()
		copy["pos"] = Vector2i(bench["pos"]) - used.position
		benches.append(copy)
	def.benches = benches
	var belts: Array[Vector3i] = []
	for belt: Vector3i in def.belts:
		belts.append(belt - Vector3i(used.position.x, used.position.y, 0))
	def.belts = belts
	var types: Dictionary[Vector2i, String] = {}
	for cell: Vector2i in def.belt_types:
		types[cell - used.position] = def.belt_types[cell]
	def.belt_types = types
	def.size = used.size
	changed(true)


func price() -> Dictionary:
	var total := {}
	var add_up := func(more: Dictionary) -> void:
		for value: String in more:
			total[value] = total.get(value, 0.0) + more[value]
	for bench: Dictionary in def.benches:
		var machine := MadeLists.thing("MachineDef", bench["type"]) as MachineDef
		add_up.call(machine.price() if machine else {"money": part_cost(bench["type"])})
	for belt: Vector3i in def.belts:
		add_up.call({"money": part_cost(def.belt_types.get(Vector2i(belt.x, belt.y), RoomGrid.usual_belt()))})
	return total


static func part_cost(type: String) -> float:
	if not MadeLists.has(FactoryLists.PARTS, type):
		return 0.0
	var usual: String = {"carry": "belt_cost", "take": "supply_gate_cost"}.get(MadeLists.value(FactoryLists.PARTS, type, "does"), "shipping_gate_cost")
	return roundf(float(Store.start_value(usual)) * float(MadeLists.value(FactoryLists.PARTS, type, "cost")))


func build_facts(box: VBoxContainer) -> void:
	label(box, "The whole room", "title")
	label(box, "%d parts, %d conveyors, costs %s" % [def.benches.size(), def.belts.size(), Source.price_text(price())])
	var flows := {}
	for bench: Dictionary in def.benches:
		var machine := MadeLists.thing("MachineDef", bench["type"]) as MachineDef
		var at: int = bench.get("recipe", -1)
		if machine == null or at < 0 or at >= machine.recipes.size() or machine.recipes[at] == null:
			continue
		var recipe: RecipeDef = machine.recipes[at]
		for item: ItemDef in recipe.inputs:
			if item:
				flows[item.name] = flows.get(item.name, 0.0) - recipe.inputs[item] * machine.speed / recipe.days
		for item: ItemDef in recipe.outputs:
			if item:
				flows[item.name] = flows.get(item.name, 0.0) + Chain.per_day(machine, recipe, item)
	if flows:
		label(box, "Per day, when every machine works all day", "title")
		for item: String in flows:
			if absf(flows[item]) < 0.001:
				label(box, "%s: just enough" % item)
			else:
				label(box, "%s %s %s" % ["Makes" if flows[item] > 0.0 else "Needs", Source.short(absf(flows[item])), item])
