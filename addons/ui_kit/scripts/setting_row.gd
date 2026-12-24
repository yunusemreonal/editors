@tool
## Name, slider and value. The number on the right updates as the slider moves.
## In code: $Sound.value, the changed signal.
extends HBoxContainer

signal changed(value: float)

@export var title := "Sound":
	set(new_value):
		title = new_value
		_refresh()
@export var value := 70.0:
	set(new_value):
		value = new_value
		var slider := get_node_or_null("Slider") as Range
		if slider and slider.value != value:
			slider.value = value
		_refresh()
		_to_store()
@export var min_value := 0.0:
	set(new_value):
		min_value = new_value
		_refresh()
@export var max_value := 100.0:
	set(new_value):
		max_value = new_value
		_refresh()
## Added after the number: "%" or " s", for example.
@export var unit := "":
	set(new_value):
		unit = new_value
		_refresh()


func _ready() -> void:
	var slider := get_node_or_null("Slider") as Range
	if slider and not slider.value_changed.is_connected(_slid):
		slider.value_changed.connect(_slid)
	_refresh()
	_bind_store()

## Binds to a value in the Game store (UI Kit panel > Values tab). Once bound it updates by itself;
## changing it here also changes the value in the store.
@export var bound_to := ""

const Store = preload("store.gd")
var _syncing := false


func _validate_property(property: Dictionary) -> void:
	if property.name == "bound_to":
		property.hint = PROPERTY_HINT_ENUM_SUGGESTION
		property.hint_string = Store.names_hint()


func _store() -> Node:
	return null if Engine.is_editor_hint() or not is_inside_tree() else get_node_or_null("/root/Game")


func _bind_store() -> void:
	var store := _store()
	if bound_to == "" or store == null:
		return
	if not store.has_value(bound_to):
		store.set_value(bound_to, value)
	_from_store(bound_to, store.get_value(bound_to, value))
	if not store.changed.is_connected(_from_store):
		store.changed.connect(_from_store)


func _from_store(key: String, new_value: Variant) -> void:
	if key != bound_to or not (new_value is int or new_value is float):
		return
	_syncing = true
	value = new_value
	_syncing = false


func _to_store() -> void:
	var store := _store()
	if bound_to and store and not _syncing and is_node_ready():
		store.set_value(bound_to, value)


func _slid(new_value: float) -> void:
	if new_value == value:
		return
	value = new_value
	changed.emit(value)


func _refresh() -> void:
	if not is_node_ready():
		return
	var slider := get_node_or_null("Slider") as Range
	if slider:
		slider.min_value = min_value
		slider.max_value = max_value
		slider.set_value_no_signal(value)
	var name_label := get_node_or_null("Name") as Label
	if name_label:
		name_label.text = title
	var number_label := get_node_or_null("Value") as Label
	if number_label:
		number_label.text = ("%d" % roundi(value) if is_equal_approx(value, roundf(value)) else "%.1f" % value) + unit
