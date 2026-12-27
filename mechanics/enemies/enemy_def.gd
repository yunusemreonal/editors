@tool
class_name EnemyDef
extends Resource
## A kind of enemy. The file name is its key: res://enemies/slime.tres -> "slime".
## Edited in the Enemies screen of the editor; every setting is also here, in the Inspector.

const FOLDER := "res://enemies/"

## What it does until it sees the player.
enum Before { STANDS, WANDERS }

@export var name := "New enemy"
@export var picture: Texture2D
## Height of the picture in the game, in pixels.
@export_range(8.0, 400.0, 1.0, "or_greater") var tall := 56.0
## Half of its width: the part that can be hit.
@export_range(4.0, 120.0, 1.0, "or_greater") var body := 16.0
@export var is_boss := false

@export_group("Strength")
@export_range(1, 1000, 1, "or_greater") var health := 6
## Damage when the player runs into it. 0: harmless.
@export_range(0, 100, 1, "or_greater") var touch_damage := 1
## 1: pushed back by the sword as usual, 0: does not move at all.
@export_range(0.0, 2.0, 0.05) var pushed := 1.0
## A hit stops what it is doing for this long. 0: nothing stops it.
@export_range(0.0, 2.0, 0.05) var stunned := 0.25

@export_group("Movement")
@export var before := Before.WANDERS
## Pixels per second. The player walks with Game.walk_speed.
@export var speed := 90.0
## How far it sees; walls are in the way.
@export var sight := 260.0
## Gives up if the player is out of sight this long, in seconds.
@export var gives_up_after := 3.0
## It wants to be this far from the player. 0: comes as close as it can.
@export var keeps_distance := 0.0
## It walks over pits and spikes.
@export var flies := false

@export_group("Attacks")
## EnemyAttack
@export var attacks: Array[Resource] = []
## Seconds between two attacks, whichever they are.
@export var pause := 0.4

@export_group("Leaves behind")
@export var coins_from := 0
@export var coins_to := 2
@export_range(0.0, 1.0, 0.05) var heart_chance := 0.15
## ItemDrop: each one falls or not on its own.
@export var drops: Array[Resource] = []


func id() -> String:
	return resource_path.get_file().get_basename()


static func read(key: String) -> EnemyDef:
	var path := FOLDER + key + ".tres"
	return load(path) as EnemyDef if key and ResourceLoader.exists(path) else null


static func all() -> Dictionary[String, EnemyDef]:
	var result: Dictionary[String, EnemyDef] = {}
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in ResourceLoader.list_directory(FOLDER):
			var def := load(FOLDER + file) as EnemyDef if file.ends_with(".tres") else null
			if def:
				result[file.get_basename()] = def
	return result


## What would go wrong in the game, or be unfair.
func problems() -> PackedStringArray:
	var result := PackedStringArray()
	if picture == null:
		result.append("It has no picture.")
	var harmful := touch_damage > 0
	var farthest := 0.0
	for attack: EnemyAttack in attacks:
		if attack == null:
			continue
		harmful = harmful or attack.damage > 0
		farthest = maxf(farthest, attack.to_distance)
		if attack.damage == 0:
			result.append("\"%s\" does no damage." % attack.name)
		if attack.from_distance >= attack.to_distance:
			result.append("\"%s\" never starts: the player would have to be farther than %d and closer than %d." % [attack.name, roundi(attack.from_distance), roundi(attack.to_distance)])
		elif attack.to_distance > attack.farthest(body) + 14.0:
			result.append("\"%s\" starts when the player is %d away but only hits up to %d; it often hits nothing." % [attack.name, roundi(attack.to_distance), roundi(attack.farthest(body))])
		if attack.ready_time < 0.25:
			result.append("\"%s\" comes after %.2f seconds; hardly anybody can react that fast." % [attack.name, attack.ready_time])
		if attack.weight <= 0.0:
			result.append("\"%s\" is never picked, because its weight is 0." % attack.name)
	if not harmful:
		result.append("It cannot hurt the player: it has no attack, and touching it does nothing.")
	if keeps_distance > 0.0 and not attacks.is_empty() and keeps_distance * 0.75 > farthest:
		result.append("It stays %d away from the player, but its attacks only start closer than %d." % [roundi(keeps_distance), roundi(farthest)])
	return result
