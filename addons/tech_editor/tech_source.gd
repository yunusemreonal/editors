@tool
extends "res://addons/ui_kit/definition_source.gd"
## What Tech > Definitions shows: the lists of the research, the rows of the form, ready-made trees.

const Starters = preload("starters.gd")


func editor() -> String:
	return "Tech Tree"


func lists() -> Array[Dictionary]:
	return [ResearchLists.BRANCHES, ResearchLists.ERAS, ResearchLists.FEATURES, ResearchLists.UNLOCKS, ResearchLists.STATES]


func forms() -> Dictionary:
	return {"TechDef": {"title": "Technologies", "rows": {"look": "Name", "branch": "Branch", "era": "Era", "days": "Takes", "cost": "Cost",
		"also_costs": "Also costs", "per_day": "Every day", "needs": "Needs", "needs_count": "How many of them", "conditions": "Conditions",
		"excludes": "Rules out", "unlocks": "Unlocks", "effects": "Changes", "event": "Event", "times": "How often", "from_start": "At the start",
		"hidden": "Secret"}}}


func numbers() -> PackedStringArray:
	return ["research_speed", "research_places", "research_queue", "research_keeps_work", "research_box", "research_gap"]


func templates() -> Array[Dictionary]:
	return Starters.all()
