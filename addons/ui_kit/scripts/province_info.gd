## Info box that opens when a province on the map is clicked. Works with a Map Workshop map (ProvinceMapView).
## Drag the map in the scene to "map_view" in the Inspector (set by itself if the scene already has a map when this is added).
## The title is the province name and the subtitle its country; rows show the province's resources and custom fields.
## In code: the province_selected signal, $InfoBox.show_province(province_id), $InfoBox.province
extends PanelContainer

signal province_selected(province: int)
signal closed

## The map in the scene (Map Workshop > ProvinceMapView).
@export var map_view: Node
## Show the left-clicked province by itself?
@export var open_on_click := true
## Fill the rows from the map (resources, custom fields)? If off, you write the rows yourself.
@export var rows_from_map := true
## Start closed when the game begins?
@export var start_closed := true

## Open province (0: closed).
var province := 0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if start_closed:
		hide()
	if map_view and map_view.has_signal("province_clicked") and not map_view.province_clicked.is_connected(_clicked):
		map_view.province_clicked.connect(_clicked)
	var close_button := find_child("Close", true, false) as BaseButton
	if close_button and not close_button.pressed.is_connected(close):
		close_button.pressed.connect(close)


func _clicked(id: int, button: int) -> void:
	if not open_on_click:
		return
	if button == MOUSE_BUTTON_LEFT:
		show_province(id)
	elif button == MOUSE_BUTTON_RIGHT:
		close()


func _map() -> Object:
	return map_view.get("map") if map_view else null


## Shows the info of a province.
func show_province(id: int) -> void:
	var map := _map()
	if map == null or not map.provinces.has(id):
		close()
		return
	province = id
	var record: Dictionary = map.provinces[id]
	_write("ProvinceName", str(record.get("name", "Province %d" % id)))
	var country: int = map.country_of(id)
	var country_record: Dictionary = map.countries.get(country, {})
	_write("CountryName", str(country_record.get("name", "No owner")))
	var flag := find_child("Flag", true, false) as CanvasItem
	if flag:
		flag.self_modulate = country_record.get("color", Color.WHITE)
	if rows_from_map:
		_fill_rows(map, id, record)
	var store := get_node_or_null("/root/Game")
	if store:
		store.set_value("selected_province", id)
	show()
	move_to_front()
	province_selected.emit(id)


func close() -> void:
	if not visible:
		return
	province = 0
	hide()
	closed.emit()


func _write(label_name: String, text: String) -> void:
	var label := find_child(label_name, true, false) as Label
	if label:
		label.text = text


## Rows: terrain, resources and the custom fields of the map.
func _fill_rows(map: Object, id: int, record: Dictionary) -> void:
	var grid := find_child("Info", true, false) as GridContainer
	if grid == null:
		return
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var rows: Array = []
	var terrain: String = record.get("terrain", "")
	if terrain:
		var terrains: Dictionary = map.get("terrains") if map.get("terrains") else {}
		rows.append(["Terrain", str(terrains.get(terrain, {}).get("name", terrain))])
	var data: Dictionary = record.get("data", {})
	var resources: Dictionary = map.get("resources") if map.get("resources") else {}
	for key: String in resources:
		if data.has(key) and data[key]:
			rows.append([str(resources[key].get("name", key)), _number(data[key])])
	var fields: Dictionary = map.get("fields") if map.get("fields") else {}
	for key: String in fields:
		var value: Variant = map.field_value(key, id)
		if value != null and str(value) != "":
			rows.append([str(fields[key].get("name", key)), _number(value)])
	for row: Array in rows:
		var name_label := Label.new()
		name_label.text = row[0]
		name_label.theme_type_variation = "Muted"
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_label)
		var value_label := Label.new()
		value_label.text = row[1]
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(value_label)


func _number(value: Variant) -> String:
	if value is float and is_equal_approx(value, roundf(value)):
		value = int(value)
	if value is int:
		return preload("resource_counter.gd").format_number(value)
	if value is bool:
		return "Yes" if value else "No"
	return str(value)
