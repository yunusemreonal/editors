@tool
## Text that shows values from the store. Write value names like {gold} in the template:
##     "Gold: {gold}   Population: {population}"
## The text updates by itself when the values change. The editor shows the start values.
extends Label

const Store = preload("store.gd")

@export_multiline var template := "{gold}":
	set(new_value):
		template = new_value
		_refresh()


func _ready() -> void:
	var store := _store()
	if store and not store.changed.is_connected(_on_changed):
		store.changed.connect(_on_changed)
	_refresh()


func _store() -> Node:
	return null if Engine.is_editor_hint() or not is_inside_tree() else get_node_or_null("/root/Game")


func _on_changed(_key: String, _value: Variant) -> void:
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	var values := {}
	var store := _store()
	if store:
		values = store.all_values()
	else:
		for item: Dictionary in Store.list():
			values[item["name"]] = item.get("value", 0)
	for key: String in values:
		var value: Variant = values[key]
		if value is int:
			values[key] = preload("resource_counter.gd").format_number(value)
		elif value is float:
			values[key] = ("%d" % roundi(value)) if is_equal_approx(value, roundf(value)) else ("%.1f" % value)
	text = template.format(values)
