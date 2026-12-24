@tool
## Tab buttons. Drag the pages (panel, box...) into the "Pages" list in the Inspector:
## the first button opens the first page and hides the others. In code: $Tabs.select(1), the tab_changed signal.
extends HBoxContainer

signal tab_changed(index: int)

## The page each button opens, in order.
@export var pages: Array[Node] = []
@export var selected := 0:
	set(new_value):
		selected = new_value
		if is_node_ready():
			_show_page()


func _ready() -> void:
	if Engine.is_editor_hint():
		_show_page()
		return
	var group := ButtonGroup.new()
	var index := 0
	for button in get_children():
		if button is BaseButton:
			button.toggle_mode = true
			button.button_group = group
			if not button.pressed.is_connected(select):
				button.pressed.connect(select.bind(index))
			index += 1
	_show_page()


func select(index: int) -> void:
	selected = index
	tab_changed.emit(index)


func _show_page() -> void:
	var index := 0
	for button in get_children():
		if button is BaseButton:
			button.set_pressed_no_signal(index == selected)
			index += 1
	if Engine.is_editor_hint():
		return
	for i in pages.size():
		if pages[i] is CanvasItem:
			pages[i].visible = i == selected
