@tool
## Health or experience bar. In code: $Health.value = 50, $Health.add(-10), $Experience.add(30)
## On an experience bar (one with a "Level" text inside) a full bar levels up and the rest carries over to the new level.
extends HBoxContainer

## The value reached 0 (out of health).
signal emptied
## The value changed.
signal changed(value: float)
## The experience bar is full, the level went up.
signal leveled_up(level: int)

@export var value := 80.0:
	set(new_value):
		# max_value may not be set yet while the scene loads; the limit is applied in _ready.
		value = new_value if not is_node_ready() else (clampf(new_value, 0.0, max_value) if not _has_level() else maxf(new_value, 0.0))
		_refresh()
		_to_store()
@export var max_value := 100.0:
	set(new_value):
		max_value = maxf(new_value, 1.0)
		_refresh()
@export var level := 3:
	set(new_value):
		level = new_value
		_refresh()
## Text inside the bar. {value}, {max} and {percent} are replaced with numbers. Leave it empty for no text.
@export var text_format := "{value} / {max}":
	set(new_value):
		text_format = new_value
		_refresh()
## Should the bar fill smoothly when the value changes?
@export var smooth := true

var _tween: Tween


func _ready() -> void:
	# Applies the limit; does not write to the store so that it does not overwrite the value there (when bound, the value comes from the store).
	_syncing = true
	value = value
	_syncing = false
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


## Adds to the value; a negative number lowers it.
func add(amount: float) -> void:
	var old := value
	value += amount
	if _has_level():
		while value >= max_value:
			value -= max_value
			level += 1
			leveled_up.emit(level)
	if value != old:
		changed.emit(value)
	if value <= 0.0 and old > 0.0:
		emptied.emit()


func _has_level() -> bool:
	return has_node("Level")


func _refresh() -> void:
	if not is_node_ready():
		return
	var bar := get_node_or_null("Bar") as ProgressBar
	if bar:
		bar.max_value = max_value
		if smooth and not Engine.is_editor_hint() and is_inside_tree():
			if _tween:
				_tween.kill()
			_tween = create_tween()
			_tween.tween_property(bar, "value", value, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			bar.value = value
		var text := bar.get_node_or_null("Text") as Label
		if text:
			text.text = text_format.format({"value": roundi(value), "max": roundi(max_value), "percent": roundi(value / max_value * 100.0)})
	var level_label := get_node_or_null("Level") as Label
	if level_label:
		level_label.text = "Level %d" % level
