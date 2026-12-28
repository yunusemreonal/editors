@tool
## Ready-made factories: items, machines and recipes that work together, made in one click.

const Drawer = preload("machine_drawer.gd")
const Shapes = preload("res://addons/ui_kit/icon_shapes.gd")
const Icons = preload("res://addons/ui_kit/kit_icons.gd")
const PICTURES := "res://ui/pictures/"

## Items: key -> [name, kind, shape of its picture, color]. Machines: key -> [name, group, size, cost, look, recipes].
## Recipes: [name, {from}, {makes}, days]. Buildings, for the raw materials: key -> [name, {makes a day}, cost, picture]
const FACTORIES := {
	"Wood and planks": {
		"note": "A small beginning: trees become planks, planks become crates and furniture.",
		"groups": {"woodwork": {"name": "Woodwork", "color": Color("#c79a5b")}},
		"buildings": {"woodcutter": ["Woodcutter", {"logs": 4.0}, 100, "tree"], "nail_smith": ["Nail smith", {"nails": 4.0}, 120, "iron"]},
		"items": {
			"logs": ["Logs", "raw", "log", "#8a5a34"], "planks": ["Planks", "part", "planks", "#c79a5b"],
			"crates": ["Crates", "part", "crate", "#b5834a"], "nails": ["Nails", "raw", "rods", "#8d959c"],
		},
		"machines": {
			"saw_mill": ["Saw mill", "woodwork", Vector2i(3, 2), 120, {"body": "box", "top": "roof", "front": "saw", "color": "#9a7044", "second": "#6d4c30", "front_color": "#c7ced4"},
				[["Planks", {"logs": 1}, {"planks": 2}, 1.0]]],
			"joinery": ["Joinery", "woodwork", Vector2i(2, 2), 150, {"body": "bench", "top": "none", "front": "hammer", "color": "#a87b4c", "second": "#7b5636", "front_color": "#9aa2a8"},
				[["Crates", {"planks": 4, "nails": 2}, {"crates": 1}, 1.5]]],
		},
	},
	"Iron and steel": {
		"note": "Ore and coal become iron, steel, gears and tools.",
		"groups": {"smelting": {"name": "Smelting", "color": Color("#e0844a")}, "metalwork": {"name": "Metalwork", "color": Color("#9fb0bd")}},
		"buildings": {"ore_mine": ["Ore mine", {"iron_ore": 4.0}, 160, "iron"], "coal_pit": ["Coal pit", {"coal_lumps": 4.0}, 140, "hammer"]},
		"items": {
			"iron_ore": ["Iron ore", "raw", "ore", "#a0705a"], "coal_lumps": ["Coal lumps", "raw", "lumps", "#3a3d42"],
			"iron_ingot": ["Iron ingot", "part", "ingot", "#aab4be"], "steel_ingot": ["Steel ingot", "part", "ingots", "#7f95a8"],
			"gears": ["Gears", "part", "gear", "#9aa7b2"], "tools": ["Tools", "part", "tool", "#8fa0ae"],
		},
		"machines": {
			"blast_furnace": ["Blast furnace", "smelting", Vector2i(3, 3), 300, {"body": "furnace", "top": "chimneys", "front": "fire", "color": "#8c5a48", "second": "#5f5a58", "front_color": "#ffd25a"},
				[["Iron ingot", {"iron_ore": 2, "coal_lumps": 1}, {"iron_ingot": 1}, 1.0], ["Steel ingot", {"iron_ingot": 2, "coal_lumps": 2}, {"steel_ingot": 1}, 2.0]]],
			"gear_press": ["Gear press", "metalwork", Vector2i(2, 2), 220, {"body": "press", "top": "none", "front": "gear", "color": "#6f7f8c", "second": "#c2a14e", "front_color": "#b9c4cc"},
				[["Gears", {"iron_ingot": 1}, {"gears": 2}, 1.0]]],
			"tool_shop": ["Tool shop", "metalwork", Vector2i(2, 2), 260, {"body": "bench", "top": "crane", "front": "hammer", "color": "#7b6a55", "second": "#5b6c78", "front_color": "#b9c4cc"},
				[["Tools", {"steel_ingot": 1, "gears": 1}, {"tools": 1}, 2.0]]],
		},
	},
	"Textiles": {
		"note": "Wool and dye become cloth and uniforms.",
		"groups": {"textiles": {"name": "Textiles", "color": Color("#c98fb4")}},
		"buildings": {"sheep_farm": ["Sheep farm", {"wool": 4.0}, 120, "wheat"], "dye_garden": ["Dye garden", {"dye": 2.0}, 120, "tree"]},
		"items": {
			"wool": ["Wool", "raw", "sack", "#e4dccb"], "dye": ["Dye", "raw", "powder", "#a3476a"],
			"cloth": ["Cloth", "part", "cloth", "#d8cdb8"], "uniforms": ["Uniforms", "part", "cloth", "#4c6a9a"],
		},
		"machines": {
			"loom": ["Loom", "textiles", Vector2i(2, 2), 140, {"body": "press", "top": "none", "front": "belt", "color": "#a77f5a", "second": "#d8cdb8", "front_color": "#e9dfca"},
				[["Cloth", {"wool": 2}, {"cloth": 1}, 1.0]]],
			"tailor": ["Tailor", "textiles", Vector2i(2, 1), 180, {"body": "bench", "top": "lamp", "front": "none", "color": "#8f6d86", "second": "#cfa9c0", "front_color": "#ffffff"},
				[["Uniforms", {"cloth": 2, "dye": 1}, {"uniforms": 1}, 1.5]]],
		},
	},
	"Food": {
		"note": "Grain becomes flour, flour becomes bread. The bakery burns firewood every day.",
		"groups": {"food": {"name": "Food", "color": Color("#e2b95a")}},
		"buildings": {"grain_field": ["Grain field", {"grain": 6.0}, 100, "wheat"], "forest_hut": ["Forest hut", {"firewood": 4.0}, 90, "tree"]},
		"items": {
			"grain": ["Grain", "raw", "sack", "#dcb95c"], "firewood": ["Firewood", "raw", "log", "#7a4d2c"],
			"flour": ["Flour", "part", "powder", "#f0ead8"], "bread": ["Bread", "part", "food", "#c98a45"],
		},
		"machines": {
			"grain_mill": ["Grain mill", "food", Vector2i(2, 2), 130, {"body": "mill", "top": "none", "front": "gear", "color": "#cbb893", "second": "#8a5a34", "front_color": "#a9835a"},
				[["Flour", {"grain": 2}, {"flour": 1}, 1.0]]],
			"bakery": ["Bakery", "food", Vector2i(3, 2), 200, {"body": "furnace", "top": "chimney", "front": "fire", "color": "#b98a62", "second": "#7c5a40", "front_color": "#ffe08a"},
				[["Bread", {"flour": 1}, {"bread": 3}, 1.0]], {"item:firewood": 1.0}],
		},
	},
}
## Faster and cleverer parts, without any items.
const BETTER_PARTS := {
	"fast_belt": {"name": "Fast conveyor", "does": "carry", "icon": "res://mechanics/factory/icons/belt.svg", "color": Color("#5b3f3a"), "arrow": Color("#ff9a4a"),
		"speed": 2.0, "cost": 3.0, "about": "Twice as fast as a conveyor."},
	"splitter": {"name": "Splitter", "does": "pass", "icon": "res://mechanics/factory/icons/handle.svg", "color": Color("#4a5f8a"), "room": 4,
		"about": "Takes items from the conveyors that flow into it and hands them on to those that flow away, one after the other."},
	"weapon_gate": {"name": "Weapon gate", "does": "give", "icon": "res://mechanics/factory/icons/shipping.svg", "color": Color("#6a2f4a"), "kinds": ["weapon"],
		"about": "Ships only weapons; everything else waits."},
}


static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for title: String in FACTORIES:
		var factory: Dictionary = FACTORIES[title]
		var names := PackedStringArray(factory["machines"].values().map(func(machine: Array) -> String: return machine[0]))
		var items := PackedStringArray(factory["items"].values().map(func(item: Array) -> String: return item[0]))
		result.append({"title": title, "note": "%s\nMachines: %s\nItems: %s\nBuildings: %s" % [factory["note"], ", ".join(names), ", ".join(items), ", ".join(PackedStringArray(factory["buildings"].values().map(func(building: Array) -> String: return building[0])))],
			"lists": {"machine_groups": factory["groups"]}, "make": make.bind(title)})
	result.append({"title": "Better conveyors and gates", "note": "A fast conveyor, a splitter and a gate for weapons only.", "lists": {"factory_parts": BETTER_PARTS}})
	return result


## Makes the items and machines that are not there yet; returns how many.
static func make(title: String) -> int:
	var factory: Dictionary = FACTORIES[title]
	var pictures := PackedStringArray()
	DirAccess.make_dir_recursive_absolute(PICTURES)
	for folder: String in [ItemDef.FOLDER, MachineDef.FOLDER, BuildingDef.FOLDER]:
		DirAccess.make_dir_recursive_absolute(folder)
	var new_items: Array = factory["items"].keys().filter(func(key: String) -> bool: return not ResourceLoader.exists(ItemDef.FOLDER + key + ".tres"))
	var new_machines: Array = factory["machines"].keys().filter(func(key: String) -> bool: return not ResourceLoader.exists(MachineDef.FOLDER + key + ".tres"))
	for key: String in new_items:
		var path := PICTURES + key + ".svg"
		if not FileAccess.file_exists(path):
			var settings := Shapes.start()
			settings["shape"] = factory["items"][key][2]
			settings["color"] = factory["items"][key][3]
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(Shapes.svg(settings))
			file.close()
			pictures.append(path)
	for key: String in new_machines:
		var path := "%smachine_%s.svg" % [PICTURES, key]
		if not FileAccess.file_exists(path):
			pictures.append(Drawer.write(factory["machines"][key][4], key))
	await Icons.take_in(pictures, Engine.get_main_loop() as SceneTree)
	for key: String in new_items:
		var item := ItemDef.new()
		item.name = factory["items"][key][0]
		item.kind = factory["items"][key][1]
		item.icon = _picture(PICTURES + key + ".svg")
		_save(item, ItemDef.FOLDER + key + ".tres")
	for key: String in new_machines:
		var from: Array = factory["machines"][key]
		var machine := MachineDef.new()
		machine.name = from[0]
		machine.group = from[1]
		machine.size = from[2]
		machine.cost = from[3]
		machine.color = Color(from[4]["color"])
		machine.icon = _picture("%smachine_%s.svg" % [PICTURES, key])
		if from.size() > 6:
			machine.running.assign(from[6])
		for row: Array in from[5]:
			var recipe := RecipeDef.new()
			recipe.name = row[0]
			recipe.days = row[3]
			for item: String in row[1]:
				recipe.inputs[load(ItemDef.FOLDER + item + ".tres") as ItemDef] = row[1][item]
			for item: String in row[2]:
				recipe.outputs[load(ItemDef.FOLDER + item + ".tres") as ItemDef] = row[2][item]
			machine.recipes.append(recipe)
		_save(machine, MachineDef.FOLDER + key + ".tres")
	var new_buildings: Array = factory["buildings"].keys().filter(func(key: String) -> bool: return not ResourceLoader.exists(BuildingDef.FOLDER + key + ".tres"))
	for key: String in new_buildings:
		var from: Array = factory["buildings"][key]
		var building := BuildingDef.new()
		building.name = from[0]
		building.interior = false
		building.cost = from[2]
		building.per_province = 2
		building.icon = _picture("res://addons/ui_kit/icons/%s.svg" % from[3])
		for item: String in from[1]:
			building.makes[load(ItemDef.FOLDER + item + ".tres") as ItemDef] = from[1][item]
		_save(building, BuildingDef.FOLDER + key + ".tres")
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	return new_items.size() + new_machines.size() + new_buildings.size()


static func _picture(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


static func _save(made: Resource, path: String) -> void:
	ResourceSaver.save(made, path)
	made.take_over_path(path)
