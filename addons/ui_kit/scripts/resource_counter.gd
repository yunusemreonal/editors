@tool
## Counter for a resource such as gold or population. In code: $Gold.add(50), $Gold.spend(100), $Gold.value
## Drag this into the "Source" of cost buttons; the button disables itself when there is not enough.
extends HBoxContainer

signal changed(value: int)

@export var value := 250:
	set(new_value):
		var old := value
		value = new_value
		_refresh()
		if old != value and is_node_ready():
			changed.emit(value)
			_flash(value > old)
			_to_store()
## Comes in every day or turn; shown next to it as (+25). Hidden when 0.
@export var increase := 25:
	set(new_value):
		increase = new_value
		_refresh()
## Name shown when hovered.
@export var title := "Gold":
	set(new_value):
		title = new_value
		tooltip_text = title
## Can the value go below 0?
@export var can_go_negative := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = title
	_refresh()
	var store := _store()
	if bound_to and store:
		title = store.title_of(bound_to)
		var picture := get_node_or_null("Icon") as TextureRect
		if picture and store.icon_of(bound_to):
			picture.texture = store.icon_of(bound_to)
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
	value = roundi(new_value)
	_syncing = false


func _to_store() -> void:
	var store := _store()
	if bound_to and store and not _syncing and is_node_ready():
		store.set_value(bound_to, value)


func add(amount: int) -> void:
	value = value + amount if can_go_negative else maxi(value + amount, 0)


func can_afford(amount: int) -> bool:
	return value >= amount


## Spends and returns true if there is enough; otherwise does nothing and returns false.
func spend(amount: int) -> bool:
	if not can_afford(amount):
		_flash(false)
		return false
	value -= amount
	return true


## Adds the increase once; call it when a day passes.
func add_increase() -> void:
	add(increase)


static func format_number(n: int) -> String:
	var text := str(absi(n))
	var result := ""
	while text.length() > 3:
		result = "," + text.right(3) + result
		text = text.left(text.length() - 3)
	return ("-" if n < 0 else "") + text + result


func _refresh() -> void:
	if not is_node_ready():
		return
	var number_label := get_node_or_null("Number") as Label
	if number_label:
		number_label.text = format_number(value)
	var increase_label := get_node_or_null("Increase") as Label
	if increase_label:
		increase_label.visible = increase != 0
		increase_label.text = "(%s%s)" % ["+" if increase > 0 else "-", format_number(absi(increase))]


## Flashes green when it goes up, red when it goes down or is not enough.
func _flash(went_up: bool) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	var number_label := get_node_or_null("Number") as Label
	if number_label == null:
		return
	number_label.modulate = Color(0.6, 1.4, 0.6) if went_up else Color(1.5, 0.55, 0.55)
	create_tween().tween_property(number_label, "modulate", Color.WHITE, 0.5)
