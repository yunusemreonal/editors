@tool
extends RefCounted
## Project templates: layer names, terrains, resources, data fields, site types, patterns.
## A template only carries definitions; it does not touch the shape of the map.

const MapData = preload("map_data.gd")
const FOLDER := "res://maps/templates"
const PARTS := ["motifs", "terrains", "resources", "fields", "site_types"]
const ICONS := MapData.ICONS


## Built-in templates, then the ones saved by the user.
static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = [blank(), medieval(), modern(), fantasy()]
	for file in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		var config := ConfigFile.new()
		if file.get_extension() != "cfg" or config.load(FOLDER.path_join(file)) != OK:
			continue
		var template := blank()
		for key: String in template:
			template[key] = config.get_value("template", key, template[key])
			if template[key] is Dictionary:
				template[key] = _in_order(template[key], config.get_value("order", key, []))
		# Layers and textures of old templates are in another format.
		template["layers"] = MapData.upgrade_layers(template["layers"], config.get_value("template", "use_realms", false))
		template["terrains"] = MapData.upgrade_terrains(template["terrains"], config.get_value("template", "patterns", {}))
		for part in ["resources", "site_types"]:
			MapData.upgrade_icons(template[part])
		result.append(template)
	return result


static func of_map(map: MapData, title: String) -> Dictionary:
	var template := {"title": title, "note": "Your template", "layers": map.layers.duplicate(true), "info_box": map.info_box.duplicate(true)}
	for part: String in PARTS:
		template[part] = map.get(part).duplicate(true)
	return template


## Saves the definitions of the map as a template file. Overwrites a template with the same name.
static func save(map: MapData, title: String) -> Error:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var template := of_map(map, title)
	var config := ConfigFile.new()
	for key: String in template:
		config.set_value("template", key, template[key])
		# The file writes dictionaries alphabetically; the order of layers and lists is stored separately.
		if template[key] is Dictionary:
			config.set_value("order", key, template[key].keys())
	return config.save(FOLDER.path_join(MapData.key_for(title) + ".cfg"))


static func _in_order(records: Dictionary, order: Array) -> Dictionary:
	var result := {}
	for key: Variant in order + records.keys():
		if records.has(key):
			result[key] = records[key]
	return result


## fresh: a new map; definitions come entirely from the template. Otherwise only missing ones are added
## and no existing definition or data changes. Returns the number of definitions added.
static func apply(map: MapData, template: Dictionary, fresh := false) -> int:
	var added := _apply_layers(map, template["layers"], fresh)
	# The info box layout of an existing map is kept.
	if fresh and not template.get("info_box", {}).is_empty():
		map.info_box = template["info_box"].duplicate(true)
	for part: String in PARTS:
		var current: Dictionary = map.get(part)
		if fresh:
			var kept := current
			current = {}
			if part == "terrains":
				for province: Dictionary in map.provinces.values():
					if not template[part].has(province["terrain"]):
						current[province["terrain"]] = kept[province["terrain"]]
			map.set(part, current)
		for key: String in template[part]:
			var record: Dictionary = template[part][key]
			var twin := _same_definition(current, key, record)
			if twin.is_empty():
				# Resources and fields share the same dictionary in provinces; their keys must not clash.
				if part in ["resources", "fields"] and (map.resources.has(key) or map.fields.has(key)):
					continue
				current[key] = record.duplicate(true)
				added += 1
			elif part == "resources" and twin in record.get("old_keys", []) and not current[twin].has("terrains"):
				# A resource the user made with a short name ("chromium"): amounts and the name in code are kept.
				current[twin]["name"] = record["name"]
				current[twin]["terrains"] = record["terrains"].duplicate()
				current[twin]["richness"] = record["richness"]
				added += 1
	return added


## Changes the names to those of the template and adds missing layers in place. On a new map it also deletes the extras.
static func _apply_layers(map: MapData, wanted: Dictionary, fresh: bool) -> int:
	if fresh:
		for kind: String in map.upper_layers():
			if not wanted.has(kind):
				map.remove_layer(kind)
	var added := 0
	var previous := "province"
	for kind: String in wanted:
		if map.layers.has(kind):
			map.layers[kind] = wanted[kind].duplicate()
		else:
			map.add_layer(wanted[kind]["name"], previous, wanted[kind]["many"], kind)
			added += 1
		previous = kind
	return added


static func _layers(names: Array) -> Dictionary:
	var result := {}
	for i in names.size():
		result[MapData.CORE_LAYERS.keys()[i]] = {"name": names[i], "many": MapData.plural_of(names[i])}
	return result


static func _same_definition(current: Dictionary, key: String, record: Dictionary) -> String:
	# Finds the terrain pattern by key; another drawing cannot replace it just because the name is the same.
	if current.has(key) or record.has("pixels"):
		return key if current.has(key) else ""
	for other: String in current:
		if current[other]["name"] == record["name"] or other in record.get("old_keys", []):
			return other
	return ""


static func blank() -> Dictionary:
	return {
		"title": "Empty", "note": "Basic terrains, a few sites",
		"layers": MapData.DEFAULT_LAYERS.duplicate(true),
		"terrains": MapData.DEFAULT_TERRAINS.duplicate(true), "resources": {}, "fields": {},
		"site_types": MapData.DEFAULT_SITE_TYPES.duplicate(true), "motifs": {}, "info_box": {},
	}


static func medieval() -> Dictionary:
	var template := blank()
	template["title"] = "Medieval"
	template["note"] = "Barony, county, kingdom, empire; religion, culture, castle level"
	template["layers"] = _layers(["Barony", "County", "Kingdom", "Empire"])
	template["resources"] = {
		"iron_ore": _resource("Iron ore", "#b5502f", 30, {"mountain": 3.0, "hills": 3.0, "forest": 0.8}, ["iron"]),
		"salt": _resource("Salt", "#f0ece0", 20, {"desert": 3.0, "marsh": 1.5, "plains": 0.5}),
		"lumber": _resource("Lumber", "#8a6238", 60, {"forest": 5.0, "jungle": 2.0}),
		"wheat": _resource("Wheat", "#e3b93c", 80, {"plains": 5.0, "hills": 0.8}),
		"horses": _resource("Horses", "#a8734a", 15, {"plains": 3.0, "desert": 1.0}),
	}
	template["fields"] = {
		"population": _number("Population", "#d65f4a", true),
		"religion": _list("Religion", "#8c6fc2", {
			"catholic": ["Catholic", "#e6c85a"], "orthodox": ["Orthodox", "#b9703c"], "sunni": ["Sunni", "#4f9d5d"],
			"shia": ["Shia", "#7fb88a"], "jewish": ["Jewish", "#5b86c9"], "pagan": ["Pagan", "#93897a"]}),
		"culture": _field("Culture", "#4f9aa8", "text"),
		"castle_level": _number("Castle level", "#7c8794", false),
	}
	template["site_types"] = {
		"city": _site("City", "#fff4d6", "city"), "castle": _site("Castle", "#d9dde3", "castle"),
		"monastery": _site("Monastery", "#e8d9f2", "temple"), "harbor": _site("Harbor", "#a9d8ee", "harbor"),
		"market": _site("Market", "#f2c078", "market"), "mine": _site("Mine", "#e0b08a", "mine"), "village": _site("Village", "#e9cf9b", "village"),
	}
	return template


static func modern() -> Dictionary:
	var template := blank()
	template["title"] = "Modern"
	template["note"] = "Province, state, country, alliance; oil and ores, industry"
	template["layers"] = _layers(["Province", "State", "Country", "Alliance"])
	template["resources"] = {
		"crude_oil": _resource("Crude oil", "#33263d", 60, {"desert": 4.0, "marsh": 2.0, "snow": 1.0, "plains": 0.5}, ["oil"]),
		"rubber": _resource("Rubber", "#e8e2cf", 80, {"jungle": 5.0}),
		"coal": _resource("Coal", "#4d4d55", 120, {"hills": 3.0, "plains": 1.0, "forest": 1.5}),
		"iron_ore": _resource("Iron ore", "#b5502f", 100, {"mountain": 3.0, "hills": 3.0, "forest": 0.8, "snow": 1.0}, ["iron"]),
		"bauxite_aluminum_ore": _resource("Bauxite (aluminum ore)", "#d98a5b", 70, {"jungle": 2.5, "hills": 2.0, "plains": 0.4}, ["aluminum", "bauxite"]),
		"chromium_ore": _resource("Chromium ore", "#3fb8a9", 50, {"mountain": 3.0, "hills": 2.0}, ["chromium"]),
		"tungsten_ore": _resource("Tungsten ore", "#6f86c9", 50, {"mountain": 4.0, "hills": 0.8}, ["tungsten", "wolfram"]),
	}
	template["fields"] = {
		"population": _number("Population", "#d65f4a", true),
		"industry": _number("Industry", "#6c7fa6", true),
		"infrastructure": _number("Infrastructure", "#5f9e7a", false),
		"language": _field("Language", "#4f9aa8", "text"),
	}
	template["site_types"] = {
		"capital": _site("Capital", "#ffd86b", "capital"), "city": _site("City", "#fff4d6", "city"),
		"factory": _site("Factory", "#d3c3b4", "factory"), "harbor": _site("Harbor", "#a9d8ee", "harbor"),
		"airport": _site("Airport", "#cfe3f5", "airport"), "castle": _site("Military base", "#b9c7a5", "castle"),
		"mine": _site("Mine", "#e0b08a", "mine"),
	}
	return template


static func fantasy() -> Dictionary:
	var template := blank()
	template["title"] = "Fantasy"
	template["note"] = "Region, realm, kingdom, alliance; races, magic, cursed lands"
	template["layers"] = _layers(["Region", "Realm", "Kingdom", "Alliance"])
	template["terrains"]["cursed_forest"] = {"name": "Cursed forest", "color": Color("#5d4a6b"), "motif": MapData.Motif.TREES, "size": 0.8, "cost": 3.0}
	template["terrains"]["lava_lands"] = {"name": "Lava lands", "color": Color("#8a3f2c"), "motif": MapData.Motif.CRACKS, "relief": 0.4, "cost": 3.5}
	template["terrains"]["wasteland"] = {"name": "Wasteland", "color": Color("#a58f78"), "motif": MapData.Motif.CRACKS, "relief": 0.4, "cost": 1.8}
	template["resources"] = {
		"mithril_ore": _resource("Mithril ore", "#9fd3e6", 15, {"mountain": 4.0, "lava_lands": 2.0}),
		"iron_ore": _resource("Iron ore", "#b5502f", 30, {"mountain": 3.0, "hills": 3.0}, ["iron"]),
		"mana_crystal": _resource("Mana crystal", "#b06be0", 12, {"cursed_forest": 5.0, "snow": 1.5, "jungle": 1.0}),
		"lumber": _resource("Lumber", "#8a6238", 60, {"forest": 5.0, "jungle": 2.0, "cursed_forest": 1.0}),
	}
	template["fields"] = {
		"population": _number("Population", "#d65f4a", true),
		"race": _list("Race", "#c29a5b", {
			"human": ["Human", "#d9a066"], "elf": ["Elf", "#6abe6a"], "dwarf": ["Dwarf", "#a6784f"], "orc": ["Orc", "#5f7d3a"]}),
		"magic": _number("Magic density", "#9a5be0", false),
		"cursed": _field("Cursed", "#6b3f7a", "flag"),
	}
	template["site_types"] = {
		"city": _site("City", "#fff4d6", "city"), "castle": _site("Castle", "#d9dde3", "castle"),
		"tower": _site("Wizard tower", "#cfa8f2", "tower"), "temple": _site("Temple", "#f2e3a8", "temple"),
		"dungeon": _site("Dungeon", "#d98a8a", "dungeon"), "harbor": _site("Harbor", "#a9d8ee", "harbor"), "mine": _site("Mine", "#e0b08a", "mine"),
	}
	return template


## terrains: terrains it can be found on and their weights. richness: amount of a rich deposit.
static func _resource(title: String, color: String, richness: int, terrains: Dictionary, old_keys := []) -> Dictionary:
	var record := {"name": title, "color": Color(color), "icon": "", "price": 1.0, "richness": richness, "terrains": terrains}
	if old_keys:
		record["old_keys"] = old_keys
	return record


static func _field(title: String, color: String, type: String) -> Dictionary:
	return {"name": title, "color": Color(color), "type": type, "layer": "province", "shared": false, "options": {}}


static func _number(title: String, color: String, shared: bool) -> Dictionary:
	var record := _field(title, color, "number")
	record["shared"] = shared
	return record


static func _list(title: String, color: String, options: Dictionary) -> Dictionary:
	var record := _field(title, color, "list")
	for key: String in options:
		record["options"][key] = {"name": options[key][0], "color": Color(options[key][1])}
	return record


static func _site(title: String, color: String, icon: String) -> Dictionary:
	return {"name": title, "color": Color(color), "icon": ICONS + icon + ".svg"}
