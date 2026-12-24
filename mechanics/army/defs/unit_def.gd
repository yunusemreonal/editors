@tool
class_name UnitDef
extends Resource
## A unit type: militia, cavalry, cannon... The file name is its key (cannon.tres -> "cannon").
## Every file in res://mechanics/army/units/ is in the game by itself. Edited in the Units screen of the editor.

enum Kind { INFANTRY, CAVALRY, ARTILLERY }

@export var name := "New unit"
@export_multiline var about := ""
@export var icon: Texture2D
@export var kind := Kind.INFANTRY

@export_group("Battle")
## Damage one of them does per round.
@export_range(0.0, 1000.0, 0.5, "or_greater") var attack := 10.0
## Damage one of them can take.
@export_range(1.0, 10000.0, 1.0, "or_greater") var health := 100.0
## Share of the damage it does not feel (0.2 = 20%).
@export_range(0.0, 0.9, 0.01) var defense := 0.0
## Rounds it can shoot before the two sides meet. 0: fights only up close.
@export_range(0, 10, 1) var reach := 0
## Its damage is multiplied by these against each kind.
@export_range(0.0, 5.0, 0.05) var against_infantry := 1.0
@export_range(0.0, 5.0, 0.05) var against_cavalry := 1.0
@export_range(0.0, 5.0, 0.05) var against_artillery := 1.0
## Terrain of the map -> its damage there is multiplied by this. A terrain not listed is 1.
@export var terrain: Dictionary[String, float] = {}

@export_group("Cost")
## Paid from the treasury.
@export_range(0, 100000, 1, "or_greater") var cost := 50
## Taken from the storages.
@export var items: Dictionary[ItemDef, int] = {}
## Taken from the workers of the country; they come back when the unit is dismissed.
@export_range(0, 100000, 1, "or_greater") var men := 100
@export_range(1, 365, 1, "or_greater") var training_days := 10
## Paid every day.
@export_range(0.0, 1000.0, 0.1, "or_greater") var upkeep := 1.0


func id() -> String:
	return resource_path.get_file().get_basename()


func against(other: Kind) -> float:
	return [against_infantry, against_cavalry, against_artillery][other]


## "40 Treasury, 5 Lumber, 100 men"
func cost_text(money_title: String) -> String:
	var parts := PackedStringArray()
	if cost:
		parts.append("%d %s" % [cost, money_title])
	for item: ItemDef in items:
		if item:
			parts.append("%d %s" % [items[item], item.name])
	if men:
		parts.append("%d men" % men)
	return ", ".join(parts)
