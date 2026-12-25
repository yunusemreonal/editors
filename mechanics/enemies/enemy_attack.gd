@tool
class_name EnemyAttack
extends Resource
## One attack of an enemy: when it starts, how long each part takes, and what it hits.

enum Kind {
	SWING, ## A piece of a circle in front of it.
	CIRCLE, ## Everything around it.
	DASH, ## It throws itself forward.
	SHOT, ## Something that flies.
}

const KIND_NAMES := ["Swing", "All around", "Dash", "Shot"]

@export var name := "Attack"
@export var kind := Kind.SWING
@export_range(0, 100, 1, "or_greater") var damage := 1
## How far the player is pushed back, in pixels.
@export var push := 40.0

@export_group("When")
## The attack starts only if the player is this far away (from middle to middle, in pixels).
@export var from_distance := 0.0
@export var to_distance := 80.0
## Compared with the other attacks that could start now: 2 is picked twice as often as 1.
@export_range(0.0, 10.0, 0.1, "or_greater") var weight := 1.0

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
## Swing and All around: how far it hits. Dash: how far it goes. Shot: how far it flies.
@export var reach := 70.0
## Swing: how wide. Shot: how far apart several shots go. In degrees.
@export_range(0.0, 360.0, 1.0) var angle := 90.0
@export_range(1, 24, 1, "or_greater") var shots := 1
## Pixels per second.
@export var shot_speed := 260.0
@export var shot_size := 8.0
@export var shot_picture: Texture2D

@export_group("Look")
## Shown while getting ready and while hitting; empty: the usual picture.
@export var ready_picture: Texture2D
@export var hit_picture: Texture2D
@export var sound: AudioStream


func total_time() -> float:
	return ready_time + hit_time + recover_time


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
		Kind.CIRCLE:
			return far <= reach + radius
		Kind.DASH:
			return far <= body + radius
	return false


## How far away it can still hit somebody who stands still.
func farthest(body: float) -> float:
	return reach + body if kind == Kind.DASH else reach


## Directions of the shots.
func shot_ways(facing: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in shots:
		var turn := 0.0
		if shots > 1:
			# A full circle has no two shots on top of each other.
			turn = float(i) / shots * 360.0 if angle >= 360.0 else lerpf(-angle / 2.0, angle / 2.0, float(i) / (shots - 1))
		result.append(facing.rotated(deg_to_rad(turn)))
	return result
