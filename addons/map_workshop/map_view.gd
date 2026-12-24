@tool
class_name ProvinceMapView
extends Node2D
## Node that draws a ProvinceMapData. Add it to your game scene and drag the map to `map`.

signal province_clicked(id: int, button: MouseButton)
## A site (city, castle...) was clicked. province_clicked is emitted after it too.
signal site_clicked(site: int, button: MouseButton)
## The mouse moved over another province (0 = outside the map).
signal province_hovered(id: int)
signal texture_changed
signal info_refreshed

enum Mode { TERRAIN, PROVINCE, STATE, COUNTRY, RESOURCE, REALM, FIELD, LAYER }
enum Fog { CLEAR, EXPLORED, UNKNOWN }

const MapData = preload("map_data.gd")
const MapShader = preload("map.gdshader")
const MapSprites = preload("map_sprites.gd")
const UNASSIGNED := Color("#8d8a84")
const EMPTY := Color("#77756f")

@export var map: MapData:
	set(value):
		if map:
			map.pixels_changed.disconnect(refresh_pixels)
			map.info_changed.disconnect(refresh_info)
		map = value
		_owners.clear()
		_conquests.clear()
		_explored.clear()
		_visible_now.clear()
		if map:
			map.pixels_changed.connect(refresh_pixels)
			map.info_changed.connect(refresh_info)
		refresh()
@export var mode := Mode.COUNTRY:
	set(value):
		mode = value
		refresh_info()
## Resource shown in the RESOURCE view ("chromium"). The first resource if empty.
@export var resource_key := "":
	set(value):
		resource_key = value
		refresh_info()
## In the resource view, show state totals instead of single provinces.
@export var resource_by_state := false:
	set(value):
		resource_by_state = value
		refresh_info()
## Key of the added layer shown in the LAYER view.
@export var layer_key := "":
	set(value):
		layer_key = value
		refresh_info()
## Custom field shown in the FIELD view ("religion"). The first field if empty.
@export var field_key := "":
	set(value):
		field_key = value
		refresh_info()
@export var show_sites := true:
	set(value):
		show_sites = value
		_redraw_routes()
## Show the pictures added to terrains (trees, bushes...). Always hidden in the resource and data views.
@export var show_sprites := true:
	set(value):
		show_sprites = value
		_place_sprites()
@export var show_labels := true:
	set(value):
		show_labels = value
		if _labels:
			_labels.queue_redraw()
@export_range(0.0, 1.0) var relief := 1.0:
	set(value):
		relief = value
		_material.set_shader_parameter("relief", value)
## Theme shown instead of the map's own ("parchment"). The map's own if empty.
@export var theme_key := "":
	set(value):
		theme_key = value
		refresh_info()
## Names of countries, states and the like bend to the shape of the region.
@export var curved_names := true:
	set(value):
		curved_names = value
		refresh_info()
## How long the new color spreads when a province changes hands (seconds). 0: no animation.
@export_range(0.0, 5.0) var conquest_time := 0.9
## Fog of war. After turning it on, tell the visible provinces with set_visible_provinces.
@export var fog_enabled := false:
	set(value):
		fog_enabled = value
		refresh_info()
## If off, it does not listen to mouse events.
@export var interactive := true
@export var label_font: Font

var hovered := 0:
	set(value):
		hovered = value
		_material.set_shader_parameter("hovered", value)

var _material := ShaderMaterial.new()
var _labels: Node2D
var _sprites: MapSprites
## Sites. Added in front so that they stay below the child nodes (armies).
var _routes: Node2D
var _site_boxes := {}
var _terrain_codes := {}
var _pattern_images := [0]
var _ground_images := [0]
var _field_low := 0.0
## Text line of a province group; kept until the shapes change.
var _curves := {}
var _samples := {}
var _field_high := 0.0
var _id_texture: ImageTexture
var _selection := {}
var _label_items: Array[Dictionary] = []
var _label_zoom := 0.0
var _owners := {}
var _conquests: Array[Dictionary] = []
var _resource_peak := 0.0
var _state_totals := {}
var _icons := {}
var _visible_now := {}
var _explored := {}


func _init() -> void:
	_material.shader = MapShader
	material = _material
	_sprites = MapSprites.new()
	add_child(_sprites, false, Node.INTERNAL_MODE_FRONT)
	_routes = Node2D.new()
	_routes.draw.connect(_draw_routes)
	add_child(_routes, false, Node.INTERNAL_MODE_FRONT)
	_labels = Node2D.new()
	_labels.draw.connect(_draw_labels)
	add_child(_labels, false, Node.INTERNAL_MODE_BACK)



func _process(delta: float) -> void:
	# Texts keep a constant size on screen; they are drawn again when the zoom changes.
	if not is_equal_approx(_label_zoom, _screen_zoom()):
		_redraw_routes()
	if not _conquests.is_empty():
		_advance_conquests(delta)
	if _sprites_shown():
		_sprites.work(6)
		_sprites.set_zoom(_screen_zoom())


func _unhandled_input(event: InputEvent) -> void:
	if not interactive or map == null or Engine.is_editor_hint():
		return
	if event is InputEventMouseMotion:
		var id := map.province_at(make_input_local(event).position)
		if id != hovered:
			hovered = id
			province_hovered.emit(id)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var id := map.province_at(make_input_local(event).position)
		var site := site_at(make_input_local(event).position)
		if site > 0:
			site_clicked.emit(site, event.button_index)
		if id > 0:
			province_clicked.emit(id, event.button_index)


## Provinces highlighted with a golden frame.
func set_selection(ids: Array) -> void:
	_selection.clear()
	for id: int in ids:
		_selection[id] = true
	_update_colors()


## Provinces seen right now. Ones seen earlier stay faded as "explored".
func set_visible_provinces(ids: Array) -> void:
	_visible_now.clear()
	for id: int in ids:
		_visible_now[id] = true
		_explored[id] = true
	if fog_enabled:
		refresh_info()


## Forgets the explored provinces (or restores them from a save).
func set_explored_provinces(ids: Array) -> void:
	_explored.clear()
	for id: int in ids:
		_explored[id] = true
	refresh_info()


func explored_provinces() -> Array:
	return _explored.keys()


func fog_of(id: int) -> Fog:
	if not fog_enabled or _visible_now.has(id):
		return Fog.CLEAR
	return Fog.EXPLORED if _explored.has(id) else Fog.UNKNOWN


func is_province_visible(id: int) -> bool:
	return fog_of(id) == Fog.CLEAR


func _sprites_shown() -> bool:
	return show_sprites and map != null and mode not in [Mode.RESOURCE, Mode.FIELD]


func _place_sprites() -> void:
	if _sprites and not _sprites_shown():
		_sprites.hide()


## Places all scattered pictures at once. If not called, it is spread over a few frames.
func finish_sprites() -> void:
	_sprites.work()
	if _sprites_shown():
		_sprites.set_zoom(_screen_zoom())


## Reads the picture files again when they change.
func reload_sprites() -> void:
	_sprites.reload()
	_ground_images = [0]
	refresh_info()


func id_texture() -> Texture2D:
	return _id_texture


func refresh() -> void:
	refresh_pixels()
	refresh_info()


func refresh_pixels() -> void:
	_curves.clear()
	_samples.clear()
	if map == null or not map.is_valid():
		_id_texture = null
		_sprites.refresh_pixels()
		queue_redraw()
		return
	var image := map.make_texture_image()
	if _id_texture and Vector2i(_id_texture.get_size()) == map.size:
		_id_texture.update(image)
	else:
		_id_texture = ImageTexture.create_from_image(image)
		_material.set_shader_parameter("id_tex", _id_texture)
		texture_changed.emit()
	_sprites.refresh_pixels()
	queue_redraw()


func refresh_info() -> void:
	if map == null:
		_label_items.clear()
		_labels.queue_redraw()
		return
	_track_owners()
	_send_theme()
	_resource_peak = 0.0
	_state_totals.clear()
	if mode == Mode.FIELD:
		_measure_field()
	if mode == Mode.RESOURCE:
		for id: int in map.provinces:
			var state := map.id_of(_sum_layer(), id)
			if resource_by_state and state > 0:
				_state_totals[state] = _state_totals.get(state, 0.0) + map.resource_amount(id, active_resource())
		for id: int in map.provinces:
			_resource_peak = maxf(_resource_peak, _shown_amount(id))
	_update_colors()
	_sprites.refresh_info(map, _terrain_codes)
	_place_sprites()
	_update_rivers()
	_collect_labels()
	_redraw_routes()
	info_refreshed.emit()


func _shown_amount(id: int) -> float:
	return _state_totals.get(map.id_of(_sum_layer(), id), map.resource_amount(id, active_resource()))


## Layer the resource totals are shown in: one above the smallest.
func _sum_layer() -> String:
	var above := map.layer_above("province")
	return above if above else "province"


## Record of the visible theme.
func active_theme() -> Dictionary:
	var key := theme_key if map and map.themes.has(theme_key) else (map.theme if map else "")
	var themes: Dictionary = map.themes if map and not map.themes.is_empty() else MapData.DEFAULT_THEMES
	return themes.get(key, themes.values()[0])


func _send_theme() -> void:
	var theme := active_theme()
	for key in ["saturation", "tint_amount", "stain", "relief", "sea_amount", "shore_amount", "hatch_amount"]:
		_material.set_shader_parameter("t_" + key, theme[key])
	for key in ["tint", "light", "sea", "shore", "hatch", "border", "river", "unknown"]:
		var color: Color = theme[key]
		_material.set_shader_parameter("t_" + key, Vector3(color.r, color.g, color.b))
	for key in ["t_saturation", "t_tint", "t_tint_amount", "t_light", "t_unknown"]:
		_sprites.shader_material.set_shader_parameter(key, _material.get_shader_parameter(key))


func _font() -> Font:
	if label_font:
		return label_font
	var file: String = active_theme()["font"]
	if file and not _icons.has(file) and ResourceLoader.exists(file):
		_icons[file] = load(file)
	return _icons[file] if _icons.get(file) is Font else ThemeDB.fallback_font


func active_resource() -> String:
	if map == null or map.resources.is_empty():
		return ""
	return resource_key if map.resources.has(resource_key) else map.resources.keys()[0]


func active_field() -> String:
	if map == null or map.fields.is_empty():
		return ""
	return field_key if map.fields.has(field_key) else map.fields.keys()[0]


## Icon of the resource; null if none.
func resource_icon(key: String) -> Texture2D:
	return _load_icon(map.resources.get(key, {}).get("icon", ""))


## Picture of the site type; null if none.
func site_icon(type: String) -> Texture2D:
	return _load_icon(map.site_types.get(type, {}).get("icon", ""))


func _load_icon(file: String) -> Texture2D:
	if file.is_empty():
		return null
	# A file not imported yet may be found later; keep only what was found.
	if not _icons.has(file) and ResourceLoader.exists(file):
		_icons[file] = load(file) as Texture2D
	return _icons.get(file)


## The site at that point of the map (0 if none).
func site_at(point: Vector2) -> int:
	var found := 0
	var best := INF
	for site: int in _site_boxes:
		var distance := point.distance_squared_to(_site_boxes[site].get_center())
		if map.sites.has(site) and _site_boxes[site].has_point(point) and distance < best:
			best = distance
			found = site
	return found


func _measure_field() -> void:
	_field_low = INF
	_field_high = -INF
	var key := active_field()
	if key.is_empty() or map.fields[key]["type"] != "number":
		return
	for id: int in map.provinces:
		var value: Variant = map.field_value(key, id)
		if value is int or value is float:
			_field_low = minf(_field_low, value)
			_field_high = maxf(_field_high, value)


## Map color of a field value.
func value_color(key: String, value: Variant) -> Color:
	var field: Dictionary = map.fields[key]
	match field["type"]:
		"list":
			return field["options"].get(value, {}).get("color", EMPTY)
		"flag":
			return field["color"] if value else Color("#4c4f55")
		"number":
			if not (value is int or value is float):
				return EMPTY
			var share: float = (value - _field_low) / (_field_high - _field_low) if _field_high > _field_low else 1.0
			return EMPTY.lerp(field["color"], 0.2 + 0.8 * clampf(share, 0.0, 1.0))
	return MapData.color_for(absi(hash(value)) % 997, 0.5, 0.75)


## Values of the active field on the map: [{text, color, count}], most to least. For numbers, the lowest and highest.
func legend() -> Array[Dictionary]:
	var key := active_field()
	var rows: Array[Dictionary] = []
	if key.is_empty():
		return rows
	if map.fields[key]["type"] == "number":
		if _field_high >= _field_low:
			for value in [_field_low, _field_high]:
				rows.append({"text": map.field_text(key, value), "color": value_color(key, value), "count": 0})
		return rows
	var found := {}
	for id: int in map.provinces:
		var value: Variant = map.field_value(key, id)
		if value != null:
			if not found.has(value):
				found[value] = {"text": map.field_text(key, value), "color": value_color(key, value), "count": 0}
			found[value]["count"] += 1
	rows.assign(found.values())
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["count"] > b["count"])
	return rows


## If country is given the province is painted as if it belonged to that country.
func fill_color(id: int, country := -1) -> Color:
	var province: Dictionary = map.provinces[id]
	var terrain: Color = map.terrains[province["terrain"]]["color"]
	# Neighboring equal terrains should differ slightly from each other.
	terrain = terrain.lightened(0.035 * (1.0 + sin(id * 2.4)))
	if mode == Mode.RESOURCE:
		var amount := _shown_amount(id)
		var empty := terrain if map.is_water(id) else EMPTY.lerp(terrain, 0.12)
		if amount <= 0.0:
			return empty
		# Even the smallest amount should be told apart from an empty province.
		return empty.lerp(map.resources[active_resource()]["color"], 0.35 + 0.65 * sqrt(amount / _resource_peak))
	if mode == Mode.FIELD:
		var key := active_field()
		var value: Variant = map.field_value(key, id) if key else null
		if value == null:
			return terrain if map.is_water(id) else EMPTY.lerp(terrain, 0.12)
		return value_color(key, value).lerp(terrain, 0.1)
	if mode == Mode.TERRAIN or map.is_water(id):
		return terrain
	var color := UNASSIGNED
	var kind := _layer_shown()
	var group := map.id_of(kind, id) if country < 0 else country
	var below := map.layer_below(kind)
	if map.records_of(kind).has(group):
		color = map.records_of(kind)[group]["color"]
	elif below and below != "province" and map.records_of(below).has(map.id_of(below, id)):
		# A place without an owner in this layer shows the faded color of the record below.
		color = UNASSIGNED.lerp(map.records_of(below)[map.id_of(below, id)]["color"], 0.25)
	return color.lerp(terrain, 0.18)


func _track_owners() -> void:
	var owners := {}
	for id: int in map.provinces:
		owners[id] = map.country_of(id)
	if conquest_time > 0.0 and mode == Mode.COUNTRY and not Engine.is_editor_hint():
		for id: int in owners:
			if _owners.has(id) and _owners[id] != owners[id] and not map.is_water(id) and _conquests.size() < 16:
				_start_conquest(id, _owners[id], owners[id])
	_owners = owners


func _start_conquest(id: int, old_owner: int, new_owner: int) -> void:
	# The color starts from the edge facing the conqueror's old land.
	var center := map.center_of(id)
	var origin := center
	for other: int in map.connections_of(id):
		if _owners.get(other, 0) == new_owner and not map.is_water(other):
			for step in range(1, 17):
				var point := center.lerp(map.center_of(other), step / 16.0)
				if map.province_at(point) != id:
					break
				origin = point
			break
	var area := Rect2(map.stats[id]["rect"])
	var reach := 0.0
	for corner: Vector2 in [area.position, area.end, Vector2(area.position.x, area.end.y), Vector2(area.end.x, area.position.y)]:
		reach = maxf(reach, origin.distance_to(corner))
	_conquests.append({"id": id, "origin": origin, "reach": reach + 6.0, "time": 0.0, "color": fill_color(id, old_owner)})
	_send_conquests()


func _advance_conquests(delta: float) -> void:
	for item in _conquests:
		item["time"] += delta / maxf(conquest_time, 0.01)
	_conquests = _conquests.filter(func(item: Dictionary) -> bool: return item["time"] < 1.0)
	_send_conquests()


func _send_conquests() -> void:
	var areas := PackedVector4Array()
	var colors := PackedVector4Array()
	areas.resize(16)
	colors.resize(16)
	for i in _conquests.size():
		var item := _conquests[i]
		var color: Color = item["color"]
		areas[i] = Vector4(item["origin"].x, item["origin"].y, item["reach"] * ease(item["time"], 0.7), item["id"])
		colors[i] = Vector4(color.r, color.g, color.b, 1.0)
	_material.set_shader_parameter("conquest", areas)
	_material.set_shader_parameter("conquest_color", colors)
	_material.set_shader_parameter("conquest_count", _conquests.size())


func _update_rivers() -> void:
	var highest := 0
	var partners := {}
	for key: int in map.rivers:
		var first := key >> 24
		var second := key & 0xFFFFFF
		partners.get_or_add(first, []).append(second)
		partners.get_or_add(second, []).append(first)
	for id: int in map.provinces:
		highest = maxi(highest, id)
	var rows := highest / 16 + 1
	var slots := PackedInt32Array()
	slots.resize(rows * 256)
	for id: int in partners:
		for i in mini(partners[id].size(), 16):
			slots[id * 16 + i] = partners[id][i]
	_material.set_shader_parameter("river_tex", ImageTexture.create_from_image(
		Image.create_from_data(256, rows, false, Image.FORMAT_RGBA8, slots.to_byte_array())))


func _update_colors() -> void:
	if map == null:
		return
	var highest := 0
	for id: int in map.provinces:
		highest = maxi(highest, id)
	var rows := highest / 256 + 1
	var colors := PackedByteArray()
	var groups := PackedByteArray()
	colors.resize(rows * 1024)
	groups.resize(rows * 1024)
	_send_terrains()
	# The shown layer is drawn with a thick border, the one below with a thin one. State alone is thin.
	var kind := _layer_shown()
	var thick := kind if kind not in ["province", "state"] else ""
	var thin := map.layer_below(kind) if thick else kind
	for id: int in map.provinces:
		var offset := id * 4
		var color := fill_color(id)
		var state := map.id_of(thin, id) if thin != "province" else 0
		var country := map.id_of(thick, id) if thick else 0
		colors[offset] = color.r8
		colors[offset + 1] = color.g8
		colors[offset + 2] = color.b8
		colors[offset + 3] = _terrain_codes.get(map.provinces[id]["terrain"], 0) + (32 if _selection.has(id) else 0) + 64 * fog_of(id)
		groups[offset] = state & 255
		groups[offset + 1] = (state >> 8) & 255
		groups[offset + 2] = country & 255
		groups[offset + 3] = (country >> 8) & 255
	_material.set_shader_parameter("color_tex", ImageTexture.create_from_image(
		Image.create_from_data(256, rows, false, Image.FORMAT_RGBA8, colors)))
	_sprites.shader_material.set_shader_parameter("color_tex", _material.get_shader_parameter("color_tex"))
	_material.set_shader_parameter("group_tex", ImageTexture.create_from_image(
		Image.create_from_data(256, rows, false, Image.FORMAT_RGBA8, groups)))
	_material.set_shader_parameter("border_level", 2 if thick else int(kind != "province"))


## Sends the look of the terrains to the shader. Number 0 is for the empty area.
func _send_terrains() -> void:
	var tables: Array[PackedVector4Array] = []
	for i in 4:
		var table := PackedVector4Array()
		table.resize(MapData.MAX_TERRAINS + 1)
		tables.append(table)
	tables[0][0] = Vector4(0, 0, 0, 1)
	var drawings := []
	var grounds := []
	_terrain_codes.clear()
	for key: String in map.terrains:
		var code := _terrain_codes.size() + 1
		if code > MapData.MAX_TERRAINS:
			break
		var terrain: Dictionary = map.terrains[key]
		_terrain_codes[key] = code
		tables[0][code] = Vector4(_motif_code(terrain, "motif", drawings), MapData.look(terrain, "ground"), MapData.look(terrain, "relief"), maxf(MapData.look(terrain, "size"), 0.05))
		tables[1][code] = Vector4(MapData.look(terrain, "density"), MapData.look(terrain, "strength"), 0.0, _motif_code(terrain, "motif2", drawings))
		var files: Array = MapData.look(terrain, "grounds").slice(0, MapData.MAX_GROUNDS - grounds.size())
		tables[2][code] = Vector4(grounds.size(), files.size(), maxf(MapData.look(terrain, "ground_size"), 1.0), MapData.look(terrain, "ground_tint"))
		tables[3][code] = Vector4(MapData.look(terrain, "ground_light"), MapData.look(terrain, "blend"), float(MapData.look(terrain, "ground_seamless")), 0.0)
		for file: String in files:
			grounds.append([file])
	for i in 4:
		_material.set_shader_parameter(["pattern_a", "pattern_b", "ground_a", "ground_b"][i], tables[i])
	_material.set_shader_parameter("terrain_view", mode == Mode.TERRAIN)
	var signature := drawings.map(func(source: Array) -> int: return hash(source))
	if signature != _pattern_images:
		_pattern_images = signature
		_material.set_shader_parameter("pattern_images", _stack_images(drawings, 256))
	if grounds != _ground_images:
		_ground_images = grounds
		var aspects := PackedFloat32Array()
		aspects.resize(MapData.MAX_GROUNDS)
		aspects.fill(1.0)
		_material.set_shader_parameter("ground_images", _stack_images(grounds, 512, aspects))
		_material.set_shader_parameter("ground_aspect", aspects)


## Number of the pattern in the shader. Adds it to the sources list if it is a drawing.
func _motif_code(terrain: Dictionary, part: String, sources: Array) -> int:
	var motif: Variant = MapData.look(terrain, part)
	if motif is not String:
		return int(motif)
	if not map.motifs.has(motif):
		return MapData.Motif.NONE
	var record: Dictionary = map.motifs[motif]
	var drawing := [record["side"], record["pixels"]]
	if drawing not in sources:
		sources.append(drawing)
	return 100 + sources.find(drawing) * 2 + int(record["own_colors"])


## Brings the pictures to the same size and gathers them in one texture array. Source: [file] or [number of cells, pixels].
## If aspects is given, the height / width ratios of the pictures are written to it.
static func _stack_images(sources: Array, side: int, aspects := PackedFloat32Array()) -> Texture2DArray:
	var layers: Array[Image] = []
	for source: Array in sources if sources else [[""]]:
		var image: Image
		if source.size() == 2:
			image = Image.create_from_data(source[0], source[0], false, Image.FORMAT_RGBA8, source[1])
		else:
			image = MapSprites.load_image(source[0])
			if image == null:
				image = Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
				image.fill(Color.GRAY)
		if layers.size() < aspects.size():
			aspects[layers.size()] = float(image.get_height()) / image.get_width()
		# Small pictures are pixel art; their pixels should stay sharp.
		var small := maxi(image.get_width(), image.get_height()) <= 128
		image.resize(side, side, Image.INTERPOLATE_NEAREST if small else Image.INTERPOLATE_LANCZOS)
		image.fix_alpha_edges()
		image.generate_mipmaps()
		layers.append(image)
	var result := Texture2DArray.new()
	result.create_from_images(layers)
	return result


## The view that shows the layer. Added ones use LAYER; layer_key must be set too.
static func mode_of(kind: String) -> Mode:
	return {"province": Mode.PROVINCE, "state": Mode.STATE, "country": Mode.COUNTRY, "realm": Mode.REALM}.get(kind, Mode.LAYER)


## The layer whose borders are highlighted. The smallest layer if the map does not have the view's layer.
func _layer_shown() -> String:
	var kind := _layer_wanted()
	return kind if map.layers.has(kind) else "province"


func _layer_wanted() -> String:
	match mode:
		Mode.STATE:
			return "state"
		Mode.COUNTRY:
			return "country"
		Mode.REALM:
			return "realm"
		Mode.LAYER:
			return layer_key
		Mode.RESOURCE:
			return _sum_layer() if resource_by_state else "province"
		Mode.FIELD:
			return map.fields[active_field()]["layer"] if active_field() else "province"
	return "province"


func _draw() -> void:
	if _id_texture:
		draw_texture_rect(_id_texture, Rect2(Vector2.ZERO, map.size), false)


func _collect_labels() -> void:
	_label_items.clear()
	var kind := _layer_shown()
	match mode:
		Mode.RESOURCE:
			var key := active_resource()
			_label_provinces(func(id: int) -> String:
				var amount := map.resource_amount(id, key)
				return _number_text(amount) if amount > 0.0 and not _state_totals.has(map.id_of(_sum_layer(), id)) else "", resource_icon(key))
			if resource_by_state:
				_label_groups(_sum_layer(), func(id: int) -> String:
					return _number_text(_state_totals[id]) if _state_totals.get(id, 0.0) > 0.0 else "", resource_icon(key))
		Mode.FIELD:
			var key := active_field()
			if key.is_empty():
				return
			if kind != "province":
				_label_groups(kind, func(id: int) -> String: return map.field_text(key, map.records_of(kind)[id]["data"].get(key)))
			elif map.fields[key]["type"] in ["number", "text"]:
				_label_provinces(func(id: int) -> String: return map.field_text(key, map.field_value(key, id)))
		Mode.TERRAIN, Mode.PROVINCE:
			_label_provinces(func(id: int) -> String: return map.provinces[id]["name"])
		_:
			_label_groups(kind, func(id: int) -> String: return map.records_of(kind)[id]["name"], null, curved_names)
	_label_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["area"] > b["area"])


static func _number_text(value: float) -> String:
	return String.num(value, 2).trim_suffix(".0")


func _label_provinces(text_of: Callable, icon: Texture2D = null) -> void:
	for id: int in map.stats:
		var text: String = text_of.call(id) if map.provinces.has(id) else ""
		if not text.is_empty():
			var info: Dictionary = map.stats[id]
			_label_items.append({
				"text": text, "center": info["center"], "width": float(info["rect"].size.x),
				"area": float(info["area"]), "water": map.is_water(id), "icon": icon,
			})


func _label_groups(kind: String, text_of: Callable, icon: Texture2D = null, curved := false) -> void:
	var records := map.records_of(kind)
	var sums := {}
	for id: int in map.stats:
		if not map.provinces.has(id) or map.is_water(id):
			continue
		var group := map.id_of(kind, id)
		if not records.has(group):
			continue
		var info: Dictionary = map.stats[id]
		var sum: Dictionary = sums.get_or_add(group, {"area": 0.0, "point": Vector2.ZERO, "rect": info["rect"], "ids": []})
		sum["area"] += info["area"]
		sum["point"] += info["center"] * info["area"]
		sum["rect"] = sum["rect"].merge(info["rect"])
		sum["ids"].append(id)
	for group: int in sums:
		var sum: Dictionary = sums[group]
		var text: String = text_of.call(group)
		if text.is_empty():
			continue
		var center: Vector2 = sum["point"] / sum["area"]
		# If the center of mass falls outside the region, use the center of the nearest province.
		if map.province_at(center) not in sum["ids"]:
			var target := center
			var best := INF
			for id: int in sum["ids"]:
				var distance := map.center_of(id).distance_squared_to(target)
				if distance < best:
					best = distance
					center = map.center_of(id)
		_label_items.append({
			"text": text, "icon": icon, "center": center, "width": float(sum["rect"].size.x), "area": sum["area"], "water": false,
			"curve": _curve_for(sum["ids"]) if curved else {},
		})


# --- Curved text --------------------------------------------------------------

## Text line through the largest connected piece of the provinces: {points, thick}. Empty if there is no suitable place.
func _curve_for(ids: Array) -> Dictionary:
	var key := hash(ids)
	if not _curves.has(key):
		_curves[key] = _fit_curve(_largest_part(ids))
	return _curves[key]


func _largest_part(ids: Array) -> Dictionary:
	var left := {}
	for id: int in ids:
		left[id] = true
	var best := {}
	var best_area := 0
	while not left.is_empty():
		var start: int = left.keys()[0]
		left.erase(start)
		var queue: Array[int] = [start]
		var part := {}
		var area := 0
		while not queue.is_empty():
			var id: int = queue.pop_back()
			part[id] = true
			area += map.stats[id]["area"]
			for other: int in map.neighbors_of(id):
				if left.erase(other):
					queue.append(other)
		if area > best_area:
			best = part
			best_area = area
	return best


## A few points spread inside the province. Enough to know the shape without visiting every pixel.
func _points_in(id: int) -> PackedVector2Array:
	if not _samples.has(id):
		var info: Dictionary = map.stats[id]
		var area: Rect2i = info["rect"]
		var step := maxi(2, int(sqrt(info["area"] / 12.0)))
		var points := PackedVector2Array()
		for y in range(area.position.y + step / 2, area.end.y, step):
			for x in range(area.position.x + step / 2, area.end.x, step):
				if map.province_at(Vector2(x, y)) == id:
					points.append(Vector2(x, y))
		if points.is_empty():
			points.append(info["center"])
		_samples[id] = points
	return _samples[id]


func _fit_curve(part: Dictionary) -> Dictionary:
	var points := PackedVector2Array()
	var weights := PackedFloat32Array()
	var whole := 0.0
	var mean := Vector2.ZERO
	for id: int in part:
		var inside := _points_in(id)
		var weight: float = float(map.stats[id]["area"]) / inside.size()
		for point in inside:
			points.append(point)
			weights.append(weight)
			mean += point * weight
			whole += weight
	mean /= whole
	# Main axis: the direction the points spread the most. For round shapes the text stays horizontal.
	var xx := 0.0
	var yy := 0.0
	var xy := 0.0
	for i in points.size():
		var offset := points[i] - mean
		xx += offset.x * offset.x * weights[i]
		yy += offset.y * offset.y * weights[i]
		xy += offset.x * offset.y * weights[i]
	var spread := sqrt(pow((xx - yy) * 0.5, 2.0) + xy * xy)
	var angle := 0.5 * atan2(2.0 * xy, xx - yy)
	if (xx + yy) * 0.5 + spread < ((xx + yy) * 0.5 - spread) * 1.5:
		angle = 0.0
	# Fit the curve v = a + bu + cu² to the axis with least squares.
	var scale_u := sqrt(maxf((xx + yy) / whole, 1.0))
	var m := [0.0, 0.0, 0.0, 0.0, 0.0]
	var r := [0.0, 0.0, 0.0]
	var low := INF
	var high := -INF
	for i in points.size():
		var local := (points[i] - mean).rotated(-angle) / scale_u
		low = minf(low, local.x)
		high = maxf(high, local.x)
		var power := weights[i]
		for k in 5:
			m[k] += power
			if k < 3:
				r[k] += power * local.y
			power *= local.x
	var system := Basis(Vector3(m[0], m[1], m[2]), Vector3(m[1], m[2], m[3]), Vector3(m[2], m[3], m[4]))
	var fit := Vector3.ZERO
	if absf(system.determinant()) > 0.000001 * pow(whole, 3.0):
		fit = system.inverse() * Vector3(r[0], r[1], r[2])
	# Keep the text readable: the bend must not exceed a third of the length.
	var half := maxf((high - low) * 0.5, 0.01)
	fit.z = clampf(fit.z, -0.34 / half, 0.34 / half)
	var line := PackedVector2Array()
	for i in 49:
		var at := lerpf(low, high, i / 48.0)
		line.append(mean + (Vector2(at, fit.x + fit.y * at + fit.z * at * at) * scale_u).rotated(angle))
	# Longest part of the line inside the region and the thickness there.
	var best_start := 0
	var best_count := 0
	var count := 0
	for i in line.size():
		count = count + 1 if part.has(map.province_at(line[i])) else 0
		if count > best_count:
			best_count = count
			best_start = i - count + 1
	if best_count < 6:
		return {}
	line = line.slice(best_start, best_start + best_count)
	var rooms: Array[float] = []
	var shift := 0.0
	for i in range(1, line.size() - 1, 2):
		var side := (line[i + 1] - line[i - 1]).normalized().orthogonal()
		var reach := [0.0, 0.0]
		for k in 2:
			var way := side if k == 0 else -side
			while reach[k] < 160.0 and part.has(map.province_at(line[i] + way * (reach[k] + 2.0))):
				reach[k] += 2.0
		rooms.append(reach[0] + reach[1])
		shift += (reach[0] - reach[1]) * 0.5
	# Move the line to the middle of the region.
	shift /= rooms.size()
	var moved := PackedVector2Array()
	for i in line.size():
		var along := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		moved.append(line[i] + along.orthogonal() * shift * 0.7)
	rooms.sort()
	return {"points": moved, "thick": rooms[rooms.size() / 3]}


static func _length_of(line: PackedVector2Array) -> float:
	var length := 0.0
	for i in range(1, line.size()):
		length += line[i - 1].distance_to(line[i])
	return length


## Draws the text along the line letter by letter. font_size is in map pixels. Returns true if drawn.
func _write_along(font: Font, line: PackedVector2Array, text: String, font_size: float, ink: Color, halo: Color, taken: Array[Rect2]) -> bool:
	var length := _length_of(line)
	if text.is_empty() or length <= 0.0:
		return false
	# Letter widths are measured at a large size; at a small size rounding makes the letters shake.
	var widths := PackedFloat32Array()
	var total := 0.0
	for letter in text:
		var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0
		widths.append(width)
		total += width
	font_size = minf(font_size, length * 0.96 / total)
	var pixels := font_size * _label_zoom
	if pixels < 8.0:
		return false
	# Giant letters must not cover the map when zoomed in close.
	var fade := 1.0 - smoothstep(110.0, 220.0, pixels)
	if fade <= 0.0:
		return false
	ink.a *= fade
	halo.a *= fade
	var gap := clampf((length * 0.88 - total * font_size) / maxi(1, text.length() - 1), 0.0, font_size * 0.9)
	var at := (length - total * font_size - gap * (text.length() - 1)) * 0.5
	# To avoid making a separate glyph for every in-between size, sizes go in steps of two and the rest is done by scaling.
	var drawn := clampi(int(pixels / 2.0) * 2, 8, 96)
	var scale_to := Vector2.ONE * font_size / drawn
	var base := (font.get_ascent(drawn) - font.get_descent(drawn)) * 0.5
	var spots: Array[Transform2D] = []
	var segment := 1
	var passed := 0.0
	for i in text.length():
		var middle := at + widths[i] * font_size * 0.5
		while segment < line.size() - 1 and passed + line[segment - 1].distance_to(line[segment]) < middle:
			passed += line[segment - 1].distance_to(line[segment])
			segment += 1
		var a := line[segment - 1]
		var b := line[segment]
		# The angle is smoothed with neighboring parts so that it does not jump at corners.
		var direction := line[mini(segment + 1, line.size() - 1)] - line[maxi(segment - 2, 0)]
		var point := a + (b - a) * ((middle - passed) / maxf(a.distance_to(b), 0.001))
		spots.append(Transform2D(direction.angle(), scale_to, 0.0, point))
		taken.append(Rect2(point * _label_zoom - Vector2.ONE * pixels * 0.5, Vector2.ONE * pixels))
		at += widths[i] * font_size + gap
	var outline := clampi(int(drawn * 0.22), 4, 12)
	for pass_ink in [false, true]:
		for i in text.length():
			_labels.draw_set_transform_matrix(spots[i])
			var origin := Vector2(-widths[i] * drawn * 0.5, base)
			if pass_ink:
				_labels.draw_string(font, origin, text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, drawn, ink)
			else:
				_labels.draw_string_outline(font, origin, text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, drawn, outline, halo)
	return true


func _halo() -> Color:
	return Color(active_theme()["text_halo"], 0.6)


## Texts typed by hand.
func _draw_texts(font: Font, taken: Array[Rect2]) -> void:
	for id: int in map.texts:
		var record: Dictionary = map.texts[id]
		var middle: Vector2 = record["points"][1]
		if fog_enabled and fog_of(map.province_at(middle)) == Fog.UNKNOWN:
			continue
		var ink: Color = record.get("color", active_theme()["sea_text" if map.is_water(map.province_at(middle)) else "text"])
		_write_along(font, MapData.text_curve(record["points"]), record["name"], record["size"], ink, _halo(), taken)


## The hand-typed text at that point of the map (0 if none).
func text_at(point: Vector2) -> int:
	var found := 0
	var best := INF
	for id: int in map.texts:
		for spot in MapData.text_curve(map.texts[id]["points"]):
			var distance := spot.distance_to(point)
			if distance < best and distance < maxf(map.texts[id]["size"] * 0.7, 6.0 / _screen_zoom()):
				best = distance
				found = id
	return found


# --- Sites --------------------------------------------------------------------


func _redraw_routes() -> void:
	if _routes:
		_routes.queue_redraw()
		_labels.queue_redraw()


func _draw_routes() -> void:
	var zoom := _screen_zoom()
	_site_boxes.clear()
	if map == null or zoom <= 0.0:
		return
	if show_sites:
		_draw_sites(zoom)


func _draw_sites(zoom: float) -> void:
	var side := clampf(zoom * 11.0, 12.0, 32.0)
	var cells := {}
	for id: int in map.sites:
		var site: Dictionary = map.sites[id]
		var at: Vector2 = site["pos"]
		if fog_enabled and fog_of(map.province_at(at)) == Fog.UNKNOWN:
			continue
		# From afar, only the first of overlapping sites stays.
		var cell := Vector2i((at * zoom / side).floor())
		var crowded := false
		for y in range(-1, 2):
			for x in range(-1, 2):
				for other: Vector2 in cells.get(cell + Vector2i(x, y), []):
					crowded = crowded or other.distance_to(at) * zoom < side * 0.8
		if crowded:
			continue
		cells.get_or_add(cell, []).append(at)
		var box := Rect2(at - Vector2.ONE * side * 0.5 / zoom, Vector2.ONE * side / zoom)
		_site_boxes[id] = box
		var color: Color = map.site_types[site["type"]]["color"]
		var icon := site_icon(site["type"])
		if icon:
			_routes.draw_texture_rect(icon, box, false, color)
		else:
			_routes.draw_circle(at, side * 0.35 / zoom, Color(0.1, 0.11, 0.13), true, -1.0, true)
			_routes.draw_circle(at, side * 0.25 / zoom, color, true, -1.0, true)


func _screen_zoom() -> float:
	return get_global_transform_with_canvas().get_scale().x if is_inside_tree() else 1.0


func _draw_labels() -> void:
	_label_zoom = _screen_zoom()
	if map == null or _label_zoom <= 0.0:
		return
	_draw_straits()
	if not show_labels:
		return
	var font := _font()
	var big := mode in [Mode.COUNTRY, Mode.REALM, Mode.LAYER]
	var taken: Array[Rect2] = []
	_draw_texts(font, taken)
	# Country names matter more than sites; other texts make room for sites.
	if not big:
		_draw_site_names(font, taken)
	for item in _label_items:
		if fog_enabled and fog_of(map.province_at(item["center"])) == Fog.UNKNOWN:
			continue
		var curve: Dictionary = item.get("curve", {})
		if not curve.is_empty():
			var title: String = item["text"].to_upper() if big else item["text"]
			_write_along(font, curve["points"], title, curve["thick"] * (0.55 if big else 0.42), active_theme()["text"], _halo(), taken)
			continue
		var font_size := clampi(int(sqrt(item["area"]) * _label_zoom * (0.2 if big else 0.17)), 10, 38 if big else 17)
		var text: String = item["text"].to_upper() if big else item["text"]
		var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var room: float = item["width"] * _label_zoom * 1.1
		if big and extent.x > room:
			font_size = maxi(10, int(font_size * room / extent.x))
			extent = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		# Skip small regions whose text does not fit or lands on another text.
		if extent.x > room:
			continue
		var box := Rect2(item["center"] * _label_zoom - extent * 0.5, extent)
		if taken.any(func(other: Rect2) -> bool: return other.intersects(box)):
			continue
		taken.append(box)
		_labels.draw_set_transform(item["center"], 0.0, Vector2.ONE / _label_zoom)
		var icon: Texture2D = item["icon"]
		if icon:
			var side := font_size * 1.5
			_labels.draw_texture_rect(icon, Rect2(-side * 0.5, -side - extent.y * 0.35, side, side), false)
		_write(font, Vector2(-extent.x * 0.5, (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5), text, font_size, item["water"])
	if big:
		_draw_site_names(font, taken)


func _write(font: Font, origin: Vector2, text: String, font_size: int, on_water: bool) -> void:
	var ink: Color = active_theme()["sea_text" if on_water else "text"]
	var halo := _halo()
	_labels.draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, halo)
	_labels.draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


## Writes the names under the sites; later texts do not land on the sites.
func _draw_site_names(font: Font, taken: Array[Rect2]) -> void:
	if not show_sites:
		return
	for site: int in _site_boxes:
		var box: Rect2 = _site_boxes[site]
		taken.append(Rect2(box.position * _label_zoom, box.size * _label_zoom))
	if _label_zoom < 1.6:
		return
	var font_size := clampi(int(_label_zoom * 5.0), 10, 15)
	for site: int in _site_boxes:
		if not map.sites.has(site):
			continue
		var text: String = map.sites[site]["name"]
		var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var box: Rect2 = _site_boxes[site]
		var foot := Vector2(box.get_center().x, box.end.y)
		var place := Rect2(foot * _label_zoom - Vector2(extent.x * 0.5, 0), extent)
		if taken.any(func(other: Rect2) -> bool: return other.intersects(place)):
			continue
		taken.append(place)
		_labels.draw_set_transform(foot, 0.0, Vector2.ONE / _label_zoom)
		_write(font, Vector2(-extent.x * 0.5, font.get_ascent(font_size)), text, font_size, false)


func _draw_straits() -> void:
	_labels.draw_set_transform(Vector2.ZERO)
	var ink: Color = active_theme()["strait"]
	for strait: PackedVector2Array in map.straits:
		if fog_of(map.province_at(strait[0])) == Fog.UNKNOWN and fog_of(map.province_at(strait[1])) == Fog.UNKNOWN:
			continue
		_labels.draw_dashed_line(strait[0], strait[1], ink, 2.2 / _label_zoom, 6.0 / _label_zoom, true, true)
		for point in strait:
			_labels.draw_circle(point, 3.2 / _label_zoom, ink, true, -1.0, true)
