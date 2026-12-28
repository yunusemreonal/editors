@tool
## Ready-made branches, eras and trees, made in one click.

const Store = preload("res://addons/ui_kit/scripts/store.gd")
const BRANCHES := {
	"industry": {"name": "Industry", "color": Color("#c98a3c"), "icon": "res://addons/ui_kit/icons/factory.svg", "about": "Machines, workshops and railways."},
	"army": {"name": "Army", "color": Color("#b0503c"), "icon": "res://addons/ui_kit/icons/sword.svg", "about": "Soldiers and how they fight."},
	"society": {"name": "Society", "color": Color("#5b87b8"), "icon": "res://addons/ui_kit/icons/people.svg", "about": "Schools, laws and money."},
}
const ERAS := {
	"early": {"name": "Early age", "color": Color("#a9834a"), "about": "Hand tools and horses."},
	"machine_age": {"name": "Machine age", "color": Color("#7d8a94"), "known": 3, "about": "Water and steam do the work."},
	"electric_age": {"name": "Electric age", "color": Color("#d8b13c"), "known": 3, "about": "Light at night, news in seconds."},
}
## Technologies: key -> [name, explanation, picture, days, cost, needs, [column, row], [[value, action, amount]]]
## action: 0 add, 1 multiply, 2 set. Values the game does not have are left out.
const TREES := {
	"Steam and rails": {"branch": "industry", "note": "Seven technologies that make work and trains faster.", "techs": {
		"water_wheels": ["Water wheels", "The river turns the shafts.", "gear", 15, 80, [], [0, 0], [["work_speed", 1, 1.05]]],
		"steam_pump": ["Steam pump", "Dry mines, deeper mines.", "factory", 25, 160, ["water_wheels"], [1, 0], [["resource_bonus", 1, 1.15]]],
		"line_shafts": ["Line shafts", "One engine for a whole hall.", "hammer", 25, 180, ["water_wheels"], [1, 1], [["work_speed", 1, 1.1]]],
		"rubber_belts": ["Rubber belts", "Quieter and quicker.", "iron", 20, 140, ["line_shafts"], [2, 1], [["belt_speed", 1, 1.2]]],
		"steel_rails": ["Steel rails", "They carry twice the weight.", "iron", 35, 260, ["steam_pump"], [2, 0], [["train_capacity", 1, 1.25]]],
		"timetables": ["Timetables", "Trains that do not wait.", "clock", 25, 200, ["steel_rails"], [3, 0], [["days_per_province", 1, 0.85]]],
		"spare_engines": ["Spare engines", "Two more trains. Can be researched again and again.", "factory", 30, 300, ["steel_rails"], [3, 1], [["train_count", 0, 2]], {"times": 0}],
	}},
	"Schools and trade": {"branch": "society", "note": "Six technologies for money and faster research.", "techs": {
		"printing": ["Printing", "Books for everyone.", "book", 15, 60, [], [0, 0], [["research_speed", 1, 1.1]]],
		"tax_offices": ["Tax offices", "Fewer coins get lost on the way.", "money", 20, 100, [], [0, 1], [["daily_income", 0, 3]]],
		"universities": ["Universities", "One more technology at the same time.", "flask", 40, 320, ["printing"], [1, 0], [["research_places", 0, 1]]],
		"free_trade": ["Free trade", "Open harbors. Rules out Customs.", "ship", 30, 200, ["tax_offices"], [1, 1], [["daily_income", 0, 8]], {"excludes": ["customs"]}],
		"customs": ["Customs", "Guarded borders. Rules out Free trade.", "shield", 30, 200, ["tax_offices"], [1, 2], [["refund_rate", 0, 0.1], ["daily_income", 0, 5]], {"excludes": ["free_trade"]}],
		"encyclopedia": ["Encyclopedia", "All that is known, in twenty books.", "globe", 45, 400, ["universities", "free_trade", "customs"], [2, 1], [["research_speed", 1, 1.25]], {"needs_count": 2}],
	}},
	"War college": {"branch": "army", "note": "Five technologies about training and battle.", "techs": {
		"officer_school": ["Officer school", "Orders everyone understands.", "book", 20, 120, [], [0, 0], [["training_places", 0, 1]]],
		"field_maps": ["Field maps", "No more surprises behind the hill.", "map", 20, 140, ["officer_school"], [1, 0], [["battle_luck", 1, 0.8]]],
		"field_hospitals": ["Field hospitals", "Units hold out longer.", "heart", 30, 220, ["officer_school"], [1, 1], [["battle_worn_strength", 0, 0.1]]],
		"standing_army": ["Standing army", "Another place to train units. Costs a little every day while it is worked out.", "shield", 35, 300, ["field_maps", "field_hospitals"], [2, 0], [["training_places", 0, 1]], {"per_day": {"money": 2.0}}],
		"iron_discipline": ["Iron discipline", "Nobody runs early.", "crown", 30, 260, ["field_hospitals"], [2, 1], [["battle_retreat", 1, 0.8]]],
	}},
}


static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		{"title": "Three branches", "note": "Only the branches, for technologies you already have.", "lists": {"tech_branches": BRANCHES}},
		{"title": "Three ages", "note": "Only the eras. A new one begins when three technologies of the one before are known.", "lists": {"tech_eras": ERAS}},
	]
	for title: String in TREES:
		var tree: Dictionary = TREES[title]
		result.append({"title": title, "note": "%s\n%s" % [tree["note"], ", ".join(PackedStringArray(tree["techs"].values().map(func(tech: Array) -> String: return tech[0])))],
			"lists": {"tech_branches": {tree["branch"]: BRANCHES[tree["branch"]]}}, "make": make.bind(title)})
	return result


## Puts the tree below what is there; returns how many technologies are new.
static func make(title: String) -> int:
	var tree: Dictionary = TREES[title]
	var there := TechLibrary.techs()
	var row := 0
	for tech: TechDef in there.values():
		row = maxi(row, tech.cell.y + 1)
	var values := Store.list().map(func(value: Dictionary) -> String: return value["name"])
	var count := 0
	DirAccess.make_dir_recursive_absolute(TechDef.FOLDER)
	for key: String in tree["techs"]:
		if there.has(key):
			continue
		var from: Array = tree["techs"][key]
		var made := TechDef.new()
		made.name = from[0]
		made.about = from[1]
		var picture := "res://addons/ui_kit/icons/%s.svg" % from[2]
		made.icon = load(picture) if ResourceLoader.exists(picture) else null
		made.branch = tree["branch"]
		made.days = from[3]
		made.cost = from[4]
		made.needs.assign(from[5])
		made.cell = Vector2i(from[6][0], from[6][1] + row)
		for change: Array in from[7]:
			if change[0] in values:
				var effect := EventEffect.new()
				effect.value = change[0]
				effect.action = change[1]
				effect.amount = change[2]
				made.effects.append(effect)
		var more: Dictionary = from[8] if from.size() > 8 else {}
		for property: String in more:
			if more[property] is Array or more[property] is Dictionary:
				made.get(property).assign(more[property])
			else:
				made.set(property, more[property])
		ResourceSaver.save(made, TechDef.FOLDER + key + ".tres")
		made.take_over_path(TechDef.FOLDER + key + ".tres")
		count += 1
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	return count
