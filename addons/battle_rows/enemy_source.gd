@tool
extends "res://addons/ui_kit/definition_source.gd"
## What "Definitions..." of the Enemies and the Items screens shows: every list a fight is made of, the rows of the forms,
## ready-made packs.

const Starters = preload("starters.gd")
const FigureParts = preload("figure_parts.gd")
const Trial = preload("res://mechanics/enemies/trial_fight.gd")
const SOUNDS := "res://sounds/"
const WEAPON_LISTS := "res://addons/item_editor/weapon_lists.gd"


func editor() -> String:
	return "Enemies"


func lists() -> Array[Dictionary]:
	return [EnemyLists.FAMILIES, EnemyLists.RANKS, EnemyLists.IDLES, EnemyLists.WALKS, EnemyLists.ATTACKS, EnemyLists.ATTACK_STARTS, EnemyLists.PHASE_STARTS,
		BattleLists.DAMAGE, BattleLists.MOMENTS, BattleLists.ACTIONS, BattleLists.TARGETS, BattleLists.POWER_STARTS, BattleLists.SIGNS,
		EnemyLists.DEATHS, EnemyLists.ROLES, EnemyLists.VARIANTS, FigureParts.PARTS, FigureParts.FIGURES, FigureParts.POSES, EnemyLists.PLAYERS, EnemyLists.TRIALS, EnemyLists.TIMES,
		ValueLists.COMPARES, ValueLists.ACTIONS, ValueLists.PLACES, EnemyLists.CHECKS]


func forms() -> Dictionary:
	return {
		"EnemyDef": {"title": "Enemies", "rows": {
			"look": "Name", "family": "Family", "rank": "Rank", "size": "Size", "note": "Note",
			"strength": "Strength", "health": "Health", "touch": "Touching it", "pushed": "Pushed back", "stunned": "A hit stops it for",
			"idle": "Until it sees you", "before": "It", "sight": "Sees up to", "calls": "Wakes others", "gives_up": "Gives up after", "leash": "Goes back after",
			"then": "Then", "walks": "It comes", "speed": "Speed", "distance": "Keeps distance", "flees": "Flees below", "flies": "Flies",
			"leaves": "Leaves behind", "coins": "Coins", "heart": "A heart", "drops": "Items", "changes": "The game changes",
			"rules": "Only there if", "checks": "All of these are true",
			"looks": "Look and sound", "dies": "When it dies it", "tint": "Colored", "hop": "Hops while walking", "sounds": "Sounds"}},
		"EnemyAttack": {"title": "Attacks", "rows": {"hit": "Hit", "shape": "Shape", "when": "When", "meanwhile": "Meanwhile", "then": "Followed by", "look": "Pictures and sound"}},
		"EnemyPhase": {"title": "Phases", "rows": {"numbers": "From then on", "begins": "When it begins", "look": "Picture and sound"}},
		"FightPower": {"title": "Powers", "rows": {}},
	}


func numbers() -> PackedStringArray:
	return ["touch_push", "floor_hurts_every", "attack_chain", "power_chain", "sight_when_chasing"]


func templates() -> Array[Dictionary]:
	return Starters.all()


func things_for(column: Dictionary) -> Array[Dictionary]:
	if column.has("part"):
		# Shapes of weapons; there are none without the Item Editor.
		var parts: Array[Dictionary] = []
		if ResourceLoader.exists(WEAPON_LISTS):
			var Lists: Script = load(WEAPON_LISTS)
			for key: String in Lists.parts(column["part"]):
				parts.append({"key": key, "title": MadeLists.title(Lists.PARTS, key), "group": "", "icon": null})
		return parts
	if column.has("values"):
		var known: Array[Dictionary] = []
		for value in ValueList.list(true):
			known.append({"key": value["key"], "title": value["title"], "group": "", "icon": null})
		return known
	if column.has("sounds"):
		var result: Array[Dictionary] = []
		if DirAccess.dir_exists_absolute(SOUNDS):
			for file in ResourceLoader.list_directory(SOUNDS):
				if file.get_extension() == "tres":
					result.append({"key": file.get_basename(), "title": file.get_basename().capitalize(), "group": "", "icon": null})
		return result
	return super(column)
