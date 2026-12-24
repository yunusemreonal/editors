@tool
class_name RecipeDef
extends Resource
## A job a machine can do: inputs -> outputs, in how many days.

@export var name := "New recipe"
## Item -> count. Drag the item from the file system to the key box.
@export var inputs: Dictionary[ItemDef, int] = {}
@export var outputs: Dictionary[ItemDef, int] = {}
## Days needed to make it once.
@export_range(0.1, 30.0, 0.1) var days := 1.0


## "2 Iron + 1 Coal → 1 Steel (2 days)"
func describe() -> String:
	var sides := []
	for side: Dictionary in [inputs, outputs]:
		var parts := PackedStringArray()
		for item: ItemDef in side:
			if item:
				parts.append("%d %s" % [side[item], item.name])
		sides.append(" + ".join(parts))
	return "%s → %s (%s day%s)" % [sides[0], sides[1], str(days).trim_suffix(".0"), "" if days == 1 else "s"]
