@tool
class_name FightShot
extends RefCounted
## Something that flies, from the player or from an enemy.

var by_hero := false
## Who shot it; null: a trap.
var by: RefCounted
var what := ""
var at := Vector2.ZERO
var way := Vector2.RIGHT
var speed := 300.0
var reach := 400.0
var size := 7.0
var damage := 1.0
var kind := ""
var push := 40.0
var critical := false
var effect := ""
var effect_chance := 1.0
var turns := 0.0
var bounces := 0
var pierces := 0
var blast := 0.0
var picture: Texture2D
var color := Color("#f7a63b")
## Does it set off what happens "when it hits"?
var counts_as_hit := true

var gone := 0.0
## Already hit.
var struck := []
## The player that plays alone has decided to get out of the way.
var care := -1


static func from_attack(attack: EnemyAttack) -> FightShot:
	var made := FightShot.new()
	made.what = attack.name
	made.speed = attack.shot_speed
	made.reach = attack.reach
	made.size = attack.shot_size
	made.damage = attack.damage
	made.kind = attack.damage_kind
	made.push = attack.push
	made.effect = attack.effect
	made.effect_chance = attack.effect_chance
	made.turns = attack.homing
	made.bounces = attack.bounces
	made.blast = attack.blast
	made.picture = attack.shot_picture
	return made


static func from_move(move: WeaponMove) -> FightShot:
	var made := FightShot.new()
	made.by_hero = true
	made.what = move.name
	made.speed = move.shot_speed
	made.reach = move.shot_reach
	made.size = move.shot_size
	made.effect = move.effect
	made.effect_chance = move.effect_chance
	made.turns = move.turns
	made.bounces = move.bounces
	made.pierces = move.pierces
	made.blast = move.blast
	made.picture = move.shot_picture
	return made


static func from_power(power: FightPower) -> FightShot:
	var made := FightShot.new()
	made.what = power.what()
	made.speed = power.speed
	made.reach = power.reach
	made.size = power.size
	made.damage = power.amount
	made.kind = power.kind
	made.push = power.push
	made.effect = power.effect
	made.turns = power.turns
	made.picture = power.picture
	made.counts_as_hit = false
	return made


## Directions of several shots.
static func ways(facing: Vector2, count: int, angle: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in count:
		var turn := 0.0
		if count > 1:
			# A full circle has no two shots on top of each other.
			turn = float(i) / count * 360.0 if angle >= 360.0 else lerpf(-angle / 2.0, angle / 2.0, float(i) / (count - 1))
		result.append(facing.rotated(deg_to_rad(turn)))
	return result
