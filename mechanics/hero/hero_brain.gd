@tool
class_name HeroBrain
extends RefCounted
## Walking, weapon and dodge of the player, with the numbers of game/values.gd and the moves of the weapon.
## The player in the game and the trials in the editor use the same one. Like EnemyBrain it moves nothing itself;
## what its strikes do is worked out by Fight.

enum State { FREE, READY, SWING, DODGE, DEAD }

const NUMBERS := ["walk_speed", "safe_after_hit", "sword_damage", "sword_reach", "sword_angle", "sword_time", "sword_rest", "sword_push", "dodge_distance", "dodge_time", "dodge_rest", "armor", "block_chance", "critical_chance", "critical_times", "max_health"]

## For a game whose values.gd does not have them.
const USUAL := {"armor": 0, "block_chance": 0.0, "critical_chance": 0.0, "critical_times": 2.0, "max_health": 1, "kit": null}

signal hurt_by(damage: int)
signal healed(health: int)
## A hit that did nothing.
signal blocked
signal dodged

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
## What is worn: moves, powers, protection.
var kit := GearKit.new()
var effects := EffectsOn.new()
## The strike that is going on, or was the last one.
var move: WeaponMove
## Already hit by this strike.
var struck := []
## The last strike() was a critical one.
var was_critical := false
## Holding the button: how long, in seconds.
var is_holding := false
var charge := 0.0
## Power -> seconds until it can happen again. Used by Fight.
var rests := {}
## Power -> how often its moment has come.
var counts := {}

var _usual := WeaponMove.new()
var _next := 0
var _combo_left := 0.0
var _safe := 0.0
var _sword_rest := 0.0
var _dodge_rest := 0.0
var _way := Vector2.ZERO
var _pushed := Vector2.ZERO


## read: name -> value of the game; "kit" -> GearKit or null.
func _init(read: Callable) -> void:
	for key: String in NUMBERS:
		numbers[key] = float(read.call(key))
	health = int(read.call("health"))
	var worn: Variant = read.call("kit")
	if worn is GearKit:
		kit = worn
	move = next_move()


func step(delta: float, wish: Vector2) -> void:
	_safe -= delta
	_sword_rest -= delta
	_dodge_rest -= delta
	velocity = Vector2.ZERO
	if effects.is_stopped() and state != State.DODGE:
		if state != State.DEAD:
			_go(State.FREE)
		charge = 0.0
		_slide(delta)
		return
	time += delta
	if state == State.FREE and _sword_rest <= 0.0:
		_combo_left -= delta
	charge = charge + delta if is_holding and kit.charged and state == State.FREE else 0.0 if not is_holding else charge
	var walk: float = numbers["walk_speed"] * effects.walk()
	match state:
		State.FREE:
			velocity = wish.limit_length() * walk * (0.6 if charge > 0.15 else 1.0)
			if wish and charge < 0.15:
				facing = wish.normalized()
		State.READY:
			velocity = wish.limit_length() * walk * 0.35
			if time >= move.ready:
				_go(State.SWING)
		State.SWING:
			velocity = wish.limit_length() * walk * 0.35 + facing * move.lunge / swing_time(move)
			if time >= swing_time(move):
				_go(State.FREE)
		State.DODGE:
			velocity = _way * numbers["dodge_distance"] / maxf(numbers["dodge_time"], 0.01)
			if time >= numbers["dodge_time"]:
				_go(State.FREE)
	_slide(delta)


func _slide(delta: float) -> void:
	if _pushed == Vector2.ZERO:
		return
	velocity += _pushed
	_pushed = _pushed.move_toward(Vector2.ZERO, _pushed.length() * minf(delta * 14.0, 1.0) + delta * 20.0)


# --- Striking -----------------------------------------------------------------


## The move that comes with the next strike.
func next_move() -> WeaponMove:
	if kit.moves.is_empty():
		return _usual
	return kit.moves[_next % kit.moves.size() if _combo_left > 0.0 else 0]


func swing(way := Vector2.ZERO) -> bool:
	if state != State.FREE or _sword_rest > 0.0 or effects.is_stopped():
		return false
	if _combo_left <= 0.0:
		_next = 0
	var now := next_move()
	_next += 1
	_begin(now, way)
	return true


## Letting go of the button: the charged move, if it was held long enough.
func let_go(way := Vector2.ZERO) -> bool:
	var full := is_charged()
	is_holding = false
	charge = 0.0
	if not full or state != State.FREE or effects.is_stopped():
		return false
	_next = 0
	_begin(kit.charged, way)
	return true


func is_charged() -> bool:
	return kit.charged != null and charge >= kit.charge_time


func _begin(which: WeaponMove, way: Vector2) -> void:
	move = which
	if way:
		facing = way.normalized()
	struck.clear()
	_sword_rest = move.ready + swing_time(move) + rest_time(move)
	_combo_left = kit.combo_time
	_go(State.READY if move.ready > 0.0 else State.SWING)


func swing_time(of: WeaponMove) -> float:
	return maxf(numbers["sword_time"] * of.time, 0.02)


func rest_time(of: WeaponMove) -> float:
	return maxf(numbers["sword_rest"] * of.rest, 0.0)


## How far a move hits, in pixels from the middle of the player.
func reach_of(of: WeaponMove) -> float:
	return of.shot_reach if of.kind == WeaponMove.Kind.SHOT else numbers["sword_reach"] * of.reach


## Width of a swing, in degrees.
func angle_of(of: WeaponMove) -> float:
	return 360.0 if of.kind == WeaponMove.Kind.SPIN else minf(numbers["sword_angle"] * of.angle, 360.0)


func dodge(way := Vector2.ZERO) -> bool:
	if state != State.FREE or _dodge_rest > 0.0 or effects.is_stopped():
		return false
	_way = way.normalized() if way else facing
	_dodge_rest = numbers["dodge_time"] + numbers["dodge_rest"]
	_go(State.DODGE)
	dodged.emit()
	return true


## Damage of the hit that lands now, before anything the enemy does against it; sometimes a critical one.
func strike(of: WeaponMove = null) -> float:
	var damage: float = numbers["sword_damage"] * (of if of else move).damage * effects.does()
	was_critical = randf() < numbers["critical_chance"]
	return damage * maxf(numbers["critical_times"], 1.0) if was_critical else damage


## Does the weapon touch this right now?
func sword_touches(where: Vector2, radius: float) -> bool:
	if state != State.SWING:
		return false
	var reach := reach_of(move)
	match move.kind:
		WeaponMove.Kind.SHOT:
			return false
		WeaponMove.Kind.STAB:
			return Geometry2D.get_closest_point_to_segment(where, at, at + facing * reach).distance_to(where) <= move.wide / 2.0 + radius
	var far := at.distance_to(where)
	if far > reach + radius:
		return false
	return far <= radius or absf(facing.angle_to(where - at)) <= deg_to_rad(angle_of(move)) / 2.0 + asin(clampf(radius / far, 0.0, 1.0))


# --- Being hurt ---------------------------------------------------------------


func is_safe() -> bool:
	return state == State.DEAD or state == State.DODGE or _safe > 0.0 or (state == State.SWING and move.safe)


## armor_helps: some kinds of damage go through it. Returns true if it hurt.
func hurt(damage: int, push := Vector2.ZERO, armor_helps := true) -> bool:
	if is_safe() or damage <= 0:
		return false
	_safe = numbers["safe_after_hit"]
	if randf() < numbers["block_chance"]:
		blocked.emit()
		return false
	_pushed = push * 14.0
	lose(GearRules.after_armor(damage, numbers["armor"] if armor_helps else 0.0))
	return true


## Loses health without any protection; poison does this.
func lose(damage: int) -> void:
	if state == State.DEAD:
		return
	health = maxi(health - damage, 0)
	hurt_by.emit(damage)
	if health == 0:
		_go(State.DEAD)


## Returns how much it really was.
func heal(amount: int, most: int) -> int:
	var more := clampi(most - health, 0, amount)
	if state != State.DEAD and more > 0:
		health += more
		healed.emit(more)
		return more
	return 0


func _go(to: State) -> void:
	state = to
	time = 0.0
