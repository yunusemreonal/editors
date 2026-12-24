@tool
## Item slot. In code: $Slot.put(sword_picture, 3), $Slot.take(), $Slot.is_empty(), $Slot.clear()
## The slot empties when the count reaches 0. The number is hidden when the count is 1.
extends Button

signal changed(count: int)

@export var picture: Texture2D:
	set(new_value):
		picture = new_value
		_refresh()
@export var count := 1:
	set(new_value):
		count = maxi(new_value, 0)
		if count == 0:
			picture = null
		_refresh()
## Name shown when hovered.
@export var item_name := "":
	set(new_value):
		item_name = new_value
		_refresh()


func _ready() -> void:
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refresh()


const Store = preload("store.gd")


## When filling a list: {"icon": "sword", "count": 3, "name": "Sword"}, or {} for an empty slot.
func fill(data: Variant) -> void:
	if data is Dictionary and data.has("icon"):
		put(Store.load_icon(data["icon"]), int(data.get("count", 1)), str(data.get("name", "")))
	elif data is String and data != "":
		put(Store.load_icon(data), 1, data)
	else:
		clear()


func put(new_picture: Texture2D, amount := 1, title := "") -> void:
	item_name = title
	picture = new_picture
	count = amount
	changed.emit(count)


func add(amount := 1) -> void:
	count += amount
	changed.emit(count)


func take(amount := 1) -> void:
	count -= amount
	changed.emit(count)


func is_empty() -> bool:
	return picture == null or count <= 0


func clear() -> void:
	item_name = ""
	count = 0
	changed.emit(count)


func _refresh() -> void:
	if not is_node_ready():
		return
	icon = picture if count > 0 else null
	tooltip_text = item_name if not is_empty() else ""
	var count_label := get_node_or_null("Count") as Label
	if count_label:
		count_label.text = str(count)
		count_label.visible = count > 1 and picture != null
