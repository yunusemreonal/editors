@tool
## Ready-made armies and rules, made in one click. What is already there stays as it is.

const SHAPES := "res://addons/ui_kit/icons/"
const ARMY := "res://mechanics/army/icons/"

## Armor classes that are made if they are missing: key -> [name, picture]
const CLASSES := {
	"infantry": ["Infantry", ARMY + "musket.svg"], "cavalry": ["Cavalry", ARMY + "horseshoe.svg"], "artillery": ["Artillery", ARMY + "cannon.svg"], "ship": ["Ship", SHAPES + "ship.svg"],
	"armored": ["Armored", SHAPES + "tank.svg"], "air": ["Aircraft", SHAPES + "plane.svg"], "beast": ["Beast", SHAPES + "alert.svg"], "spirit": ["Spirit", SHAPES + "eye.svg"],
}

## Units: key -> [name, kind, picture, armor class, hit points, attack, defence, {class: times as strong}, speed, money, days, {more}]
## 0 times: it cannot hit that class. A class that is not written: 1 time, but nobody hits aircraft by chance.
const ARMIES := {
	"Swords and bows": {
		"note": "Knights, archers and catapults, long before gunpowder.",
		"units": {
			"spearmen": ["Spearmen", "foot", SHAPES + "shield.svg", "infantry", 16, 1.8, 2.6, {"cavalry": 2.0, "ship": 0.0}, 4, 45, 6, {"abilities": ["square"], "about": "A wall of spears. Riders do not like it."}],
			"archers": ["Archers", "foot", SHAPES + "up.svg", "infantry", 9, 2.0, 2.0, {"cavalry": 1.2, "ship": 0.3, "air": 0.5}, 4, 50, 8, {"attack_range": 0.15, "manner": "skirmish", "about": "Shoot from afar and step back when the enemy comes."}],
			"knights": ["Knights", "riders", ARMY + "horseshoe.svg", "cavalry", 30, 4.5, 3.0, {"infantry": 1.3, "ship": 0.0}, 11, 130, 18, {"abilities": ["charge"], "manner": "flank", "about": "Heavy riders in iron. The first blow decides."}],
			"catapult": ["Catapult", "guns", SHAPES + "castle.svg", "artillery", 10, 9.0, 9.0, {"cavalry": 0.4, "ship": 1.0}, 2, 120, 16, {"attack_range": 0.5, "reload": 3, "aims": "best", "about": "Slow to load, but nobody wants to stand where it hits."}],
			"war_galley": ["War galley", "ships", SHAPES + "ship.svg", "ship", 40, 4.0, 4.0, {"infantry": 0.6}, 9, 140, 24, {"moves": "water", "about": "Oars, sails and a ram."}],
		},
	},
	"Muskets and sails": {
		"note": "More units for an army with muskets: grenadiers, skirmishers, a howitzer, helpers and two warships.",
		"units": {
			"grenadiers": ["Grenadiers", "foot", SHAPES + "star.svg", "infantry", 20, 3.4, 3.0, {"ship": 0.0}, 4, 95, 14, {"attack_range": 0.1, "manner": "reserve", "abilities": ["last_stand"], "about": "The tallest soldiers. They come when it matters."}],
			"skirmishers": ["Skirmishers", "foot", ARMY + "musket.svg", "infantry", 9, 2.2, 2.0, {"artillery": 1.6, "ship": 0.0}, 5, 55, 9, {"attack_range": 0.35, "manner": "skirmish", "aims": "valuable", "about": "Loose order, good rifles, and an eye for officers."}],
			"howitzer": ["Howitzer", "guns", ARMY + "cannon.svg", "artillery", 11, 10.0, 8.0, {"infantry": 1.3, "cavalry": 0.5}, 2.5, 180, 24, {"attack_range": 2.5, "reload": 2, "ammo": 12, "about": "Shoots over hills. Its shells run out."}],
			"drummers": ["Drummers", "foot", SHAPES + "bell.svg", "infantry", 10, 0.4, 0.6, {"ship": 0.0}, 4, 70, 8, {"manner": "hold", "abilities": ["drums", "flag"], "most": 3, "about": "The army marches and shoots in step."}],
			"field_surgeon": ["Field surgeon", "foot", SHAPES + "heart.svg", "infantry", 8, 0.0, 0.2, {"ship": 0.0}, 4, 90, 12, {"manner": "hold", "abilities": ["surgeon"], "most": 2, "about": "Brings the wounded back into the line."}],
			"frigate": ["Frigate", "ships", SHAPES + "ship.svg", "ship", 45, 7.0, 7.0, {"infantry": 0.6}, 16, 260, 40, {"moves": "water", "attack_range": 1.2, "about": "Fast and well armed."}],
			"ship_of_the_line": ["Ship of the line", "ships", SHAPES + "crown.svg", "ship", 90, 13.0, 14.0, {"infantry": 0.6}, 10, 520, 80, {"moves": "water", "attack_range": 1.4, "most": 4, "about": "Three decks of cannons."}],
		},
	},
	"Tanks and planes": {
		"note": "A modern army with two more armor classes: armored and aircraft.",
		"units": {
			"riflemen": ["Riflemen", "foot", SHAPES + "people.svg", "infantry", 16, 3.0, 3.6, {"armored": 0.2, "air": 0.1, "ship": 0.1}, 5, 70, 8, {"attack_range": 0.4, "about": "They hold what others have won."}],
			"machine_gun": ["Machine gun", "guns", SHAPES + "iron.svg", "artillery", 12, 4.0, 8.0, {"cavalry": 1.5, "armored": 0.2, "air": 0.4, "ship": 0.1}, 4, 110, 12, {"attack_range": 0.8, "manner": "hold", "about": "Waits, and nobody passes."}],
			"tank": ["Tank", "riders", SHAPES + "tank.svg", "armored", 45, 8.0, 7.0, {"infantry": 1.4, "air": 0.0, "ship": 0.3}, 20, 320, 30, {"attack_range": 0.9, "abilities": ["charge"], "about": "Steel on tracks. It breaks through."}],
			"anti_tank_gun": ["Anti-tank gun", "guns", ARMY + "cannon.svg", "artillery", 10, 4.0, 6.0, {"armored": 3.0, "infantry": 0.5, "air": 0.0}, 4, 140, 14, {"attack_range": 1.2, "aims": "best", "about": "Has one enemy, and hits it hard."}],
			"fighter": ["Fighter", "riders", SHAPES + "plane.svg", "air", 18, 5.0, 5.0, {"air": 2.0, "armored": 0.4}, 350, 280, 26, {"moves": "everywhere", "attack_range": 0.5, "aims": "dangerous", "about": "Rules the sky."}],
			"bomber": ["Bomber", "riders", SHAPES + "alert.svg", "air", 26, 14.0, 2.0, {"air": 0.1, "armored": 1.4, "artillery": 1.5}, 250, 420, 36, {"moves": "everywhere", "reload": 3, "aims": "valuable", "about": "Drops its load and turns back for more."}],
			"submarine": ["Submarine", "ships", SHAPES + "ship.svg", "ship", 24, 9.0, 5.0, {"ship": 1.6, "infantry": 0.0, "cavalry": 0.0, "artillery": 0.0, "armored": 0.0, "air": 0.0}, 14, 300, 34, {"moves": "water", "attack_range": 1.0, "aims": "valuable", "about": "Seen too late."}],
		},
	},
	"Monsters and magic": {
		"note": "A fantasy army with two more armor classes: beasts and spirits.",
		"units": {
			"orcs": ["Orcs", "foot", SHAPES + "sword.svg", "infantry", 20, 2.8, 1.8, {"spirit": 0.3}, 5, 55, 6, {"about": "Many, loud, and always first."}],
			"wolf_riders": ["Wolf riders", "riders", SHAPES + "lightning.svg", "cavalry", 20, 3.4, 2.0, {"spirit": 0.3, "artillery": 1.6}, 14, 85, 9, {"manner": "flank", "about": "Around the front and into the rear."}],
			"troll": ["Troll", "foot", SHAPES + "house.svg", "beast", 70, 8.0, 6.0, {"spirit": 0.2}, 3, 210, 22, {"reload": 2, "nerve": 25, "about": "Hits slowly, but once is enough. Runs when it hurts."}],
			"mage": ["Mage", "foot", SHAPES + "star.svg", "infantry", 8, 6.0, 5.0, {"spirit": 2.5, "beast": 1.4}, 4, 160, 24, {"attack_range": 0.6, "ammo": 6, "aims": "best", "manner": "skirmish", "about": "Six spells, then only a staff is left."}],
			"ghosts": ["Ghosts", "foot", SHAPES + "eye.svg", "spirit", 14, 2.4, 2.4, {}, 6, 120, 16, {"moves": "everywhere", "abilities": ["fear"], "about": "Swords go through them."}],
			"dragon": ["Dragon", "riders", SHAPES + "crown.svg", "beast", 160, 22.0, 18.0, {"spirit": 0.5}, 60, 900, 90, {"moves": "everywhere", "attack_range": 0.2, "most": 1, "abilities": ["fear"], "about": "There is only one."}],
		},
	},
}

## Only rules, no units: [title, note, lists]
const RULES := [
	["More circumstances", "Winter, ambush, a bridge, a landing from the sea, help from the villages.", {"battle_circumstances": {
		"winter": {"name": "Deep winter", "speed": -40.0, "attacker": -15.0}, "ambush": {"name": "Ambush", "attacker": 50.0, "range": -50.0},
		"bridge": {"name": "Over a bridge", "attacker": -40.0, "speed": -30.0}, "landing": {"name": "Landing from the sea", "attacker": -30.0, "defender": 10.0},
		"villagers": {"name": "Villagers help the defender", "defender": 20.0}, "open_field": {"name": "Wide open field", "farther": 1.0, "range": 20.0}}}],
	["More abilities", "Against armor classes, on terrains, from afar, together with others.", {"unit_abilities": {
		"sharp_eyes": {"name": "Sharp eyes", "about": "Reaches further.", "what": "range", "amount": 40.0},
		"forest_folk": {"name": "At home in the forest", "about": "Much better in forests.", "what": "strength", "amount": 40.0, "when": "terrain", "terrains": ["forest", "jungle"]},
		"horse_killer": {"name": "Against riders", "about": "Twice as strong against cavalry.", "what": "strength", "amount": 100.0, "when": "against", "armor": "cavalry"},
		"thick_skin": {"name": "Thick skin", "about": "Shots from afar hardly hurt.", "what": "taken", "amount": -40.0, "when": "far", "limit": 0.1},
		"escort": {"name": "Escort", "about": "Takes less damage next to guns.", "what": "taken", "amount": -25.0, "when": "beside", "kind": "guns"},
		"swarm": {"name": "Swarm", "about": "Stronger when its army has more units.", "what": "strength", "amount": 30.0, "when": "more"},
		"tireless": {"name": "Tireless", "about": "Gets better the longer it lasts.", "what": "strength", "amount": 35.0, "when": "late", "limit": 8.0}}}],
	["A kinder home", "The army waits a week before it goes home, and half of the money comes back when the player dismisses a unit.", {
		"army_shortages": {"money": {"name": "Pay", "value": "money", "days": 7, "units": 1, "who": "dearest"}},
		"army_gives_back": {"money": {"name": "Half of the money", "value": "money", "share": 50.0, "sent": true}}}],
]


static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for title: String in ARMIES:
		var names := PackedStringArray(ARMIES[title]["units"].values().map(func(row: Array) -> String: return row[0]))
		result.append({"title": title, "note": "%s\nUnits: %s" % [ARMIES[title]["note"], ", ".join(names)], "make": make.bind(title),
			"lists": {"unit_kinds": ArmyLists.KINDS["first"]}})
	for rule: Array in RULES:
		result.append({"title": rule[0], "note": rule[1], "lists": rule[2]})
	return result


## Makes the units and armor classes that are not there yet; returns how many.
static func make(title: String) -> int:
	var count := 0
	var rows: Dictionary = ARMIES[title]["units"]
	for folder: String in [UnitDef.FOLDER, ArmorDef.FOLDER]:
		DirAccess.make_dir_recursive_absolute(folder)
	var classes := Battle.armors()
	var needed := rows.values().map(func(row: Array) -> String: return row[3])
	for row: Array in rows.values():
		needed.append_array(row[7].keys())
	for key: String in CLASSES:
		if key in needed and not classes.has(key):
			var armor := ArmorDef.new()
			armor.name = CLASSES[key][0]
			armor.icon = _picture(CLASSES[key][1])
			armor.order = Battle.armors().size()
			_save(armor, ArmorDef.FOLDER + key + ".tres")
			count += 1
	classes = Battle.armors()
	for key: String in rows:
		if ResourceLoader.exists(UnitDef.FOLDER + key + ".tres"):
			continue
		var row: Array = rows[key]
		var made := UnitDef.new()
		made.name = row[0]
		made.kind = row[1]
		made.icon = _picture(row[2])
		made.armor = row[3]
		made.hit_points = row[4]
		for against: String in classes:
			var times: float = row[7].get(against, 0.0 if against == "air" else 1.0)
			if row[5] * times > 0.0:
				made.attacking[against] = snappedf(row[5] * times, 0.1)
			if row[6] * times > 0.0:
				made.defending[against] = snappedf(row[6] * times, 0.1)
		made.speed = row[8]
		made.costs["money"] = float(row[9])
		made.upkeep["money"] = snappedf(row[9] / 60.0, 0.1)
		made.training_days = row[10]
		for property: String in row[11]:
			if property == "abilities":
				made.abilities.assign(row[11][property].filter(func(ability: String) -> bool: return MadeLists.has(ArmyLists.ABILITIES, ability)))
			else:
				made.set(property, row[11][property])
		_save(made, UnitDef.FOLDER + key + ".tres")
		count += 1
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	return count


static func _picture(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


static func _save(made: Resource, path: String) -> void:
	ResourceSaver.save(made, path)
	made.take_over_path(path)
