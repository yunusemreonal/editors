@tool
class_name UnitDef
extends Resource
## One level of a unit: Militia, Cannon Lvl. 2... The file name is its key (cannon_2.tres -> "cannon_2").
## Every file in res://mechanics/army/units/ is in the game by itself. Edited in the Units screen of the editor.

enum Moves { ON_LAND, ON_WATER, EVERYWHERE }

## A higher level takes the name from level 1.
@export var name := "New unit"
## Key of the level before this one ("cannon"); empty for level 1.
@export var previous := ""
## What exactly it is: "Six-pounder", "Clemson class"...
@export var model := ""
@export_multiline var about := ""
@export var icon: Texture2D

@export_group("Battle")
## Key of its armor class (res://mechanics/army/armor/).
@export var armor := "infantry"
## Damage one of them can take.
@export_range(1.0, 1000.0, 0.5, "or_greater") var hit_points := 10.0
## Armor class -> damage one of them does per round when it attacks. Not listed: it cannot hit that class.
@export var attacking: Dictionary[String, float] = {}
## The same when it defends.
@export var defending: Dictionary[String, float] = {}
## km/h
@export_range(0.0, 1000.0, 0.5, "or_greater") var speed := 4.0
## How far it can hit, in km. 0: only up close.
@export_range(0.0, 1000.0, 0.05, "or_greater") var attack_range := 0.0

@export_group("Terrain")
@export var moves := Moves.ON_LAND
## Terrain of the map -> what is different there. Not listed: as usual.
@export var terrains: Dictionary[String, UnitTerrain] = {}

@export_group("Production")
## What it costs. "money", "iron", "workers": a variable of res://game/values.gd. "item:lumber": taken from the storages.
## Workers come back when the unit is dismissed.
@export var costs: Dictionary[String, float] = {}
## Paid every day; written the same way.
@export var upkeep: Dictionary[String, float] = {}
@export_range(1, 365, 1, "or_greater") var training_days := 10
## Keys of buildings that must stand in a single province. The technology it needs is set in the Tech or Units screen.
@export var buildings: Array[String] = []


func id() -> String:
	return resource_path.get_file().get_basename()


## The level before this one; null for level 1.
func before() -> UnitDef:
	if previous == "" or previous == id():
		return null
	var path := resource_path.get_base_dir().path_join(previous + ".tres")
	return load(path) as UnitDef if ResourceLoader.exists(path) else null


## Level 1 of this unit.
func base() -> UnitDef:
	var at: UnitDef = self
	for step in 100:
		var lower := at.before()
		if lower == null:
			break
		at = lower
	return at


func level() -> int:
	var at: UnitDef = self
	var result := 1
	while at.before() and result < 100:
		at = at.before()
		result += 1
	return result


## "Cannon", "Cannon Lvl. 2"
func title() -> String:
	return base().name if level() == 1 else "%s Lvl. %d" % [base().name, level()]


# --- On a terrain ("" = as usual) ---------------------------------------------


func can_enter(terrain: String, water: bool) -> bool:
	var there: UnitTerrain = terrains.get(terrain)
	if there and there.enter != UnitTerrain.Enter.AS_USUAL:
		return there.enter == UnitTerrain.Enter.YES
	return moves == Moves.EVERYWHERE or (moves == Moves.ON_WATER) == water


func hit_points_in(terrain: String) -> float:
	var there: UnitTerrain = terrains.get(terrain)
	return there.hit_points if there and there.hit_points > 0.0 else hit_points


func armor_in(terrain: String) -> String:
	var there: UnitTerrain = terrains.get(terrain)
	return there.armor if there and there.armor else armor


func speed_in(terrain: String) -> float:
	var there: UnitTerrain = terrains.get(terrain)
	return there.speed if there and there.speed >= 0.0 else speed


## Percent added to its strength
func strength_in(terrain: String) -> float:
	var there: UnitTerrain = terrains.get(terrain)
	return there.strength if there else 0.0
