@tool
## Panel Maker: a panel or a part from building blocks, seen at once.
## Left the blocks, in the middle the panel on a screen, right the settings of what is selected.
extends "definitions_window.gd"

const Blocks = preload("panel_blocks.gd")
const Parts = preload("kit_parts.gd")
const Templates = preload("kit_templates.gd")
const Lists = preload("kit_lists.gd")
const Change = preload("kit_change.gd")
const KitSource = preload("kit_source.gd")
const Looks = preload("kit_theme.gd")
## Lines of "Several at once" go into these fields of a block: icon | name | value
const LINE_FIELDS := {"row": ["icon", "text", "value"], "pair": ["", "text", "value"], "counter": ["icon", "text", "amount"], "slider": ["", "text", "amount"], "button": ["icon", "text", ""], "tick": ["", "text", ""], "text": ["", "text", ""]}

## The UI Kit panel this window belongs to.
var dock: Control
var design := {}
## Where the block stands that is selected: [2, 0] is the first block in the third one; [] is the panel itself.
var picked: Array = []
## The key or the file the design was opened from; empty for a new one.
var from := ""
## The node in the open scene it was opened from.
var scene_node: Control

var _tree: Tree
var _palette: HFlowContainer
var _view: Control
var _port: SubViewport
var _holder: Control
var _back: ColorRect
var _screen: OptionButton
var _close_up: CheckBox
var _name_box: LineEdit
var _kind_box: OptionButton
var _folder_box: OptionButton
var _scene_button: Button
var _save_button: Button
var _made := {}
var _shown: Control
var _built := false


func _init() -> void:
	title = "Panel Maker"
	visible = false
	min_size = Vector2i(900, 520)
	if not close_requested.is_connected(hide):
		close_requested.connect(hide)


func _ready() -> void:
	_unit = EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	source = KitSource.new()
	var back := PanelContainer.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, roundi(8 * _unit))
	back.add_child(margin)
	var root := VBoxContainer.new()
	margin.add_child(root)
	_build_top(root)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", roundi(10 * _unit))
	root.add_child(body)
	_build_left(body)
	_build_middle(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 340 * _unit
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	body.add_child(scroll)
	_form = VBoxContainer.new()
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_form)
	_build_bottom(root)
	_message = Label.new()
	_message.add_theme_color_override("font_color", TITLE_COLOR)
	_message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	root.add_child(_message)
	_question = ConfirmationDialog.new()
	add_child(_question)
	_built = true


func _build_top(root: Control) -> void:
	var top := HBoxContainer.new()
	root.add_child(top)
	var fresh := _menu_button(top, "New")
	fresh.about_to_popup.connect(func() -> void:
		fresh.clear()
		for kind: String in MadeLists.records(Blocks.KINDS):
			fresh.add_item(MadeLists.title(Blocks.KINDS, kind))
			fresh.set_item_metadata(-1, kind)
			fresh.set_item_tooltip(-1, MadeLists.value(Blocks.KINDS, kind, "about"))
		fresh.add_separator()
		fresh.add_item("Change this list..."))
	fresh.index_pressed.connect(func(at: int) -> void:
		if fresh.get_item_metadata(at) is String:
			open_design(Blocks.new_design(fresh.get_item_metadata(at)))
		else:
			dock.open_definitions("kit_panel_kinds"))
	var ready := _menu_button(top, "Start from a finished one")
	ready.max_size.y = roundi(560 * _unit)
	ready.about_to_popup.connect(func() -> void:
		ready.clear()
		for start in ready_designs():
			ready.add_item(start[0])
			ready.set_item_metadata(-1, start[1]))
	ready.index_pressed.connect(func(at: int) -> void:
		var start: Dictionary = dock.design_of(ready.get_item_metadata(at))
		start["name"] = str(start["name"]) + " 2"
		open_design(start))
	_undo_button = _button(top, "Undo", undo)
	_redo_button = _button(top, "Redo", redo)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(space)
	_screen = OptionButton.new()
	_screen.tooltip_text = "The screen it is shown on"
	_screen.item_selected.connect(func(_at: int) -> void: show_design())
	top.add_child(_screen)
	_close_up = CheckBox.new()
	_close_up.text = "Close up"
	_close_up.button_pressed = true
	_close_up.tooltip_text = "Only the panel, as large as it fits"
	_close_up.toggled.connect(func(_on: bool) -> void: _view.queue_redraw())
	top.add_child(_close_up)


func _menu_button(parent: Control, text: String) -> PopupMenu:
	var button := MenuButton.new()
	button.flat = false
	button.text = text
	parent.add_child(button)
	return button.get_popup()


func _build_left(body: Control) -> void:
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 270 * _unit
	body.add_child(side)
	var head := Label.new()
	head.text = "Add a block"
	head.add_theme_color_override("font_color", TITLE_COLOR)
	side.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 230 * _unit
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	side.add_child(scroll)
	_palette = HFlowContainer.new()
	_palette.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_palette)
	var several := _button(side, "Several at once...", ask_several)
	several.tooltip_text = "One block for every line you type, or for everything of a kind your game has"
	_tree = Tree.new()
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.item_selected.connect(func() -> void:
		picked = _tree.get_selected().get_metadata(0).duplicate()
		_build_form()
		_view.queue_redraw())
	_tree.gui_input.connect(_on_tree_input)
	_tree.set_drag_forwarding(_drag_block, _can_drop_block, _drop_block)
	side.add_child(_tree)
	var tools := HFlowContainer.new()
	side.add_child(tools)
	_button(tools, "Up", move_block.bind(-1))
	_button(tools, "Down", move_block.bind(1))
	_button(tools, "Duplicate", duplicate_block)
	_button(tools, "Delete", delete_block)
	_button(tools, "Keep as a block", keep_block).tooltip_text = "The selected block, with everything in it, gets a button above"


func _build_middle(body: Control) -> void:
	_view = Control.new()
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.clip_contents = true
	_view.draw.connect(_draw_view)
	_view.gui_input.connect(_on_view_input)
	_view.tooltip_text = "Click something to select it"
	body.add_child(_view)
	_port = SubViewport.new()
	_port.gui_disable_input = true
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_port)
	_back = ColorRect.new()
	_port.add_child(_back)
	_holder = Control.new()
	_port.add_child(_holder)
	visibility_changed.connect(func() -> void:
		_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED)


func _build_bottom(root: Control) -> void:
	var line := HFlowContainer.new()
	root.add_child(line)
	var label := Label.new()
	label.text = "Name"
	line.add_child(label)
	_name_box = LineEdit.new()
	_name_box.custom_minimum_size.x = 180 * _unit
	_name_box.text_changed.connect(func(text: String) -> void: design["name"] = text)
	line.add_child(_name_box)
	_kind_box = OptionButton.new()
	_kind_box.add_item("goes to the Part tab")
	_kind_box.add_item("goes to the Panel tab")
	_kind_box.item_selected.connect(func(at: int) -> void: _folder_box.visible = at == 1)
	line.add_child(_kind_box)
	_folder_box = OptionButton.new()
	_folder_box.tooltip_text = "Folder of the Panel tab"
	line.add_child(_folder_box)
	_save_button = _button(line, "Save", save_design)
	_button(line, "Save as a new one", func() -> void: save_design(true))
	_scene_button = _button(line, "Add to the scene", put_in_scene)
	_button(line, "Keep as a kind of panel", keep_kind).tooltip_text = "Its settings and blocks become something \"New\" can start with"


## design: what to work on, a new window if empty; key: the part or file it belongs to; node: where it stands in the open scene.
func open_design(start := {}, key := "", node: Control = null) -> void:
	if design:
		remember()
	design = start.duplicate(true) if start else Blocks.new_design(MadeLists.records(Blocks.KINDS).keys()[0])
	from = key
	scene_node = node
	picked = []
	_fill_choices()
	refresh()
	if not visible:
		popup_centered(Vector2i(Vector2(1240, 740) * _unit))


## Finished panels the maker can open: [[title, key or file], ...]
func ready_designs() -> Array:
	var result := []
	for key: String in MadeLists.records(Lists.PANELS):
		if Templates.SPECS.has(key) or Parts.file_of(key).begins_with("res://ui/"):
			if dock.design_of(key):
				result.append([MadeLists.title(Lists.PANELS, key), key])
	for kind: String in Parts.MINE_KINDS:
		for file in Parts.mine_all(kind):
			if dock.design_of(file):
				result.append([Parts.title_of(file) + "  (yours)", file])
	return result


func _fill_choices() -> void:
	_screen.clear()
	for key: String in MadeLists.records(Lists.SCREENS):
		_screen.add_item(MadeLists.title(Lists.SCREENS, key))
		_screen.set_item_metadata(-1, key)
	_kind_box.select(0 if Blocks.setting(design, "place") == "free" or from and not Parts.is_panel(from) else 1)
	_folder_box.visible = _kind_box.selected == 1
	_folder_box.clear()
	_folder_box.add_item("My panels")
	_folder_box.set_item_metadata(0, "")
	for folder: String in MadeLists.records(Lists.FOLDERS):
		_folder_box.add_item(MadeLists.title(Lists.FOLDERS, folder))
		_folder_box.set_item_metadata(-1, folder)
		if folder == dock.template:
			_folder_box.select(_folder_box.item_count - 1)


func _fill_palette() -> void:
	for child in _palette.get_children():
		_palette.remove_child(child)
		child.queue_free()
	for key: String in MadeLists.records(Blocks.BLOCKS):
		var button := _button(_palette, MadeLists.title(Blocks.BLOCKS, key), func() -> void: add_block(Blocks.new_block(key)))
		button.icon = dock._editor_icon(MadeLists.value(Blocks.BLOCKS, key, "engine_icon"))
		button.tooltip_text = (MadeLists.value(Blocks.BLOCKS, key, "about") + "\nRight click: rename, move, delete").strip_edges()
		button.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				dock.open_definitions("kit_blocks", key))


## Shows everything again: after another design, undo or a changed list.
func refresh() -> void:
	if not _built:
		return
	_fill_palette()
	if block_at(picked).is_empty():
		picked = []
	_name_box.text = str(design.get("name", ""))
	_save_button.tooltip_text = ("Changes \"%s\"" % Parts.title_of(from)) if from else "Goes among your own parts and panels"
	_scene_button.text = "Change it in the scene" if is_instance_valid(scene_node) else "Add to the scene"
	_changed(true)


## After a change: the picture, the list and, if wanted, the settings.
func _changed(form := false) -> void:
	_undo_button.disabled = _history.is_empty()
	_redo_button.disabled = _future.is_empty()
	_fill_tree()
	show_design()
	if form:
		_build_form()


# --- Undo ---------------------------------------------------------------------


func _state() -> Dictionary:
	return {"design": design.duplicate(true), "from": from, "node": scene_node, "picked": picked.duplicate()}


func _step(back: Array[Dictionary], to: Array[Dictionary]) -> void:
	if back.is_empty():
		return
	to.append(_state())
	var before: Dictionary = back.pop_back()
	design = before["design"]
	from = before["from"]
	scene_node = before["node"] if is_instance_valid(before["node"]) else null
	picked = before["picked"]
	refresh()


# --- Blocks -------------------------------------------------------------------


func block_at(path: Array) -> Dictionary:
	var block := {}
	var blocks: Array = design.get("blocks", [])
	for at: int in path:
		if at >= blocks.size():
			return {}
		block = blocks[at]
		blocks = block.get("blocks", [])
	return block


## The list a block stands in.
func blocks_around(path: Array) -> Array:
	return design["blocks"] if path.size() < 2 else block_at(path.slice(0, -1))["blocks"]


static func _holds(block: Dictionary) -> bool:
	return Blocks.MAKERS[block["make"]].get("holds", false)


## Adds blocks after the selected one, or into it if it is a box for others.
func add_blocks(blocks: Array) -> void:
	if blocks.is_empty():
		return
	remember()
	var block := block_at(picked)
	if block.is_empty():
		design["blocks"].append_array(blocks)
		picked = [design["blocks"].size() - 1]
	elif _holds(block):
		block.get_or_add("blocks", []).append_array(blocks)
		picked = picked + [block["blocks"].size() - 1]
	else:
		var around := blocks_around(picked)
		for at in blocks.size():
			around.insert(picked[-1] + 1 + at, blocks[at])
		picked = picked.slice(0, -1) + [picked[-1] + blocks.size()]
	_changed(true)


func add_block(block: Dictionary) -> void:
	add_blocks([block])


func move_block(by: int) -> void:
	if picked.is_empty():
		return
	var around := blocks_around(picked)
	var to: int = picked[-1] + by
	if to not in range(around.size()):
		return
	remember()
	var block: Dictionary = around.pop_at(picked[-1])
	around.insert(to, block)
	picked[-1] = to
	_changed()


func duplicate_block() -> void:
	if picked:
		remember()
		blocks_around(picked).insert(picked[-1] + 1, block_at(picked).duplicate(true))
		picked[-1] += 1
		_changed(true)


func delete_block() -> void:
	if picked.is_empty():
		return
	remember()
	var around := blocks_around(picked)
	around.remove_at(picked[-1])
	picked = picked.slice(0, -1) + ([mini(picked[-1], around.size() - 1)] if around else [])
	_changed(true)


## Moves a block to place `at` of the blocks inside `into` ([]: of the panel).
func put_block(path: Array, into: Array, at: int) -> void:
	# A box cannot go into itself.
	if path.is_empty() or into.slice(0, path.size()) == path:
		return
	var to: Array = design["blocks"] if into.is_empty() else block_at(into).get_or_add("blocks", [])
	var around := blocks_around(path)
	remember()
	var block := block_at(path)
	if is_same(around, to) and path[-1] < at:
		at -= 1
	around.remove_at(path[-1])
	to.insert(clampi(at, 0, to.size()), block)
	picked = path_of(block)
	_changed(true)


## Where a block stands now.
func path_of(block: Dictionary, blocks: Array = design["blocks"]) -> Array:
	for at in blocks.size():
		if is_same(blocks[at], block):
			return [at]
		var inside := path_of(block, blocks[at].get("blocks", []))
		if inside:
			return [at] + inside
	return []


func keep_block() -> void:
	var block := block_at(picked)
	if block.is_empty():
		say("Select a block first.")
		return
	var start := block.duplicate(true)
	start.erase("make")
	var record := {"name": Blocks.title_of(block).get_slice(": ", 1).left(20) if ": " in Blocks.title_of(block) else "My block", "make": block["make"], "engine_icon": "Favorites", "start": start}
	var key := Change.free_key(Blocks.BLOCKS, record["name"])
	dock.change_list(func() -> void: Change.put(Blocks.BLOCKS, record, key))
	_fill_palette()
	dock.open_definitions("kit_blocks", key)


func keep_kind() -> void:
	var record := {"name": str(design["name"]), "about": "", "blocks": design["blocks"].duplicate(true)}
	for column: Dictionary in Blocks.KINDS["columns"]:
		if column["key"] != "about":
			record[column["key"]] = Blocks.setting(design, column["key"])
	var key := Change.free_key(Blocks.KINDS, record["name"])
	dock.change_list(func() -> void: Change.put(Blocks.KINDS, record, key))
	dock.open_definitions("kit_panel_kinds", key)


# --- The list of blocks -------------------------------------------------------


func _fill_tree() -> void:
	_tree.set_block_signals(true)
	_tree.clear()
	var top := _tree.create_item()
	top.set_text(0, "The panel: " + MadeLists.title(Blocks.KINDS, design.get("kind", "")) if MadeLists.has(Blocks.KINDS, design.get("kind", "")) else "The panel")
	top.set_metadata(0, [])
	top.set_icon(0, dock._editor_icon("PanelContainer"))
	if picked.is_empty():
		top.select(0)
	_fill_branch(top, design["blocks"], [])
	_tree.set_block_signals(false)
	if _tree.get_selected():
		_tree.scroll_to_item(_tree.get_selected())


func _fill_branch(parent: TreeItem, blocks: Array, path: Array) -> void:
	for at in blocks.size():
		var item := _tree.create_item(parent)
		var here := path + [at]
		item.set_text(0, Blocks.title_of(blocks[at]))
		item.set_metadata(0, here)
		item.set_icon(0, _icon_of(blocks[at]["make"]))
		if here == picked:
			item.select(0)
		_fill_branch(item, blocks[at].get("blocks", []), here)


func _icon_of(made: String) -> Texture2D:
	for key: String in MadeLists.records(Blocks.BLOCKS):
		if MadeLists.value(Blocks.BLOCKS, key, "make") == made:
			return dock._editor_icon(MadeLists.value(Blocks.BLOCKS, key, "engine_icon"))
	return dock._editor_icon("Control")


func _on_tree_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_DELETE:
			delete_block()
			_tree.accept_event()
		elif event.keycode == KEY_D and event.ctrl_pressed:
			duplicate_block()
			_tree.accept_event()


func _drag_block(at: Vector2) -> Variant:
	var item := _tree.get_item_at_position(at)
	if item == null or item.get_metadata(0).is_empty():
		return null
	var label := Label.new()
	label.text = item.get_text(0)
	_tree.set_drag_preview(label)
	return {"panel_block": item.get_metadata(0)}


func _can_drop_block(at: Vector2, data: Variant) -> bool:
	if not (data is Dictionary and data.has("panel_block")):
		return false
	var item := _tree.get_item_at_position(at)
	var holder: bool = item != null and (item.get_metadata(0).is_empty() or _holds(block_at(item.get_metadata(0))))
	_tree.drop_mode_flags = Tree.DROP_MODE_INBETWEEN | (Tree.DROP_MODE_ON_ITEM if holder else 0)
	return true


func _drop_block(at: Vector2, data: Variant) -> void:
	var item := _tree.get_item_at_position(at)
	if item == null:
		put_block(data["panel_block"], [], design["blocks"].size())
		return
	drop_on(data["panel_block"], item.get_metadata(0), _tree.get_drop_section_at_position(at))


## section: -1 before the block, 0 into it, 1 after it.
func drop_on(path: Array, target: Array, section: int) -> void:
	if target.is_empty():
		put_block(path, [], 0 if section == 1 else design["blocks"].size())
	elif section == 0 and _holds(block_at(target)):
		put_block(path, target, block_at(target).get("blocks", []).size())
	elif target != path:
		put_block(path, target.slice(0, -1), target[-1] + (1 if section >= 0 else 0))


# --- Settings -----------------------------------------------------------------


func _build_form() -> void:
	for child in _form.get_children():
		_form.remove_child(child)
		child.queue_free()
	var block := block_at(picked)
	if block.is_empty():
		_title("The panel")
		if Blocks.setting(design, "bar"):
			_row(_form, "Title", _text(str(design.get("title", "")), _set_value.bind(design, "title", false)))
		for column: Dictionary in Blocks.KINDS["columns"]:
			if column["key"] != "about":
				_setting(design, column, func(key: String) -> Variant: return Blocks.setting(design, key))
		return
	_title(Blocks.MAKERS[block["make"]]["title"])
	for column: Dictionary in Blocks.MAKERS[block["make"]]["fields"]:
		_setting(block, column, func(key: String) -> Variant: return Blocks.field(block, key))
		if column.get("lines", false):
			_game_button(func(lines: String) -> void:
				_set_value(lines, block, column["key"], true))
	_form.add_child(HSeparator.new())
	for column: Dictionary in Blocks.COMMON:
		_setting(block, column, func(key: String) -> Variant: return Blocks.field(block, key))


func _setting(of: Dictionary, column: Dictionary, now: Callable) -> void:
	if column.has("only") and not now.call(column["only"][0]) in column["only"][1]:
		return
	_row(_form, column["title"], _box(column, now.call(column["key"]), _set_value.bind(of, column["key"], column.get("again", false))), column.get("tip", ""))


func _set_value(value: Variant, of: Dictionary, key: String, again: bool) -> void:
	remember()
	of[key] = value
	_changed()
	if again:
		_build_form.call_deferred()


func _row(parent: Control, text: String, control: Control, tip := "") -> void:
	super(parent, text, control, tip)
	var row := parent.get_child(-1)
	row.get_child(0).custom_minimum_size.x = 118 * _unit
	if control is OptionButton:
		control.clip_text = true
		control.fit_to_longest_item = false


## A button that lists the kinds of things of the game; take gets a line for each thing of the chosen kind.
func _game_button(take: Callable, parent: Control = _form) -> void:
	var menu := _menu_button(parent, "Lines from the game")
	var button := menu.get_parent() as MenuButton
	button.tooltip_text = "One line for each item, enemy, building... of your game, with its icon"
	menu.about_to_popup.connect(func() -> void:
		menu.clear()
		for kind: String in MadeLists.folders():
			var count := MadeLists.things(kind).size()
			if count and kind != "MadeLists":
				menu.add_item("%s  (%d)" % [kind.trim_suffix("Def").capitalize(), count])
				menu.set_item_metadata(-1, kind)
		if menu.item_count == 0:
			menu.add_item("The game has nothing yet")
			menu.set_item_disabled(0, true))
	menu.index_pressed.connect(func(at: int) -> void: take.call(game_lines(menu.get_item_metadata(at))))


## "icon | name | price" for everything of a kind.
static func game_lines(kind: String) -> String:
	var lines := PackedStringArray()
	var made := MadeLists.things(kind)
	for key: String in made:
		var thing: Resource = made[key]
		var title := key.capitalize()
		if thing.has_method("title"):
			title = str(thing.call("title"))
		else:
			for property in ["title", "name"]:
				if thing.get(property) is String and thing.get(property):
					title = thing.get(property)
					break
		var icon := ""
		for property in ["icon", "picture"]:
			if thing.get(property) is Texture2D and icon.is_empty():
				icon = thing.get(property).resource_path
		var price := ""
		for property in ["price", "cost", "value"]:
			if (thing.get(property) is int or thing.get(property) is float) and price.is_empty():
				price = str(thing.get(property))
		lines.append(("%s | %s | %s" % [icon, title.replace("|", "/"), price]).trim_suffix(" | "))
	return "\n".join(lines)


func _make_picture(now: Texture2D, take: Callable) -> void:
	if _icon_maker == null:
		_icon_maker = Icons.new()
		add_child(_icon_maker)
	var stand_in := IconTarget.new()
	stand_in.name = str(design.get("name", "icon"))
	stand_in.icon = now
	_icon_maker.open(now.resource_path if now else "", stand_in, func() -> void: take.call(stand_in.icon))


# --- Several at once ----------------------------------------------------------


func ask_several() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Several at once"
	dialog.ok_button_text = "Add"
	var box := VBoxContainer.new()
	dialog.add_child(box)
	var line := HBoxContainer.new()
	box.add_child(line)
	var kind := OptionButton.new()
	for key: String in MadeLists.records(Blocks.BLOCKS):
		if LINE_FIELDS.has(MadeLists.value(Blocks.BLOCKS, key, "make")):
			kind.add_item(MadeLists.title(Blocks.BLOCKS, key))
			kind.set_item_metadata(-1, key)
			if key == "row":
				kind.select(kind.item_count - 1)
	line.add_child(kind)
	var edit := TextEdit.new()
	edit.custom_minimum_size = Vector2(440, 220) * _unit
	edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	edit.placeholder_text = "One in a line:\nWood\nIron | 20\nsword | Sword | 50"
	_game_button(func(lines: String) -> void: edit.text = lines, line)
	box.add_child(edit)
	_note(box, "name   or   name | value   or   icon | name | value")
	add_child(dialog)
	dialog.confirmed.connect(func() -> void: add_several(kind.get_selected_metadata(), edit.text))
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free.call_deferred())
	dialog.popup_centered()


## Adds a block of a kind for every line. Returns how many.
func add_several(key: String, text: String) -> int:
	var blocks := []
	for line in text.split("\n", false):
		if line.strip_edges().is_empty():
			continue
		var cells := Array(line.split("|")).map(func(each: String) -> String: return each.strip_edges())
		if cells.size() < 3:
			cells.push_front("")
		cells.resize(3)
		var block := Blocks.new_block(key)
		var fields: Array = LINE_FIELDS[block["make"]]
		for at in 3:
			if fields[at] and cells[at]:
				match fields[at]:
					"icon":
						block["icon"] = Blocks.icon_named(cells[at])
					"amount":
						block["amount"] = str(cells[at]).to_float()
					_:
						block[fields[at]] = cells[at]
		blocks.append(block)
	add_blocks(blocks)
	return blocks.size()


# --- The picture --------------------------------------------------------------


func show_design() -> void:
	if not _built or design.is_empty():
		return
	if _screen.selected >= 0:
		var screen: String = _screen.get_selected_metadata()
		_port.size = Vector2i(MadeLists.value(Lists.SCREENS, screen, "width"), MadeLists.value(Lists.SCREENS, screen, "height"))
		_back.color = MadeLists.value(Lists.SCREENS, screen, "back")
	_back.size = _port.size
	_holder.size = _port.size
	_holder.theme = dock._theme()
	_holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if Looks.dot(dock.look) > 0 else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	if _shown:
		_holder.remove_child(_shown)
		_shown.queue_free()
	_made = {}
	_shown = Blocks.build(design, _made)
	_holder.add_child(_shown)
	if Blocks.setting(design, "place") == "free":
		_shown.position = (_holder.size - _shown.get_combined_minimum_size()) / 2.0
	_view.queue_redraw()
	# The boxes find their places in the next frames.
	for i in 3:
		await get_tree().process_frame
		_view.queue_redraw()
	if is_instance_valid(_shown) and _shown.is_inside_tree():
		var over := _shown.get_combined_minimum_size() - Vector2(_port.size)
		if over.y > 0.0 or over.x > 0.0:
			say("Larger than this screen. \"Scrolls after\" of the panel keeps it low." if over.y > 0.0 else "Wider than this screen.")
		elif _message.text.begins_with("Larger than") or _message.text.begins_with("Wider than"):
			say("")


## The part of the screen that is shown, and where in the window.
func _areas() -> Array:
	var from_area := Rect2(Vector2.ZERO, _port.size)
	if _close_up.button_pressed and is_instance_valid(_shown):
		var top: Control = _shown.get_node("Center/Card") if _shown.has_node("Center/Card") else _shown
		from_area = top.get_global_rect().grow(16).intersection(from_area)
	if from_area.size.x < 4 or from_area.size.y < 4:
		from_area = Rect2(Vector2.ZERO, _port.size)
	var factor := minf(minf(_view.size.x / from_area.size.x, _view.size.y / from_area.size.y), 2.5)
	return [from_area, Rect2((_view.size - from_area.size * factor) / 2.0, from_area.size * factor), factor]


func _draw_view() -> void:
	if not is_instance_valid(_shown):
		return
	var areas := _areas()
	_view.draw_texture_rect_region(_port.get_texture(), areas[1], areas[0])
	_view.draw_rect(areas[1], Color(1, 1, 1, 0.15), false, 1.0)
	var block := block_at(picked)
	for node: Control in _made:
		if is_instance_valid(node) and is_same(_made[node], block):
			var area := node.get_global_rect()
			_view.draw_rect(Rect2(areas[1].position + (area.position - areas[0].position) * areas[2], area.size * areas[2]).grow(2), TITLE_COLOR, false, 2.0)


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var areas := _areas()
		pick_at(areas[0].position + (event.position - areas[1].position) / areas[2])


## Selects the smallest block at a place of the screen; the panel itself if there is none.
func pick_at(place: Vector2) -> void:
	var best := {}
	var room := INF
	for node: Control in _made:
		var area := node.get_global_rect()
		if area.has_point(place) and area.get_area() <= room:
			room = area.get_area()
			best = _made[node]
	picked = path_of(best) if best else []
	_fill_tree()
	_build_form()
	_view.queue_redraw()


# --- Saving -------------------------------------------------------------------


## as_new: another one, even if it was opened from a part of the kit. Returns the file.
func save_design(as_new := false) -> String:
	if str(design.get("name", "")).strip_edges().is_empty():
		say("It needs a name.")
		return ""
	var file := ""
	if from and not as_new and not Parts.is_mine(from):
		file = _save_changed()
	else:
		var kind := "panel" if _kind_box.selected == 1 else "part"
		var folder: String = _folder_box.get_selected_metadata() if kind == "panel" else ""
		var title := str(design["name"]).strip_edges().validate_filename()
		var place := Parts.MINE + kind + "/" + (folder + "/" if folder else "")
		if as_new or from != place + title + ".tscn":
			var plain := title
			var number := 2
			while FileAccess.file_exists(place + title + ".tscn"):
				title = "%s %d" % [plain, number]
				number += 1
			design["name"] = title
			_name_box.text = title
		file = KitSource.save_design(design, kind, folder)
		if file:
			from = file
	if file.is_empty():
		say("Could not save.")
		return ""
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(file)
	dock.redraw_tiles()
	_save_button.tooltip_text = "Changes \"%s\"" % Parts.title_of(from)
	say("Saved: %s" % file)
	return file


## A panel of the kit becomes this one; the one that came with it is not touched.
func _save_changed() -> String:
	var list := Lists.list_of(from)
	var file := Parts.file_of(from)
	if not file.begins_with("res://ui/"):
		file = Parts.CHANGED + from + ".tscn"
	var node := Blocks.build(design)
	for child in Parts.descendants(node):
		child.owner = node
	var scene := PackedScene.new()
	scene.pack(node)
	node.free()
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	if ResourceSaver.save(scene, file) != OK:
		return ""
	ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
	var key := from
	dock.change_list(func() -> void: Change.set_in(list, key, "scene", file))
	return file


func put_in_scene() -> void:
	if is_instance_valid(scene_node) and scene_node.is_inside_tree():
		scene_node = dock.replace_node(scene_node, Blocks.build(design))
		say("Changed in the scene. Ctrl+Z there brings the old one back.")
		return
	var node: Node = dock.add_node(Blocks.build(design), str(design["name"]), Blocks.setting(design, "place") != "free")
	if node:
		say("%s is in the scene." % node.name)
