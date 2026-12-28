@tool
class_name UnitDef
extends MadeThing
## One level of a unit: Militia, Cannon Lvl. 2... The file name is its key (cannon_2.tres -> "cannon_2").
## Every file in res://mechanics/army/units/ is in the game by itself. Edited in the Units screen of the editor.

const FOLDER := "res://mechanics/army/units/"
const OLD_MOVES := ["land", "water", "everywhere"]

## A higher level takes the name from level 1.
@export var name := "New unit"
## Key of the level before this one ("cannon"); empty for level 1.
@export var previous := ""
## What exactly it is: "Six-pounder", "Clemson class"...
@export var model := ""
@export_multiline var about := ""
@export var icon: Texture2D
## Key of its kind (Units > Definitions > Kinds of units); may be empty.
@export var kind := ""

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
## It hits every this many rounds: 1 = in every round.
@export_range(1, 100, 1, "or_greater") var reload := 1
## How often it can shoot from afar; after that it has to go close. 0: as often as it likes.
@export_range(0, 1000, 1, "or_greater") var ammo := 0
## Runs away on its own below this percent of its health. 0: only together with the army.
@export_range(0.0, 100.0, 1.0) var nerve := 0.0
## Whom it hits, how it moves in battle, what is special about it: keys from Units > Definitions.
@export var aims := "everyone"
@export var manner := "advance"
@export var abilities: Array[String] = []

@export_group("Terrain")
## Key of its way of moving (Units > Definitions > Ways of moving). Older files have a number here, which a String would
## not take, so the type is left open.
@export_storage var moves: Variant = "land":
	set(value):
		moves = OLD_MOVES[clampi(value, 0, OLD_MOVES.size() - 1)] if value is int else str(value)
## Terrain of the map -> what is different there. Not listed: as usual.
@export var terrains: Dictionary[String, UnitTerrain] = {}

@export_group("Production")
## What it costs. "money", "iron", "workers": a variable of res://game/values.gd. "item:lumber": taken from the storages.
## Workers come back when the unit is dismissed.
@export var costs: Dictionary[String, float] = {}
## Paid every day; written the same way.
@export var upkeep: Dictionary[String, float] = {}
@export_range(1, 365, 1, "or_greater") var training_days := 10
## How many come out of one training.
@export_range(1, 1000, 1, "or_greater") var comes := 1
## Not more than this many, together with those in training. 0: no limit.
@export_range(0, 1000, 1, "or_greater") var most := 0
## Keys of buildings that must stand in a single province. The technology it needs is set in the Tech or Units screen.
@export var buildings: Array[String] = []
## What else must be true before it can be trained.
@export var conditions: Array[EventCondition] = []
## What changes when it is ready.
@export var effects: Array[EventEffect] = []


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
	return base().name if level() == 1 else ArmyLists.text("level", {"name": base().name, "level": level()})


# --- On a terrain ("" = as usual) ---------------------------------------------


func can_enter(terrain: String, water: bool) -> bool:
	var there: UnitTerrain = terrains.get(terrain)
	if there and there.enter != UnitTerrain.Enter.AS_USUAL:
		return there.enter == UnitTerrain.Enter.YES
	return goes_usually(terrain, water)


## What its way of moving says, without what the unit itself says about the terrain.
func goes_usually(terrain: String, water: bool) -> bool:
	return MadeLists.value(ArmyLists.MOVES, moves, "water" if water else "land") and terrain not in MadeLists.value(ArmyLists.MOVES, moves, "but")


func hit_points_in(terrain: String) -> float:
	var there: UnitTerrain = terrains.get(terrain)
	return there.hit_points if there and there.hit_points > 0.0 else hit_points


func armor_in(terrain: String) -> String:
	var there: UnitTerrain = terrains.get(terrain)
	return there.armor if there and there.armor else armor


func speed_in(terrain: String) -> float:
	var there: UnitTerrain = terrains.get(terrain)
	return there.speed if there and there.speed >= 0.0 else speed


func range_in(terrain: String) -> float:
	var there: UnitTerrain = terrains.get(terrain)
	return there.attack_range if there and there.attack_range >= 0.0 else attack_range


## Percent added to its strength
func strength_in(terrain: String) -> float:
	var there: UnitTerrain = terrains.get(terrain)
	return there.strength if there else 0.0
