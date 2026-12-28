@tool
class_name WeaponMove
extends Resource
## One strike of a weapon. A weapon has several of them that follow each other while the player keeps striking.
## Most numbers are times the values of the game (sword_damage, sword_reach...), so that everything that changes
## those values changes the moves, too.

enum Kind { SWING, STAB, SPIN, SHOT }

const KIND_NAMES := ["Swing", "Stab", "Spin", "Shot"]

@export var name := "Swing"
@export var kind := Kind.SWING
## × sword_damage
@export_range(0.0, 10.0, 0.05, "or_greater") var damage := 1.0
## × sword_push
@export_range(0.0, 10.0, 0.05, "or_greater") var push := 1.0
## Kind of the damage; empty: that of the weapon.
@export var damage_kind := ""

@export_group("Times")
## Seconds the weapon is drawn back before.
@export_range(0.0, 3.0, 0.01, "or_greater") var ready := 0.0
## × sword_time
@export_range(0.05, 10.0, 0.05, "or_greater") var time := 1.0
## × sword_rest
@export_range(0.0, 10.0, 0.05, "or_greater") var rest := 1.0

@export_group("Shape")
## × sword_reach
@export_range(0.1, 5.0, 0.05, "or_greater") var reach := 1.0
## Swing: × sword_angle
@export_range(0.05, 3.0, 0.05, "or_greater") var angle := 1.0
## Stab: width in pixels.
@export var wide := 18.0
## Swing: from the other side.
@export var back := false
## The player steps forward this far, in pixels.
@export var lunge := 0.0
## Nothing hurts the player meanwhile.
@export var safe := false

@export_group("Shot")
@export_range(1, 24, 1, "or_greater") var shots := 1
## Degrees between the first and the last. 360: in all directions.
@export_range(0.0, 360.0, 1.0) var spread := 0.0
@export var shot_speed := 460.0
@export var shot_reach := 380.0
@export var shot_size := 6.0
## Flies on through this many enemies.
@export var pierces := 0
@export var bounces := 0
## Degrees per second it turns to the nearest enemy.
@export var turns := 0.0
## Hurts everybody this close to where it ends.
@export var blast := 0.0
@export var shot_picture: Texture2D

@export_group("Effect")
## Key of a file in res://effects/.
@export var effect := ""
@export_range(0.0, 1.0, 0.01) var effect_chance := 1.0


func problems() -> PackedStringArray:
	var result := PackedStringArray()
	if ItemLists.warns("no_damage") and damage <= 0.0 and effect == "":
		result.append("\"%s\" does no damage." % name)
	if ItemLists.warns("slow_start") and ready > ItemLists.limit("slow_start"):
		result.append("\"%s\" comes %.2f s after the click; that feels slow." % [name, ready])
	if effect and EffectDef.read(effect) == null:
		result.append("\"%s\" gives the effect \"%s\", which does not exist." % [name, effect])
	if ItemLists.warns("slow_shot") and kind == Kind.SHOT and shot_speed < ItemLists.limit("slow_shot"):
		result.append("The shot of \"%s\" is slower than anybody walks." % name)
	return result
