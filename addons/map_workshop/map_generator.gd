@tool
extends RefCounted
## Generates a random world and imports maps from other formats.

const MapData = preload("map_data.gd")
const Names = preload("map_names.gd")


## options: size, seed, water (0-1), province_size (pixels), per_state, countries, islands (0-1)
static func generate(options: Dictionary) -> MapData:
	var size: Vector2i = options["size"]
	var rng := RandomNumberGenerator.new()
	rng.seed = options["seed"]
	var width := size.x
	var count := width * size.y
	var map := MapData.new()

	# 1. Height and water level
	var scale := 1.0 / maxf(size.x, size.y)
	var height := _noise_bytes(size, rng.randi(), lerpf(2.2, 5.5, options["islands"]) * scale, 6)
	var edge_margin := minf(size.x, size.y) * 0.16
	var histogram := PackedInt32Array()
	histogram.resize(256)
	for y in size.y:
		for x in width:
			var border := minf(minf(x, width - 1 - x), minf(y, size.y - 1 - y))
			var value := int(height[y * width + x] * lerpf(0.45, 1.0, smoothstep(0.0, edge_margin, border)))
			height[y * width + x] = value
			histogram[value] += 1
	var sea_level := 0
	var below := 0
	while sea_level < 255 and below < count * float(options["water"]):
		below += histogram[sea_level]
		sea_level += 1

	# 2. Warped Voronoi cells; sea cells are larger
	var pixels := PackedInt32Array()
	pixels.resize(count)
	var warp_x := _noise_bytes(size, rng.randi(), 0.035, 3)
	var warp_y := _noise_bytes(size, rng.randi(), 0.035, 3)
	var land_cell: float = options["province_size"]
	var sea_cell := land_cell * 2.2
	var land := _seed_grid(size, land_cell, rng, 1)
	var sea := _seed_grid(size, sea_cell, rng, land["points"].size() + 1)
	var strength := land_cell * 1.1 / 255.0
	for y in size.y:
		for x in width:
			var i := y * width + x
			var grid := land if height[i] >= sea_level else sea
			var warped := Vector2(x + (warp_x[i] - 127.5) * strength, y + (warp_y[i] - 127.5) * strength)
			var cell: float = grid["cell"]
			var columns: int = grid["columns"]
			var points: PackedVector2Array = grid["points"]
			var cx := clampi(int(warped.x / cell) + 1, 1, columns - 2)
			var cy := clampi(int(warped.y / cell) + 1, 1, int(grid["rows"]) - 2)
			var best := INF
			var best_index := 0
			for gy in range(cy - 1, cy + 2):
				for index in range(gy * columns + cx - 1, gy * columns + cx + 2):
					var distance := warped.distance_squared_to(points[index])
					if distance < best:
						best = distance
						best_index = index
			pixels[i] = best_index + int(grid["first_id"])
	# The new province of a merged piece may be merged again later; repeat until no crumbs are left.
	for attempt in 4:
		if not _tidy(pixels, size, int(sea["first_id"]), int(land_cell * land_cell * 0.22)):
			break

	# 3. Number them in order starting from 1
	var remap := {}
	var sea_first: int = sea["first_id"]
	for i in count:
		var old := pixels[i]
		if not remap.has(old):
			remap[old] = map.add_province("plains" if old < sea_first else "ocean")
		pixels[i] = remap[old]
	map.set_pixels(size, pixels)

	_assign_terrain(map, height, sea_level, rng)
	_assign_groups(map, options, rng)
	_assign_names(map, rng)
	add_rivers(map, options.get("rivers", 0.5), rng)
	return map


static func _noise_bytes(size: Vector2i, noise_seed: int, frequency: float, octaves: int) -> PackedByteArray:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed & 0x7FFFFFFF
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	var image := noise.get_image(size.x, size.y)
	image.convert(Image.FORMAT_L8)
	return image.get_data()


static func _seed_grid(size: Vector2i, cell: float, rng: RandomNumberGenerator, first_id: int) -> Dictionary:
	var columns := ceili(size.x / cell) + 3
	var rows := ceili(size.y / cell) + 3
	var points := PackedVector2Array()
	for y in rows:
		for x in columns:
			points.append(Vector2(x - 1 + rng.randf_range(0.12, 0.88), y - 1 + rng.randf_range(0.12, 0.88)) * cell)
	return {"cell": cell, "columns": columns, "rows": rows, "points": points, "first_id": first_id}


## Merges separate crumbs and very small provinces into the neighbor with the longest shared border.
## Returns true if something changed.
static func _tidy(pixels: PackedInt32Array, size: Vector2i, sea_first: int, min_area: int) -> bool:
	var width := size.x
	var total := pixels.size()
	var part_of := PackedInt32Array()
	part_of.resize(total)
	part_of.fill(-1)
	var parts: Array[PackedInt32Array] = []
	var largest := {}
	for start in total:
		if part_of[start] >= 0:
			continue
		var id := pixels[start]
		var index := parts.size()
		var members := PackedInt32Array([start])
		part_of[start] = index
		var head := 0
		while head < members.size():
			var i := members[head]
			head += 1
			var x := i % width
			if x > 0 and part_of[i - 1] < 0 and pixels[i - 1] == id:
				part_of[i - 1] = index
				members.append(i - 1)
			if x < width - 1 and part_of[i + 1] < 0 and pixels[i + 1] == id:
				part_of[i + 1] = index
				members.append(i + 1)
			if i >= width and part_of[i - width] < 0 and pixels[i - width] == id:
				part_of[i - width] = index
				members.append(i - width)
			if i < total - width and part_of[i + width] < 0 and pixels[i + width] == id:
				part_of[i + width] = index
				members.append(i + width)
		parts.append(members)
		if not largest.has(id) or parts[largest[id]].size() < members.size():
			largest[id] = index
	var changed := false
	var next_sea := sea_first
	for id: int in largest:
		next_sea = maxi(next_sea, id + 1)
	var order := range(parts.size())
	order.sort_custom(func(a: int, b: int) -> bool: return parts[a].size() < parts[b].size())
	for index: int in order:
		var members := parts[index]
		var id := pixels[members[0]]
		if largest.get(id) == index and members.size() >= min_area:
			continue
		var contacts := {}
		var others := {}
		for i in members:
			var x := i % width
			for side: int in [i - 1 if x > 0 else i, i + 1 if x < width - 1 else i, i - width if i >= width else i, i + width if i < total - width else i]:
				var other := pixels[side]
				if other == id:
					continue
				var same_kind := (other < sea_first) == (id < sea_first)
				var counts := contacts if same_kind else others
				counts[other] = counts.get(other, 0) + 1
		# Merge ponds and islets of a few pixels into their surroundings.
		if contacts.is_empty() and members.size() < 40:
			contacts = others
		var target := 0
		for other: int in contacts:
			if target == 0 or contacts[other] > contacts[target]:
				target = other
		if target > 0:
			changed = true
			for i in members:
				pixels[i] = target
		elif id >= sea_first and largest.get(id) != index:
			# Water cut off from the sea becomes a lake of its own.
			for i in members:
				pixels[i] = next_sea
			next_sea += 1
	return changed


static func _assign_terrain(map: MapData, height: PackedByteArray, sea_level: int, rng: RandomNumberGenerator) -> void:
	var moisture := FastNoiseLite.new()
	moisture.seed = rng.randi() & 0x7FFFFFFF
	moisture.frequency = 3.2 / maxf(map.size.x, map.size.y)
	var ranked: Array[int] = []
	var elevation := {}
	for id: int in map.provinces:
		if not map.is_water(id):
			var center := Vector2i(map.center_of(id))
			elevation[id] = height[center.y * map.size.x + center.x] + rng.randf_range(-9.0, 9.0)
			ranked.append(id)
	ranked.sort_custom(func(a: int, b: int) -> bool: return elevation[a] < elevation[b])
	for rank in ranked.size():
		var id := ranked[rank]
		var high := float(rank) / ranked.size()
		var center := map.center_of(id)
		var warmth := center.y / map.size.y + rng.randf_range(-0.04, 0.04)
		var wet := moisture.get_noise_2dv(center) + rng.randf_range(-0.08, 0.08)
		var terrain := "plains"
		if high > 0.88:
			terrain = "mountain"
		elif warmth < 0.13:
			terrain = "snow"
		elif high > 0.72:
			terrain = "hills"
		elif warmth > 0.62 and wet < -0.06:
			terrain = "desert"
		elif warmth > 0.68 and wet > 0.14:
			terrain = "jungle"
		elif wet > 0.1:
			terrain = "marsh" if high < 0.2 and wet > 0.24 else "forest"
		elif rng.randf() < 0.03:
			terrain = "urban"
		map.provinces[id]["terrain"] = terrain

	# Water not connected to the map edge is a lake.
	var open := {}
	var queue: Array[int] = []
	for id: int in map.provinces:
		var area: Rect2i = map.stats[id]["rect"]
		if map.is_water(id) and (area.position.x == 0 or area.position.y == 0 or area.end.x == map.size.x or area.end.y == map.size.y):
			open[id] = true
			queue.append(id)
	while not queue.is_empty():
		for other: int in map.neighbors_of(queue.pop_back()):
			if map.is_water(other) and not open.has(other):
				open[other] = true
				queue.append(other)
	for id: int in map.provinces:
		if map.is_water(id) and not open.has(id):
			map.provinces[id]["terrain"] = "lake"


static func _assign_groups(map: MapData, options: Dictionary, rng: RandomNumberGenerator) -> void:
	var land := {}
	for id: int in map.provinces:
		if not map.is_water(id):
			land[id] = {"center": map.center_of(id), "neighbors": map.neighbors_of(id)}
	if land.is_empty():
		return
	var state_groups := _grow(land, maxi(1, roundi(float(land.size()) / int(options["per_state"]))), rng)
	var state_nodes := {}
	for group: Array in state_groups:
		var state := map.add_state()
		var center := Vector2.ZERO
		for id: int in group:
			map.provinces[id]["state"] = state
			center += map.center_of(id)
		state_nodes[state] = {"center": center / group.size(), "neighbors": []}
	for id: int in land:
		for other: int in map.neighbors_of(id):
			var mine := map.state_of(id)
			var theirs := map.state_of(other)
			if theirs > 0 and mine != theirs and theirs not in state_nodes[mine]["neighbors"]:
				state_nodes[mine]["neighbors"].append(theirs)
	for group: Array in _grow(state_nodes, mini(state_nodes.size(), int(options["countries"])), rng):
		var country := map.add_country()
		for state: int in group:
			map.states[state]["country"] = country


## Divides the neighbor graph into connected groups of similar size.
static func _grow(nodes: Dictionary, amount: int, rng: RandomNumberGenerator) -> Array:
	var groups: Array = []
	var owner := {}
	if amount < 1:
		return groups
	var keys := nodes.keys()
	for i in amount:
		# Of a few candidates, pick the one farthest from the existing centers.
		var best: int = -1
		var best_distance := -1.0
		for attempt in 14:
			var candidate: int = keys[rng.randi() % keys.size()]
			if owner.has(candidate):
				continue
			var distance := INF
			for group: Array in groups:
				distance = minf(distance, nodes[candidate]["center"].distance_squared_to(nodes[group[0]]["center"]))
			if distance > best_distance:
				best_distance = distance
				best = candidate
		if best >= 0:
			owner[best] = groups.size()
			groups.append([best])
	var active := range(groups.size())
	while not active.is_empty():
		var smallest: int = active[0]
		for index: int in active:
			if groups[index].size() < groups[smallest].size():
				smallest = index
		var root: Vector2 = nodes[groups[smallest][0]]["center"]
		var pick := -1
		var pick_distance := INF
		for member: int in groups[smallest]:
			for other: int in nodes[member]["neighbors"]:
				if nodes.has(other) and not owner.has(other):
					var distance: float = nodes[other]["center"].distance_squared_to(root)
					if distance < pick_distance:
						pick_distance = distance
						pick = other
		if pick < 0:
			active.erase(smallest)
		else:
			owner[pick] = smallest
			groups[smallest].append(pick)
	# Islands: attach to the nearest group.
	for id: int in keys:
		if owner.has(id):
			continue
		var nearest := -1
		var nearest_distance := INF
		for other: int in owner:
			var distance: float = nodes[id]["center"].distance_squared_to(nodes[other]["center"])
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = owner[other]
		groups[nearest].append(id)
	return groups


static func _assign_names(map: MapData, rng: RandomNumberGenerator) -> void:
	var used := {}
	var cultures := Names.CULTURES.keys()
	for i in range(cultures.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swapped: String = cultures[i]
		cultures[i] = cultures[j]
		cultures[j] = swapped
	var turn := 0
	for country: Dictionary in map.countries.values():
		country["culture"] = cultures[turn % cultures.size()]
		country["name"] = Names.country_name(country["culture"], rng, used)
		turn += 1
	for state: Dictionary in map.states.values():
		state["name"] = Names.place_name(map.countries.get(state["country"], {}).get("culture", ""), rng, used)
	for id: int in map.provinces:
		var culture: String = map.countries.get(map.country_of(id), {}).get("culture", "")
		var title := Names.place_name(culture, rng, used)
		if map.is_water(id):
			title = ("Lake %s" if map.provinces[id]["terrain"] == "lake" else "Sea of %s") % title
		map.provinces[id]["name"] = title


## Adds rivers that follow province borders from the mountains to the sea. density: 0-1. Returns the number of rivers added.
static func add_rivers(map: MapData, density: float, rng: RandomNumberGenerator) -> int:
	# Corners where three provinces meet are nodes, borders joining two corners are edges.
	var pixels := map.pixels()
	var width := map.size.x
	var corners: Array[Dictionary] = []
	var on_border := {}
	var seen := {}
	for y in map.size.y - 1:
		for x in width - 1:
			var i := y * width + x
			var a := pixels[i]
			var b := pixels[i + 1]
			var c := pixels[i + width]
			var e := pixels[i + width + 1]
			if (a == b and c == e) or (a == c and b == e):
				continue
			var ids := {a: true, b: true, c: true, e: true}
			if ids.size() < 3 or ids.has(0):
				continue
			var sorted := ids.keys()
			sorted.sort()
			var duplicate := false
			for other: Vector2 in seen.get(sorted, []):
				duplicate = duplicate or other.distance_to(Vector2(x, y)) < 4.0
			if duplicate:
				continue
			seen.get_or_add(sorted, []).append(Vector2(x, y))
			for first in sorted.size():
				for second in range(first + 1, sorted.size()):
					on_border.get_or_add(MapData.border_key(sorted[first], sorted[second]), []).append(corners.size())
			corners.append({"ids": sorted, "links": {}, "depth": -1, "down": -1, "border": 0})
	for key: int in on_border:
		var ends: Array = on_border[key]
		if ends.size() == 2 and map.can_have_river(key >> 24, key & 0xFFFFFF):
			corners[ends[0]]["links"][ends[1]] = key
			corners[ends[1]]["links"][ends[0]] = key
	var queue: Array[int] = []
	for i in corners.size():
		if corners[i]["ids"].any(func(id: int) -> bool: return map.is_water(id)):
			corners[i]["depth"] = 0
			queue.append(i)
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		for next: int in corners[current]["links"]:
			if corners[next]["depth"] < 0:
				corners[next]["depth"] = corners[current]["depth"] + 1
				corners[next]["down"] = current
				corners[next]["border"] = corners[current]["links"][next]
				queue.append(next)
	var springs: Array[int] = []
	var land := 0
	for id: int in map.provinces:
		if not map.is_water(id):
			land += 1
	for i in corners.size():
		if corners[i]["depth"] >= 3 and corners[i]["ids"].any(func(id: int) -> bool: return MapData.look(map.terrains[map.provinces[id]["terrain"]], "relief") >= 0.5):
			springs.append(i)
	var wanted := roundi(land * density / 12.0)
	var made := 0
	while made < wanted and not springs.is_empty():
		var pick := rng.randi_range(0, springs.size() - 1)
		var current := springs[pick]
		springs.remove_at(pick)
		if map.rivers.has(corners[current]["border"]):
			continue
		while corners[current]["down"] >= 0:
			map.rivers[corners[current]["border"]] = true
			current = corners[current]["down"]
		made += 1
	return made


## Turns a picture into a map, counting each color as a province. Transparent pixels stay empty.
## Returns an error text if it fails.
static func from_image(image: Image) -> Variant:
	if image.is_compressed() and image.decompress() != OK:
		return "The picture could not be opened."
	image.convert(Image.FORMAT_RGBA8)
	var largest := maxi(image.get_width(), image.get_height())
	if largest > MapData.MAX_SIZE:
		var ratio := float(MapData.MAX_SIZE) / largest
		image.resize(maxi(1, int(image.get_width() * ratio)), maxi(1, int(image.get_height() * ratio)), Image.INTERPOLATE_NEAREST)
	var map := MapData.new()
	var source := image.get_data().to_int32_array()
	var pixels := PackedInt32Array()
	pixels.resize(source.size())
	var lookup := {}
	for i in source.size():
		var value := source[i]
		if (value >> 24) & 255 < 128:
			continue
		if not lookup.has(value):
			if lookup.size() >= 8000:
				return "The picture has more than 8000 colors. Each province must be a single flat color (anti-aliasing off)."
			var id := map.add_province()
			map.provinces[id]["color"] = Color8(value & 255, (value >> 8) & 255, (value >> 16) & 255)
			lookup[value] = id
		pixels[i] = lookup[value]
	map.set_pixels(image.get_size(), pixels)
	return map


## Converts a JSON map of the province_editor plugin (version 1).
static func from_polygon_json(text: String) -> Variant:
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary or not parsed.get("points") is Array or not parsed.get("provinces") is Array:
		return "This JSON is not a province map."
	var points := PackedVector2Array()
	for pair: Variant in parsed["points"]:
		if not pair is Array or pair.size() != 2:
			return "A point on the map is broken."
		points.append(Vector2(float(pair[0]), float(pair[1])))
	if points.is_empty():
		return "The map has no points."
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var ratio := 900.0 / maxf(maxf(bounds.size.x, bounds.size.y), 1.0)
	var margin := Vector2(30, 30)
	var map := MapData.new()
	map.create_blank(Vector2i(bounds.size * ratio + margin * 2.0))
	var distance: Variant = parsed.get("km_per_unit", 1.0)
	map.km_per_pixel = (float(distance) if distance is float or distance is int else 1.0) / ratio

	var country_ids := {}
	var state_ids := {}
	var old_countries: Variant = parsed.get("countries")
	if old_countries is Dictionary:
		for key: String in old_countries:
			country_ids[key] = map.add_country(str(old_countries[key].get("name", key)))
			_copy_color(old_countries[key], map.countries[country_ids[key]])
	var old_states: Variant = parsed.get("states")
	if old_states is Dictionary:
		for key: String in old_states:
			state_ids[key] = map.add_state(str(old_states[key].get("name", key)), country_ids.get(old_states[key].get("country_id"), 0))
			_copy_color(old_states[key], map.states[state_ids[key]])
	var renamed := {"lakes": "lake"}
	for region: Variant in parsed["provinces"]:
		if not region is Dictionary or not region.get("vertices") is Array:
			return "A province on the map is broken."
		var details: Dictionary = region["data"] if region.get("data") is Dictionary else {}
		var terrain := str(details.get("terrain_type", ""))
		terrain = renamed.get(terrain, terrain)
		if details.get("type") == "sea" and terrain != "lake":
			terrain = "ocean"
		if not map.terrains.has(terrain):
			terrain = "plains"
		var id := map.add_province(terrain, state_ids.get(details.get("state_id"), 0))
		map.provinces[id]["name"] = str(region.get("name", "Province %d" % id))
		_copy_color(region, map.provinces[id])
		var polygon := PackedVector2Array()
		for index: Variant in region["vertices"]:
			if int(index) < 0 or int(index) >= points.size():
				return "A province on the map is broken."
			polygon.append((points[int(index)] - bounds.position) * ratio + margin)
		map.fill_polygon(polygon, id, {})
	map.analyze()
	map.prune()
	return map


static func _copy_color(from: Dictionary, to: Dictionary) -> void:
	var color := str(from.get("color", ""))
	if Color.html_is_valid(color):
		to["color"] = Color(color)
