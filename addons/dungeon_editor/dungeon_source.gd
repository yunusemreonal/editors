@tool
extends "res://addons/ui_kit/definition_source.gd"
## What "Definitions..." of the Dungeon screens shows: floors, things, locks, looks, recipes, the rows of the forms, ready-made packs.

const Starters = preload("starters.gd")
const SOUNDS := "res://sounds/"


func editor() -> String:
	return "Dungeon"


func lists() -> Array[Dictionary]:
	return [DungeonLists.CELLS, DungeonLists.THINGS, DungeonLists.CIRCUITS, DungeonLists.LOCKS, DungeonLists.PICKUPS, DungeonLists.LOOKS, DungeonLists.DECOR,
		DungeonLists.ROOM_KINDS, DungeonLists.SHAPES, DungeonLists.PIECES, DungeonLists.ROOM_RECIPES, DungeonLists.RECIPES, DungeonLists.MOMENTS, BattleLists.DAMAGE,
		ValueLists.ACTIONS, DungeonLists.CHECKS]


func forms() -> Dictionary:
	return {
		"DungeonRoom": {"title": "Rooms", "rows": {
			"name": "Name", "kind": "Kind", "level": "Level", "look": "Look", "closes": "Doors", "says": "Says", "gives": "Reward", "shape": "Whole room", "facts": "Enemies", "used": "Used in"}},
		"DungeonThing": {"title": "Things in a room", "rows": {
			"what": "What it is", "enemy": "Enemy", "wave": "Wave", "color": "Color", "seconds": "Time", "text": "Text", "price": "Costs", "gives": "Gives", "picture": "Picture", "chance": "How often"}},
		"DungeonDef": {"title": "Dungeons", "rows": {
			"name": "Name", "mode": "Made", "steps": "Put together from", "rules": "Rules", "pool": "Rooms it can use", "next": "The stairs lead to", "says": "Says", "gives": "At the end", "look": "Look"}},
		"DungeonPlace": {"title": "Rooms in a dungeon", "rows": {"about": "Where it is", "key": "Key lying here"}},
		"DungeonStep": {"title": "Steps of a random dungeon", "rows": {
			"kind": "Kind of room", "count": "How many", "where": "Where", "lock": "Locked", "more": "More"}},
	}


func numbers() -> PackedStringArray:
	return ["spike_damage", "spikes_down", "spikes_up", "arrow_damage", "arrow_speed", "heart_health", "pot_heart_chance", "pot_coin_chance", "darkness"]


func templates() -> Array[Dictionary]:
	return Starters.all()


func things_for(column: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if column.has("sounds"):
		result.append({"key": "", "title": "None", "group": "", "icon": null})
		if DirAccess.dir_exists_absolute(SOUNDS):
			for file in ResourceLoader.list_directory(SOUNDS):
				if file.get_extension() == "tres":
					result.append({"key": file.get_basename(), "title": file.get_basename().capitalize(), "group": "", "icon": null})
		return result
	if column.has("values"):
		result.append({"key": "", "title": column.get("none", "None"), "group": "", "icon": null})
		for value in ValueList.list(true):
			if value["kind"] != "text":
				result.append({"key": value["key"], "title": value["title"], "group": value["group"], "icon": value.get("icon")})
		return result
	return super(column)
