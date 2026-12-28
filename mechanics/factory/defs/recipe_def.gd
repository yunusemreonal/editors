@tool
class_name RecipeDef
extends MadeThing
## A job a machine can do: inputs -> outputs, in how many days.

@export var name := "New recipe"
## Item -> count. Drag the item from the file system to the key box.
@export var inputs: Dictionary[ItemDef, int] = {}
@export var outputs: Dictionary[ItemDef, int] = {}
## Output -> how often it really comes out (0.1 = one time in ten). Not listed: always.
@export var chances: Dictionary[ItemDef, float] = {}
## Days needed to make it once.
@export_range(0.1, 30.0, 0.1, "or_greater") var days := 1.0


## "2 Iron + 1 Coal → 1 Steel (2 days)"
func describe() -> String:
	var sides := []
	for side: Dictionary in [inputs, outputs]:
		var parts := PackedStringArray()
		for item: ItemDef in side:
			if item:
				var often := "" if side == inputs or chance_of(item) >= 1.0 else " (%d%%)" % roundi(chance_of(item) * 100.0)
				parts.append("%d %s%s" % [side[item], item.name, often])
		sides.append(" + ".join(parts))
	return "%s → %s (%s day%s)" % [sides[0], sides[1], str(days).trim_suffix(".0"), "" if days == 1 else "s"]


func chance_of(item: ItemDef) -> float:
	return chances.get(item, 1.0)


## How many of an item one run makes on average.
func average(item: ItemDef) -> float:
	return outputs.get(item, 0) * chance_of(item)
