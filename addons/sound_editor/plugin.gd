@tool
extends EditorPlugin
## Sound Editor: the "Sounds" screen at the top, next to 2D and Script.
## Adds the "Sounds" autoload to the project; it plays the sounds in the game.

const Panel_ = preload("sound_panel.gd")
const PLAYER := "res://addons/sound_editor/sound_player.gd"

var _panel: Panel_


func _enter_tree() -> void:
	_panel = Panel_.new()
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.hide()
	EditorInterface.get_editor_main_screen().add_child(_panel)


func _exit_tree() -> void:
	if is_instance_valid(_panel):
		_panel.queue_free()


func _enable_plugin() -> void:
	if not ProjectSettings.has_setting("autoload/Sounds"):
		add_autoload_singleton("Sounds", PLAYER)


func _disable_plugin() -> void:
	remove_autoload_singleton("Sounds")


func _has_main_screen() -> bool:
	return true


func _get_plugin_name() -> String:
	return "Sounds"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("AudioStreamPlayer", "EditorIcons")


func _make_visible(visible: bool) -> void:
	if is_instance_valid(_panel):
		_panel.visible = visible
		if visible:
			_panel.refresh()
		else:
			_panel.stop()
