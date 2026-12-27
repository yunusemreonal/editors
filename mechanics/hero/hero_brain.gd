@tool
class_name HeroBrain
extends RefCounted
## Walking, sword and dodge of the player, with the numbers of game/values.gd. The player in the game and
## the trial in the Enemies screen use the same one. Like EnemyBrain it moves nothing itself.

enum State { FREE, SWING, DODGE, DEAD }

const NUMBERS := ["walk_speed", "safe_after_hit", "sword_damage", "sword_reach", "sword_angle", "sword_time", "sword_rest", "sword_push", "dodge_distance", "dodge_time", "dodge_rest", "armor", "block_chance", "critical_chance", "critical_times"]

## For a game whose values.gd does not have them.
const USUAL := {"armor": 0, "block_chance": 0.0, "critical_chance": 0.0, "critical_times": 2.0}

signal hurt_by(damage: int)
## A hit that did nothing.
signal blocked

## Half of the width.
var body := 13.0
var at := Vector2.ZERO
var velocity := Vector2.ZERO
var facing := Vector2.DOWN
var state := State.FREE
var time := 0.0
## The numbers of game/values.gd.
var numbers := {}
var health := 6
## Already hit by this swing.
var struck := []

var _safe := 0.0
var _sword_rest := 0.0
var _dodge_rest := 0.0
var _way := Vector2.ZERO
var _pushed := Vector2.ZERO


## read: name -> value of the game.
func _init(read: Callable) -> void:
	for key: String in NUMBERS:
		numbers[key] = float(read.call(key))
	health = int(read.call("health"))


func step(delta: float, wish: Vector2) -> void:
	time += delta
	_safe -= delta
	_sword_rest -= delta
	_dodge_rest -= delta
	velocity = Vector2.ZERO
	match state:
		State.FREE:
			velocity = wish.limit_length() * numbers["walk_speed"]
			if wish:
				facing = wish.normalized()
		State.SWING:
			velocity = wish.limit_length() * numbers["walk_speed"] * 0.35
			if time >= numbers["sword_time"]:
				_go(State.FREE)
		State.DODGE:
			velocity = _way * numbers["dodge_distance"] / maxf(numbers["dodge_time"], 0.01)
			if time >= numbers["dodge_time"]:
				_go(State.FREE)
	velocity += _pushed
	_pushed = _pushed.move_toward(Vector2.ZERO, _pushed.length() * minf(delta * 14.0, 1.0) + delta * 20.0)


func swing(way := Vector2.ZERO) -> bool:
	if state != State.FREE or _sword_rest > 0.0:
		return false
	if way:
		facing = way.normalized()
	struck.clear()
	_sword_rest = numbers["sword_time"] + numbers["sword_rest"]
	_go(State.SWING)
	return true


func dodge(way := Vector2.ZERO) -> bool:
	if state != State.FREE or _dodge_rest > 0.0:
		return false
	_way = way.normalized() if way else facing
	_dodge_rest = numbers["dodge_time"] + numbers["dodge_rest"]
	_go(State.DODGE)
	return true


## Damage of the hit that lands now; sometimes a critical one.
func strike() -> int:
	var damage: float = numbers["sword_damage"]
	if randf() < numbers["critical_chance"]:
		damage *= maxf(numbers["critical_times"], 1.0)
	return roundi(damage)


## Does the sword touch this right now?
func sword_touches(where: Vector2, radius: float) -> bool:
	if state != State.SWING:
		return false
	var far := at.distance_to(where)
	if far > numbers["sword_reach"] + radius:
		return false
	return far <= radius or absf(facing.angle_to(where - at)) <= deg_to_rad(numbers["sword_angle"]) / 2.0 + asin(clampf(radius / far, 0.0, 1.0))


func is_safe() -> bool:
	return state == State.DEAD or state == State.DODGE or _safe > 0.0


## Returns true if it hurt.
func hurt(damage: int, push := Vector2.ZERO) -> bool:
	if is_safe() or damage <= 0:
		return false
	_safe = numbers["safe_after_hit"]
	if randf() < numbers["block_chance"]:
		blocked.emit()
		return false
	damage = GearRules.after_armor(damage, numbers["armor"])
	health = maxi(health - damage, 0)
	_pushed = push * 14.0
	hurt_by.emit(damage)
	if health == 0:
		_go(State.DEAD)
	return true


func _go(to: State) -> void:
	state = to
	time = 0.0
