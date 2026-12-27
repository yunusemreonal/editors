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
const PICTURES := "res://ui/pictures/"
const NEW_SCENE := "res://ui/ui.tscn"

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
var _icon_grid: HFlowContainer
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
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.clip_tabs = false
	add_child(_tabs)
	_build_parts()
	_build_middle()
	_build_ready()
	_build_values()
	_build_theme()
	_build_icons()
	_build_drawings()
	_tabs.tab_changed.connect(func(tab: int) -> void:
		if _tabs.get_tab_title(tab) in ["Part", "Panel"]:
			refresh_mine()
			draw_previews()
		elif _tabs.get_tab_title(tab) == "Values":
			fill_values())
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_theme_color_override("font_color", Color("#9fc6ff"))
	add_child(_note)
	note.connect(func(text: String) -> void: _note.text = text)
	if Engine.is_editor_hint():
		EditorInterface.get_selection().selection_changed.connect(show_picked)
	show_picked()
	choose_template(str(EditorInterface.get_editor_settings().get_project_metadata("ui_kit", "template", "")) if Engine.is_editor_hint() else "")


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


func _button(parent: Control, text: String, action: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_tabs.add_child(scroll)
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
		_button(_picked, "+ New interface scene", new_scene)
		_picked.add_child(HSeparator.new())
		return
	var node := picked()
	if node == null:
		_label(_picked, "Click a part below or drag it to the scene. Select a part in the scene to write code for it here.", true)
		_sizes_button()
		_picked.add_child(HSeparator.new())
		return
	var title := Label.new()
	title.text = "Selected: %s" % node.name
	title.tooltip_text = node.get_class()
	title.add_theme_font_size_override("font_size", roundi(16 * unit))
	title.clip_text = true
	_picked.add_child(title)
	var info := Code.signal_of(node)
	if info:
		var write := _button(_picked, "Write code: %s" % info[2], write_code.bind(node), "Adds the function %s() to the scene's script, connects it and opens the script." % Code.method_of(node, info[0]))
		write.icon = _editor_icon("Script")
		write.custom_minimum_size.y = 34 * unit
		write.add_theme_color_override("font_color", Color("#ffd27a"))
	if node is BaseButton:
		_press_row(node)
	if node is Button or node is TextureRect:
		_label(_picked, "Click an icon in the Icons tab to put it on this.", true)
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
	_sizes_button()
	_picked.add_child(HSeparator.new())


## Writes code for the selected button and opens the script.
func write_code(node: Node) -> Dictionary:
	var root := _root()
	var had_script := root.get_script() != null
	var result := Code.write(root, node)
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


## Opens a new interface scene if the scene has none.
func new_scene() -> String:
	var path := NEW_SCENE
	var number := 2
	while FileAccess.file_exists(path):
		path = "res://ui/ui_%d.tscn" % number
		number += 1
	var root := Control.new()
	root.name = "UI"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	_pixel_filter(root)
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
		new_scene()
		root = _root()
		if root == null:
			return null
	var source := load(Parts.file_of(key)) as PackedScene
	if source == null:
		note.emit("Part file not found: " + Parts.file_of(key))
		return null
	var node := source.instantiate() as Control
	node.scene_file_path = ""
	if picture and node is TextureRect:
		node.texture = picture
	var title := Parts.title_of(key)
	var undo := _undo()
	undo.create_action("UI Kit: add %s" % title, UndoRedo.MERGE_DISABLE, root)
	var parent := _target(root, undo, Parts.is_panel(key))
	if not parent is Container and not Parts.is_panel(key):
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


# --- Parts tab ----------------------------------------------------------------


func _build_parts() -> void:
	var page := _page("Basics")
	var groups := {"Text and buttons": ["text", "title", "button", "icon_button", "picture"], "Settings": ["bar", "slider", "checkbox", "dropdown", "text_field"], "Boxes and layout": ["panel", "inner_panel", "column", "row", "grid", "tabs", "scroll_area", "spacer"]}
	for group: String in groups:
		var head := _label(page, group)
		head.add_theme_color_override("font_color", Color("#9fc6ff"))
		var grid := GridContainer.new()
		grid.columns = 2
		page.add_child(grid)
		for key: String in groups[group]:
			var info: Array = Parts.BASIC[key]
			_tile(grid, info[0], info[1], _editor_icon(info[2]), PackedStringArray([Parts.file_of(key)]), add_part.bind(key))
	page.add_child(HSeparator.new())
	_label(page, "How does it work?\n• Click a part: it goes inside the selected box.\n• Or drag it to the scene.\n• Boxes (panel, column...) arrange what is inside them.\n• Select a button and press Write code at the top.\n• Parts in the Part tab know their own job: their settings are in the Inspector (on the right).\n• Decorated ready-made ones are in the Part and Panel tabs.\n• Use the Theme tab for the look.", true)


# --- Panel tab ----------------------------------------------------------------


func _build_middle() -> void:
	var page := _page("Part")
	_label(page, "Decorated ready-made parts: the built-in panels are made of these. Click or drag; it goes inside the selected box. Then change its text and icon.", true)
	_mine_section(page, "part")
	var grid := GridContainer.new()
	grid.columns = 2
	page.add_child(grid)
	for key: String in Parts.MIDDLE:
		var info: Array = Parts.MIDDLE[key]
		var tile := _tile(grid, info[0], info[1], null, PackedStringArray([Parts.file_of(key)]), add_part.bind(key))
		tile.expand_icon = true
		tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.custom_minimum_size = Vector2(120, 96) * unit
		_previews[key] = tile


func _build_ready() -> void:
	var page := _page("Panel")
	# Folder list
	_folder_view = VBoxContainer.new()
	page.add_child(_folder_view)
	var head := _label(_folder_view, "Folders")
	head.add_theme_color_override("font_color", Color("#9fc6ff"))
	_label(_folder_view, "Open a folder for your type of game. You can save your own panels to a folder too.", true)
	_folder_grid = GridContainer.new()
	_folder_grid.columns = 2
	_folder_view.add_child(_folder_grid)
	var new_folder := _button(_folder_view, "New folder", ask_folder, "Creates an empty folder for your own panels.")
	new_folder.icon = _editor_icon("FolderCreate")
	# Inside the folder
	_inside_view = VBoxContainer.new()
	page.add_child(_inside_view)
	var top := HBoxContainer.new()
	_inside_view.add_child(top)
	var back := _button(top, "Folders", choose_template.bind(""), "Back to the folder list.")
	back.icon = _editor_icon("Back")
	_inside_title = Label.new()
	_inside_title.add_theme_color_override("font_color", Color("#ffd27a"))
	_inside_title.add_theme_font_size_override("font_size", int(18 * unit))
	_inside_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inside_title.clip_text = true
	top.add_child(_inside_title)
	_template_about = _label(_inside_view, "", true)
	_template_values = _button(_inside_view, "", add_template_values, "Adds the values of this folder to the Values tab (existing ones stay).")
	_template_values.icon = _editor_icon("Add")
	_inside_view.add_child(HSeparator.new())
	var box := VBoxContainer.new()
	_inside_view.add_child(box)
	_mine_boxes["panel"] = box
	for file in Parts.mine_all("panel"):
		_mine_seen[file] = FileAccess.get_modified_time(file)
	_ready_head = _label(_inside_view, "Built-in panels")
	_ready_head.add_theme_color_override("font_color", Color("#9fc6ff"))
	var ready := Parts.all_ready()
	for key: String in ready:
		var info: Array = ready[key]
		var tile := _tile(_inside_view, info[0], info[1], null, PackedStringArray([Parts.file_of(key)]), add_part.bind(key))
		_ready_tiles[key] = tile
		tile.expand_icon = true
		tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.custom_minimum_size.y = 120 * unit
		_previews[key] = tile
	fill_folders()


## Rebuilds the folder buttons.
func fill_folders() -> void:
	if _folder_grid == null:
		return
	for child in _folder_grid.get_children():
		_folder_grid.remove_child(child)
		child.queue_free()
	for key: String in Parts.TEMPLATES:
		var info: Dictionary = Parts.TEMPLATES[key]
		var count: int = info["panels"].size() + Parts.mine("panel", key).size()
		_folder_tile(key, info["name"], count, Parts.icon(info["icon"]), info["about"])
	for folder in Parts.mine_folders("panel"):
		if not Parts.TEMPLATES.has(folder):
			_folder_tile(folder, folder, Parts.mine("panel", folder).size(), _editor_icon("Folder"), "Your folder. Right click: show, delete.")
	if Parts.mine("panel").size():
		_folder_tile("/", "My panels", Parts.mine("panel").size(), _editor_icon("Folder"), "Panels you saved without a folder.")


func _folder_tile(key: String, title: String, count: int, picture: Texture2D, tip: String) -> void:
	var tile := Button.new()
	tile.name = "Folder_" + key.validate_node_name()
	tile.text = "%s\n%d panels" % [title, count]
	tile.tooltip_text = tip
	tile.icon = picture
	tile.expand_icon = true
	tile.add_theme_constant_override("icon_max_width", int(40 * unit))
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.custom_minimum_size = Vector2(0, 92) * unit
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.pressed.connect(choose_template.bind(key))
	if not Parts.TEMPLATES.has(key) and key != "/":
		tile.gui_input.connect(_folder_click.bind(key, tile))
	_folder_grid.add_child(tile)


func _folder_click(event: InputEvent, folder: String, tile: Control) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		return
	var menu := PopupMenu.new()
	menu.add_icon_item(_editor_icon("Filesystem"), "Show the folder", 0)
	menu.add_icon_item(_editor_icon("Remove"), "Delete the folder", 1)
	menu.id_pressed.connect(func(id: int) -> void:
		if id == 0:
			EditorInterface.get_file_system_dock().navigate_to_path(Parts.MINE + "panel/" + folder + "/")
		else:
			ask_delete(Parts.MINE + "panel/" + folder))
	menu.close_requested.connect(menu.queue_free)
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(tile.get_screen_position() + event.position), Vector2i.ZERO))
	tile.accept_event()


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


## Creates your own folder and goes into it.
func make_folder(title: String) -> String:
	var clean := title.strip_edges().validate_filename()
	if clean.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(Parts.MINE + "panel/" + clean)
	fill_folders()
	choose_template(clean)
	note.emit("Folder created: %s. Select a panel in the scene and press \"Save as Panel\"; it will come here." % clean)
	return clean


## Draws the thumbnails of the built-in panels with the current theme.
func draw_previews(keys: Array = []) -> void:
	if not is_inside_tree():
		return
	if keys.is_empty():
		if _previews_done:
			return
		_previews_done = true
		keys = _previews.keys()
	var screen_size := Vector2i(1152, 648)
	var port := SubViewport.new()
	port.size = screen_size
	port.transparent_bg = false
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(port)
	var back := ColorRect.new()
	back.color = Color("#3d4a3a")
	back.size = Vector2(screen_size)
	port.add_child(back)
	var holder := Control.new()
	holder.size = Vector2(screen_size)
	holder.theme = _theme()
	_pixel_filter(holder)
	port.add_child(holder)
	for key: String in keys:
		if not _previews.has(key) or not is_instance_valid(_previews[key]):
			continue
		var scene := ResourceLoader.load(Parts.file_of(key), "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
		if scene == null:
			continue
		var node := scene.instantiate()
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
			if _previews.has(key) and is_instance_valid(_previews[key]):
				_previews[key].icon = ImageTexture.create_from_image(image)
				_previews[key].add_theme_constant_override("icon_max_width", image.get_width())
				_previews[key].custom_minimum_size.y = (maxf(height, 60.0 if small else 0.0) + 34) * unit
		node.queue_free()
	port.queue_free()


# --- Templates ----------------------------------------------------------------


## Opens a folder in the Panel tab. "" goes back to the folder list.
func choose_template(key: String) -> void:
	if key != "" and key != "/" and not Parts.TEMPLATES.has(key) and not key in Parts.mine_folders("panel"):
		key = ""
	template = key
	if Engine.is_editor_hint():
		EditorInterface.get_editor_settings().set_project_metadata("ui_kit", "template", key)
	_folder_view.visible = key == ""
	_inside_view.visible = key != ""
	if key == "":
		fill_folders()
		return
	var built_in := Parts.TEMPLATES.has(key)
	var shown: Array = Parts.TEMPLATES[key]["panels"] if built_in else []
	for panel_key: String in _ready_tiles:
		_ready_tiles[panel_key].visible = panel_key in shown
	# Keep the order of the template.
	for index in shown.size():
		if _ready_tiles.has(shown[index]):
			_inside_view.move_child(_ready_tiles[shown[index]], _ready_head.get_index() + 1 + index)
	_ready_head.visible = built_in
	fill_mine("panel")
	if not built_in:
		_inside_title.text = "My panels" if key == "/" else key
		_template_about.text = "Panels you saved."
		_template_values.visible = false
		return
	var info: Dictionary = Parts.TEMPLATES[key]
	_inside_title.text = "%s · %d panels" % [info["name"], shown.size()]
	_template_about.text = info["about"]
	var values: Array = info["values"]
	_template_values.visible = not values.is_empty()
	var names := PackedStringArray()
	for row: Array in values:
		names.append(row[0].to_lower())
	_template_values.text = "Add its values: " + ", ".join(names)
	_template_values.tooltip_text = "%s will be added to the Values tab; existing ones are not touched." % ", ".join(names)


## Adds the values of the selected template to the Values tab; existing ones are not changed.
func add_template_values() -> void:
	if not Parts.TEMPLATES.has(template):
		return
	var have := {}
	for item: Dictionary in Store.list():
		have[item["name"]] = true
	var added := PackedStringArray()
	for row: Array in Parts.TEMPLATES[template]["values"]:
		if not have.has(Parts.key_of(row[0])):
			add_value(row[0], row[1])
			added.append(row[0])
	note.emit("Added to Values: " + ", ".join(added) if added else "The values of this template are already in Values.")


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


const PRESS_ACTIONS := {"toggle": "open / close", "open": "open", "close": "close", "show": "show", "hide": "hide"}


## Windows opened / closed when the button is pressed.
func _press_row(button: BaseButton) -> void:
	var root := _root()
	var head := _label(_picked, "On press:", false)
	head.add_theme_color_override("font_color", Color("#9fc6ff"))
	for link in button.get_signal_connection_list("pressed"):
		var target: Object = link.callable.get_object()
		var method: String = link.callable.get_method()
		if target is Control and PRESS_ACTIONS.has(method) and (target == root or root.is_ancestor_of(target)):
			var row := HBoxContainer.new()
			_picked.add_child(row)
			var text := _label(row, "• %s → %s" % [target.name, PRESS_ACTIONS[method]])
			text.autowrap_mode = TextServer.AUTOWRAP_OFF
			text.clip_text = true
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var cut := _button(row, "×", unlink_press.bind(button, target, method), "Remove this link")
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
		for method: String in (["toggle", "open", "close"] if target.has_method("toggle") else ["show", "hide"]):
			actions.add_item(PRESS_ACTIONS[method])
			actions.set_item_metadata(actions.item_count - 1, method)
	targets.item_selected.connect(fill_actions)
	fill_actions.call(0)
	var add := _button(row, "Bind", func() -> void:
		if targets.selected >= 0 and actions.selected >= 0:
			link_press(button, found[targets.selected], actions.get_item_metadata(actions.selected)), "Pressing the button opens or closes the window you chose. No code needed.")
	add.disabled = found.is_empty()
	if found.is_empty():
		targets.add_item("(no window in the scene)")


## Things the button can open and close: windows and boxes (except the button itself and what contains it).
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
		if node.has_method("toggle") or (node is PanelContainer and not node.get_parent() is Container):
			found.append(node)
	return found


func link_press(button: BaseButton, target: Control, method: String) -> void:
	var call := Callable(target, method)
	if button.is_connected("pressed", call):
		return
	var undo := _undo()
	undo.create_action("UI Kit: on press, %s: %s" % [target.name, PRESS_ACTIONS[method]], UndoRedo.MERGE_DISABLE, _root())
	undo.add_do_method(button, "connect", "pressed", call, CONNECT_PERSIST)
	undo.add_undo_method(button, "disconnect", "pressed", call)
	undo.add_do_method(self, "show_picked")
	undo.add_undo_method(self, "show_picked")
	undo.commit_action()
	EditorInterface.mark_scene_as_unsaved()
	note.emit("%s on press → %s: %s" % [button.name, target.name, PRESS_ACTIONS[method]])


func unlink_press(button: BaseButton, target: Control, method: String) -> void:
	var call := Callable(target, method)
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
	var button := _button(_picked, "Try screen sizes", show_sizes, "Shows your interface side by side on a wide screen, at 4:3 and on a vertical phone; tells you which parts overflow.")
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


func _build_values() -> void:
	var page := _page("Values")
	_label(page, "All values of the game are variables in one file: game/values.gd. This is a list of them; select a counter, bar or text in the scene and press Bind, and the screen updates by itself as the value changes.", true)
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
	if items.is_empty():
		_button(_values_box, "Add sample values (gold, population, soldiers, prestige)", func() -> void:
			for row: Array in [["Gold", 250], ["Population", 47000], ["Soldiers", 12000], ["Prestige", 35]]:
				add_value(row[0], row[1]))
	_values_box.add_child(HSeparator.new())
	_label(_values_box, "In code:\n• Game.gold += 50\n• if Game.gold >= 100:\n• Game.spend(\"gold\", 100)  → spends if there is enough\n• Game.notify(\"Title\", \"text\")\n• Game.save_game(1)  /  Game.load_game(1)\n\nWrite {gold} in a text and bind it to show the value. For lists: @export var bag: Array = []", true)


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
	var head := _label(page, "Ready-made parts" if kind == "part" else "Built-in panels")
	head.add_theme_color_override("font_color", Color("#9fc6ff"))


## Rebuilds the list of your own parts.
func fill_mine(kind: String) -> void:
	var box: VBoxContainer = _mine_boxes.get(kind)
	if box == null:
		return
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var folder := _open_folder() if kind == "panel" else ""
	var files := Parts.mine(kind, folder)
	var head := _label(box, "My parts" if kind == "part" else ("Your panels" if Parts.TEMPLATES.has(folder) else "Panels"))
	head.add_theme_color_override("font_color", Color("#ffd27a"))
	if files.is_empty():
		_label(box, "None yet. Select something in the scene and press \"Save as %s\" at the top; it will come here." % Parts.MINE_KINDS[kind], true)
	else:
		_label(box, "Right click: edit, delete.", true)
	var grid := GridContainer.new()
	grid.columns = 2 if kind == "part" else 1
	box.add_child(grid)
	for file in files:
		var tile := _tile(grid, Parts.title_of(file), "Saved by you: " + Parts.MINE_KINDS[kind].to_lower(), _previews[file].icon if _previews.has(file) and is_instance_valid(_previews[file]) and _mine_seen.get(file, -1) == FileAccess.get_modified_time(file) else null, PackedStringArray([file]), add_part.bind(file))
		tile.expand_icon = true
		tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.custom_minimum_size = (Vector2(120, 96) if kind == "part" else Vector2(0, 120)) * unit
		tile.gui_input.connect(_mine_click.bind(file, tile))
		_previews[file] = tile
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


func _mine_click(event: InputEvent, file: String, tile: Control) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		return
	var menu := PopupMenu.new()
	menu.add_icon_item(_editor_icon("Edit"), "Edit (open its scene)", 0)
	menu.add_icon_item(_editor_icon("Filesystem"), "Show the file", 1)
	menu.add_separator()
	menu.add_icon_item(_editor_icon("Remove"), "Delete", 2)
	menu.id_pressed.connect(_mine_menu.bind(file))
	menu.close_requested.connect(menu.queue_free)
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(tile.get_screen_position() + event.position), Vector2i.ZERO))
	tile.accept_event()


func _mine_menu(id: int, file: String) -> void:
	if id == 0:
		EditorInterface.open_scene_from_path(file)
		note.emit("Edit and save it (Ctrl+S); the thumbnail refreshes when you return to the tab.")
	elif id == 1:
		EditorInterface.get_file_system_dock().navigate_to_path(file)
	elif id == 2:
		ask_delete(file)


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
	EditorInterface.get_resource_filesystem().scan()
	note.emit("Deleted (in the recycle bin): " + file.get_file().get_basename())
	if template != "" and not DirAccess.dir_exists_absolute(Parts.MINE + "panel/" + _open_folder()):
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
	var folders: Array = Parts.TEMPLATES.keys()
	for folder in Parts.mine_folders("panel"):
		if not folder in folders:
			folders.append(folder)
	for folder: String in folders:
		_save_folder.add_item(Parts.TEMPLATES[folder]["name"] if Parts.TEMPLATES.has(folder) else folder)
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
	var filesystem := EditorInterface.get_resource_filesystem()
	if filesystem.is_scanning():
		await filesystem.filesystem_changed
	filesystem.update_file(file)
	filesystem.scan()
	note.emit("Saved: %s → %s tab" % [Parts.title_of(file), Parts.MINE_KINDS[kind]])
	_tabs.current_tab = _tabs.get_tab_idx_from_control(_tabs.get_node(Parts.MINE_KINDS[kind]))
	refresh_mine()
	if kind == "panel":
		choose_template(folder if folder else "/")
	draw_previews()
	return file


# --- Theme tab ----------------------------------------------------------------


func _build_theme() -> void:
	_theme_page = _page("Theme")
	_fill_theme()


func _fill_theme() -> void:
	var page := _theme_page
	for child in page.get_children():
		child.queue_free()
	_label(page, "The theme colors the whole interface at once. It is saved to res://ui/theme.tres; every scene that uses that file changes right away.", true)
	var flow := HFlowContainer.new()
	page.add_child(flow)
	for title: String in Looks.READY:
		var ready: Dictionary = Looks.READY[title]
		var button := _button(flow, title, choose_preset.bind(title))
		for state: String in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = ready["back"].lightened(0.1 if state == "hover" else 0.0)
			style.border_color = ready["edge"]
			style.set_border_width_all(2)
			style.set_corner_radius_all(0 if ready["pixel"] > 0 else 4)
			style.set_content_margin_all(6 * unit)
			button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color", ready["text"])
		button.add_theme_color_override("font_hover_color", ready["accent"])
	_button(page, "Apply to this scene", apply_theme, "Puts the theme on the interface of the open scene")
	page.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 2
	page.add_child(grid)
	for key: String in Looks.COLORS:
		var label := Label.new()
		label.text = Looks.COLORS[key]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(label)
		var pick := ColorPickerButton.new()
		pick.color = Looks.value(look, key)
		pick.custom_minimum_size = Vector2(70, 24) * unit
		pick.color_changed.connect(func(color: Color) -> void: set_look(key, color))
		grid.add_child(pick)
	for key: String in Looks.NUMBERS:
		var info: Array = Looks.NUMBERS[key]
		var label := Label.new()
		label.text = info[0]
		grid.add_child(label)
		var spin := SpinBox.new()
		spin.min_value = info[1]
		spin.max_value = info[2]
		spin.value = Looks.value(look, key)
		spin.value_changed.connect(func(number: float) -> void: set_look(key, number))
		grid.add_child(spin)
	var pixel_label := Label.new()
	pixel_label.text = "Pixel size (0 = off)"
	grid.add_child(pixel_label)
	var pixel := SpinBox.new()
	pixel.max_value = 6
	pixel.value = Looks.value(look, "pixel")
	pixel.value_changed.connect(func(number: float) -> void:
		set_look("pixel", number)
		for top in ui_tops():
			_pixel_filter(top))
	grid.add_child(pixel)
	var serif := CheckBox.new()
	serif.text = "Serif text"
	serif.button_pressed = Looks.value(look, "serif")
	serif.toggled.connect(func(on: bool) -> void: set_look("serif", on))
	page.add_child(serif)
	var font_line := HBoxContainer.new()
	page.add_child(font_line)
	var font_file: String = Looks.value(look, "font")
	var font_button := _button(font_line, font_file.get_file() if font_file else "Choose font...", _ask_font, "Your own .ttf / .otf font. With a pixel font everything becomes truly pixelated.")
	font_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	font_button.clip_text = true
	if font_file:
		_button(font_line, "Remove", func() -> void:
			set_look("font", "")
			_fill_theme())
	if look.get("skins", {}):
		page.add_child(HSeparator.new())
		_label(page, "Picture frames")
		for part: String in look["skins"]:
			var line := HBoxContainer.new()
			page.add_child(line)
			var label := Label.new()
			label.text = Looks.SKINS.get(part, part)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(label)
			_button(line, "Draw", open_drawing.bind(look["skins"][part]["file"], true, look["skins"][part]["cut"]))
			_button(line, "Remove", func() -> void:
				look["skins"].erase(part)
				_save_theme()
				_fill_theme())


func choose_preset(title: String) -> void:
	look = Looks.READY[title].duplicate(true)
	_save_theme()
	apply_theme()
	_fill_theme()
	note.emit("Theme: " + title)


func set_look(key: String, value: Variant) -> void:
	look[key] = value
	_save_timer.start()


func _save_theme() -> void:
	Looks.save(look)
	_previews_done = false
	if _tabs and _tabs.get_current_tab_control() and _tabs.get_current_tab_control().name in ["Part", "Panel"]:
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


func _build_icons() -> void:
	var page := _page("Icon")
	_label(page, "Click an icon: it goes on the selected button or picture. If nothing is selected it is added as a picture. You can also drag it to the Icon / Texture box in the Inspector.", true)
	_icon_grid = HFlowContainer.new()
	page.add_child(_icon_grid)
	fill_icons()


func icon_files() -> Array:
	var files := []
	if DirAccess.dir_exists_absolute(PICTURES):
		for file in DirAccess.get_files_at(PICTURES):
			if file.get_extension() in ["png", "svg", "webp", "jpg"]:
				files.append(PICTURES + file)
	for file in DirAccess.get_files_at("res://addons/ui_kit/icons"):
		if file.get_extension() == "svg":
			files.append("res://addons/ui_kit/icons/" + file)
	return files


func fill_icons() -> void:
	if _icon_grid == null:
		return
	for child in _icon_grid.get_children():
		child.queue_free()
	for file: String in icon_files():
		var picture := load(file) as Texture2D if ResourceLoader.exists(file) else null
		if picture == null:
			continue
		var tile := Tile.new()
		tile.icon = picture
		tile.expand_icon = true
		tile.files = PackedStringArray([file])
		tile.tooltip_text = file.get_file().get_basename()
		tile.custom_minimum_size = Vector2(40, 40) * unit
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if file.begins_with(PICTURES) and file.get_extension() == "png" else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		tile.pressed.connect(put_icon.bind(file))
		_icon_grid.add_child(tile)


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


func _build_drawings() -> void:
	var page := _page("Draw")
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
	note.emit("The %s frame of the theme changed" % Looks.SKINS[part])
