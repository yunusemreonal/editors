@tool
extends RefCounted
## Dividing an area into natural-looking provinces, re-dividing provinces and moving a piece of map.
## The actions here leave the map analyzed; canvas.commit is called afterwards.

const MapData = preload("map_data.gd")
const Generator = preload("map_generator.gd")
const Names = preload("map_names.gd")
## Separate pieces smaller than this do not become provinces, they join their neighbor.
const CRUMB := 20
const CLIP_PARTS := ["motifs", "terrains", "resources", "fields", "site_types"]


# --- Dividing -----------------------------------------------------------------

## Divides pixel indices into connected pieces, each about cell_size in size.
static func split(map: MapData, cells: PackedInt32Array, cell_size: float, rng: RandomNumberGenerator) -> Array[PackedInt32Array]:
	var width := map.size.x
	var columns := ceili(width / cell_size) + 3
	var seeds := {}
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi() & 0x7FFFFFFF
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var wobble := cell_size * 0.9
	var labels := PackedInt32Array()
	labels.resize(width * map.size.y)
	for i in cells:
		var x := i % width
		var y := i / width
		var point := Vector2(x + noise.get_noise_2d(x, y) * wobble, y + noise.get_noise_2d(x + 900.0, y) * wobble)
		var cx := int(point.x / cell_size)
		var cy := int(point.y / cell_size)
		var best := INF
		var best_label := 1
		for gy in range(cy - 1, cy + 2):
			for gx in range(cx - 1, cx + 2):
				var label := (gy + 2) * columns + gx + 2
				if not seeds.has(label):
					seeds[label] = Vector2(gx + rng.randf_range(0.12, 0.88), gy + rng.randf_range(0.12, 0.88)) * cell_size
				var distance := point.distance_squared_to(seeds[label])
				if distance < best:
					best = distance
					best_label = label
		labels[i] = best_label
	# Merge small pieces into the neighbor with the longest shared border; large separate ones count as pieces of their own.
	var parts: Array[PackedInt32Array] = []
	for attempt in 5:
		parts = _pieces(labels, width, cells)
		var merged := false
		for part in parts:
			if part.size() < cell_size * cell_size * 0.25:
				var target := _longest_neighbor(labels, width, part, {})
				if target > 0:
					for i in part:
						labels[i] = target
					merged = true
		if not merged:
			break
	return _pieces(labels, width, cells)


## Connected groups of pixels with the same label.
static func _pieces(labels: PackedInt32Array, width: int, cells: PackedInt32Array) -> Array[PackedInt32Array]:
	var total := labels.size()
	var seen := PackedByteArray()
	seen.resize(total)
	var result: Array[PackedInt32Array] = []
	for start in cells:
		if seen[start] == 1:
			continue
		var label := labels[start]
		seen[start] = 1
		var part := PackedInt32Array([start])
		var head := 0
		while head < part.size():
			var i := part[head]
			head += 1
			var x := i % width
			if x > 0 and seen[i - 1] == 0 and labels[i - 1] == label:
				seen[i - 1] = 1
				part.append(i - 1)
			if x < width - 1 and seen[i + 1] == 0 and labels[i + 1] == label:
				seen[i + 1] = 1
				part.append(i + 1)
			if i >= width and seen[i - width] == 0 and labels[i - width] == label:
				seen[i - width] = 1
				part.append(i - width)
			if i < total - width and seen[i + width] == 0 and labels[i + width] == label:
				seen[i + width] = 1
				part.append(i + width)
		result.append(part)
	return result


static func _longest_neighbor(labels: PackedInt32Array, width: int, part: PackedInt32Array, banned: Dictionary) -> int:
	var own := labels[part[0]]
	var counts := {}
	for i in part:
		var x := i % width
		for side in [i - 1 if x > 0 else i, i + 1 if x < width - 1 else i, i - width if i >= width else i, i + width if i < labels.size() - width else i]:
			var other := labels[side]
			if other != own and other > 0 and not banned.has(other):
				counts[other] = counts.get(other, 0) + 1
	var best := 0
	for other: int in counts:
		if counts[other] > counts.get(best, 0):
			best = other
	return best


static func cells_of(map: MapData, ids: Array) -> PackedInt32Array:
	var wanted := {}
	var area := Rect2i()
	for id: int in ids:
		if map.stats.has(id):
			wanted[id] = true
			area = map.stats[id]["rect"] if not area.has_area() else area.merge(map.stats[id]["rect"])
	var pixels := map.pixels()
	var cells := PackedInt32Array()
	for y in range(area.position.y, area.end.y):
		for i in range(y * map.size.x + area.position.x, y * map.size.x + area.end.x):
			if wanted.has(pixels[i]):
				cells.append(i)
	return cells


static func _used_names(map: MapData) -> Dictionary:
	var used := {}
	for kind: String in map.layers:
		for record: Dictionary in map.records_of(kind).values():
			used[record["name"]] = true
	return used


## Fills the pixels with new provinces. Fixes the separate pieces left of the provinces underneath.
## If per_group > 0 an upper layer is also made. Returns the numbers of the new provinces.
static func fill(map: MapData, cells: PackedInt32Array, cell_size: float, terrain: String, per_group: int, rng: RandomNumberGenerator) -> Array[int]:
	var created: Array[int] = []
	if cells.is_empty():
		return created
	var before := map.pixels()
	var touched := {}
	for i in cells:
		touched[before[i]] = true
	touched.erase(0)
	var used := _used_names(map)
	for part in split(map, cells, cell_size, rng):
		var id := map.add_province(terrain)
		map.provinces[id]["name"] = Names.place_name("fantasy", rng, used)
		map.put(part, id)
		created.append(id)
	map.analyze()
	heal(map, touched.keys())
	if per_group > 0 and not map.is_water_terrain(terrain):
		regroup(map, created, per_group, rng)
	return created


## Turns provinces cut in two by drawing over them into separate provinces and merges crumbs into their neighbor.
static func heal(map: MapData, ids: Array) -> void:
	var changed := false
	var split_up: Array = []
	for id: int in ids:
		if not map.stats.has(id):
			continue
		var parts := _pieces(map.pixels(), map.size.x, cells_of(map, [id]))
		if parts.size() < 2:
			continue
		changed = true
		parts.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return a.size() > b.size())
		var family: Array = [id]
		for part in parts.slice(1):
			var target := _longest_neighbor(map.pixels(), map.size.x, part, map.locked) if part.size() < CRUMB else 0
			if target == 0:
				target = map.clone_province(id)
				map.provinces[target]["name"] = map.provinces[id]["name"] + " II"
				family.append(target)
			map.put(part, target)
		split_up.append(family)
	if changed:
		map.analyze()
		for family: Array in split_up:
			if family.size() > 1:
				map.share_split(family)


# --- Re-dividing --------------------------------------------------------------

## Divides the area covered by the provinces again. Terrain, owner and data come from the old province underneath,
## the total of the amounts does not change. If per_group > 0 an upper layer is regrouped too.
static func rebuild(map: MapData, ids: Array, cell_size: float, per_group: int, rng: RandomNumberGenerator) -> Array[int]:
	var created: Array[int] = []
	var kind := map.layer_above("province")
	var old_groups := {}
	for id: int in ids:
		old_groups[map.provinces[id].get(kind, 0)] = true
	var water := ids.filter(func(id: int) -> bool: return map.is_water(id))
	var land := ids.filter(func(id: int) -> bool: return not map.is_water(id))
	for side: Array in [land, water]:
		if not side.is_empty():
			created.append_array(_rebuild_side(map, side, cell_size, rng))
	if per_group > 0 and not land.is_empty():
		regroup(map, created.filter(func(id: int) -> bool: return not map.is_water(id)), per_group, rng)
	if kind:
		_drop_empty(map, kind, old_groups.keys())
	return created


## Of the given records, deletes those with no provinces left.
static func _drop_empty(map: MapData, kind: String, groups: Array) -> void:
	map.prune()
	var still := map.members_of(kind)
	for group: int in groups:
		if group > 0 and not still.has(group):
			map.remove_group(kind, group)


static func _rebuild_side(map: MapData, ids: Array, cell_size: float, rng: RandomNumberGenerator) -> Array[int]:
	var cells := cells_of(map, ids)
	var before := map.pixels()
	var parts := split(map, cells, cell_size, rng)
	# How many pixels each new piece took from which old province.
	var created: Array[int] = []
	var overlaps := {}
	var source_of := {}
	var heirs := {}
	for part in parts:
		var overlap := {}
		for i in part:
			overlap[before[i]] = overlap.get(before[i], 0) + 1
		var main := 0
		for old: int in overlap:
			if overlap[old] > overlap.get(main, 0):
				main = old
		var id := map.add_province(map.provinces[main]["terrain"])
		created.append(id)
		overlaps[id] = overlap
		source_of[id] = main
		for old: int in overlap:
			if not heirs.has(old) or overlap[old] > overlaps[heirs[old]][old]:
				heirs[old] = id
	var used := _used_names(map)
	var shared := map.shared_keys()
	for records in map._all_versions("provinces"):
		var live := is_same(records, map.provinces)
		for id in created:
			var main: int = source_of[id]
			if not records.has(main):
				continue
			var fresh: Dictionary = records[main].duplicate(true)
			if heirs[main] != id:
				if live:
					var culture: String = map.countries.get(map.country_of(main), {}).get("culture", "fantasy")
					fresh["name"] = Names.place_name(culture, rng, used)
					fresh["color"] = map.provinces[id]["color"]
				else:
					fresh["name"] = map.provinces[id]["name"]
			for key: String in shared:
				fresh["data"].erase(key)
			records[id] = fresh
		for key: String in shared:
			for old: int in ids:
				if not records.has(old) or not heirs.has(old):
					continue
				var amount := MapData._read_amount(records[old], key)
				var left := amount
				for id in created:
					if amount != 0.0 and overlaps[id].has(old) and heirs[old] != id:
						var share := floorf(amount * overlaps[id][old] / map.stats[old]["area"])
						MapData._write_amount(records[id], key, MapData._read_amount(records[id], key) + share)
						left -= share
				if amount != 0.0:
					MapData._write_amount(records[heirs[old]], key, MapData._read_amount(records[heirs[old]], key) + left)
	var old_rivers := map.rivers.duplicate()
	for k in parts.size():
		map.put(parts[k], created[k])
	map.analyze()
	# A river goes on along the new borders that fall where the old border was.
	for id in created:
		for other: int in map.neighbors_of(id):
			var key := MapData.border_key(source_of[id], source_of.get(other, other))
			if source_of[id] != source_of.get(other, other) and old_rivers.has(key):
				map.rivers[MapData.border_key(id, other)] = true
	return created


## Gathers the provinces into new records of about per_group in an upper layer.
## Owners further up do not change.
static func regroup(map: MapData, ids: Array, per_group: int, rng: RandomNumberGenerator) -> void:
	var kind := map.layer_above("province")
	if kind.is_empty() or ids.is_empty():
		return
	var above := map.layer_above(kind)
	var buckets := {}
	for id: int in ids:
		var parent: int = map._climb(above, id, false) if above else 0
		buckets.get_or_add(parent, {})[id] = {"center": map.center_of(id), "neighbors": map.neighbors_of(id)}
	var used := _used_names(map)
	for parent: int in buckets:
		var nodes: Dictionary = buckets[parent]
		var culture: String = map.records_of(above).get(parent, {}).get("culture", "fantasy") if above else "fantasy"
		for members: Array in Generator._grow(nodes, maxi(1, roundi(float(nodes.size()) / per_group)), rng):
			var group := map.add_group(kind, Names.place_name(culture, rng, used), parent)
			for id: int in members:
				map.provinces[id][kind] = group


# --- Copy and paste -----------------------------------------------------------

## Packs the given provinces with their owners, rivers, sites and the definitions they need.
static func copy(map: MapData, ids: Array) -> Dictionary:
	var area := Rect2i()
	var chosen := {}
	for id: int in ids:
		if map.stats.has(id):
			chosen[id] = map.provinces[id].duplicate(true)
			area = map.stats[id]["rect"] if not area.has_area() else area.merge(map.stats[id]["rect"])
	if chosen.is_empty():
		return {}
	var pixels := map.pixels()
	var local := PackedInt32Array()
	local.resize(area.size.x * area.size.y)
	var image := Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_RGBA8)
	for y in area.size.y:
		for x in area.size.x:
			var id := pixels[(area.position.y + y) * map.size.x + area.position.x + x]
			if chosen.has(id):
				local[y * area.size.x + x] = id
				image.set_pixel(x, y, map.terrains[chosen[id]["terrain"]]["color"].lightened(0.06 * (1.0 + sin(id * 2.4))))
	var clip := {"size": area.size, "pixels": local, "provinces": chosen, "image": ImageTexture.create_from_image(image), "groups": {}, "rivers": {}, "sites": [], "straits": []}
	for kind: String in map.upper_layers():
		clip["groups"][kind] = map.records_of(kind).duplicate(true)
	for key: int in map.rivers:
		if chosen.has(key >> 24) and chosen.has(key & 0xFFFFFF):
			clip["rivers"][key] = true
	for site: int in map.sites:
		if chosen.has(map.site_province(site)):
			var record: Dictionary = map.sites[site].duplicate(true)
			record["pos"] -= Vector2(area.position)
			clip["sites"].append(record)
	for strait: PackedVector2Array in map.straits:
		if chosen.has(map.province_at(strait[0])) and chosen.has(map.province_at(strait[1])):
			clip["straits"].append(PackedVector2Array([strait[0] - Vector2(area.position), strait[1] - Vector2(area.position)]))
	for part: String in CLIP_PARTS:
		clip[part] = map.get(part).duplicate(true)
	return clip


## Places the pack with its middle at center. If over_land is off it does not touch existing land;
## it never touches locked provinces. Returns the numbers of the new provinces.
static func paste(map: MapData, clip: Dictionary, center: Vector2, angle: float, flip: bool, over_land: bool, with_owners: bool) -> Array[int]:
	var created: Array[int] = []
	var size: Vector2i = clip["size"]
	var half := Vector2(size) * 0.5
	var reach := Vector2(absf(cos(angle)) * half.x + absf(sin(angle)) * half.y, absf(sin(angle)) * half.x + absf(cos(angle)) * half.y)
	var area := Rect2i(Vector2i((center - reach).floor()), Vector2i((reach * 2.0).ceil()) + Vector2i.ONE).intersection(Rect2i(Vector2i.ZERO, map.size))
	var pixels := map.pixels()
	var local: PackedInt32Array = clip["pixels"]
	var cells := {}
	var touched := {}
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var from := (Vector2(x + 0.5, y + 0.5) - center).rotated(-angle)
			if flip:
				from.x = -from.x
			var at := Vector2i((from + half).floor())
			if at.x < 0 or at.y < 0 or at.x >= size.x or at.y >= size.y:
				continue
			var source := local[at.y * size.x + at.x]
			if source == 0:
				continue
			var i := y * map.size.x + x
			var target := pixels[i]
			if map.locked.has(target) or (not over_land and target > 0 and not map.is_water(target)):
				continue
			cells.get_or_add(source, []).append(i)
			touched[target] = true
	touched.erase(0)
	if cells.is_empty():
		return created
	_bring_definitions(map, clip, cells.keys())
	var used := _used_names(map)
	var twins := {}
	var owners := {}
	var second := map.layer_above("province")
	for source: int in cells:
		var record: Dictionary = clip["provinces"][source].duplicate(true)
		var id := map.add_province(record["terrain"])
		twins[source] = id
		created.append(id)
		for key in ["color", "data"]:
			map.provinces[id][key] = record[key]
		map.provinces[id]["name"] = _free_name(record["name"], used)
		if second and with_owners and clip["groups"].has(second):
			map.provinces[id][second] = _bring_owner(map, clip, second, record.get(second, 0), owners, used)
		map.put(PackedInt32Array(cells[source]), id)
	map.analyze()
	for key: int in clip["rivers"]:
		if twins.has(key >> 24) and twins.has(key & 0xFFFFFF):
			map.rivers[MapData.border_key(twins[key >> 24], twins[key & 0xFFFFFF])] = true
	var place := func(point: Vector2) -> Vector2:
		var moved := point - half
		if flip:
			moved.x = -moved.x
		return moved.rotated(angle) + center
	for site: Dictionary in clip["sites"]:
		var pos: Vector2 = place.call(site["pos"])
		if map.province_at(pos) in created:
			var id := map.add_site(site["type"], pos, site["name"])
			map.sites[id]["data"] = site["data"].duplicate(true)
	for strait: PackedVector2Array in clip["straits"]:
		map.straits.append(PackedVector2Array([place.call(strait[0]), place.call(strait[1])]))
	heal(map, touched.keys() + created)
	return created


static func _free_name(title: String, used: Dictionary) -> String:
	var result := title
	while used.has(result):
		result += " II"
	used[result] = true
	return result


## The record one layer up is always copied; those further up attach to a record with the same name, or are created.
static func _bring_owner(map: MapData, clip: Dictionary, kind: String, id: int, owners: Dictionary, used: Dictionary) -> int:
	var source: Dictionary = clip["groups"].get(kind, {}).get(id, {})
	if source.is_empty():
		return 0
	var known: Dictionary = owners.get_or_add(kind, {})
	if known.has(id):
		return known[id]
	var records := map.records_of(kind)
	if map.layer_below(kind) != "province":
		for other: int in records:
			if records[other]["name"] == source["name"]:
				known[id] = other
				return other
	var above := map.layer_above(kind)
	var parent := _bring_owner(map, clip, above, source.get(above, 0), owners, used) if above else 0
	var made := map.add_group(kind, _free_name(source["name"], used), parent)
	records[made]["data"] = source["data"].duplicate(true)
	if source.has("culture"):
		records[made]["culture"] = source["culture"]
		records[made]["color"] = source["color"]
	known[id] = made
	return made


## Adds the definitions a piece from another map uses that are missing here.
static func _bring_definitions(map: MapData, clip: Dictionary, sources: Array) -> void:
	var needed := {"motifs": {}, "terrains": {}, "resources": {}, "fields": {}, "site_types": {}}
	for source: int in sources:
		var record: Dictionary = clip["provinces"][source]
		needed["terrains"][record["terrain"]] = true
		for part: String in ["motif", "motif2"]:
			needed["motifs"][MapData.look(clip["terrains"][record["terrain"]], part)] = true
		for key: Variant in record["data"]:
			needed["resources"][key] = true
			needed["fields"][key] = true
	for site: Dictionary in clip["sites"]:
		needed["site_types"][site["type"]] = true
	for part: String in CLIP_PARTS:
		for key: Variant in needed[part]:
			if part in ["resources", "fields"] and (map.resources.has(key) or map.fields.has(key)):
				continue
			if clip[part].has(key) and not map.get(part).has(key):
				map.get(part)[key] = clip[part][key].duplicate(true)
