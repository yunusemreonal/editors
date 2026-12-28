@tool
extends "res://addons/ui_kit/list_screen.gd"
## The "Machines" page: every machine with its picture, size and ports, costs and recipes, and what follows from them.

const Source = preload("factory_source.gd")
const Chain = preload("chain.gd")
const Footprint = preload("footprint.gd")
const MakerPage = preload("maker_page.gd")

## Opens an item or another page: func(kind: String, key: String)
var go := Callable()
var maker: MakerPage
var _chain: Chain


func folder() -> String:
	return MachineDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is MachineDef


func make_new(title: String) -> Resource:
	var made := MachineDef.new()
	made.name = title
	if _group.selected > 0:
		made.group = _group.get_selected_metadata()
	return made


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "machine_groups"


func thing_name() -> String:
	return "machine"


func groups() -> Dictionary:
	return FactoryLists.MACHINE_GROUPS


func group_of(thing: Resource) -> String:
	return thing.group


func build_more(above: Container) -> void:
	button(above, "New machine...", open_maker, "From a few wishes: what it makes, how much, how big. Picture, cost and recipe are made for you.")
	maker = MakerPage.new()
	maker.screen = self
	maker.name = "New machine"
	pages.add_child(maker)
	pages.set_tab_hidden(pages.get_tab_idx_from_control(maker), true)


func open_maker() -> void:
	pages.set_tab_hidden(pages.get_tab_idx_from_control(maker), false)
	pages.current_tab = pages.get_tab_idx_from_control(maker)
	maker.begin()


func close_maker() -> void:
	pages.set_tab_hidden(pages.get_tab_idx_from_control(maker), true)
	pages.current_tab = 0


func refresh() -> void:
	_chain = null
	super()


func chain() -> Chain:
	if _chain == null:
		_chain = Chain.new()
	return _chain


func _on_changed(rebuild: bool) -> void:
	_chain = null
	super(rebuild)


func problems_of(thing: Resource) -> PackedStringArray:
	return chain().machine_problems(thing)


func table_columns() -> Array[Dictionary]:
	return [
		{"key": "name", "title": "Name", "type": "text"}, {"key": "group", "title": "Group", "type": "choice", "list": FactoryLists.MACHINE_GROUPS},
		{"key": "cost", "title": "Cost", "type": "whole"}, {"key": "speed", "title": "Speed", "type": "number"},
		{"key": "limit", "title": "Most", "type": "whole"},
		{"key": "wide", "title": "Wide", "type": "whole", "get": func(thing: MachineDef) -> int: return thing.size.x, "set": func(thing: MachineDef, to: int) -> void: thing.size.x = maxi(to, 1)},
		{"key": "high", "title": "High", "type": "whole", "get": func(thing: MachineDef) -> int: return thing.size.y, "set": func(thing: MachineDef, to: int) -> void: thing.size.y = maxi(to, 1)},
		{"key": "recipes", "title": "Recipes", "type": "text", "fixed": true, "get": func(thing: MachineDef) -> String:
			return ", ".join(PackedStringArray(thing.recipes.filter(func(recipe: RecipeDef) -> bool: return recipe != null).map(func(recipe: RecipeDef) -> String: return recipe.name)))},
		{"key": "about", "title": "Explanation", "type": "text"},
	]


func build_form(box: VBoxContainer) -> void:
	form(box, def, {
		"look": ["Name", func(to: Control, _name: String) -> void: look_row(to, "Name", "What it does (shown to the player)")],
		"group": ["Group", func(to: Control, name: String) -> void: titled(to, name, record_picker(FactoryLists.MACHINE_GROUPS, def.group, func(key: String) -> void:
			remember()
			def.group = key
			changed(), "(no group)"))],
		"color": ["Color", func(to: Control, name: String) -> void: color_row(to, name, def)],
		"footprint": ["Size and ports", _build_footprint],
		"cost": ["Cost", _build_cost],
		"also_costs": ["Also costs", func(to: Control, name: String) -> void: amounts_row(to, name, def.also_costs, Source.prices().filter(func(thing: Dictionary) -> bool: return thing["key"] != "money"), 1.0, "Paid besides the treasury when it is placed.")],
		"running": ["Uses every day", func(to: Control, name: String) -> void: amounts_row(to, name, def.running, Source.prices(), 0.5, "While it works. Items come from the storage of its building: coal, firewood, spare parts...")],
		"speed": ["Speed", func(to: Control, name: String) -> void: number_row(to, name, def, "speed", 0.1, 10.0, 0.05, "×", "2 = twice as fast as the days in its recipes")],
		"limit": ["Most in a building", func(to: Control, name: String) -> void: number_row(to, name, def, "limit", 0, 50, 1, "", "0 = no limit")],
		"holds_in": ["Inputs it holds", func(to: Control, name: String) -> void: number_row(to, name, def, "holds_in", 0, 50, 1, "× recipe", "0 = as usual (input_stock in game/values.gd)")],
		"holds_out": ["Items on its shelf", func(to: Control, name: String) -> void: number_row(to, name, def, "holds_out", 0, 100, 1, "", "0 = as usual (output_stock in game/values.gd)")],
		"recipes": ["Recipes", _build_recipes],
	})


func _build_footprint(box: Control, title: String) -> void:
	label(box, title, "title")
	var shape := Footprint.new()
	shape.machine = def
	shape.before_change.connect(remember)
	shape.changed.connect(changed)
	box.add_child(shape)
	var row := HFlowContainer.new()
	box.add_child(row)
	row.add_child(number_box(def.size.x, 1, 30, 1, func(to: float) -> void: _resize_machine(Vector2i(int(to), def.size.y))))
	row.add_child(caption("×"))
	row.add_child(number_box(def.size.y, 1, 30, 1, func(to: float) -> void: _resize_machine(Vector2i(def.size.x, int(to)))))
	button(row, "In left, out right", func() -> void:
		remember()
		def.input_ports.clear()
		def.output_ports.clear()
		for y in def.size.y:
			def.input_ports.append(Vector3i(0, y, 2))
			def.output_ports.append(Vector3i(def.size.x - 1, y, 0))
		changed(true))
	button(row, "No ports", func() -> void:
		remember()
		def.input_ports.clear()
		def.output_ports.clear()
		changed(true), "Without ports it takes from every conveyor that flows in and gives to those that flow away.")


func _resize_machine(to: Vector2i) -> void:
	remember()
	def.size = to
	Footprint.drop_outside_ports(def)
	changed(true)


func _build_cost(box: Control, title: String) -> void:
	var row := number_row(box, title, def, "cost", 0, 100000, 5, Source.title_of("money")).get_parent()
	button(row, "Fair: %d" % chain().fair_cost(def), func() -> void:
		remember()
		def.cost = chain().fair_cost(def)
		changed(true), "As much for what it makes as your other machines cost")


# --- Recipes ------------------------------------------------------------------


func _build_recipes(box: Control, title: String) -> void:
	label(box, title, "title")
	for at in def.recipes.size():
		if def.recipes[at]:
			_recipe_box(box, at)
	button(box, "+ Recipe", func() -> void:
		remember()
		var made: RecipeDef = fresh(RecipeDef.new())
		made.name = "New recipe"
		def.recipes.append(made)
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _recipe_box(parent: Control, at: int) -> void:
	var recipe: RecipeDef = def.recipes[at]
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	head.add_child(line(recipe, "name", "Name of the recipe"))
	button(head, "↑", _move_recipe.bind(at, -1)).disabled = at == 0
	button(head, "↓", _move_recipe.bind(at, 1)).disabled = at == def.recipes.size() - 1
	button(head, "Copy", func() -> void:
		remember()
		def.recipes.insert(at + 1, recipe.duplicate(true))
		changed(true))
	button(head, "×", func() -> void:
		remember()
		def.recipes.remove_at(at)
		changed(true), "Remove")
	var things := Source.items()
	form(box, recipe, {
		"inputs": ["From", func(to: Control, name: String) -> void: amounts_row(to, name, recipe.inputs, things)],
		"outputs": ["Makes", func(to: Control, name: String) -> void: amounts_row(to, name, recipe.outputs, things, 1.0, "The small number is how often it really comes out: 10% for something rare.", _chance_box.bind(recipe))],
		"days": ["Days", func(to: Control, name: String) -> void: number_row(to, name, recipe, "days", 0.1, 30, 0.1, "days")],
	})


func _chance_box(row: Control, item: ItemDef, recipe: RecipeDef) -> void:
	var chance := number_box(recipe.chance_of(item) * 100.0, 1, 100, 1, func(to: float) -> void:
		remember()
		if to >= 100.0:
			recipe.chances.erase(item)
		else:
			recipe.chances[item] = to / 100.0
		changed())
	chance.suffix = "%"
	chance.allow_greater = false
	chance.tooltip_text = "How often it really comes out"
	row.add_child(chance)


func _move_recipe(at: int, by: int) -> void:
	remember()
	var recipe: RecipeDef = def.recipes[at]
	def.recipes.remove_at(at)
	def.recipes.insert(at + by, recipe)
	changed(true)


# --- What follows -------------------------------------------------------------


func build_facts(box: VBoxContainer) -> void:
	label(box, "One machine, working all day", "title")
	for recipe: RecipeDef in def.recipes:
		if recipe == null:
			continue
		var words := PackedStringArray()
		for item: ItemDef in recipe.inputs:
			if item:
				words.append("−%s %s" % [Source.short(recipe.inputs[item] * def.speed / recipe.days), item.name])
		for item: ItemDef in recipe.outputs:
			if item:
				words.append("+%s %s" % [Source.short(Chain.per_day(def, recipe, item)), item.name])
		label(box, "%s: %s a day" % [recipe.name, ", ".join(words) if words else "nothing"])
	if def.running:
		label(box, "It uses %s every day while it works." % Source.price_text(def.running))
	label(box, "Where the items come from and go", "title")
	for item in _items_of(def):
		var row := HFlowContainer.new()
		box.add_child(row)
		var made_by := _names(chain().makers(item.id()), true) + chain().sources(item.id()).map(func(key: String) -> String: return chain().buildings[key].name)
		var used_by := _names(chain().users(item.id()), true)
		button(row, item.name, func() -> void: go.call("item", item.id()), "Open the item")
		row.add_child(caption("from %s" % ", ".join(PackedStringArray(made_by)) if made_by else "nobody makes it"))
		if used_by:
			row.add_child(caption("· for %s" % ", ".join(PackedStringArray(used_by))))
	button(box, "Show the production chain", func() -> void: go.call("chain", _first_product())).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _items_of(machine: MachineDef) -> Array[ItemDef]:
	var result: Array[ItemDef] = []
	for recipe: RecipeDef in machine.recipes:
		if recipe:
			for item: ItemDef in recipe.inputs.keys() + recipe.outputs.keys():
				if item and item not in result:
					result.append(item)
	return result


func _first_product() -> String:
	for recipe: RecipeDef in def.recipes:
		if recipe and recipe.outputs and recipe.outputs.keys()[0]:
			return recipe.outputs.keys()[0].id()
	return ""


func _names(ways: Array[Dictionary], but_me := false) -> Array:
	var result := []
	for way in ways:
		var name: String = chain().machines[way["machine"]].name
		if name not in result and not (but_me and way["machine"] == def.id()):
			result.append(name)
	return result


func _delete_note(_key: String) -> String:
	return "Ones placed in buildings or waiting in storage are removed when a save is loaded."
