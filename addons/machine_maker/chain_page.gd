@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "Production chain" page: a map of who makes what out of what, how many machines a goal needs,
## and everything that is wrong anywhere in the factory.

const Source = preload("factory_source.gd")
const Chain = preload("chain.gd")
const ChainMap = preload("chain_map.gd")

var go := Callable()
var goal := ""
var amount := 10.0
## Item -> which way to make it, where there is more than one.
var ways := {}
## Only what leads to the goal is on the map.
var only_goal := false
var chain: Chain
var _side: VBoxContainer
var _map: ChainMap
var _found: VBoxContainer


func source() -> DefinitionSource:
	return Source.new()


func _build(into: Control) -> void:
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	into.add_child(split)
	_side = _scrolled(split, 330)
	var right := VSplitContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	right.add_child(scroll)
	_map = ChainMap.new()
	_map.unit = unit
	_map.item_clicked.connect(set_goal)
	_map.opened.connect(func(kind: String, key: String) -> void: go.call(kind, key))
	scroll.add_child(_map)
	_found = _scrolled(right, 0)
	_found.get_parent().custom_minimum_size.y = 130 * unit
	_found.get_parent().size_flags_vertical = Control.SIZE_FILL


func _scrolled(parent: Control, wide: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.custom_minimum_size.x = wide * unit
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	return column


func set_goal(item: String) -> void:
	goal = item
	refresh()


func refresh() -> void:
	if not is_node_ready():
		return
	chain = Chain.new()
	if not chain.items.has(goal):
		goal = _deepest()
	var plan := chain.plan(goal, amount, ways) if goal else {}
	_build_side(plan)
	_map.show_chain(chain, plan, goal, only_goal)
	_build_problems()


## The item with the longest way behind it makes the best first example.
func _deepest() -> String:
	var best := ""
	for key: String in chain.items:
		if best == "" or chain.depth(key) > chain.depth(best):
			best = key
	return best


func _build_side(plan: Dictionary) -> void:
	clear(_side)
	label(_side, "How much do I need?", "title")
	var pick := picker(Source.items(), goal, set_goal)
	titled(_side, "Goal", pick)
	var box := number_box(amount, 0.1, 100000, 0.1, func(to: float) -> void:
		amount = to
		_refresh_soon())
	box.suffix = "a day"
	titled(_side, "How many", box)
	var only := CheckBox.new()
	only.text = "show only what it needs"
	only.button_pressed = only_goal
	only.toggled.connect(func(on: bool) -> void:
		only_goal = on
		_refresh_soon())
	titled(_side, "Map", only)
	if plan.is_empty():
		label(_side, "No items yet. Definitions > Templates has ready-made factories.", "dim")
		return
	label(_side, "Machines", "title")
	if plan["machines"].is_empty():
		label(_side, "No machine makes it.", "dim")
	for key: String in plan["machines"]:
		var need: Dictionary = plan["machines"][key]
		var machine: String = key.get_slice("/", 0)
		var row := HBoxContainer.new()
		_side.add_child(row)
		var count := caption("%d ×" % ceili(need["count"] - 0.0001), 44)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.tooltip_text = "Exactly %s" % Source.short(need["count"])
		count.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(count)
		button(row, chain.machines[machine].name, func() -> void: go.call("machine", machine))
		var busy := caption("%s · busy %d%%" % [need["recipe"].name, roundi(100.0 * need["count"] / maxf(ceilf(need["count"] - 0.0001), 1.0))])
		busy.modulate.a = 0.65
		busy.clip_text = true
		busy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(busy)
	for item: String in plan["flows"]:
		var found := chain.makers(item)
		if found.size() > 1:
			var names := found.map(func(way: Dictionary) -> String: return "%s: %s" % [chain.machines[way["machine"]].name, chain.machines[way["machine"]].recipes[way["recipe"]].name])
			titled(_side, chain.items[item].name + " with", options(names, ways.get(item, 0), func(at: int) -> void:
				ways[item] = at
				_refresh_soon()))
	label(_side, "Raw materials a day", "title")
	var raw_total := 0.0
	for item: String in plan["raw"]:
		raw_total += plan["raw"][item]
		var from := chain.sources(item)
		var text := "%s %s" % [Source.short(plan["raw"][item]), chain.items[item].name]
		if from:
			var building: BuildingDef = chain.buildings[from[0]]
			for made: ItemDef in building.makes:
				if made and made.id() == item:
					text += "   = %d × %s" % [ceili(plan["raw"][item] / maxf(building.makes[made], 0.001)), building.name]
			label(_side, text)
		else:
			label(_side, text + "   nobody makes it", "warning")
	label(_side, "Gates and money", "title")
	var gate := maxf(float(Store.start_value("supply_gate_speed", 1.0)), 0.001)
	label(_side, "%d supply gates (%s items a day each)" % [ceili(raw_total / gate), Source.short(gate)])
	label(_side, "The machines cost %s%s." % [Source.price_text(plan["price"]), " and use %s every day" % Source.price_text(plan["running"]) if plan["running"] else ""])


func _refresh_soon() -> void:
	_on_definitions_changed()


## Everything that is wrong, with a button that goes there.
func _build_problems() -> void:
	clear(_found)
	var all: Array[Array] = []
	for key: String in chain.items:
		for text in chain.item_problems(chain.items[key]):
			all.append(["item", key, chain.items[key].name, text])
		if not chain.is_used(key) and MadeLists.has(FactoryLists.ITEM_KINDS, chain.items[key].kind) and MadeLists.value(FactoryLists.ITEM_KINDS, chain.items[key].kind, "pulled"):
			all.append(["item", key, chain.items[key].name, "A raw material nobody uses."])
	for key: String in chain.machines:
		for text in chain.machine_problems(chain.machines[key]):
			all.append(["machine", key, chain.machines[key].name, text])
	for key: String in chain.buildings:
		for text in chain.building_problems(chain.buildings[key]):
			all.append(["building", key, chain.buildings[key].name, text])
	label(_found, "%d things to look at" % all.size() if all else "Everything fits together.", "title")
	for each in all:
		var row := HBoxContainer.new()
		_found.add_child(row)
		button(row, each[2], func() -> void: go.call(each[0], each[1]))
		label(row, each[3]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
