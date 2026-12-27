@tool
class_name EnemyAttack
extends Resource
## One attack of an enemy: when it starts, how long each part takes, and what it hits.

enum Kind {
	SWING, ## A piece of a circle in front of it.
	CIRCLE, ## Everything around it.
	DASH, ## It throws itself forward.
	SHOT, ## Something that flies.
	JUMP, ## It leaps to where the player is; nothing can hit it in the air.
	GROUND, ## Places on the floor that light up and then hurt.
	SUMMON, ## Calls other enemies.
}

const KIND_NAMES := ["Swing", "All around", "Dash", "Shot", "Jump", "On the ground", "Call enemies"]

@export var name := "Attack"
@export var kind := Kind.SWING
@export_range(0, 100, 1, "or_greater") var damage := 1
## How far the player is pushed back, in pixels.
@export var push := 40.0
## Kind of the damage, from Game.damage_kinds.
@export var damage_kind := ""
## Key of a file in res://effects/; it is given with the hit.
@export var effect := ""
@export_range(0.0, 1.0, 0.01) var effect_chance := 1.0

@export_group("When")
## The attack starts only if the player is this far away (from middle to middle, in pixels).
@export var from_distance := 0.0
@export var to_distance := 80.0
## Compared with the other attacks that could start now: 2 is picked twice as often as 1.
@export_range(0.0, 10.0, 0.1, "or_greater") var weight := 1.0
## Only in these phases: 0 is the first, before any other begins. Empty: always.
@export var phases := PackedInt32Array()
## Name of the attack that follows at once instead of standing still.
@export var then := ""
@export_range(0.0, 1.0, 0.05) var then_chance := 1.0

@export_group("Times")
## Seconds the player has to notice it.
@export var ready_time := 0.5
## Seconds it can hit.
@export var hit_time := 0.15
## Seconds it stands still afterwards; the moment to strike back.
@export var recover_time := 0.4
## Seconds until the same attack can start again.
@export var rest_time := 1.0
## Keeps turning to the player while getting ready.
@export var follows := true

@export_group("Shape")
## Swing, All around and Jump: how far it hits. Dash: how far it goes. Shot: how far it flies.
@export var reach := 70.0
## Swing: how wide. Shot: how far apart several shots go. In degrees.
@export_range(0.0, 360.0, 1.0) var angle := 90.0
## Shots, places on the ground, or enemies that come.
@export_range(1, 24, 1, "or_greater") var shots := 1
## Pixels per second.
@export var shot_speed := 260.0
@export var shot_size := 8.0
@export var shot_picture: Texture2D
## Shoots this often, one after the other.
@export_range(1, 40, 1, "or_greater") var bursts := 1
@export_range(0.03, 3.0, 0.01, "or_greater") var burst_gap := 0.15
## Degrees it turns between two of them; a ring that turns becomes a spiral.
@export_range(-180.0, 180.0, 1.0) var burst_turn := 0.0
## Degrees per second a shot turns to the player.
@export var homing := 0.0
@export var bounces := 0
## Hurts everybody this close to where the shot ends.
@export var blast := 0.0

@export_group("On the ground")
## Seconds from the light to the hit.
@export var mark_time := 0.8
## Half the width of each place.
@export var mark_size := 46.0
## The first is under the player, the others up to this far away from them.
@export var mark_spread := 120.0
## Keeps hurting for this many seconds.
@export var mark_stays := 0.0

@export_group("Call enemies")
## Key of a file in res://enemies/.
@export var enemy := ""
## Not more of them at once.
@export var most := 4

@export_group("Look")
## Shown while getting ready and while hitting; empty: the usual picture.
@export var ready_picture: Texture2D
@export var hit_picture: Texture2D
@export var sound: AudioStream


func total_time() -> float:
	return ready_time + hit_length() + recover_time


## Several shots one after the other take longer.
func hit_length() -> float:
	return maxf(hit_time, (bursts - 1) * burst_gap + 0.05) if kind == Kind.SHOT and bursts > 1 else hit_time


func is_in_phase(number: int) -> bool:
	return phases.is_empty() or phases.has(number)


## Does it hit something round? body: size of the enemy. Shots hit on their own.
func touches(from: Vector2, facing: Vector2, body: float, at: Vector2, radius: float) -> bool:
	var far := from.distance_to(at)
	match kind:
		Kind.SWING:
			if far > reach + radius:
				return false
			if far <= radius:
				return true
			# The edge of the target counts, not only its middle.
			var extra := asin(clampf(radius / far, 0.0, 1.0))
			return absf(facing.angle_to(at - from)) <= deg_to_rad(angle) / 2.0 + extra
		Kind.CIRCLE, Kind.JUMP:
			return far <= reach + radius
		Kind.DASH:
			return far <= body + radius
	return false


## How far away it can still hit somebody who stands still.
func farthest(body: float) -> float:
	match kind:
		Kind.DASH:
			return reach + body
		Kind.JUMP, Kind.GROUND, Kind.SUMMON:
			# They come to the player.
			return maxf(to_distance, reach)
	return reach


## Directions of the shots.
func shot_ways(facing: Vector2) -> PackedVector2Array:
	return FightShot.ways(facing, shots, angle)
