@tool
extends EditorPlugin
## Dungeon Editor: the "Dungeon" screen at the top, next to 2D and Script.

const Screen = preload("dungeon_editor_screen.gd")

var _screen: Screen


func _enter_tree() -> void:
	_screen = Screen.new()
	EditorInterface.get_editor_main_screen().add_child(_screen)


func _exit_tree() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	DungeonLists.let_go()


func _has_main_screen() -> bool:
	return true


func _get_plugin_name() -> String:
	return "Dungeon"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("TileMap", "EditorIcons")


func _make_visible(visible: bool) -> void:
	if is_instance_valid(_screen):
		_screen.visible = visible
		if visible:
			_screen.show_now()
