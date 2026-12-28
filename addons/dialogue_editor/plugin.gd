@tool
extends EditorPlugin
## Dialogue Editor: the "Talks" screen at the top, next to 2D and Script.

const Screen = preload("talks_screen.gd")

var _screen: Screen


func _enter_tree() -> void:
	_screen = Screen.new()
	_screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_screen.hide()
	EditorInterface.get_editor_main_screen().add_child(_screen)


func _exit_tree() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()


func _has_main_screen() -> bool:
	return true


func _get_plugin_name() -> String:
	return "Talks"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("RichTextEffect", "EditorIcons")


func _make_visible(visible: bool) -> void:
	if is_instance_valid(_screen):
		_screen.visible = visible
		if visible:
			_screen.show_now()


## When the plugin is turned on, conversations can be started from any code as "Talk".
func _enable_plugin() -> void:
	if not ProjectSettings.has_setting("autoload/Talk"):
		add_autoload_singleton("Talk", "res://mechanics/dialogue/talk.gd")


func _disable_plugin() -> void:
	remove_autoload_singleton("Talk")
