@tool
extends EditorPlugin
## Machine Maker: machine and item files are created and edited from the panel on the right.

const Dock = preload("machine_dock.gd")

var dock: Control


func _enter_tree() -> void:
	dock = Dock.new()
	dock.name = "Machine Maker"
	dock.editor = get_editor_interface()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)


func _exit_tree() -> void:
	remove_control_from_docks(dock)
	dock.queue_free()
