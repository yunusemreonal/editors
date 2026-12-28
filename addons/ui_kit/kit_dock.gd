@tool
## UI Kit side panel. Parts are added to the open scene as real Godot nodes.
extends VBoxContainer

const Parts = preload("kit_parts.gd")
const Looks = preload("kit_theme.gd")
const Code = preload("kit_code.gd")
const Draw = preload("kit_draw.gd")
const Icons = preload("kit_icons.gd")
const IconShapes = preload("icon_shapes.gd")
const Store = preload("scripts/store.gd")
const Sizes = preload("kit_sizes.gd")
const Lists = preload("kit_lists.gd")
const ThemeLists = preload("theme_lists.gd")
const ThemeMaker = preload("theme_maker.gd")
const Change = preload("kit_change.gd")
const Source = preload("kit_source.gd")
const Blocks = preload("panel_blocks.gd")
const Maker = preload("panel_maker.gd")
const DefinitionsWindow = preload("definitions_window.gd")
const GoButton = preload("scripts/go_button.gd")
const PICTURES := "res://ui/pictures/"
## Most icons of one folder shown at once; the search finds the others.
const MOST_ICONS := 240
const HEAD_COLOR := Color("#9fc6ff")
const OWN_COLOR := Color("#ffd27a")

## Notes appear in the bottom row; tests read them from here too.
signal note(text: String)

var plugin: EditorPlugin
var look: Dictionary
var unit := 1.0

var _tabs: TabContainer
var _picked: VBoxContainer
var _note: Label
var _previews := {}
var _previews_done := false
## Thumbnails already drawn: file -> [when it was drawn, picture, height of the tile]
var _drawn := {}
## Goes up when the theme changes: all thumbnails are drawn again.
var _theme_turn := 0
## Keys of the tabs, in the order they stand.
var _tab_keys: Array = []
var _definitions: DefinitionsWindow
var _maker: Maker
var _lists_state := 0
var _look_history: Array[Dictionary] = []
var _icon_search := ""
var _samples: Control
var _icon_grid: VBoxContainer
var _drawings: VBoxContainer
var _theme_page: VBoxContainer
var _draw: Draw
var _icon_maker: Icons
var _save_timer: Timer
## Your own parts: kind → list box.
var _mine_boxes := {}
## Last seen state of your own parts (file → modified time); the thumbnail is redrawn when it changes.
var _mine_seen := {}
var _save_dialog: ConfirmationDialog
var _save_name: LineEdit
var _save_warning: Label
var _save_kind := "part"
var _save_node: Node
var _values_box: VBoxContainer
## Folder open in the Panel tab: "" for the folder list, a template name, your own folder, or "/" (panels at the top level).
var template := ""
var _template_buttons := {}
var _template_about: Label
var _template_values: Button
var _ready_tiles := {}
var _folder_view: VBoxContainer
var _folder_grid: GridContainer
var _inside_view: VBoxContainer
var _inside_title: Label
var _ready_head: Label
var _save_folder: OptionButton
var _save_folder_row: Control


func _init(owner_plugin: EditorPlugin = null) -> void:
	plugin = owner_plugin
	name = "UI Kit"


func _ready() -> void:
	unit = EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	custom_minimum_size.x = 280 * unit
	var theme_now := Looks.saved()
	look = Looks.look_of(theme_now)
	if theme_now and theme_now.get_meta(Looks.META + "_version", 1) < Looks.VERSION:
		# Theme made with an older version: rebuilt with the same settings and the types of new parts are added.
		Looks.save(look)
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.25
	_save_timer.timeout.connect(_save_theme)
	add_child(_save_timer)
	_picked = VBoxContainer.new()
	add_child(_picked)
	var tools := HBoxContainer.new()
	add_child(tools)
	for info: Array in [["Panel Maker...", func() -> void: open_maker(), "Make a panel or a part from building blocks and see it at once.", "PanelContainer"], ["Definitions...", func() -> void: open_definitions(), "Change everything this panel offers: tabs, parts, panels, folders, themes, styles, shapes, events...", "Edit"]]:
		var button := _button(tools, info[0], info[1], info[2])
		button.icon = _editor_icon(info[3])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.clip_tabs = false
	add_child(_tabs)
	_lists_state = ThemeLists.state()
	_build_tabs()
	_tabs.tab_changed.connect(_on_tab)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_theme_color_override("font_color", Color("#9fc6ff"))
	add_child(_note)
	note.connect(func(text: String) -> void: _note.text = text)
	if Engine.is_editor_hint():
		EditorInterface.get_selection().selection_changed.connect(show_picked)
	show_picked()
	choose_template(str(EditorInterface.get_editor_settings().get_project_metadata("ui_kit", "template", "")) if Engine.is_editor_hint() else "")


# --- Tabs and definitions -----------------------------------------------------


## What a tab shows: "parts", "panels", "values", "theme", "icons" or "draw".
func shown_in(tab: int) -> String:
	return MadeLists.value(Lists.TABS, _tab_keys[tab], "shows") if tab >= 0 and tab < _tab_keys.size() else ""


func _on_tab(tab: int) -> void:
	match shown_in(tab):
		"parts", "panels":
			refresh_mine()
			draw_previews()
		"values":
			fill_values()


## Brings a tab to the front by what it shows.
func show_tab(shows: String, mine := false) -> void:
	for at in _tab_keys.size():
		if shown_in(at) == shows and (not mine or MadeLists.value(Lists.TABS, _tab_keys[at], "mine")):
			_tabs.current_tab = at
			return


func _build_tabs() -> void:
	_tab_keys = []
	_mine_boxes = {}
	_previews = {}
	_ready_tiles = {}
	for box: String in ["_folder_view", "_folder_grid", "_inside_view", "_values_box", "_theme_page", "_icon_grid", "_drawings"]:
		set(box, null)
	var single := {}
	for key: String in MadeLists.records(Lists.TABS):
		var shows: String = MadeLists.value(Lists.TABS, key, "shows")
		if single.has(shows):
			continue
		if shows != "parts":
			single[shows] = true
		var page := _page(MadeLists.title(Lists.TABS, key))
		_tab_keys.append(key)
		var about: String = MadeLists.value(Lists.TABS, key, "about")
		if about:
			_label(page, about, true)
		match shows:
			"parts":
				_build_parts(page, key)
			"panels":
				_build_ready(page)
			"values":
				_build_values(page)
			"theme":
				_build_theme(page)
			"icons":
				_build_icons(page)
			"draw":
				_build_drawings(page)
		if MadeLists.value(Lists.TABS, key, "help"):
			page.add_child(HSeparator.new())
			_label(page, MadeLists.value(Lists.TABS, key, "help"), true)


## The window where everything the kit offers can be changed.
func definitions() -> DefinitionsWindow:
	if _definitions == null:
		_definitions = DefinitionsWindow.new()
		_definitions.source = Source.new()
		add_child(_definitions)
		_definitions.changed.connect(_on_lists_changed)
	return _definitions


## tab: the file of a list ("kit_parts"), key: what to show in it.
func open_definitions(tab := "", key := "") -> DefinitionsWindow:
	if tab.is_empty():
		tab = {"parts": "kit_parts", "panels": "kit_folders", "theme": "kit_themes", "icons": "kit_icon_folders", "draw": "kit_shapes"}.get(shown_in(_tabs.current_tab), "kit_tabs")
	definitions().open(Source.new(), tab, key)
	return _definitions


## Changes a list from here so that Undo in the Definitions window brings it back.
func change_list(change: Callable) -> void:
	definitions().remember()
	change.call()
	_on_lists_changed()
	if _definitions.visible:
		_definitions.refresh()


var _change_waits := false


## Many changes in a row are shown once.
func _on_lists_changed() -> void:
	if _change_waits:
		return
	_change_waits = true
	_show_changed_lists.call_deferred()


func _show_changed_lists() -> void:
	_change_waits = false
	if not is_inside_tree():
		return
	var state := ThemeLists.state()
	if state != _lists_state:
		_lists_state = state
		# Only a project that has a theme gets it rebuilt.
		if Looks.saved():
			_save_theme()
		_theme_turn += 1
	var key: String = _tab_keys[_tabs.current_tab] if _tabs.current_tab in range(_tab_keys.size()) else ""
	_tabs.set_block_signals(true)
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	_build_tabs()
	_tabs.current_tab = maxi(_tab_keys.find(key), 0)
	_tabs.set_block_signals(false)
	_previews_done = false
	choose_template(template)
	show_picked()
	if shown_in(_tabs.current_tab) in ["parts", "panels"]:
		draw_previews()


## The window that makes panels from blocks. design: what to open; from: the key or file it belongs to.
func open_maker(design := {}, from := "", node: Control = null) -> Maker:
	if _maker == null or not is_instance_valid(_maker):
		_maker = Maker.new()
		_maker.dock = self
		add_child(_maker)
	_maker.open_design(design, from, node)
	return _maker


# --- Shared -------------------------------------------------------------------


## A button that looks like a file to Godot when dragged: drop it on the scene, the tree or the Inspector.
class Tile extends Button:
	var files := PackedStringArray()

	func _get_drag_data(_at: Vector2) -> Variant:
		if files.is_empty():
			return null
		var shown := Button.new()
		shown.text = text
		shown.icon = icon
		shown.expand_icon = true
		shown.custom_minimum_size = size
		set_drag_preview(shown)
		return {"type": "files", "files": files, "from": self}


func _tile(parent: Control, title: String, tip: String, picture: Texture2D, files: PackedStringArray, action: Callable) -> Tile:
	var tile := Tile.new()
	tile.text = title
	tile.tooltip_text = tip + ("\n\nClick: added to the selected place. Or drag it to the scene." if files else "")
	tile.icon = picture
	tile.files = files
	tile.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tile.clip_text = true
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.pressed.connect(action)
	parent.add_child(tile)
	return tile


func _label(parent: Control, text: String, dim := false) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if dim:
		label.modulate = Color(1, 1, 1, 0.65)
	parent.add_child(label)
	return label


func _head(parent: Control, text: String, color := HEAD_COLOR) -> Label:
	var head := _label(parent, text)
	head.add_theme_color_override("font_color", color)
	return head


## Opens a small menu at the mouse. items: [[text, icon, action], ...]; [] draws a line, [text, icon, action, true/false] a tick.
func _menu(over: Control, items: Array) -> PopupMenu:
	var menu := PopupMenu.new()
	for item: Array in items:
		if item.is_empty():
			menu.add_separator()
			continue
		if item.size() > 3:
			menu.add_check_item(item[0])
			menu.set_item_checked(-1, item[3])
		else:
			menu.add_icon_item(_editor_icon(item[1]), item[0])
		menu.set_item_metadata(-1, item[2])
	menu.index_pressed.connect(func(at: int) -> void: menu.get_item_metadata(at).call())
	menu.popup_hide.connect(menu.queue_free, CONNECT_DEFERRED)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(over.get_screen_position() + over.get_local_mouse_position()), Vector2i.ZERO))
	return menu


static func _is_right_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT


func _button(parent: Control, text: String, action: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title.validate_node_name()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_tabs.add_child(scroll, true)
	_tabs.set_tab_title(_tabs.get_tab_count() - 1, title)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	return column


func _editor_icon(name_of: String) -> Texture2D:
	if not Engine.is_editor_hint():
		return null
	var editor_theme := EditorInterface.get_editor_theme()
	return editor_theme.get_icon(name_of, "EditorIcons") if editor_theme.has_icon(name_of, "EditorIcons") else null


func _undo() -> EditorUndoRedoManager:
	return plugin.get_undo_redo() if plugin else null


func _root() -> Node:
	return EditorInterface.get_edited_scene_root() if Engine.is_editor_hint() else null


## The single node selected in the scene; null if none.
func picked() -> Node:
	if not Engine.is_editor_hint():
		return null
	var nodes := EditorInterface.get_selection().get_selected_nodes()
	return nodes[0] if nodes.size() == 1 else null


func _select(node: Node) -> void:
	var selection := EditorInterface.get_selection()
	selection.clear()
	selection.add_node(node)
	EditorInterface.edit_node(node)


# --- Selected part ------------------------------------------------------------


## The box at the top: the name of the selected part and what can be done with it.
func show_picked() -> void:
	if _picked == null:
		return
	for child in _picked.get_children():
		child.queue_free()
	var root := _root()
	if root == null:
		_label(_picked, "No scene is open. Open one or create a new interface scene.", true)
		_new_scene_row()
		_picked.add_child(HSeparator.new())
		return
	var node := picked()
	if node == null:
		_label(_picked, "Click a part below or drag it to the scene. Select a part in the scene to write code for it here.", true)
		_new_scene_row()
		_sizes_button()
		_picked.add_child(HSeparator.new())
		return
	var title := Label.new()
	title.text = "Selected: %s" % node.name
	title.tooltip_text = node.get_class()
	title.add_theme_font_size_override("font_size", roundi(16 * unit))
	title.clip_text = true
	_picked.add_child(title)
	_write_row(node)
	_style_row(node)
	if node is BaseButton:
		_press_row(node)
	if node is Button or node is TextureRect:
		_label(_picked, "Click an icon in the Icon tab to put it on this.", true)
	if node is Control:
		_tip_row(node)
	if node is Container or node.get_class() == "Control":
		_label(_picked, "Parts you add now go inside this.", true)
	if node is Control:
		var keep := HBoxContainer.new()
		_picked.add_child(keep)
		for kind: String in Parts.MINE_KINDS:
			var button := _button(keep, "Save as %s" % Parts.MINE_KINDS[kind], ask_save.bind(node, kind), "Saves this with everything inside to the %s tab as your own %s. You can then add it as often as you like." % [Parts.MINE_KINDS[kind], "part" if kind == "part" else "panel"])
			button.icon = _editor_icon("Save")
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.clip_text = true
	if node is Control and node.has_meta(Blocks.META):
		var again := _button(_picked, "Open in the Panel Maker", func() -> void: open_maker(node.get_meta(Blocks.META), "", node), "It was made there. After changing it, it can take the place of this one; what you changed by hand in the scene is lost then.")
		again.icon = _editor_icon("PanelContainer")
	_sizes_button()
	_picked.add_child(HSeparator.new())


## The big button for the most used event, and a menu with the others.
func _write_row(node: Node) -> void:
	var events := Lists.events_of(node)
	if events.is_empty() and not node is Control:
		return
	var row := HBoxContainer.new()
	_picked.add_child(row)
	if events:
		var info := Code.event(events[0])
		var write := _button(row, "Write code: %s" % info[2], write_code.bind(node), "Adds the function %s() to the scene's script, connects it and opens the script." % Code.method_of(node, info[0]))
		write.icon = _editor_icon("Script")
		write.custom_minimum_size.y = 34 * unit
		write.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		write.clip_text = true
		write.add_theme_color_override("font_color", OWN_COLOR)
	var more := MenuButton.new()
	more.flat = false
	more.text = "▾" if events else "Write code ▾"
	more.tooltip_text = "Other events"
	row.add_child(more)
	var menu := more.get_popup()
	for key: String in events.slice(1):
		menu.add_item(MadeLists.title(Lists.EVENTS, key))
		menu.set_item_metadata(-1, Code.event(key))
	var signals := PopupMenu.new()
	signals.name = "Signals"
	var names := {}
	for info: Dictionary in node.get_signal_list():
		names[info["name"]] = true
	var sorted: Array = names.keys()
	sorted.sort()
	for name_of: String in sorted:
		signals.add_item(name_of)
	signals.index_pressed.connect(func(at: int) -> void: write_code(node, Code.event_of_signal(node, sorted[at])))
	menu.add_submenu_node_item("Any signal of it", signals)
	menu.add_separator()
	menu.add_item("Change this list...")
	menu.index_pressed.connect(func(at: int) -> void:
		if menu.get_item_metadata(at) is Array:
			write_code(node, menu.get_item_metadata(at))
		elif menu.get_item_text(at).ends_with("..."):
			open_definitions("kit_events"))


## The list of styles a node can have; empty if there are none for it.
static func styles_for(node: Node) -> Dictionary:
	if node is Label:
		return ThemeLists.TEXTS
	if node is Button and not (node is CheckBox or node is CheckButton or node is OptionButton or node is MenuButton or node is ColorPickerButton):
		return ThemeLists.BUTTONS
	if node is PanelContainer:
		return ThemeLists.BOXES
	if node is ProgressBar:
		return ThemeLists.BARS
	return {}


## Choosing the style of the selected text, button, box or bar.
func _style_row(node: Node) -> void:
	var list := styles_for(node)
	if list.is_empty():
		return
	var row := HBoxContainer.new()
	_picked.add_child(row)
	_label(row, "Style:").autowrap_mode = TextServer.AUTOWRAP_OFF
	var pick := OptionButton.new()
	pick.clip_text = true
	pick.fit_to_longest_item = false
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(pick)
	var types := [""]
	pick.add_item("Normal")
	for key: String in MadeLists.records(list):
		if key not in ["Button", "PanelContainer", "ProgressBar"]:
			types.append(ThemeLists.type_of(key))
			pick.add_item(MadeLists.title(list, key))
	var now := str(node.theme_type_variation)
	if now and now not in types:
		types.append(now)
		pick.add_item(now)
	pick.select(maxi(types.find(now), 0))
	pick.item_selected.connect(func(at: int) -> void: set_style(node, types[at]))
	var edit := _button(row, "", func() -> void:
		var found := ""
		for key: String in MadeLists.records(list):
			if ThemeLists.type_of(key) == types[pick.selected]:
				found = key
		open_definitions(list["file"], found), "Change the styles or add one")
	edit.icon = _editor_icon("Edit")


func set_style(node: Control, type: String) -> void:
	var undo := _undo()
	undo.create_action("UI Kit: style", UndoRedo.MERGE_DISABLE, _root())
	undo.add_do_property(node, "theme_type_variation", type)
	undo.add_undo_property(node, "theme_type_variation", node.theme_type_variation)
	undo.commit_action()
	note.emit("Style of %s: %s" % [node.name, type if type else "normal"])


## "+ New interface scene" with a choice of what it starts with.
func _new_scene_row() -> void:
	var button := MenuButton.new()
	button.flat = false
	button.text = "+ New interface scene"
	button.icon = _editor_icon("CreateNewSceneFrom")
	button.tooltip_text = "What it starts with can be changed in Definitions > New scenes."
	_picked.add_child(button)
	var menu := button.get_popup()
	for key: String in MadeLists.records(Lists.SCENES):
		menu.add_item(MadeLists.title(Lists.SCENES, key))
		menu.set_item_metadata(-1, key)
		menu.set_item_tooltip(-1, MadeLists.value(Lists.SCENES, key, "about"))
	menu.add_separator()
	menu.add_item("Change this list...")
	menu.index_pressed.connect(func(at: int) -> void:
		if menu.get_item_metadata(at) is String:
			new_scene(menu.get_item_metadata(at))
		else:
			open_definitions("kit_scenes"))


## Writes code for the selected button and opens the script. event: from Code.event(); the most used one if left out.
func write_code(node: Node, event: Array = []) -> Dictionary:
	var root := _root()
	var had_script := root.get_script() != null
	var result := Code.write(root, node, event)
	if result.has("error"):
		note.emit(result["error"])
		return result
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(result["path"])
		EditorInterface.mark_scene_as_unsaved()
		EditorInterface.edit_script(result["script"], result["line"], 1)
		EditorInterface.set_main_screen_editor("Script")
	note.emit(("Script created: %s. " % result["path"] if not had_script else "") + "%s() added and connected. Write your code, save the scene and try it with F6." % result["method"])
	return result


## Makes a new interface scene and opens it. start: key of the list "New scenes"; the first one if left out.
func new_scene(start := "") -> String:
	if not MadeLists.has(Lists.SCENES, start):
		start = MadeLists.records(Lists.SCENES).keys()[0]
	var wanted: String = MadeLists.value(Lists.SCENES, start, "file")
	if not wanted.begins_with("res://") or wanted.get_extension() != "tscn":
		wanted = "res://ui/ui.tscn"
	var path := wanted
	var number := 2
	while FileAccess.file_exists(path):
		path = "%s_%d.tscn" % [wanted.get_basename(), number]
		number += 1
	var top := Control.new()
	top.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.theme = _theme()
	_pixel_filter(top)
	var back: Color = MadeLists.value(Lists.SCENES, start, "back")
	if back.a > 0.0:
		var ground := ColorRect.new()
		ground.name = "Background"
		ground.color = back
		ground.set_anchors_preset(Control.PRESET_FULL_RECT)
		ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(ground)
	for key: String in MadeLists.value(Lists.SCENES, start, "panels"):
		var file := Parts.file_of(key)
		if ResourceLoader.exists(file):
			var panel := (load(file) as PackedScene).instantiate()
			panel.scene_file_path = ""
			if MadeLists.value(Lists.SCENES, start, "closed") and top.has_meta("first") and _can_wait(panel):
				panel.set("start_closed", true)
			top.set_meta("first", true)
			top.add_child(panel, true)
	top.remove_meta("first")
	# A button called like one of the windows ("Settings") opens it.
	for window in top.get_children():
		if _can_wait(window):
			for button: Node in top.find_children(str(window.name), "BaseButton", true, false):
				button.connect("pressed", Callable(window, "open"), CONNECT_PERSIST)
	var root: Node = top
	var title := Parts._ascii(MadeLists.value(Lists.SCENES, start, "name_in"))
	if MadeLists.value(Lists.SCENES, start, "layer"):
		root = CanvasLayer.new()
		root.add_child(top)
		top.name = "Screen"
	root.name = title
	for child in Parts.descendants(root):
		child.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	root.free()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	ResourceSaver.save(scene, path)
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(path)
		EditorInterface.open_scene_from_path(path)
		EditorInterface.set_main_screen_editor("2D")
	note.emit("New scene: %s" % path)
	return path


## Can it be closed when the game starts? Asked of its script: in the editor the script itself does not run.
static func _can_wait(panel: Node) -> bool:
	var script := panel.get_script() as Script
	return script != null and script.get_script_property_list().any(func(property: Dictionary) -> bool: return property.name == "start_closed")


# --- Adding -------------------------------------------------------------------


## Where the part goes: the selected container, next to the selected part, or the interface itself.
## Built-in panels always go to the top of the interface. If a game scene has no interface, a "Screen" is made inside a CanvasLayer (in the same undo step).
func _target(root: Node, undo: EditorUndoRedoManager, on_top := false) -> Control:
	var node: Node = null if on_top else picked()
	if root is Control and on_top:
		return root
	if node is Control and (node == root or root.is_ancestor_of(node)):
		var inside := _inside(node)
		if inside:
			return inside
		if node != root and node.get_parent() is Control:
			return node.get_parent()
	if root is Control:
		return _inside(root) if _inside(root) else root
	var layer := root.get_node_or_null("UI") as CanvasLayer
	if layer and layer.get_node_or_null("Screen") is Control:
		return layer.get_node("Screen")
	layer = CanvasLayer.new()
	layer.name = "UI"
	var screen := Control.new()
	screen.name = "Screen"
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(screen)
	undo.add_do_method(root, "add_child", layer, true)
	undo.add_do_method(layer, "set_owner", root)
	undo.add_do_method(screen, "set_owner", root)
	undo.add_do_reference(layer)
	undo.add_undo_method(root, "remove_child", layer)
	return screen


## The box that will take something if the part can hold children; null if it cannot.
func _inside(node: Control) -> Control:
	if node is PanelContainer or node is ScrollContainer:
		var content := node.find_child("Content", true, false) as Container
		if content:
			return content
		for child in node.get_children():
			if child is Container:
				return child
		return node if node.get_child_count() == 0 else null
	if node is Container or node.get_class() in ["Control", "Panel", "ColorRect"]:
		return node
	return null


## Adds the part; can be undone. Returns the added node.
func add_part(key: String, picture: Texture2D = null) -> Node:
	var root := _root()
	if root == null:
		new_scene("empty")
		root = _root()
		if root == null:
			return null
	var source := load(Parts.file_of(key)) as PackedScene if ResourceLoader.exists(Parts.file_of(key)) else null
	var made: Node = source.instantiate() if source else null
	if not made is Control:
		if made:
			made.free()
		note.emit("\"%s\" has no interface scene yet: choose one in Definitions." % Parts.title_of(key))
		return null
	return add_node(made, Parts.title_of(key), Parts.is_panel(key), picture)


## Puts a panel in the place of one in the scene; can be undone. Its place stays if the design did not change it.
func replace_node(old: Control, node: Control) -> Control:
	var root := _root()
	var parent := old.get_parent()
	var before: Dictionary = old.get_meta(Blocks.META, {})
	var now: Dictionary = node.get_meta(Blocks.META, {})
	node.name = old.name
	if ["place", "edge", "width", "height"].all(func(key: String) -> bool: return Blocks.setting(before, key) == Blocks.setting(now, key)):
		for property: String in ["anchor_left", "anchor_top", "anchor_right", "anchor_bottom", "offset_left", "offset_top", "offset_right", "offset_bottom", "grow_horizontal", "grow_vertical"]:
			node.set(property, old.get(property))
	var at := old.get_index()
	var undo := _undo()
	undo.create_action("UI Kit: change " + str(old.name), UndoRedo.MERGE_DISABLE, root)
	undo.add_do_method(parent, "remove_child", old)
	undo.add_do_method(parent, "add_child", node)
	undo.add_do_method(parent, "move_child", node, at)
	undo.add_do_method(self, "_own_all", node, root)
	undo.add_do_reference(node)
	undo.add_undo_method(parent, "remove_child", node)
	undo.add_undo_method(parent, "add_child", old)
	undo.add_undo_method(parent, "move_child", old, at)
	undo.add_undo_method(self, "_own_all", old, root)
	undo.add_undo_reference(old)
	undo.commit_action()
	node.name = old.name
	EditorInterface.edit_node(node)
	return node


func _own_all(node: Node, root: Node) -> void:
	node.owner = root
	for child in Parts.descendants(node):
		child.owner = root


## Shows the own parts, folders and thumbnails again after one was saved.
func redraw_tiles() -> void:
	refresh_mine()
	choose_template(template)
	_previews_done = false
	draw_previews()


## Adds nodes that were just made to the scene; can be undone.
func add_node(node: Control, title: String, on_top: bool, picture: Texture2D = null) -> Node:
	var root := _root()
	if root == null:
		new_scene("empty")
		root = _root()
		if root == null:
			node.free()
			return null
	node.scene_file_path = ""
	if picture and node is TextureRect:
		node.texture = picture
	var undo := _undo()
	undo.create_action("UI Kit: add %s" % title, UndoRedo.MERGE_DISABLE, root)
	var parent := _target(root, undo, on_top)
	if not parent is Container and not on_top:
		# In a free spot it goes to the middle.
		var room := parent.size if parent.is_inside_tree() and parent.size.x > 0 else Vector2(ProjectSettings.get_setting("display/window/size/viewport_width", 1152), ProjectSettings.get_setting("display/window/size/viewport_height", 648))
		node.position = ((room - node.get_combined_minimum_size()) * 0.5).floor()
	undo.add_do_method(parent, "add_child", node, true)
	undo.add_do_method(node, "set_owner", root)
	for child in Parts.descendants(node):
		undo.add_do_method(child, "set_owner", root)
	undo.add_do_reference(node)
	undo.add_undo_method(parent, "remove_child", node)
	_ensure_theme(parent, undo)
	var map_view := _map_view(root)
	if map_view:
		for box in [node] + Parts.descendants(node):
			if "map_view" in box and box.get("map_view") == null:
				undo.add_do_property(box, "map_view", map_view)
	undo.commit_action()
	_select(node)
	note.emit("Added: %s → inside %s" % [title, parent.name])
	return node


## Puts on the theme if the top of the interface has none.
func _ensure_theme(from: Control, undo: EditorUndoRedoManager) -> void:
	var top := from
	var node: Node = from
	while node is Control:
		if node.theme:
			return
		top = node
		node = node.get_parent()
	undo.add_do_property(top, "theme", _theme())
	undo.add_undo_property(top, "theme", null)
	if Looks.dot(look) > 0:
		undo.add_do_property(top, "texture_filter", CanvasItem.TEXTURE_FILTER_NEAREST)
		undo.add_undo_property(top, "texture_filter", top.texture_filter)


func _theme() -> Theme:
	var saved := Looks.saved()
	return saved if saved else Looks.save(look)


func _pixel_filter(node: Control) -> void:
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if Looks.dot(look) > 0 else CanvasItem.TEXTURE_FILTER_PARENT_NODE


## The topmost interface nodes of the scene.
func ui_tops() -> Array[Control]:
	var tops: Array[Control] = []
	var root := _root()
	if root == null:
		return tops
	if root is Control:
		tops.append(root)
		return tops
	for node in root.find_children("*", "Control", true, false):
		if not node.get_parent() is Control and (node.owner == root):
			tops.append(node)
	return tops


# --- Tabs with parts ----------------------------------------------------------


func _build_parts(page: Control, tab: String) -> void:
	var pictures: bool = MadeLists.value(Lists.TABS, tab, "pictures")
	if MadeLists.value(Lists.TABS, tab, "mine") and not _mine_boxes.has("part"):
		_mine_section(page, "part")
	for group: String in Lists.groups_in(tab):
		var keys := Lists.parts_in(group)
		var head := _head(page, MadeLists.title(Lists.GROUPS, group), MadeLists.value(Lists.GROUPS, group, "color"))
		head.mouse_filter = Control.MOUSE_FILTER_STOP
		head.tooltip_text = "Right click: change the group"
		head.gui_input.connect(func(event: InputEvent) -> void:
			if _is_right_click(event):
				open_definitions("kit_groups", group))
		var grid := GridContainer.new()
		grid.columns = MadeLists.value(Lists.TABS, tab, "wide")
		page.add_child(grid)
		for key: String in keys:
			_part_tile(grid, key, pictures)
		if keys.is_empty():
			_label(page, "Empty. Right click a part and choose \"Name, group, icon...\", or save your own and put it here.", true)
	if Lists.groups_in(tab).is_empty():
		_label(page, "No groups in this tab yet: add one in Definitions > Groups of parts.", true)
	var add := _button(page, "+ New part...", func() -> void: open_maker(Blocks.new_design("part" if MadeLists.has(Blocks.KINDS, "part") else MadeLists.records(Blocks.KINDS).keys()[0])), "Make one in the Panel Maker. Or select anything in the scene and press \"Save as Part\" at the top.")
	add.icon = _editor_icon("Add")


func _part_tile(parent: Control, key: String, pictures: bool) -> Tile:
	var list := Lists.list_of(key)
	var tip: String = MadeLists.value(list, key, "about") + "\n\nRight click: change, move, delete"
	var icon: Texture2D = null
	if not pictures:
		icon = MadeLists.picture(list, key)
		if icon == null:
			icon = _editor_icon(MadeLists.value(list, key, "engine_icon"))
	var tile := _tile(parent, MadeLists.title(list, key), tip, icon, PackedStringArray([Parts.file_of(key)]), add_part.bind(key))
	tile.gui_input.connect(func(event: InputEvent) -> void:
		if _is_right_click(event):
			_part_menu(key, tile))
	if pictures:
		_as_picture(tile, key, Vector2(120, 96))
	elif icon and MadeLists.picture(list, key):
		tile.expand_icon = true
		tile.add_theme_constant_override("icon_max_width", roundi(18 * unit))
	return tile


## A tile that shows the part itself; the thumbnail is drawn later unless it already was.
func _as_picture(tile: Tile, key: String, extent: Vector2) -> void:
	tile.expand_icon = true
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.custom_minimum_size = extent * unit
	_previews[key] = tile
	var file := Parts.file_of(key)
	if _drawn.has(file) and _drawn[file][0] == _stamp(file):
		_show_drawn(tile, _drawn[file])


func _show_drawn(tile: Button, drawn: Array) -> void:
	tile.icon = drawn[1]
	tile.add_theme_constant_override("icon_max_width", drawn[1].get_width())
	tile.custom_minimum_size.y = drawn[2]


## Changes when the thumbnail of a file has to be drawn again.
func _stamp(file: String) -> String:
	return "%d %d" % [FileAccess.get_modified_time(file), _theme_turn]


func _part_menu(key: String, tile: Control) -> void:
	var list := Lists.list_of(key)
	var panel: bool = list["file"] == Lists.PANELS["file"]
	var scene: String = MadeLists.value(list, key, "scene")
	var items := [["Change it (open its scene)", "Edit", func() -> void: change_part(key)]]
	if not design_of(key).is_empty():
		items.append(["Open in the Panel Maker", "PanelContainer", func() -> void: open_maker(design_of(key), key)])
	items.append(["Name, folder..." if panel else "Name, group, icon...", "Rename", func() -> void: open_definitions(list["file"], key)])
	items.append(["Duplicate", "Duplicate", func() -> void: duplicate_part(key)])
	items.append([])
	items.append(["Move up", "MoveUp", func() -> void: move_part(key, -1)])
	items.append(["Move down", "MoveDown", func() -> void: move_part(key, 1)])
	if panel:
		for folder: String in MadeLists.records(Lists.FOLDERS):
			var inside: bool = key in MadeLists.value(Lists.FOLDERS, folder, "panels")
			items.append(["In the folder \"%s\"" % MadeLists.title(Lists.FOLDERS, folder), "", func() -> void: put_in_folder(key, folder, not inside), inside])
	items.append([])
	if scene and ResourceLoader.exists(Parts.original_of(key)):
		items.append(["Look as it came", "Reload", func() -> void:
			change_list(func() -> void: Change.set_in(list, key, "scene", ""))
			note.emit("%s is as it came again. Your version is still in %s." % [Parts.title_of(key), scene])])
	items.append(["Delete", "Remove", func() -> void: delete_part(key)])
	_menu(tile, items)


## The design a part was made with in the Panel Maker; for ready-made panels one that builds the same. Empty if there is none.
func design_of(key: String) -> Dictionary:
	var file := Parts.file_of(key)
	var scene := load(file) as PackedScene if ResourceLoader.exists(file) else null
	if scene == null:
		return {}
	var state := scene.get_state()
	for at in state.get_node_property_count(0):
		if state.get_node_property_name(0, at) == "metadata/" + Blocks.META:
			return state.get_node_property_value(0, at).duplicate(true)
	return Blocks.from_ready(key) if file == Parts.original_of(key) else {}


## Opens the scene of a part. The ones that came with the kit are copied into the project first.
func change_part(key: String) -> String:
	var list := Lists.list_of(key)
	var file := Parts.file_of(key)
	if file.begins_with(Parts.FOLDER):
		var own := Parts.CHANGED + key + ".tscn"
		if not FileAccess.file_exists(own):
			DirAccess.make_dir_recursive_absolute(Parts.CHANGED)
			var copy := (load(file) as PackedScene).duplicate() as PackedScene
			if ResourceSaver.save(copy, own) != OK:
				note.emit("Could not write " + own)
				return ""
			if Engine.is_editor_hint():
				EditorInterface.get_resource_filesystem().update_file(own)
		file = own
		change_list(func() -> void: Change.set_in(list, key, "scene", own))
	if Engine.is_editor_hint():
		EditorInterface.open_scene_from_path(file)
	note.emit("Change it and save (Ctrl+S). From then on the kit adds your version of \"%s\"." % Parts.title_of(key))
	return file


func duplicate_part(key: String) -> String:
	var list := Lists.list_of(key)
	var copy := MadeLists.record(list, key).duplicate(true)
	copy["name"] = MadeLists.title(list, key) + " copy"
	copy["scene"] = Parts.file_of(key)
	var to := Change.free_key(list, copy["name"])
	change_list(func() -> void:
		Change.put(list, copy, to)
		if list["file"] == Lists.PANELS["file"] and MadeLists.has(Lists.FOLDERS, template):
			_put_panel(to, template, true))
	note.emit("\"%s\" added. \"Change it\" would open the same scene as the first one; use the Panel Maker or give it another scene." % copy["name"] if not copy["scene"].begins_with(Parts.FOLDER) else "\"%s\" added. Right click it to change it." % copy["name"])
	return to


## One place up or down among the ones it stands with.
func move_part(key: String, by: int) -> void:
	var list := Lists.list_of(key)
	if list["file"] == Lists.PANELS["file"]:
		if not MadeLists.has(Lists.FOLDERS, template):
			return
		var shown: Array = MadeLists.value(Lists.FOLDERS, template, "panels").duplicate()
		var at := shown.find(key)
		if at + by in range(shown.size()):
			shown.remove_at(at)
			shown.insert(at + by, key)
			change_list(func() -> void: Change.set_in(Lists.FOLDERS, template, "panels", shown))
		return
	var near := Lists.parts_in(MadeLists.value(list, key, "group"))
	var place := near.find(key) + by
	if place not in range(near.size()):
		return
	var after := near.find(key) + (2 if by > 0 else -1)
	change_list(func() -> void: Change.move(list, key, near[after] if after in range(near.size()) else ""))


func put_in_folder(key: String, folder: String, inside: bool) -> void:
	change_list(func() -> void: _put_panel(key, folder, inside))


func _put_panel(key: String, folder: String, inside: bool) -> void:
	var panels: Array = MadeLists.value(Lists.FOLDERS, folder, "panels").duplicate()
	panels.erase(key)
	if inside:
		panels.append(key)
	Change.set_in(Lists.FOLDERS, folder, "panels", panels)


func delete_part(key: String) -> void:
	var list := Lists.list_of(key)
	var title := Parts.title_of(key)
	change_list(func() -> void:
		if list["file"] == Lists.PANELS["file"]:
			for folder: String in MadeLists.records(Lists.FOLDERS):
				if key in MadeLists.value(Lists.FOLDERS, folder, "panels"):
					_put_panel(key, folder, false)
			for start: String in MadeLists.records(Lists.SCENES):
				var used: Array = MadeLists.value(Lists.SCENES, start, "panels").duplicate()
				if key in used:
					used.erase(key)
					Change.set_in(Lists.SCENES, start, "panels", used)
		Change.erase(list, key))
	note.emit("\"%s\" is out of the kit; scenes that have it keep it. Undo in Definitions brings it back." % title)


# --- Panel tab ----------------------------------------------------------------


func _build_ready(page: Control) -> void:
	# Folder list
	_folder_view = VBoxContainer.new()
	page.add_child(_folder_view)
	_head(_folder_view, "Folders")
	_folder_grid = GridContainer.new()
	_folder_grid.columns = 2
	_folder_view.add_child(_folder_grid)
	var new_folder := _button(_folder_view, "New folder", ask_folder, "A folder for your own panels; panels of the kit can be put into it too.")
	new_folder.icon = _editor_icon("FolderCreate")
	# Inside the folder
	_inside_view = VBoxContainer.new()
	page.add_child(_inside_view)
	var top := HBoxContainer.new()
	_inside_view.add_child(top)
	var back := _button(top, "Folders", choose_template.bind(""), "Back to the folder list.")
	back.icon = _editor_icon("Back")
	_inside_title = Label.new()
	_inside_title.add_theme_color_override("font_color", OWN_COLOR)
	_inside_title.add_theme_font_size_override("font_size", int(18 * unit))
	_inside_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inside_title.clip_text = true
	top.add_child(_inside_title)
	_template_about = _label(_inside_view, "", true)
	_template_values = _button(_inside_view, "", func() -> void: add_template_values(), "Adds the values of this folder to the Values tab (existing ones stay).")
	_template_values.icon = _editor_icon("Add")
	_template_values.clip_text = true
	var tools := HFlowContainer.new()
	_inside_view.add_child(tools)
	var add := _button(tools, "+ New panel...", func() -> void: open_maker(), "Make one in the Panel Maker")
	add.icon = _editor_icon("PanelContainer")
	_button(tools, "What is in it...", func() -> void: change_folder(template), "Choose the panels, the name, the icon and the values of this folder").icon = _editor_icon("Edit")
	_inside_view.add_child(HSeparator.new())
	var box := VBoxContainer.new()
	_inside_view.add_child(box)
	_mine_boxes["panel"] = box
	for file in Parts.mine_all("panel"):
		_mine_seen[file] = FileAccess.get_modified_time(file)
	_ready_head = _head(_inside_view, "Built-in panels")
	for key: String in MadeLists.records(Lists.PANELS):
		var tile := _part_tile(_inside_view, key, true)
		if tile.icon == null:
			tile.custom_minimum_size = Vector2(0, 120) * unit
		else:
			tile.custom_minimum_size.x = 0
		_ready_tiles[key] = tile
	fill_folders()


## Own files without those that were put among the ready-made ones.
func own_files(kind: String, folder := "") -> PackedStringArray:
	var taken := {}
	var list := Lists.PANELS if kind == "panel" else Lists.PARTS
	for key: String in MadeLists.records(list):
		taken[MadeLists.value(list, key, "scene")] = true
	return PackedStringArray(Array(Parts.mine(kind, folder)).filter(func(file: String) -> bool: return not taken.has(file)))


## Rebuilds the folder buttons.
func fill_folders() -> void:
	if _folder_grid == null:
		return
	for child in _folder_grid.get_children():
		_folder_grid.remove_child(child)
		child.queue_free()
	for key: String in MadeLists.records(Lists.FOLDERS):
		var count: int = MadeLists.value(Lists.FOLDERS, key, "panels").size() + own_files("panel", key).size()
		var picture := MadeLists.picture(Lists.FOLDERS, key)
		_folder_tile(key, MadeLists.title(Lists.FOLDERS, key), count, picture if picture else _editor_icon("Folder"), MadeLists.value(Lists.FOLDERS, key, "about"))
	for folder in Parts.mine_folders("panel"):
		if not MadeLists.has(Lists.FOLDERS, folder):
			_folder_tile(folder, folder, own_files("panel", folder).size(), _editor_icon("Folder"), "Your folder.")
	if own_files("panel").size():
		_folder_tile("/", "My panels", own_files("panel").size(), _editor_icon("Folder"), "Panels you saved without a folder.")


func _folder_tile(key: String, title: String, count: int, picture: Texture2D, tip: String) -> void:
	var tile := Button.new()
	tile.name = "Folder_" + key.validate_node_name()
	tile.text = "%s\n%d panels" % [title, count]
	tile.tooltip_text = tip + ("" if key == "/" else "\nRight click: change, move, delete")
	tile.icon = picture
	tile.expand_icon = true
	tile.add_theme_constant_override("icon_max_width", int(40 * unit))
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.custom_minimum_size = Vector2(0, 92) * unit
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.pressed.connect(choose_template.bind(key))
	if key != "/":
		tile.gui_input.connect(func(event: InputEvent) -> void:
			if _is_right_click(event):
				_folder_menu(key, tile))
	_folder_grid.add_child(tile)


func _folder_menu(folder: String, tile: Control) -> void:
	var place := Parts.MINE + "panel/" + folder
	var known := MadeLists.has(Lists.FOLDERS, folder)
	var items := [["Name, icon, panels, values...", "Edit", func() -> void: change_folder(folder)]]
	if known:
		var keys: Array = MadeLists.records(Lists.FOLDERS).keys()
		var at := keys.find(folder)
		if at > 0:
			items.append(["Move up", "MoveUp", func() -> void: change_list(func() -> void: Change.move(Lists.FOLDERS, folder, keys[at - 1]))])
		if at < keys.size() - 1:
			items.append(["Move down", "MoveDown", func() -> void: change_list(func() -> void: Change.move(Lists.FOLDERS, folder, keys[at + 2] if at + 2 < keys.size() else ""))])
	if DirAccess.dir_exists_absolute(place):
		items.append(["Show the folder", "Filesystem", func() -> void: EditorInterface.get_file_system_dock().navigate_to_path(place + "/")])
	items.append([])
	items.append(["Delete the folder", "Remove", func() -> void:
		if Parts.mine("panel", folder).size() or not known:
			ask_delete(place)
		else:
			delete_folder(folder)])
	_menu(tile, items)


## Opens the folder in the Definitions window; one that only is a folder on the disk gets a record first.
func change_folder(folder: String) -> void:
	if folder in ["", "/"]:
		open_definitions("kit_folders")
		return
	if not MadeLists.has(Lists.FOLDERS, folder):
		change_list(func() -> void: Change.put(Lists.FOLDERS, {"name": folder}, folder))
	open_definitions("kit_folders", folder)


## Takes a folder out of the list; the panels in it stay in the kit.
func delete_folder(folder: String) -> void:
	var title := MadeLists.title(Lists.FOLDERS, folder)
	change_list(func() -> void: Change.erase(Lists.FOLDERS, folder))
	var place := Parts.MINE + "panel/" + folder
	if DirAccess.dir_exists_absolute(place) and Parts.mine("panel", folder).is_empty():
		DirAccess.remove_absolute(place)
	note.emit("Folder \"%s\" deleted. Undo in Definitions brings it back." % title)


## Asks for the name of the new folder.
func ask_folder() -> void:
	var ask := ConfirmationDialog.new()
	ask.title = "New folder"
	ask.ok_button_text = "Open"
	ask.cancel_button_text = "Cancel"
	var column := VBoxContainer.new()
	ask.add_child(column)
	_label(column, "Name of the folder?")
	var field := LineEdit.new()
	field.text = "My folder"
	field.custom_minimum_size.x = 280 * unit
	column.add_child(field)
	ask.register_text_enter(field)
	ask.confirmed.connect(func() -> void: make_folder(field.text))
	ask.visibility_changed.connect(func() -> void:
		if not ask.visible:
			ask.queue_free.call_deferred())
	add_child(ask)
	ask.popup_centered()
	field.grab_focus()
	field.select_all()


## Creates your own folder and goes into it. Returns its key.
func make_folder(title: String) -> String:
	var clean := title.strip_edges()
	if clean.validate_filename().is_empty():
		return ""
	var key := Change.free_key(Lists.FOLDERS, clean)
	DirAccess.make_dir_recursive_absolute(Parts.MINE + "panel/" + key)
	template = key
	change_list(func() -> void: Change.put(Lists.FOLDERS, {"name": clean}, key))
	choose_template(key)
	note.emit("Folder created: %s. Make a panel in the Panel Maker, or select one in the scene and press \"Save as Panel\"; it will come here." % clean)
	return key


## Draws the thumbnails of the parts with the current theme; those already drawn are left as they are.
func draw_previews(keys: Array = []) -> void:
	if not is_inside_tree():
		return
	if keys.is_empty():
		if _previews_done:
			return
		_previews_done = true
		keys = _previews.keys()
	var turn := _theme_turn
	keys = keys.filter(func(key: String) -> bool:
		var file := Parts.file_of(key)
		return ResourceLoader.exists(file) and not (_drawn.has(file) and _drawn[file][0] == _stamp(file) and is_instance_valid(_previews.get(key)) and _previews[key].icon))
	if keys.is_empty():
		return
	var screen_size := Vector2i(1152, 648)
	var port := SubViewport.new()
	port.size = screen_size
	port.transparent_bg = false
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(port)
	var back := ColorRect.new()
	back.color = Lists.BACK
	back.size = Vector2(screen_size)
	port.add_child(back)
	var holder := Control.new()
	holder.size = Vector2(screen_size)
	holder.theme = _theme()
	_pixel_filter(holder)
	port.add_child(holder)
	for key: String in keys:
		# The theme changed or the tabs were built again while drawing: another turn draws the rest.
		if turn != _theme_turn or not is_inside_tree():
			break
		var file := Parts.file_of(key)
		if not is_instance_valid(_previews.get(key)):
			continue
		var stamp := _stamp(file)
		if _drawn.has(file) and _drawn[file][0] == stamp:
			_show_drawn(_previews[key], _drawn[file])
			continue
		var scene := ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
		var node := scene.instantiate() if scene else null
		if not node is Control:
			if node:
				node.free()
			continue
		var small := not Parts.is_panel(key)
		if small:
			node.position = Vector2(60, 60)
		holder.add_child(node)
		for i in 4:
			await get_tree().process_frame
		RenderingServer.force_draw(false)
		await get_tree().process_frame
		var image := port.get_texture().get_image()
		if image and not image.is_empty():
			# Only the panel itself, with a small margin.
			var shown: Control = node.get_child(0) if node is CenterContainer and node.get_child_count() else node
			var area := shown.get_global_rect().grow(10 if small else 14).intersection(Rect2(Vector2.ZERO, Vector2(screen_size)))
			if area.size.x >= 8 and area.size.y >= 8:
				image = image.get_region(Rect2i(area))
			# A small part is enlarged at most twice; a large panel is shrunk to fit the box.
			var room := Vector2(108, 60) if small else Vector2(220, 120)
			var factor := minf(minf(room.x / image.get_width(), room.y / image.get_height()), 2.0)
			var height := image.get_height() * factor
			image.resize(maxi(1, roundi(image.get_width() * factor * unit)), maxi(1, roundi(height * unit)), Image.INTERPOLATE_LANCZOS)
			_drawn[file] = [stamp, ImageTexture.create_from_image(image), (maxf(height, 60.0 if small else 0.0) + 34) * unit]
			if is_instance_valid(_previews.get(key)):
				_show_drawn(_previews[key], _drawn[file])
		node.queue_free()
	port.queue_free()


# --- Folders ------------------------------------------------------------------


## Opens a folder in the Panel tab. "" goes back to the folder list.
func choose_template(key: String) -> void:
	if key != "" and key != "/" and not MadeLists.has(Lists.FOLDERS, key) and not key in Parts.mine_folders("panel"):
		key = ""
	template = key
	if Engine.is_editor_hint():
		EditorInterface.get_editor_settings().set_project_metadata("ui_kit", "template", key)
	if _folder_view == null:
		return
	_folder_view.visible = key == ""
	_inside_view.visible = key != ""
	if key == "":
		fill_folders()
		return
	var known := MadeLists.has(Lists.FOLDERS, key)
	var shown: Array = MadeLists.value(Lists.FOLDERS, key, "panels").filter(func(panel: String) -> bool: return _ready_tiles.has(panel)) if known else []
	for panel_key: String in _ready_tiles:
		_ready_tiles[panel_key].visible = panel_key in shown
	# Keep the order of the folder.
	for index in shown.size():
		_inside_view.move_child(_ready_tiles[shown[index]], _ready_head.get_index() + 1 + index)
	_ready_head.visible = not shown.is_empty()
	fill_mine("panel")
	if not known:
		_inside_title.text = "My panels" if key == "/" else key
		_template_about.text = "Panels you saved."
		_template_values.visible = false
		return
	_inside_title.text = "%s · %d panels" % [MadeLists.title(Lists.FOLDERS, key), shown.size()]
	_template_about.text = MadeLists.value(Lists.FOLDERS, key, "about")
	_template_about.visible = _template_about.text != ""
	var values := Lists.values_of(key)
	_template_values.visible = not values.is_empty()
	var names := PackedStringArray()
	for row: Array in values:
		names.append(row[0].to_lower())
	_template_values.text = "Add its values: " + ", ".join(names)
	_template_values.tooltip_text = "%s will be added to the Values tab; existing ones are not touched." % ", ".join(names)


## Adds the values of a folder to the Values tab; existing ones are not changed.
func add_template_values(folder := "") -> void:
	if folder.is_empty():
		folder = template
	if not MadeLists.has(Lists.FOLDERS, folder):
		return
	var have := {}
	for item: Dictionary in Store.list():
		have[item["name"]] = true
	var added := PackedStringArray()
	for row: Array in Lists.values_of(folder):
		if not have.has(Parts.key_of(row[0])):
			add_value(row[0], row[1])
			added.append(row[0])
	note.emit("Added to Values: " + ", ".join(added) if added else "The values of this folder are already in Values.")


# --- Actions of the selected button -------------------------------------------


## The map in the scene (Map Workshop); null if none.
func _map_view(root: Node) -> Node:
	if root == null:
		return null
	if root.has_signal("province_clicked"):
		return root
	for node in root.find_children("*", "", true, false):
		if node.has_signal("province_clicked") and (node.owner == root):
			return node
	return null


## Windows opened / closed when the button is pressed.
func _press_row(button: BaseButton) -> void:
	var root := _root()
	var head := _label(_picked, "On press:", false)
	head.add_theme_color_override("font_color", Color("#9fc6ff"))
	for link in button.get_signal_connection_list("pressed"):
		var target: Object = link.callable.get_object()
		var method: String = link.callable.get_method()
		var action := Lists.action_of(link.callable)
		if target is Control and action and (target == root or root.is_ancestor_of(target)):
			var row := HBoxContainer.new()
			_picked.add_child(row)
			var text := _label(row, "• %s → %s" % [target.name, MadeLists.title(Lists.ACTIONS, action)])
			text.autowrap_mode = TextServer.AUTOWRAP_OFF
			text.clip_text = true
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var cut := _button(row, "×", unlink_press.bind(button, target, action), "Remove this link")
			cut.flat = true
	var row := HBoxContainer.new()
	_picked.add_child(row)
	var targets := OptionButton.new()
	targets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	targets.clip_text = true
	targets.tooltip_text = "Which window or panel?"
	var found := press_targets(button)
	for target in found:
		targets.add_item(str(target.name))
	row.add_child(targets)
	var actions := OptionButton.new()
	row.add_child(actions)
	var fill_actions := func(index: int) -> void:
		actions.clear()
		if index < 0 or index >= found.size():
			return
		var target: Control = found[index]
		for action: String in Lists.actions_for(target):
			actions.add_item(MadeLists.title(Lists.ACTIONS, action))
			actions.set_item_metadata(-1, action)
	targets.item_selected.connect(fill_actions)
	fill_actions.call(0)
	var add := _button(row, "Bind", func() -> void:
		if targets.selected >= 0 and actions.selected >= 0:
			link_press(button, found[targets.selected], actions.get_item_metadata(actions.selected)), "Pressing the button does this to the part you chose. No code needed.\nMore actions: Definitions > On press.")
	add.disabled = found.is_empty()
	if found.is_empty():
		targets.add_item("(no window in the scene)")
	if button is Button and (button.get_script() == null or button.get_script() == GoButton):
		_game_row(button)


## What the button does to the whole game: opens a scene, ends the game...
func _game_row(button: Button) -> void:
	var row := HBoxContainer.new()
	_picked.add_child(row)
	_label(row, "For the game:").autowrap_mode = TextServer.AUTOWRAP_OFF
	var pick := OptionButton.new()
	pick.clip_text = true
	pick.fit_to_longest_item = false
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.tooltip_text = "Its settings (which scene, which value) are in the Inspector."
	row.add_child(pick)
	pick.add_item("Nothing")
	for does: String in GoButton.Does:
		pick.add_item(does.capitalize())
	pick.select(button.get("does") + 1 if button.get_script() == GoButton else 0)
	pick.item_selected.connect(func(at: int) -> void: set_game_action(button, at - 1))


## does: one of GoButton.Does, -1 for nothing.
func set_game_action(button: Button, does: int) -> void:
	var undo := _undo()
	undo.create_action("UI Kit: what the button does", UndoRedo.MERGE_DISABLE, _root())
	undo.add_do_property(button, "script", GoButton if does >= 0 else null)
	if does >= 0:
		undo.add_do_property(button, "does", does)
	undo.add_undo_property(button, "script", button.get_script())
	if button.get_script() == GoButton:
		for property: String in ["does", "scene", "value_name", "amount", "slot"]:
			undo.add_undo_property(button, property, button.get(property))
	undo.commit_action()
	EditorInterface.edit_node(button)
	show_picked.call_deferred()
	note.emit("%s: choose its settings in the Inspector on the right." % button.name if does in [GoButton.Does.OPEN_SCENE, GoButton.Does.CHANGE_VALUE, GoButton.Does.SET_VALUE] else "%s is set." % button.name)


## Things the button can do something to: windows, boxes (except the button itself and what contains it).
func press_targets(button: Node) -> Array[Control]:
	var found: Array[Control] = []
	var root := _root()
	if root == null:
		return found
	var all: Array[Node] = [root]
	all.append_array(root.find_children("*", "Control", true, false))
	for node in all:
		if not node is Control or node == button or node.is_ancestor_of(button) or (node.owner != root and node != root):
			continue
		if Lists.actions_for(node):
			found.append(node)
	return found


## action: key of the list "On press".
func link_press(button: BaseButton, target: Control, action: String) -> void:
	var call := Lists.action_call(target, action)
	if button.is_connected("pressed", call):
		return
	var title := MadeLists.title(Lists.ACTIONS, action)
	var undo := _undo()
	undo.create_action("UI Kit: on press, %s: %s" % [target.name, title], UndoRedo.MERGE_DISABLE, _root())
	undo.add_do_method(button, "connect", "pressed", call, CONNECT_PERSIST)
	undo.add_undo_method(button, "disconnect", "pressed", call)
	undo.add_do_method(self, "show_picked")
	undo.add_undo_method(self, "show_picked")
	undo.commit_action()
	EditorInterface.mark_scene_as_unsaved()
	note.emit("%s on press → %s: %s" % [button.name, target.name, title])


func unlink_press(button: BaseButton, target: Control, action: String) -> void:
	var call := Lists.action_call(target, action)
	if not button.is_connected("pressed", call):
		return
	var undo := _undo()
	undo.create_action("UI Kit: remove link", UndoRedo.MERGE_DISABLE, _root())
	undo.add_do_method(button, "disconnect", "pressed", call)
	undo.add_undo_method(button, "connect", "pressed", call, CONNECT_PERSIST)
	undo.add_do_method(self, "show_picked")
	undo.add_undo_method(self, "show_picked")
	undo.commit_action()
	EditorInterface.mark_scene_as_unsaved()


## Text shown when hovered.
func _tip_row(node: Control) -> void:
	var row := HBoxContainer.new()
	_picked.add_child(row)
	var tip_label := _label(row, "Tooltip:")
	tip_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var field := LineEdit.new()
	field.text = node.tooltip_text
	field.placeholder_text = "Text shown when hovered"
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	var apply := func(_text := "") -> void:
		if field.text == node.tooltip_text:
			return
		var undo := _undo()
		undo.create_action("UI Kit: tooltip", UndoRedo.MERGE_ENDS, _root())
		undo.add_do_property(node, "tooltip_text", field.text)
		undo.add_undo_property(node, "tooltip_text", node.tooltip_text)
		undo.commit_action()
	field.text_submitted.connect(apply)
	field.focus_exited.connect(apply)


func _sizes_button() -> void:
	var button := _button(_picked, "Try screen sizes", show_sizes, "Shows your interface side by side on several screens and tells you which parts overflow. The screens: Definitions > Screens.")
	button.icon = _editor_icon("Viewport")


func show_sizes() -> Window:
	var root := _root()
	if root == null:
		return null
	var window := Sizes.new()
	add_child(window)
	window.show_scene(root, Looks.dot(look) > 0)
	return window


# --- Values tab ---------------------------------------------------------------


func _build_values(page: Control) -> void:
	_values_box = VBoxContainer.new()
	page.add_child(_values_box)
	fill_values()


func fill_values() -> void:
	if _values_box == null:
		return
	for child in _values_box.get_children():
		_values_box.remove_child(child)
		child.queue_free()
	var has_store: bool = plugin == null or plugin.call("has_store")
	if not has_store:
		var warn := _label(_values_box, "The Game store is not registered in the project; values will not work in the game.")
		warn.add_theme_color_override("font_color", Color("#ffb070"))
		_button(_values_box, "Add the Game store to the project", func() -> void:
			plugin.call("add_store")
			fill_values())
	var open_row := HBoxContainer.new()
	_values_box.add_child(open_row)
	var edit := _button(open_row, "Change the values", open_values, "Opens the values scene; all numbers are in the Inspector.")
	edit.icon = _editor_icon("Edit")
	var code := _button(open_row, "Open the code", open_values_code, "Opens values.gd. For deleting or renaming a value.")
	code.icon = _editor_icon("Script")
	var items := Store.list()
	for item in items:
		var row := HBoxContainer.new()
		_values_box.add_child(row)
		var title := Label.new()
		title.text = item["name"]
		title.tooltip_text = "On screen: %s\nIn code: Game.%s" % [item["title"], item["name"]]
		title.mouse_filter = Control.MOUSE_FILTER_PASS
		title.clip_text = true
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		var start := Label.new()
		start.text = "computed" if item["computed"] else str(item["value"])
		start.tooltip_text = "The game fills this in" if item["computed"] else "When the game starts"
		start.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(start)
		var bind := _button(row, "", bind_value.bind(str(item["name"])), "Binds the counter, bar, text or cost button selected in the scene to this value.")
		bind.icon = _editor_icon("Slot")
	var add_row := HBoxContainer.new()
	_values_box.add_child(add_row)
	var name_field := LineEdit.new()
	name_field.placeholder_text = "New value: Gold, Health, Day..."
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_row.add_child(name_field)
	var add_it := func(_text := "") -> void:
		if name_field.text.strip_edges():
			add_value(name_field.text.strip_edges())
	name_field.text_submitted.connect(add_it)
	_button(add_row, "+ Add", add_it)
	var with_values := MadeLists.records(Lists.FOLDERS).keys().filter(func(key: String) -> bool: return not Lists.values_of(key).is_empty())
	if with_values:
		var more := MenuButton.new()
		more.flat = false
		more.text = "Add the values of a kind of game"
		more.tooltip_text = "Existing values stay. Which values belong to a kind of game: Definitions > Panel folders."
		_values_box.add_child(more)
		for key: String in with_values:
			var names := PackedStringArray()
			for row: Array in Lists.values_of(key):
				names.append(row[0])
			more.get_popup().add_item("%s: %s" % [MadeLists.title(Lists.FOLDERS, key), ", ".join(names)])
		more.get_popup().index_pressed.connect(func(at: int) -> void: add_template_values(with_values[at]))


## Opens the values scene and selects its node; all values show up in the Inspector.
func open_values() -> void:
	make_values_file()
	EditorInterface.open_scene_from_path(Store.SCENE)
	var root := EditorInterface.get_edited_scene_root()
	if root and root.scene_file_path == Store.SCENE:
		EditorInterface.edit_node(root)


func open_values_code() -> void:
	make_values_file()
	EditorInterface.edit_script(load(Store.SCRIPT))
	EditorInterface.set_main_screen_editor("Script")


## Creates an empty values file if the project has none; does not touch an existing one.
static func make_values_file() -> void:
	DirAccess.make_dir_recursive_absolute(Store.SCRIPT.get_base_dir())
	if not FileAccess.file_exists(Store.SCRIPT):
		_write(Store.SCRIPT, """extends "res://addons/ui_kit/scripts/store.gd"
## All values of the game. Reachable from any code as "Game": Game.gold += 50
## To change them, open the game/values.tscn scene and select the "Game" node; they are all in the Inspector.

## Name and icon shown on screen. A value not listed here is shown with its own name.
const LOOKS := {
}
""")
	if not FileAccess.file_exists(Store.SCENE):
		_write(Store.SCENE, """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="%s" id="1_values"]

[node name="Game" type="Node"]
script = ExtResource("1_values")
""" % Store.SCRIPT)


static func _write(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(path)
	return true


## Adds an "@export var" line at the end of the values file. Returns the name to use in code; "" if it could not be added.
func add_value(title: String, start: Variant = 0) -> String:
	make_values_file()
	var key := Parts.key_of(title)
	var script := load(Store.SCRIPT) as Script
	for item in Store.list():
		if item["name"] == key:
			note.emit("\"%s\" already exists." % title)
			return key
	if not _free_name(script, key):
		note.emit("\"%s\" cannot be the name of a value; try another one." % title)
		return ""
	var text := FileAccess.get_file_as_string(Store.SCRIPT)
	const GROUP := "@export_group(\"Added from the panel\")"
	text = text.strip_edges(false, true) + "\n"
	if not text.contains(GROUP):
		text += "\n" + GROUP + "\n"
	text += "@export var %s := %s\n" % [key, var_to_str(start)]
	# A name with accents should look right on screen: "cafe" → "Café".
	const LOOKS := "const LOOKS := {\n"
	if key.capitalize() != title and text.contains(LOOKS):
		text = text.replace(LOOKS, LOOKS + "\t\"%s\": {\"title\": %s},\n" % [key, var_to_str(title)])
	if not _write(Store.SCRIPT, text):
		note.emit("Could not add the value: the file cannot be written.")
		return ""
	script.source_code = text
	script.reload(true)
	fill_values.call_deferred()
	note.emit("Value added: %s (Game.%s in code)" % [title, key])
	return key


## Is the name valid in code and free of clashes with Godot's or the store's own names?
static func _free_name(script: Script, key: String) -> bool:
	if not key.is_valid_ascii_identifier() or key in ["if", "for", "var", "and", "or", "not", "in", "is", "as", "func", "class", "while", "match", "pass", "self", "return", "break", "const", "enum", "static", "signal", "extends", "super", "true", "false", "null", "await", "when", "elif", "else", "continue", "void"]:
		return false
	for list: Array in [ClassDB.class_get_property_list("Node"), ClassDB.class_get_method_list("Node"), ClassDB.class_get_signal_list("Node"), script.get_script_method_list(), script.get_script_signal_list()]:
		for info: Dictionary in list:
			if info["name"] == key:
				return false
	return true


## Binds the part selected in the scene to the value.
func bind_value(key: String) -> void:
	var node := picked()
	if node == null:
		note.emit("Select a counter, bar, text or cost button in the scene first.")
		return
	var start: Variant = 0
	var title := key
	for item: Dictionary in Store.list():
		if item["name"] == key:
			start = item.get("value", 0)
			title = item.get("title", key)
	if not ("cost_value" in node or "bound_to" in node or (node is Label and (node.get_script() == null or "template" in node))):
		note.emit("%s cannot be bound to a value. Add a Resource counter or Value text from the Part tab." % node.name)
		return
	var undo := _undo()
	undo.create_action("UI Kit: %s → %s" % [node.name, title], UndoRedo.MERGE_DISABLE, _root())
	if "cost_value" in node:
		undo.add_do_property(node, "cost_value", key)
		undo.add_undo_property(node, "cost_value", node.get("cost_value"))
	elif "bound_to" in node:
		undo.add_do_property(node, "bound_to", key)
		undo.add_undo_property(node, "bound_to", node.get("bound_to"))
		if "value" in node and (start is int or start is float):
			undo.add_do_property(node, "value", start)
			undo.add_undo_property(node, "value", node.get("value"))
		if "title" in node and node.get_script() and node.get_script().resource_path.ends_with("resource_counter.gd"):
			undo.add_do_property(node, "title", title)
			undo.add_undo_property(node, "title", node.get("title"))
	elif node is Label and (node.get_script() == null or "template" in node):
		var template := "%s: {%s}" % [title, key]
		if node.get_script() == null:
			undo.add_do_property(node, "script", load(Parts.SCRIPTS + "bound_text.gd"))
			undo.add_undo_property(node, "script", null)
			undo.add_undo_property(node, "text", node.text)
		else:
			undo.add_undo_property(node, "template", node.get("template"))
		undo.add_do_property(node, "template", template)
	undo.commit_action()
	EditorInterface.edit_node(node)
	note.emit("%s is bound to the value %s." % [node.name, title])


# --- Your own parts -----------------------------------------------------------


func _mine_section(page: Control, kind: String) -> void:
	var box := VBoxContainer.new()
	page.add_child(box)
	_mine_boxes[kind] = box
	fill_mine(kind)
	for file in Parts.mine_all(kind):
		_mine_seen[file] = FileAccess.get_modified_time(file)


## Rebuilds the list of your own parts.
func fill_mine(kind: String) -> void:
	var box: VBoxContainer = _mine_boxes.get(kind)
	if box == null:
		return
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var folder := _open_folder() if kind == "panel" else ""
	var files := own_files(kind, folder)
	var head := _label(box, "My parts" if kind == "part" else ("Your panels" if MadeLists.has(Lists.FOLDERS, folder) else "Panels"))
	head.add_theme_color_override("font_color", OWN_COLOR)
	if files.is_empty():
		_label(box, "None yet. Select something in the scene and press \"Save as %s\" at the top; it will come here." % Parts.MINE_KINDS[kind], true)
	else:
		_label(box, "Right click: edit, delete.", true)
	var grid := GridContainer.new()
	grid.columns = 2 if kind == "part" else 1
	box.add_child(grid)
	for file in files:
		var tile := _tile(grid, Parts.title_of(file), "Saved by you: " + Parts.MINE_KINDS[kind].to_lower(), null, PackedStringArray([file]), add_part.bind(file))
		_as_picture(tile, file, Vector2(120, 96) if kind == "part" else Vector2(0, 120))
		tile.gui_input.connect(func(event: InputEvent) -> void:
			if _is_right_click(event):
				_mine_menu(file, tile))
	box.add_child(HSeparator.new())


## Name on disk of the folder open in the Panel tab ("" for the top level).
func _open_folder() -> String:
	return "" if template == "/" or template == "" else template


## Refreshes the list if your own parts in the folder changed and draws new or changed thumbnails.
func refresh_mine() -> void:
	var redraw: Array = []
	for kind: String in Parts.MINE_KINDS:
		var files := Parts.mine_all(kind)
		var changed := false
		for file in files:
			if _mine_seen.get(file, -1) != FileAccess.get_modified_time(file):
				changed = true
		for file: String in _mine_seen:
			if file.begins_with(Parts.MINE + kind + "/") and not file in files:
				changed = true
		if not changed:
			continue
		for file in files:
			if _mine_seen.get(file, -1) != FileAccess.get_modified_time(file):
				redraw.append(file)
		for file: String in _mine_seen.keys():
			if file.begins_with(Parts.MINE + kind + "/") and not file in files:
				_mine_seen.erase(file)
				_previews.erase(file)
		fill_mine(kind)
		for file in files:
			_mine_seen[file] = FileAccess.get_modified_time(file)
	fill_folders()
	if redraw and _previews_done:
		draw_previews(redraw)


func _mine_menu(file: String, tile: Control) -> void:
	var items := [["Edit (open its scene)", "Edit", func() -> void:
		EditorInterface.open_scene_from_path(file)
		note.emit("Edit and save it (Ctrl+S); the thumbnail refreshes when you return to the tab.")]]
	var design := design_of(file)
	if not design.is_empty():
		items.append(["Open in the Panel Maker", "PanelContainer", func() -> void: open_maker(design, file)])
	items.append(["Put it among the ready-made ones", "Add", func() -> void: take_into_kit(file)])
	items.append(["Show the file", "Filesystem", func() -> void: EditorInterface.get_file_system_dock().navigate_to_path(file)])
	items.append([])
	items.append(["Delete", "Remove", func() -> void: ask_delete(file)])
	_menu(tile, items)


## An own part gets a record in the list of parts or panels, so it can have a group, an icon and an explanation.
func take_into_kit(file: String) -> String:
	var panel := file.begins_with(Parts.MINE + "panel/")
	var list := Lists.PANELS if panel else Lists.PARTS
	var record := {"name": Parts.title_of(file), "scene": file}
	if not panel and MadeLists.records(Lists.GROUPS):
		record["group"] = "ready" if MadeLists.has(Lists.GROUPS, "ready") else MadeLists.records(Lists.GROUPS).keys()[0]
	var key := Change.free_key(list, record["name"])
	var folder := template
	change_list(func() -> void:
		Change.put(list, record, key)
		if panel and MadeLists.has(Lists.FOLDERS, folder):
			_put_panel(key, folder, true))
	open_definitions(list["file"], key)
	return key


func ask_delete(file: String) -> void:
	var ask := ConfirmationDialog.new()
	ask.title = "Delete it?"
	var is_folder := DirAccess.dir_exists_absolute(file)
	ask.dialog_text = ("Delete the folder \"%s\" and everything in it?" if is_folder else "Delete \"%s\"?") % file.get_file().get_basename() + "\nIt goes to the recycle bin; the ones you already added to scenes stay."
	ask.ok_button_text = "Delete"
	ask.cancel_button_text = "Cancel"
	ask.confirmed.connect(delete_mine.bind(file))
	ask.visibility_changed.connect(func() -> void:
		if not ask.visible:
			ask.queue_free.call_deferred())
	add_child(ask)
	ask.popup_centered()


## Moves your own part to the recycle bin.
func delete_mine(file: String) -> void:
	var error := OS.move_to_trash(ProjectSettings.globalize_path(file))
	if error != OK:
		note.emit("Could not delete: " + file)
		return
	if FileAccess.file_exists(file + ".uid"):
		OS.move_to_trash(ProjectSettings.globalize_path(file + ".uid"))
	if DirAccess.dir_exists_absolute(Parts.MINE + "panel/") and file.get_base_dir() == Parts.MINE + "panel" and MadeLists.has(Lists.FOLDERS, file.get_file()):
		var folder := file.get_file()
		change_list(func() -> void: Change.erase(Lists.FOLDERS, folder))
	EditorInterface.get_resource_filesystem().scan()
	note.emit("Deleted (in the recycle bin): " + file.get_file().get_basename())
	if template != "" and not MadeLists.has(Lists.FOLDERS, template) and not DirAccess.dir_exists_absolute(Parts.MINE + "panel/" + _open_folder()):
		choose_template("")
	refresh_mine()


## Opens the save window: asks for a name.
func ask_save(node: Node, kind: String) -> void:
	_save_node = node
	_save_kind = kind
	if _save_dialog == null:
		_save_dialog = ConfirmationDialog.new()
		_save_dialog.ok_button_text = "Save"
		_save_dialog.cancel_button_text = "Cancel"
		var column := VBoxContainer.new()
		_save_dialog.add_child(column)
		_label(column, "Name?")
		_save_name = LineEdit.new()
		_save_name.custom_minimum_size.x = 300 * unit
		_save_name.text_changed.connect(func(_text: String) -> void: _check_save_name())
		_save_name.text_submitted.connect(func(_text: String) -> void:
			_save_dialog.hide()
			_save_confirmed())
		column.add_child(_save_name)
		_save_folder_row = HBoxContainer.new()
		column.add_child(_save_folder_row)
		var where := Label.new()
		where.text = "Folder:"
		_save_folder_row.add_child(where)
		_save_folder = OptionButton.new()
		_save_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_save_folder.item_selected.connect(func(_index: int) -> void: _check_save_name())
		_save_folder_row.add_child(_save_folder)
		_save_warning = _label(column, "", true)
		_save_warning.add_theme_color_override("font_color", Color("#ffb070"))
		_save_dialog.confirmed.connect(_save_confirmed)
		_save_dialog.register_text_enter(_save_name)
		add_child(_save_dialog)
	_save_dialog.title = "Save as %s" % Parts.MINE_KINDS[kind]
	_save_folder_row.visible = kind == "panel"
	_save_folder.clear()
	_save_folder.add_item("No folder (My panels)")
	_save_folder.set_item_metadata(0, "")
	var folders: Array = MadeLists.records(Lists.FOLDERS).keys()
	for folder in Parts.mine_folders("panel"):
		if not folder in folders:
			folders.append(folder)
	for folder: String in folders:
		_save_folder.add_item(MadeLists.title(Lists.FOLDERS, folder) if MadeLists.has(Lists.FOLDERS, folder) else folder)
		_save_folder.set_item_metadata(_save_folder.item_count - 1, folder)
		if folder == _open_folder() and template != "":
			_save_folder.select(_save_folder.item_count - 1)
	_save_name.text = str(node.name)
	_check_save_name()
	_save_dialog.popup_centered()
	_save_name.grab_focus()
	_save_name.select_all()


func _check_save_name() -> void:
	var clean := _save_name.text.strip_edges().validate_filename()
	var file := Parts.MINE + _save_kind + "/" + (_chosen_folder() + "/" if _chosen_folder() else "") + clean + ".tscn"
	_save_warning.text = "There is already a %s with this name; saving replaces it." % Parts.MINE_KINDS[_save_kind].to_lower() if clean and FileAccess.file_exists(file) else ""
	_save_dialog.get_ok_button().disabled = clean.is_empty()


func _chosen_folder() -> String:
	if _save_kind != "panel" or _save_folder == null or _save_folder.selected < 0:
		return ""
	return str(_save_folder.get_item_metadata(_save_folder.selected))


func _save_confirmed() -> void:
	if is_instance_valid(_save_node):
		save_mine(_save_node, _save_kind, _save_name.text, _chosen_folder())


## Saves the node as your own part and shows it in the tab. Returns the file.
func save_mine(node: Node, kind: String, title: String, folder := "") -> String:
	var file := Parts.save_mine(node, kind, title, folder)
	if file.is_empty():
		note.emit("Could not save.")
		return ""
	_drawn.erase(file)
	var filesystem := EditorInterface.get_resource_filesystem()
	if filesystem.is_scanning():
		await filesystem.filesystem_changed
	filesystem.update_file(file)
	filesystem.scan()
	note.emit("Saved: %s → %s tab" % [Parts.title_of(file), Parts.MINE_KINDS[kind]])
	show_tab("panels" if kind == "panel" else "parts", kind == "part")
	refresh_mine()
	if kind == "panel":
		choose_template(folder if folder else "/")
	draw_previews()
	return file


# --- Theme tab ----------------------------------------------------------------


func _build_theme(page: Control) -> void:
	_theme_page = VBoxContainer.new()
	page.add_child(_theme_page)
	_fill_theme()


func _fill_theme() -> void:
	var page := _theme_page
	if page == null:
		return
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	var flow := HFlowContainer.new()
	page.add_child(flow)
	for key: String in MadeLists.records(ThemeLists.THEMES):
		_theme_button(flow, key)
	var tools := HFlowContainer.new()
	page.add_child(tools)
	_button(tools, "Apply to this scene", apply_theme, "Puts the theme on the interface of the open scene")
	_button(tools, "Keep as a theme", keep_theme, "The colors, numbers, letters and frames set below become a theme with a name")
	var back := _button(tools, "Undo", undo_look, "The theme as it was before the last change")
	back.icon = _editor_icon("UndoRedo")
	back.disabled = _look_history.is_empty()
	_samples = VBoxContainer.new()
	page.add_child(_samples)
	_fill_samples()
	# From a few colors
	_head(page, "New theme from two colors")
	var line := HFlowContainer.new()
	page.add_child(line)
	var pair := []
	for info: Array in [["back", "Color behind everything"], ["accent", "Color that stands out"]]:
		var pick := ColorPickerButton.new()
		pick.color = Color(Looks.value(look, info[0]), 1.0)
		pick.edit_alpha = false
		pick.custom_minimum_size = Vector2(56, 28) * unit
		pick.tooltip_text = info[1]
		line.add_child(pick)
		pair.append(pick)
	_button(line, "Make", func() -> void: make_theme(pair[0].color, pair[1].color), "The other colors are made to go with these two, so that every text can be read")
	_button(line, "Surprise me", func() -> void:
		var random := ThemeMaker.random_pair((pair[0].color as Color).get_luminance() < 0.4)
		make_theme(random[0], random[1]), "Two random colors that go together; dark or light like the first color")
	_button(line, "From a picture...", _ask_theme_picture, "Takes the colors out of a picture, for example a screenshot of a game you like")
	var hard := ThemeMaker.problems(look)
	if hard:
		var names := PackedStringArray()
		for problem: Array in hard:
			names.append(problem[0].to_lower())
		var warn := _label(page, "Hard to read: %s." % ", ".join(names))
		warn.add_theme_color_override("font_color", Color("#ffb070"))
		_button(page, "Make them readable", func() -> void:
			remember_look()
			look = ThemeMaker.readable(look)
			_save_theme()
			_fill_theme(), "Makes these texts lighter or darker until they can be read")
	page.add_child(HSeparator.new())
	# Colors and numbers
	var grid := GridContainer.new()
	grid.columns = 2
	page.add_child(grid)
	for key: String in MadeLists.records(ThemeLists.COLORS):
		_grid_label(grid, MadeLists.title(ThemeLists.COLORS, key))
		var pick := ColorPickerButton.new()
		pick.color = Looks.value(look, key)
		pick.custom_minimum_size = Vector2(70, 24) * unit
		pick.pressed.connect(remember_look)
		pick.color_changed.connect(func(color: Color) -> void: set_look(key, color))
		pick.popup_closed.connect(func() -> void: _fill_theme.call_deferred())
		grid.add_child(pick)
	for key: String in MadeLists.records(ThemeLists.NUMBERS):
		if MadeLists.value(ThemeLists.NUMBERS, key, "hidden"):
			continue
		_grid_label(grid, MadeLists.title(ThemeLists.NUMBERS, key))
		var spin := SpinBox.new()
		spin.min_value = MadeLists.value(ThemeLists.NUMBERS, key, "low")
		spin.max_value = MadeLists.value(ThemeLists.NUMBERS, key, "high")
		spin.value = Looks.value(look, key)
		spin.value_changed.connect(func(number: float) -> void:
			remember_look(key)
			set_look(key, number)
			if key == "pixel":
				for top in ui_tops():
					_pixel_filter(top))
		grid.add_child(spin)
	_grid_label(grid, "Letters")
	var letters := OptionButton.new()
	letters.clip_text = true
	letters.fit_to_longest_item = false
	var kinds: Array = MadeLists.records(ThemeLists.LETTERS).keys()
	for key: String in kinds:
		letters.add_item(MadeLists.title(ThemeLists.LETTERS, key))
	letters.select(kinds.find(Looks.value(look, "letters")))
	letters.item_selected.connect(func(at: int) -> void:
		remember_look()
		set_look("letters", kinds[at]))
	grid.add_child(letters)
	var font_line := HBoxContainer.new()
	page.add_child(font_line)
	var font_file: String = Looks.value(look, "font")
	var font_button := _button(font_line, font_file.get_file() if font_file else "Choose font...", _ask_font, "Your own .ttf / .otf font. With a pixel font everything becomes truly pixelated.")
	font_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	font_button.clip_text = true
	if font_file:
		_button(font_line, "Remove", func() -> void:
			remember_look()
			set_look("font", "")
			_fill_theme())
	if look.get("skins", {}):
		page.add_child(HSeparator.new())
		_label(page, "Picture frames")
		for part: String in look["skins"]:
			var row := HBoxContainer.new()
			page.add_child(row)
			_grid_label(row, MadeLists.title(ThemeLists.FRAMES, part))
			_button(row, "Draw", open_drawing.bind(look["skins"][part]["file"], true, look["skins"][part]["cut"]))
			_button(row, "Remove", func() -> void:
				remember_look()
				look["skins"].erase(part)
				_save_theme()
				_fill_theme())
	page.add_child(HSeparator.new())
	_head(page, "Styles")
	_label(page, "How texts, boxes, buttons and bars look with these colors, and your own styles: a red button, a mana bar...", true)
	var styles := HFlowContainer.new()
	page.add_child(styles)
	for list: Dictionary in [ThemeLists.TEXTS, ThemeLists.BOXES, ThemeLists.BUTTONS, ThemeLists.BARS, ThemeLists.COLORS, ThemeLists.LETTERS, ThemeLists.EXTRAS]:
		_button(styles, list["title"] + "...", func() -> void: open_definitions(list["file"]), list["about"])


func _grid_label(parent: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.clip_text = true
	label.custom_minimum_size.x = 90 * unit
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.tooltip_text = text
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(label)


func _theme_button(parent: Control, key: String) -> void:
	var ready := Looks.ready_look(key)
	var button := _button(parent, MadeLists.title(ThemeLists.THEMES, key), choose_preset.bind(key), "Right click: rename, change, delete")
	for state: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Looks.value(ready, "back").lightened(0.1 if state == "hover" else 0.0)
		style.border_color = Looks.value(ready, "edge")
		style.set_border_width_all(2)
		style.set_corner_radius_all(0 if Looks.value(ready, "pixel") > 0 else 4)
		style.set_content_margin_all(6 * unit)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Looks.value(ready, "text"))
	button.add_theme_color_override("font_hover_color", Looks.value(ready, "accent"))
	button.gui_input.connect(func(event: InputEvent) -> void:
		if not _is_right_click(event):
			return
		var items := [
			["Name, colors, numbers...", "Edit", func() -> void: open_definitions("kit_themes", key)],
			["Becomes what is set now", "Save", func() -> void: change_list(func() -> void: Change.put(ThemeLists.THEMES, look.merged({"name": MadeLists.title(ThemeLists.THEMES, key)}, true), key))],
		]
		if MadeLists.records(ThemeLists.THEMES).size() > 1:
			items.append_array([[], ["Delete", "Remove", func() -> void:
				change_list(func() -> void: Change.erase(ThemeLists.THEMES, key))
				note.emit("Theme deleted. Undo in Definitions brings it back.")]])
		_menu(button, items))


## A small window with the current theme: every style once.
func _fill_samples() -> void:
	if not is_instance_valid(_samples):
		return
	for child in _samples.get_children():
		_samples.remove_child(child)
		child.queue_free()
	var theme := Theme.new()
	Looks.fill(theme, look)
	var frame := PanelContainer.new()
	frame.theme = theme
	frame.theme_type_variation = "WindowPanel"
	frame.clip_contents = true
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if Looks.dot(look) > 0 else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_samples.add_child(frame)
	var column := VBoxContainer.new()
	frame.add_child(column)
	var bar := PanelContainer.new()
	bar.theme_type_variation = "TitleBar"
	column.add_child(bar)
	bar.add_child(Parts._label("Title", "Title"))
	var texts := HFlowContainer.new()
	column.add_child(texts)
	texts.add_child(Parts._label("Text"))
	for key: String in MadeLists.records(ThemeLists.TEXTS):
		if key not in ["Title", "TagText"]:
			texts.add_child(Parts._label(MadeLists.title(ThemeLists.TEXTS, key), ThemeLists.type_of(key)))
	var buttons := HFlowContainer.new()
	column.add_child(buttons)
	for key: String in MadeLists.records(ThemeLists.BUTTONS):
		buttons.add_child(Parts._button(MadeLists.title(ThemeLists.BUTTONS, key), "" if key == "Button" else ThemeLists.type_of(key)))
	for key: String in MadeLists.records(ThemeLists.BARS):
		if key == "ProgressBar":
			continue
		var shown := ProgressBar.new()
		shown.theme_type_variation = ThemeLists.type_of(key)
		shown.show_percentage = false
		shown.value = 65
		shown.custom_minimum_size.y = 10 * unit
		shown.tooltip_text = MadeLists.title(ThemeLists.BARS, key)
		column.add_child(shown)


## The look is kept for Undo. Quick changes of the same setting (what) are one step.
func remember_look(what := "") -> void:
	var now := Time.get_ticks_msec()
	if what and _look_history and _look_history[-1]["what"] == what and now - _look_history[-1]["at"] < 600:
		_look_history[-1]["at"] = now
		return
	_look_history.append({"at": now, "what": what, "look": look.duplicate(true)})
	if _look_history.size() > 40:
		_look_history.pop_front()


func undo_look() -> void:
	# Steps that changed nothing are passed over.
	while _look_history:
		var before: Dictionary = _look_history.pop_back()["look"]
		if before != look:
			look = before
			_save_theme()
			break
	_fill_theme()


## key: of the list "Themes".
func choose_preset(key: String) -> void:
	remember_look()
	look = Looks.ready_look(key)
	_save_theme()
	apply_theme()
	_fill_theme()
	note.emit("Theme: " + MadeLists.title(ThemeLists.THEMES, key))


## All colors from two; sizes and letters stay.
func make_theme(back: Color, accent: Color) -> void:
	remember_look()
	look = ThemeMaker.from_colors(back, accent, look)
	_save_theme()
	_fill_theme()
	note.emit("New colors. \"Keep as a theme\" gives them a name, Undo brings the old ones back.")


## What is set now becomes a ready-made theme; its name can be typed in the window that opens. Returns its key.
func keep_theme() -> String:
	var record := look.merged({"name": "My theme"}, true)
	var key := Change.free_key(ThemeLists.THEMES, "My theme")
	if key != "my_theme":
		record["name"] = key.capitalize()
	change_list(func() -> void: Change.put(ThemeLists.THEMES, record, key))
	open_definitions("kit_themes", key)
	return key


func _ask_theme_picture() -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = true
	dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Picture"])
	dialog.title = "Choose a picture"
	add_child(dialog)
	dialog.file_selected.connect(theme_from_picture)
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free.call_deferred())
	dialog.popup_centered(Vector2i(Vector2(800, 520) * unit))


func theme_from_picture(file: String) -> void:
	var picture := Image.load_from_file(file)
	if picture == null or picture.is_empty():
		note.emit("This picture could not be read.")
		return
	var pair := ThemeMaker.from_picture(picture, (Looks.value(look, "back") as Color).get_luminance() < 0.4)
	make_theme(pair[0], pair[1])


func set_look(key: String, value: Variant) -> void:
	look[key] = value
	_save_timer.start()


func _save_theme() -> void:
	Looks.save(look)
	_theme_turn += 1
	_previews_done = false
	_fill_samples()
	if _tabs and shown_in(_tabs.current_tab) in ["parts", "panels"]:
		draw_previews()
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(Looks.FILE)


## Puts the theme on the top of the interface in the scene.
func apply_theme() -> void:
	var tops := ui_tops()
	if tops.is_empty():
		return
	var theme := _theme()
	var undo := _undo()
	undo.create_action("UI Kit: set theme", UndoRedo.MERGE_DISABLE, _root())
	for top in tops:
		undo.add_do_property(top, "theme", theme)
		undo.add_undo_property(top, "theme", top.theme)
		undo.add_do_property(top, "texture_filter", CanvasItem.TEXTURE_FILTER_NEAREST if Looks.dot(look) > 0 else CanvasItem.TEXTURE_FILTER_PARENT_NODE)
		undo.add_undo_property(top, "texture_filter", top.texture_filter)
	undo.commit_action()


func _ask_font() -> void:
	var dialog := EditorFileDialog.new()
	dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	dialog.access = EditorFileDialog.ACCESS_RESOURCES
	dialog.filters = PackedStringArray(["*.ttf, *.otf, *.woff, *.woff2, *.fnt ; Font"])
	dialog.title = "Choose a font (copy the file into the project first)"
	EditorInterface.get_base_control().add_child(dialog)
	dialog.file_selected.connect(func(path: String) -> void:
		set_look("font", path)
		_save_theme()
		_fill_theme()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_file_dialog()


# --- Icons tab ----------------------------------------------------------------


func _build_icons(page: Control) -> void:
	var line := HBoxContainer.new()
	page.add_child(line)
	var search := LineEdit.new()
	search.placeholder_text = "Search"
	search.text = _icon_search
	search.clear_button_enabled = true
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(text: String) -> void:
		_icon_search = text
		fill_icons())
	line.add_child(search)
	var folders := _button(line, "Folders...", func() -> void: open_definitions("kit_icon_folders"), "Which folders are shown here. Copy an icon pack into the project and add its folder.")
	folders.icon = _editor_icon("Folder")
	_icon_grid = VBoxContainer.new()
	page.add_child(_icon_grid)
	fill_icons()


## Pictures of one of the icon folders.
func icons_in(folder: String) -> Array:
	return _pictures_in(MadeLists.value(Lists.ICON_FOLDERS, folder, "folder"), MadeLists.value(Lists.ICON_FOLDERS, folder, "deep"))


static func _pictures_in(place: String, deep: bool) -> Array:
	var files := []
	if place.is_empty() or not DirAccess.dir_exists_absolute(place):
		return files
	for file in DirAccess.get_files_at(place):
		if file.get_extension().to_lower() in ["png", "svg", "webp", "jpg"]:
			files.append(place.path_join(file))
	if deep:
		for inside in DirAccess.get_directories_at(place):
			files.append_array(_pictures_in(place.path_join(inside), true))
	return files


## Files of all icon folders.
func icon_files() -> Array:
	var files := []
	for folder: String in MadeLists.records(Lists.ICON_FOLDERS):
		files.append_array(icons_in(folder))
	return files


func fill_icons() -> void:
	if _icon_grid == null:
		return
	for child in _icon_grid.get_children():
		_icon_grid.remove_child(child)
		child.queue_free()
	for folder: String in MadeLists.records(Lists.ICON_FOLDERS):
		var all := icons_in(folder)
		var found := all.filter(func(file: String) -> bool: return _icon_search.is_empty() or file.get_file().get_basename().containsn(_icon_search))
		var head := _head(_icon_grid, "%s  (%d)" % [MadeLists.title(Lists.ICON_FOLDERS, folder), found.size()])
		head.mouse_filter = Control.MOUSE_FILTER_STOP
		head.tooltip_text = "%s\nRight click: change this folder" % MadeLists.value(Lists.ICON_FOLDERS, folder, "folder")
		head.gui_input.connect(func(event: InputEvent) -> void:
			if _is_right_click(event):
				open_definitions("kit_icon_folders", folder))
		var flow := HFlowContainer.new()
		_icon_grid.add_child(flow)
		var side: float = MadeLists.value(Lists.ICON_FOLDERS, folder, "side") * unit
		for file: String in found.slice(0, MOST_ICONS):
			var picture := load(file) as Texture2D if ResourceLoader.exists(file) else null
			if picture == null:
				continue
			var tile := Tile.new()
			tile.icon = picture
			tile.expand_icon = true
			tile.files = PackedStringArray([file])
			tile.tooltip_text = file.get_file().get_basename()
			tile.custom_minimum_size = Vector2.ONE * side
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if file.get_extension() == "png" and MadeLists.value(Lists.ICON_FOLDERS, folder, "pixel") else CanvasItem.TEXTURE_FILTER_PARENT_NODE
			tile.pressed.connect(put_icon.bind(file))
			tile.gui_input.connect(func(event: InputEvent) -> void:
				if _is_right_click(event):
					_icon_menu(file, tile))
			flow.add_child(tile)
		if found.size() > MOST_ICONS:
			_label(_icon_grid, "%d more: search for them by name." % (found.size() - MOST_ICONS), true)


func _icon_menu(file: String, tile: Control) -> void:
	var items := []
	if IconShapes.read(file):
		items.append(["Change in the Icon Maker", "Edit", func() -> void: open_icon_maker(file)])
	elif file.get_extension() == "png":
		items.append(["Draw on it", "Edit", func() -> void: open_drawing(file, false, [])])
	if file.get_extension() == "svg":
		items.append(["Paint it in the Icon Maker", "ColorPick", func() -> void:
			open_icon_maker().add_shapes(PackedStringArray([file]))])
	items.append(["Copy its path", "ActionCopy", func() -> void: DisplayServer.clipboard_set(file)])
	items.append(["Show the file", "Filesystem", func() -> void: EditorInterface.get_file_system_dock().navigate_to_path(file)])
	_menu(tile, items)


## Puts the icon on the selected button or picture; adds a picture if nothing suitable is selected.
func put_icon(file: String) -> void:
	var picture := load(file) as Texture2D
	var node := picked()
	if node is Button or node is TextureRect:
		var key := "icon" if node is Button else "texture"
		var undo := _undo()
		undo.create_action("UI Kit: set icon", UndoRedo.MERGE_DISABLE, _root())
		undo.add_do_property(node, key, picture)
		undo.add_undo_property(node, key, node.get(key))
		if node is Button:
			undo.add_do_property(node, "expand_icon", true)
			undo.add_undo_property(node, "expand_icon", node.expand_icon)
		undo.commit_action()
		note.emit("Icon of %s: %s" % [node.name, file.get_file()])
	else:
		add_part("picture", picture)


# --- Draw tab -----------------------------------------------------------------


func _build_drawings(page: Control) -> void:
	_label(page, "Icon Maker: pick a ready-made shape and color it. One click makes the whole set: iron, copper, steel...", true)
	_button(page, "+ Make icons", open_icon_maker.bind("")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(HSeparator.new())
	_label(page, "Or draw your own icon or frame pixel by pixel. A large drawing window opens.", true)
	var line := HBoxContainer.new()
	page.add_child(line)
	_button(line, "+ Draw an icon", open_drawing.bind("", false, [])).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(line, "+ Draw a frame", open_drawing.bind("", true, [])).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(page, "Your drawings (click to edit):", true)
	_drawings = VBoxContainer.new()
	page.add_child(_drawings)
	fill_drawings()


func fill_drawings() -> void:
	if _drawings == null:
		return
	for child in _drawings.get_children():
		child.queue_free()
	if not DirAccess.dir_exists_absolute(PICTURES):
		return
	for file in DirAccess.get_files_at(PICTURES):
		if IconShapes.read(PICTURES + file):
			var made := _tile(_drawings, file.get_basename(), "Edit in the Icon Maker", IconShapes.picture(IconShapes.read(PICTURES + file), 64), PackedStringArray(), open_icon_maker.bind(PICTURES + file))
			made.expand_icon = true
			made.custom_minimum_size.y = 36 * unit
			made.add_theme_constant_override("icon_max_width", roundi(32 * unit))
		elif file.get_extension() == "png":
			var picture := ImageTexture.create_from_image(Looks.picture(PICTURES + file)) if Looks.picture(PICTURES + file) else null
			var tile := _tile(_drawings, file.get_basename(), "Edit", picture, PackedStringArray(), open_drawing.bind(PICTURES + file, false, []))
			tile.expand_icon = true
			tile.custom_minimum_size.y = 36 * unit
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tile.add_theme_constant_override("icon_max_width", roundi(32 * unit))


func open_drawing(file: String, as_frame: bool, cut: Array) -> Draw:
	if _draw == null or not is_instance_valid(_draw):
		_draw = Draw.new(self)
		(EditorInterface.get_base_control() if Engine.is_editor_hint() else get_tree().root).add_child(_draw)
	_draw.open(file, as_frame, cut)
	return _draw


## Icon Maker window. wants: the item, machine... that will get the icon.
func open_icon_maker(file := "", wants: Resource = null, done := Callable()) -> Icons:
	if _icon_maker == null or not is_instance_valid(_icon_maker):
		_icon_maker = Icons.new()
		(EditorInterface.get_base_control() if Engine.is_editor_hint() else get_tree().root).add_child(_icon_maker)
		_icon_maker.lists_changed.connect(_on_lists_changed)
		_icon_maker.saved.connect(func(_file: String) -> void:
			fill_icons()
			fill_drawings())
	_icon_maker.open(file, wants, done)
	return _icon_maker


## The drawing was saved: lets Godot know about the file and refreshes the lists.
func picture_saved(file: String) -> Texture2D:
	if Engine.is_editor_hint():
		var files := EditorInterface.get_resource_filesystem()
		if ResourceLoader.exists(file):
			files.reimport_files(PackedStringArray([file]))
		else:
			# New file: imported after Godot scans it.
			files.scan()
			for i in 600:
				await get_tree().process_frame
				if ResourceLoader.exists(file) and not files.is_scanning():
					break
	fill_icons()
	fill_drawings()
	var picture := ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE) as Texture2D if ResourceLoader.exists(file) else null
	return picture


## Puts the drawn frame on the selected panel or button.
func put_frame(node: Control, file: String, cut: Array) -> void:
	var dressed := look.duplicate(true)
	dressed["skins"] = {"panel": {"file": file, "cut": cut}}
	var undo := _undo()
	undo.create_action("UI Kit: set frame", UndoRedo.MERGE_DISABLE, _root())
	var states := ["normal", "hover", "pressed", "disabled"] if node is Button else ["panel"]
	for state: String in states:
		var tint: Color = {"hover": Color(1.18, 1.18, 1.18), "pressed": Color(0.78, 0.78, 0.78), "disabled": Color(0.7, 0.7, 0.7, 0.5)}.get(state, Color.WHITE)
		var style := Looks.skin_box(dressed, "panel", tint, 8.0)
		undo.add_do_method(node, "add_theme_stylebox_override", state, style)
		if node.has_theme_stylebox_override(state):
			undo.add_undo_method(node, "add_theme_stylebox_override", state, node.get_theme_stylebox(state))
		else:
			undo.add_undo_method(node, "remove_theme_stylebox_override", state)
	undo.add_do_property(node, "texture_filter", CanvasItem.TEXTURE_FILTER_NEAREST)
	undo.add_undo_property(node, "texture_filter", node.texture_filter)
	undo.commit_action()
	note.emit("Frame of %s: %s" % [node.name, file.get_file()])


## The drawn frame becomes part of the theme (all panels or all buttons).
func put_theme_frame(part: String, file: String, cut: Array) -> void:
	look.get_or_add("skins", {})[part] = {"file": file, "cut": cut}
	_save_theme()
	apply_theme()
	_fill_theme()
	note.emit("The %s frame of the theme changed" % MadeLists.title(ThemeLists.FRAMES, part))
