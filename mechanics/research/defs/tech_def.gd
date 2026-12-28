@tool
class_name TechDef
extends MadeThing
## A technology. The file name is its key (steam_engine.tres -> "steam_engine").
## Every file in res://mechanics/research/techs/ is in the tree by itself. Edited in the Tech screen of the editor.

const FOLDER := "res://mechanics/research/techs/"

@export var name := "New technology"
@export_multiline var about := ""
@export var icon: Texture2D
## Keys from Tech > Definitions; empty for none.
@export var branch := ""
@export var era := ""
## Days of research at normal speed (Game.research_speed = 1).
@export_range(1, 1000, 1, "or_greater") var days := 20
## Paid from the treasury when its research begins.
@export_range(0, 100000, 1, "or_greater") var cost := 100
## Paid with it: "iron" (a value of game/values.gd) or "item:lumber" -> how many.
@export var also_costs: Dictionary[String, float] = {}
## Paid every day while it is researched. On days when it cannot be paid the work stands still.
@export var per_day: Dictionary[String, float] = {}
## Keys of the technologies that must be known first.
@export var needs: Array[String] = []
## So many of them are enough; 0 for all.
@export_range(0, 20) var needs_count := 0
## What must also be true to begin: 1000 in the treasury, 2 workshops, day 100...
@export var conditions: Array[EventCondition] = []
## Once this one is known these cannot be researched any more, and the other way round.
@export var excludes: Array[String] = []
## How often it can be researched; 0 for no end. Its changes come every time.
@export_range(0, 100) var times := 1
## Every time costs and lasts this many times as much as the time before.
@export var growth := 1.5
## What becomes available: "machine:...", "building:...", "unit:...". Something no technology unlocks is available from the start.
@export var unlocks: Array[String] = []
## Values that change when it is known.
@export var effects: Array[EventEffect] = []
## Key of an event that comes when it is finished; empty for none.
@export var event := ""
## Known when a new game begins. Its changes come then too.
@export var from_start := false
## The player does not see it until it can begin.
@export var hidden := false
## Place in the tree: column, row.
@export var cell := Vector2i.ZERO


## What beginning it costs. level: how often it is known already.
func price(level := 0) -> Dictionary:
	var by := pow(growth, level) * float(MadeLists.value(ResearchLists.BRANCHES, branch, "cost"))
	var result := {}
	if cost > 0:
		result["money"] = roundf(cost * by)
	for value: String in also_costs:
		result[value] = result.get(value, 0.0) + roundf(also_costs[value] * by)
	return result


func work(level := 0) -> float:
	return days * pow(growth, level)
