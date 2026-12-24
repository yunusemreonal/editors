@tool
## Button with a cost: buy, build, recruit.
## Drag a Resource counter into "Source" in the Inspector: the button is disabled when there is not enough, and pressing it spends the money.
## In code: catch the bought signal with Write code.
extends Button

## Pressed and paid (if cost_value or source is set).
signal bought
## Pressed, but there was not enough money.
signal not_enough

@export var title := "Buy":
	set(new_value):
		title = new_value
		_refresh()
@export var cost := 100:
	set(new_value):
		cost = new_value
		_refresh()
## Text of the button. {title} and {cost} are replaced with their values.
@export var text_format := "{title}  {cost}":
	set(new_value):
		text_format = new_value
		_refresh()
## Resource counter that holds the money. If empty, the button only emits the bought signal.
@export var source: Node:
	set(new_value):
		if source and source.has_signal("changed") and source.changed.is_connected(_on_source_changed):
			source.changed.disconnect(_on_source_changed)
		source = new_value
		if source and source.has_signal("changed") and is_inside_tree():
			source.changed.connect(_on_source_changed)
		_refresh()


## Pays straight from a value in the store (Values tab) instead of a Resource counter, for example "gold".
@export var cost_value := "":
	set(new_value):
		cost_value = new_value
		_refresh()

const Store = preload("store.gd")


func _validate_property(property: Dictionary) -> void:
	if property.name == "cost_value":
		property.hint = PROPERTY_HINT_ENUM_SUGGESTION
		property.hint_string = Store.names_hint()


func _store() -> Node:
	return null if Engine.is_editor_hint() or not is_inside_tree() else get_node_or_null("/root/Game")


## When filling a list: {"name": "Market", "cost": 100, "icon": "market"}
func fill(data: Variant) -> void:
	if data is Dictionary:
		title = str(data.get("name", title))
		cost = int(data.get("cost", cost))
		if data.has("icon"):
			icon = Store.load_icon(data["icon"])
	elif data is String:
		title = data


func _ready() -> void:
	var store := _store()
	if cost_value and store and not store.changed.is_connected(_on_value_changed):
		store.changed.connect(_on_value_changed)
	if source and source.has_signal("changed") and not source.changed.is_connected(_on_source_changed):
		source.changed.connect(_on_source_changed)
	if not Engine.is_editor_hint() and not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	_refresh()


func _on_pressed() -> void:
	var store := _store()
	if cost_value and store and store.has_value(cost_value):
		if not store.spend(cost_value, cost):
			not_enough.emit()
			return
	elif source and source.has_method("spend"):
		if not source.spend(cost):
			not_enough.emit()
			return
	bought.emit()


func _on_source_changed(_value: int) -> void:
	_refresh()


func _on_value_changed(key: String, _value: Variant) -> void:
	if key == cost_value:
		_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	text = text_format.format({"title": title, "cost": cost})
	tooltip_text = "%s: %d" % [title, cost]
	var store := _store()
	if cost_value and store and store.has_value(cost_value):
		disabled = not store.can_afford(cost_value, cost)
	elif source and source.has_method("can_afford") and not Engine.is_editor_hint():
		disabled = not source.can_afford(cost)
