@tool
extends EditorPlugin
## Event Editor: the "Events" screen at the top, next to 2D and Script.

const Panel_ = preload("event_panel.gd")

var _panel: Panel_


func _enter_tree() -> void:
	_panel = Panel_.new()
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.hide()
	EditorInterface.get_editor_main_screen().add_child(_panel)


func _exit_tree() -> void:
	if is_instance_valid(_panel):
		_panel.queue_free()


func _has_main_screen() -> bool:
	return true


func _get_plugin_name() -> String:
	return "Events"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("Signals", "EditorIcons")


func _make_visible(visible: bool) -> void:
	if is_instance_valid(_panel):
		_panel.visible = visible
		if visible:
			_panel.refresh()
