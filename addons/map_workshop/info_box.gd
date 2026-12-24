@tool
class_name ProvinceInfoBox
extends PanelContainer
## Info box that opens in a corner when a place on the map is clicked. Put it under a CanvasLayer and give the map to view.
## The tabs at the top show the upper layers of the same place (state, country...) with their totals.
## Its rows and look come from the info_box record of the map; in the editor change them in Definitions > Info box.
## To add rows from the game:
##     box.extra_rows = func(province: int) -> Array: return [{"label": "Army", "text": "12,000"}]

signal opened(province: int)
signal closed

const MapData = preload("map_data.gd")
const MapSprites = preload("map_sprites.gd")
const Landscape = preload("landscape.gdshader")

@export var view: ProvinceMapView
## Shows the left-clicked province by itself. If off, call show_province.
@export var open_on_click := true

## Open province (0: closed).
var province := 0
## func(province: int) -> Array; each row is {label, text} with optional icon (Texture2D) and color.
var extra_rows := Callable()
var ui_scale := 1.0
## Layer of the open tab; "province" is the clicked province itself.
var scope := "province"

var _rows: VBoxContainer
var _scroll: ScrollContainer
var _header: Control
var _tab_bar: Control
var _frame: PanelContainer
var _back: Texture2D
## Provinces of the open tab and its widest terrain.
var _members: Array = []
var _terrain := ""
static var _serif: SystemFont
var _textures := {}


func _ready() -> void:
	# Do not touch it while the scene is edited; otherwise temporary settings are saved to the scene.
	if _is_scene_edited():
		return
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	if view:
		watch(view)
	resized.connect(_fit)
	# The area the box is in may grow later (window size, first layout).
	if get_parent() is Control:
		get_parent().resized.connect(_fit)
	else:
		get_viewport().size_changed.connect(_fit)


func _is_scene_edited() -> bool:
	return Engine.is_editor_hint() and owner != null


## Connects to the map; the box refreshes as the map changes.
func watch(target: ProvinceMapView) -> void:
	view = target
	view.info_refreshed.connect(func() -> void:
		if visible:
			refresh())
	view.province_clicked.connect(func(id: int, button: MouseButton) -> void:
		if open_on_click and button == MOUSE_BUTTON_LEFT:
			show_province(id))


func show_province(id: int) -> void:
	if view == null or view.map == null or not view.map.provinces.has(id):
		close()
		return
	if id != province:
		scope = "province"
	province = id
	refresh()
	show()
	opened.emit(id)


func close() -> void:
	province = 0
	if visible:
		hide()
		closed.emit()


## Settings of the box; the default if the map has none.
func setting(key: String) -> Variant:
	return view.map.info_box.get(key, MapData.DEFAULT_INFO_BOX[key])


## Rebuilds the box.
func refresh() -> void:
	if view == null or view.map == null:
		return
	if not view.map.provinces.has(province):
		close()
		return
	var at := _scroll.scroll_vertical if is_instance_valid(_scroll) else 0
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if scope != "province" and not _group_of(scope):
		scope = "province"
	_measure()
	_place()
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	add_child(stack)
	var unknown := view.fog_of(province) == ProvinceMapView.Fog.UNKNOWN
	_build_tabs(stack, unknown)
	_frame = PanelContainer.new()
	_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dress()
	stack.add_child(_frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", int(6 * ui_scale))
	_frame.add_child(column)
	_build_header(column, unknown)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", int((setting("gap") + 3) * ui_scale))
	_rows.custom_minimum_size.x = (setting("width") - 2.0 * setting("padding")) * ui_scale
	_scroll.add_child(_rows)
	if not unknown:
		_build_rows()
	_scroll.visible = _rows.get_child_count() > 0
	_rows.minimum_size_changed.connect(_fit)
	_fit()
	_fit.call_deferred()
	if at > 0:
		_scroll.set_deferred("scroll_vertical", at)


## Switches to another tab.
func open_tab(kind: String) -> void:
	scope = kind
	refresh()


func _group_of(kind: String) -> int:
	var group := view.map.id_of(kind, province) if view.map.layers.has(kind) else 0
	return group if view.map.records_of(kind).has(group) else 0


func _measure() -> void:
	var map := view.map
	_members = [province]
	if scope != "province":
		var group := _group_of(scope)
		_members = map.provinces.keys().filter(func(id: int) -> bool: return map.id_of(scope, id) == group and not map.is_water(id))
	var areas := {}
	for id: int in _members:
		var key: String = map.provinces[id]["terrain"]
		areas[key] = areas.get(key, 0.0) + map.area_km2(id) + 0.001
	_terrain = map.provinces[province]["terrain"]
	for key: String in areas:
		if areas[key] > areas.get(_terrain, 0.0):
			_terrain = key


# --- Info ---------------------------------------------------------------------


## Everything a row can show: source key -> name on screen.
static func sources(map: MapData) -> Dictionary:
	var result := {
		"landscape": "Landscape picture", "heading": "Section title", "name": "Name",
		"terrain": "Terrain", "area": "Area (km²)", "count": "How many parts it has", "cost": "Movement cost", "neighbors": "Number of neighbors",
		"layers": "All upper layers", "fields": "All data fields", "resources": "All resources", "sites": "Sites (city, castle...)",
	}
	for kind: String in map.upper_layers():
		result["layer:" + kind] = "Layer: " + map.layer(kind)
	for key: String in map.fields:
		result["field:" + key] = "Data: " + map.fields[key]["name"]
	for key: String in map.resources:
		result["resource:" + key] = "Resource: " + map.resources[key]["name"]
	for key: String in map.resources:
		result["total:" + key] = "Total %s: %s" % [map.layer("country"), map.resources[key]["name"]]
	result.merge({"text": "Free text", "image": "Picture", "line": "Separator line", "code": "Rows from the game"})
	return result


## What the source gives for this province: [{label, text, icon, color}]. text is empty if there is no info.
func facts(source: String) -> Array[Dictionary]:
	var map := view.map
	var result: Array[Dictionary] = []
	var key := source.get_slice(":", 1)
	match source.get_slice(":", 0):
		"name":
			result.append({"label": map.layer(scope), "text": map.records_of(scope)[_group_of(scope)]["name"]})
		"terrain":
			var terrain: Dictionary = map.terrains[_terrain]
			result.append({"label": "Terrain", "text": terrain["name"], "color": terrain["color"]})
		"area":
			result.append({"label": "Area", "text": number_text(roundf(_members.reduce(func(sum: float, id: int) -> float: return sum + map.area_km2(id), 0.0))) + " km²"})
		"count":
			# How many of each lower layer there are.
			for kind: String in map.layers:
				if kind == scope:
					break
				var found := {}
				for id: int in _members:
					found[map.id_of(kind, id)] = true
				found.erase(0)
				result.append({"label": map.layer(kind, true), "text": number_text(found.size())})
		"cost":
			if scope == "province":
				result.append({"label": "Movement cost", "text": number_text(map.terrains[map.provinces[province]["terrain"]]["cost"])})
		"neighbors":
			if scope == "province":
				result.append({"label": "Neighbors", "text": str(map.neighbors_of(province).size())})
		"layers":
			for kind: String in map.upper_layers():
				# Do not repeat what the title says.
				if "layer:" + kind not in [setting("title"), setting("subtitle"), setting("title_right"), setting("subtitle_right")]:
					result.append_array(facts("layer:" + kind))
		"fields":
			for field: String in map.fields:
				result.append_array(facts("field:" + field))
		"resources":
			for resource: String in map.resources:
				result.append_array(facts("resource:" + resource))
		"sites":
			var found := {}
			for site: int in map.sites:
				if map.site_province(site) in _members:
					found.get_or_add(map.sites[site]["type"], []).append(site)
			if scope != "province":
				# For a wide region, the count of each type instead of single names.
				for kind: String in found:
					var type: Dictionary = map.site_types[kind]
					result.append({"label": type["name"], "text": number_text(found[kind].size()), "icon": picture(type["icon"]), "tint": type["color"]})
				return result
			for site: int in map.sites_in(province):
				var type: Dictionary = map.site_types[map.sites[site]["type"]]
				result.append({"label": type["name"], "text": map.sites[site]["name"], "icon": picture(type["icon"]), "tint": type["color"]})
		"layer":
			# A country's state is not asked for; only those above the open tab.
			if map.layers.has(key) and (key == "province" or map.layers.keys().find(key) > map.layers.keys().find(scope)):
				var record: Dictionary = map.records_of(key).get(map.id_of(key, province), {})
				result.append({"label": map.layer(key), "text": record.get("name", ""), "color": record.get("color")})
		"field":
			if map.fields.has(key):
				var value: Variant = _field(key)
				var fact := {"label": map.fields[key]["name"], "text": number_text(value) if value is int or value is float else map.field_text(key, value)}
				if map.fields[key]["type"] == "list":
					fact["color"] = map.fields[key]["options"].get(value, {}).get("color")
				result.append(fact)
		"resource":
			if map.resources.has(key):
				result.append(_amount(key, _members.reduce(func(sum: float, id: int) -> float: return sum + map.resource_amount(id, key), 0.0)))
		"total":
			if map.resources.has(key):
				var country := map.country_of(province)
				var fact := _amount(key, map.country_resource(country, key) if country > 0 else 0.0)
				fact["label"] += " (%s)" % map.layer("country")
				result.append(fact)
	return result


## Reads a single piece of info without showing the box: a number, a text, or null if there is none.
## kind is the key of a layer; with "country" the values are summed for the whole country. The UI Kit uses this.
func value_at(source: String, id: int, kind := "province") -> Variant:
	var map := view.map
	province = id
	scope = kind
	if not map.provinces.has(id) or (kind != "province" and _group_of(kind) == 0):
		return null
	_measure()
	var key := source.get_slice(":", 1)
	match source.get_slice(":", 0):
		"area":
			return roundf(_members.reduce(func(sum: float, member: int) -> float: return sum + map.area_km2(member), 0.0))
		"neighbors":
			return map.neighbors_of(id).size()
		"cost":
			return map.terrains[map.provinces[id]["terrain"]]["cost"]
		"resource":
			return _members.reduce(func(sum: float, member: int) -> float: return sum + map.resource_amount(member, key), 0.0) if map.resources.has(key) else null
		"field":
			if not map.fields.has(key):
				return null
			var value: Variant = _field(key)
			return value if value is int or value is float or value == null else map.field_text(key, value)
	var found := facts(source)
	return found[0]["text"] if found else null


## Value of the field in the open tab: shared numbers are summed, other numbers are averaged,
## and for lists the most common one is used.
func _field(key: String) -> Variant:
	var map := view.map
	var field: Dictionary = map.fields[key]
	var order := map.layers.keys()
	if scope == "province" or order.find(field["layer"]) >= order.find(scope):
		return map.field_value(key, province)
	var owners := {}
	for id: int in _members:
		owners[map.id_of(field["layer"], id)] = id
	var sum := 0.0
	var votes := {}
	var count := 0
	for id: int in owners.values():
		var value: Variant = map.field_value(key, id)
		if value == null:
			continue
		count += 1
		if field["type"] == "number":
			sum += float(value) if value is int or value is float else 0.0
		votes[value] = votes.get(value, 0) + 1
	if count == 0 or field["type"] == "text":
		return null
	if field["type"] == "number":
		return sum if field["shared"] else snappedf(sum / count, 0.1)
	var best: Variant = votes.keys()[0]
	for value: Variant in votes:
		if votes[value] > votes[best]:
			best = value
	return best


func _amount(key: String, amount: float) -> Dictionary:
	var record: Dictionary = view.map.resources[key]
	return {"label": record["name"], "text": number_text(amount) if amount != 0.0 else "", "icon": picture(record["icon"]), "color": record["color"]}


## 1234567.5 -> "1,234,567.5"
static func number_text(value: float) -> String:
	var parts := String.num(absf(value), 2).split(".")
	var digits := parts[0]
	var at := digits.length() - 3
	while at > 0:
		digits = digits.insert(at, ",")
		at -= 3
	if parts.size() > 1 and parts[1].to_int() > 0:
		digits += "." + parts[1]
	return ("-" if value < 0.0 else "") + digits


## Fills in places like {terrain}, {country}, {population} in free text. Unknown ones stay as they are.
func fill(text: String) -> String:
	var pattern := RegEx.create_from_string("\\{([^{}]+)\\}")
	var found := pattern.search_all(text)
	found.reverse()
	for hit in found:
		var word := hit.get_string(1).strip_edges()
		var source: String = {"name": "name", "terrain": "terrain", "area": "area"}.get(word, "")
		for kind: String in ["layer", "field", "resource"]:
			var records: Dictionary = {"layer": view.map.layers, "field": view.map.fields, "resource": view.map.resources}[kind]
			if source.is_empty() and records.has(word):
				source = "%s:%s" % [kind, word]
		if source == "layer:province":
			source = "name"
		if source:
			var fact := facts(source)
			text = text.substr(0, hit.get_start()) + (fact[0]["text"] if fact and fact[0]["text"] else "—") + text.substr(hit.get_end())
	return text


## Picture file; null if it is not found.
func picture(file: String) -> Texture2D:
	if file.is_empty():
		return null
	if not _textures.has(file):
		var texture: Texture2D = load(file) as Texture2D if ResourceLoader.exists(file) else null
		if texture == null:
			# It may have just been copied into the project and not imported yet.
			var image := MapSprites.load_image(file)
			if image == null:
				return null
			texture = ImageTexture.create_from_image(image)
		_textures[file] = texture
	return _textures[file]


# --- Look ---------------------------------------------------------------------


func _place() -> void:
	var corner := Vector2(setting("corner") % 2, setting("corner") / 2)
	var gap: Vector2 = (Vector2.ONE - corner * 2.0) * setting("margin") * ui_scale
	anchor_left = corner.x
	anchor_right = corner.x
	anchor_top = corner.y
	anchor_bottom = corner.y
	offset_left = gap.x
	offset_right = gap.x
	offset_top = gap.y
	offset_bottom = gap.y
	grow_horizontal = Control.GROW_DIRECTION_END if corner.x == 0.0 else Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_END if corner.y == 0.0 else Control.GROW_DIRECTION_BEGIN


func _dress() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(setting("back"), setting("opacity"))
	box.border_color = setting("edge")
	box.set_border_width_all(roundi(setting("edge_width") * ui_scale))
	box.set_corner_radius_all(roundi(setting("round") * ui_scale))
	box.set_content_margin_all(setting("padding") * ui_scale)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = roundi(5 * ui_scale)
	_frame.add_theme_stylebox_override("panel", box)
	_back = picture(setting("back_image"))
	_frame.draw.connect(_draw_frame.bind(_frame))


## Background picture and inner line of the frame. The picture fills the box; the overflowing edge is cropped.
func _draw_frame(frame: Control) -> void:
	var line: float = setting("edge_width") * ui_scale
	var area := Rect2(Vector2.ZERO, frame.size).grow(-line)
	if _back:
		var whole := _back.get_size()
		var part := area.size / maxf(area.size.x / whole.x, area.size.y / whole.y)
		frame.draw_texture_rect_region(_back, area, Rect2((whole - part) * 0.5, part), Color(1, 1, 1, setting("opacity")))
	if line > 0.0:
		frame.draw_rect(area.grow(-ui_scale * 0.5), Color(0, 0, 0, 0.55), false, ui_scale)
		frame.draw_rect(area.grow(-ui_scale * 1.5), Color(setting("edge"), 0.28), false, ui_scale)


## A long box must fit the screen: the rows scroll, and the box shrinks on a narrow screen.
func _fit() -> void:
	if not is_inside_tree() or not is_instance_valid(_rows) or not is_instance_valid(_header):
		return
	var area := get_parent_area_size()
	var margin: float = setting("margin") * ui_scale
	var factor := clampf((area.x - margin * 2.0) / maxf(size.x, 1.0), 0.3, 1.0)
	var around: float = _header.get_combined_minimum_size().y + 2.0 * setting("padding") * ui_scale + 8.0 * ui_scale
	if is_instance_valid(_tab_bar):
		around += _tab_bar.get_combined_minimum_size().y
	var room: float = (area.y * setting("max_height") - margin) / factor - around
	_scroll.custom_minimum_size.y = minf(_rows.get_combined_minimum_size().y, maxf(room, 40.0))
	pivot_offset = size * Vector2(setting("corner") % 2, setting("corner") / 2)
	scale = Vector2.ONE * factor


func _font() -> Font:
	var file: String = setting("font")
	if file and ResourceLoader.exists(file):
		return load(file)
	if not setting("serif"):
		return null
	if _serif == null:
		_serif = SystemFont.new()
		_serif.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Cambria", "Palatino", "Noto Serif", "DejaVu Serif", "serif"])
		_serif.font_weight = 600
	return _serif


func _label(text: String, color: Color, font_size: float) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", roundi(font_size * ui_scale))
	var font := _font()
	if font:
		label.add_theme_font_override("font", font)
	return label


## Color of the inner panels: slightly darker than the background, lighter on a light background.
func _well(amount: float) -> Color:
	var back: Color = setting("back")
	return back.darkened(amount * (0.3 if back.get_luminance() > 0.4 else 1.0))


## Dark inner panel with a thin frame.
func _inset(color: Color, margin := 6.0) -> PanelContainer:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = Color(setting("edge"), 0.45)
	box.set_border_width_all(maxi(1, roundi(ui_scale)))
	box.set_corner_radius_all(roundi(minf(setting("round"), 6.0) * ui_scale))
	box.set_content_margin_all(margin * ui_scale)
	panel.add_theme_stylebox_override("panel", box)
	return panel


# --- Tabs and title -----------------------------------------------------------


func _build_tabs(parent: Control, unknown: bool) -> void:
	_tab_bar = null
	if unknown:
		return
	var kinds: Array = setting("tabs").filter(func(kind: String) -> bool: return kind == "province" or _group_of(kind) > 0)
	if kinds.size() < 2:
		return
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", int(4 * ui_scale))
	parent.add_child(bar)
	_tab_bar = bar
	for kind: String in kinds:
		var button := Button.new()
		button.text = view.map.records_of(kind)[_group_of(kind)]["name"]
		button.tooltip_text = view.map.layer(kind)
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.custom_minimum_size.y = setting("text_size") * 2.1 * ui_scale
		button.add_theme_font_size_override("font_size", roundi(setting("text_size") * ui_scale))
		var font := _font()
		if font:
			button.add_theme_font_override("font", font)
		for state: String in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(setting("back"), setting("opacity")) if kind == scope else setting("back").darkened(0.15 if state == "hover" else 0.4)
			box.border_color = setting("edge") if kind == scope else setting("edge").darkened(0.35)
			box.set_border_width_all(maxi(1, roundi(setting("edge_width") * ui_scale)))
			box.border_width_bottom = 0
			box.corner_radius_top_left = roundi(3 * ui_scale)
			box.corner_radius_top_right = roundi(3 * ui_scale)
			button.add_theme_stylebox_override(state, box)
			button.add_theme_color_override("font_%scolor" % ("" if state == "normal" else state + "_"), setting("title_color" if kind == scope else "label_color"))
		button.pressed.connect(open_tab.bind(kind))
		bar.add_child(button)


func _build_header(parent: Control, unknown: bool) -> void:
	var ribbon: bool = setting("ribbon")
	var header := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		header.add_theme_constant_override("margin_" + side, roundi((8.0 if side in ["left", "right"] else 5.0) * ui_scale) if ribbon else 0)
	if ribbon:
		header.draw.connect(_draw_ribbon.bind(header))
	parent.add_child(header)
	_header = header
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", int(3 * ui_scale))
	header.add_child(column)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", int(8 * ui_scale))
	column.add_child(line)
	var country: Dictionary = view.map.countries.get(view.map.country_of(province), {})
	if setting("shield") and not country.is_empty() and not unknown:
		var shield := Control.new()
		shield.custom_minimum_size = Vector2(0.95, 1.15) * setting("title_size") * 1.5 * ui_scale
		shield.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		shield.tooltip_text = country["name"]
		shield.draw.connect(_draw_shield.bind(shield, country["color"]))
		line.add_child(shield)
	for side: String in ["", "_right"]:
		var names := VBoxContainer.new()
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		names.add_theme_constant_override("separation", 0)
		for part: String in ["title", "subtitle"]:
			var fact := facts(setting(part + side)) if setting(part + side) else ([] as Array[Dictionary])
			var text: String = fact[0]["text"] if fact else ""
			if unknown:
				text = "Unexplored place" if part + side == "title" else ""
			if text.is_empty():
				continue
			var main := part + side == "title"
			var label := _label(text, setting("title_color" if part == "title" else "label_color"), setting("title_size" if main else "text_size"))
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			if side:
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			names.add_child(label)
		if side.is_empty() or names.get_child_count() > 0:
			names.size_flags_stretch_ratio = 1.25 if side.is_empty() else 1.0
			line.add_child(names)
		else:
			names.free()
	var button := Button.new()
	button.text = "×"
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button.add_theme_color_override("font_color", setting("title_color"))
	button.add_theme_font_size_override("font_size", roundi(setting("title_size") * ui_scale))
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(close)
	line.add_child(button)
	var kind: String = setting("strip")
	if kind.is_empty():
		return
	var record: Dictionary = view.map.records_of(kind).get(view.map.id_of(kind, province), {}) if view.map.layers.has(kind) else {}
	var strip := ColorRect.new()
	strip.color = record["color"] if record.has("color") and not unknown else Color(setting("edge"), 0.5)
	strip.custom_minimum_size.y = (4.0 if record.has("color") else 1.0) * ui_scale
	column.add_child(strip)


## Rectangle that darkens from top to bottom.
func _shade(target: Control, area: Rect2, color: Color) -> void:
	var top := color.lightened(0.12)
	var bottom := color.darkened(0.3)
	target.draw_polygon(
		PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


## Ribbon that sticks out on both sides of the frame.
func _draw_ribbon(header: Control) -> void:
	var color: Color = setting("ribbon_color")
	var over: float = (setting("padding") + 5.0) * ui_scale
	var fold := 7.0 * ui_scale
	var area := Rect2(-over, 0.0, header.size.x + over * 2.0, header.size.y)
	# Ends that fold behind the box
	for x: float in [area.position.x, area.end.x]:
		var inward := 5.0 * ui_scale if x < 0.0 else -5.0 * ui_scale
		header.draw_colored_polygon(PackedVector2Array([Vector2(x, area.end.y), Vector2(x + inward, area.end.y), Vector2(x + inward, area.end.y + fold)]), color.darkened(0.65))
	_shade(header, area, color)
	var thread := Color(setting("edge"), 0.75)
	for y: float in [2.5 * ui_scale, area.size.y - 2.5 * ui_scale]:
		header.draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), thread, ui_scale)
	header.draw_rect(area, Color(0, 0, 0, 0.6), false, ui_scale)


func _draw_shield(shield: Control, color: Color) -> void:
	var line := PackedVector2Array([Vector2(0.06, 0.08), Vector2(0.5, 0.0), Vector2(0.94, 0.08)])
	for i in 9:
		var t := i / 8.0
		line.append(Vector2(0.94 - 0.44 * t * t, 0.45 + 0.55 * t))
	for i in range(7, -1, -1):
		var t := i / 8.0
		line.append(Vector2(0.06 + 0.44 * t * t, 0.45 + 0.55 * t))
	var shape := PackedVector2Array()
	var tones := PackedColorArray()
	for point in line:
		shape.append(point * shield.size)
		tones.append(color.lightened(0.18) if point.x < 0.5 else color.darkened(0.22))
	shield.draw_polygon(shape, tones)
	shape.append(shape[0])
	shield.draw_polyline(shape, Color(0, 0, 0, 0.7), 4.0 * ui_scale, true)
	shield.draw_polyline(shape, setting("edge").lightened(0.15), 2.0 * ui_scale, true)


# --- Rows ---------------------------------------------------------------------


## Lays out the rows in order. Neighboring left and right rows form a two-column panel, icon rows form a strip.
func _build_rows() -> void:
	var rows: Array = setting("rows").duplicate()
	if scope == "province" and extra_rows.is_valid() and not rows.any(func(row: Dictionary) -> bool: return row["source"] == "code"):
		rows.append({"source": "code"})
	var columns := {}
	var chips: HFlowContainer = null
	var plain: VBoxContainer = null
	var heading := {}
	for row: Dictionary in rows:
		var side: String = row.get("column", "")
		var items: Array = _items(row)
		if row["source"] == "heading":
			# A title with nothing under it is not written; it is added with its first piece of info.
			heading[side] = row
			if side.is_empty():
				plain = null
				columns = {}
			continue
		if items.is_empty():
			continue
		if row.get("style", "") == "chip":
			if chips == null:
				var strip := _inset(_well(0.35), 4.0)
				_rows.add_child(strip)
				chips = HFlowContainer.new()
				chips.add_theme_constant_override("h_separation", int(12 * ui_scale))
				chips.add_theme_constant_override("v_separation", int(2 * ui_scale))
				strip.add_child(chips)
			for fact: Dictionary in items:
				chips.add_child(_chip(row, fact))
			plain = null
			columns = {}
			continue
		chips = null
		var target: VBoxContainer
		if side:
			plain = null
			if columns.is_empty():
				var pair := HBoxContainer.new()
				pair.add_theme_constant_override("separation", int(6 * ui_scale))
				_rows.add_child(pair)
				columns["pair"] = pair
			if not columns.has(side):
				var panel := _inset(_well(0.22))
				panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				columns["pair"].add_child(panel)
				# The left one stays on the left even if the right column was written first.
				if side == "left":
					columns["pair"].move_child(panel, 0)
				columns[side] = _stack(panel)
			target = columns[side]
		elif row["source"] in ["landscape", "image", "line"]:
			columns = {}
			plain = null
			target = _rows
		else:
			columns = {}
			if plain == null:
				var panel := _inset(_well(0.22))
				_rows.add_child(panel)
				plain = _stack(panel)
			target = plain
		if heading.has(side):
			target.add_child(_heading(heading[side]))
			heading.erase(side)
		for item: Variant in items:
			target.add_child(item if item is Control else _fact(row, item))
	# Lines at the end or on top of each other
	var last_line := true
	for child in _rows.get_children():
		var is_line := child is ColorRect
		if is_line and (last_line or child == _rows.get_child(-1)):
			_rows.remove_child(child)
			child.queue_free()
		last_line = is_line


func _stack(panel: Control) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", int(setting("gap") * ui_scale))
	panel.add_child(stack)
	return stack


## Content of a row: a ready Control or {label, text, icon, color} items. Empty ones to be hidden are already removed.
func _items(row: Dictionary) -> Array:
	match row["source"]:
		"heading":
			return []
		"line":
			return [_line()]
		"image":
			return _image(row)
		"landscape":
			return [_landscape(row)]
		"text":
			if row.get("text", "").is_empty():
				return []
			var label := _label(fill(row["text"]), row.get("color", setting("text_color")), setting("text_size") * row.get("size", 1.0))
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			return [label]
	var found: Array = []
	if row["source"] == "code":
		# The game's rows belong to the clicked province.
		if scope == "province" and extra_rows.is_valid():
			found = extra_rows.call(province)
	else:
		found = facts(row["source"])
	return found.filter(func(fact: Dictionary) -> bool: return str(fact.get("text", "")) != "" or not row.get("hide_empty", true))


func _line() -> Control:
	var line := ColorRect.new()
	line.color = Color(setting("edge"), 0.45)
	line.custom_minimum_size.y = maxf(1.0, ui_scale)
	return line


func _image(row: Dictionary) -> Array:
	var texture := picture(row.get("icon", ""))
	if texture == null:
		return []
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size.y = 90.0 * row.get("size", 1.0) * ui_scale
	return [rect]


## Colored section title with a curled left end.
func _heading(row: Dictionary) -> Control:
	var band := MarginContainer.new()
	band.add_theme_constant_override("margin_left", int(12 * ui_scale))
	band.add_theme_constant_override("margin_bottom", int(2 * ui_scale))
	band.add_theme_constant_override("margin_top", int(2 * ui_scale))
	var label := _label(fill(row.get("text", "")), row.get("color", setting("title_color")), setting("text_size") * row.get("size", 1.0))
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	band.add_child(label)
	band.draw.connect(func() -> void:
		var color: Color = setting("heading_color")
		_shade(band, Rect2(Vector2.ZERO, band.size), color)
		var notch := 5.0 * ui_scale
		band.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(notch, band.size.y * 0.5), Vector2(0, band.size.y)]), _well(0.22))
		band.draw_line(Vector2(0, band.size.y), band.size, Color(setting("edge"), 0.5), ui_scale))
	return band


## The terrain's own picture if it has one, otherwise a landscape drawn from its color and elevation. The icons sit under it.
func _landscape(row: Dictionary) -> Control:
	var map := view.map
	var terrain: Dictionary = map.terrains[_terrain]
	var height: float = 130.0 * row.get("size", 1.0) * ui_scale
	var frame := _inset(Color.BLACK, 1.0)
	frame.custom_minimum_size.y = height
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.tooltip_text = terrain["name"]
	rect.texture = picture(terrain.get("photo", ""))
	if rect.texture == null:
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.texture = ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
		var paint := ShaderMaterial.new()
		paint.shader = Landscape
		paint.set_shader_parameter("ground", terrain["color"])
		paint.set_shader_parameter("relief", MapData.look(terrain, "relief"))
		paint.set_shader_parameter("water", map.is_water_terrain(_terrain))
		var wooded: bool = is_same(MapData.look(terrain, "motif"), MapData.Motif.TREES) or not terrain.get("sprites", []).is_empty()
		paint.set_shader_parameter("trees", 1.0 if wooded else 0.0)
		var town: bool = is_same(MapData.look(terrain, "motif"), MapData.Motif.BLOCKS) or not map.sites_in(province).is_empty()
		paint.set_shader_parameter("houses", 1.0 if town and not map.is_water_terrain(_terrain) else 0.0)
		# The same place always shows the same landscape.
		paint.set_shader_parameter("seed", float(province % 97) * 0.37)
		paint.set_shader_parameter("aspect", setting("width") * ui_scale / height)
		rect.material = paint
	frame.add_child(rect)
	var corner := MarginContainer.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: String in ["left", "bottom"]:
		corner.add_theme_constant_override("margin_" + edge, int(6 * ui_scale))
	frame.add_child(corner)
	var badges := HBoxContainer.new()
	badges.size_flags_vertical = Control.SIZE_SHRINK_END
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_child(badges)
	for fact in facts("sites").slice(0, 8):
		if fact["icon"] == null:
			continue
		var badge := _inset(Color(0, 0, 0, 0.6), 3.0)
		badge.tooltip_text = "%s: %s" % [fact["label"], fact["text"]]
		badge.add_child(_icon(fact["icon"], fact["tint"], setting("text_size") * 1.6))
		badges.add_child(badge)
	return frame


func _icon(texture: Texture2D, tint: Color, side: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.modulate = tint
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2.ONE * side * ui_scale
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Icon or color of the info; null if it has neither.
func _mark(row: Dictionary, fact: Dictionary, font_size: float) -> Control:
	if not row.get("show_icon", true):
		return null
	var icon := picture(row.get("icon", ""))
	if icon:
		return _icon(icon, Color.WHITE, font_size * 1.4)
	if fact.get("icon"):
		return _icon(fact["icon"], fact.get("tint", Color.WHITE), font_size * 1.4)
	if fact.get("color") is Color:
		var swatch := ColorRect.new()
		swatch.color = fact["color"]
		swatch.custom_minimum_size = Vector2.ONE * font_size * 0.75 * ui_scale
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return swatch
	return null


func _title_of(row: Dictionary, fact: Dictionary) -> String:
	var title: String = row.get("label", "")
	return title if title else str(fact.get("label", ""))


## One piece of info in the strip: icon and number. Shows its name if there is no icon; the name also appears on hover.
func _chip(row: Dictionary, fact: Dictionary) -> Control:
	var font_size: float = setting("text_size") * row.get("size", 1.0)
	var chip := HBoxContainer.new()
	chip.tooltip_text = _title_of(row, fact)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.add_theme_constant_override("separation", int(4 * ui_scale))
	var mark := _mark(row, fact, font_size * 1.15)
	if mark:
		chip.add_child(mark)
	if mark == null or mark is ColorRect:
		chip.add_child(_label(_title_of(row, fact), setting("label_color"), font_size))
	var text := str(fact.get("text", ""))
	chip.add_child(_label(text if text else "—", row.get("color", setting("text_color")), font_size))
	return chip


func _fact(row: Dictionary, fact: Dictionary) -> Control:
	var font_size: float = setting("text_size") * row.get("size", 1.0)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", int(6 * ui_scale))
	var mark := _mark(row, fact, font_size)
	if mark:
		line.add_child(mark)
	var caption := _label(_title_of(row, fact), setting("label_color"), font_size)
	line.add_child(caption)
	var text := str(fact.get("text", ""))
	var value := _label(text if text else "—", row.get("color", setting("text_color")), font_size)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value.tooltip_text = text
	value.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(value)
	return line
