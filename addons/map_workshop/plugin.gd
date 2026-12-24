@tool
extends EditorPlugin

const Panel_ = preload("editor_panel.gd")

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
	return "Map"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("WorldEnvironment", "EditorIcons")


func _make_visible(visible: bool) -> void:
	if is_instance_valid(_panel):
		_panel.visible = visible


func _save_external_data() -> void:
	if is_instance_valid(_panel):
		_panel.save_if_named()


func _get_unsaved_status(for_scene: String) -> String:
	if for_scene.is_empty() and is_instance_valid(_panel) and _panel.has_unsaved_changes():
		return "There are unsaved changes in the Map Workshop."
	return ""
