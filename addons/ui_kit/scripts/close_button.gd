## Closes something when pressed. If "Target" is empty, closes the window (or nearest panel) it is in.
extends Button

@export var target: Node


func _ready() -> void:
	pressed.connect(_on_pressed)


func _on_pressed() -> void:
	var found := target
	if found == null:
		var parent := get_parent()
		while parent and not parent.has_method("close") and not (parent is PanelContainer and parent.get_parent() and not parent.get_parent() is Container):
			parent = parent.get_parent()
		found = parent
	if found == null:
		return
	if found.has_method("close"):
		found.close()
	elif found is CanvasItem:
		found.hide()
