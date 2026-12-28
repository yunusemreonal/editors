@tool
extends "battle_screen.gd"
## A small window that changes one thing with the same rows as the editor, without a file of its own: a move or a
## power inside a list of the Definitions.
##     ThingWindow.open(window, "Slash", move, func(screen, box): ..., func(move): ...)

## func(screen, box): builds the rows.
var fill: Callable
## func(screen): after a number was changed; may stay empty.
var fresh_numbers := Callable()
## Stays when the rows are built again.
var top: VBoxContainer

var _rows: VBoxContainer


static func open(over: Node, title: String, thing: Resource, rows: Callable, taken: Callable, size := Vector2(620, 520)) -> ConfirmationDialog:
	var window := ConfirmationDialog.new()
	window.title = title
	window.ok_button_text = "Take it"
	var screen := new()
	screen.def = thing
	screen.fill = rows
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	window.add_child(screen)
	over.add_child(window)
	window.confirmed.connect(func() -> void: taken.call(screen.def))
	window.visibility_changed.connect(func() -> void:
		if not window.visible:
			window.queue_free.call_deferred())
	window.popup_centered(Vector2i(size * screen.unit))
	return window


func _build(into: Control) -> void:
	read_plain()
	read_values()
	var box := VBoxContainer.new()
	into.add_child(box)
	top = VBoxContainer.new()
	box.add_child(top)
	_rows = scroll_box(box)
	_show()


func _show() -> void:
	clear(_rows)
	fill.call(self, _rows)


## There is no list of files here.
func refresh() -> void:
	pass


func remember() -> void:
	pass


func changed(rebuild := false) -> void:
	if rebuild:
		_show.call_deferred()
	elif fresh_numbers.is_valid():
		fresh_numbers.call(self)


func open_definitions(_tab := "", _key := "") -> void:
	OS.alert("Close this window first; then choose the list on the left of the Definitions.")
