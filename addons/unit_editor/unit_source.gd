@tool
extends "res://addons/ui_kit/definition_source.gd"
## What Units > Definitions shows: the lists of the army and its battles, the rows of the forms, ready-made armies.

const Starters = preload("starters.gd")
const Values = preload("res://mechanics/events/event_values.gd")
const MapData = preload("res://addons/map_workshop/map_data.gd")
const MAPS := "res://maps/"
const ICONS := "res://addons/ui_kit/icons/"

## Battles kept on the page "Battles", to see at once what a change does to them.
const BATTLES := {
	"file": "kept_battles", "title": "Kept battles", "used_in": [], "first": {},
	"about": "Made on the page Battles. The page shows whether they still end as you want.",
	"columns": [
		{"key": "want", "title": "The attacker should win", "type": "number", "start": 50.0, "low": 0.0, "high": 100.0, "step": 1.0, "unit": "%"},
		{"key": "close", "title": "Fine if it is off by", "type": "number", "start": 10.0, "low": 0.0, "high": 100.0, "step": 1.0, "unit": "%"},
	],
}


func editor() -> String:
	return "Units"


func lists() -> Array[Dictionary]:
	return [ArmyLists.KINDS, ArmyLists.ABILITIES, ArmyLists.AIMS, ArmyLists.MANNERS, ArmyLists.MOVES, ArmyLists.CIRCUMSTANCES, ArmyLists.ENDINGS,
		ArmyLists.SHORTAGES, ArmyLists.GIVES_BACK, ArmyLists.SECTIONS, ArmyLists.MESSAGES, ArmyLists.TEXTS, ArmyLists.COLORS, BATTLES]


func forms() -> Dictionary:
	return {
		"UnitDef": {"title": "Units", "rows": {"look": "Name", "kind": "Kind", "previous": "Next level of", "research": "Research", "buildings": "Buildings",
			"conditions": "Only if", "costs": "Costs", "training_days": "Production time", "comes": "Come at once", "most": "At most", "upkeep": "Daily upkeep",
			"strength": "Strength against armor class", "armor": "Own armor class", "hit_points": "Hit points", "speed": "Speed", "attack_range": "Attack range",
			"reload": "Hits every", "ammo": "Shots", "nerve": "Runs away below", "aims": "Whom it hits", "manner": "In battle it", "abilities": "Abilities",
			"moves": "Moves", "terrains": "Terrain properties", "effects": "When it is ready"}},
		"ArmorDef": {"title": "Armor classes", "rows": {"look": "Name", "order": "Place", "strengths": "Who can hurt it"}},
	}


func numbers() -> PackedStringArray:
	return ["battle_luck", "battle_worn_strength", "battle_retreat", "battle_rounds", "battle_round_minutes", "training_places", "training_orders",
		"army_upgrade_share", "army_list_size", "army_card_width"]


func templates() -> Array[Dictionary]:
	return Starters.all()


func things_for(column: Dictionary) -> Array[Dictionary]:
	if column.has("prices"):
		return Values.prices()
	var result: Array[Dictionary] = []
	if column.has("terrains"):
		var terrains := map_terrains()
		for key: String in terrains:
			result.append({"key": key, "title": terrains[key]["name"], "group": "", "icon": load(terrains[key]["icon"])})
		return result
	if column.has("icons"):
		for file in ResourceLoader.list_directory(ICONS):
			if file.get_extension() == "svg":
				result.append({"key": file.get_basename(), "title": file.get_basename().capitalize(), "group": "", "icon": load(ICONS + file)})
		return result
	return super(column)


## Records of a list as things for a row: [{key, title, group, icon}]
static func records_of(list: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: String in MadeLists.records(list):
		result.append({"key": key, "title": MadeLists.title(list, key), "group": "", "icon": MadeLists.picture(list, key)})
	return result


## Terrains of the project's map: key -> {name, water, icon}. Without a map: the usual ones of the Map Workshop.
static func map_terrains() -> Dictionary:
	var source: Dictionary = MapData.DEFAULT_TERRAINS
	if DirAccess.dir_exists_absolute(MAPS):
		for file in DirAccess.get_files_at(MAPS):
			var map: Resource = load(MAPS + file) if file.get_extension() == "res" else null
			if map is MapData:
				source = map.terrains
				break
	var result := {}
	for key: String in source:
		result[key] = {"name": str(source[key].get("name", key)), "water": MapData.look(source[key], "ground") != MapData.Ground.LAND, "icon": MapData.terrain_icon(key, source[key])}
	return result


## The rules of a battle, from res://game/values.gd.
static func rules() -> Dictionary:
	return Battle.rules(func(key: String) -> Variant: return Values.Store.start_value(key))


static func short(value: float) -> String:
	return String.num(value, 2).trim_suffix(".0")
