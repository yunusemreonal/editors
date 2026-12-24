@tool
class_name ProvinceMapData
extends Resource
## A complete strategy map: province pixels, provinces, states, countries and neighbors.
##
## Every pixel holds a province number (0 = empty). In the game it is loaded with
## `load("res://maps/map.res")`; the ProvinceMapView node draws it.

## A certain area of the pixels changed.
signal pixels_changed
## Province, state or country info changed (color, name, ownership).
signal info_changed

enum Ground { LAND, SEA, LAKE }
## Repeating built-in patterns of a terrain.
enum Motif { NONE, TREES, DUNES, REEDS, BLOCKS, CRACKS, STONES, STRIPES, CRYSTALS }
const MOTIF_NAMES := ["None", "Trees", "Dunes", "Reeds", "Buildings", "Cracks", "Stones", "Stripes", "Crystals"]
## Number of cells along the edge of a drawn pattern.
const MOTIF_SIDES := [8, 16, 32, 64]
## Number of terrains the shader can tell apart.
const MAX_TERRAINS := 31
## The most ground pictures on one map.
const MAX_GROUNDS := 32
## Look settings of a terrain. The record only holds the ones that differ from these; read them with look().
## motif: Motif index or a motifs key. grounds: ground pictures. ground_tint: 0 the picture's color, 1 the terrain's color.
const DEFAULT_LOOK := {
	"ground": Ground.LAND, "relief": 0.12, "blend": 0.35,
	"grounds": [], "ground_size": 48.0, "ground_tint": 0.0, "ground_light": 1.0, "ground_seamless": true,
	"motif": Motif.NONE, "motif2": Motif.NONE, "size": 1.0, "density": 1.0, "strength": 1.0,
}
## Before version 0.4 the look was kept in separate textures. 3.0 maps refer to them by index.
const OLD_PATTERNS := {
	"duz": {}, "tepeler": {"relief": 0.5}, "daglar": {"relief": 1.0}, "agaclar": {"motif": 1}, "sik_agaclar": {"motif": 1, "size": 0.8},
	"kum_dalgalari": {"motif": 2, "relief": 0.16}, "sazlar": {"motif": 3, "density": 0.45}, "yapilar": {"motif": 4, "density": 0.55},
	"kar": {"relief": 0.45}, "deniz": {"ground": 1, "relief": 0.0}, "gol": {"ground": 2, "relief": 0.0}, "catlaklar": {"motif": 5, "relief": 0.4},
}
## Starting definitions of a new map. Each map carries its own copy and can change it.
const DEFAULT_TERRAINS := {
	"plains": {"name": "Plains", "color": Color("#a9bd78"), "cost": 1.0},
	"hills": {"name": "Hills", "color": Color("#8fa368"), "relief": 0.5, "cost": 1.5},
	"mountain": {"name": "Mountain", "color": Color("#9a9186"), "relief": 1.0, "cost": 3.0},
	"forest": {"name": "Forest", "color": Color("#6f9160"), "motif": Motif.TREES, "cost": 1.6},
	"jungle": {"name": "Jungle", "color": Color("#4b8457"), "motif": Motif.TREES, "size": 0.8, "cost": 2.2},
	"desert": {"name": "Desert", "color": Color("#dcc58c"), "motif": Motif.DUNES, "relief": 0.16, "cost": 1.8},
	"marsh": {"name": "Marsh", "color": Color("#7f8d6d"), "motif": Motif.REEDS, "density": 0.45, "cost": 2.4},
	"urban": {"name": "Urban", "color": Color("#b3a696"), "motif": Motif.BLOCKS, "density": 0.55, "cost": 1.0},
	"snow": {"name": "Snow", "color": Color("#dfe6e8"), "relief": 0.45, "cost": 2.0},
	"ocean": {"name": "Sea", "color": Color("#3f6f8c"), "ground": Ground.SEA, "relief": 0.0, "cost": 1.0},
	"lake": {"name": "Lake", "color": Color("#5490a8"), "ground": Ground.LAKE, "relief": 0.0, "cost": 1.0},
}
## Visual themes. *_amount fields are between 0 and 1.
const DEFAULT_THEMES := {
	"classic": {
		"name": "Classic", "saturation": 1.0, "tint": Color("#eddaad"), "tint_amount": 0.0, "light": Color("#ffffff"), "stain": 0.0, "relief": 1.0,
		"sea": Color("#3f6f8c"), "sea_amount": 0.0, "shore": Color("#80bac2"), "shore_amount": 0.6, "hatch": Color("#2b4d63"), "hatch_amount": 0.0,
		"border": Color("#1a1c21"), "river": Color("#4587b8"), "strait": Color("#f3ead0"), "unknown": Color("#191c20"),
		"text": Color("#fdfaf0"), "text_halo": Color("#15171c"), "sea_text": Color("#dcebf2"), "font": "",
	},
	"parchment": {
		"name": "Parchment", "saturation": 0.6, "tint": Color("#edd9ad"), "tint_amount": 0.38, "light": Color("#fff5d6"), "stain": 1.0, "relief": 1.0,
		"sea": Color("#c7b58f"), "sea_amount": 1.0, "shore": Color("#c7b58f"), "shore_amount": 0.0, "hatch": Color("#806b4d"), "hatch_amount": 0.6,
		"border": Color("#452b17"), "river": Color("#5c6b6b"), "strait": Color("#4a3018"), "unknown": Color("#d5c29a"),
		"text": Color("#3a2513"), "text_halo": Color("#f5e6c2"), "sea_text": Color("#3a2513"), "font": "",
	},
}
## Info box of the clicked place (info_box.gd). corner: 0 top left, 1 top right, 2 bottom left, 3 bottom right.
## tabs: layers that get a tab at the top. rows: {source, label, text, icon, color, size, show_icon, hide_empty,
## style ("" row, "chip" icon strip), column ("" full, "left", "right")}; all except source are optional.
const DEFAULT_INFO_BOX := {
	"corner": 2, "margin": 8, "width": 420, "max_height": 0.85,
	"tabs": ["province", "state", "country"], "title": "name", "subtitle": "terrain", "title_right": "layer:state", "subtitle_right": "layer:country",
	"ribbon": true, "shield": true, "strip": "",
	"back": Color("#1d2833"), "opacity": 0.98, "back_image": "", "edge": Color("#b58c46"), "edge_width": 2, "round": 2, "padding": 8,
	"ribbon_color": Color("#44542b"), "heading_color": Color("#24456b"),
	"title_color": Color("#f3ead2"), "label_color": Color("#d3cdbd"), "text_color": Color("#ffffff"),
	"title_size": 19, "text_size": 14, "font": "", "serif": true, "gap": 3,
	"rows": [
		{"source": "resources", "style": "chip"}, {"source": "landscape"},
		{"source": "heading", "text": "Region", "column": "left"}, {"source": "area", "column": "left"}, {"source": "count", "column": "left"},
		{"source": "neighbors", "column": "left"}, {"source": "cost", "column": "left"}, {"source": "layers", "column": "left"},
		{"source": "heading", "text": "People and government", "column": "right"}, {"source": "fields", "column": "right"},
		{"source": "heading", "text": "Cities and buildings"}, {"source": "sites"},
		{"source": "heading", "text": "Status"}, {"source": "code"},
	],
}
const ICONS := "res://addons/map_workshop/icons/"
const TERRAIN_ICONS := ICONS + "terrain/"
const DEFAULT_SITE_TYPES := {
	"city": {"name": "City", "color": Color("#fff4d6"), "icon": ICONS + "city.svg"},
	"castle": {"name": "Castle", "color": Color("#d9dde3"), "icon": ICONS + "castle.svg"},
	"harbor": {"name": "Harbor", "color": Color("#a9d8ee"), "icon": ICONS + "harbor.svg"},
	"village": {"name": "Village", "color": Color("#e9cf9b"), "icon": ICONS + "village.svg"},
	"mine": {"name": "Mine", "color": Color("#e0b08a"), "icon": ICONS + "mine.svg"},
}
## Layers from smallest to largest. Each record names its owner in the layer above with that layer's key:
## province["state"], state["country"], country["realm"]...
const DEFAULT_LAYERS := {
	"province": {"name": "Province", "many": "Provinces"}, "state": {"name": "State", "many": "States"},
	"country": {"name": "Country", "many": "Countries"},
}
## Layers with their own variable and their order. Records of the others are in groups.
## "country" is ownership in the game: conquest, armies and the economy look at it.
const CORE_LAYERS := {"province": "provinces", "state": "states", "country": "countries", "realm": "realms"}
## The records' own fields; a layer key cannot be one of these.
const RESERVED_KEYS := ["name", "color", "data", "terrain", "occupier", "culture"]
## Dictionaries kept separately in every scenario (besides the provinces).
const SCENARIO_PARTS := ["states", "countries", "realms", "groups", "sites"]
## All dictionaries of the map that go into the undo history.
const PARTS := ["provinces", "states", "countries", "realms", "groups", "rivers", "straits", "sites", "motifs", "terrains", "resources", "fields", "site_types", "layers", "scenarios", "locked", "themes", "texts", "info_box"]
## Kinds of symmetry.
enum Symmetry { NONE, LEFT_RIGHT, TOP_BOTTOM, ROTATE }
## Path cost of crossing a river and a strait (in plains pixels).
const RIVER_DELAY := 20.0
const STRAIT_DELAY := 30.0
const TILE := 64
const MAX_SIZE := 2048
const FORMAT_VERSION := 1

@export_storage var format_version := FORMAT_VERSION
@export_storage var size := Vector2i.ZERO
@export_storage var packed_pixels := PackedByteArray()
## province number -> {name, color, terrain, state, data}. In code "province" is the smallest region;
## the name on screen is set by layers.
@export_storage var provinces: Dictionary = {}
## state number -> {name, color, country, data}
@export_storage var states: Dictionary = {}
## country number -> {name, color, data, realm}
@export_storage var countries: Dictionary = {}
## Optional top layer (empire, alliance): number -> {name, color, data}
@export_storage var realms: Dictionary = {}
## Records of layers added by the user: layer key -> {number -> {name, color, data}}
@export_storage var groups: Dictionary = {}
## Only for reading 3.0 maps; the layer inside layers is used now.
@export_storage var use_realms := false
## Borders with a river: border_key(province, province) -> true
@export_storage var rivers: Dictionary = {}
## Straits. Each is two coast points: PackedVector2Array([a, b])
@export_storage var straits: Array = []
## Sites placed on the map: number -> {type, name, pos, data}
@export_storage var sites: Dictionary = {}
## Patterns drawn by the user: key -> {name, side (number of cells), pixels (RGBA), own_colors}
@export_storage var motifs: Dictionary = {}
## Only for reading maps before 0.4; the look is inside the terrain now.
@export_storage var patterns: Dictionary = {}:
	set(value):
		patterns = value
		if terrains.values().any(func(terrain: Dictionary) -> bool: return terrain.has("pattern")):
			terrains = terrains
## Terrain types: key -> {name, color, cost (movement cost), photo (landscape in the info box, optional), icon (optional)} and DEFAULT_LOOK settings
@export_storage var terrains: Dictionary = {}:
	set(value):
		terrains = upgrade_terrains(value, patterns)
		patterns = {}
## Site types: key -> {name, color, icon}
@export_storage var site_types: Dictionary = {}:
	set(value):
		site_types = upgrade_icons(value)
## Layers, smallest to largest: key -> {name, many}
## Visual themes: key -> record in the form of DEFAULT_THEMES
@export_storage var themes: Dictionary = {}
## Theme of the map. The first theme if empty.
@export_storage var theme := ""
## Curved texts typed on the map: number -> {name, points (start, middle, end), size (map pixels), color (optional)}
@export_storage var texts: Dictionary = {}
## Rows and look of the info box; in the form of DEFAULT_INFO_BOX.
@export_storage var info_box: Dictionary = {}:
	set(value):
		info_box = value
		# Settings missing from an old record get their default.
		info_box.merge(DEFAULT_INFO_BOX.duplicate(true))
@export_storage var layers: Dictionary = {}:
	set(value):
		layers = upgrade_layers(value, use_realms or not realms.is_empty())
## Custom fields: key -> {name, color, type (number, text, list, flag), layer, shared, options}.
## The value is in the data dictionary of the record in that layer. shared: divided when the province is divided.
@export_storage var fields: Dictionary = {}
## Starting states: number -> {name, date, note, state}
@export_storage var scenarios: Dictionary = {}
@export_storage var active_scenario := 0
## Provinces locked against accidental changes in the editor: province number -> true
@export_storage var locked: Dictionary = {}
## Resource types: key -> {name, color, icon (file path), price}.
## The amount in a province is in provinces[id]["data"][key].
@export_storage var resources: Dictionary = {}:
	set(value):
		resources = upgrade_icons(value)
@export_storage var km_per_pixel := 5.0
## province number -> {area, center, rect, neighbors: {province: length of the shared border}}
@export_storage var stats: Dictionary = {}

var _px := PackedInt32Array()
var _tiles := {}


func _init() -> void:
	themes = DEFAULT_THEMES.duplicate(true)
	terrains = DEFAULT_TERRAINS.duplicate(true)
	site_types = DEFAULT_SITE_TYPES.duplicate(true)
	layers = DEFAULT_LAYERS.duplicate(true)
	info_box = DEFAULT_INFO_BOX.duplicate(true)


## Folders and file names of the built-in icons in old map files.
const OLD_ICON_FOLDERS := ["res://addons/harita_atolyesi/simgeler/", "res://addons/map_workshop/simgeler/"]
const OLD_ICONS := {
	"sehir": "city", "kale": "castle", "liman": "harbor", "koy": "village", "maden": "mine", "baskent": "capital", "fabrika": "factory",
	"havaalani": "airport", "isaret": "marker", "kule": "tower", "pazar": "market", "tapinak": "temple", "zindan": "dungeon",
}


## Turns built-in icons saved under the old name of the plugin folder into their current place.
static func upgrade_icons(value: Dictionary) -> Dictionary:
	for record: Dictionary in value.values():
		if record.has("icon"):
			var file: String = record["icon"]
			for folder: String in OLD_ICON_FOLDERS:
				if file.begins_with(folder):
					var old := file.trim_prefix(folder).get_basename()
					record["icon"] = ICONS + OLD_ICONS.get(old, old) + ".svg"
	return value


## Look setting of the terrain; the default if it is not in the record.
static func look(terrain: Dictionary, key: String) -> Variant:
	return terrain.get(key, DEFAULT_LOOK[key])


## Icon file of the terrain. If none was chosen: the built-in one of that name, otherwise the one it looks like.
static func terrain_icon(key: String, terrain: Dictionary) -> String:
	var chosen: String = terrain.get("icon", "")
	if chosen and ResourceLoader.exists(chosen):
		return chosen
	var kind := "plains"
	# A copy of the forest is called "forest_2".
	var named := key.rstrip("0123456789").trim_suffix("_")
	var motif: Variant = look(terrain, "motif")
	if DEFAULT_TERRAINS.has(named):
		kind = named
	elif look(terrain, "ground") != Ground.LAND:
		kind = "ocean" if look(terrain, "ground") == Ground.SEA else "lake"
	elif motif is int and motif in [Motif.TREES, Motif.DUNES, Motif.REEDS, Motif.BLOCKS]:
		kind = {Motif.TREES: "forest", Motif.DUNES: "desert", Motif.REEDS: "marsh", Motif.BLOCKS: "urban"}[motif]
	elif look(terrain, "relief") >= 0.75:
		kind = "mountain"
	elif look(terrain, "relief") >= 0.3:
		kind = "hills"
	return TERRAIN_ICONS + kind + ".svg"


## Moves the look of the old separate textures into the old terrains that refer to them.
static func upgrade_terrains(value: Dictionary, old_patterns := {}) -> Dictionary:
	for terrain: Dictionary in value.values():
		if not terrain.has("pattern"):
			continue
		var key: String = OLD_PATTERNS.keys()[terrain["pattern"]] if terrain["pattern"] is int else terrain["pattern"]
		var old: Dictionary = old_patterns.get(key, OLD_PATTERNS.get(key, {})).duplicate(true)
		terrain.erase("pattern")
		var picture: String = old.get("image", "")
		for part: String in ["motif", "motif2"]:
			# Old "Picture file" pattern: a ground picture that is only used for its light and dark.
			if is_same(old.get(part), 9):
				old[part] = Motif.NONE
				if picture:
					old["grounds"] = [picture]
					old["ground_size"] = 24.0 * old.get("size", 1.0)
					old["ground_tint"] = 1.0
		for setting: String in old:
			if setting not in ["name", "image"] and not (DEFAULT_LOOK.has(setting) and is_same(DEFAULT_LOOK[setting], old[setting])):
				terrain[setting] = old[setting]
	return value


## In 3.0 maps a layer was a [singular, plural] array and there was always a fourth.
static func upgrade_layers(value: Dictionary, keep_realm: bool) -> Dictionary:
	if value.is_empty() or not value.values()[0] is Array:
		return value
	var result := {}
	for key: String in value:
		if key != "realm" or keep_realm:
			result[key] = {"name": value[key][0], "many": value[key][1]}
	return result


class Graph extends AStar2D:
	var map: Resource
	## Lowest cost of one pixel; if the estimate exceeds the real cost the path would not be the shortest.
	var cheapest := 1.0

	func _estimate_cost(from: int, to: int) -> float:
		return get_point_position(from).distance_to(get_point_position(to)) * cheapest

	func _compute_cost(from: int, to: int) -> float:
		return map.step_cost(from, to)


# --- Queries for use in the game ----------------------------------------------


## Name of the layer on screen; empty if there is no such layer. kind: "province", "state", "country" or an added key
func layer(kind: String, many := false) -> String:
	return layers.get(kind, {}).get("many" if many else "name", "")


## All layers except the smallest, from small to large.
func upper_layers() -> Array:
	return layers.keys().slice(1)


## Key of the layer above (empty for the top one).
func layer_above(kind: String) -> String:
	var order := layers.keys()
	var at := order.find(kind)
	return order[at + 1] if at >= 0 and at + 1 < order.size() else ""


func layer_below(kind: String) -> String:
	var order := layers.keys()
	var at := order.find(kind)
	return order[at - 1] if at > 0 else ""


## One-line summary of how many provinces, states... there are.
func summary() -> String:
	var parts := PackedStringArray()
	for kind: String in layers:
		parts.append("%s: %d" % [layer(kind, true), records_of(kind).size()])
	return " · ".join(parts)


func records_of(kind: String) -> Dictionary:
	match kind:
		"province":
			return provinces
		"state":
			return states
		"country":
			return countries
		"realm":
			return realms
	return groups.get_or_add(kind, {})


## Number of the record the province belongs to in the given layer (0 if none).
func id_of(kind: String, province: int) -> int:
	return province if kind == "province" else _climb(kind, province, true)


## Goes up from the province. occupied: the occupying country replaces the state's country.
func _climb(kind: String, province: int, occupied: bool) -> int:
	var record: Dictionary = provinces.get(province, {})
	var occupier: int = record.get("occupier", 0) if occupied else 0
	for key: String in layers:
		if key == "province":
			continue
		var id: int = record.get(key, 0)
		if key == "country" and occupier > 0:
			id = occupier
		if key == kind:
			return id
		record = records_of(key).get(id, {})
	return 0


## Provinces of every record in the layer: number -> [provinces]
func members_of(kind: String) -> Dictionary:
	var result := {}
	for id: int in provinces:
		result.get_or_add(id_of(kind, id), []).append(id)
	return result


func realm_of(province: int) -> int:
	return id_of("realm", province)


## Value of the custom field in this province; null if it was not entered. If the field belongs to the country, the value of its country.
## Example: map.field_value("religion", province)
func field_value(key: String, province: int) -> Variant:
	var kind: String = fields[key]["layer"]
	return records_of(kind).get(id_of(kind, province), {}).get("data", {}).get(key)


## A null value deletes it. Emit info_changed afterwards to refresh the map.
func set_field_value(key: String, province: int, value: Variant) -> void:
	var kind: String = fields[key]["layer"]
	var record: Dictionary = records_of(kind).get(id_of(kind, province), {})
	if record.is_empty():
		return
	if value == null:
		record["data"].erase(key)
	else:
		record["data"][key] = value


## How the value looks on screen (the option's name for a list).
func field_text(key: String, value: Variant) -> String:
	if value == null:
		return ""
	match fields[key]["type"]:
		"list":
			return fields[key]["options"].get(value, {}).get("name", str(value))
		"flag":
			return "Yes" if value else "No"
		"number":
			return String.num(value, 2).trim_suffix(".0") if value is int or value is float else str(value)
	return str(value)


## Turns typed text into the type of the field; null if it does not fit.
func parse_field(key: String, raw: String) -> Variant:
	match fields[key]["type"]:
		"list":
			for option: String in fields[key]["options"]:
				if raw == option or raw == fields[key]["options"][option]["name"]:
					return option
			return null
		"flag":
			return {"yes": true, "true": true, "1": true, "no": false, "false": false, "0": false}.get(raw.to_lower())
		"number":
			return parse_value(raw) if raw.is_valid_float() else null
	return raw if raw else null


func site_province(site: int) -> int:
	return province_at(sites[site]["pos"])


func sites_in(province: int) -> Array:
	return sites.keys().filter(func(id: int) -> bool: return site_province(id) == province)


## Applies the scenario to the map: ownership, names, data and sites change.
func apply_scenario(id: int) -> void:
	var state: Dictionary = scenarios[id]["state"].duplicate(true)
	for part: String in SCENARIO_PARTS:
		set(part, state.get(part, {}))
	for province: int in provinces:
		var record: Dictionary = provinces[province]
		var saved: Dictionary = state["provinces"].get(province, {})
		record["name"] = saved.get("name", record["name"])
		for kind: String in upper_layers():
			record[kind] = saved.get(kind, 0)
		record["data"] = saved.get("data", {})
		record.erase("occupier")
		if saved.get("occupier", 0) > 0:
			record["occupier"] = saved["occupier"]
	active_scenario = id
	prune()
	info_changed.emit()


func province_at(point: Vector2) -> int:
	var cell := Vector2i(point.floor())
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
		return 0
	_unpack()
	return _px[cell.y * size.x + cell.x]


func neighbors_of(id: int) -> Array:
	return stats[id]["neighbors"].keys() if stats.has(id) else []


## Neighbors and provinces connected by a strait.
func connections_of(id: int) -> Array:
	var result := neighbors_of(id)
	for strait: PackedVector2Array in straits:
		var first := province_at(strait[0])
		var second := province_at(strait[1])
		if first == id:
			result.append(second)
		elif second == id:
			result.append(first)
	return result


## Amount of a resource in the province. Example: map.resource_amount(province, "chromium")
func resource_amount(id: int, key: String) -> float:
	var value: Variant = provinces.get(id, {}).get("data", {}).get(key, 0)
	return float(value) if value is int or value is float else 0.0


## Changes the amount; 0 removes the resource from the province. Emit info_changed afterwards to refresh the map.
func set_resource_amount(id: int, key: String, amount: float) -> void:
	if not provinces.has(id):
		return
	_write_amount(provinces[id], key, maxf(0.0, amount))


static func _read_amount(record: Dictionary, key: String) -> float:
	var value: Variant = record["data"].get(key, 0)
	return float(value) if value is int or value is float else 0.0


static func _write_amount(record: Dictionary, key: String, amount: float) -> void:
	if amount == 0.0:
		record["data"].erase(key)
	else:
		record["data"][key] = int(amount) if amount == floorf(amount) else amount


## Total amount in all provinces of the state.
func state_resource(state: int, key: String) -> float:
	var sum := 0.0
	for id in provinces_in_state(state):
		sum += resource_amount(id, key)
	return sum


## Total amount in all provinces of the country. Works for number fields too.
## Example: map.country_resource(country, "chromium")
func country_resource(country: int, key: String) -> float:
	var sum := 0.0
	for id in provinces_in_country(country):
		sum += resource_amount(id, key)
	return sum


## Total value of all resources of the country at their prices.
func country_resource_value(country: int) -> float:
	var sum := 0.0
	for key: String in resources:
		sum += country_resource(country, key) * float(resources[key]["price"])
	return sum


## Adds a new resource type and returns the key to use in code ("Crude Oil" -> "crude_oil").
func add_resource(title: String, color := Color.WHITE, price := 1.0, key := "") -> String:
	if key.is_empty():
		key = key_for(title)
	if not resources.has(key):
		resources[key] = {"name": title, "color": color, "icon": "", "price": price}
	return key


func remove_resource(key: String) -> void:
	resources.erase(key)
	_erase_data(key, "province")


func remove_field(key: String) -> void:
	_erase_data(key, fields[key]["layer"])
	fields.erase(key)


func _erase_data(key: String, kind: String) -> void:
	for records: Dictionary in versions_of(kind):
		for record: Dictionary in records.values():
			record["data"].erase(key)


## Records of the layer on the map and their counterparts stored in the other scenarios.
func versions_of(kind: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for world in _worlds():
		result.append(_records_in(world, kind))
	return result


## The state on the map and the other scenarios, with the same dictionary names.
func _worlds() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"provinces": provinces, "states": states, "countries": countries, "realms": realms, "groups": groups}]
	for id: int in scenarios:
		if id != active_scenario:
			result.append(scenarios[id]["state"])
	return result


static func _records_in(world: Dictionary, kind: String) -> Dictionary:
	if CORE_LAYERS.has(kind):
		return world.get_or_add(CORE_LAYERS[kind], {})
	return world.get_or_add("groups", {}).get_or_add(kind, {})


## A dictionary on the map and its counterparts stored in the other scenarios.
func _all_versions(part: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = [get(part)]
	for id: int in scenarios:
		if id != active_scenario:
			result.append(scenarios[id]["state"].get_or_add(part, {}))
	return result


## Makes a key for code from the name ("Crude Oil" -> "crude_oil").
static func key_for(title: String) -> String:
	var text := title.strip_edges().replace("İ", "i").to_lower()
	var plain := {"ı": "i", "ğ": "g", "ü": "u", "ş": "s", "ö": "o", "ç": "c"}
	var key := ""
	for letter in text:
		letter = plain.get(letter, letter)
		key += letter if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") else "_"
	while key.contains("__"):
		key = key.replace("__", "_")
	return key.trim_prefix("_").trim_suffix("_")


## Fields divided on splitting and summed on merging: resources and shared numbers.
func shared_keys() -> Array:
	return resources.keys() + fields.keys().filter(func(key: String) -> bool:
		return fields[key]["layer"] == "province" and fields[key].get("shared", false))


## Divides the amounts of a split province among the pieces by area (the total does not change) and
## connects its paths to the right piece. ids[0] is the old province; analyze must have been called first.
func share_split(ids: Array) -> void:
	var whole := 0.0
	for id: int in ids:
		whole += stats[id]["area"]
	for records in _all_versions("provinces"):
		if not records.has(ids[0]):
			continue
		for key: String in shared_keys():
			var amount := _read_amount(records[ids[0]], key)
			if amount == 0.0:
				continue
			var left := amount
			for i in range(1, ids.size()):
				var part := floorf(amount * stats[ids[i]]["area"] / whole)
				_write_amount(records[ids[i]], key, part)
				left -= part
			_write_amount(records[ids[0]], key, left)


## Gathers the shared amounts of provinces to be merged in the first one.
func merge_amounts(ids: Array) -> void:
	for records in _all_versions("provinces"):
		if not records.has(ids[0]):
			continue
		for key: String in shared_keys():
			var sum := 0.0
			for id: int in ids:
				if records.has(id):
					sum += _read_amount(records[id], key)
			_write_amount(records[ids[0]], key, sum)


## Defined resources in the province: key -> amount.
func resources_in(id: int) -> Dictionary:
	var result := {}
	for key: String in resources:
		var amount := resource_amount(id, key)
		if amount > 0.0:
			result[key] = amount
	return result


static func border_key(a: int, b: int) -> int:
	return (mini(a, b) << 24) | maxi(a, b)


func has_river(a: int, b: int) -> bool:
	return rivers.has(border_key(a, b))


## Cost of walking between two provinces that touch or are connected by a strait.
func step_cost(from: int, to: int) -> float:
	var effort: float = (terrains[provinces[from]["terrain"]]["cost"] + terrains[provinces[to]["terrain"]]["cost"]) * 0.5
	var cost := center_of(from).distance_to(center_of(to)) * effort
	if has_river(from, to):
		cost += RIVER_DELAY
	if not stats[from]["neighbors"].has(to):
		cost += STRAIT_DELAY
	return cost


## Provinces at most `distance` steps away from the given ones (themselves included). For field of view.
func provinces_within(ids: Array, distance: int) -> Array:
	var found := {}
	var edge := ids
	for id: int in ids:
		found[id] = true
	for step in distance:
		var next := []
		for id: int in edge:
			for other: int in neighbors_of(id):
				if not found.has(other):
					found[other] = true
					next.append(other)
		edge = next
	return found.keys()


func center_of(id: int) -> Vector2:
	return stats[id]["center"] if stats.has(id) else Vector2.ZERO


func area_km2(id: int) -> float:
	return stats[id]["area"] * km_per_pixel * km_per_pixel if stats.has(id) else 0.0


func is_water(id: int) -> bool:
	return provinces.has(id) and is_water_terrain(provinces[id]["terrain"])


func is_locked(id: int) -> bool:
	return locked.has(id)


func is_water_terrain(key: String) -> bool:
	return ground_of(key) != Ground.LAND


## Ground of the terrain: land, sea or lake. Comes from its texture.
func ground_of(terrain: String) -> Ground:
	return look(terrains[terrain], "ground")


## Key of the first land (or water) terrain.
func default_terrain(water := false) -> String:
	for key: String in terrains:
		if is_water_terrain(key) == water:
			return key
	return terrains.keys()[0]


## Is it a land province next to the sea (not a lake)?
func is_coastal(id: int) -> bool:
	if is_water(id):
		return false
	for other: int in neighbors_of(id):
		if ground_of(provinces[other]["terrain"]) == Ground.SEA:
			return true
	return false


func state_of(id: int) -> int:
	return id_of("state", id)


## Owner of the province. The occupier if it was occupied with set_province_owner, otherwise the state's country.
func country_of(id: int) -> int:
	return id_of("country", id)


## The original country of the province, ignoring occupation.
func home_country_of(id: int) -> int:
	return _climb("country", id, false)


## Puts the lower-layer record the province is in under record target (0: detaches it).
## Example: assign("country", province, 3) gives the province's state to country 3. false if there is no record to attach.
func assign(kind: String, province: int, target: int) -> bool:
	var below := layer_below(kind)
	var record: Dictionary = records_of(below).get(id_of(below, province), {}) if below else {}
	if record.is_empty():
		return false
	record[kind] = target
	return true


func provinces_in_state(state: int) -> Array[int]:
	var result: Array[int] = []
	for id: int in provinces:
		if state_of(id) == state:
			result.append(id)
	return result


func provinces_in_country(country: int) -> Array[int]:
	var result: Array[int] = []
	for id: int in provinces:
		if country_of(id) == country:
			result.append(id)
	return result


## Give a single province to another country in the game. With 0 it returns to its state's country.
func set_province_owner(id: int, country: int) -> void:
	if not provinces.has(id):
		return
	if country > 0:
		provinces[id]["occupier"] = country
	else:
		provinces[id].erase("occupier")
	info_changed.emit()


## Give a whole state to another country in the game.
func set_state_owner(state: int, country: int) -> void:
	for id in provinces_in_state(state):
		assign("country", id, country)
	info_changed.emit()


## Cheapest path between two provinces (including the first and last). Empty if there is no path.
func find_path(from: int, to: int, allow_land := true, allow_water := false) -> PackedInt64Array:
	var graph := Graph.new()
	graph.map = self
	var lowest := INF
	for terrain: Dictionary in terrains.values():
		lowest = minf(lowest, terrain["cost"])
	graph.cheapest = lowest
	for id: int in stats:
		if not provinces.has(id):
			continue
		var water := is_water(id)
		if (water and allow_water) or (not water and allow_land):
			graph.add_point(id, center_of(id))
	for id in graph.get_point_ids():
		for other: int in neighbors_of(id):
			if other > id and graph.has_point(other):
				graph.connect_points(id, other)
	for strait: PackedVector2Array in straits:
		var first := province_at(strait[0])
		var second := province_at(strait[1])
		if allow_land and graph.has_point(first) and graph.has_point(second):
			graph.connect_points(first, second)
	if not graph.has_point(from) or not graph.has_point(to):
		return PackedInt64Array()
	return graph.get_id_path(from, to)


# --- Setup and saving ---------------------------------------------------------


func create_blank(new_size: Vector2i) -> void:
	size = new_size.clamp(Vector2i(64, 64), Vector2i(MAX_SIZE, MAX_SIZE))
	_px = PackedInt32Array()
	_px.resize(size.x * size.y)
	for part: String in ["provinces", "states", "countries", "realms", "groups", "rivers", "sites", "scenarios", "locked", "texts"]:
		set(part, {})
	straits = []
	active_scenario = 0
	analyze()


func set_pixels(new_size: Vector2i, pixels: PackedInt32Array) -> void:
	size = new_size
	_px = pixels
	analyze()


func pixels() -> PackedInt32Array:
	_unpack()
	return _px


## Writes id to the given pixels. analyze must be called afterwards.
func put(cells: PackedInt32Array, id: int) -> void:
	_unpack()
	var pixels_ref := _px
	for i in cells:
		pixels_ref[i] = id
	_px = pixels_ref


## Replaces all pixels, same size. analyze must be called afterwards.
func put_all(pixels_new: PackedInt32Array) -> void:
	_px = pixels_new


## Changes the frame of the map. area is in the old coordinates: what sticks out is added empty,
## what is left out is cropped. Returns the indices of the newly added empty pixels.
func resize(area: Rect2i) -> PackedInt32Array:
	_unpack()
	var old_size := size
	var old := _px
	var fresh := PackedInt32Array()
	fresh.resize(area.size.x * area.size.y)
	var added := PackedInt32Array()
	for y in area.size.y:
		var from_y := y + area.position.y
		for x in area.size.x:
			var from_x := x + area.position.x
			if from_x >= 0 and from_y >= 0 and from_x < old_size.x and from_y < old_size.y:
				fresh[y * area.size.x + x] = old[from_y * old_size.x + from_x]
			else:
				added.append(y * area.size.x + x)
	var shift := Vector2(area.position)
	for placed in _all_versions("sites"):
		for id: int in placed.keys():
			placed[id]["pos"] -= shift
			if not Rect2(Vector2.ZERO, area.size).has_point(placed[id]["pos"]):
				placed.erase(id)
	for id: int in texts.keys():
		texts[id]["points"] = Transform2D(0.0, -shift) * texts[id]["points"]
		if not Rect2(Vector2.ZERO, area.size).has_point(texts[id]["points"][1]):
			texts.erase(id)
	straits = straits.map(func(strait: PackedVector2Array) -> PackedVector2Array:
		return PackedVector2Array([strait[0] - shift, strait[1] - shift]))
	set_pixels(area.size, fresh)
	return added


func make_texture_image() -> Image:
	_unpack()
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, _px.to_byte_array())


## Compresses the pixels before writing to disk.
func pack() -> void:
	_unpack()
	store_scenario()
	packed_pixels = _px.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD)


func is_valid() -> bool:
	if size.x < 1 or size.y < 1 or size.x > MAX_SIZE or size.y > MAX_SIZE:
		return false
	_unpack()
	return _px.size() == size.x * size.y


func snapshot() -> Dictionary:
	_unpack()
	var step := {
		"size": size, "pixels": _px.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD),
		"km": km_per_pixel, "theme": theme, "scenario": active_scenario,
	}
	for part: String in PARTS:
		step[part] = get(part).duplicate(true)
	return step


func restore(step: Dictionary, current: Dictionary) -> void:
	for part: String in PARTS:
		set(part, step[part].duplicate(true))
	km_per_pixel = step["km"]
	theme = step["theme"]
	active_scenario = step["scenario"]
	if step["size"] != size or step["pixels"] != current["pixels"]:
		size = step["size"]
		var length := size.x * size.y * 4
		_px = step["pixels"].decompress(length, FileAccess.COMPRESSION_ZSTD).to_int32_array()
		analyze()
		pixels_changed.emit()
	info_changed.emit()


func _unpack() -> void:
	if _px.is_empty() and not packed_pixels.is_empty():
		_px = packed_pixels.decompress(size.x * size.y * 4, FileAccess.COMPRESSION_ZSTD).to_int32_array()


# --- Adding and removing records ----------------------------------------------


func add_province(terrain := "", state := 0) -> int:
	var id := _next_id(provinces)
	provinces[id] = {
		"name": "%s %d" % [layer("province"), id], "color": color_for(id, 0.38, 0.78),
		"terrain": terrain if terrain else default_terrain(), "data": {},
	}
	if layers.size() > 1:
		provinces[id][layer_above("province")] = state
	return id


## Adds a new record to an upper layer. parent: its owner in the layer above that.
func add_group(kind: String, title := "", parent := 0) -> int:
	var records := records_of(kind)
	var id := _next_id(records)
	var shift: int = {"state": 5, "country": 11, "realm": 4}.get(kind, 7)
	records[id] = {
		"name": title if title else "%s %d" % [layer(kind), id], "data": {},
		"color": color_for(id + shift, 0.58 if kind == "country" else 0.45, 0.75),
	}
	if layer_above(kind):
		records[id][layer_above(kind)] = parent
	return id


func remove_group(kind: String, id: int) -> void:
	records_of(kind).erase(id)
	for record: Dictionary in records_of(layer_below(kind)).values():
		if record.get(kind, 0) == id:
			record[kind] = 0
	if kind == "country":
		for province: Dictionary in provinces.values():
			if province.get("occupier", 0) == id:
				province.erase("occupier")


# --- Layers -------------------------------------------------------------------

## Adds a new layer right above the `below` layer (at the top if empty) and returns its key.
## If it goes in between, one is made for every record above, so none is left without an owner.
func add_layer(title: String, below := "", many := "", key := "") -> String:
	var order := layers.keys()
	var at := order.find(below) + 1 if below in order else order.size()
	if key.is_empty():
		key = _new_layer_key(title, at)
	below = order[at - 1]
	var above: String = order[at] if at < order.size() else ""
	for world in _worlds():
		var fresh := _records_in(world, key)
		fresh.clear()
		var made := {}
		for record: Dictionary in _records_in(world, below).values():
			var parent: int = record.get(above, 0) if above else 0
			record[key] = 0
			if parent == 0:
				continue
			record[above] = 0
			if not made.has(parent):
				made[parent] = fresh.size() + 1
				var model: Dictionary = _records_in(world, above).get(parent, {})
				fresh[made[parent]] = {
					"name": model.get("name", title), "data": {}, above: parent,
					"color": color_for(made[parent] + 7, 0.45, 0.75),
				}
			record[key] = made[parent]
	var next := {}
	for i in order.size() + 1:
		if i == at:
			next[key] = {"name": title, "many": many if many else plural_of(title)}
		if i < order.size():
			next[order[i]] = layers[order[i]]
	layers = next
	return key


## Deletes a layer with its records. What is below attaches directly to what is above. The first layer cannot be deleted.
func remove_layer(kind: String) -> void:
	if kind == "province" or not layers.has(kind):
		return
	var below := layer_below(kind)
	var above := layer_above(kind)
	for field: String in fields.keys():
		if fields[field]["layer"] == kind:
			remove_field(field)
	for world in _worlds():
		var gone := _records_in(world, kind)
		for record: Dictionary in _records_in(world, below).values():
			if above:
				record[above] = gone.get(record.get(kind, 0), {}).get(above, 0)
			record[kind] = 0
		gone.clear()
		if kind == "country":
			for province: Dictionary in world["provinces"].values():
				province.erase("occupier")
	layers.erase(kind)
	groups.erase(kind)


## Uses an idle core layer if it fits the order; for example if the country layer is deleted and
## "Kingdom" is added in its place, conquest and armies keep working.
func _new_layer_key(title: String, at: int) -> String:
	var order := layers.keys()
	var core := CORE_LAYERS.keys()
	for key: String in ["country", "state", "realm"]:
		var fits := not order.has(key)
		for i in order.size():
			if core.has(order[i]) and (core.find(order[i]) < core.find(key)) != (i < at):
				fits = false
		if fits:
			return key
	var base := key_for(title)
	var result := base if base else "layer"
	var number := 2
	while layers.has(result) or result in RESERVED_KEYS or CORE_LAYERS.has(result):
		result = "%s_%d" % [base, number]
		number += 1
	return result


## English plural: County -> Counties, State -> States
static func plural_of(title: String) -> String:
	var lower := title.to_lower()
	if lower.length() > 1 and lower.ends_with("y") and not lower[-2] in "aeiou":
		return title.left(-1) + "ies"
	for ending: String in ["s", "x", "z", "ch", "sh"]:
		if lower.ends_with(ending):
			return title + "es"
	return title + "s"


func add_state(title := "", country := 0) -> int:
	var id := add_group("state", title)
	if country > 0 and layer_above("state") == "country":
		states[id]["country"] = country
	return id


func add_country(title := "") -> int:
	return add_group("country", title)


func add_realm(title := "") -> int:
	return add_group("realm", title)


func remove_state(id: int) -> void:
	remove_group("state", id)


func remove_country(id: int) -> void:
	remove_group("country", id)


func remove_realm(id: int) -> void:
	remove_group("realm", id)


## Adds curved text to the map. points: start, middle and end point.
func add_text(title: String, points: PackedVector2Array, text_size: float) -> int:
	var id := _next_id(texts)
	texts[id] = {"name": title, "points": points, "size": text_size}
	return id


## Line of the text: a smooth curve through three points.
static func text_curve(points: PackedVector2Array) -> PackedVector2Array:
	var pull := points[1] * 2.0 - (points[0] + points[2]) * 0.5
	var curve := PackedVector2Array()
	for i in 33:
		var t := i / 32.0
		curve.append(points[0].lerp(pull, t).lerp(pull.lerp(points[2], t), t))
	return curve


## Places a site. If no name is given it takes the name of the province it is in.
func add_site(type: String, pos: Vector2, title := "") -> int:
	var id := _next_id(sites)
	sites[id] = {
		"type": type, "pos": pos, "data": {},
		"name": title if title else provinces.get(province_at(pos), {}).get("name", site_types[type]["name"]),
	}
	return id


## Adds an empty drawn pattern; returns its key.
func add_motif(title: String, side := 16) -> String:
	var key := key_for(title)
	var number := 2
	while motifs.has(key):
		key = "%s_%d" % [key_for(title), number]
		number += 1
	var pixels_blank := PackedByteArray()
	pixels_blank.resize(side * side * 4)
	motifs[key] = {"name": title, "side": side, "pixels": pixels_blank, "own_colors": true}
	return key


## Names of the terrains that use the pattern.
func motif_users(key: String) -> PackedStringArray:
	var names := PackedStringArray()
	for terrain: Dictionary in terrains.values():
		if is_same(look(terrain, "motif"), key) or is_same(look(terrain, "motif2"), key):
			names.append(terrain["name"])
	return names


## Deletes the drawing; terrains that use it are left without a pattern.
func remove_motif(key: String) -> void:
	motifs.erase(key)
	for terrain: Dictionary in terrains.values():
		for part: String in ["motif", "motif2"]:
			if is_same(look(terrain, part), key):
				terrain[part] = Motif.NONE


## Copies the terrain with its drawings; changing the copy does not affect the original. Returns the new key.
func copy_terrain(key: String) -> String:
	var number := 2
	while terrains.has("%s_%d" % [key, number]):
		number += 1
	var fresh := "%s_%d" % [key, number]
	var record: Dictionary = terrains[key].duplicate(true)
	record["name"] = "%s %d" % [terrains[key]["name"], number]
	for part: String in ["motif", "motif2"]:
		var motif: Variant = look(record, part)
		if motif is String and motifs.has(motif):
			var twin := add_motif(motifs[motif]["name"] + " %d" % number)
			var title: String = motifs[twin]["name"]
			motifs[twin] = motifs[motif].duplicate(true)
			motifs[twin]["name"] = title
			record[part] = twin
	terrains[fresh] = record
	return fresh


## Deletes the site type and all of its sites on the map.
func remove_site_type(key: String) -> void:
	site_types.erase(key)
	for placed in _all_versions("sites"):
		for id: int in placed.keys():
			if placed[id]["type"] == key:
				placed.erase(id)


# --- Scenarios ----------------------------------------------------------------


## Makes a new scenario from a copy of the current state and switches to it. The first scenario is the map itself.
func add_scenario(title: String, date := "") -> int:
	store_scenario()
	var id := _next_id(scenarios)
	scenarios[id] = {"name": title, "date": date, "note": "", "state": {}}
	active_scenario = id
	store_scenario()
	return id


## Switches scenarios in the editor: writes the changes to the old one, loads the new one.
func switch_scenario(id: int) -> void:
	store_scenario()
	apply_scenario(id)


func remove_scenario(id: int) -> void:
	scenarios.erase(id)
	if id == active_scenario:
		active_scenario = 0
		if not scenarios.is_empty():
			apply_scenario(scenarios.keys()[0])


## Writes the state on the map to the active scenario.
func store_scenario() -> void:
	if not scenarios.has(active_scenario):
		return
	var saved := {}
	for id: int in provinces:
		var record: Dictionary = provinces[id]
		saved[id] = {"name": record["name"], "occupier": record.get("occupier", 0), "data": record["data"].duplicate(true)}
		for kind: String in upper_layers():
			saved[id][kind] = record.get(kind, 0)
	var state := {"provinces": saved}
	for part: String in SCENARIO_PARTS:
		state[part] = get(part).duplicate(true)
	scenarios[active_scenario]["state"] = state


## Deletes provinces with no pixels left on the map and rivers and straits that are no longer valid.
func prune() -> void:
	for id: int in provinces.keys():
		if not stats.has(id):
			provinces.erase(id)
		elif is_water(id) and layers.size() > 1:
			provinces[id][layer_above("province")] = 0
	for saved: Dictionary in _all_versions("provinces") + ([locked] as Array[Dictionary]):
		for id: int in saved.keys():
			if not provinces.has(id):
				saved.erase(id)
	for key: int in rivers.keys():
		if not can_have_river(key >> 24, key & 0xFFFFFF):
			rivers.erase(key)
	straits = straits.filter(func(strait: PackedVector2Array) -> bool:
		return strait_problem(province_at(strait[0]), province_at(strait[1])).is_empty())


## A river only runs between two land provinces that touch.
func can_have_river(a: int, b: int) -> bool:
	return provinces.has(a) and provinces.has(b) and stats.has(a) and stats[a]["neighbors"].has(b) and not is_water(a) and not is_water(b)


func strait_problem(a: int, b: int) -> String:
	if not provinces.has(a) or not provinces.has(b) or is_water(a) or is_water(b):
		return "Both ends of a strait must be on land."
	if a == b:
		return "End the strait in another region."
	if stats[a]["neighbors"].has(b):
		return "These regions are already neighbors."
	return ""


## Connects two provinces at their nearest coasts. Returns a description if there is a problem.
func add_strait(a: int, b: int) -> String:
	var problem := strait_problem(a, b)
	if not problem.is_empty():
		return problem
	if b in connections_of(a):
		return "There is already a strait between these regions."
	var first_shore := _shore(a)
	var second_shore := _shore(b)
	var best := PackedVector2Array([center_of(a), center_of(b)])
	var best_distance := INF
	for p in first_shore:
		for q in second_shore:
			var distance := p.distance_squared_to(q)
			if distance < best_distance:
				best_distance = distance
				best = PackedVector2Array([p, q])
	straits.append(best)
	return ""


## Connects separate land masses with the shortest straits; returns how many were added.
func connect_islands() -> int:
	var part := {}
	var parts := 0
	var coast: Array[int] = []
	for id: int in provinces:
		if is_water(id) or not stats.has(id):
			continue
		for other: int in neighbors_of(id):
			if is_water(other):
				coast.append(id)
				break
		if part.has(id):
			continue
		var queue: Array[int] = [id]
		part[id] = parts
		while not queue.is_empty():
			for other: int in connections_of(queue.pop_back()):
				if not part.has(other) and not is_water(other):
					part[other] = parts
					queue.append(other)
		parts += 1
	var best := {}
	for i in coast.size():
		var first_center := center_of(coast[i])
		for j in range(i + 1, coast.size()):
			if part[coast[i]] == part[coast[j]]:
				continue
			var key := border_key(part[coast[i]], part[coast[j]])
			var distance := first_center.distance_squared_to(center_of(coast[j]))
			if not best.has(key) or distance < best[key][0]:
				best[key] = [distance, coast[i], coast[j]]
	var links := best.values()
	links.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var root := range(parts)
	var added := 0
	for link: Array in links:
		var first: int = root[part[link[1]]]
		var second: int = root[part[link[2]]]
		if first != second and add_strait(link[1], link[2]).is_empty():
			added += 1
			for i in parts:
				if root[i] == second:
					root[i] = first
	return added


func _shore(id: int) -> PackedVector2Array:
	_unpack()
	var points := PackedVector2Array()
	var area: Rect2i = stats[id]["rect"]
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var i := y * size.x + x
			if _px[i] != id:
				continue
			for side in _around(i):
				if _px[side] != id:
					points.append(Vector2(x + 0.5, y + 0.5))
					break
	if points.size() <= 250:
		return points
	var thinned := PackedVector2Array()
	for i in 250:
		thinned.append(points[i * points.size() / 250])
	return thinned


## Turns game data lines ("key = value") into a dictionary.
static func parse_data(text: String) -> Dictionary:
	var data := {}
	for line in text.split("\n", false):
		var split := line.find("=")
		var key := line.left(split).strip_edges() if split > 0 else ""
		if not key.is_empty():
			data[key] = parse_value(line.substr(split + 1).strip_edges())
	return data


static func parse_value(raw: String) -> Variant:
	if raw.is_valid_int():
		return raw.to_int()
	if raw.is_valid_float():
		return raw.to_float()
	if raw in ["true", "false"] or raw.begins_with("[") or raw.begins_with("{"):
		var json := JSON.new()
		return json.data if json.parse(raw) == OK else raw
	return raw


static func value_text(value: Variant) -> String:
	return value if value is String else JSON.stringify(value)


static func color_for(index: int, saturation: float, value: float) -> Color:
	return Color.from_hsv(fmod(index * 0.61803399, 1.0), saturation + 0.1 * sin(index * 2.3), value + 0.1 * sin(index * 1.7))


func _next_id(records: Dictionary) -> int:
	var highest := 0
	for id: int in records:
		highest = maxi(highest, id)
	return highest + 1


# --- Pixel editing. Each returns the changed area. ----------------------------


## A round brush stroke from a to b. protected: provinces that must not be painted over.
func paint(a: Vector2, b: Vector2, radius: float, id: int, protected: Dictionary) -> Rect2i:
	_unpack()
	var area := Rect2i(Vector2i((a.min(b) - Vector2.ONE * radius).floor()), Vector2i.ZERO)
	area.end = Vector2i((a.max(b) + Vector2.ONE * radius).ceil()) + Vector2i.ONE
	area = area.intersection(Rect2i(Vector2i.ZERO, size))
	var pixels_ref := _px
	var along := b - a
	var length := along.length_squared()
	var limit := radius * radius
	for y in range(area.position.y, area.end.y):
		var row := y * size.x
		for x in range(area.position.x, area.end.x):
			var offset := Vector2(x + 0.5, y + 0.5) - a
			if length > 0.0:
				offset -= along * clampf(offset.dot(along) / length, 0.0, 1.0)
			if offset.length_squared() <= limit:
				var old := pixels_ref[row + x]
				if old != id and not protected.has(old):
					pixels_ref[row + x] = id
	_px = pixels_ref
	return area


## Smooths the borders under the brush by following the majority.
func smooth_borders(center: Vector2, radius: float, protected := {}) -> Rect2i:
	_unpack()
	var area := Rect2i(Vector2i((center - Vector2.ONE * radius).floor()), Vector2i.ONE * (ceili(radius * 2.0) + 1))
	area = area.intersection(Rect2i(Vector2i(2, 2), size - Vector2i(4, 4)))
	var source := _px.duplicate()
	var pixels_ref := _px
	var width := size.x
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var i := y * width + x
			var id := source[i]
			if source[i - 2] == id and source[i + 2] == id and source[i - 2 * width] == id and source[i + 2 * width] == id:
				continue
			if Vector2(x + 0.5, y + 0.5).distance_squared_to(center) > radius * radius:
				continue
			# Very small provinces must not vanish while smoothing.
			if stats.has(id) and stats[id]["area"] < 60:
				continue
			var counts := {}
			for dy in range(-2, 3):
				for j in range(i + dy * width - 2, i + dy * width + 3):
					counts[source[j]] = counts.get(source[j], 0) + 1
			var best := id
			for other: int in counts:
				if counts[other] > counts.get(best, 0):
					best = other
			if not protected.has(id) and not protected.has(best):
				pixels_ref[i] = best
	_px = pixels_ref
	return area


## Makes the borders under the brush jagged. source: the pixels at the start of the stroke;
## passing the same place twice does not spoil the result. kind: symmetry kind for a mirrored stroke.
func roughen_borders(source: PackedInt32Array, center: Vector2, radius: float, kind := Symmetry.NONE, protected := {}) -> Rect2i:
	_unpack()
	var area := Rect2i(Vector2i((center - Vector2.ONE * radius).floor()), Vector2i.ONE * (ceili(radius * 2.0) + 1))
	area = area.intersection(Rect2i(Vector2i.ZERO, size))
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	noise.fractal_octaves = 2
	var flip := Vector2(-1.0 if kind in [Symmetry.LEFT_RIGHT, Symmetry.ROTATE] else 1.0, -1.0 if kind in [Symmetry.TOP_BOTTOM, Symmetry.ROTATE] else 1.0)
	var pixels_ref := _px
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var point := Vector2(x + 0.5, y + 0.5)
			if point.distance_squared_to(center) > radius * radius:
				continue
			var base := mirror_point(point, kind)
			var offset := Vector2(noise.get_noise_2dv(base), noise.get_noise_2d(base.x + 700.0, base.y)) * 9.0 * flip
			var from := Vector2i((point + offset).floor()).clamp(Vector2i.ZERO, size - Vector2i.ONE)
			var id := source[from.y * size.x + from.x]
			if not protected.has(id) and not protected.has(source[y * size.x + x]):
				pixels_ref[y * size.x + x] = id
	_px = pixels_ref
	return area


func mirror_point(point: Vector2, kind: Symmetry) -> Vector2:
	match kind:
		Symmetry.LEFT_RIGHT:
			return Vector2(size.x - point.x, point.y)
		Symmetry.TOP_BOTTOM:
			return Vector2(point.x, size.y - point.y)
		Symmetry.ROTATE:
			return Vector2(size) - point
	return point


## Mirrors the left (or top) half onto the other half. Provinces touching the axis stay shared by both halves.
func symmetrize(kind: Symmetry) -> void:
	_unpack()
	if kind == Symmetry.NONE:
		return
	var width := size.x
	var total := _px.size()
	var vertical := kind == Symmetry.TOP_BOTTOM
	var half := (size.y + 1) / 2 if vertical else (width + 1) / 2
	var twins := {0: 0}
	if kind != Symmetry.ROTATE:
		for i in (width if vertical else size.y):
			var id := _px[(half - 1) * width + i] if vertical else _px[i * width + half - 1]
			twins[id] = id
	# Records of provinces touching the axis are shared by both halves.
	var shared := {}
	for layer_kind: String in upper_layers():
		shared[layer_kind] = {0: 0}
		for id: int in twins:
			if id > 0 and not is_water(id):
				var group := _climb(layer_kind, id, false)
				shared[layer_kind][group] = group
	var second := layer_above("province")
	var old_rivers := rivers
	var pixels_ref := _px
	for y in range(half if vertical else 0, size.y):
		for x in range(0 if vertical else half, width):
			var i := y * width + x
			var from := (size.y - 1 - y) * width + x
			if kind == Symmetry.LEFT_RIGHT:
				from = y * width + width - 1 - x
			elif kind == Symmetry.ROTATE:
				from = total - 1 - i
			var id := pixels_ref[from]
			if not twins.has(id):
				twins[id] = clone_province(id)
				var twin: Dictionary = provinces[twins[id]]
				twin["name"] = provinces[id]["name"] + " II"
				twin["color"] = provinces[id]["color"]
				twin.erase("occupier")
				if second:
					twin[second] = _twin_group(second, twin.get(second, 0), shared)
			pixels_ref[i] = twins[id]
	_px = pixels_ref
	rivers = {}
	for key: int in old_rivers:
		var a := key >> 24
		var b := key & 0xFFFFFF
		if twins.has(a) and twins.has(b):
			rivers[key] = true
			rivers[border_key(twins[a], twins[b])] = true
	for id: int in sites.keys():
		var site: Dictionary = sites[id]
		if (site["pos"].y if vertical else site["pos"].x) >= half:
			sites.erase(id)
			continue
		var mirrored := mirror_point(site["pos"], kind)
		if mirrored.distance_to(site["pos"]) > 4.0:
			var twin := add_site(site["type"], mirrored, site["name"] + " II")
			sites[twin]["data"] = site["data"].duplicate(true)
	var kept := []
	for strait: PackedVector2Array in straits:
		var edge := maxf(strait[0].y, strait[1].y) if vertical else maxf(strait[0].x, strait[1].x)
		if edge < half:
			kept.append(strait)
			kept.append(PackedVector2Array([mirror_point(strait[0], kind), mirror_point(strait[1], kind)]))
	straits = kept
	analyze()
	prune()
	for layer_kind: String in upper_layers():
		var used := members_of(layer_kind)
		for group: int in records_of(layer_kind).keys():
			if not used.has(group):
				remove_group(layer_kind, group)


## Finds the matching record in the other half, or creates it together with the ones above it.
func _twin_group(kind: String, id: int, shared: Dictionary) -> int:
	var source: Dictionary = records_of(kind).get(id, {})
	if source.is_empty():
		return 0
	if not shared[kind].has(id):
		var above := layer_above(kind)
		var twin := add_group(kind, source["name"] + " II", _twin_group(above, source.get(above, 0), shared) if above else 0)
		records_of(kind)[twin]["data"] = source["data"].duplicate(true)
		if source.has("culture"):
			records_of(kind)[twin]["culture"] = source["culture"]
		shared[kind][id] = twin
	return shared[kind][id]


func fill_polygon(polygon: PackedVector2Array, id: int, protected: Dictionary) -> Rect2i:
	_unpack()
	if polygon.size() < 3:
		return Rect2i()
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	var area := Rect2i(Vector2i(bounds.position.floor()), Vector2i(bounds.size.ceil()) + Vector2i.ONE * 2)
	area = area.intersection(Rect2i(Vector2i.ZERO, size))
	var pixels_ref := _px
	for y in range(area.position.y, area.end.y):
		var line := y + 0.5
		var hits := PackedFloat32Array()
		for i in polygon.size():
			var a := polygon[i]
			var b := polygon[(i + 1) % polygon.size()]
			if (a.y <= line) != (b.y <= line):
				hits.append(a.x + (line - a.y) / (b.y - a.y) * (b.x - a.x))
		hits.sort()
		for i in range(0, hits.size() - 1, 2):
			for x in range(maxi(0, ceili(hits[i] - 0.5)), mini(size.x, ceili(hits[i + 1] - 0.5))):
				var index := y * size.x + x
				if not protected.has(pixels_ref[index]):
					pixels_ref[index] = id
	_px = pixels_ref
	return area


func replace_ids(from: Array, to: int) -> Rect2i:
	_unpack()
	var lookup := {}
	var area := Rect2i()
	for key: int in rivers.keys():
		var first := key >> 24
		var second := key & 0xFFFFFF
		if first in from or second in from:
			rivers[border_key(to if first in from else first, to if second in from else second)] = true
	for id: int in from:
		if stats.has(id):
			lookup[id] = true
			area = stats[id]["rect"] if not area.has_area() else area.merge(stats[id]["rect"])
	var pixels_ref := _px
	for y in range(area.position.y, area.end.y):
		for i in range(y * size.x + area.position.x, y * size.x + area.end.x):
			if lookup.has(pixels_ref[i]):
				pixels_ref[i] = to
	_px = pixels_ref
	return area


## Cuts the province along the drawn line. Separated pieces become new provinces; returns the new numbers.
func cut(id: int, line: PackedVector2Array) -> Array[int]:
	_unpack()
	var created: Array[int] = []
	if not stats.has(id) or line.size() < 2:
		return created
	var pixels_ref := _px
	var width := size.x
	var cut_pixels := {}
	for i in range(1, line.size()):
		for cell in Geometry2D.bresenham_line(Vector2i(line[i - 1].floor()), Vector2i(line[i].floor())):
			if cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y:
				var index := cell.y * width + cell.x
				if pixels_ref[index] == id:
					cut_pixels[index] = true
	var owner := {}
	var parts: Array[PackedInt32Array] = []
	for start: int in cut_pixels:
		for next in _around(start):
			if pixels_ref[next] != id or cut_pixels.has(next) or owner.has(next):
				continue
			var part := PackedInt32Array([next])
			owner[next] = parts.size()
			var head := 0
			while head < part.size():
				var current := part[head]
				head += 1
				for side in _around(current):
					if pixels_ref[side] == id and not cut_pixels.has(side) and not owner.has(side):
						owner[side] = parts.size()
						part.append(side)
			parts.append(part)
	# Crumbs of a few pixels along the line do not count as separate provinces.
	var largest := 0
	for i in parts.size():
		if parts[i].size() > parts[largest].size():
			largest = i
	for i in parts.size():
		if i == largest or parts[i].size() < 12:
			continue
		var new_id := clone_province(id)
		created.append(new_id)
		for index in parts[i]:
			pixels_ref[index] = new_id
	if not created.is_empty():
		for index: int in cut_pixels:
			for side in _around(index):
				if owner.has(side):
					pixels_ref[index] = pixels_ref[side]
					break
	_px = pixels_ref
	return created


## Splits the province into pieces of similar size.
func subdivide(id: int, count: int) -> Array[int]:
	_unpack()
	var ids: Array[int] = [id]
	if not stats.has(id) or count < 2 or stats[id]["area"] < count * 16:
		return []
	var area: Rect2i = stats[id]["rect"]
	var cells: Array[Vector2] = []
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if _px[y * size.x + x] == id:
				cells.append(Vector2(x, y))
	var sample: Array[Vector2] = []
	for i in mini(cells.size(), 600):
		sample.append(cells[i * cells.size() / mini(cells.size(), 600)])
	var seeds: Array[Vector2] = [sample[0]]
	while seeds.size() < count:
		var best := sample[0]
		var best_distance := -1.0
		for point in sample:
			var distance := point.distance_squared_to(seeds[_nearest(point, seeds)])
			if distance > best_distance:
				best_distance = distance
				best = point
		seeds.append(best)
	for step in 8:
		var sums := PackedVector2Array()
		var amounts := PackedInt32Array()
		sums.resize(count)
		amounts.resize(count)
		for point in sample:
			var index := _nearest(point, seeds)
			sums[index] += point
			amounts[index] += 1
		for i in count:
			if amounts[i] > 0:
				seeds[i] = sums[i] / amounts[i]
	for i in range(1, count):
		ids.append(clone_province(id))
	var noise := FastNoiseLite.new()
	noise.seed = id
	noise.frequency = 0.07
	var wobble := sqrt(float(cells.size()) / count) * 0.35
	for cell in cells:
		var warped := cell + Vector2(noise.get_noise_2dv(cell), noise.get_noise_2d(cell.x + 500.0, cell.y)) * wobble
		_px[int(cell.y) * size.x + int(cell.x)] = ids[_nearest(warped, seeds)]
	return ids


## Makes a new province that carries the info of this one but has no pixels yet.
func clone_province(id: int) -> int:
	var source: Dictionary = provinces[id]
	var new_id := add_province(source["terrain"], source.get(layer_above("province"), 0))
	provinces[new_id]["data"] = source["data"].duplicate(true)
	if source.has("occupier"):
		provinces[new_id]["occupier"] = source["occupier"]
	for saved in _all_versions("provinces"):
		if not is_same(saved, provinces) and saved.has(id):
			saved[new_id] = saved[id].duplicate(true)
	# prune() clears the rivers of pieces that are not neighbors.
	for key: int in rivers.keys():
		if key >> 24 == id:
			rivers[border_key(new_id, key & 0xFFFFFF)] = true
		elif key & 0xFFFFFF == id:
			rivers[border_key(new_id, key >> 24)] = true
	return new_id


func _nearest(point: Vector2, seeds: Array[Vector2]) -> int:
	var best := 0
	for i in range(1, seeds.size()):
		if point.distance_squared_to(seeds[i]) < point.distance_squared_to(seeds[best]):
			best = i
	return best


func _around(index: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	var x := index % size.x
	if x > 0:
		result.append(index - 1)
	if x < size.x - 1:
		result.append(index + 1)
	if index >= size.x:
		result.append(index - size.x)
	if index < size.x * (size.y - 1):
		result.append(index + size.x)
	return result


# --- Computing area, center and neighbors -------------------------------------


## Counts only the changed tiles again; the whole map if no area is given.
func analyze(dirty := Rect2i()) -> void:
	_unpack()
	var whole := Rect2i(Vector2i.ZERO, size)
	if not dirty.has_area() or _tiles.is_empty():
		_tiles.clear()
		dirty = whole
	# A tile also counts the border on its right and bottom; so start one pixel earlier.
	dirty = dirty.grow(1).intersection(whole)
	for ty in range(dirty.position.y / TILE, (dirty.end.y - 1) / TILE + 1):
		for tx in range(dirty.position.x / TILE, (dirty.end.x - 1) / TILE + 1):
			_tiles[Vector2i(tx, ty)] = _scan_tile(tx * TILE, ty * TILE)
	_merge_tiles()


func _scan_tile(x0: int, y0: int) -> Array:
	var found := {}
	var borders := {}
	var pixels_ref := _px
	var width := size.x
	var x1 := mini(x0 + TILE, width)
	var y1 := mini(y0 + TILE, size.y)
	for y in range(y0, y1):
		var i := y * width + x0
		var run_id := pixels_ref[i]
		var run_start := x0
		var has_below := y + 1 < size.y
		for x in range(x0, x1):
			var id := pixels_ref[i]
			if id != run_id:
				_add_run(found, run_id, run_start, x, y)
				run_id = id
				run_start = x
			if x + 1 < width:
				var right := pixels_ref[i + 1]
				if right != id:
					var key := (mini(id, right) << 24) | maxi(id, right)
					borders[key] = borders.get(key, 0) + 1
			if has_below:
				var below := pixels_ref[i + width]
				if below != id:
					var key := (mini(id, below) << 24) | maxi(id, below)
					borders[key] = borders.get(key, 0) + 1
			i += 1
		_add_run(found, run_id, run_start, x1, y)
	return [found, borders]


func _add_run(found: Dictionary, id: int, start: int, end: int, y: int) -> void:
	if id == 0:
		return
	var amount := end - start
	var sum_x := (start + end) * 0.5 * amount
	var sum_y := (y + 0.5) * amount
	if not found.has(id):
		found[id] = [amount, sum_x, sum_y, start, y, end, y + 1]
		return
	var entry: Array = found[id]
	entry[0] += amount
	entry[1] += sum_x
	entry[2] += sum_y
	entry[3] = mini(entry[3], start)
	entry[5] = maxi(entry[5], end)
	entry[6] = y + 1


func _merge_tiles() -> void:
	var totals := {}
	var borders := {}
	for tile: Array in _tiles.values():
		for id: int in tile[0]:
			var part: Array = tile[0][id]
			if not totals.has(id):
				totals[id] = part.duplicate()
				continue
			var entry: Array = totals[id]
			for i in 3:
				entry[i] += part[i]
			entry[3] = mini(entry[3], part[3])
			entry[4] = mini(entry[4], part[4])
			entry[5] = maxi(entry[5], part[5])
			entry[6] = maxi(entry[6], part[6])
		for key: int in tile[1]:
			borders[key] = borders.get(key, 0) + tile[1][key]
	stats = {}
	for id: int in totals:
		var entry: Array = totals[id]
		var area := Rect2i(entry[3], entry[4], entry[5] - entry[3], entry[6] - entry[4])
		var center := Vector2(entry[1], entry[2]) / float(entry[0])
		if province_at(center) != id:
			center = _closest_pixel(id, center, area)
		stats[id] = {"area": entry[0], "center": center, "rect": area, "neighbors": {}}
	for key: int in borders:
		var first := key >> 24
		var second := key & 0xFFFFFF
		if first > 0 and second > 0:
			stats[first]["neighbors"][second] = borders[key]
			stats[second]["neighbors"][first] = borders[key]


func _closest_pixel(id: int, target: Vector2, area: Rect2i) -> Vector2:
	var best := target
	var best_distance := INF
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if _px[y * size.x + x] == id:
				var point := Vector2(x + 0.5, y + 0.5)
				var distance := point.distance_squared_to(target)
				if distance < best_distance:
					best_distance = distance
					best = point
	return best
