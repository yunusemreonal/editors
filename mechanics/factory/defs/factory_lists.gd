@tool
class_name FactoryLists
## The lists of the factory that can be changed in Machines > Definitions. What is written here is only what they
## start with; a changed list is in res://definitions/. Read with MadeLists.value(FactoryLists.ITEM_KINDS, "raw", "pulled").

const ITEM_KINDS := {
	"file": "item_kinds", "title": "Kinds of items", "least": 1, "used_in": [["ItemDef", "kind"]],
	"about": "Every item is of one kind. The kind decides what buildings do with it.",
	"first": {
		"raw": {"name": "Raw material", "color": Color("#b08a5a"), "pulled": true},
		"part": {"name": "Part", "color": Color("#8aa0b8")},
		"weapon": {"name": "Weapon", "color": Color("#c86a5a")},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#9a9a9a")},
		{"key": "icon", "title": "Picture", "type": "icon", "start": null},
		{"key": "pulled", "title": "Gates can take it out of the storage", "type": "flag", "start": false,
			"tip": "Off: it can only be made inside and shipped away."},
		{"key": "about", "title": "Notes", "type": "long", "start": ""},
	],
}

## What a part that is no machine does.
const DOES := {
	"carry": "Carries items along its arrow (conveyor)", "take": "Takes items out of the storage (supply gate)",
	"give": "Puts items into the storage (shipping gate)", "pass": "Takes from conveyors and hands on, one after the other (splitter)",
}
const PARTS := {
	"file": "factory_parts", "title": "Conveyors and gates", "used_in": [["TechDef", "unlocks", "part:"]],
	"about": "Parts that carry items between machines. Speed and cost are multiples of the numbers in game/values.gd, so events that change those still work.",
	"first": {
		"belt": {"name": "Conveyor", "does": "carry", "icon": "res://mechanics/factory/icons/belt.svg", "color": Color("#47494d"),
			"about": "Carries items in the direction of its arrow. Drag over empty floor to draw it."},
		"supply": {"name": "Supply gate", "does": "take", "icon": "res://mechanics/factory/icons/supply.svg", "color": Color("#4f7a3c"),
			"about": "Pulls the raw material you choose from the building's storage onto the conveyor it faces."},
		"shipping": {"name": "Shipping gate", "does": "give", "icon": "res://mechanics/factory/icons/shipping.svg", "color": Color("#8a3e30"),
			"about": "Sends every item that flows into it to the building's storage. Weapons go to the arsenal."},
	},
	"columns": [
		{"key": "does", "title": "What it does", "type": "choice", "options": DOES, "start": "carry", "again": true},
		{"key": "icon", "title": "Picture", "type": "icon", "start": null},
		{"key": "color", "title": "Color", "type": "color", "start": Color("#5a5048")},
		{"key": "arrow", "title": "Color of the arrows", "type": "color", "start": Color("#d9b44a"), "only": ["does", ["carry"]]},
		{"key": "about", "title": "Explanation for the player", "type": "long", "start": ""},
		{"key": "cost", "title": "Cost", "type": "number", "start": 1.0, "low": 0.0, "high": 20.0, "step": 0.1, "unit": "× usual",
			"tip": "belt_cost, supply_gate_cost and shipping_gate_cost in game/values.gd are the usual costs."},
		{"key": "speed", "title": "Speed", "type": "number", "start": 1.0, "low": 0.1, "high": 20.0, "step": 0.1, "unit": "× usual",
			"tip": "belt_speed and supply_gate_speed in game/values.gd are the usual speeds.", "only": ["does", ["carry", "take"]]},
		{"key": "kinds", "title": "Only for these kinds", "type": "several", "list": ITEM_KINDS, "start": [],
			"tip": "None ticked: for all kinds.", "only": ["does", ["take", "give", "pass"]]},
		{"key": "room", "title": "Items it can hold", "type": "number", "start": 4, "low": 1, "high": 50, "step": 1, "only": ["does", ["pass"]]},
	],
}

const MACHINE_GROUPS := {
	"file": "machine_groups", "title": "Groups of machines", "used_in": [["MachineDef", "group"], ["BuildingDef", "groups_inside"]],
	"about": "Headings in the list of parts while the player builds. Machines without a group come first.",
	"first": {},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#9a9a9a")},
		{"key": "icon", "title": "Picture", "type": "icon", "start": null},
		{"key": "about", "title": "Notes", "type": "long", "start": ""},
	],
}

const BUILDING_GROUPS := {
	"file": "building_groups", "title": "Groups of buildings", "used_in": [["BuildingDef", "group"]],
	"about": "Headings in the build menu. Buildings without a group come first.",
	"first": {},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#9a9a9a")},
		{"key": "icon", "title": "Picture", "type": "icon", "start": null},
		{"key": "about", "title": "Notes", "type": "long", "start": ""},
	],
}
