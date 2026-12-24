@tool
extends ScrollContainer
## Machine Maker panel. Pick a machine or press "New machine"; set its name, color, icon, size,
## ports, cost and recipes here. Every change is saved to the file right away.
## Machines:  res://mechanics/factory/machines/   Items:  res://mechanics/factory/items/

const MACHINES := "res://mechanics/factory/machines/"
const ITEMS := "res://mechanics/factory/items/"
## Values of the game (res://game/values.gd).
const Store = preload("res://addons/ui_kit/scripts/store.gd")
const MachineDef = preload("res://mechanics/factory/defs/machine_def.gd")
const RecipeDef = preload("res://mechanics/factory/defs/recipe_def.gd")
const ItemDef = preload("res://mechanics/factory/defs/item_def.gd")
const Footprint = preload("footprint.gd")
const KINDS := ["Raw material", "Part", "Weapon"]
const BUILDINGS := "res://mechanics/factory/buildings/"
const ROOMS := "res://mechanics/factory/rooms/"
const RoomDef = preload("res://mechanics/factory/defs/room_def.gd")
const BuildingDef = preload("res://mechanics/factory/defs/building_def.gd")
const RoomGrid = preload("room_grid.gd")
## Icon Maker window of the UI Kit.
const Icons = preload("res://addons/ui_kit/kit_icons.gd")

var editor: EditorInterface
var machine: Resource

var _icon_maker: Icons
var _box: VBoxContainer
var _picker: OptionButton
var _body: VBoxContainer
var _paths: PackedStringArray = []
var _machine_page: VBoxContainer
var _item_page: VBoxContainer
var _item_list: VBoxContainer
var _item_filter := -1
var _item_search := ""
var _confirm: ConfirmationDialog
var _room_page: VBoxContainer
var _room_picker: OptionButton
var _room_body: VBoxContainer
var _room_paths: PackedStringArray = []
var room: Resource
var _building_page: VBoxContainer
var _building_picker: OptionButton
var _building_body: VBoxContainer
var _building_paths: PackedStringArray = []
var building: Resource


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_box)
	# Tabs at the top: Machines / Items / Rooms / Buildings.
	var tabs := TabBar.new()
	tabs.add_tab("Machines")
	tabs.add_tab("Items")
	tabs.add_tab("Rooms")
	tabs.add_tab("Buildings")
	_box.add_child(tabs)
	_machine_page = VBoxContainer.new()
	_box.add_child(_machine_page)
	_item_page = VBoxContainer.new()
	_item_page.add_theme_constant_override("separation", 6)
	_item_page.hide()
	_box.add_child(_item_page)
	_room_page = VBoxContainer.new()
	_room_page.add_theme_constant_override("separation", 6)
	_room_page.hide()
	_box.add_child(_room_page)
	_building_page = VBoxContainer.new()
	_building_page.add_theme_constant_override("separation", 6)
	_building_page.hide()
	_box.add_child(_building_page)
	tabs.tab_changed.connect(func(i: int) -> void:
		_machine_page.visible = i == 0
		_item_page.visible = i == 1
		_room_page.visible = i == 2
		_building_page.visible = i == 3
		if i == 1:
			_fill_items()
		elif i == 3:
			_fill_buildings(building.resource_path if building else "")
		elif i == 2:
			_fill_rooms(room.resource_path if room else "")
		else:
			_build())
	_confirm = ConfirmationDialog.new()
	_confirm.ok_button_text = "Delete"
	_confirm.cancel_button_text = "Cancel"
	add_child(_confirm)
	_build_item_page()
	_build_room_page()
	_build_building_page()
	var top := HBoxContainer.new()
	_machine_page.add_child(top)
	_picker = OptionButton.new()
	_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picker.item_selected.connect(func(i: int) -> void: _open(_paths[i]))
	top.add_child(_picker)
	top.add_child(_button("New machine", _new_machine))
	top.add_child(_button("Duplicate", _copy_machine))
	var remove := _button("Delete", _ask_delete_machine)
	remove.modulate = Color(1, 0.6, 0.55)
	top.add_child(remove)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 6)
	_machine_page.add_child(_body)
	_fill_picker()
	if not _paths.is_empty():
		_open(_paths[0])


# --- Machine list -------------------------------------------------------------


func _fill_picker(select := "") -> void:
	_picker.clear()
	_paths = _files(MACHINES)
	for path in _paths:
		var res: Resource = load(path)
		_picker.add_item("%s  (%s)" % [res.get("name"), path.get_file().get_basename()])
	var at := _paths.find(select)
	if at >= 0:
		_picker.select(at)


func _files(folder: String) -> PackedStringArray:
	var result: PackedStringArray = []
	if not DirAccess.dir_exists_absolute(folder):
		DirAccess.make_dir_recursive_absolute(folder)
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".tres"):
			result.append(folder + file)
	result.sort()
	return result


func _open(path: String) -> void:
	machine = load(path)
	_build()


func _new_machine() -> void:
	var def: Resource = MachineDef.new()
	def.name = "New machine"
	_save_as(def, MACHINES, "new_machine")


func _copy_machine() -> void:
	if machine == null:
		return
	var copy: Resource = machine.duplicate(true)
	copy.name = "%s copy" % machine.name
	_save_as(copy, MACHINES, _slug(copy.name))


func _ask_delete_machine() -> void:
	if machine == null:
		return
	var text := "Delete the machine \"%s\"?\n\n" % machine.name
	text += "Ones placed in buildings or waiting in storage are removed when a save is loaded.\n"
	text += "The file goes to the recycle bin and can be restored from there."
	_confirm.dialog_text = text
	for c in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(c["callable"])
	var target: Resource = machine
	_confirm.confirmed.connect(func() -> void: _delete_machine(target), CONNECT_ONE_SHOT)
	_confirm.popup_centered(Vector2i(420, 0))


func _delete_machine(target: Resource) -> void:
	var path: String = target.resource_path
	if OS.move_to_trash(ProjectSettings.globalize_path(path)) != OK:
		DirAccess.remove_absolute(path)
	_scan()
	machine = null
	_fill_picker()
	if not _paths.is_empty():
		_picker.select(0)
		_open(_paths[0])
	else:
		_build()


func _save_as(res: Resource, folder: String, id: String) -> void:
	var path := folder + id + ".tres"
	var n := 2
	while FileAccess.file_exists(path):
		path = "%s%s_%d.tres" % [folder, id, n]
		n += 1
	ResourceSaver.save(res, path)
	res.take_over_path(path)
	_scan()
	if folder == MACHINES:
		_fill_picker(path)
		_open(path)
	else:
		_build()


func _save() -> void:
	if machine:
		ResourceSaver.save(machine, machine.resource_path)


func _scan() -> void:
	if editor:
		editor.get_resource_filesystem().scan()


## "Powder mill" -> "powder_mill"
func _slug(text: String) -> String:
	var map := {"ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ş": "s", "ü": "u", "â": "a", "î": "i", "û": "u"}
	var out := ""
	for ch in text.to_lower():
		var c: String = map.get(ch, ch)
		out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.strip_edges().trim_prefix("_").trim_suffix("_") if out != "" else "new"


# --- Panel --------------------------------------------------------------------


func _build() -> void:
	for child in _body.get_children():
		child.queue_free()
	if machine == null:
		return
	# Name, description, color, icon
	var name_edit := LineEdit.new()
	name_edit.text = machine.name
	name_edit.placeholder_text = "Machine name"
	name_edit.text_changed.connect(func(t: String) -> void:
		machine.name = t
		_save())
	name_edit.text_submitted.connect(func(_t: String) -> void: _fill_picker(machine.resource_path))
	_body.add_child(_row("Name", name_edit))
	var about := LineEdit.new()
	about.text = machine.about
	about.placeholder_text = "What it does (shown as a tooltip in the game)"
	about.text_changed.connect(func(t: String) -> void:
		machine.about = t
		_save())
	_body.add_child(_row("Description", about))
	var looks := HBoxContainer.new()
	var color := ColorPickerButton.new()
	color.color = machine.color
	color.custom_minimum_size = Vector2(60, 0)
	color.color_changed.connect(func(c: Color) -> void:
		machine.color = c
		_footprint_redraw()
		_save())
	looks.add_child(color)
	looks.add_child(_icon_slot(machine, "Icon: drag a picture here from the file system"))
	_body.add_child(_row("Appearance", looks))

	# Footprint and ports
	var shape := Footprint.new()
	shape.name = "Footprint"
	shape.machine = machine
	shape.changed.connect(_save)
	_body.add_child(_title("Size and ports"))
	_body.add_child(shape)
	_body.add_child(_note("Without ports the machine takes and gives on every side. With ports, only through them."))

	# Cost
	_body.add_child(_title("Cost to place (treasury)"))
	var spin := SpinBox.new()
	spin.max_value = 100000
	spin.step = 5
	spin.custom_minimum_size.x = 120
	spin.value = machine.cost
	spin.value_changed.connect(func(v: float) -> void:
		machine.cost = int(v)
		_save())
	_body.add_child(spin)

	# Recipes
	_body.add_child(_title("Recipes"))
	for recipe: Resource in machine.recipes:
		_body.add_child(_recipe_panel(recipe))
	_body.add_child(_button("+ Add recipe", func() -> void:
		var list: Array[RecipeDef] = machine.recipes.duplicate()
		var recipe: Resource = RecipeDef.new()
		recipe.name = "New recipe"
		list.append(recipe)
		machine.recipes = list
		_save()
		_build()))

	_body.add_child(_note("To add, edit or delete items, go to the Items tab above."))
	_body.add_child(_button("Open in the Inspector (all settings)", func() -> void:
		if editor:
			editor.edit_resource(machine)))


func _footprint_redraw() -> void:
	var shape := _body.get_node_or_null("Footprint")
	if shape:
		shape.queue_redraw()


func _recipe_panel(recipe: Resource) -> Control:
	var panel := PanelContainer.new()
	var box := VBoxContainer.new()
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := LineEdit.new()
	title.text = recipe.name
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_changed.connect(func(t: String) -> void:
		recipe.name = t
		_save())
	head.add_child(title)
	var days := SpinBox.new()
	days.min_value = 0.1
	days.max_value = 30
	days.step = 0.1
	days.suffix = "days"
	days.value = recipe.days
	days.value_changed.connect(func(v: float) -> void:
		recipe.days = v
		_save())
	head.add_child(days)
	head.add_child(_button("Delete", func() -> void:
		var list: Array[RecipeDef] = machine.recipes.duplicate()
		list.erase(recipe)
		machine.recipes = list
		_save()
		_build()))
	box.add_child(_side(recipe, "inputs", "Input"))
	box.add_child(_side(recipe, "outputs", "Output"))
	return panel


## One side of a recipe: items and counts, + adds an item.
func _side(recipe: Resource, key: String, label: String) -> Control:
	var row := HFlowContainer.new()
	var caption := Label.new()
	caption.text = label + ":"
	caption.custom_minimum_size.x = 44
	row.add_child(caption)
	var side: Dictionary = recipe.get(key)
	for item: Resource in side:
		if item == null:
			continue
		var chip := HBoxContainer.new()
		var picture := TextureRect.new()
		picture.texture = item.icon
		picture.custom_minimum_size = Vector2(18, 18)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.tooltip_text = item.name
		chip.add_child(picture)
		var count := SpinBox.new()
		count.min_value = 1
		count.max_value = 99
		count.value = side[item]
		count.suffix = item.name
		count.value_changed.connect(func(v: float) -> void:
			var copy: Dictionary[ItemDef, int] = recipe.get(key).duplicate()
			copy[item as ItemDef] = int(v)
			recipe.set(key, copy)
			_save())
		chip.add_child(count)
		chip.add_child(_button("×", func() -> void:
			var copy: Dictionary[ItemDef, int] = recipe.get(key).duplicate()
			copy.erase(item as ItemDef)
			recipe.set(key, copy)
			_save()
			_build()))
		row.add_child(chip)
	var add := OptionButton.new()
	add.add_theme_constant_override("icon_max_width", 18)
	add.get_popup().add_theme_constant_override("icon_max_width", 18)
	add.add_item("+ item")
	var paths := _files(ITEMS)
	for path in paths:
		var it: Resource = load(path)
		if it.icon:
			add.add_icon_item(it.icon, it.name)
		else:
			add.add_item(it.name)
	add.item_selected.connect(func(i: int) -> void:
		if i == 0:
			return
		var copy: Dictionary[ItemDef, int] = recipe.get(key).duplicate()
		copy[load(paths[i - 1]) as ItemDef] = 1
		recipe.set(key, copy)
		_save()
		_build())
	row.add_child(add)
	return row


# --- Buildings tab ------------------------------------------------------------


func _build_building_page() -> void:
	var top := HBoxContainer.new()
	_building_page.add_child(top)
	_building_picker = OptionButton.new()
	_building_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_building_picker.item_selected.connect(func(i: int) -> void: _open_building(_building_paths[i]))
	top.add_child(_building_picker)
	top.add_child(_button("New building", func() -> void:
		var def: Resource = BuildingDef.new()
		def.name = "New building"
		_new_file(def, BUILDINGS, "new_building", _fill_buildings)))
	top.add_child(_button("Duplicate", func() -> void:
		if building:
			var copy: Resource = building.duplicate()
			copy.name = "%s copy" % building.name
			_new_file(copy, BUILDINGS, _slug(copy.name), _fill_buildings)))
	var remove := _button("Delete", func() -> void:
		if building == null:
			return
		_ask("Delete the building \"%s\"?\n\nOnes raised in the game are removed when a save is loaded.\nThe file goes to the recycle bin." % building.name, func() -> void:
			_trash(building.resource_path)
			building = null
			_fill_buildings()))
	remove.modulate = Color(1, 0.6, 0.55)
	top.add_child(remove)
	_building_body = VBoxContainer.new()
	_building_body.add_theme_constant_override("separation", 6)
	_building_page.add_child(_building_body)


func _fill_buildings(select := "") -> void:
	_building_picker.clear()
	_building_paths = _files(BUILDINGS)
	for path in _building_paths:
		_building_picker.add_item(load(path).name)
	var at := _building_paths.find(select)
	if at < 0 and not _building_paths.is_empty():
		at = 0
	if at >= 0:
		_building_picker.select(at)
		_open_building(_building_paths[at])
	else:
		building = null
		_build_building()


func _open_building(path: String) -> void:
	building = load(path)
	_build_building()


func _save_building() -> void:
	if building:
		ResourceSaver.save(building, building.resource_path)


func _build_building() -> void:
	for child in _building_body.get_children():
		child.queue_free()
	if building == null:
		_building_body.add_child(_note("No buildings yet. Start with New building."))
		return
	var b := building
	var save := _save_building
	var head := HBoxContainer.new()
	head.add_child(_icon_slot(b, "Icon on the map: drag a picture here", true))
	var title := LineEdit.new()
	title.text = b.name
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_changed.connect(func(t: String) -> void:
		if t.strip_edges() != "":
			b.name = t
			save.call())
	head.add_child(title)
	_building_body.add_child(head)
	var about := LineEdit.new()
	about.text = b.about
	about.placeholder_text = "Description (shown in the build menu)"
	about.text_changed.connect(func(t: String) -> void:
		b.about = t
		save.call())
	_building_body.add_child(about)
	# Kind: building with an interior / production building / depot.
	var kind := OptionButton.new()
	for k in ["Building with an interior (workshop, factory)", "Production building (lumber camp, mine)", "Depot"]:
		kind.add_item(k)
	kind.select(2 if b.depot else (0 if b.interior else 1))
	kind.item_selected.connect(func(i: int) -> void:
		b.interior = i == 0
		b.depot = i == 2
		if i != 1:
			b.produces = null
		save.call()
		_build_building())
	_building_body.add_child(_row("Kind", kind))
	_building_body.add_child(_row("Cost (treasury)", _spin(b.cost, 0, 100000, func(v: float) -> void:
		b.cost = int(v)
		save.call())))
	_building_body.add_child(_row("Most per province", _spin(b.per_province, 1, 20, func(v: float) -> void:
		b.per_province = int(v)
		save.call())))
	if b.depot:
		_building_body.add_child(_row("Room it adds", _spin(b.storage, 0, 100000, func(v: float) -> void:
			b.storage = int(v)
			save.call())))
		_building_body.add_child(_note("Depot: has no items of its own; adds this much room to the storage of every building in the province."))
		return
	_building_body.add_child(_row("Storage", _spin(b.storage, 0, 100000, func(v: float) -> void:
		b.storage = int(v)
		save.call())))
	if b.interior:
		var size := HBoxContainer.new()
		size.add_child(_spin(b.grid.x, 2, 30, func(v: float) -> void:
			b.grid = Vector2i(int(v), b.grid.y)
			save.call(), "W "))
		size.add_child(_spin(b.grid.y, 2, 20, func(v: float) -> void:
			b.grid = Vector2i(b.grid.x, int(v))
			save.call(), "H "))
		_building_body.add_child(_row("Interior (cells)", size))
		_building_body.add_child(_note("You can go inside and place benches, gates and conveyors. The size is the number of cells inside."))
		return
	# Production building.
	var item := OptionButton.new()
	var paths := _files(ITEMS)
	item.add_item("(choose)")
	for path in paths:
		var it: Resource = load(path)
		if it.icon:
			item.add_icon_item(it.icon, it.name)
		else:
			item.add_item(it.name)
		if b.produces and b.produces.resource_path == path:
			item.select(item.item_count - 1)
	item.item_selected.connect(func(i: int) -> void:
		b.produces = load(paths[i - 1]) if i > 0 else null
		save.call())
	_building_body.add_child(_row("Makes", item))
	_building_body.add_child(_row("Per day", _spin(b.per_day, 0.1, 1000, func(v: float) -> void:
		b.per_day = v
		save.call(), "", 0.1)))
	_building_body.add_child(_note("Production building: makes this item by itself every day, more if the province has that resource. Items move to workshops and factories in the same state."))


func _spin(value: float, low: float, high: float, changed: Callable, prefix := "", step := 1.0) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.value = value
	spin.prefix = prefix
	spin.value_changed.connect(changed)
	return spin


## Saves the new file under a unique name and opens the list with it.
func _new_file(res: Resource, folder: String, id: String, refill: Callable) -> void:
	var path := folder + id + ".tres"
	var n := 2
	while FileAccess.file_exists(path):
		path = "%s%s_%d.tres" % [folder, id, n]
		n += 1
	ResourceSaver.save(res, path)
	res.take_over_path(path)
	_scan()
	refill.call(path)


func _ask(text: String, action: Callable) -> void:
	_confirm.dialog_text = text
	for c in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(c["callable"])
	_confirm.confirmed.connect(action, CONNECT_ONE_SHOT)
	_confirm.popup_centered(Vector2i(420, 0))


func _trash(path: String) -> void:
	if OS.move_to_trash(ProjectSettings.globalize_path(path)) != OK:
		DirAccess.remove_absolute(path)
	_scan()


# --- Rooms tab ----------------------------------------------------------------


func _build_room_page() -> void:
	var top := HBoxContainer.new()
	_room_page.add_child(top)
	_room_picker = OptionButton.new()
	_room_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_picker.item_selected.connect(func(i: int) -> void: _open_room(_room_paths[i]))
	top.add_child(_room_picker)
	top.add_child(_button("New room", func() -> void: _new_room(1)))
	var remove := _button("Delete", _ask_delete_room)
	remove.modulate = Color(1, 0.6, 0.55)
	top.add_child(remove)
	_room_body = VBoxContainer.new()
	_room_body.add_theme_constant_override("separation", 6)
	_room_page.add_child(_room_body)


func _fill_rooms(select := "") -> void:
	_room_picker.clear()
	_room_paths = _files(ROOMS)
	for path in _room_paths:
		var res: Resource = load(path)
		_room_picker.add_item(res.name)
	var at := _room_paths.find(select)
	if at < 0 and not _room_paths.is_empty():
		at = 0
	if at >= 0:
		_room_picker.select(at)
		_open_room(_room_paths[at])
	else:
		room = null
		_build_room()


func _new_room(mode: int) -> void:
	var def: Resource = RoomDef.new()
	def.name = "New room"
	def.mode = mode
	var path := ROOMS + _slug(def.name) + ".tres"
	var n := 2
	while FileAccess.file_exists(path):
		path = "%s%s_%d.tres" % [ROOMS, _slug(def.name), n]
		n += 1
	ResourceSaver.save(def, path)
	def.take_over_path(path)
	_scan()
	_fill_rooms(path)


func _open_room(path: String) -> void:
	room = load(path)
	_build_room()


func _save_room() -> void:
	if room:
		ResourceSaver.save(room, room.resource_path)


func _build_room() -> void:
	for child in _room_body.get_children():
		child.queue_free()
	if room == null:
		_room_body.add_child(_note("No rooms yet. Start with New room."))
		return
	var title := LineEdit.new()
	title.text = room.name
	title.text_changed.connect(func(t: String) -> void:
		if t.strip_edges() != "":
			room.name = t
			_save_room())
	_room_body.add_child(_row("Name", title))
	_room_body.add_child(_note("A room is a ready-made template: once placed in a building, its benches and conveyors become separate parts. Players can also save their own templates from inside a building."))
	var look := HBoxContainer.new()
	look.add_child(_icon_slot(room, "Icon: drag a picture here (if empty, the icon of the first bench)", true))
	var color := ColorPickerButton.new()
	color.color = room.color
	color.custom_minimum_size = Vector2(60, 30)
	color.color_changed.connect(func(c: Color) -> void:
		room.color = c
		_save_room())
	look.add_child(color)
	var w := SpinBox.new()
	w.min_value = 1
	w.max_value = 14
	w.value = room.size.x
	w.prefix = "Width"
	var h := SpinBox.new()
	h.min_value = 1
	h.max_value = 9
	h.value = room.size.y
	h.prefix = "Height"
	look.add_child(w)
	look.add_child(h)
	_room_body.add_child(look)
	var about := LineEdit.new()
	about.text = room.about
	about.placeholder_text = "Description (shown to the player)"
	about.text_changed.connect(func(t: String) -> void:
		room.about = t
		_save_room())
	_room_body.add_child(about)
	# Tool: bench or conveyor.
	var tools := HBoxContainer.new()
	var pick := OptionButton.new()
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var keys: Array[String] = []
	for path in _files(MACHINES):
		var m: Resource = load(path)
		if m.icon:
			pick.add_icon_item(m.icon, m.name)
		else:
			pick.add_item(m.name)
		keys.append(path.get_file().get_basename())
	pick.add_item("Conveyor")
	keys.append("belt")
	tools.add_child(pick)
	var turn := Button.new()
	turn.text = "Rotate ↻"
	tools.add_child(turn)
	_room_body.add_child(tools)
	var grid: Control = RoomGrid.new()
	grid.room = room
	grid.tool = keys[0] if not keys.is_empty() else ""
	_room_body.add_child(grid)
	var summary := _note("")
	_room_body.add_child(summary)
	pick.item_selected.connect(func(i: int) -> void: grid.tool = keys[i])
	turn.pressed.connect(func() -> void:
		grid.bench_rot = (grid.bench_rot + 1) % 4
		grid.belt_dir = (grid.belt_dir + 1) % 4
		grid.queue_redraw())
	var resize := func(_v: float) -> void:
		room.size = Vector2i(int(w.value), int(h.value))
		_save_room()
		grid.queue_redraw()
		summary.text = _room_summary()
	w.value_changed.connect(resize)
	h.value_changed.connect(resize)
	grid.edited.connect(func() -> void:
		_save_room()
		summary.text = _room_summary())
	summary.text = _room_summary()
	_room_body.add_child(_note("Left click: place the selected bench (or conveyor). Right click: remove. Rotate turns the bench and the conveyor direction."))


func _room_summary() -> String:
	var cost := 0
	var recipes := {}
	for bench: Dictionary in room.benches:
		var path: String = MACHINES + str(bench.get("type", "")) + ".tres"
		if not ResourceLoader.exists(path):
			continue
		var m: Resource = load(path)
		cost += m.cost
		for r: Resource in m.recipes:
			if r:
				recipes[r] = recipes.get(r, 0) + 1
	cost += room.belts.size() * int(Store.start_value("belt_cost"))
	var lines := PackedStringArray(["%d benches, %d conveyors · cost %d Treasury" % [room.benches.size(), room.belts.size(), cost]])
	return "\n".join(lines)


func _ask_delete_room() -> void:
	if room == null:
		return
	_confirm.dialog_text = "Delete the room \"%s\"?\n\nBenches placed with it stay where they are.\nThe file goes to the recycle bin." % room.name
	for c in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(c["callable"])
	var target: Resource = room
	_confirm.confirmed.connect(func() -> void:
		if OS.move_to_trash(ProjectSettings.globalize_path(target.resource_path)) != OK:
			DirAccess.remove_absolute(target.resource_path)
		_scan()
		room = null
		_fill_rooms(), CONNECT_ONE_SHOT)
	_confirm.popup_centered(Vector2i(420, 0))


# --- Items tab ----------------------------------------------------------------


func _build_item_page() -> void:
	_item_page.add_child(_title("New item"))
	var add_row := HBoxContainer.new()
	var new_name := LineEdit.new()
	new_name.placeholder_text = "Name (e.g. Gunpowder)"
	new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_row.add_child(new_name)
	var new_kind := OptionButton.new()
	for k in KINDS:
		new_kind.add_item(k)
	new_kind.select(1)
	add_row.add_child(new_kind)
	var create := func() -> void:
		var text := new_name.text.strip_edges()
		if text == "":
			return
		var item: Resource = ItemDef.new()
		item.name = text
		item.kind = new_kind.selected
		new_name.text = ""
		_save_as(item, ITEMS, _slug(text))
		_fill_items()
	new_name.text_submitted.connect(func(_t: String) -> void: create.call())
	add_row.add_child(_button("Add", create))
	_item_page.add_child(add_row)
	_item_page.add_child(HSeparator.new())
	# Filter: by kind and by name.
	var filter_row := HBoxContainer.new()
	var kinds := OptionButton.new()
	kinds.add_item("All")
	for k in KINDS:
		kinds.add_item(k)
	kinds.item_selected.connect(func(i: int) -> void:
		_item_filter = i - 1
		_fill_items())
	filter_row.add_child(kinds)
	var search := LineEdit.new()
	search.placeholder_text = "Search..."
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(t: String) -> void:
		_item_search = t.strip_edges().to_lower()
		_fill_items())
	filter_row.add_child(search)
	_item_page.add_child(filter_row)
	_item_list = VBoxContainer.new()
	_item_list.add_theme_constant_override("separation", 4)
	_item_page.add_child(_item_list)


func _fill_items() -> void:
	for child in _item_list.get_children():
		child.queue_free()
	var shown := 0
	for path in _files(ITEMS):
		var item: Resource = load(path)
		if _item_filter >= 0 and item.kind != _item_filter:
			continue
		if _item_search != "" and not str(item.name).to_lower().contains(_item_search) and not path.get_file().contains(_item_search):
			continue
		_item_list.add_child(_item_card(item))
		shown += 1
	if shown == 0:
		_item_list.add_child(_note("No items match this filter."))


func _item_card(item: Resource) -> Control:
	var card := PanelContainer.new()
	var box := VBoxContainer.new()
	card.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	row.add_child(_icon_slot(item, "Icon: drag a picture here", true))
	var title := LineEdit.new()
	title.text = item.name
	title.placeholder_text = "The name cannot be empty"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_changed.connect(func(t: String) -> void:
		# The name cannot be empty: no nameless items in the game.
		if t.strip_edges() == "":
			return
		item.name = t
		ResourceSaver.save(item, item.resource_path))
	row.add_child(title)
	var kind := OptionButton.new()
	for k in KINDS:
		kind.add_item(k)
	kind.select(item.kind)
	kind.item_selected.connect(func(i: int) -> void:
		item.kind = i
		ResourceSaver.save(item, item.resource_path))
	row.add_child(kind)
	var about := LineEdit.new()
	about.text = item.get("about") if item.get("about") != null else ""
	about.placeholder_text = "Description (shown to the player)"
	about.text_changed.connect(func(t: String) -> void:
		item.set("about", t)
		ResourceSaver.save(item, item.resource_path))
	box.add_child(about)
	var info := HBoxContainer.new()
	box.add_child(info)
	var uses := _uses_of(item)
	var where := Label.new()
	where.text = "Key: %s · %s" % [item.resource_path.get_file().get_basename(), _uses_text(uses)]
	where.modulate.a = 0.6
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	where.custom_minimum_size.x = 120
	info.add_child(where)
	info.add_child(_button("Duplicate", func() -> void:
		var copy: Resource = item.duplicate()
		copy.name = "%s copy" % item.name
		_save_as(copy, ITEMS, _slug(copy.name))
		_fill_items()))
	var remove := _button("Delete", func() -> void: _ask_delete(item))
	remove.modulate = Color(1, 0.6, 0.55)
	info.add_child(remove)
	return card


## Machines that use the item (with their recipes) and buildings that make it.
func _uses_of(item: Resource) -> Dictionary:
	var result := {"machines": [], "buildings": []}
	for path in _files(MACHINES):
		var def: Resource = load(path)
		for recipe: Resource in def.recipes:
			if recipe == null:
				continue
			for side in ["inputs", "outputs"]:
				for it: Resource in recipe.get(side):
					if it == item or (it and it.resource_path == item.resource_path):
						result["machines"].append([def, recipe, side])
	for path in _files(BUILDINGS):
		var b: Resource = load(path)
		var made: Resource = b.get("produces")
		if made and made.resource_path == item.resource_path:
			result["buildings"].append(b)
	return result


func _uses_text(uses: Dictionary) -> String:
	var parts: PackedStringArray = []
	for use: Array in uses["machines"]:
		parts.append("%s: %s (%s)" % [use[0].name, use[1].name, "input" if use[2] == "inputs" else "output"])
	for b: Resource in uses["buildings"]:
		parts.append("made by %s" % b.name)
	return "Not used anywhere" if parts.is_empty() else "Used in: " + ", ".join(parts)


func _ask_delete(item: Resource) -> void:
	var uses := _uses_of(item)
	var text := "Delete \"%s\"?\n\n" % item.name
	if uses["machines"].is_empty() and uses["buildings"].is_empty():
		text += "Not used anywhere."
	else:
		text += _uses_text(uses) + "\n\nDeleting removes it from these recipes; buildings that make it will no longer make anything."
	text += "\n\nThe file goes to the recycle bin and can be restored from there."
	text += "\nThese items in old saves will no longer show up in the game."
	_confirm.dialog_text = text
	for c in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(c["callable"])
	_confirm.confirmed.connect(func() -> void: _delete_item(item, uses), CONNECT_ONE_SHOT)
	_confirm.popup_centered(Vector2i(420, 0))


func _delete_item(item: Resource, uses: Dictionary) -> void:
	# Removes it from recipes.
	var touched := {}
	for use: Array in uses["machines"]:
		var recipe: Resource = use[1]
		var side: Dictionary = recipe.get(use[2]).duplicate()
		for it: Resource in side.keys():
			if it == item or (it and it.resource_path == item.resource_path):
				side.erase(it)
		recipe.set(use[2], side)
		touched[use[0]] = true
	for def: Resource in touched:
		ResourceSaver.save(def, def.resource_path)
	for b: Resource in uses["buildings"]:
		b.set("produces", null)
		ResourceSaver.save(b, b.resource_path)
	var path: String = item.resource_path
	var trashed := OS.move_to_trash(ProjectSettings.globalize_path(path))
	if trashed != OK:
		DirAccess.remove_absolute(path)
	_scan()
	if machine:
		machine = load(machine.resource_path)
	_fill_items()


## A picture dropped here becomes the icon.
func _icon_slot(res: Resource, tip: String, own_file := false) -> Button:
	var slot := Button.new()
	slot.icon = res.icon
	slot.expand_icon = true
	slot.custom_minimum_size = Vector2(34, 34)
	slot.add_theme_constant_override("icon_max_width", 26)
	slot.tooltip_text = tip + "\nClick: make one in the Icon Maker"
	slot.text = "" if res.icon else "?"
	slot.pressed.connect(func() -> void: _open_icon_maker(res, func() -> void:
		if own_file:
			ResourceSaver.save(res, res.resource_path)
		else:
			_save()
		if is_instance_valid(slot):
			slot.icon = res.icon
			slot.text = ""
			_footprint_redraw()))
	slot.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return _dropped_texture(data) != null,
		func(_at: Vector2, data: Variant) -> void:
			res.icon = _dropped_texture(data)
			slot.icon = res.icon
			slot.text = ""
			if own_file:
				ResourceSaver.save(res, res.resource_path)
			else:
				_save()
				_footprint_redraw())
	return slot


func _open_icon_maker(res: Resource, done: Callable) -> void:
	if _icon_maker == null or not is_instance_valid(_icon_maker):
		_icon_maker = Icons.new()
		(EditorInterface.get_base_control() if Engine.is_editor_hint() else get_tree().root).add_child(_icon_maker)
		_icon_maker.items_made.connect(_fill_items)
	_icon_maker.open(res.icon.resource_path if res.icon else "", res, done)


func _dropped_texture(data: Variant) -> Texture2D:
	if data is Dictionary and data.get("type", "") == "files":
		for path: String in data["files"]:
			var res: Resource = load(path) if ResourceLoader.exists(path) else null
			if res is Texture2D:
				return res
	if data is Dictionary and data.get("resource") is Texture2D:
		return data["resource"]
	return null


func _row(caption: String, control: Control) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 70
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color("#f2d27a"))
	return label


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate.a = 0.6
	label.custom_minimum_size.x = 120
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	return button
