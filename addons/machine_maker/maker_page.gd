@tool
extends ScrollContainer
## "New machine": from a few wishes to a finished machine with picture, recipe, cost and ports.
## Items it needs that do not exist yet are made along with it.

const Drawer = preload("machine_drawer.gd")
const Source = preload("factory_source.gd")
const Shapes = preload("res://addons/ui_kit/icon_shapes.gd")
const Icons = preload("res://addons/ui_kit/kit_icons.gd")
const PICTURES := "res://ui/pictures/"
const NEW := "new:"
const SIZES := {"2×1": Vector2i(2, 1), "2×2": Vector2i(2, 2), "3×2": Vector2i(3, 2), "3×3": Vector2i(3, 3), "4×3": Vector2i(4, 3), "1×1": Vector2i(1, 1)}

## The Machines page; its rows and buttons are used here.
var screen: Node
## Item key, or "new:Name" -> how many
var makes := {}
var from := {}
## "new:Name" -> {name, kind, shape, color}
var new_items := {}
var days := 1.0
var machine_name := ""
var group := ""
var machine_size := Vector2i(2, 2)
## -1: a fair one is worked out.
var cost := -1
var look := {}
var ports := true
var _box: VBoxContainer
var _result: Label
var _picture: TextureRect
var _busy := false


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	vertical_scroll_mode = SCROLL_MODE_RESERVE
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", roundi(6 * screen.unit))
	add_child(_box)


## item: what it shall make, if that is already known.
func begin(item := "") -> void:
	makes = {item: 1.0} if item else {}
	from = {}
	new_items = {}
	days = 1.0
	machine_name = ""
	group = ""
	cost = -1
	look = Drawer.by_chance()
	_show()


func _show() -> void:
	screen.clear(_box)
	screen.label(_box, "What does it make?", "title")
	_amounts(makes)
	screen.label(_box, "Out of what? (nothing: it makes it out of thin air, like a well)", "title")
	_amounts(from)
	screen.label(_box, "The machine", "title")
	var title := LineEdit.new()
	title.text = machine_name
	title.placeholder_text = suggested_name()
	title.text_changed.connect(func(text: String) -> void: machine_name = text)
	screen.titled(_box, "Name", title)
	var time: SpinBox = screen.number_box(days, 0.1, 30, 0.1, func(to: float) -> void:
		days = to
		_show_result())
	time.suffix = "days"
	screen.titled(_box, "One round takes", time)
	screen.titled(_box, "Group", screen.record_picker(FactoryLists.MACHINE_GROUPS, group, func(key: String) -> void: group = key, "(no group)"))
	var sizes := HFlowContainer.new()
	var together := ButtonGroup.new()
	for text: String in SIZES:
		var pick: Button = screen.button(sizes, text, func() -> void: machine_size = SIZES[text])
		pick.toggle_mode = true
		pick.button_group = together
		pick.button_pressed = SIZES[text] == machine_size
	screen.titled(_box, "Size", sizes)
	var in_out := CheckBox.new()
	in_out.text = "in on the left, out on the right"
	in_out.button_pressed = ports
	in_out.toggled.connect(func(on: bool) -> void: ports = on)
	screen.titled(_box, "Ports", in_out)
	var price: SpinBox = screen.number_box(maxi(cost, 0), 0, 100000, 5, func(to: float) -> void:
		cost = int(to) if to > 0.0 else -1
		_show_result())
	price.tooltip_text = "0: a fair cost, like your other machines"
	screen.titled(_box, "Cost (0 = fair)", price)
	_build_look()
	_result = screen.label(_box, "")
	var row := HBoxContainer.new()
	_box.add_child(row)
	screen.button(row, "Make it", func() -> void: await make())
	screen.button(row, "Cancel", func() -> void: screen.close_maker())
	_show_result()


func _build_look() -> void:
	screen.label(_box, "Its picture", "title")
	var row := HBoxContainer.new()
	_box.add_child(row)
	_picture = TextureRect.new()
	_picture.custom_minimum_size = Vector2(110, 110) * screen.unit
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture = Drawer.texture(look)
	row.add_child(_picture)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	for part: Array in [["body", "Body", Drawer.BODIES], ["top", "On top", Drawer.TOPS], ["front", "In front", Drawer.FRONTS]]:
		var names: Dictionary = part[2]
		screen.titled(column, part[1], screen.options(names.values(), names.keys().find(look[part[0]]), func(at: int) -> void: _set_look(part[0], names.keys()[at])))
	var colors := HBoxContainer.new()
	for key: String in ["color", "second", "front_color"]:
		var pick := ColorPickerButton.new()
		pick.color = Color(look[key])
		pick.custom_minimum_size = Vector2(44, 26) * screen.unit
		pick.color_changed.connect(func(to: Color) -> void: _set_look(key, "#" + to.to_html(false)))
		colors.add_child(pick)
	screen.button(colors, "Another one", func() -> void:
		look = Drawer.by_chance()
		_show())
	screen.titled(column, "Colors", colors)


func _set_look(part: String, to: String) -> void:
	look[part] = to
	_picture.texture = Drawer.texture(look)


## Items with amounts, a picker for one more and one for a new item.
func _amounts(amounts: Dictionary) -> void:
	var flow := HFlowContainer.new()
	_box.add_child(flow)
	for key: String in amounts:
		var panel := PanelContainer.new()
		var row := HBoxContainer.new()
		var both := VBoxContainer.new()
		panel.add_child(both)
		both.add_child(row)
		flow.add_child(panel)
		var picture := TextureRect.new()
		picture.texture = _icon_of(key)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(24, 24) * screen.unit
		row.add_child(picture)
		row.add_child(screen.number_box(amounts[key], 1, 1000, 1, func(to: float) -> void:
			amounts[key] = to
			_show_result()))
		row.add_child(screen.caption(name_of(key)))
		if new_items.has(key):
			var second := HBoxContainer.new()
			both.add_child(second)
			_new_item_boxes(second, key)
		screen.button(row, "×", func() -> void:
			amounts.erase(key)
			_show())
	var things: Array[Dictionary] = [{"key": "", "title": "+ Item...", "group": ""}]
	things.append_array(Source.items().filter(func(thing: Dictionary) -> bool: return not amounts.has(thing["key"])))
	for key: String in new_items:
		if not amounts.has(key):
			things.append({"key": key, "title": name_of(key), "group": "New"})
	var pick: OptionButton = screen.picker(things, "", func(key: String) -> void:
		if key:
			amounts[key] = 1.0
			_show())
	pick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	flow.add_child(pick)
	var typed := LineEdit.new()
	typed.placeholder_text = "or a new item: type its name, Enter"
	typed.custom_minimum_size.x = 230 * screen.unit
	typed.text_submitted.connect(func(text: String) -> void:
		if screen.plain(text):
			amounts[add_new_item(text.strip_edges())] = 1.0
			_show())
	flow.add_child(typed)


func add_new_item(title: String) -> String:
	var key := NEW + title
	if MadeLists.things("ItemDef").has(screen.plain(title)):
		return screen.plain(title)
	var kinds := MadeLists.records(FactoryLists.ITEM_KINDS).keys()
	new_items[key] = {"name": title, "kind": "part" if "part" in kinds else kinds[0], "shape": _shape_for(title), "color": "#" + Color.from_hsv(randf(), 0.4, 0.7).to_html(false)}
	return key


## "Steel gear" gets the shape "gear" if there is one with that name.
static func _shape_for(title: String) -> String:
	for word in title.to_lower().split(" ", false):
		for shape: String in Shapes.keys():
			if word == shape or word.trim_suffix("s") == shape.trim_suffix("s"):
				return shape
	return Shapes.keys().pick_random()


func _new_item_boxes(row: Control, key: String) -> void:
	var item: Dictionary = new_items[key]
	row.add_child(screen.record_picker(FactoryLists.ITEM_KINDS, item["kind"], func(kind: String) -> void: item["kind"] = kind))
	var shapes := Shapes.keys()
	var pick: OptionButton = screen.options(shapes.map(func(shape: String) -> String: return Shapes.title(shape)), shapes.find(item["shape"]), func(at: int) -> void:
		item["shape"] = shapes[at]
		_show())
	row.add_child(pick)
	var color := ColorPickerButton.new()
	color.color = Color(item["color"])
	color.custom_minimum_size = Vector2(30, 24) * screen.unit
	color.popup_closed.connect(func() -> void:
		item["color"] = "#" + color.color.to_html(false)
		_show())
	row.add_child(color)


func name_of(key: String) -> String:
	if new_items.has(key):
		return new_items[key]["name"]
	var item := MadeLists.thing("ItemDef", key) as ItemDef
	return item.name if item else key


func _icon_of(key: String) -> Texture2D:
	if new_items.has(key):
		return Shapes.picture(_item_settings(key), 64)
	var item := MadeLists.thing("ItemDef", key) as ItemDef
	return item.icon if item else null


func _item_settings(key: String) -> Dictionary:
	var settings := Shapes.start()
	settings["shape"] = new_items[key]["shape"]
	settings["color"] = new_items[key]["color"]
	return settings


func suggested_name() -> String:
	if makes.is_empty():
		return "New machine"
	var ending: String = {"furnace": "furnace", "press": "press", "mill": "mill", "bench": "workshop", "tank": "tank"}.get(look.get("body", ""), "machine")
	return "%s %s" % [name_of(makes.keys()[0]), ending]


## The machine without its files, to work out what it costs.
func _draft() -> MachineDef:
	var recipe := RecipeDef.new()
	recipe.days = days
	recipe.name = name_of(makes.keys()[0]) if makes else "New recipe"
	for key: String in from:
		recipe.inputs[_item_for(key)] = int(from[key])
	for key: String in makes:
		recipe.outputs[_item_for(key)] = int(makes[key])
	var made := MachineDef.new()
	made.recipes.append(recipe)
	return made


func _item_for(key: String) -> ItemDef:
	var item := MadeLists.thing("ItemDef", key) as ItemDef
	if item:
		return item
	var draft := ItemDef.new()
	draft.name = name_of(key)
	return draft


func _show_result() -> void:
	if makes.is_empty():
		_result.text = "Choose what it makes first."
		return
	var words := PackedStringArray()
	for key: String in makes:
		words.append("%s %s" % [Source.short(makes[key] / days), name_of(key)])
	var needs := PackedStringArray()
	for key: String in from:
		needs.append("%s %s" % [Source.short(from[key] / days), name_of(key)])
	_result.text = "Every day: %s%s. Costs %d %s." % [", ".join(words), " out of " + ", ".join(needs) if needs else "",
		cost if cost >= 0 else screen.chain().fair_cost(_draft()), Source.title_of("money")]


## Writes the pictures, the new items and the machine; returns the key of the machine.
func make() -> String:
	if makes.is_empty() or _busy:
		return ""
	_busy = true
	var title := machine_name.strip_edges() if machine_name.strip_edges() else suggested_name()
	var fair: int = cost if cost >= 0 else screen.chain().fair_cost(_draft())
	var used := new_items.keys().filter(func(key: String) -> bool: return makes.has(key) or from.has(key))
	DirAccess.make_dir_recursive_absolute(PICTURES)
	DirAccess.make_dir_recursive_absolute(ItemDef.FOLDER)
	var files := PackedStringArray([Drawer.write(look, screen.plain(title))])
	var pictures := {}
	for key: String in used:
		var path: String = PICTURES + screen.plain(name_of(key)) + ".svg"
		var number := 1
		while FileAccess.file_exists(path):
			number += 1
			path = "%s%s_%d.svg" % [PICTURES, screen.plain(name_of(key)), number]
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(Shapes.svg(_item_settings(key)))
		file.close()
		pictures[key] = path
		files.append(path)
	await Icons.take_in(files, get_tree())
	var items := {}
	for key: String in used:
		var item: ItemDef = screen.fresh(ItemDef.new())
		item.name = name_of(key)
		item.kind = new_items[key]["kind"]
		item.icon = load(pictures[key]) if ResourceLoader.exists(pictures[key]) else null
		var path: String = ItemDef.FOLDER + screen.plain(item.name) + ".tres"
		ResourceSaver.save(item, path)
		item.take_over_path(path)
		items[key] = item
	var recipe: RecipeDef = screen.fresh(RecipeDef.new())
	recipe.name = name_of(makes.keys()[0])
	recipe.days = days
	recipe.inputs.clear()
	recipe.outputs.clear()
	for key: String in from:
		recipe.inputs[items.get(key, MadeLists.thing("ItemDef", key))] = int(from[key])
	for key: String in makes:
		recipe.outputs[items.get(key, MadeLists.thing("ItemDef", key))] = int(makes[key])
	var made: MachineDef = screen.fresh(MachineDef.new())
	made.name = title
	made.group = group
	made.size = machine_size
	made.cost = fair
	made.color = Color(look["color"])
	made.icon = load(files[0]) if ResourceLoader.exists(files[0]) else null
	made.recipes.assign([recipe])
	made.input_ports.clear()
	made.output_ports.clear()
	if ports:
		for y in machine_size.y:
			made.input_ports.append(Vector3i(0, y, 2))
			made.output_ports.append(Vector3i(machine_size.x - 1, y, 0))
	var key: String = screen.add(made, title)
	screen.close_maker()
	_busy = false
	return key
