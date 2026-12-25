@tool
extends EditorPlugin
## Dungeon Editor: the "Dungeon" screen at the top, next to 2D and Script. Two tabs: Rooms and Dungeons.

const RoomScreen = preload("room_screen.gd")
const DungeonScreen = preload("dungeon_screen.gd")

var _screen: TabContainer


func _enter_tree() -> void:
	_screen = TabContainer.new()
	_screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_screen.hide()
	var rooms := RoomScreen.new()
	rooms.name = "Rooms"
	_screen.add_child(rooms)
	var dungeons := DungeonScreen.new()
	dungeons.name = "Dungeons"
	_screen.add_child(dungeons)
	# From the map to the room under the mouse.
	dungeons.room_wanted.connect(func(key: String) -> void:
		_screen.current_tab = 0
		rooms.select(key))
	EditorInterface.get_editor_main_screen().add_child(_screen)
	_screen.tab_changed.connect(func(_tab: int) -> void: _refresh())


func _exit_tree() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()


func _has_main_screen() -> bool:
	return true


func _get_plugin_name() -> String:
	return "Dungeon"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("TileMap", "EditorIcons")


func _make_visible(visible: bool) -> void:
	if is_instance_valid(_screen):
		_screen.visible = visible
		_refresh()


func _refresh() -> void:
	if _screen.visible:
		_screen.get_current_tab_control().refresh()
