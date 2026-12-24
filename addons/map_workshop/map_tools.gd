@tool
extends RefCounted
## Error checking and CSV exchange.

const MapData = preload("map_data.gd")
const CSV_FIELDS := ["id", "name", "terrain", "state", "country", "area_km2"]


## Each finding: {text, ids}. ids: provinces to show on the map.
static func find_issues(map: MapData) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	var names := {}
	var pieces := _count_pieces(map)
	for id: int in map.provinces:
		var province: Dictionary = map.provinces[id]
		names.get_or_add(province["name"], []).append(id)
		if map.stats.has(id) and map.stats[id]["area"] < 20:
			issues.append(_issue("Very small region: %s (%d pixels)" % [province["name"], map.stats[id]["area"]], [id]))
		if pieces.get(id, 1) > 1:
			issues.append(_issue("Made of %d separate pieces: %s" % [pieces[id], province["name"]], [id]))
	for key: String in map.resources:
		var wrong := map.provinces.keys().filter(func(id: int) -> bool:
			var value: Variant = map.provinces[id]["data"].get(key, 0)
			return not (value is int or value is float))
		if not wrong.is_empty():
			issues.append(_issue("In %d places the amount of %s is not a number" % [wrong.size(), map.resources[key]["name"]], wrong))
	for key: String in map.fields:
		# A deleted list option or a value broken by hand.
		var wrong := map.provinces.keys().filter(func(id: int) -> bool:
			var value: Variant = map.field_value(key, id)
			return value != null and map.parse_field(key, map.field_text(key, value)) == null)
		if not wrong.is_empty():
			issues.append(_issue("In %d places the value of %s is invalid" % [wrong.size(), map.fields[key]["name"]], wrong))
	for site: Dictionary in map.sites.values():
		if map.province_at(site["pos"]) == 0:
			issues.append(_issue("Site left on an empty area: %s" % site["name"], []))
	for title: String in names:
		if names[title].size() > 1:
			issues.append(_issue("%d places have the same name: %s" % [names[title].size(), title], names[title]))
	for kind: String in map.upper_layers():
		var below := map.layer_below(kind)
		var inside := map.members_of(below)
		# Layers above the country (such as an alliance) are optional; having no owner is not a problem.
		if kind == "country" or map.layers.keys().find(kind) < map.layers.keys().find("country") or map.layers.size() == 2:
			for id: int in map.records_of(below):
				if inside.has(id) and not map.is_water(inside[id][0]) and not map.records_of(kind).has(map.records_of(below)[id].get(kind, 0)):
					issues.append(_issue("Not assigned (%s): %s" % [map.layer(kind), map.records_of(below)[id]["name"]], inside[id]))
		var members := map.members_of(kind)
		for id: int in map.records_of(kind):
			if not members.has(id):
				issues.append(_issue("Empty (%s): %s" % [map.layer(kind), map.records_of(kind)[id]["name"]], []))
			elif kind == "state" and _is_split(map, members[id]):
				issues.append(_issue("%s is not connected: %s" % [map.layer(kind), map.records_of(kind)[id]["name"]], members[id]))
	var reached := {}
	var largest: Array = []
	var islands: Array = []
	for id: int in map.provinces:
		if map.is_water(id) or reached.has(id):
			continue
		var group := _reach(map, id, {})
		for other: int in group:
			reached[other] = true
		islands.append(group)
		if group.size() > largest.size():
			largest = group
	for group: Array in islands:
		if not is_same(group, largest):
			issues.append(_issue("Not reachable over land (no strait): %s%s" % [
				map.provinces[group[0]]["name"], " and %d more places" % (group.size() - 1) if group.size() > 1 else ""], group))
	var empty := map.pixels().count(0)
	if empty > 0:
		issues.append(_issue("The map has %d empty pixels" % empty, []))
	return issues


static func _issue(text: String, ids: Array) -> Dictionary:
	return {"text": text, "ids": ids}


static func _is_split(map: MapData, members: Array) -> bool:
	var allowed := {}
	for id: int in members:
		allowed[id] = true
	return _reach(map, members[0], allowed).size() < members.size()


## Provinces reachable over land and straits. If allowed is not empty, only inside those.
static func _reach(map: MapData, start: int, allowed: Dictionary) -> Array:
	var found := {start: true}
	var queue: Array[int] = [start]
	while not queue.is_empty():
		for other: int in map.connections_of(queue.pop_back()):
			if not found.has(other) and not map.is_water(other) and (allowed.is_empty() or allowed.has(other)):
				found[other] = true
				queue.append(other)
	return found.keys()


static func _count_pieces(map: MapData) -> Dictionary:
	var pixels := map.pixels()
	var width := map.size.x
	var total := pixels.size()
	var seen := PackedByteArray()
	seen.resize(total)
	var counts := {}
	for start in total:
		if seen[start] == 1 or pixels[start] == 0:
			continue
		var id := pixels[start]
		counts[id] = counts.get(id, 0) + 1
		seen[start] = 1
		var queue := PackedInt32Array([start])
		var head := 0
		while head < queue.size():
			var i := queue[head]
			head += 1
			var x := i % width
			if x > 0 and seen[i - 1] == 0 and pixels[i - 1] == id:
				seen[i - 1] = 1
				queue.append(i - 1)
			if x < width - 1 and seen[i + 1] == 0 and pixels[i + 1] == id:
				seen[i + 1] = 1
				queue.append(i + 1)
			if i >= width and seen[i - width] == 0 and pixels[i - width] == id:
				seen[i - width] = 1
				queue.append(i - width)
			if i < total - width and seen[i + width] == 0 and pixels[i + width] == id:
				seen[i + width] = 1
				queue.append(i + width)
	return counts


## Game data fields used in all provinces.
static func data_keys(map: MapData) -> Array[String]:
	var keys := {}
	for key: String in map.resources:
		keys[key] = true
	for key: String in map.fields:
		if map.fields[key]["layer"] == "province":
			keys[key] = true
	for province: Dictionary in map.provinces.values():
		for key: Variant in province["data"]:
			keys[str(key)] = true
	var result: Array[String] = []
	result.assign(keys.keys())
	result.sort()
	return result


## How the data looks in the table and in CSV.
static func cell_text(map: MapData, key: String, data: Dictionary) -> String:
	if not data.has(key):
		return ""
	if map.fields.has(key) and map.fields[key]["type"] in ["list", "flag"]:
		return map.field_text(key, data[key])
	return MapData.value_text(data[key])


## Writes text from the table to the data. Text that does not fit the type of the field is ignored.
static func set_cell(map: MapData, key: String, data: Dictionary, raw: String) -> void:
	if raw.is_empty():
		data.erase(key)
		return
	var value: Variant = map.parse_field(key, raw) if map.fields.has(key) else MapData.parse_value(raw)
	if value != null:
		data[key] = value


## Writes CSV with semicolons, which Excel opens directly.
static func write_csv(map: MapData, path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))
	var keys := data_keys(map)
	var group := map.layer_above("province")
	file.store_csv_line(PackedStringArray(CSV_FIELDS + keys), ";")
	for id: int in map.provinces:
		var province: Dictionary = map.provinces[id]
		var row := PackedStringArray([
			str(id), province["name"], map.terrains[province["terrain"]]["name"],
			map.records_of(group).get(province[group], {}).get("name", "") if group else "",
			map.countries.get(map.country_of(id), {}).get("name", ""), String.num(map.area_km2(id), 0)])
		for key in keys:
			row.append(cell_text(map, key, province["data"]))
		file.store_csv_line(row, ";")
	return file.get_error()


## Applies the table to the map by province number. The country and area columns are only for information.
## Result: {error, changed, skipped}
static func read_csv(map: MapData, path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "The file could not be opened."}
	var first_line := file.get_line().trim_prefix("﻿")
	var delimiter := ";" if first_line.count(";") >= first_line.count(",") else ","
	file.seek(0)
	var header := file.get_csv_line(delimiter)
	if header.size() > 0:
		header[0] = header[0].trim_prefix("﻿")
	if header.find("id") < 0:
		return {"error": "The \"id\" column was not found in the first row."}
	var terrains := {}
	for key: String in map.terrains:
		terrains[key] = key
		terrains[map.terrains[key]["name"]] = key
	# The "state" column is the layer one above the smallest, whatever its name is.
	var group := map.layer_above("province")
	var known := {}
	if group:
		for id: int in map.records_of(group):
			known.get_or_add(map.records_of(group)[id]["name"], id)
	var changed := 0
	var skipped := 0
	while not file.eof_reached():
		var row := file.get_csv_line(delimiter)
		if row.size() < header.size():
			continue
		var id := row[header.find("id")].to_int()
		if not map.provinces.has(id):
			skipped += 1
			continue
		var province: Dictionary = map.provinces[id]
		var before := province.duplicate(true)
		for column in header.size():
			var field := header[column].strip_edges()
			var value := row[column].strip_edges()
			match field:
				"id", "country", "area_km2", "":
					pass
				"name":
					if not value.is_empty():
						province["name"] = value
				"terrain":
					if terrains.has(value):
						province["terrain"] = terrains[value]
				"state":
					if group.is_empty():
						pass
					elif value.is_empty():
						province[group] = 0
					elif map.records_of(group).get(province.get(group, 0), {}).get("name", "") != value:
						if not known.has(value):
							known[value] = map.add_group(group, value)
						province[group] = known[value]
				_:
					set_cell(map, field, province["data"], value)
		if map.is_water(id) and group:
			province[group] = 0
		if province != before:
			changed += 1
	return {"error": "", "changed": changed, "skipped": skipped}
