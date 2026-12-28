@tool
extends "res://addons/ui_kit/definition_source.gd"
## What Machines > Definitions shows: the lists of the factory, the rows of the forms, ready-made factories.

const Starters = preload("starters.gd")


func editor() -> String:
	return "Machine Maker"


func lists() -> Array[Dictionary]:
	return [FactoryLists.ITEM_KINDS, FactoryLists.PARTS, FactoryLists.MACHINE_GROUPS, FactoryLists.BUILDING_GROUPS]


func numbers() -> PackedStringArray:
	return ["belt_cost", "supply_gate_cost", "shipping_gate_cost", "refund_rate", "belt_speed", "supply_gate_speed",
		"input_stock", "output_stock", "resource_bonus", "work_speed"]


func forms() -> Dictionary:
	return {
		"MachineDef": {"title": "Machines", "rows": {"look": "Name", "group": "Group", "color": "Color", "footprint": "Size and ports",
			"cost": "Cost", "also_costs": "Also costs", "running": "Uses every day", "speed": "Speed", "limit": "Most in a building",
			"holds_in": "Inputs it holds", "holds_out": "Items on its shelf", "recipes": "Recipes"}},
		"RecipeDef": {"title": "Recipes", "rows": {"inputs": "From", "outputs": "Makes", "days": "Days"}},
		"ItemDef": {"title": "Items", "rows": {"look": "Name", "kind": "Kind"}},
		"BuildingDef": {"title": "Buildings", "rows": {"look": "Name", "group": "Group", "cost": "Cost", "also_costs": "Also costs",
			"upkeep": "Every day", "per_province": "Most in a province", "per_country": "Most in the country",
			"interior": "Interior", "groups_inside": "What fits inside", "storage": "Storage", "adds_storage": "Storage for others",
			"makes": "Makes every day", "needs": "Needs for that", "only_on_resource": "Where"}},
		"RoomDef": {"title": "Rooms", "rows": {"look": "Name", "color": "Color", "size": "Size", "plan": "Plan"}},
	}


func templates() -> Array[Dictionary]:
	return Starters.all()


## Things something can cost: values of the game (those of the top bar first) and items.
static func prices() -> Array[Dictionary]:
	const Store = preload("res://addons/ui_kit/scripts/store.gd")
	var bar: Array = load(Store.SCRIPT).get_script_constant_map().get("TOP_BAR", []) if ResourceLoader.exists(Store.SCRIPT) else []
	var result: Array[Dictionary] = []
	for value in Store.list():
		if not value["computed"] and (value["value"] is int or value["value"] is float) and (value["name"] in bar or bar.is_empty()):
			result.append({"key": value["name"], "title": value["title"], "group": "Values", "icon": Store.load_icon(value["icon"])})
	for thing in items():
		result.append({"key": "item:" + thing["key"], "title": thing["title"], "group": "Items", "icon": thing["icon"]})
	return result


## All items for a picker; the item itself is the key in recipes.
static func items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var all := MadeLists.things("ItemDef")
	for kind: String in MadeLists.records(FactoryLists.ITEM_KINDS).keys() + [""]:
		for key: String in all:
			var known := MadeLists.has(FactoryLists.ITEM_KINDS, all[key].kind)
			if all[key].kind == kind or kind == "" and not known:
				result.append({"key": key, "title": all[key].name, "group": MadeLists.title(FactoryLists.ITEM_KINDS, kind) if kind else "Other",
					"icon": all[key].icon, "value": all[key]})
	return result


static func title_of(value: String) -> String:
	for thing in prices():
		if thing["key"] == value:
			return thing["title"]
	return value.capitalize()


static func price_text(price: Dictionary) -> String:
	var parts := PackedStringArray()
	for value: String in price:
		parts.append("%s %s" % [short(price[value]), title_of(value)])
	return ", ".join(parts) if parts else "nothing"


static func short(number: float) -> String:
	return String.num(number, 2 if absf(number) < 10.0 else 1).trim_suffix(".0")
