@tool
extends RefCounted
## Exports the map as a picture or JSON.

const MapData = preload("map_data.gd")
const MapView = preload("map_view.gd")
## The largest edge that works on every graphics card.
const MAX_SIDE := 8192


## Draws a picture of the map. host: any node in the scene. area: the part to draw, in map pixels.
## look: MapView properties (mode, theme_key, show_labels...). Example:
##     var picture := await MapExport.render(self, map, 2.0, {"mode": ProvinceMapView.Mode.TERRAIN})
static func render(host: Node, map: MapData, scale: float, look := {}, area := Rect2()) -> Image:
	if not area.has_area():
		area = Rect2(Vector2.ZERO, map.size)
	var screen := SubViewport.new()
	screen.size = Vector2i((area.size * scale).round()).clampi(1, MAX_SIDE)
	screen.transparent_bg = true
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host.add_child(screen)
	var view := MapView.new()
	view.interactive = false
	view.conquest_time = 0.0
	for key: String in look:
		view.set(key, look[key])
	view.scale = Vector2.ONE * scale
	view.position = -area.position * scale
	screen.add_child(view)
	view.map = map
	view.finish_sprites()
	for i in 3:
		await host.get_tree().process_frame
	RenderingServer.force_draw(false)
	var image := screen.get_texture().get_image()
	screen.queue_free()
	return image


static func save_image(image: Image, file: String) -> Error:
	match file.get_extension().to_lower():
		"jpg", "jpeg":
			image.convert(Image.FORMAT_RGB8)
			return image.save_jpg(file, 0.92)
		"webp":
			return image.save_webp(file)
	return image.save_png(file)


## Writes the JSON and next to it the picture "<name>_provinces.png", where every pixel is a province number.
static func save_json(map: MapData, file: String) -> Error:
	var picture := file.get_basename() + "_provinces.png"
	var error := id_image(map).save_png(picture)
	if error != OK:
		return error
	var out := FileAccess.open(file, FileAccess.WRITE)
	if out == null:
		return FileAccess.get_open_error()
	var data := to_data(map)
	data["province_image"] = picture.get_file()
	out.store_string(JSON.stringify(data, "\t", false))
	return out.get_error()


## The color of a pixel is the province number: r + g * 256 + b * 65536. Black: empty.
static func id_image(map: MapData) -> Image:
	var pixels := map.pixels()
	var bytes := PackedByteArray()
	bytes.resize(pixels.size() * 3)
	for i in pixels.size():
		var id := pixels[i]
		bytes[i * 3] = id & 255
		bytes[i * 3 + 1] = (id >> 8) & 255
		bytes[i * 3 + 2] = (id >> 16) & 255
	return Image.create_from_data(map.size.x, map.size.y, false, Image.FORMAT_RGB8, bytes)


## All info of the map, using only types JSON knows.
static func to_data(map: MapData) -> Dictionary:
	map.store_scenario()
	var data := {
		"format": "map_workshop", "version": 1,
		"size": [map.size.x, map.size.y], "km_per_pixel": map.km_per_pixel,
		"province_image": "", "province_image_code": "id = r + g * 256 + b * 65536",
		"layers": [], "provinces": [], "groups": {},
	}
	for kind: String in map.layers:
		data["layers"].append({"key": kind, "name": map.layer(kind), "many": map.layer(kind, true)})
	for id: int in map.provinces:
		var record: Dictionary = plain(map.provinces[id])
		record["id"] = id
		record["water"] = map.is_water(id)
		# owner takes occupation into account; all upper layers should come ready.
		for kind: String in map.upper_layers():
			record[kind] = map.id_of(kind, id)
		record["home_country"] = map.home_country_of(id)
		if map.stats.has(id):
			var info: Dictionary = map.stats[id]
			record["area"] = info["area"]
			record["center"] = plain(info["center"])
			record["rect"] = [info["rect"].position.x, info["rect"].position.y, info["rect"].size.x, info["rect"].size.y]
			record["neighbors"] = info["neighbors"].keys()
		data["provinces"].append(record)
	for kind: String in map.upper_layers():
		data["groups"][kind] = _listed(map.records_of(kind))
	for part: String in ["terrains", "resources", "fields", "site_types"]:
		data[part] = plain(map.get(part))
	data["sites"] = _listed(map.sites)
	data["texts"] = _listed(map.texts)
	data["straits"] = map.straits.map(func(strait: PackedVector2Array) -> Dictionary:
		return {"from": map.province_at(strait[0]), "to": map.province_at(strait[1]), "points": plain(strait)})
	# Rivers run along the shared border of two provinces.
	data["rivers"] = map.rivers.keys().map(func(key: int) -> Array: return [key >> 24, key & 0xFFFFFF])
	data["active_scenario"] = map.active_scenario
	data["scenarios"] = _listed(map.scenarios)
	return data


static func _listed(records: Dictionary) -> Array:
	var result := []
	for id: Variant in records:
		var record: Dictionary = plain(records[id])
		record["id"] = id
		result.append(record)
	return result


static func plain(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var result := {}
			for key: Variant in value:
				result[str(key)] = plain(value[key])
			return result
		TYPE_COLOR:
			return "#" + value.to_html(value.a < 1.0)
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return [value.x, value.y]
		TYPE_STRING_NAME:
			return str(value)
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return value
		TYPE_FLOAT:
			return value if is_finite(value) else null
	if value is Array or typeof(value) >= TYPE_PACKED_BYTE_ARRAY:
		return Array(value).map(plain)
	return str(value)
