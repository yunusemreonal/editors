@tool
extends VBoxContainer
## The main screen of an editor with several pages next to each other and a button for its definitions.

const Screen = preload("res://addons/ui_kit/editor_screen.gd")

var tabs := TabBar.new()
var pages: Array[Screen] = []
var _place := Control.new()


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hide()


func _ready() -> void:
	var top := HBoxContainer.new()
	add_child(top)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.tab_changed.connect(func(_at: int) -> void: show_now())
	top.add_child(tabs)
	var define := Button.new()
	define.text = "Definitions..."
	define.tooltip_text = "Change everything this editor takes for granted: its lists, the rows of its forms, your own fields, templates."
	define.pressed.connect(func() -> void: now().open_definitions(now().definitions_tab()))
	top.add_child(define)
	_place.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_place.clip_contents = true
	add_child(_place)
	for page in pages:
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		page.visible = page == now()
		_place.add_child(page)


func add_page(title: String, page: Screen) -> void:
	tabs.add_tab(title)
	pages.append(page)


func now() -> Screen:
	return pages[maxi(tabs.current_tab, 0)]


func show_page(page: Screen) -> void:
	tabs.current_tab = pages.find(page)
	show_now()


func show_now() -> void:
	for page in pages:
		page.visible = page == now()
	if is_visible_in_tree():
		now().refresh()
