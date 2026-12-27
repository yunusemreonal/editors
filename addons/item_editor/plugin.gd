@tool
extends EditorPlugin
## Item Editor: the "Items" screen at the top, next to 2D and Script. Three tabs: Items, Effects and Sets.

const ItemScreen = preload("item_screen.gd")
const EffectScreen = preload("effect_screen.gd")
const SetScreen = preload("set_screen.gd")

var _screen: TabContainer


func _enter_tree() -> void:
	_screen = TabContainer.new()
	_screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_screen.hide()
	var screens := {"Items": ItemScreen.new(), "Effects": EffectScreen.new(), "Sets": SetScreen.new()}
	for title: String in screens:
		screens[title].name = title
		_screen.add_child(screens[title])
	EditorInterface.get_editor_main_screen().add_child(_screen)
	_screen.tab_changed.connect(func(_tab: int) -> void: _refresh())


func _exit_tree() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()


func _has_main_screen() -> bool:
	return true


func _get_plugin_name() -> String:
	return "Items"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("Key", "EditorIcons")


func _make_visible(visible: bool) -> void:
	if is_instance_valid(_screen):
		_screen.visible = visible
		_refresh()


func _refresh() -> void:
	if _screen.visible:
		_screen.get_current_tab_control().refresh()
