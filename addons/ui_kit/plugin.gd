@tool
extends EditorPlugin

const Dock = preload("kit_dock.gd")
const Parts = preload("kit_parts.gd")

var dock: Dock


func _enter_tree() -> void:
	dock = Dock.new(self)
	add_control_to_dock(DOCK_SLOT_LEFT_UL, dock)
	get_tree().node_added.connect(_on_node_added)
	# The Values tab refreshes when the values file or its scene is saved.
	scene_saved.connect(func(file: String) -> void:
		if file == Store.SCENE:
			dock.fill_values.call_deferred())
	resource_saved.connect(func(file: Resource) -> void:
		if file.resource_path == Store.SCRIPT:
			dock.fill_values.call_deferred())


const Store = preload("scripts/store.gd")


## When the plugin is turned on, the game's values are added to the project as "Game" (Project Settings > Globals).
func _enable_plugin() -> void:
	add_store()


func _disable_plugin() -> void:
	if has_store():
		remove_autoload_singleton("Game")


func has_store() -> bool:
	var file := str(ProjectSettings.get_setting("autoload/Game", "")).trim_prefix("*")
	if file.begins_with("uid://"):
		file = ResourceUID.uid_to_path(file)
	return file == Store.SCENE


func add_store() -> bool:
	Dock.make_values_file()
	if has_store():
		return true
	if ProjectSettings.has_setting("autoload/Game"):
		remove_autoload_singleton("Game")
	add_autoload_singleton("Game", Store.SCENE)
	return true


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if is_instance_valid(dock):
		remove_control_from_docks(dock)
		dock.queue_free()


## A part dragged from the panel to the scene arrives in Godot as a linked child scene.
## We turn it into ordinary nodes: its contents can be edited and the scene still works if the plugin is deleted.
func _on_node_added(node: Node) -> void:
	if _ours(node.scene_file_path):
		_make_local.call_deferred(node)


func _ours(file: String) -> bool:
	return file.begins_with(Parts.FOLDER) or file.begins_with(Parts.MINE)


func _make_local(node: Node) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if not is_instance_valid(node) or root == null or not root.is_ancestor_of(node) or not _ours(node.scene_file_path):
		return
	node.scene_file_path = ""
	for child in Parts.descendants(node):
		child.owner = root
	if node is Control:
		var top: Control = node
		var parent := node.get_parent()
		while parent is Control:
			top = parent
			parent = parent.get_parent()
		var has_theme := false
		var walk: Node = node
		while walk is Control:
			if walk.theme:
				has_theme = true
			walk = walk.get_parent()
		if not has_theme:
			top.theme = dock._theme()
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(node)
	# Redraw the scene tree.
	EditorInterface.edit_node(node)
