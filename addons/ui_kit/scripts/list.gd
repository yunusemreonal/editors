## Multiplies boxes from a list. The first box inside is the sample; fill() makes one copy of it for every row.
## In code:
##     $Boxes.fill([{"icon": "sword", "count": 3, "name": "Sword"}, {"icon": "shield"}])
##     $Boxes.fill([{"name": "Market", "cost": 100, "icon": "market"}, {"name": "Castle", "cost": 400, "icon": "castle"}])
## Or pick a list value from the store in "bound_to" in the Inspector: it fills by itself on Game.set_value("bag", [...]).
extends Container

## One of the boxes was pressed.
signal picked(index: int, data: Variant)

## List value in the store (Values tab). If empty, it is only filled with fill().
@export var bound_to := ""
## If the list is short, empty boxes are added up to this number (like a bag). 0: none are added.
@export var min_boxes := 0

const Store = preload("store.gd")

var items: Array = []
var _sample: Control


func _validate_property(property: Dictionary) -> void:
	if property.name == "bound_to":
		property.hint = PROPERTY_HINT_ENUM_SUGGESTION
		property.hint_string = Store.names_hint()


func _ready() -> void:
	var store := get_node_or_null("/root/Game")
	if bound_to and store:
		store.changed.connect(func(key: String, new_value: Variant) -> void:
			if key == bound_to and new_value is Array:
				fill(new_value))
		var now: Variant = store.get_value(bound_to, null)
		if now is Array:
			fill.call_deferred(now)


func _template() -> Control:
	if _sample == null and get_child_count() > 0:
		_sample = get_child(0).duplicate() as Control
	return _sample


## Pours the list into boxes. Each row can be a dictionary or a text.
func fill(list: Array) -> void:
	var sample := _template()
	if sample == null:
		push_warning("The list is empty: put a sample box inside it.")
		return
	items = list.duplicate()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var count := maxi(list.size(), min_boxes)
	for i in count:
		var item := sample.duplicate() as Control
		item.name = "%s%d" % [sample.name.rstrip("0123456789"), i + 1]
		add_child(item)
		var data: Variant = list[i] if i < list.size() else {}
		if item.has_method("fill"):
			item.fill(data)
		elif data is Dictionary:
			if data.has("name") and "text" in item:
				item.text = str(data["name"])
			if data.has("icon"):
				if item is Button:
					item.icon = Store.load_icon(data["icon"])
				elif item is TextureRect:
					item.texture = Store.load_icon(data["icon"])
		elif data is String and "text" in item:
			item.text = data
		if item is BaseButton:
			item.pressed.connect(func() -> void: picked.emit(i, data))


## Changes one row.
func update_item(index: int, data: Variant) -> void:
	if index < 0 or index >= get_child_count():
		return
	if index < items.size():
		items[index] = data
	var item := get_child(index)
	if item.has_method("fill"):
		item.fill(data)
